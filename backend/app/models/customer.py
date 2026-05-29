"""
DataMonks — Customer model with PostGIS Point for geolocation.

Customers are the end-users interacting with the AI via WhatsApp/IG/Messenger.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import TYPE_CHECKING, List, Optional

from geoalchemy2 import Geography
from sqlalchemy import (
    JSON,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
    Index,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base

if TYPE_CHECKING:
    from app.models.conversation import Conversation
    from app.models.order import Cart, Order


class Customer(Base):
    """An end-customer who interacts with the business via messaging channels."""

    __tablename__ = "customers"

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

    # Channel identifiers (at least one required)
    whatsapp_number = Column(String(20), index=True)
    instagram_handle = Column(String(100), index=True)
    messenger_id = Column(String(100), index=True)

    # Unified profile
    name = Column(String(200))
    email = Column(String(255), index=True)
    phone = Column(String(20), index=True)
    language = Column(String(10), default="en")

    # Location (PostGIS)
    location = Column(
        Geography(geometry_type="POINT", srid=4326),
        nullable=True,
        doc="Customer's last known lat/lon location.",
    )
    address_text = Column(Text)
    city = Column(String(100))
    country = Column(String(100), default="Kenya")

    # Segmentation
    tags = Column(JSON, default=list)  # ["vip", "repeat", "new"]
    notes = Column(Text)

    # Behaviour
    total_orders = Column(Integer, default=0)
    total_spent_kes = Column(Numeric(12, 2), default=0)
    last_order_at = Column(DateTime(timezone=True))
    first_contact_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
    )
    last_contact_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
    )

    # Preferences
    preferred_channel = Column(String(20), default="whatsapp")
    marketing_opt_in = Column(Integer, default=1)

    # Status
    is_active = Column(Integer, default=1)
    is_blocked = Column(Integer, default=0)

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
    tenant_obj = relationship("Tenant", back_populates="customers")
    conversations: List["Conversation"] = relationship(
        "Conversation",
        back_populates="customer",
        lazy="selectin",
        order_by="desc(Conversation.updated_at)",
    )
    orders: List["Order"] = relationship(
        "Order",
        back_populates="customer",
        lazy="selectin",
    )
    carts: List["Cart"] = relationship(
        "Cart",
        back_populates="customer",
        lazy="selectin",
    )

    # Composite index for fast tenant-scoped lookups by channel
    __table_args__ = (
        Index(
            "idx_customer_tenant_whatsapp",
            "tenant_id",
            "whatsapp_number",
        ),
        Index(
            "idx_customer_tenant_instagram",
            "tenant_id",
            "instagram_handle",
        ),
        Index(
            "idx_customer_tenant_messenger",
            "tenant_id",
            "messenger_id",
        ),
    )

    @property
    def display_name(self) -> str:
        return self.name or self.whatsapp_number or "Unknown Customer"

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "name": self.name,
            "email": self.email,
            "phone": self.phone,
            "whatsapp_number": self.whatsapp_number,
            "instagram_handle": self.instagram_handle,
            "messenger_id": self.messenger_id,
            "language": self.language,
            "city": self.city,
            "country": self.country,
            "tags": self.tags,
            "total_orders": self.total_orders,
            "total_spent_kes": float(self.total_spent_kes) if self.total_spent_kes else 0,
            "preferred_channel": self.preferred_channel,
            "is_active": bool(self.is_active),
            "created_at": self.created_at.isoformat(),
        }
