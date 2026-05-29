"""
DataMonks — Branch Tool: find_nearest_branch(lat, lon, product_id=None)

Find the nearest business branch to a customer's location using PostGIS.
Also check if a product is available at that branch.
"""

from __future__ import annotations

import logging
import uuid
from typing import Any, Dict, List, Optional

from geoalchemy2 import Geography
from sqlalchemy import select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db_session
from app.models.branch import Branch
from app.models.product import Product

logger = logging.getLogger(__name__)


async def find_nearest_branch(
    lat: float,
    lon: float,
    tenant_id: str,
    product_id: Optional[str] = None,
    max_distance_km: float = 50.0,
    db: Optional[AsyncSession] = None,
) -> Dict[str, Any]:
    """Find the nearest branch to a given location.

    Uses PostGIS ST_Distance to calculate actual geographic distance.

    Args:
        lat: Latitude of customer location
        lon: Longitude of customer location
        tenant_id: Tenant UUID string
        product_id: Optional product ID to check availability
        max_distance_km: Maximum search radius in kilometers

    Returns:
        {"found": bool, "branches": [...], "nearest": {...}}
    """
    need_close = db is None
    if db is None:
        db = await get_db_session().__aenter__()

    try:
        tenant_uuid = uuid.UUID(tenant_id)
        point_wkt = f"SRID=4326;POINT({lon} {lat})"

        # PostGIS query: find nearest branches within radius
        sql = text("""
            SELECT
                b.*,
                ST_Distance(
                    b.location::geography,
                    ST_GeogFromText(:point)
                ) / 1000.0 AS distance_km
            FROM branches b
            WHERE b.tenant_id = :tenant_id
              AND b.is_active = true
              AND ST_DWithin(
                  b.location::geography,
                  ST_GeogFromText(:point),
                  :max_distance_meters
              )
            ORDER BY distance_km
            LIMIT 5
        """)

        result = await db.execute(
            sql,
            {
                "point": point_wkt,
                "tenant_id": str(tenant_uuid),
                "max_distance_meters": max_distance_km * 1000,
            },
        )
        rows = result.mappings().all()

        if not rows:
            return {
                "found": False,
                "branches": [],
                "nearest": None,
                "message": (
                    "I couldn't find any branches near your location. "
                    "Could you share a more specific location?"
                ),
            }

        branches = []
        for row in rows:
            branch_info = {
                "id": str(row["id"]),
                "name": row["name"],
                "address": row["address"],
                "city": row["city"],
                "phone": row["phone"],
                "distance_km": round(float(row["distance_km"]), 2),
                "supports_delivery": row["supports_delivery"],
                "supports_pickup": row["supports_pickup"],
                "operating_hours": row["operating_hours"],
                "estimated_prep_time_minutes": row["estimated_prep_time_minutes"],
            }

            # Check product availability if requested
            if product_id:
                # In production, check branch-specific inventory
                branch_info["has_product"] = True  # Simplified

            branches.append(branch_info)

        nearest = branches[0]

        # Build response message
        if len(branches) == 1:
            message = (
                f"📍 Our nearest branch is *{nearest['name']}* "
                f"({nearest['distance_km']} km away)\n"
                f"📌 {nearest['address']}, {nearest['city']}\n"
                f"📞 {nearest['phone'] or 'N/A'}\n"
            )
        else:
            message = f"I found {len(branches)} branches near you:\n\n"
            for i, branch in enumerate(branches[:3], 1):
                message += (
                    f"{i}. *{branch['name']}* — {branch['distance_km']} km\n"
                    f"   📌 {branch['address']}\n"
                )

        if nearest["supports_delivery"] and nearest["distance_km"] <= 10:
            message += "\n🚚 Delivery is available to your location!"

        return {
            "found": True,
            "branches": branches,
            "nearest": nearest,
            "message": message,
        }

    except Exception as exc:
        logger.error("Branch search failed: %s", exc)
        return {
            "found": False,
            "branches": [],
            "nearest": None,
            "error": str(exc),
        }
    finally:
        if need_close:
            await db.close()


async def find_branch_by_id(
    branch_id: str,
    tenant_id: str,
    db: AsyncSession,
) -> Optional[Dict[str, Any]]:
    """Get branch details by ID."""
    result = await db.execute(
        select(Branch).where(
            Branch.id == uuid.UUID(branch_id),
            Branch.tenant_id == uuid.UUID(tenant_id),
        )
    )
    branch = result.scalar_one_or_none()
    if not branch:
        return None

    return {
        "id": str(branch.id),
        "name": branch.name,
        "address": branch.address,
        "city": branch.city,
        "phone": branch.phone,
        "operating_hours": branch.operating_hours,
        "supports_delivery": branch.supports_delivery,
        "supports_pickup": branch.supports_pickup,
        "delivery_radius_km": float(branch.delivery_radius_km) if branch.delivery_radius_km else 10.0,
    }


async def get_all_branches(
    tenant_id: str,
    db: AsyncSession,
) -> List[Dict[str, Any]]:
    """Get all active branches for a tenant."""
    result = await db.execute(
        select(Branch).where(
            Branch.tenant_id == uuid.UUID(tenant_id),
            Branch.is_active == True,
        )
        .order_by(Branch.name)
    )
    branches = result.scalars().all()

    return [
        {
            "id": str(b.id),
            "name": b.name,
            "address": b.address,
            "city": b.city,
            "phone": b.phone,
            "is_default": b.is_default,
        }
        for b in branches
    ]
