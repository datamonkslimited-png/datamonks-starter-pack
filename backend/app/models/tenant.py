"""
DataMonks — Tenant, Plan, Feature, and Usage models.

Multi-tenant SaaS with tiered plans, per-feature flags, and usage tracking.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from enum import Enum
from typing import List, Optional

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
    event,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base


class PlanTier(str, Enum):
    FREE = "free"
    STARTER = "starter"
    PRO = "pro"
    ENTERPRISE = "enterprise"


# ── Tenant Plan ──────────────────────────────────────────────────────────────


class TenantPlan(Base):
    """Defines a pricing plan and its feature set."""

    __tablename__ = "tenant_plans"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    name = Column(String(50), nullable=False, unique=True, index=True)
    tier = Column(String(20), nullable=False, default=PlanTier.STARTER.value)
    description = Column(Text)
    price_monthly_kes = Column(Numeric(12, 2), nullable=False, default=0)
    price_yearly_kes = Column(Numeric(12, 2), nullable=False, default=0)

    # Quotas
    max_ai_requests_per_month = Column(Integer, nullable=False, default=500)
    max_products = Column(Integer, nullable=False, default=100)
    max_branches = Column(Integer, nullable=False, default=1)
    max_staff_users = Column(Integer, nullable=False, default=2)
    max_conversations = Column(Integer, nullable=False, default=1000)

    # Feature flags (stored as JSON dict)
    features = Column(JSON, default=dict)

    is_active = Column(Boolean, nullable=False, default=True)
    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    tenants: List["Tenant"] = relationship(
        "Tenant", back_populates="plan", lazy="selectin"
    )


# ── Tenant ───────────────────────────────────────────────────────────────────


class Tenant(Base):
    """A business / organisation using the DataMonks platform."""

    __tablename__ = "tenants"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    name = Column(String(200), nullable=False)
    slug = Column(String(100), nullable=False, unique=True, index=True)
    description = Column(Text)
    industry = Column(String(50))  # retail, hospitality, healthcare, etc.
    website = Column(String(255))
    timezone = Column(String(50), default="Africa/Nairobi")
    currency = Column(String(3), default="KES")
    language = Column(String(10), default="en")

    # Branding
    logo_url = Column(String(500))
    brand_color = Column(String(7), default="#4F46E5")

    # M-Pesa credentials (encrypted at rest in production)
    mpesa_shortcode = Column(String(20))
    mpesa_passkey = Column(String(255))
    mpesa_consumer_key = Column(String(255))
    mpesa_consumer_secret = Column(String(255))

    # Plan & billing
    plan_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenant_plans.id", ondelete="RESTRICT"),
        nullable=False,
    )
    subscription_status = Column(
        String(20), default="trial"
    )  # trial, active, suspended, cancelled
    trial_ends_at = Column(DateTime(timezone=True))
    subscription_ends_at = Column(DateTime(timezone=True))
    auto_renew = Column(Boolean, default=True)

    # Feature overrides (JSON merge with plan defaults)
    feature_overrides = Column(JSON, default=dict)

    # Onboarding
    onboarding_completed = Column(Boolean, default=False)
    onboarding_step = Column(String(50), default="welcome")

    # Status
    is_active = Column(Boolean, default=True)
    is_verified = Column(Boolean, default=False)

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
    plan: TenantPlan = relationship("TenantPlan", back_populates="tenants")
    users: List["User"] = relationship(
        "User", back_populates="tenant", lazy="selectin"
    )
    products: List["Product"] = relationship(
        "Product", back_populates="tenant_obj", lazy="selectin"
    )
    customers: List["Customer"] = relationship(
        "Customer", back_populates="tenant_obj", lazy="selectin"
    )
    branches: List["Branch"] = relationship(
        "Branch", back_populates="tenant_obj", lazy="selectin"
    )
    conversations: List["Conversation"] = relationship(
        "Conversation", back_populates="tenant_obj", lazy="selectin"
    )
    usage: Optional["TenantUsage"] = relationship(
        "TenantUsage", back_populates="tenant", uselist=False, lazy="selectin"
    )

    def is_subscription_active(self) -> bool:
        """Check if tenant has an active (or valid trial) subscription."""
        if self.subscription_status == "active":
            if self.subscription_ends_at:
                return datetime.now(timezone.utc) < self.subscription_ends_at
            return True
        if self.subscription_status == "trial":
            if self.trial_ends_at:
                return datetime.now(timezone.utc) < self.trial_ends_at
            return True
        return False


# ── Tenant Feature Override ──────────────────────────────────────────────────


class TenantFeature(Base):
    """Per-tenant feature toggle overrides (granular on/off)."""

    __tablename__ = "tenant_features"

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
    feature_key = Column(String(100), nullable=False)
    is_enabled = Column(Boolean, nullable=False, default=True)
    config = Column(JSON, default=dict)  # per-feature configuration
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

    __table_args__ = (
        # Each tenant can have each feature_key only once
        {"sqlite_autoincrement": True},
    )


# ── Tenant Usage ─────────────────────────────────────────────────────────────


class TenantUsage(Base):
    """Aggregated usage counters for a tenant (current billing period)."""

    __tablename__ = "tenant_usage"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        unique=True,
    )

    # AI usage
    ai_requests_this_month = Column(Integer, default=0)
    ai_tokens_input_this_month = Column(Integer, default=0)
    ai_tokens_output_this_month = Column(Integer, default=0)
    ai_cost_usd_this_month = Column(Numeric(12, 4), default=0)

    # Messaging
    messages_sent_this_month = Column(Integer, default=0)
    messages_received_this_month = Column(Integer, default=0)

    # Commerce
    orders_created_this_month = Column(Integer, default=0)
    revenue_kes_this_month = Column(Numeric(12, 2), default=0)

    # Limits (copied from plan at period start)
    max_ai_requests = Column(Integer, default=500)

    # Period tracking
    period_start = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )
    period_end = Column(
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
    tenant: Tenant = relationship("Tenant", back_populates="usage")

    @property
    def ai_requests_remaining(self) -> int:
        return max(0, self.max_ai_requests - self.ai_requests_this_month)

    @property
    def ai_quota_percent_used(self) -> float:
        if self.max_ai_requests <= 0:
            return 100.0
        return round(
            (self.ai_requests_this_month / self.max_ai_requests) * 100, 2
        )
