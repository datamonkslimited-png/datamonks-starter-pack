"""
DataMonks — Conversation Router

Endpoints for listing, updating, and managing conversations and messages.
Real-time updates via Socket.IO.
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, Field
from sqlalchemy import desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.events import EventBus, ConversationAssigned
from app.core.security import TenantUser, get_current_user, requires_role, UserRole
from app.models.conversation import Conversation, Message

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/conversations", tags=["Conversations"])

# ── Schemas ──────────────────────────────────────────────────────────────────


class MessageCreate(BaseModel):
    content: str = Field(..., min_length=1, max_length=4000)
    message_type: str = "text"
    media_url: Optional[str] = None


class HandoffRequest(BaseModel):
    assigned_to: str
    reason: str = "Customer requested human agent"


class ConversationUpdate(BaseModel):
    status: Optional[str] = None
    topic: Optional[str] = None
    sentiment: Optional[str] = None


# ── Endpoints ────────────────────────────────────────────────────────────────


@router.get("")
async def list_conversations(
    status: Optional[str] = None,
    channel: Optional[str] = None,
    assigned_to: Optional[str] = None,
    customer_id: Optional[str] = None,
    search: Optional[str] = None,
    page: int = Query(1, ge=1),
    page_size: int = Query(20, ge=1, le=100),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """List conversations for the current tenant with filters."""
    query = select(Conversation).where(
        Conversation.tenant_id == uuid.UUID(user.tenant_id)
    )

    if status:
        query = query.where(Conversation.status == status)
    if channel:
        query = query.where(Conversation.channel == channel)
    if assigned_to:
        query = query.where(
            Conversation.assigned_to == uuid.UUID(assigned_to)
        )
    if customer_id:
        query = query.where(
            Conversation.customer_id == uuid.UUID(customer_id)
        )

    # Count
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar() or 0

    # Paginate
    query = (
        query.order_by(desc(Conversation.last_message_at))
        .offset((page - 1) * page_size)
        .limit(page_size)
    )

    result = await db.execute(query)
    conversations = result.scalars().all()

    return {
        "items": [conv.to_dict() for conv in conversations],
        "total": total,
        "page": page,
        "page_size": page_size,
        "pages": (total + page_size - 1) // page_size,
    }


@router.get("/{conversation_id}")
async def get_conversation(
    conversation_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get a single conversation with all messages."""
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    conversation = result.scalar_one_or_none()

    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    return conversation.to_dict()


@router.get("/{conversation_id}/messages")
async def get_messages(
    conversation_id: str,
    page: int = Query(1, ge=1),
    page_size: int = Query(50, ge=1, le=200),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get messages for a conversation (paginated, oldest first)."""
    # Verify conversation exists and belongs to tenant
    conv_result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    if not conv_result.scalar_one_or_none():
        raise HTTPException(status_code=404, detail="Conversation not found")

    query = select(Message).where(
        Message.conversation_id == uuid.UUID(conversation_id)
    )

    # Count
    count_result = await db.execute(
        select(func.count()).select_from(query.subquery())
    )
    total = count_result.scalar() or 0

    # Paginate (oldest first)
    query = (
        query.order_by(Message.created_at)
        .offset((page - 1) * page_size)
        .limit(page_size)
    )

    result = await db.execute(query)
    messages = result.scalars().all()

    return {
        "items": [msg.to_dict() for msg in messages],
        "total": total,
        "page": page,
        "page_size": page_size,
        "pages": (total + page_size - 1) // page_size,
    }


@router.post("/{conversation_id}/messages")
async def send_message(
    conversation_id: str,
    data: MessageCreate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.SUPPORT_AGENT)),
) -> Dict[str, Any]:
    """Send a human agent message in a conversation."""
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    conversation = result.scalar_one_or_none()

    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    message = Message(
        tenant_id=uuid.UUID(user.tenant_id),
        conversation_id=uuid.UUID(conversation_id),
        direction="outbound",
        sender_type="human_agent",
        sender_id=user.user_id,
        message_type=data.message_type,
        content=data.content,
        media_url=data.media_url,
        delivery_status="sent",
    )

    db.add(message)

    # Update conversation
    conversation.last_message_at = datetime.now(timezone.utc)
    conversation.human_response_count = (conversation.human_response_count or 0) + 1
    conversation.status = "active"

    await db.commit()
    await db.refresh(message)

    return message.to_dict()


@router.post("/{conversation_id}/handoff")
async def handoff_conversation(
    conversation_id: str,
    data: HandoffRequest,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.SUPPORT_AGENT)),
) -> Dict[str, Any]:
    """Assign a conversation to a human agent."""
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    conversation = result.scalar_one_or_none()

    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    conversation.assigned_to = uuid.UUID(data.assigned_to)
    conversation.status = "handoff"
    conversation.handoff_reason = data.reason
    conversation.handoff_at = datetime.now(timezone.utc)

    await db.commit()

    # Emit event
    await EventBus.publish(
        ConversationAssigned(
            tenant_id=user.tenant_id,
            conversation_id=conversation_id,
            assigned_to=data.assigned_to,
            assigned_by=user.user_id,
            reason=data.reason,
        )
    )

    return conversation.to_dict()


@router.post("/{conversation_id}/resolve")
async def resolve_conversation(
    conversation_id: str,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.SUPPORT_AGENT)),
) -> Dict[str, Any]:
    """Mark a conversation as resolved."""
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    conversation = result.scalar_one_or_none()

    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    conversation.status = "resolved"
    conversation.resolved_at = datetime.now(timezone.utc)
    conversation.assigned_to = None

    await db.commit()

    return conversation.to_dict()


@router.patch("/{conversation_id}")
async def update_conversation(
    conversation_id: str,
    data: ConversationUpdate,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> Dict[str, Any]:
    """Update conversation metadata."""
    result = await db.execute(
        select(Conversation).where(
            Conversation.id == uuid.UUID(conversation_id),
            Conversation.tenant_id == uuid.UUID(user.tenant_id),
        )
    )
    conversation = result.scalar_one_or_none()

    if not conversation:
        raise HTTPException(status_code=404, detail="Conversation not found")

    update_data = data.model_dump(exclude_unset=True)
    for field, value in update_data.items():
        setattr(conversation, field, value)

    await db.commit()
    return conversation.to_dict()
