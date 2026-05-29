"""
DataMonks — Event Bus & Real-Time Notifications

- Pydantic event models for domain events
- Async publisher/subscriber pattern
- Socket.IO integration for real-time dashboard updates
- Event history / replay support via Redis streams
"""

from __future__ import annotations

import json
import logging
import uuid
from abc import ABC
from datetime import datetime, timezone
from enum import Enum
from typing import Any, Awaitable, Callable, Dict, List, Optional

from pydantic import BaseModel, Field

logger = logging.getLogger(__name__)

# ── Event type enum ──────────────────────────────────────────────────────────


class EventType(str, Enum):
    # Messaging
    MESSAGE_RECEIVED = "message.received"
    MESSAGE_SENT = "message.sent"
    MESSAGE_DELIVERED = "message.delivered"
    MESSAGE_READ = "message.read"

    # Conversations
    CONVERSATION_CREATED = "conversation.created"
    CONVERSATION_UPDATED = "conversation.updated"
    CONVERSATION_ASSIGNED = "conversation.assigned"
    CONVERSATION_CLOSED = "conversation.closed"
    HANDOFF_REQUESTED = "handoff.requested"

    # Orders
    ORDER_CREATED = "order.created"
    ORDER_UPDATED = "order.updated"
    ORDER_CONFIRMED = "order.confirmed"
    ORDER_CANCELLED = "order.cancelled"
    ORDER_FULFILLED = "order.fulfilled"

    # Payments
    PAYMENT_INITIATED = "payment.initiated"
    PAYMENT_CONFIRMED = "payment.confirmed"
    PAYMENT_FAILED = "payment.failed"
    PAYMENT_REFUNDED = "payment.refunded"

    # AI
    AI_RESPONSE_GENERATED = "ai.response.generated"
    AI_COST_LOGGED = "ai.cost.logged"
    AI_FALLBACK_TRIGGERED = "ai.fallback.triggered"

    # Tenant
    TENANT_QUOTA_WARNING = "tenant.quota.warning"
    TENANT_SUBSCRIPTION_EXPIRED = "tenant.subscription.expired"


# ── Base event model ─────────────────────────────────────────────────────────


class BaseEvent(BaseModel):
    """Base class for all domain events."""

    event_id: str = Field(default_factory=lambda: str(uuid.uuid4()))
    event_type: EventType
    tenant_id: str
    timestamp: datetime = Field(
        default_factory=lambda: datetime.now(timezone.utc)
    )
    source: str = Field(default="backend")  # backend, webhook, ai, worker
    metadata: Dict[str, Any] = Field(default_factory=dict)

    class Config:
        json_encoders = {datetime: lambda v: v.isoformat()}


# ── Concrete event models ────────────────────────────────────────────────────


class MessageReceived(BaseEvent):
    """Fired when a new message arrives via any channel."""

    event_type: EventType = EventType.MESSAGE_RECEIVED
    channel: str  # whatsapp, instagram, messenger
    customer_id: str
    conversation_id: str
    message_text: str
    message_id: str
    media_urls: List[str] = []
    location: Optional[Dict[str, float]] = None  # {"lat": 0.0, "lon": 0.0}


class MessageSent(BaseEvent):
    """Fired when an outbound message is sent."""

    event_type: EventType = EventType.MESSAGE_SENT
    channel: str
    customer_id: str
    conversation_id: str
    message_text: str
    ai_generated: bool = False
    model_used: Optional[str] = None


class ConversationAssigned(BaseEvent):
    """Fired when a conversation is handed off to a human agent."""

    event_type: EventType = EventType.CONVERSATION_ASSIGNED
    conversation_id: str
    assigned_to: str  # user_id of agent
    assigned_by: str  # user_id or "ai"
    reason: str


class OrderCreated(BaseEvent):
    """Fired when a new order is created (often by AI)."""

    event_type: EventType = EventType.ORDER_CREATED
    order_id: str
    customer_id: str
    total_amount: float
    channel: str
    items: List[Dict[str, Any]] = []


class PaymentConfirmed(BaseEvent):
    """Fired when M-Pesa confirms a payment."""

    event_type: EventType = EventType.PAYMENT_CONFIRMED
    transaction_id: str
    order_id: str
    customer_id: str
    amount: float
    phone_number: str
    mpesa_receipt: str


class AIResponseGenerated(BaseEvent):
    """Fired when the AI router produces a response."""

    event_type: EventType = EventType.AI_RESPONSE_GENERATED
    conversation_id: str
    customer_id: str
    model: str  # haiku | sonnet
    stage: int  # 1 | 2 | 3
    input_tokens: int
    output_tokens: int
    cost_usd: float
    response_text_preview: str
    actions: List[str] = []


class TenantQuotaWarning(BaseEvent):
    """Fired when a tenant approaches their AI token quota."""

    event_type: EventType = EventType.TENANT_QUOTA_WARNING
    current_usage: int
    quota_limit: int
    percent_used: float


# ── Subscriber type alias ────────────────────────────────────────────────────

EventHandler = Callable[[BaseEvent], Awaitable[None]]

# ── In-memory event bus ──────────────────────────────────────────────────────


class EventBus:
    """Async publish/subscribe event bus with optional Socket.IO bridging."""

    _subscribers: Dict[EventType, List[EventHandler]] = {}
    _socketio: Optional[Any] = None
    _room_prefix: str = "tenant"

    @classmethod
    def attach_socketio(cls, sio: Any) -> None:
        """Attach a Socket.IO manager for real-time fan-out."""
        cls._socketio = sio

    @classmethod
    def subscribe(
        cls, event_type: EventType, handler: EventHandler
    ) -> None:
        """Register an async handler for a given event type."""
        cls._subscribers.setdefault(event_type, []).append(handler)
        logger.debug("Handler %s subscribed to %s", handler.__name__, event_type)

    @classmethod
    def unsubscribe(
        cls, event_type: EventType, handler: EventHandler
    ) -> None:
        """Remove a handler."""
        if event_type in cls._subscribers:
            cls._subscribers[event_type] = [
                h
                for h in cls._subscribers[event_type]
                if h != handler
            ]

    @classmethod
    async def publish(cls, event: BaseEvent) -> None:
        """Publish an event to all subscribers and optionally Socket.IO."""
        logger.debug(
            "Publishing event %s (tenant=%s)", event.event_type, event.tenant_id
        )

        # Call subscribers
        handlers = cls._subscribers.get(event.event_type, [])
        for handler in handlers:
            try:
                await handler(event)
            except Exception as exc:
                logger.error(
                    "Event handler %s failed for %s: %s",
                    handler.__name__,
                    event.event_id,
                    exc,
                )

        # Fan-out to Socket.IO tenant room
        if cls._socketio is not None:
            try:
                room = f"{cls._room_prefix}:{event.tenant_id}"
                payload = json.loads(event.model_dump_json())
                await cls._socketio.emit(
                    event.event_type.value,
                    payload,
                    room=room,
                    namespace="/dashboard",
                )
                # Also emit on generic room for global listeners
                await cls._socketio.emit(
                    event.event_type.value,
                    payload,
                    namespace="/dashboard",
                )
            except Exception as exc:
                logger.error("Socket.IO fan-out failed for %s: %s", event.event_id, exc)

    @classmethod
    def reset(cls) -> None:
        """Clear all subscribers (useful for testing)."""
        cls._subscribers.clear()
        cls._socketio = None


# ── Convenience: emit function that handles both sync and async contexts ─────


def emit_event(event: BaseEvent) -> None:
    """Fire-and-forget event emission.

    Usage inside non-async code (e.g. Celery tasks):
        emit_event(MessageReceived(tenant_id="...", ...))
    """
    import asyncio

    try:
        loop = asyncio.get_event_loop()
        if loop.is_running():
            # Schedule without awaiting
            loop.create_task(EventBus.publish(event))
        else:
            loop.run_until_complete(EventBus.publish(event))
    except Exception as exc:
        logger.error("Failed to emit event %s: %s", event.event_id, exc)
