"""
DataMonks — Branch and DeliveryZone models with PostGIS geometry.

Businesses with multiple locations can manage branches and their delivery zones.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import List, Optional

from geoalchemy2 import Geography, Geometry
from sqlalchemy import (
    JSON,
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
    Time,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base


class Branch(Base):
    """A physical business location (store, restaurant, office, warehouse)."""

    __tablename__ = "branches"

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

    name = Column(String(200), nullable=False)
    slug = Column(String(200), nullable=False)
    branch_code = Column(String(20), unique=True, index=True)

    # Contact
    phone = Column(String(20))
    email = Column(String(255))
    manager_name = Column(String(200))

    # Address
    address = Column(Text, nullable=False)
    city = Column(String(100), nullable=False)
    country = Column(String(100), default="Kenya")
    postal_code = Column(String(20))

    # PostGIS location
    location = Column(
        Geography(geometry_type="POINT", srid=4326),
        nullable=False,
        doc="Branch lat/lon for distance calculations.",
    )

    # Operating hours (JSON: {"monday": {"open": "08:00", "close": "18:00"}})
    operating_hours = Column(
        JSON,
        default=lambda: {
            "monday": {"open": "08:00", "close": "18:00", "is_open": True},
            "tuesday": {"open": "08:00", "close": "18:00", "is_open": True},
            "wednesday": {"open": "08:00", "close": "18:00", "is_open": True},
            "thursday": {"open": "08:00", "close": "18:00", "is_open": True},
            "friday": {"open": "08:00", "close": "18:00", "is_open": True},
            "saturday": {"open": "09:00", "close": "16:00", "is_open": True},
            "sunday": {"open": None, "close": None, "is_open": False},
        },
    )

    # Capabilities
    supports_delivery = Column(Boolean, default=True)
    supports_pickup = Column(Boolean, default=True)
    supports_dine_in = Column(Boolean, default=False)

    # Settings
    delivery_radius_km = Column(Numeric(5, 2), default=10.0)
    estimated_prep_time_minutes = Column(Integer, default=30)

    # Status
    is_active = Column(Boolean, default=True)
    is_default = Column(Boolean, default=False)

    # Extra attributes (renamed from 'metadata' — reserved by SQLAlchemy Base)
    branch_metadata = Column("metadata", JSON, default=dict)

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
    tenant_obj = relationship("Tenant", back_populates="branches")
    delivery_zones = relationship(
        "DeliveryZone",
        back_populates="branch",
        lazy="selectin",
        cascade="all, delete-orphan",
    )

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "name": self.name,
            "branch_code": self.branch_code,
            "phone": self.phone,
            "email": self.email,
            "address": self.address,
            "city": self.city,
            "country": self.country,
            "operating_hours": self.operating_hours,
            "supports_delivery": self.supports_delivery,
            "supports_pickup": self.supports_pickup,
            "supports_dine_in": self.supports_dine_in,
            "delivery_radius_km": (
                float(self.delivery_radius_km) if self.delivery_radius_km else 10.0
            ),
            "estimated_prep_time_minutes": self.estimated_prep_time_minutes,
            "is_active": self.is_active,
            "is_default": self.is_default,
            "created_at": self.created_at.isoformat(),
        }


class DeliveryZone(Base):
    """A geographic polygon defining where a branch can deliver.

    Uses PostGIS Polygon for spatial queries.
    """

    __tablename__ = "delivery_zones"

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
    branch_id = Column(
        UUID(as_uuid=True),
        ForeignKey("branches.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )

    name = Column(String(200), nullable=False)
    description = Column(Text)

    # PostGIS Polygon — coordinates define the delivery boundary
    boundary = Column(
        Geography(geometry_type="POLYGON", srid=4326),
        nullable=False,
    )

    # Delivery fee for this zone
    delivery_fee_kes = Column(Numeric(8, 2), default=0)
    minimum_order_kes = Column(Numeric(10, 2), default=0)

    # Timing
    estimated_delivery_minutes = Column(Integer, default=45)

    is_active = Column(Boolean, default=True)
    sort_order = Column(Integer, default=0)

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
    branch = relationship("Branch", back_populates="delivery_zones")

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "branch_id": str(self.branch_id),
            "name": self.name,
            "description": self.description,
            "delivery_fee_kes": (
                float(self.delivery_fee_kes) if self.delivery_fee_kes else 0
            ),
            "minimum_order_kes": (
                float(self.minimum_order_kes) if self.minimum_order_kes else 0
            ),
            "estimated_delivery_minutes": self.estimated_delivery_minutes,
            "is_active": self.is_active,
            "sort_order": self.sort_order,
            "created_at": self.created_at.isoformat(),
        }
