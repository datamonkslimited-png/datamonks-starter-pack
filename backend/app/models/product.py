"""
DataMonks — Product and ProductCategory models with pgvector semantic search.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import TYPE_CHECKING, List, Optional

from pgvector.sqlalchemy import Vector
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
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base

if TYPE_CHECKING:
    from app.models.tenant import Tenant


EMBEDDING_DIMENSION = 1536  # OpenAI text-embedding-3-small


class ProductCategory(Base):
    """Hierarchical category tree for products."""

    __tablename__ = "product_categories"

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
    description = Column(Text)
    parent_id = Column(
        UUID(as_uuid=True),
        ForeignKey("product_categories.id", ondelete="SET NULL"),
    )
    sort_order = Column(Integer, default=0)
    is_active = Column(Boolean, default=True)

    image_url = Column(String(500))
    category_metadata = Column("metadata", JSON, default=dict)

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
    parent: Optional["ProductCategory"] = relationship(
        "ProductCategory",
        remote_side="ProductCategory.id",
        back_populates="children",
        lazy="selectin",
    )
    children: List["ProductCategory"] = relationship(
        "ProductCategory",
        back_populates="parent",
        lazy="selectin",
    )
    products: List["Product"] = relationship(
        "Product",
        back_populates="category",
        lazy="selectin",
    )


class Product(Base):
    """A sellable product with vector embedding for semantic AI search."""

    __tablename__ = "products"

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
    category_id = Column(
        UUID(as_uuid=True),
        ForeignKey("product_categories.id", ondelete="SET NULL"),
        index=True,
    )

    # Core fields
    name = Column(String(255), nullable=False)
    slug = Column(String(255), nullable=False)
    sku = Column(String(100), index=True)
    description = Column(Text)
    short_description = Column(String(500))

    # Pricing
    price_kes = Column(Numeric(12, 2), nullable=False, default=0)
    compare_at_price_kes = Column(Numeric(12, 2))
    cost_kes = Column(Numeric(12, 2))
    currency = Column(String(3), default="KES")

    # Inventory
    track_inventory = Column(Boolean, default=True)
    quantity = Column(Integer, default=0)
    low_stock_threshold = Column(Integer, default=5)
    allow_backorders = Column(Boolean, default=False)

    # Media
    image_urls = Column(JSON, default=list)  # ["https://cdn.../img1.jpg", ...]
    video_urls = Column(JSON, default=list)

    # Semantic search — pgvector embedding
    embedding = Column(
        Vector(EMBEDDING_DIMENSION),
        nullable=True,
        doc="OpenAI text-embedding-3-small vector for semantic search.",
    )
    embedding_updated_at = Column(DateTime(timezone=True))

    # Attributes (flexible schema per tenant)
    attributes = Column(
        JSON,
        default=dict,
        doc='{"color": "red", "size": "XL", "material": "cotton"}',
    )
    tags = Column(JSON, default=list)
    product_metadata = Column("metadata", JSON, default=dict)

    # Visibility
    is_visible = Column(Boolean, default=True)
    is_featured = Column(Boolean, default=False)

    # Sales tracking
    view_count = Column(Integer, default=0)
    order_count = Column(Integer, default=0)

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
    tenant_obj = relationship("Tenant", back_populates="products")
    category = relationship("ProductCategory", back_populates="products")
    order_items = relationship(
        "OrderItem",
        back_populates="product",
        lazy="selectin",
    )

    @property
    def is_in_stock(self) -> bool:
        if not self.track_inventory:
            return True
        return self.quantity > 0 or self.allow_backorders

    @property
    def is_low_stock(self) -> bool:
        if not self.track_inventory:
            return False
        return 0 < self.quantity <= self.low_stock_threshold

    @property
    def discount_percent(self) -> Optional[int]:
        if self.compare_at_price_kes and self.compare_at_price_kes > self.price_kes:
            return int(
                ((self.compare_at_price_kes - self.price_kes)
                 / self.compare_at_price_kes)
                * 100
            )
        return None

    def to_dict(self, *, include_embedding: bool = False) -> dict:
        data = {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "category_id": str(self.category_id) if self.category_id else None,
            "name": self.name,
            "slug": self.slug,
            "sku": self.sku,
            "description": self.description,
            "short_description": self.short_description,
            "price_kes": float(self.price_kes) if self.price_kes else 0,
            "compare_at_price_kes": (
                float(self.compare_at_price_kes)
                if self.compare_at_price_kes
                else None
            ),
            "quantity": self.quantity,
            "is_in_stock": self.is_in_stock,
            "is_low_stock": self.is_low_stock,
            "image_urls": self.image_urls,
            "attributes": self.attributes,
            "tags": self.tags,
            "is_visible": self.is_visible,
            "is_featured": self.is_featured,
            "view_count": self.view_count,
            "order_count": self.order_count,
            "created_at": self.created_at.isoformat(),
        }
        if include_embedding and self.embedding is not None:
            data["embedding"] = self.embedding.tolist()
        return data
