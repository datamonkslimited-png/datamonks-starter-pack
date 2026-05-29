"""
DataMonks — Order Router

CRUD for orders with tenant-scoped queries and state machine.
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import TenantUser, get_current_user, requires_role, UserRole, tenant_filter
from app.models.order import Order, OrderItem, OrderStatus

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/orders", tags=["Orders"])

# ── Schemas ──────────────────────────────────────────────────────────────────


class OrderItemCreate(BaseModel):
    product_id: str
    quantity: int = Field(..., ge=1)
    unit_price_kes: float = Field(..., gt=0)
    attributes: Optional[Dict[str, Any]] = None


class OrderCreate(BaseModel):
    customer_id: str
    items: List[OrderItemCreate] = Field(..., min_length=1)
    fulfillment_type: str = "delivery"
    delivery_address: Optional[str] = None
    delivery_lat: Optional[float] = None
    delivery_lon: Optional[float] = None
    delivery_notes: Optional[str] = None
    payment_method: str = "mpesa"
    customer_notes: Optional[str] = None
    subtotal_kes: float = 0
    delivery_fee_kes: float = 0
    discount_kes: float = 0


class OrderStatusUpdate(BaseModel):
    status: OrderStatus
    notes: Optional[str] = None


class OrderListParams:
    def __init__(
        self,
        status: Optional[OrderStatus] = None,
        customer_id: Optional[str] = None,
        channel: Optional[str] = None,
        date_from: Optional[datetime] = None,
        date_to: Optional[datetime] = None,
        search: Optional[str] = None,
        page: int = Query(1, ge=1),
        page_size: int = Query(20, ge=1, le=100),
    ):
        self.status = status
        self.customer_id = customer_id
        self.channel = channel
        self.date_from = date_from
        self.date_to = date_to
        self.search = search
        self.page = page
        self.page_size = page_size


# ── CRUD endpoints ───────────────────────────────────────────────────────────


@router.get("")
async def list_orders(
    params: OrderListParams = Depends(),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """List orders for the current tenant (with pagination and filters)."""
    query = select(Order).where(Order.tenant_id == uuid.UUID(user.tenant_id))

    if params.status:
        query = query.where(Order.status == params.status.value)
    if params.customer_id:
        query = query.where(Order.customer_id == uuid.UUID(params.customer_id))
    if params.channel:
        query = query.where(Order.source_channel == params.channel)
    if params.date_from:
        query = query.where(Order.created_at >= params.date_from)
    if params.date_to:
        query = query.where(Order.created_at <= params.date_to)
    if params.search:
        query = query.where(
            Order.order_number.ilike(f"%{params.search}%")
        )

    # Count total
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar() or 0

    # Paginate
    query = (
        query.order_by(desc(Order.created_at))
        .offset((params.page - 1) * params.page_size)
        .limit(params.page_size)
    )

    result = await db.execute(query)
    orders = result.scalars().all()

    return {
        "items": [order.to_dict() for order in orders],
        "total": total,
        "page": params.page,
        "page_size": params.page_size,
        "pages": (total + params.page_size - 1) // params.page_size,
    }


@router.post("", status_code=status.HTTP_201_CREATED)
async def create_order(
    data: OrderCreate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> Dict[str, Any]:
    """Create a new order (typically called by AI or dashboard)."""
    # Generate order number: ORD-{tenant_short}-{timestamp}-{random}
    import secrets

    tenant_short = str(user.tenant_id)[:4]
    timestamp = datetime.now(timezone.utc).strftime("%Y%m%d%H%M")
    random_suffix = secrets.token_hex(2).upper()
    order_number = f"ORD-{tenant_short}-{timestamp}-{random_suffix}"

    # Calculate totals
    subtotal = data.subtotal_kes or sum(
        item.quantity * item.unit_price_kes for item in data.items
    )
    total = subtotal + data.delivery_fee_kes - data.discount_kes

    order = Order(
        tenant_id=uuid.UUID(user.tenant_id),
        customer_id=uuid.UUID(data.customer_id),
        order_number=order_number,
        status=OrderStatus.DRAFT.value,
        source_channel="dashboard",
        fulfillment_type=data.fulfillment_type,
        delivery_address=data.delivery_address,
        delivery_lat=data.delivery_lat,
        delivery_lon=data.delivery_lon,
        delivery_notes=data.delivery_notes,
        payment_method=data.payment_method,
        customer_notes=data.customer_notes,
        subtotal_kes=subtotal,
        delivery_fee_kes=data.delivery_fee_kes,
        discount_kes=data.discount_kes,
        total_kes=total,
    )

    db.add(order)
    await db.flush()

    # Add line items
    for item_data in data.items:
        order_item = OrderItem(
            tenant_id=uuid.UUID(user.tenant_id),
            order_id=order.id,
            product_id=uuid.UUID(item_data.product_id) if item_data.product_id else None,
            product_name="Product",  # resolved from product lookup
            quantity=item_data.quantity,
            unit_price_kes=item_data.unit_price_kes,
            total_price_kes=item_data.quantity * item_data.unit_price_kes,
            attributes=item_data.attributes or {},
        )
        db.add(order_item)

    await db.commit()
    await db.refresh(order)

    logger.info("Order %s created by %s", order_number, user.user_id)
    return order.to_dict()


@router.get("/{order_id}")
async def get_order(
    order_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get a single order by ID."""
    result = await db.execute(
        select(Order).where(
            Order.id == uuid.UUID(order_id),
            Order.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    order = result.scalar_one_or_none()

    if not order:
        raise HTTPException(status_code=404, detail="Order not found")

    return order.to_dict()


@router.patch("/{order_id}/status")
async def update_order_status(
    order_id: str,
    update: OrderStatusUpdate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> Dict[str, Any]:
    """Update order status (with state machine validation)."""
    result = await db.execute(
        select(Order).where(
            Order.id == uuid.UUID(order_id),
            Order.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    order = result.scalar_one_or_none()

    if not order:
        raise HTTPException(status_code=404, detail="Order not found")

    try:
        order.transition(update.status, by=user.user_id)
        if update.notes:
            order.internal_notes = (order.internal_notes or "") + f"\n[{datetime.now(timezone.utc).isoformat()}] {update.notes}"
        await db.commit()
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc

    return order.to_dict()


@router.delete("/{order_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_order(
    order_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.TENANT_ADMIN)),
) -> None:
    """Delete an order (admin only)."""
    result = await db.execute(
        select(Order).where(
            Order.id == uuid.UUID(order_id),
            Order.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    order = result.scalar_one_or_none()

    if not order:
        raise HTTPException(status_code=404, detail="Order not found")

    await db.delete(order)
    await db.commit()
