# DataMonks AI — RAG Pipeline Setup Guide

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Purpose:** Complete guide for setting up Retrieval-Augmented Generation  
> **Prerequisites:** PostgreSQL 15+ with pgvector, OpenAI API key, Python 3.11+

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Embedding Model Selection](#2-embedding-model-selection)
3. [Database Setup](#3-database-setup)
4. [Generating Embeddings for Product Catalogs](#4-generating-embeddings-for-product-catalogs)
5. [Hybrid Search Implementation](#5-hybrid-search-implementation)
6. [Document Chunking & Processing](#6-document-chunking--processing)
7. [Maintaining Embedding Freshness](#7-maintaining-embedding-freshness)
8. [Performance Optimization](#8-performance-optimization)
9. [Testing & Validation](#9-testing--validation)
10. [Full Implementation Code](#10-full-implementation-code)

---

## 1. Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────┐
│                        RAG PIPELINE ARCHITECTURE                         │
│                                                                          │
│  ┌──────────────┐     ┌──────────────┐     ┌──────────────────────┐    │
│  │   Customer   │────▶│  AI Router   │────▶│  Intent Classified   │    │
│  │   Query      │     │  (Haiku)     │     │  as "product_search" │    │
│  └──────────────┘     └──────────────┘     └──────────────────────┘    │
│                                                         │                │
│                                                         ▼                │
│                                              ┌──────────────────────┐   │
│                                              │   RAG Pipeline       │   │
│                                              │                      │   │
│                                              │  1. Generate query   │   │
│                                              │     embedding        │   │
│                                              │  2. Retrieve similar │   │
│                                              │     products (vector)│   │
│                                              │  3. Full-text search │   │
│                                              │  4. Rank + combine   │   │
│                                              │  5. Format context   │   │
│                                              └──────────┬───────────┘   │
│                                                         │                │
│                                                         ▼                │
│  ┌──────────────┐     ┌──────────────┐     ┌──────────────────────┐    │
│  │   Response   │◀────│  AI (Sonnet) │◀────│  Context + Prompt    │    │
│  │   to User    │     │  Generation  │     │  (products + query)  │    │
│  └──────────────┘     └──────────────┘     └──────────────────────┘    │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### Why RAG for DataMonks?

| Problem | RAG Solution |
|---------|-------------|
| Product catalog too large for AI context window | Retrieve only relevant products |
| Prices change frequently | Database is always current; no model retraining |
| New products added daily | Just generate embedding for new product |
| AI hallucinates product details | Retrieved data grounds the AI response |
| Multi-tenant isolation | RLS ensures tenants only see their products |

---

## 2. Embedding Model Selection

### Comparison Table

| Model | Dimensions | Cost (per 1M tokens) | Speed | Quality | Recommendation |
|-------|-----------|---------------------|-------|---------|---------------|
| **text-embedding-3-small** | 1536 | $0.02 | Fast | Excellent | **DEFAULT** — best value |
| text-embedding-3-large | 3072 | $0.13 | Medium | Superior | Use for premium tenants |
| text-embedding-ada-002 | 1536 | $0.10 | Fast | Good | Legacy, not recommended |
| Cohere Embed | 1024 | $0.10 | Fast | Good | Alternative if OpenAI restricted |

**Recommended: `text-embedding-3-small`**
- 1536 dimensions — fits well with pgvector
- $0.02 per 1M tokens — virtually free at our scale
- Fast generation — no latency issues
- High quality for product search

### Changing Dimensions

If you switch embedding models, you must recreate the vector column:

```sql
-- Change from 1536 to 3072 dimensions
ALTER TABLE products DROP COLUMN embedding;
ALTER TABLE products ADD COLUMN embedding VECTOR(3072);
CREATE INDEX idx_products_embedding ON products 
    USING hnsw (embedding vector_cosine_ops);
```

---

## 3. Database Setup

### 3.1 Install pgvector Extension

```bash
# If using Docker (ankane/pgvector image — already included)
docker exec -it datamonks-db psql -U datamonks -d datamonks -c "CREATE EXTENSION IF NOT EXISTS vector;"

# Verify
$ docker exec -it datamonks-db psql -U datamonks -d datamonks -c "SELECT * FROM pg_extension WHERE extname = 'vector';"
  extname | extowner | extnamespace | extrelocatable | extversion | extconfig | extcondition
  ----------+----------+--------------+----------------+------------+-----------+--------------
  vector   |       10 |         2200 | t              | 0.5.1      |           |
```

### 3.2 Create Product Embeddings Table

```sql
-- Add embedding column to existing products table
ALTER TABLE products ADD COLUMN IF NOT EXISTS embedding VECTOR(1536);

-- Add tsvector column for full-text search
ALTER TABLE products ADD COLUMN IF NOT EXISTS search_vector TSVECTOR;

-- HNSW index for approximate nearest neighbor search
-- HNSW is faster than IVFFlat for our dataset size (<100K per tenant)
CREATE INDEX IF NOT EXISTS idx_products_embedding_hnsw 
    ON products USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);

-- GIN index for full-text search
CREATE INDEX IF NOT EXISTS idx_products_search_vector 
    ON products USING GIN (search_vector);

-- Composite index for tenant-scoped vector search
CREATE INDEX IF NOT EXISTS idx_products_tenant_embedding 
    ON products (tenant_id) INCLUDE (embedding);

-- Update search_vector trigger
CREATE OR REPLACE FUNCTION update_product_search_vector()
RETURNS TRIGGER AS $$
BEGIN
    NEW.search_vector := 
        setweight(to_tsvector('english', COALESCE(NEW.name, '')), 'A') ||
        setweight(to_tsvector('english', COALESCE(NEW.description, '')), 'B') ||
        setweight(to_tsvector('english', COALESCE(NEW.metadata->>'tags', '')), 'C');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_update_search_vector ON products;
CREATE TRIGGER trigger_update_search_vector
    BEFORE INSERT OR UPDATE ON products
    FOR EACH ROW
    EXECUTE FUNCTION update_product_search_vector();

-- Verify setup
\d products
-- Should show: embedding (vector), search_vector (tsvector), 
--              idx_products_embedding_hnsw, idx_products_search_vector
```

### 3.3 Key Parameters Explained

| Parameter | Value | Description |
|-----------|-------|-------------|
| `m` | 16 | Number of bi-directional links for each node (higher = more accurate, slower build) |
| `ef_construction` | 64 | Size of dynamic candidate list during index build (higher = better quality) |
| `vector_cosine_ops` | default | Use cosine distance (best for semantic similarity) |

**When to tune:**
- Increase `m` to 32 and `ef_construction` to 128 if you have >50K products per tenant
- For <10K products, these defaults are optimal

---

## 4. Generating Embeddings for Product Catalogs

### 4.1 Embedding Generation Service

```python
# app/services/ai/embeddings.py
"""
Embedding generation service using OpenAI text-embedding-3-small.
"""

import asyncio
import logging
from typing import List, Dict, Optional
import httpx
from tenacity import retry, stop_after_attempt, wait_exponential

logger = logging.getLogger(__name__)

# ── Configuration ──────────────────────────────────────────

EMBEDDING_MODEL = "text-embedding-3-small"
EMBEDDING_DIMENSIONS = 1536
BATCH_SIZE = 100  # OpenAI allows up to 2048 per batch
API_BASE = "https://api.openai.com/v1"


class EmbeddingService:
    """Generate and manage text embeddings for products and documents."""
    
    def __init__(self, api_key: str):
        self.api_key = api_key
        self.headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json"
        }
    
    # ── Single Embedding ───────────────────────────────────
    
    @retry(stop=stop_after_attempt(3), wait=wait_exponential(multiplier=1, min=2, max=10))
    async def generate_embedding(self, text: str) -> List[float]:
        """
        Generate embedding for a single text.
        
        Args:
            text: Text to embed (product name + description)
        
        Returns:
            List of 1536 floats (the embedding vector)
        """
        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{API_BASE}/embeddings",
                headers=self.headers,
                json={
                    "input": text,
                    "model": EMBEDDING_MODEL,
                    "encoding_format": "float"
                },
                timeout=30.0
            )
            response.raise_for_status()
            
            result = response.json()
            embedding = result["data"][0]["embedding"]
            
            logger.debug(f"Generated embedding: {len(embedding)} dimensions")
            return embedding
    
    # ── Batch Embedding ────────────────────────────────────
    
    @retry(stop=stop_after_attempt(3), wait=wait_exponential(multiplier=1, min=2, max=10))
    async def generate_embeddings_batch(self, texts: List[str]) -> List[List[float]]:
        """
        Generate embeddings for multiple texts (batch processing).
        
        Args:
            texts: List of texts to embed
        
        Returns:
            List of embedding vectors
        """
        if not texts:
            return []
        
        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{API_BASE}/embeddings",
                headers=self.headers,
                json={
                    "input": texts,
                    "model": EMBEDDING_MODEL,
                    "encoding_format": "float"
                },
                timeout=60.0
            )
            response.raise_for_status()
            
            result = response.json()
            embeddings = [item["embedding"] for item in result["data"]]
            
            logger.info(f"Generated {len(embeddings)} embeddings in batch")
            return embeddings
    
    # ── Product Embedding ──────────────────────────────────
    
    def _format_product_text(self, product: Dict) -> str:
        """Format product data into embedding text."""
        parts = [product.get("name", "")]
        
        if product.get("description"):
            parts.append(product["description"])
        
        if product.get("category_name"):
            parts.append(f"Category: {product['category_name']}")
        
        if product.get("metadata", {}).get("tags"):
            parts.append(f"Tags: {', '.join(product['metadata']['tags'])}")
        
        return " | ".join(parts)
    
    async def embed_product(self, product: Dict) -> List[float]:
        """Generate embedding for a single product."""
        text = self._format_product_text(product)
        return await self.generate_embedding(text)
    
    async def embed_products_batch(self, products: List[Dict]) -> List[List[float]]:
        """Generate embeddings for multiple products."""
        texts = [self._format_product_text(p) for p in products]
        
        # Process in batches of BATCH_SIZE
        all_embeddings = []
        for i in range(0, len(texts), BATCH_SIZE):
            batch = texts[i:i + BATCH_SIZE]
            embeddings = await self.generate_embeddings_batch(batch)
            all_embeddings.extend(embeddings)
        
        return all_embeddings


# ── Singleton Instance ─────────────────────────────────────

_embedding_service: Optional[EmbeddingService] = None

def get_embedding_service(api_key: Optional[str] = None) -> EmbeddingService:
    """Get or create embedding service singleton."""
    global _embedding_service
    if _embedding_service is None:
        from app.core.config import settings
        _embedding_service = EmbeddingService(api_key or settings.OPENAI_API_KEY)
    return _embedding_service
```

### 4.2 Bulk Import with Embeddings

```python
# app/services/ai/bulk_embed.py
"""
Bulk embedding generation for product catalogs.
Use when importing a full catalog or re-indexing.
"""

import asyncio
import logging
from typing import List
from sqlalchemy import select, update
from app.db.database import get_db_session
from app.models.product import Product
from app.services.ai.embeddings import get_embedding_service

logger = logging.getLogger(__name__)


async def generate_embeddings_for_tenant(tenant_id: str, batch_size: int = 100):
    """
    Generate embeddings for all products in a tenant that don't have one.
    
    Args:
        tenant_id: The tenant to process
        batch_size: Number of products to embed per API call
    
    Returns:
        Tuple of (processed_count, error_count)
    """
    embedding_service = get_embedding_service()
    
    async with get_db_session() as session:
        # Get products without embeddings
        result = await session.execute(
            select(Product)
            .where(Product.tenant_id == tenant_id)
            .where(Product.embedding.is_(None))
            .where(Product.is_available == True)
            .limit(10000)  # Safety limit
        )
        products = result.scalars().all()
        
        if not products:
            logger.info(f"No products need embeddings for tenant {tenant_id}")
            return 0, 0
        
        logger.info(f"Generating embeddings for {len(products)} products")
        
        processed = 0
        errors = 0
        
        # Process in batches
        for i in range(0, len(products), batch_size):
            batch = products[i:i + batch_size]
            
            try:
                # Generate embeddings
                product_dicts = [
                    {
                        "name": p.name,
                        "description": p.description,
                        "category_name": p.category.name if p.category else None,
                        "metadata": p.metadata
                    }
                    for p in batch
                ]
                
                embeddings = await embedding_service.embed_products_batch(product_dicts)
                
                # Update products with embeddings
                for product, embedding in zip(batch, embeddings):
                    product.embedding = embedding
                
                await session.commit()
                processed += len(batch)
                
                logger.info(f"Processed {processed}/{len(products)} products")
                
                # Rate limit: 100 batches per minute for OpenAI
                await asyncio.sleep(0.6)
            
            except Exception as e:
                logger.error(f"Error processing batch {i}: {e}")
                errors += len(batch)
                await session.rollback()
        
        logger.info(f"Completed: {processed} processed, {errors} errors")
        return processed, errors


async def regenerate_all_embeddings(tenant_id: str):
    """Regenerate all embeddings for a tenant (e.g., after model change)."""
    async with get_db_session() as session:
        # Clear existing embeddings
        await session.execute(
            update(Product)
            .where(Product.tenant_id == tenant_id)
            .values(embedding=None)
        )
        await session.commit()
    
    # Regenerate
    return await generate_embeddings_for_tenant(tenant_id)
```

### 4.3 CLI Commands for Embedding Management

```python
# app/cli/embeddings.py
"""
CLI commands for managing embeddings.
Usage: python -m app.cli.embeddings generate --tenant-id xxx
"""

import click
import asyncio
from app.services.ai.bulk_embed import generate_embeddings_for_tenant, regenerate_all_embeddings

@click.group()
def embeddings():
    """Manage product embeddings."""
    pass

@embeddings.command()
@click.option("--tenant-id", required=True, help="Tenant ID to process")
@click.option("--batch-size", default=100, help="Batch size for API calls")
def generate(tenant_id: str, batch_size: int):
    """Generate embeddings for products without them."""
    processed, errors = asyncio.run(
        generate_embeddings_for_tenant(tenant_id, batch_size)
    )
    click.echo(f"Processed: {processed}, Errors: {errors}")

@embeddings.command()
@click.option("--tenant-id", required=True, help="Tenant ID to regenerate")
def regenerate(tenant_id: str):
    """Regenerate ALL embeddings for a tenant."""
    click.confirm("This will clear all existing embeddings. Continue?", abort=True)
    processed, errors = asyncio.run(regenerate_all_embeddings(tenant_id))
    click.echo(f"Regenerated: {processed}, Errors: {errors}")

if __name__ == "__main__":
    embeddings()
```

---

## 5. Hybrid Search Implementation

### 5.1 The Hybrid Search Query

Combines pgvector cosine similarity with PostgreSQL full-text search:

```sql
-- ================================================
-- HYBRID SEARCH: Semantic + Full-Text
-- ================================================

CREATE OR REPLACE FUNCTION hybrid_product_search(
    p_tenant_id UUID,
    p_query TEXT,
    p_query_embedding VECTOR(1536),
    p_limit INTEGER DEFAULT 10,
    p_min_similarity FLOAT DEFAULT 0.3
)
RETURNS TABLE (
    id UUID,
    name VARCHAR,
    description TEXT,
    price DECIMAL,
    category_name VARCHAR,
    semantic_similarity FLOAT,
    text_rank FLOAT,
    combined_score FLOAT
) AS $$
DECLARE
    query_tsquery TSQUERY;
BEGIN
    -- Convert query to tsquery for full-text search
    query_tsquery := plainto_tsquery('english', p_query);
    
    RETURN QUERY
    WITH 
    -- Semantic search results
    semantic_results AS (
        SELECT 
            p.id,
            1 - (p.embedding <=> p_query_embedding) AS similarity
        FROM products p
        WHERE p.tenant_id = p_tenant_id
          AND p.is_available = true
          AND p.embedding IS NOT NULL
          AND 1 - (p.embedding <=> p_query_embedding) > p_min_similarity
        ORDER BY p.embedding <=> p_query_embedding
        LIMIT p_limit * 2  -- Get more for ranking
    ),
    -- Full-text search results
    text_results AS (
        SELECT 
            p.id,
            ts_rank(p.search_vector, query_tsquery, 1) AS rank
        FROM products p
        WHERE p.tenant_id = p_tenant_id
          AND p.is_available = true
          AND p.search_vector @@ query_tsquery
        ORDER BY rank DESC
        LIMIT p_limit * 2
    ),
    -- Combined scores
    combined AS (
        SELECT 
            COALESCE(s.id, t.id) AS product_id,
            COALESCE(s.similarity, 0) AS semantic_similarity,
            COALESCE(t.rank, 0) AS text_rank,
            -- Normalize and combine (60% semantic, 40% text)
            CASE 
                WHEN s.similarity IS NOT NULL AND t.rank IS NOT NULL THEN
                    (s.similarity * 0.6) + (normalize_tsrank(t.rank) * 0.4)
                WHEN s.similarity IS NOT NULL THEN s.similarity * 0.6
                ELSE normalize_tsrank(t.rank) * 0.4
            END AS combined_score
        FROM semantic_results s
        FULL OUTER JOIN text_results t ON s.id = t.id
    )
    SELECT 
        p.id,
        p.name,
        p.description,
        p.price,
        c.name AS category_name,
        cmb.semantic_similarity,
        cmb.text_rank,
        cmb.combined_score
    FROM combined cmb
    JOIN products p ON cmb.product_id = p.id
    LEFT JOIN categories c ON p.category_id = c.id
    ORDER BY cmb.combined_score DESC
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- Helper: normalize ts_rank to 0-1 range
CREATE OR REPLACE FUNCTION normalize_tsrank(rank FLOAT)
RETURNS FLOAT AS $$
BEGIN
    -- ts_rank typically returns 0-1, but can exceed 1
    -- Normalize using a sigmoid-like function
    RETURN LEAST(rank / (rank + 0.1), 1.0);
END;
$$ LANGUAGE plpgsql;
```

### 5.2 RAG Pipeline Service

```python
# app/services/ai/rag.py
"""
Retrieval-Augmented Generation Pipeline.
Searches products using semantic + full-text hybrid search,
then formats results for AI context.
"""

import logging
import json
from typing import List, Dict, Optional, Tuple
from sqlalchemy import text

from app.db.database import get_db_session
from app.services.ai.embeddings import get_embedding_service
from app.core.config import settings

logger = logging.getLogger(__name__)

# ── Cache Configuration ────────────────────────────────────

CACHE_TTL_SECONDS = 300  # 5 minutes
SIMILARITY_THRESHOLD = 0.3


class RAGPipeline:
    """
    RAG Pipeline for product search.
    
    Flow:
    1. Generate embedding for query
    2. Run hybrid search (semantic + text)
    3. Format results as AI context
    4. Cache frequent queries
    """
    
    def __init__(self):
        self.embedding_service = get_embedding_service()
    
    async def search_products(
        self,
        tenant_id: str,
        query: str,
        category: Optional[str] = None,
        max_price: Optional[float] = None,
        limit: int = 5
    ) -> List[Dict]:
        """
        Search products using hybrid (semantic + text) search.
        
        Args:
            tenant_id: Tenant to search within
            query: Search query text
            category: Optional category filter
            max_price: Optional maximum price
            limit: Maximum results (default 5)
        
        Returns:
            List of product dicts with similarity scores
        """
        
        # ── Check cache ──────────────────────────────────────
        cache_key = f"rag:{tenant_id}:{query}:{category}:{max_price}:{limit}"
        cached = await self._get_cache(cache_key)
        if cached:
            logger.debug(f"RAG cache hit: {query}")
            return cached
        
        # ── Generate query embedding ─────────────────────────
        try:
            query_embedding = await self.embedding_service.generate_embedding(query)
        except Exception as e:
            logger.error(f"Embedding generation failed: {e}")
            # Fallback to text-only search
            return await self._text_only_search(tenant_id, query, category, max_price, limit)
        
        # ── Run hybrid search ────────────────────────────────
        results = await self._hybrid_search(
            tenant_id=tenant_id,
            query=query,
            query_embedding=query_embedding,
            category=category,
            max_price=max_price,
            limit=limit
        )
        
        # ── Cache results ────────────────────────────────────
        if results:
            await self._set_cache(cache_key, results)
        
        return results
    
    async def _hybrid_search(
        self,
        tenant_id: str,
        query: str,
        query_embedding: List[float],
        category: Optional[str],
        max_price: Optional[float],
        limit: int
    ) -> List[Dict]:
        """Execute hybrid search query."""
        
        async with get_db_session() as session:
            # Build the query with optional filters
            sql = """
            WITH 
            semantic_results AS (
                SELECT 
                    p.id,
                    1 - (p.embedding <=> :embedding) AS similarity
                FROM products p
                WHERE p.tenant_id = :tenant_id
                  AND p.is_available = true
                  AND p.embedding IS NOT NULL
                  {category_filter}
                  {price_filter}
                  AND 1 - (p.embedding <=> :embedding) > :min_similarity
                ORDER BY p.embedding <=> :embedding
                LIMIT :limit * 2
            ),
            text_results AS (
                SELECT 
                    p.id,
                    ts_rank(p.search_vector, plainto_tsquery('english', :query), 1) AS rank
                FROM products p
                WHERE p.tenant_id = :tenant_id
                  AND p.is_available = true
                  {category_filter}
                  {price_filter}
                  AND p.search_vector @@ plainto_tsquery('english', :query)
                ORDER BY rank DESC
                LIMIT :limit * 2
            ),
            combined AS (
                SELECT 
                    COALESCE(s.id, t.id) AS product_id,
                    COALESCE(s.similarity, 0) AS semantic_similarity,
                    COALESCE(t.rank, 0) AS text_rank,
                    CASE 
                        WHEN s.similarity IS NOT NULL AND t.rank IS NOT NULL THEN
                            (s.similarity * 0.6) + 
                            (LEAST(t.rank / (t.rank + 0.1), 1.0) * 0.4)
                        WHEN s.similarity IS NOT NULL THEN s.similarity * 0.6
                        ELSE LEAST(t.rank / (t.rank + 0.1), 1.0) * 0.4
                    END AS combined_score
                FROM semantic_results s
                FULL OUTER JOIN text_results t ON s.id = t.id
            )
            SELECT 
                p.id,
                p.name,
                p.description,
                p.price,
                c.name AS category_name,
                cmb.semantic_similarity,
                cmb.text_rank,
                cmb.combined_score
            FROM combined cmb
            JOIN products p ON cmb.product_id = p.id
            LEFT JOIN categories c ON p.category_id = c.id
            ORDER BY cmb.combined_score DESC
            LIMIT :limit
            """
            
            # Add optional filters
            category_filter = "AND p.category_id = (SELECT id FROM categories WHERE name = :category AND tenant_id = :tenant_id)" if category else ""
            price_filter = "AND p.price <= :max_price" if max_price else ""
            
            sql = sql.format(category_filter=category_filter, price_filter=price_filter)
            
            params = {
                "tenant_id": tenant_id,
                "query": query,
                "embedding": str(query_embedding),  # pgvector accepts string representation
                "limit": limit,
                "min_similarity": SIMILARITY_THRESHOLD
            }
            
            if category:
                params["category"] = category
            if max_price:
                params["max_price"] = max_price
            
            result = await session.execute(text(sql), params)
            rows = result.fetchall()
            
            products = [
                {
                    "id": str(row.id),
                    "name": row.name,
                    "description": row.description,
                    "price": float(row.price) if row.price else 0,
                    "category": row.category_name,
                    "semantic_similarity": float(row.semantic_similarity) if row.semantic_similarity else 0,
                    "text_rank": float(row.text_rank) if row.text_rank else 0,
                    "combined_score": float(row.combined_score) if row.combined_score else 0
                }
                for row in rows
            ]
            
            logger.info(f"RAG search '{query}' returned {len(products)} results")
            return products
    
    async def _text_only_search(
        self,
        tenant_id: str,
        query: str,
        category: Optional[str],
        max_price: Optional[float],
        limit: int
    ) -> List[Dict]:
        """Fallback: text-only search when embeddings fail."""
        
        async with get_db_session() as session:
            sql = """
            SELECT 
                p.id,
                p.name,
                p.description,
                p.price,
                c.name AS category_name,
                ts_rank(p.search_vector, plainto_tsquery('english', :query)) AS text_rank
            FROM products p
            LEFT JOIN categories c ON p.category_id = c.id
            WHERE p.tenant_id = :tenant_id
              AND p.is_available = true
              AND p.search_vector @@ plainto_tsquery('english', :query)
            ORDER BY text_rank DESC
            LIMIT :limit
            """
            
            result = await session.execute(text(sql), {
                "tenant_id": tenant_id,
                "query": query,
                "limit": limit
            })
            
            rows = result.fetchall()
            
            return [
                {
                    "id": str(row.id),
                    "name": row.name,
                    "description": row.description,
                    "price": float(row.price) if row.price else 0,
                    "category": row.category_name,
                    "semantic_similarity": 0,
                    "text_rank": float(row.text_rank) if row.text_rank else 0,
                    "combined_score": float(row.text_rank) * 0.4 if row.text_rank else 0
                }
                for row in rows
            ]
    
    def format_context(self, products: List[Dict], max_length: int = 2000) -> str:
        """
        Format product search results as context string for AI.
        
        Args:
            products: List of product dicts from search
            max_length: Maximum context length in characters
        
        Returns:
            Formatted context string
        """
        if not products:
            return "No matching products found."
        
        lines = ["Available products:"]
        
        for i, product in enumerate(products, 1):
            line = f"\n{i}. {product['name']} — KES {product['price']:,.0f}"
            
            if product.get("description"):
                desc = product["description"][:100]
                if len(product["description"]) > 100:
                    desc += "..."
                line += f"\n   {desc}"
            
            if product.get("category"):
                line += f"\n   Category: {product['category']}"
            
            lines.append(line)
        
        context = "\n".join(lines)
        
        # Truncate if too long
        if len(context) > max_length:
            context = context[:max_length - 3] + "..."
        
        return context
    
    # ── Cache Helpers ──────────────────────────────────────
    
    async def _get_cache(self, key: str) -> Optional[List[Dict]]:
        """Get cached search results."""
        from app.services.cache import get_redis
        redis = get_redis()
        cached = await redis.get(key)
        if cached:
            return json.loads(cached)
        return None
    
    async def _set_cache(self, key: str, results: List[Dict]):
        """Cache search results."""
        from app.services.cache import get_redis
        redis = get_redis()
        await redis.setex(key, CACHE_TTL_SECONDS, json.dumps(results))
```

### 5.3 AI Tool Integration

```python
# Integrate RAG as a tool for the AI router

PRODUCT_SEARCH_TOOL = {
    "name": "search_products",
    "description": (
        "Search the product catalog. Use when customer asks about products, "
        "wants to browse items, or inquires about availability and pricing."
    ),
    "input_schema": {
        "type": "object",
        "properties": {
            "query": {
                "type": "string",
                "description": "Search query - what the customer is looking for"
            },
            "category": {
                "type": "string",
                "description": "Optional: filter by product category",
                "default": None
            },
            "max_price": {
                "type": "number",
                "description": "Optional: maximum price in KES",
                "default": None
            }
        },
        "required": ["query"]
    }
}

async def execute_search_products(params: dict, tenant_id: str) -> str:
    """Execute the search_products tool."""
    rag = RAGPipeline()
    
    products = await rag.search_products(
        tenant_id=tenant_id,
        query=params["query"],
        category=params.get("category"),
        max_price=params.get("max_price"),
        limit=5
    )
    
    return rag.format_context(products)
```

---

## 6. Document Chunking & Processing

### 6.1 Document Processing Pipeline

When tenants upload documents (PDF, CSV, TXT) for their AI's knowledge base:

```python
# app/services/ai/document_processor.py
"""
Process uploaded documents (PDF, CSV, TXT) for RAG knowledge base.
Extracts text, chunks it, generates embeddings, stores in pgvector.
"""

import logging
import csv
import io
from typing import List, Dict
from pathlib import Path

logger = logging.getLogger(__name__)

# ── Text Splitter Configuration ────────────────────────────

CHUNK_SIZE = 500       # Characters per chunk
CHUNK_OVERLAP = 100    # Overlap between chunks
MAX_CHUNK_SIZE = 1000  # Hard limit


class DocumentProcessor:
    """Process and chunk documents for embedding."""
    
    def __init__(self):
        self.embedding_service = get_embedding_service()
    
    # ── File Parsing ───────────────────────────────────────
    
    def parse_pdf(self, file_content: bytes) -> str:
        """Extract text from PDF."""
        try:
            import PyPDF2
            reader = PyPDF2.PdfReader(io.BytesIO(file_content))
            text = ""
            for page in reader.pages:
                text += page.extract_text() + "\n"
            return text
        except ImportError:
            logger.error("PyPDF2 not installed. Run: pip install PyPDF2")
            raise
    
    def parse_csv(self, file_content: bytes) -> str:
        """Convert CSV to structured text."""
        content = file_content.decode("utf-8")
        reader = csv.DictReader(io.StringIO(content))
        
        lines = []
        for row in reader:
            # Convert each row to a natural language sentence
            parts = [f"{k}: {v}" for k, v in row.items() if v]
            lines.append(" | ".join(parts))
        
        return "\n".join(lines)
    
    def parse_txt(self, file_content: bytes) -> str:
        """Parse plain text."""
        return file_content.decode("utf-8")
    
    # ── Text Chunking ──────────────────────────────────────
    
    def chunk_text(self, text: str, chunk_size: int = CHUNK_SIZE, overlap: int = CHUNK_OVERLAP) -> List[str]:
        """
        Split text into overlapping chunks.
        
        Strategy:
        1. Split by paragraphs first
        2. If paragraph > chunk_size, split by sentences
        3. If sentence > chunk_size, split by words
        """
        chunks = []
        
        # Split into paragraphs
        paragraphs = [p.strip() for p in text.split("\n\n") if p.strip()]
        
        current_chunk = ""
        for paragraph in paragraphs:
            # If adding this paragraph exceeds chunk size, save current and start new
            if len(current_chunk) + len(paragraph) > chunk_size and current_chunk:
                chunks.append(current_chunk.strip())
                # Start new chunk with overlap
                current_chunk = current_chunk[-overlap:] if len(current_chunk) > overlap else ""
            
            current_chunk += "\n" + paragraph
        
        # Don't forget the last chunk
        if current_chunk:
            chunks.append(current_chunk.strip())
        
        # Split any chunks that are still too large
        final_chunks = []
        for chunk in chunks:
            if len(chunk) > MAX_CHUNK_SIZE:
                final_chunks.extend(self._split_large_chunk(chunk, chunk_size, overlap))
            else:
                final_chunks.append(chunk)
        
        return final_chunks
    
    def _split_large_chunk(self, text: str, chunk_size: int, overlap: int) -> List[str]:
        """Split a large chunk by sentences."""
        import re
        
        # Simple sentence splitting
        sentences = re.split(r'(?<=[.!?])\s+', text)
        
        chunks = []
        current = ""
        
        for sentence in sentences:
            if len(current) + len(sentence) > chunk_size and current:
                chunks.append(current.strip())
                current = current[-overlap:] if len(current) > overlap else ""
            current += " " + sentence
        
        if current:
            chunks.append(current.strip())
        
        return chunks
    
    # ── Full Processing Pipeline ───────────────────────────
    
    async def process_document(
        self,
        tenant_id: str,
        filename: str,
        file_content: bytes,
        mime_type: str
    ) -> Dict:
        """
        Process a document: parse → chunk → embed → store.
        
        Returns:
            Dict with chunk_count, status, and any errors
        """
        
        # Step 1: Parse
        logger.info(f"Parsing document: {filename}")
        
        if mime_type == "application/pdf":
            text = self.parse_pdf(file_content)
        elif mime_type == "text/csv":
            text = self.parse_csv(file_content)
        elif mime_type in ("text/plain", "text/markdown"):
            text = self.parse_txt(file_content)
        else:
            return {"status": "error", "error": f"Unsupported file type: {mime_type}"}
        
        if not text.strip():
            return {"status": "error", "error": "No text content found in document"}
        
        # Step 2: Chunk
        logger.info(f"Chunking text ({len(text)} chars)")
        chunks = self.chunk_text(text)
        logger.info(f"Created {len(chunks)} chunks")
        
        # Step 3: Generate embeddings
        logger.info("Generating embeddings...")
        embeddings = await self.embedding_service.generate_embeddings_batch(chunks)
        
        # Step 4: Store in database
        logger.info("Storing chunks...")
        stored_count = await self._store_chunks(tenant_id, filename, chunks, embeddings)
        
        return {
            "status": "success",
            "filename": filename,
            "chunks_total": len(chunks),
            "chunks_stored": stored_count,
            "document_size": len(file_content)
        }
    
    async def _store_chunks(
        self,
        tenant_id: str,
        source: str,
        chunks: List[str],
        embeddings: List[List[float]]
    ) -> int:
        """Store document chunks in the knowledge_base table."""
        
        async with get_db_session() as session:
            from app.models.knowledge_base import KnowledgeBaseChunk
            
            for i, (chunk_text, embedding) in enumerate(zip(chunks, embeddings)):
                chunk = KnowledgeBaseChunk(
                    tenant_id=tenant_id,
                    source=source,
                    content=chunk_text,
                    embedding=embedding,
                    chunk_index=i
                )
                session.add(chunk)
            
            await session.commit()
        
        return len(chunks)
```

### 6.2 Knowledge Base Table Schema

```sql
-- Knowledge base chunks (for uploaded documents)
CREATE TABLE knowledge_base_chunks (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    source VARCHAR(255) NOT NULL,  -- filename
    content TEXT NOT NULL,
    embedding VECTOR(1536),
    chunk_index INTEGER NOT NULL DEFAULT 0,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- RLS
ALTER TABLE knowledge_base_chunks ENABLE ROW LEVEL SECURITY;
CREATE POLICY tenant_isolation ON knowledge_base_chunks
    USING (tenant_id = get_current_tenant_id());

-- HNSW index
CREATE INDEX idx_kb_embedding ON knowledge_base_chunks 
    USING hnsw (embedding vector_cosine_ops);

-- Source index for document management
CREATE INDEX idx_kb_source ON knowledge_base_chunks(tenant_id, source);
```

### 6.3 Knowledge Base Search Integration

```python
# Add knowledge base search to RAG pipeline

async def search_knowledge_base(
    self,
    tenant_id: str,
    query: str,
    limit: int = 3
) -> str:
    """Search tenant's knowledge base for relevant document chunks."""
    
    # Generate query embedding
    query_embedding = await self.embedding_service.generate_embedding(query)
    
    async with get_db_session() as session:
        result = await session.execute(text("""
            SELECT content, 1 - (embedding <=> :embedding) AS similarity
            FROM knowledge_base_chunks
            WHERE tenant_id = :tenant_id
              AND 1 - (embedding <=> :embedding) > 0.3
            ORDER BY embedding <=> :embedding
            LIMIT :limit
        """), {
            "tenant_id": tenant_id,
            "embedding": str(query_embedding),
            "limit": limit
        })
        
        chunks = result.fetchall()
        
        if not chunks:
            return ""
        
        context = "Relevant information:\n"
        for chunk in chunks:
            context += f"- {chunk.content}\n"
        
        return context
```

---

## 7. Maintaining Embedding Freshness

### 7.1 Automatic Re-embedding Triggers

```sql
-- Trigger: Auto-update embedding when product description changes
CREATE OR REPLACE FUNCTION update_product_embedding()
RETURNS TRIGGER AS $$
BEGIN
    -- Only regenerate if name or description changed
    IF NEW.name IS DISTINCT FROM OLD.name OR 
       NEW.description IS DISTINCT FROM OLD.description OR
       NEW.metadata IS DISTINCT FROM OLD.metadata THEN
        -- Set embedding to NULL to trigger regeneration
        -- (The application will detect NULL embeddings and regenerate)
        NEW.embedding := NULL;
    END IF;
    
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_update_embedding
    BEFORE UPDATE ON products
    FOR EACH ROW
    EXECUTE FUNCTION update_product_embedding();
```

### 7.2 Celery Task for Embedding Refresh

```python
# app/tasks/embeddings.py
"""
Celery tasks for embedding maintenance.
"""

from celery import shared_task
import logging
from app.services.ai.embeddings import get_embedding_service
from app.services.ai.bulk_embed import generate_embeddings_for_tenant
from app.db.database import get_db_session
from app.models.product import Product
from sqlalchemy import select, func

logger = logging.getLogger(__name__)


@shared_task(bind=True, max_retries=3)
def refresh_embeddings_for_tenant(self, tenant_id: str):
    """
    Refresh all NULL embeddings for a tenant.
    Run every hour via Celery Beat.
    """
    try:
        import asyncio
        processed, errors = asyncio.run(
            generate_embeddings_for_tenant(tenant_id)
        )
        logger.info(f"Embedding refresh: {processed} processed, {errors} errors")
        return {"processed": processed, "errors": errors}
    except Exception as exc:
        logger.error(f"Embedding refresh failed: {exc}")
        raise self.retry(exc=exc, countdown=60)


@shared_task
def schedule_embedding_refresh():
    """
    Find tenants with NULL embeddings and queue refresh tasks.
    Run every 15 minutes.
    """
    import asyncio
    asyncio.run(_schedule_refresh())


async def _schedule_refresh():
    async with get_db_session() as session:
        # Find tenants with products missing embeddings
        result = await session.execute(
            select(Product.tenant_id)
            .where(Product.embedding.is_(None))
            .where(Product.is_available == True)
            .group_by(Product.tenant_id)
        )
        
        tenant_ids = [row[0] for row in result.fetchall()]
        
        for tenant_id in tenant_ids:
            refresh_embeddings_for_tenant.delay(str(tenant_id))
            logger.info(f"Scheduled embedding refresh for tenant {tenant_id}")


@shared_task
def cleanup_old_knowledge_base_documents(days: int = 30):
    """Remove knowledge base chunks from deleted documents."""
    # Implementation: Delete chunks for documents no longer in tenant's active list
    pass
```

### 7.3 Celery Beat Schedule

```python
# celerybeat_schedule.py
from celery.schedules import crontab

beat_schedule = {
    "schedule-embedding-refresh": {
        "task": "app.tasks.embeddings.schedule_embedding_refresh",
        "schedule": crontab(minute="*/15"),  # Every 15 minutes
    },
    "cleanup-kb-documents": {
        "task": "app.tasks.embeddings.cleanup_old_knowledge_base_documents",
        "schedule": crontab(hour=2, minute=0),  # Daily at 2 AM
    },
}
```

---

## 8. Performance Optimization

### 8.1 Query Performance Checklist

```sql
-- 1. Verify index is being used
EXPLAIN (ANALYZE, BUFFERS)
SELECT id, name, price, 1 - (embedding <=> '[...]') AS similarity
FROM products
WHERE tenant_id = 'tenant-uuid'
  AND is_available = true
ORDER BY embedding <=> '[...]'
LIMIT 5;

-- Expected: Index Scan using idx_products_embedding_hnsw
-- If Seq Scan appears, the index isn't being used

-- 2. Check index size
SELECT pg_size_pretty(pg_relation_size('idx_products_embedding_hnsw'));

-- 3. Check query timing (should be < 50ms for <10K products)
-- If > 100ms, consider:
--   a. Increasing m and ef_construction
--   b. Adding a WHERE clause to pre-filter
--   c. Partitioning by tenant

-- 4. Vacuum and analyze regularly
VACUUM ANALYZE products;
```

### 8.2 Optimization Strategies

| Issue | Solution | Expected Improvement |
|-------|----------|---------------------|
| Slow vector search | Add `tenant_id` pre-filter | 10x faster |
| Index too large | Reduce `ef_construction` | 30% smaller |
| Low recall | Increase `m` to 32 | Better accuracy |
| Embedding generation slow | Use batch API (100 at a time) | 10x faster |
| API rate limits | Implement request queue + retry | No throttling |
| Cache misses | Increase TTL for popular queries | 50% fewer API calls |

### 8.3 Scaling Considerations

| Scale | Strategy |
|-------|----------|
| < 1K products/tenant | Single HNSW index, no partitioning needed |
| 1K–10K products/tenant | HNSW with tenant pre-filter, connection pooling |
| 10K–100K products/tenant | Consider IVFFlat (faster build), partition by category |
| > 100K products/tenant | Dedicated vector DB (Pinecone/Weaviate), pgvector as fallback |

---

## 9. Testing & Validation

### 9.1 RAG Pipeline Tests

```python
# tests/services/test_rag.py
import pytest
from app.services.ai.rag import RAGPipeline

@pytest.fixture
def rag_pipeline():
    return RAGPipeline()

@pytest.mark.asyncio
async def test_search_products_returns_results(rag_pipeline):
    """Test that product search returns relevant results."""
    results = await rag_pipeline.search_products(
        tenant_id="test-tenant-uuid",
        query="coffee latte",
        limit=5
    )
    
    assert len(results) > 0
    assert all("name" in r for r in results)
    assert all("price" in r for r in results)

@pytest.mark.asyncio
async def test_search_products_uses_cache(rag_pipeline):
    """Test that repeated queries use cache."""
    query = "espresso machine"
    
    # First call — hits database
    results1 = await rag_pipeline.search_products(
        tenant_id="test-tenant-uuid",
        query=query
    )
    
    # Second call — should hit cache
    results2 = await rag_pipeline.search_products(
        tenant_id="test-tenant-uuid",
        query=query
    )
    
    assert results1 == results2

@pytest.mark.asyncio
async def test_format_context(rag_pipeline):
    """Test context formatting for AI."""
    products = [
        {"name": "Latte", "price": 350, "description": "Creamy coffee"},
        {"name": "Cappuccino", "price": 380, "description": "Frothy coffee"}
    ]
    
    context = rag_pipeline.format_context(products)
    
    assert "Latte" in context
    assert "KES 350" in context
    assert "Cappuccino" in context
    assert len(context) < 2000
```

### 9.2 Embedding Quality Validation

```python
# tests/services/test_embeddings.py
import pytest
from app.services.ai.embeddings import EmbeddingService

@pytest.fixture
def embedding_service():
    return EmbeddingService(api_key="test-key")

@pytest.mark.asyncio
async def test_embedding_dimensions(embedding_service, mocker):
    """Verify embeddings have correct dimensions."""
    # Mock the API call
    mocker.patch("httpx.AsyncClient.post", return_value=MockResponse(
        {"data": [{"embedding": [0.1] * 1536}]}
    ))
    
    embedding = await embedding_service.generate_embedding("test product")
    assert len(embedding) == 1536

@pytest.mark.asyncio
async def test_batch_embedding(embedding_service, mocker):
    """Verify batch processing works correctly."""
    texts = ["product 1", "product 2", "product 3"]
    
    mocker.patch("httpx.AsyncClient.post", return_value=MockResponse(
        {"data": [
            {"embedding": [0.1] * 1536},
            {"embedding": [0.2] * 1536},
            {"embedding": [0.3] * 1536}
        ]}
    ))
    
    embeddings = await embedding_service.generate_embeddings_batch(texts)
    assert len(embeddings) == 3
    assert all(len(e) == 1536 for e in embeddings)
```

---

## 10. Full Implementation Code

### Complete RAG Setup Script

```bash
#!/bin/bash
# setup-rag.sh — One-command RAG setup

set -e

echo "=== DataMonks RAG Pipeline Setup ==="

# 1. Verify pgvector
echo "[1/6] Verifying pgvector extension..."
docker exec -it datamonks-db psql -U datamonks -d datamonks -c "CREATE EXTENSION IF NOT EXISTS vector;"

# 2. Add embedding columns
echo "[2/6] Adding embedding columns..."
docker exec -i datamonks-db psql -U datamonks -d datamonks < sql/01_add_embedding_columns.sql

# 3. Create indexes
echo "[3/6] Creating HNSW indexes..."
docker exec -i datamonks-db psql -U datamonks -d datamonks < sql/02_create_rag_indexes.sql

# 4. Create search functions
echo "[4/6] Creating search functions..."
docker exec -i datamonks-db psql -U datamonks -d datamonks < sql/03_create_search_functions.sql

# 5. Verify setup
echo "[5/6] Verifying setup..."
docker exec -it datamonks-db psql -U datamonks -d datamonks -c "
SELECT 
    column_name, 
    data_type 
FROM information_schema.columns 
WHERE table_name = 'products' 
  AND column_name IN ('embedding', 'search_vector');
"

# 6. Test search
echo "[6/6] Testing hybrid search..."
docker exec -it datamonks-db psql -U datamonks -d datamonks -c "
SELECT COUNT(*) as product_count FROM products;
"

echo "=== RAG setup complete! ==="
echo "Next steps:"
echo "  1. Set OPENAI_API_KEY in your .env"
echo "  2. Run: python -m app.cli.embeddings generate --tenant-id YOUR_TENANT_ID"
echo "  3. Test search via API: GET /api/v1/products/search?q=coffee"
```

---

> **Next Document:** [06-DEPLOYMENT-GUIDE.md](06-DEPLOYMENT-GUIDE.md) — Step-by-step deployment guide for all environments.
