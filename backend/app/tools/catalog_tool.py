"""
DataMonks — Catalog Tool: search_catalog(query, filters)

Search for products by name, description, category, price range, or tags.
Returns matching products sorted by relevance.
"""

from __future__ import annotations

import logging
import uuid
from typing import Any, Dict, List, Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db_session
from app.models.product import Product

logger = logging.getLogger(__name__)


async def search_catalog(
    query: str,
    tenant_id: str,
    category: Optional[str] = None,
    price_min: Optional[float] = None,
    price_max: Optional[float] = None,
    in_stock_only: bool = True,
    max_results: int = 10,
    db: Optional[AsyncSession] = None,
) -> Dict[str, Any]:
    """Search the product catalog.

    Args:
        query: Search text (searches name, description, SKU, tags)
        tenant_id: Tenant UUID string
        category: Optional category filter
        price_min: Minimum price in KES
        price_max: Maximum price in KES
        in_stock_only: If True, only return in-stock items
        max_results: Maximum number of results
        db: Database session (created if not provided)

    Returns:
        {"products": [...], "total_found": int, "query": str}
    """
    need_close = db is None
    if db is None:
        db = await get_db_session().__aenter__()

    try:
        search_term = f"%{query}%"

        sql = select(Product).where(
            Product.tenant_id == uuid.UUID(tenant_id),
            Product.is_visible == True,
            (
                Product.name.ilike(search_term)
                | Product.description.ilike(search_term)
                | Product.sku.ilike(search_term)
            ),
        )

        if category:
            # Join with category or filter by category_id
            sql = sql.where(Product.tags.contains([category]))

        if price_min is not None:
            sql = sql.where(Product.price_kes >= price_min)
        if price_max is not None:
            sql = sql.where(Product.price_kes <= price_max)

        if in_stock_only:
            sql = sql.where(Product.quantity > 0)

        sql = sql.order_by(Product.order_count.desc()).limit(max_results)

        result = await db.execute(sql)
        products = result.scalars().all()

        product_list = []
        for product in products:
            product_list.append({
                "id": str(product.id),
                "name": product.name,
                "description": product.short_description or product.description,
                "price_kes": float(product.price_kes) if product.price_kes else 0,
                "original_price_kes": (
                    float(product.compare_at_price_kes)
                    if product.compare_at_price_kes
                    else None
                ),
                "quantity": product.quantity,
                "sku": product.sku,
                "images": product.image_urls or [],
                "tags": product.tags or [],
                "attributes": product.attributes or {},
                "in_stock": product.is_in_stock,
                "discount_percent": product.discount_percent,
            })

        return {
            "products": product_list,
            "total_found": len(product_list),
            "query": query,
            "filters": {
                "category": category,
                "price_min": price_min,
                "price_max": price_max,
                "in_stock_only": in_stock_only,
            },
        }

    except Exception as exc:
        logger.error("Catalog search failed: %s", exc)
        return {
            "products": [],
            "total_found": 0,
            "query": query,
            "error": str(exc),
        }
    finally:
        if need_close:
            await db.close()


# ── Quick lookup helpers ─────────────────────────────────────────────────────


async def get_product_by_id(
    product_id: str,
    tenant_id: str,
    db: AsyncSession,
) -> Optional[Dict[str, Any]]:
    """Get a single product by ID."""
    result = await db.execute(
        select(Product).where(
            Product.id == uuid.UUID(product_id),
            Product.tenant_id == uuid.UUID(tenant_id),
        )
    )
    product = result.scalar_one_or_none()
    if not product:
        return None
    return {
        "id": str(product.id),
        "name": product.name,
        "price_kes": float(product.price_kes) if product.price_kes else 0,
        "quantity": product.quantity,
        "in_stock": product.is_in_stock,
    }


async def get_products_by_ids(
    product_ids: List[str],
    tenant_id: str,
    db: AsyncSession,
) -> List[Dict[str, Any]]:
    """Get multiple products by their IDs."""
    from sqlalchemy import or_

    uuids = [uuid.UUID(pid) for pid in product_ids]
    result = await db.execute(
        select(Product).where(
            Product.tenant_id == uuid.UUID(tenant_id),
            or_(*[Product.id == uid for uid in uuids]),
        )
    )
    products = result.scalars().all()
    return [
        {
            "id": str(p.id),
            "name": p.name,
            "price_kes": float(p.price_kes) if p.price_kes else 0,
            "quantity": p.quantity,
            "in_stock": p.is_in_stock,
        }
        for p in products
    ]
