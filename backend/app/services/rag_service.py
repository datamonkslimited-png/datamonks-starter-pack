"""
DataMonks — RAG (Retrieval-Augmented Generation) Service

- Generate embeddings for products using OpenAI
- Semantic search with pgvector
- Hybrid search: exact match first, then semantic, then AI reasoning
- Index tenant catalog data
"""

from __future__ import annotations

import logging
import uuid
from typing import Any, Dict, List, Optional

import httpx
from openai import AsyncOpenAI
from sqlalchemy import select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.models.product import EMBEDDING_DIMENSION, Product

logger = logging.getLogger(__name__)


class RAGService:
    """Retrieval-Augmented Generation for product catalog search.

    Hybrid approach:
    1. Exact text match (name, SKU, tags) — fastest, highest precision
    2. Semantic similarity via pgvector — catches synonyms, related concepts
    3. AI reasoning — only when needed, most expensive
    """

    def __init__(self):
        self.openai = AsyncOpenAI()
        self.embedding_model = "text-embedding-3-small"

    # ── Embedding generation ───────────────────────────────────────────────────

    async def generate_embedding(self, text: str) -> List[float]:
        """Generate an embedding vector for a text string."""
        # Truncate to fit token limits
        text = text[:8000]

        response = await self.openai.embeddings.create(
            input=text,
            model=self.embedding_model,
        )
        return response.data[0].embedding

    async def generate_product_embedding(self, product: Product) -> List[float]:
        """Generate embedding for a product from its name, description, and tags."""
        text_parts = [product.name]
        if product.description:
            text_parts.append(product.description)
        if product.short_description:
            text_parts.append(product.short_description)
        if product.tags:
            text_parts.append(" ".join(product.tags))
        if product.attributes:
            text_parts.append(" ".join(f"{k}: {v}" for k, v in product.attributes.items()))

        text = " | ".join(text_parts)
        return await self.generate_embedding(text)

    # ── Indexing ───────────────────────────────────────────────────────────────

    async def index_product(self, db: AsyncSession, product: Product) -> bool:
        """Generate and store embedding for a single product."""
        try:
            embedding = await self.generate_product_embedding(product)

            embedding_str = "[" + ",".join(str(v) for v in embedding) + "]"

            await db.execute(
                text(
                    """
                    UPDATE products
                    SET embedding = :embedding::vector,
                        embedding_updated_at = NOW()
                    WHERE id = :product_id
                    """
                ),
                {
                    "embedding": embedding_str,
                    "product_id": str(product.id),
                },
            )
            await db.commit()

            logger.debug("Indexed product %s embedding", product.id)
            return True

        except Exception as exc:
            logger.error("Failed to index product %s: %s", product.id, exc)
            return False

    async def index_all_products(
        self, db: AsyncSession, tenant_id: str
    ) -> Dict[str, Any]:
        """Generate embeddings for all products in a tenant's catalog.

        Returns summary of indexing results.
        """
        result = await db.execute(
            select(Product).where(
                Product.tenant_id == uuid.UUID(tenant_id),
                Product.is_visible == True,
            )
        )
        products = result.scalars().all()

        indexed = 0
        failed = 0

        for product in products:
            success = await self.index_product(db, product)
            if success:
                indexed += 1
            else:
                failed += 1

        return {
            "total_products": len(products),
            "indexed": indexed,
            "failed": failed,
        }

    # ── Search methods ─────────────────────────────────────────────────────────

    async def exact_text_search(
        self,
        db: AsyncSession,
        tenant_id: str,
        query: str,
        limit: int = 10,
    ) -> List[Dict[str, Any]]:
        """Stage 1: Exact text search on name, SKU, description, tags."""
        search = f"%{query}%"

        result = await db.execute(
            select(Product).where(
                Product.tenant_id == uuid.UUID(tenant_id),
                Product.is_visible == True,
                (
                    Product.name.ilike(search)
                    | Product.description.ilike(search)
                    | Product.sku.ilike(search)
                ),
            )
            .limit(limit)
        )
        products = result.scalars().all()

        return [
            {
                "product": product.to_dict(),
                "match_type": "exact_text",
                "score": 1.0,
            }
            for product in products
        ]

    async def semantic_search(
        self,
        db: AsyncSession,
        tenant_id: str,
        query: str,
        limit: int = 10,
        min_similarity: float = 0.5,
    ) -> List[Dict[str, Any]]:
        """Stage 2: Semantic search via pgvector cosine similarity."""
        try:
            query_embedding = await self.generate_embedding(query)
        except Exception as exc:
            logger.error("Failed to generate query embedding: %s", exc)
            return []

        embedding_str = "[" + ",".join(str(v) for v in query_embedding) + "]"

        # Use cosine distance (1 - cosine similarity)
        # Lower distance = more similar
        max_distance = 1.0 - min_similarity

        sql = text(f"""
            SELECT
                p.*,
                (p.embedding <=> :embedding::vector) AS distance,
                1.0 - (p.embedding <=> :embedding::vector) AS similarity
            FROM products p
            WHERE p.tenant_id = :tenant_id::uuid
              AND p.is_visible = true
              AND p.embedding IS NOT NULL
              AND (p.embedding <=> :embedding::vector) < :max_distance
            ORDER BY p.embedding <=> :embedding::vector
            LIMIT :limit
        """)

        result = await db.execute(
            sql,
            {
                "embedding": embedding_str,
                "tenant_id": tenant_id,
                "max_distance": max_distance,
                "limit": limit,
            },
        )
        rows = result.mappings().all()

        return [
            {
                "product": {
                    "id": str(row["id"]),
                    "name": row["name"],
                    "slug": row["slug"],
                    "sku": row["sku"],
                    "description": row["description"],
                    "price_kes": float(row["price_kes"]) if row["price_kes"] else 0,
                    "quantity": row["quantity"],
                    "image_urls": row["image_urls"] or [],
                    "attributes": row["attributes"] or {},
                    "tags": row["tags"] or [],
                    "is_visible": row["is_visible"],
                },
                "match_type": "semantic",
                "similarity": float(row["similarity"]),
                "distance": float(row["distance"]),
            }
            for row in rows
        ]

    async def hybrid_search(
        self,
        db: AsyncSession,
        tenant_id: str,
        query: str,
        limit: int = 10,
    ) -> List[Dict[str, Any]]:
        """Hybrid search: exact match first, then semantic, deduplicated.

        This is the main search method used by the AI tools.
        """
        # Stage 1: Exact text matches
        exact_results = await self.exact_text_search(
            db, tenant_id, query, limit=limit
        )

        seen_ids = {r["product"]["id"] for r in exact_results}

        # Stage 2: Semantic search (fill remaining slots)
        remaining_slots = limit - len(exact_results)
        semantic_results = []

        if remaining_slots > 0:
            semantic_results = await self.semantic_search(
                db, tenant_id, query, limit=remaining_slots * 2
            )

        # Deduplicate and merge
        for result in semantic_results:
            if result["product"]["id"] not in seen_ids:
                exact_results.append(result)
                seen_ids.add(result["product"]["id"])
                if len(exact_results) >= limit:
                    break

        return exact_results[:limit]

    async def search_with_ai_reasoning(
        self,
        db: AsyncSession,
        tenant_id: str,
        query: str,
        customer_context: Optional[Dict[str, Any]] = None,
    ) -> Dict[str, Any]:
        """Stage 3: Hybrid search + AI reasoning for complex queries.

        Returns search results with an AI-generated explanation.
        """
        from app.services.ai_router import AIRouter

        # Get hybrid results
        results = await self.hybrid_search(db, tenant_id, query, limit=5)

        if not results:
            return {
                "results": [],
                "ai_explanation": "I couldn't find any products matching your request. Could you describe what you're looking for differently?",
                "method": "hybrid+ai",
            }

        # Format for AI
        product_list = "\n".join(
            f"- {r['product']['name']} (KES {r['product']['price_kes']:,.0f}): {r['product'].get('description', '')[:100]}"
            for r in results
        )

        router = AIRouter()
        customer_name = (customer_context or {}).get("name", "Customer")

        reasoning_prompt = (
            f"The customer '{customer_name}' searched for: '{query}'\n\n"
            f"These products matched:\n{product_list}\n\n"
            f"Write a brief, helpful response summarizing the best options and why they match. "
            f"Include prices. Keep it under 150 words."
        )

        try:
            ai_response = await router.route(
                {
                    "message": reasoning_prompt,
                    "customer_id": (customer_context or {}).get("customer_id", ""),
                    "tenant_id": tenant_id,
                    "channel": "internal",
                    "context": {"skip_classification": True},
                }
            )
            explanation = ai_response["response_text"]
        except Exception as exc:
            logger.error("AI reasoning for search failed: %s", exc)
            explanation = f"I found {len(results)} products matching your search. Here they are:"

        return {
            "results": results,
            "ai_explanation": explanation,
            "method": "hybrid+ai",
        }
