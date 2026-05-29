"""
DataMonks — Order Tool: create_order(customer_id, items, delivery_info)

Create orders from AI interactions, validate stock, calculate totals,
and return order confirmation.
"""

from __future__ import annotations

import logging
import secrets
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db_session
from app.models.order import Cart, CartItem, Order, OrderItem, OrderStatus
from app.models.product import Product

logger = logging.getLogger(__name__)


async def create_order(
    customer_id: str,
    items: List[Dict[str, Any]],
    tenant_id: str,
    delivery_address: Optional[str] = None,
    delivery_lat: Optional[float] = None,
    delivery_lon: Optional[float] = None,
    delivery_notes: Optional[str] = None,
    fulfillment_type: str = "delivery",
    channel: str = "whatsapp",
    notes: Optional[str] = None,
    db: Optional[AsyncSession] = None,
) -> Dict[str, Any]:
    """Create a new order.

    Args:
        customer_id: Customer UUID
        items: [{"product_id": str, "quantity": int, "unit_price": float}, ...]
        tenant_id: Tenant UUID
        delivery_address: Delivery address text
        delivery_lat: Delivery latitude
        delivery_lon: Delivery longitude
        delivery_notes: Extra delivery instructions
        fulfillment_type: 'delivery', 'pickup', or 'dine_in'
        channel: Source channel (whatsapp, instagram, etc.)
        notes: Customer notes

    Returns:
        {"success": bool, "order_id": str, "order_number": str,
         "total_kes": float, "items": [...], "message": str}
    """
    need_close = db is None
    if db is None:
        db = await get_db_session().__aenter__()

    try:
        tenant_uuid = uuid.UUID(tenant_id)
        customer_uuid = uuid.UUID(customer_id)

        # Generate order number
        tenant_short = tenant_id[:4]
        timestamp = datetime.now(timezone.utc).strftime("%Y%m%d%H%M")
        random_suffix = secrets.token_hex(2).upper()
        order_number = f"ORD-{tenant_short}-{timestamp}-{random_suffix}"

        # Validate items and calculate totals
        order_items = []
        subtotal = 0.0
        validation_errors = []

        for item in items:
            product_id = item.get("product_id")
            quantity = item.get("quantity", 1)
            unit_price = item.get("unit_price")

            if not product_id:
                validation_errors.append("Missing product_id in item")
                continue

            # Look up product
            result = await db.execute(
                select(Product).where(
                    Product.id == uuid.UUID(product_id),
                    Product.tenant_id == tenant_uuid,
                )
            )
            product = result.scalar_one_or_none()

            if not product:
                validation_errors.append(f"Product {product_id} not found")
                continue

            # Check stock
            if product.track_inventory and product.quantity < quantity:
                validation_errors.append(
                    f"Insufficient stock for {product.name}: "
                    f"requested {quantity}, available {product.quantity}"
                )
                continue

            # Use provided price or current product price
            price = unit_price or float(product.price_kes or 0)
            item_total = price * quantity
            subtotal += item_total

            order_items.append({
                "product_id": product_id,
                "product_name": product.name,
                "product_sku": product.sku,
                "quantity": quantity,
                "unit_price_kes": price,
                "total_price_kes": item_total,
                "attributes": item.get("attributes", {}),
            })

        if validation_errors:
            return {
                "success": False,
                "errors": validation_errors,
                "order_id": None,
                "order_number": None,
            }

        if not order_items:
            return {
                "success": False,
                "errors": ["No valid items in order"],
                "order_id": None,
                "order_number": None,
            }

        # Calculate totals
        delivery_fee = 200.0 if fulfillment_type == "delivery" and delivery_address else 0.0
        total = subtotal + delivery_fee

        # Create order
        order = Order(
            tenant_id=tenant_uuid,
            customer_id=customer_uuid,
            order_number=order_number,
            status=OrderStatus.DRAFT.value,
            source_channel=channel,
            fulfillment_type=fulfillment_type,
            delivery_address=delivery_address,
            delivery_lat=delivery_lat,
            delivery_lon=delivery_lon,
            delivery_notes=delivery_notes,
            subtotal_kes=subtotal,
            delivery_fee_kes=delivery_fee,
            total_kes=total,
            customer_notes=notes,
        )
        db.add(order)
        await db.flush()

        # Create order items
        for item_data in order_items:
            order_item = OrderItem(
                tenant_id=tenant_uuid,
                order_id=order.id,
                product_id=uuid.UUID(item_data["product_id"]),
                product_name=item_data["product_name"],
                product_sku=item_data["product_sku"],
                quantity=item_data["quantity"],
                unit_price_kes=item_data["unit_price_kes"],
                total_price_kes=item_data["total_price_kes"],
                attributes=item_data["attributes"],
            )
            db.add(order_item)

        await db.commit()

        # Format response
        items_summary = "\n".join(
            f"• {i['product_name']} x{i['quantity']} — KES {i['total_price_kes']:,.2f}"
            for i in order_items
        )

        return {
            "success": True,
            "order_id": str(order.id),
            "order_number": order_number,
            "total_kes": total,
            "subtotal_kes": subtotal,
            "delivery_fee_kes": delivery_fee,
            "item_count": sum(i["quantity"] for i in order_items),
            "items": order_items,
            "message": (
                f"✅ Order created!\n\n"
                f"Order: *{order_number}*\n"
                f"{items_summary}\n\n"
                f"💰 Total: *KES {total:,.2f}*\n\n"
                f"I'll send you an M-Pesa payment prompt now. Once confirmed, "
                f"we'll start preparing your order!"
            ),
        }

    except Exception as exc:
        logger.error("Order creation failed: %s", exc)
        return {
            "success": False,
            "errors": [str(exc)],
            "order_id": None,
            "order_number": None,
        }
    finally:
        if need_close:
            await db.close()


async def get_cart_summary(
    customer_id: str,
    tenant_id: str,
    db: AsyncSession,
) -> Dict[str, Any]:
    """Get the current cart for a customer."""
    result = await db.execute(
        select(Cart).where(
            Cart.customer_id == uuid.UUID(customer_id),
            Cart.tenant_id == uuid.UUID(tenant_id),
        )
    )
    cart = result.scalar_one_or_none()

    if not cart or not cart.items:
        return {
            "has_cart": False,
            "item_count": 0,
            "total_kes": 0.0,
            "items": [],
        }

    return {
        "has_cart": True,
        "item_count": cart.item_count,
        "total_kes": cart.total_kes,
        "items": [item.to_dict() for item in cart.items],
        "is_expired": cart.is_expired,
    }
