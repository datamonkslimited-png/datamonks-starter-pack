"""
DataMonks — Order, OrderItem, Cart, and CartItem models with state machine.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone
from enum import Enum
from typing import TYPE_CHECKING, List, Optional

from sqlalchemy import (
    JSON,
    Column,
    DateTime,
    Enum as SQLEnum,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship, validates

from app.core.database import Base

if TYPE_CHECKING:
    from app.models.customer import Customer
    from app.models.product import Product


# ── Order status enum ────────────────────────────────────────────────────────


class OrderStatus(str, Enum):
    DRAFT = "draft"  # Cart converted to draft order
    PENDING_PAYMENT = "pending_payment"  # Awaiting M-Pesa confirmation
    PAID = "paid"  # Payment confirmed
    CONFIRMED = "confirmed"  # Merchant confirmed
    PROCESSING = "processing"  # Being prepared
    READY = "ready"  # Ready for pickup/dispatch
    SHIPPED = "shipped"  # Out for delivery
    DELIVERED = "delivered"  # Customer received
    CANCELLED = "cancelled"  # Cancelled (by customer or merchant)
    REFUNDED = "refunded"  # Money returned


# ── Valid transitions ────────────────────────────────────────────────────────

ORDER_STATE_TRANSITIONS: dict[OrderStatus, set[OrderStatus]] = {
    OrderStatus.DRAFT: {
        OrderStatus.PENDING_PAYMENT,
        OrderStatus.CONFIRMED,
        OrderStatus.CANCELLED,
    },
    OrderStatus.PENDING_PAYMENT: {
        OrderStatus.PAID,
        OrderStatus.CANCELLED,
    },
    OrderStatus.PAID: {
        OrderStatus.CONFIRMED,
        OrderStatus.PROCESSING,
        OrderStatus.REFUNDED,
    },
    OrderStatus.CONFIRMED: {
        OrderStatus.PROCESSING,
        OrderStatus.READY,
        OrderStatus.CANCELLED,
    },
    OrderStatus.PROCESSING: {
        OrderStatus.READY,
        OrderStatus.SHIPPED,
    },
    OrderStatus.READY: {
        OrderStatus.SHIPPED,
        OrderStatus.DELIVERED,
    },
    OrderStatus.SHIPPED: {
        OrderStatus.DELIVERED,
    },
    OrderStatus.DELIVERED: set(),  # terminal
    OrderStatus.CANCELLED: {
        OrderStatus.REFUNDED,
    },
    OrderStatus.REFUNDED: set(),  # terminal
}


# ── Order ────────────────────────────────────────────────────────────────────


class Order(Base):
    """A customer order created via AI or manually."""

    __tablename__ = "orders"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    customer_id = Column(
        UUID(as_uuid=True),
        ForeignKey("customers.id", ondelete="SET NULL"),
        nullable=False,
        index=True,
    )

    # Order number (human-readable)
    order_number = Column(
        String(20),
        nullable=False,
        unique=True,
        index=True,
    )

    # Status
    status = Column(
        String(30),
        nullable=False,
        default=OrderStatus.DRAFT.value,
    )
    status_history = Column(
        JSON,
        default=list,
        doc='[{"status": "draft", "at": "2024-01-01T00:00:00Z", "by": "ai"}]',
    )

    # Channel that created the order
    source_channel = Column(
        String(20), default="whatsapp"
    )  # whatsapp, instagram, messenger, dashboard

    # Financials
    subtotal_kes = Column(Numeric(12, 2), nullable=False, default=0)
    discount_kes = Column(Numeric(12, 2), default=0)
    delivery_fee_kes = Column(Numeric(12, 2), default=0)
    tax_kes = Column(Numeric(12, 2), default=0)
    total_kes = Column(Numeric(12, 2), nullable=False, default=0)

    # Currency
    currency = Column(String(3), default="KES")

    # Delivery / Pickup
    fulfillment_type = Column(
        String(20), default="delivery"
    )  # delivery, pickup, dine_in
    delivery_address = Column(Text)
    delivery_lat = Column(Numeric(10, 7))
    delivery_lon = Column(Numeric(10, 7))
    delivery_notes = Column(Text)
    delivery_branch_id = Column(
        UUID(as_uuid=True),
        ForeignKey("branches.id", ondelete="SET NULL"),
    )
    estimated_delivery_time = Column(DateTime(timezone=True))

    # Payment
    payment_method = Column(
        String(30), default="mpesa"
    )  # mpesa, card, cash_on_delivery
    payment_status = Column(
        String(20), default="pending"
    )  # pending, paid, failed, refunded
    mpesa_receipt = Column(String(50))
    transaction_id = Column(String(100))
    paid_at = Column(DateTime(timezone=True))

    # Assignment
    assigned_to = Column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
    )

    # Notes
    customer_notes = Column(Text)
    internal_notes = Column(Text)

    # Timestamps
    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )
    updated_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    customer = relationship("Customer", back_populates="orders")
    items = relationship(
        "OrderItem",
        back_populates="order",
        lazy="selectin",
        cascade="all, delete-orphan",
    )

    # ── State machine ──────────────────────────────────────────────────────

    def can_transition_to(self, new_status: OrderStatus) -> bool:
        """Check if a status transition is valid."""
        try:
            current = OrderStatus(self.status)
        except ValueError:
            return False
        allowed = ORDER_STATE_TRANSITIONS.get(current, set())
        return new_status in allowed

    def transition(self, new_status: OrderStatus, by: str = "system") -> None:
        """Attempt a status transition. Raises ValueError if invalid."""
        if not self.can_transition_to(new_status):
            raise ValueError(
                f"Cannot transition from {self.status} to {new_status.value}"
            )
        old_status = self.status
        self.status = new_status.value
        if self.status_history is None:
            self.status_history = []
        self.status_history.append(
            {
                "from": old_status,
                "to": new_status.value,
                "at": datetime.now(timezone.utc).isoformat(),
                "by": by,
            }
        )

    @property
    def total_items(self) -> int:
        return sum(item.quantity for item in self.items) if self.items else 0

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "customer_id": str(self.customer_id),
            "order_number": self.order_number,
            "status": self.status,
            "source_channel": self.source_channel,
            "subtotal_kes": float(self.subtotal_kes) if self.subtotal_kes else 0,
            "discount_kes": float(self.discount_kes) if self.discount_kes else 0,
            "delivery_fee_kes": (
                float(self.delivery_fee_kes) if self.delivery_fee_kes else 0
            ),
            "tax_kes": float(self.tax_kes) if self.tax_kes else 0,
            "total_kes": float(self.total_kes) if self.total_kes else 0,
            "fulfillment_type": self.fulfillment_type,
            "delivery_address": self.delivery_address,
            "payment_status": self.payment_status,
            "mpesa_receipt": self.mpesa_receipt,
            "customer_notes": self.customer_notes,
            "total_items": self.total_items,
            "created_at": self.created_at.isoformat(),
            "updated_at": self.updated_at.isoformat(),
            "items": [item.to_dict() for item in self.items] if self.items else [],
        }


# ── Order Item ───────────────────────────────────────────────────────────────


class OrderItem(Base):
    """Line item within an order."""

    __tablename__ = "order_items"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    order_id = Column(
        UUID(as_uuid=True),
        ForeignKey("orders.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    product_id = Column(
        UUID(as_uuid=True),
        ForeignKey("products.id", ondelete="SET NULL"),
        nullable=True,
    )

    product_name = Column(String(255), nullable=False)
    product_sku = Column(String(100))
    quantity = Column(Integer, nullable=False, default=1)
    unit_price_kes = Column(Numeric(12, 2), nullable=False)
    total_price_kes = Column(Numeric(12, 2), nullable=False)

    # Snapshot of product attributes at order time
    attributes = Column(JSON, default=dict)

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    order = relationship("Order", back_populates="items")
    product = relationship("Product", back_populates="order_items")

    @validates("quantity")
    def validate_quantity(self, key, value):
        if value < 1:
            raise ValueError("Quantity must be at least 1")
        return value

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "product_id": str(self.product_id) if self.product_id else None,
            "product_name": self.product_name,
            "product_sku": self.product_sku,
            "quantity": self.quantity,
            "unit_price_kes": float(self.unit_price_kes),
            "total_price_kes": float(self.total_price_kes),
            "attributes": self.attributes,
        }


# ── Cart ─────────────────────────────────────────────────────────────────────


class Cart(Base):
    """Active shopping cart per customer (one per customer per tenant)."""

    __tablename__ = "carts"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    customer_id = Column(
        UUID(as_uuid=True),
        ForeignKey("customers.id", ondelete="CASCADE"),
        nullable=False,
        unique=True,
        index=True,
    )

    # Expiry
    expires_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc) + timedelta(hours=24),  # type: ignore[name-defined]
    )

    # Source channel
    source_channel = Column(String(20), default="whatsapp")

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )
    updated_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    customer = relationship("Customer", back_populates="carts")
    items = relationship(
        "CartItem",
        back_populates="cart",
        lazy="selectin",
        cascade="all, delete-orphan",
    )

    @property
    def is_expired(self) -> bool:
        return datetime.now(timezone.utc) > self.expires_at

    @property
    def item_count(self) -> int:
        return sum(item.quantity for item in self.items) if self.items else 0

    @property
    def total_kes(self) -> float:
        return (
            sum(
                float(item.quantity) * float(item.unit_price_kes)
                for item in self.items
            )
            if self.items
            else 0.0
        )

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "customer_id": str(self.customer_id),
            "item_count": self.item_count,
            "total_kes": self.total_kes,
            "is_expired": self.is_expired,
            "items": [item.to_dict() for item in self.items] if self.items else [],
        }


# ── Cart Item ────────────────────────────────────────────────────────────────


class CartItem(Base):
    """Line item within a cart."""

    __tablename__ = "cart_items"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    cart_id = Column(
        UUID(as_uuid=True),
        ForeignKey("carts.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    product_id = Column(
        UUID(as_uuid=True),
        ForeignKey("products.id", ondelete="CASCADE"),
        nullable=False,
    )

    quantity = Column(Integer, nullable=False, default=1)
    unit_price_kes = Column(Numeric(12, 2), nullable=False)
    attributes = Column(JSON, default=dict)

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )
    updated_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    cart = relationship("Cart", back_populates="items")
    product = relationship("Product", lazy="selectin")

    @validates("quantity")
    def validate_quantity(self, key, value):
        if value < 1:
            raise ValueError("Cart item quantity must be at least 1")
        return value

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "product_id": str(self.product_id),
            "product_name": self.product.name if self.product else None,
            "quantity": self.quantity,
            "unit_price_kes": float(self.unit_price_kes),
            "total_price_kes": float(self.quantity) * float(self.unit_price_kes),
            "attributes": self.attributes,
        }
