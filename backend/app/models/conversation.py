"""
DataMonks — Conversation and Message models.

Tracks full message history with AI decision logging per message.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import List, Optional

from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base


class Conversation(Base):
    """A messaging session between a customer and the AI / business."""

    __tablename__ = "conversations"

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
        index=True,
    )

    # Channel
    channel = Column(
        String(20), nullable=False, default="whatsapp"
    )  # whatsapp, instagram, messenger
    channel_conversation_id = Column(
        String(255),
        doc="Original conversation ID from the channel (if any).",
    )

    # Status
    status = Column(
        String(20), default="active"
    )  # active, waiting, resolved, archived, handoff

    # Handoff
    assigned_to = Column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="SET NULL"),
    )
    handoff_reason = Column(Text)
    handoff_at = Column(DateTime(timezone=True))

    # AI summary (auto-generated for long conversations)
    summary = Column(Text)
    summary_tokens = Column(Integer)

    # Topic classification
    topic = Column(String(100))  # order, support, booking, general
    sentiment = Column(String(20))  # positive, neutral, negative

    # Metrics
    message_count = Column(Integer, default=0)
    ai_response_count = Column(Integer, default=0)
    human_response_count = Column(Integer, default=0)
    total_ai_cost_usd = Column(String(20), default="0.0000")

    # Timing
    first_message_at = Column(DateTime(timezone=True))
    last_message_at = Column(DateTime(timezone=True))
    resolved_at = Column(DateTime(timezone=True))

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
    tenant_obj = relationship("Tenant", back_populates="conversations")
    customer = relationship("Customer", back_populates="conversations")
    assigned_agent = relationship("User", back_populates="assigned_conversations")
    messages: List["Message"] = relationship(
        "Message",
        back_populates="conversation",
        lazy="selectin",
        order_by="Message.created_at",
        cascade="all, delete-orphan",
    )

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "customer_id": str(self.customer_id),
            "channel": self.channel,
            "status": self.status,
            "topic": self.topic,
            "sentiment": self.sentiment,
            "assigned_to": str(self.assigned_to) if self.assigned_to else None,
            "message_count": self.message_count,
            "ai_response_count": self.ai_response_count,
            "human_response_count": self.human_response_count,
            "total_ai_cost_usd": self.total_ai_cost_usd,
            "first_message_at": (
                self.first_message_at.isoformat() if self.first_message_at else None
            ),
            "last_message_at": (
                self.last_message_at.isoformat() if self.last_message_at else None
            ),
            "resolved_at": (
                self.resolved_at.isoformat() if self.resolved_at else None
            ),
            "created_at": self.created_at.isoformat(),
            "updated_at": self.updated_at.isoformat(),
            "messages": (
                [msg.to_dict() for msg in self.messages[-10:]]
                if self.messages
                else []
            ),
        }


class Message(Base):
    """A single message within a conversation.

    Tracks AI decisions so every response is auditable.
    """

    __tablename__ = "messages"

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
    conversation_id = Column(
        UUID(as_uuid=True),
        ForeignKey("conversations.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )

    # Direction
    direction = Column(
        String(10), nullable=False
    )  # inbound (from customer) or outbound (to customer)

    # Sender info
    sender_type = Column(
        String(20), nullable=False
    )  # customer, ai, human_agent, system
    sender_id = Column(String(100))  # customer_id, user_id, or "ai"

    # Channel message ID (for delivery/read receipts)
    channel_message_id = Column(String(255))

    # Content
    message_type = Column(
        String(20), default="text"
    )  # text, image, video, audio, document, location, button, template, interactive
    content = Column(Text)
    media_url = Column(String(500))
    media_caption = Column(String(500))

    # Quick-reply / interactive payload
    interactive_payload = Column(Text)  # JSON string
    button_payload = Column(String(255))

    # ── AI decision tracking (for outbound AI messages) ────────────────────
    ai_model = Column(String(50))  # claude-3-haiku-20240307 | claude-3-sonnet-20240229
    ai_stage = Column(Integer)  # 1 = automation, 2 = haiku, 3 = sonnet
    ai_prompt_tokens = Column(Integer)
    ai_completion_tokens = Column(Integer)
    ai_cost_usd = Column(String(20))
    ai_latency_ms = Column(Integer)  # response time in milliseconds
    ai_tools_used = Column(String(500))  # JSON array of tool names
    ai_cached = Column(Boolean, default=False)  # true if served from cache
    ai_classification = Column(String(50))  # greeting, faq, order, booking, etc.

    # ── Delivery tracking ──────────────────────────────────────────────────
    delivery_status = Column(
        String(20), default="pending"
    )  # pending, sent, delivered, read, failed
    error_message = Column(Text)

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    conversation = relationship("Conversation", back_populates="messages")

    def to_dict(self) -> dict:
        return {
            "id": str(self.id),
            "conversation_id": str(self.conversation_id),
            "direction": self.direction,
            "sender_type": self.sender_type,
            "sender_id": self.sender_id,
            "message_type": self.message_type,
            "content": self.content,
            "media_url": self.media_url,
            "button_payload": self.button_payload,
            "ai_model": self.ai_model,
            "ai_stage": self.ai_stage,
            "ai_cost_usd": self.ai_cost_usd,
            "ai_latency_ms": self.ai_latency_ms,
            "ai_cached": self.ai_cached,
            "ai_classification": self.ai_classification,
            "delivery_status": self.delivery_status,
            "created_at": self.created_at.isoformat(),
        }
