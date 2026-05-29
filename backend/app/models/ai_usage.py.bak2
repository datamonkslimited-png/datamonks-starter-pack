"""
DataMonks — AI Usage Log model for cost tracking per tenant.

Every AI call is logged for transparency, billing, and analytics.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import Optional

from sqlalchemy import (
    Column,
    DateTime,
    ForeignKey,
    Integer,
    Numeric,
    String,
    Text,
)
from sqlalchemy.dialects.postgresql import UUID

from app.core.database import Base


class AIUsageLog(Base):
    """Detailed log of every AI API call for cost tracking and audit.

    This table captures:
    - Which model was used (Haiku vs Sonnet)
    - Token counts (input/output)
    - Cost in USD (for billing)
    - Latency (for performance monitoring)
    - What triggered the call (conversation, task, etc.)
    - Cache hits (to measure savings)
    """

    __tablename__ = "ai_usage_logs"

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

    # Request context
    conversation_id = Column(
        UUID(as_uuid=True),
        ForeignKey("conversations.id", ondelete="SET NULL"),
        index=True,
    )
    customer_id = Column(
        UUID(as_uuid=True),
        ForeignKey("customers.id", ondelete="SET NULL"),
        index=True,
    )

    # Model info
    model = Column(String(50), nullable=False, index=True)
    stage = Column(Integer, nullable=False, default=2)
    classification = Column(
        String(50), index=True
    )  # greeting, faq, order, booking, recommendation, fallback

    # Token counts
    prompt_tokens = Column(Integer, nullable=False, default=0)
    completion_tokens = Column(Integer, nullable=False, default=0)
    total_tokens = Column(Integer, nullable=False, default=0)

    # Cost (USD) — computed from token counts * model pricing
    cost_usd = Column(Numeric(10, 6), nullable=False, default=0)

    # Latency
    latency_ms = Column(Integer, nullable=False, default=0)

    # Cache
    cache_hit = Column(Integer, default=0)  # 0 = miss, 1 = hit
    cache_key = Column(String(255))

    # Request/response preview (for debugging)
    request_preview = Column(Text)  # First 500 chars of prompt
    response_preview = Column(Text)  # First 500 chars of response

    # Tools used (JSON array string)
    tools_used = Column(String(500))

    # Channel
    channel = Column(String(20), default="whatsapp")

    # Whether the call succeeded
    success = Column(Integer, default=1)  # 0 = failed, 1 = succeeded
    error_message = Column(Text)

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
        index=True,
    )

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "conversation_id": (
                str(self.conversation_id) if self.conversation_id else None
            ),
            "customer_id": str(self.customer_id) if self.customer_id else None,
            "model": self.model,
            "stage": self.stage,
            "classification": self.classification,
            "prompt_tokens": self.prompt_tokens,
            "completion_tokens": self.completion_tokens,
            "total_tokens": self.total_tokens,
            "cost_usd": float(self.cost_usd) if self.cost_usd else 0,
            "latency_ms": self.latency_ms,
            "cache_hit": bool(self.cache_hit),
            "cache_key": self.cache_key,
            "tools_used": self.tools_used,
            "channel": self.channel,
            "success": bool(self.success),
            "error_message": self.error_message,
            "created_at": self.created_at.isoformat(),
        }
