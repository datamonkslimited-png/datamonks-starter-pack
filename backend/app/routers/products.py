"""
DataMonks — Product Router

CRUD for products with full-text search and vector similarity search via pgvector.
"""

from __future__ import annotations

import logging
import uuid
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import desc, func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import TenantUser, get_current_user, requires_role, UserRole
from app.models.product import EMBEDDING_DIMENSION, Product, ProductCategory

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/products", tags=["Products"])

# ── Schemas ──────────────────────────────────────────────────────────────────


class ProductCreate(BaseModel):
    name: str = Field(..., min_length=1, max_length=255)
    description: Optional[str] = None
    short_description: Optional[str] = None
    sku: Optional[str] = None
    price_kes: float = Field(..., gt=0)
    compare_at_price_kes: Optional[float] = None
    cost_kes: Optional[float] = None
    quantity: int = Field(default=0, ge=0)
    category_id: Optional[str] = None
    image_urls: List[str] = Field(default_factory=list)
    attributes: Dict[str, Any] = Field(default_factory=dict)
    tags: List[str] = Field(default_factory=list)
    is_visible: bool = True
    is_featured: bool = False


class ProductUpdate(BaseModel):
    name: Optional[str] = None
    description: Optional[str] = None
    price_kes: Optional[float] = None
    quantity: Optional[int] = None
    is_visible: Optional[bool] = None
    is_featured: Optional[bool] = None
    category_id: Optional[str] = None
    image_urls: Optional[List[str]] = None
    attributes: Optional[Dict[str, Any]] = None
    tags: Optional[List[str]] = None


class ProductSearchParams:
    def __init__(
        self,
        q: Optional[str] = None,
        category_id: Optional[str] = None,
        min_price: Optional[float] = None,
        max_price: Optional[float] = None,
        in_stock: Optional[bool] = None,
        is_featured: Optional[bool] = None,
        tags: Optional[List[str]] = None,
        page: int = Query(1, ge=1),
        page_size: int = Query(20, ge=1, le=100),
        sort_by: str = Query("created_at", regex="^(name|price_kes|created_at|order_count)$"),
        sort_order: str = Query("desc", regex="^(asc|desc)$"),
    ):
        self.q = q
        self.category_id = category_id
        self.min_price = min_price
        self.max_price = max_price
        self.in_stock = in_stock
        self.is_featured = is_featured
        self.tags = tags
        self.page = page
        self.page_size = page_size
        self.sort_by = sort_by
        self.sort_order = sort_order


# ── CRUD endpoints ───────────────────────────────────────────────────────────


@router.get("")
async def list_products(
    params: ProductSearchParams = Depends(),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """List products with filtering, sorting, and pagination."""
    query = select(Product).where(
        Product.tenant_id == uuid.UUID(user.tenant_id)
    )

    # Text search (name, description, sku, tags)
    if params.q:
        search = f"%{params.q}%"
        query = query.where(
            (Product.name.ilike(search))
            | (Product.description.ilike(search))
            | (Product.sku.ilike(search))
        )

    if params.category_id:
        query = query.where(
            Product.category_id == uuid.UUID(params.category_id)
        )
    if params.min_price is not None:
        query = query.where(Product.price_kes >= params.min_price)
    if params.max_price is not None:
        query = query.where(Product.price_kes <= params.max_price)
    if params.in_stock is not None:
        if params.in_stock:
            query = query.where(Product.quantity > 0)
        else:
            query = query.where(Product.quantity <= 0)
    if params.is_featured is not None:
        query = query.where(Product.is_featured == params.is_featured)
    if params.tags:
        # Simple overlap check — refine for production
        for tag in params.tags:
            query = query.where(Product.tags.contains([tag]))

    # Count
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar() or 0

    # Sort
    sort_col = {
        "name": Product.name,
        "price_kes": Product.price_kes,
        "created_at": Product.created_at,
        "order_count": Product.order_count,
    }[params.sort_by]
    if params.sort_order == "desc":
        sort_col = desc(sort_col)
    query = query.order_by(sort_col)

    # Paginate
    query = (
        query.offset((params.page - 1) * params.page_size)
        .limit(params.page_size)
    )

    result = await db.execute(query)
    products = result.scalars().all()

    return {
        "items": [p.to_dict() for p in products],
        "total": total,
        "page": params.page,
        "page_size": params.page_size,
        "pages": (total + params.page_size - 1) // params.page_size,
    }


@router.get("/search/semantic")
async def semantic_search(
    q: str = Query(..., min_length=1, max_length=500),
    limit: int = Query(10, ge=1, le=50),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Semantic product search using pgvector similarity.

    Requires embeddings to be pre-computed for products.
    Falls back to text search if no embeddings available.
    """
    # Generate embedding for the query using OpenAI
    try:
        query_embedding = await _get_query_embedding(q)
    except Exception as exc:
        logger.warning("Embedding generation failed, falling back to text search: %s", exc)
        # Fall back to text search
        result = await db.execute(
            select(Product).where(
                Product.tenant_id == uuid.UUID(user.tenant_id),
                Product.name.ilike(f"%{q}%"),
            ).limit(limit)
        )
        products = result.scalars().all()
        return {
            "results": [p.to_dict() for p in products],
            "method": "text_fallback",
            "query": q,
        }

    # pgvector cosine similarity search
    embedding_str = "[" + ",".join(str(v) for v in query_embedding) + "]"
    sql = text(f"""
        SELECT p.*, (p.embedding <=> :embedding::vector) AS distance
        FROM products p
        WHERE p.tenant_id = :tenant_id
          AND p.embedding IS NOT NULL
        ORDER BY p.embedding <=> :embedding::vector
        LIMIT :limit
    """)

    result = await db.execute(
        sql,
        {
            "embedding": embedding_str,
            "tenant_id": str(user.tenant_id),
            "limit": limit,
        },
    )
    rows = result.mappings().all()

    return {
        "results": [
            {
                "product": dict(row),
                "distance": row["distance"],
                "similarity": 1.0 - float(row["distance"]),
            }
            for row in rows
        ],
        "method": "semantic",
        "query": q,
    }


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_product(
    data: ProductCreate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> Dict[str, Any]:
    """Create a new product."""
    # Generate slug
    import re

    slug = re.sub(r"[^a-z0-9]+", "-", data.name.lower()).strip("-")

    # Check SKU uniqueness
    if data.sku:
        existing = await db.execute(
            select(Product).where(
                Product.tenant_id == uuid.UUID(user.tenant_id),
                Product.sku == data.sku,
            )
        )
        if existing.scalar_one_or_none():
            raise HTTPException(status_code=400, detail="SKU already exists")

    product = Product(
        tenant_id=uuid.UUID(user.tenant_id),
        name=data.name,
        slug=slug,
        sku=data.sku,
        description=data.description,
        short_description=data.short_description,
        price_kes=data.price_kes,
        compare_at_price_kes=data.compare_at_price_kes,
        cost_kes=data.cost_kes,
        quantity=data.quantity,
        category_id=uuid.UUID(data.category_id) if data.category_id else None,
        image_urls=data.image_urls,
        attributes=data.attributes,
        tags=data.tags,
        is_visible=data.is_visible,
        is_featured=data.is_featured,
    )

    db.add(product)
    await db.commit()
    await db.refresh(product)

    return product.to_dict()


@router.get("/{product_id}")
async def get_product(
    product_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get a single product by ID."""
    result = await db.execute(
        select(Product).where(
            Product.id == uuid.UUID(product_id),
            Product.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    product = result.scalar_one_or_none()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    return product.to_dict()


@router.patch("/{product_id}")
async def update_product(
    product_id: str,
    data: ProductUpdate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> Dict[str, Any]:
    """Update a product."""
    result = await db.execute(
        select(Product).where(
            Product.id == uuid.UUID(product_id),
            Product.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    product = result.scalar_one_or_none()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    update_data = data.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        if field == "category_id" and value:
            value = uuid.UUID(value)
        setattr(product, field, value)

    await db.commit()
    await db.refresh(product)

    return product.to_dict()


@router.delete("/{product_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_product(
    product_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.TENANT_ADMIN)),
) -> None:
    """Delete a product (admin only)."""
    result = await db.execute(
        select(Product).where(
            Product.id == uuid.UUID(product_id),
            Product.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    product = result.scalar_one_or_none()

    if not product:
        raise HTTPException(status_code=404, detail="Product not found")

    await db.delete(product)
    await db.commit()


# ── Helpers ──────────────────────────────────────────────────────────────────


async def _get_query_embedding(text: str) -> List[float]:
    """Generate embedding for a search query using OpenAI API."""
    from openai import AsyncOpenAI

    client = AsyncOpenAI()
    response = await client.embeddings.create(
        input=text,
        model="text-embedding-3-small",
    )
    return response.data[0].embedding
