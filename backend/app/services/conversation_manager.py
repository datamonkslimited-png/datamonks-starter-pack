"""
DataMonks — Conversation Manager Service

- Create and update conversation sessions
- Maintain context window (last N messages)
- Summarize old conversations
- Handle handoff to human agents
- Emit real-time events via Socket.IO
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.events import (
    ConversationAssigned,
    ConversationClosed,
    ConversationCreated,
    ConversationUpdated,
    EventBus,
    MessageReceived,
    MessageSent,
)
from app.core.redis import redis_get, redis_set
from app.models.conversation import Conversation, Message

logger = logging.getLogger(__name__)


class ConversationManager:
    """Manages conversation lifecycle, context windows, and real-time events."""

    CONTEXT_WINDOW = settings.conversation_context_window  # 20 messages
    SUMMARY_THRESHOLD = settings.conversation_summary_threshold  # 50 messages

    def __init__(self, db: AsyncSession):
        self.db = db

    async def get_or_create_conversation(
        self,
        tenant_id: str,
        customer_id: str,
        channel: str,
        channel_conversation_id: Optional[str] = None,
    ) -> Conversation:
        """Get an active conversation for a customer or create a new one."""
        # Look for active conversation
        result = await self.db.execute(
            select(Conversation).where(
                Conversation.tenant_id == uuid.UUID(tenant_id),
                Conversation.customer_id == uuid.UUID(customer_id),
                Conversation.channel == channel,
                Conversation.status.in_(["active", "waiting"]),
            )
            .order_by(desc(Conversation.updated_at))
        )
        conversation = result.scalars().first()

        if conversation:
            return conversation

        # Create new conversation
        conversation = Conversation(
            tenant_id=uuid.UUID(tenant_id),
            customer_id=uuid.UUID(customer_id),
            channel=channel,
            channel_conversation_id=channel_conversation_id,
            status="active",
            first_message_at=datetime.now(timezone.utc),
            last_message_at=datetime.now(timezone.utc),
        )
        self.db.add(conversation)
        await self.db.flush()

        # Emit event
        await EventBus.publish(
            ConversationCreated(
                tenant_id=tenant_id,
                customer_id=customer_id,
                conversation_id=str(conversation.id),
                channel=channel,
            )
        )

        logger.info(
            "New conversation %s for customer %s on %s",
            conversation.id,
            customer_id,
            channel,
        )

        return conversation

    async def add_inbound_message(
        self,
        conversation_id: str,
        tenant_id: str,
        content: str,
        message_type: str = "text",
        media_url: Optional[str] = None,
        channel_message_id: Optional[str] = None,
        button_payload: Optional[str] = None,
        location: Optional[Dict[str, float]] = None,
        sender_id: Optional[str] = None,
    ) -> Message:
        """Record an inbound message from a customer."""
        message = Message(
            tenant_id=uuid.UUID(tenant_id),
            conversation_id=uuid.UUID(conversation_id),
            direction="inbound",
            sender_type="customer",
            sender_id=sender_id,
            channel_message_id=channel_message_id,
            message_type=message_type,
            content=content,
            media_url=media_url,
            button_payload=button_payload,
            delivery_status="delivered",
        )
        self.db.add(message)

        # Update conversation
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if conversation:
            conversation.last_message_at = datetime.now(timezone.utc)
            conversation.message_count = (conversation.message_count or 0) + 1

        await self.db.flush()

        # Emit event
        await EventBus.publish(
            MessageReceived(
                tenant_id=tenant_id,
                channel=conversation.channel if conversation else "unknown",
                customer_id=str(conversation.customer_id) if conversation else "",
                conversation_id=conversation_id,
                message_text=content,
                message_id=channel_message_id or str(message.id),
                media_urls=[media_url] if media_url else [],
                location=location,
            )
        )

        # Check if summarization is needed
        await self._maybe_summarize(conversation)

        return message

    async def add_outbound_message(
        self,
        conversation_id: str,
        tenant_id: str,
        content: str,
        sender_type: str = "ai",
        sender_id: Optional[str] = None,
        message_type: str = "text",
        media_url: Optional[str] = None,
        ai_model: Optional[str] = None,
        ai_stage: Optional[int] = None,
        ai_cost_usd: Optional[float] = None,
        ai_latency_ms: Optional[int] = None,
        ai_classification: Optional[str] = None,
        ai_cached: bool = False,
    ) -> Message:
        """Record an outbound message (AI or human agent)."""
        message = Message(
            tenant_id=uuid.UUID(tenant_id),
            conversation_id=uuid.UUID(conversation_id),
            direction="outbound",
            sender_type=sender_type,
            sender_id=sender_id or "ai",
            message_type=message_type,
            content=content,
            media_url=media_url,
            ai_model=ai_model,
            ai_stage=ai_stage,
            ai_cost_usd=str(ai_cost_usd) if ai_cost_usd else None,
            ai_latency_ms=ai_latency_ms,
            ai_classification=ai_classification,
            ai_cached=ai_cached,
            delivery_status="sent",
        )
        self.db.add(message)

        # Update conversation
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if conversation:
            conversation.last_message_at = datetime.now(timezone.utc)
            conversation.message_count = (conversation.message_count or 0) + 1
            if sender_type == "ai":
                conversation.ai_response_count = (
                    conversation.ai_response_count or 0
                ) + 1
            elif sender_type == "human_agent":
                conversation.human_response_count = (
                    conversation.human_response_count or 0
                ) + 1

            # Update AI cost
            if ai_cost_usd:
                current_cost = float(conversation.total_ai_cost_usd or 0)
                conversation.total_ai_cost_usd = str(
                    round(current_cost + ai_cost_usd, 6)
                )

        await self.db.flush()

        # Emit event
        await EventBus.publish(
            MessageSent(
                tenant_id=tenant_id,
                channel=conversation.channel if conversation else "unknown",
                customer_id=str(conversation.customer_id) if conversation else "",
                conversation_id=conversation_id,
                message_text=content,
                ai_generated=(sender_type == "ai"),
                model_used=ai_model,
            )
        )

        return message

    async def get_context_window(
        self,
        conversation_id: str,
        limit: Optional[int] = None,
    ) -> List[Dict[str, str]]:
        """Get the last N messages formatted for LLM context.

        Returns list of {"role": "user"|"assistant", "content": str} dicts.
        """
        limit = limit or self.CONTEXT_WINDOW

        result = await self.db.execute(
            select(Message).where(
                Message.conversation_id == uuid.UUID(conversation_id)
            )
            .order_by(desc(Message.created_at))
            .limit(limit)
        )
        messages = result.scalars().all()

        # Reverse to chronological order and format
        context = []
        for msg in reversed(messages):
            role = "user" if msg.direction == "inbound" else "assistant"
            context.append({"role": role, "content": msg.content or ""})

        return context

    async def request_handoff(
        self,
        conversation_id: str,
        tenant_id: str,
        reason: str,
        requested_by: str = "ai",
    ) -> Dict[str, Any]:
        """Request human agent handoff for a conversation."""
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if not conversation:
            return {"success": False, "error": "Conversation not found"}

        conversation.status = "handoff"
        conversation.handoff_reason = reason
        conversation.handoff_at = datetime.now(timezone.utc)

        await self.db.flush()

        # Emit event
        await EventBus.publish(
            ConversationAssigned(
                tenant_id=tenant_id,
                conversation_id=conversation_id,
                assigned_to="",  # Will be assigned by routing logic
                assigned_by=requested_by,
                reason=reason,
            )
        )

        logger.info(
            "Handoff requested for conversation %s: %s",
            conversation_id,
            reason,
        )

        return {"success": True, "conversation_id": conversation_id}

    async def assign_to_agent(
        self,
        conversation_id: str,
        tenant_id: str,
        agent_id: str,
        assigned_by: str = "system",
    ) -> Dict[str, Any]:
        """Assign a conversation to a specific human agent."""
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if not conversation:
            return {"success": False, "error": "Conversation not found"}

        conversation.assigned_to = uuid.UUID(agent_id)
        conversation.status = "active"

        await self.db.flush()

        await EventBus.publish(
            ConversationAssigned(
                tenant_id=tenant_id,
                conversation_id=conversation_id,
                assigned_to=agent_id,
                assigned_by=assigned_by,
                reason="Manual assignment",
            )
        )

        return {"success": True, "conversation_id": conversation_id}

    async def close_conversation(
        self,
        conversation_id: str,
        tenant_id: str,
        resolution: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Mark a conversation as resolved/closed."""
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if not conversation:
            return {"success": False, "error": "Conversation not found"}

        conversation.status = "resolved"
        conversation.resolved_at = datetime.now(timezone.utc)
        conversation.assigned_to = None

        await self.db.flush()

        await EventBus.publish(
            ConversationClosed(
                tenant_id=tenant_id,
                customer_id=str(conversation.customer_id),
                conversation_id=conversation_id,
            )
        )

        return {"success": True, "conversation_id": conversation_id}

    async def _maybe_summarize(self, conversation: Optional[Conversation]) -> None:
        """Summarize conversation if it exceeds the threshold."""
        if not conversation:
            return
        if (conversation.message_count or 0) < self.SUMMARY_THRESHOLD:
            return
        if conversation.summary:
            return  # Already summarized

        # Trigger async summarization via Celery
        try:
            from app.tasks.ai_tasks import summarize_conversation

            summarize_conversation.delay(
                conversation_id=str(conversation.id),
                tenant_id=str(conversation.tenant_id),
            )
        except Exception as exc:
            logger.error("Failed to trigger summarization: %s", exc)

    async def update_conversation_topic(
        self,
        conversation_id: str,
        topic: str,
        sentiment: Optional[str] = None,
    ) -> None:
        """Update the topic and sentiment classification of a conversation."""
        conversation = await self.db.get(
            Conversation, uuid.UUID(conversation_id)
        )
        if conversation:
            conversation.topic = topic
            if sentiment:
                conversation.sentiment = sentiment
            await self.db.flush()

            await EventBus.publish(
                ConversationUpdated(
                    tenant_id=str(conversation.tenant_id),
                    conversation_id=conversation_id,
                )
            )
