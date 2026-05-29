"""
DataMonks — Analytics Router

Dashboard analytics endpoints:
- AI usage metrics (cost, tokens, model distribution)
- Order statistics (revenue, counts, trends)
- Conversation metrics (volume, response times, handoffs)
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel
from sqlalchemy import func, select, text
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.database import get_db
from app.core.security import TenantUser, get_current_user, requires_role, UserRole
from app.models.ai_usage import AIUsageLog
from app.models.conversation import Conversation, Message
from app.models.order import Order, OrderStatus

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/analytics", tags=["Analytics"])


# ── Schemas ──────────────────────────────────────────────────────────────────


class DateRangeParams:
    def __init__(
        self,
        date_from: Optional[datetime] = None,
        date_to: Optional[datetime] = None,
    ):
        self.date_from = date_from or datetime.now(timezone.utc) - timedelta(days=30)
        self.date_to = date_to or datetime.now(timezone.utc)


# ── AI Usage Analytics ───────────────────────────────────────────────────────


@router.get("/ai-usage")
async def get_ai_usage(
    params: DateRangeParams = Depends(),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get AI usage analytics for the tenant."""
    tenant_uuid = uuid.UUID(user.tenant_id)

    # Total cost, tokens, requests
    summary = await db.execute(
        select(
            func.count(AIUsageLog.id).label("total_requests"),
            func.sum(AIUsageLog.prompt_tokens).label("total_prompt_tokens"),
            func.sum(AIUsageLog.completion_tokens).label("total_completion_tokens"),
            func.sum(AIUsageLog.total_tokens).label("total_tokens"),
            func.sum(AIUsageLog.cost_usd).label("total_cost_usd"),
            func.avg(AIUsageLog.latency_ms).label("avg_latency_ms"),
            func.sum(AIUsageLog.cache_hit).label("cache_hits"),
        ).where(
            AIUsageLog.tenant_id == tenant_uuid,
            AIUsageLog.created_at >= params.date_from,
            AIUsageLog.created_at <= params.date_to,
        )
    )
    row = summary.mappings().one()

    # Model distribution
    model_dist = await db.execute(
        select(
            AIUsageLog.model,
            func.count().label("count"),
            func.sum(AIUsageLog.cost_usd).label("cost"),
        ).where(
            AIUsageLog.tenant_id == tenant_uuid,
            AIUsageLog.created_at >= params.date_from,
            AIUsageLog.created_at <= params.date_to,
        )
        .group_by(AIUsageLog.model)
    )
    model_breakdown = [
        {"model": r.model, "requests": r.count, "cost_usd": float(r.cost or 0)}
        for r in model_dist.mappings().all()
    ]

    # Classification distribution
    class_dist = await db.execute(
        select(
            AIUsageLog.classification,
            func.count().label("count"),
        ).where(
            AIUsageLog.tenant_id == tenant_uuid,
            AIUsageLog.created_at >= params.date_from,
            AIUsageLog.created_at <= params.date_to,
        )
        .group_by(AIUsageLog.classification)
    )
    classification_breakdown = [
        {"classification": r.classification, "count": r.count}
        for r in class_dist.mappings().all()
    ]

    # Daily trend
    daily = await db.execute(
        select(
            func.date_trunc("day", AIUsageLog.created_at).label("day"),
            func.count().label("requests"),
            func.sum(AIUsageLog.cost_usd).label("cost"),
            func.sum(AIUsageLog.total_tokens).label("tokens"),
        ).where(
            AIUsageLog.tenant_id == tenant_uuid,
            AIUsageLog.created_at >= params.date_from,
            AIUsageLog.created_at <= params.date_to,
        )
        .group_by(text("day"))
        .order_by(text("day"))
    )
    daily_trend = [
        {
            "date": r.day.isoformat() if r.day else None,
            "requests": r.requests,
            "cost_usd": float(r.cost or 0),
            "tokens": r.tokens or 0,
        }
        for r in daily.mappings().all()
    ]

    return {
        "period": {
            "from": params.date_from.isoformat(),
            "to": params.date_to.isoformat(),
        },
        "summary": {
            "total_requests": row.total_requests or 0,
            "total_prompt_tokens": row.total_prompt_tokens or 0,
            "total_completion_tokens": row.total_completion_tokens or 0,
            "total_tokens": row.total_tokens or 0,
            "total_cost_usd": float(row.total_cost_usd or 0),
            "avg_latency_ms": round(row.avg_latency_ms or 0, 2),
            "cache_hits": row.cache_hits or 0,
            "cache_hit_rate": (
                round(row.cache_hits / row.total_requests * 100, 2)
                if row.total_requests
                else 0
            ),
        },
        "model_breakdown": model_breakdown,
        "classification_breakdown": classification_breakdown,
        "daily_trend": daily_trend,
    }


# ── Order Statistics ─────────────────────────────────────────────────────────


@router.get("/orders")
async def get_order_stats(
    params: DateRangeParams = Depends(),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get order statistics for the tenant."""
    tenant_uuid = uuid.UUID(user.tenant_id)

    # Summary
    summary = await db.execute(
        select(
            func.count(Order.id).label("total_orders"),
            func.sum(Order.total_kes).label("total_revenue"),
            func.avg(Order.total_kes).label("avg_order_value"),
        ).where(
            Order.tenant_id == tenant_uuid,
            Order.created_at >= params.date_from,
            Order.created_at <= params.date_to,
        )
    )
    s = summary.mappings().one()

    # Status breakdown
    status_breakdown = await db.execute(
        select(
            Order.status,
            func.count().label("count"),
            func.sum(Order.total_kes).label("revenue"),
        ).where(
            Order.tenant_id == tenant_uuid,
            Order.created_at >= params.date_from,
            Order.created_at <= params.date_to,
        )
        .group_by(Order.status)
    )
    status_counts = [
        {"status": r.status, "count": r.count, "revenue": float(r.revenue or 0)}
        for r in status_breakdown.mappings().all()
    ]

    # Channel breakdown
    channel_breakdown = await db.execute(
        select(
            Order.source_channel,
            func.count().label("count"),
            func.sum(Order.total_kes).label("revenue"),
        ).where(
            Order.tenant_id == tenant_uuid,
            Order.created_at >= params.date_from,
            Order.created_at <= params.date_to,
        )
        .group_by(Order.source_channel)
    )
    channel_counts = [
        {"channel": r.source_channel, "count": r.count, "revenue": float(r.revenue or 0)}
        for r in channel_breakdown.mappings().all()
    ]

    # Daily trend
    daily = await db.execute(
        select(
            func.date_trunc("day", Order.created_at).label("day"),
            func.count().label("orders"),
            func.sum(Order.total_kes).label("revenue"),
        ).where(
            Order.tenant_id == tenant_uuid,
            Order.created_at >= params.date_from,
            Order.created_at <= params.date_to,
        )
        .group_by(text("day"))
        .order_by(text("day"))
    )
    daily_trend = [
        {
            "date": r.day.isoformat() if r.day else None,
            "orders": r.orders,
            "revenue": float(r.revenue or 0),
        }
        for r in daily.mappings().all()
    ]

    return {
        "period": {
            "from": params.date_from.isoformat(),
            "to": params.date_to.isoformat(),
        },
        "summary": {
            "total_orders": s.total_orders or 0,
            "total_revenue_kes": float(s.total_revenue or 0),
            "avg_order_value_kes": float(s.avg_order_value or 0),
        },
        "status_breakdown": status_counts,
        "channel_breakdown": channel_counts,
        "daily_trend": daily_trend,
    }


# ── Conversation Metrics ─────────────────────────────────────────────────────


@router.get("/conversations")
async def get_conversation_metrics(
    params: DateRangeParams = Depends(),
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get conversation metrics for the tenant."""
    tenant_uuid = uuid.UUID(user.tenant_id)

    # Summary
    summary = await db.execute(
        select(
            func.count(Conversation.id).label("total_conversations"),
            func.sum(Conversation.message_count).label("total_messages"),
            func.sum(Conversation.ai_response_count).label("ai_responses"),
            func.sum(Conversation.human_response_count).label("human_responses"),
        ).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.created_at >= params.date_from,
            Conversation.created_at <= params.date_to,
        )
    )
    s = summary.mappings().one()

    # Status breakdown
    status_breakdown = await db.execute(
        select(
            Conversation.status,
            func.count().label("count"),
        ).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.created_at >= params.date_from,
            Conversation.created_at <= params.date_to,
        )
        .group_by(Conversation.status)
    )
    status_counts = [
        {"status": r.status, "count": r.count}
        for r in status_breakdown.mappings().all()
    ]

    # Channel breakdown
    channel_breakdown = await db.execute(
        select(
            Conversation.channel,
            func.count().label("count"),
        ).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.created_at >= params.date_from,
            Conversation.created_at <= params.date_to,
        )
        .group_by(Conversation.channel)
    )
    channel_counts = [
        {"channel": r.channel, "count": r.count}
        for r in channel_breakdown.mappings().all()
    ]

    # Daily trend
    daily = await db.execute(
        select(
            func.date_trunc("day", Conversation.created_at).label("day"),
            func.count().label("conversations"),
        ).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.created_at >= params.date_from,
            Conversation.created_at <= params.date_to,
        )
        .group_by(text("day"))
        .order_by(text("day"))
    )
    daily_trend = [
        {"date": r.day.isoformat() if r.day else None, "conversations": r.conversations}
        for r in daily.mappings().all()
    ]

    # Handoff rate
    handoff_count = sum(1 for sc in status_counts if sc["status"] == "handoff")
    total = s.total_conversations or 1

    return {
        "period": {
            "from": params.date_from.isoformat(),
            "to": params.date_to.isoformat(),
        },
        "summary": {
            "total_conversations": s.total_conversations or 0,
            "total_messages": s.total_messages or 0,
            "ai_responses": s.ai_responses or 0,
            "human_responses": s.human_responses or 0,
            "ai_handoff_rate": round(handoff_count / total * 100, 2),
        },
        "status_breakdown": status_counts,
        "channel_breakdown": channel_counts,
        "daily_trend": daily_trend,
    }


# ── Dashboard Overview ───────────────────────────────────────────────────────


@router.get("/dashboard")
async def get_dashboard_overview(
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(get_current_user),
) -> Dict[str, Any]:
    """Get a high-level overview for the main dashboard."""
    tenant_uuid = uuid.UUID(user.tenant_id)
    today = datetime.now(timezone.utc).replace(hour=0, minute=0, second=0, microsecond=0)

    # Today's conversations
    conv_today = await db.execute(
        select(func.count(Conversation.id)).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.created_at >= today,
        )
    )

    # Active conversations (not resolved/archived)
    active_conv = await db.execute(
        select(func.count(Conversation.id)).where(
            Conversation.tenant_id == tenant_uuid,
            Conversation.status.in_(["active", "waiting", "handoff"]),
        )
    )

    # Today's orders
    orders_today = await db.execute(
        select(
            func.count(Order.id).label("count"),
            func.sum(Order.total_kes).label("revenue"),
        ).where(
            Order.tenant_id == tenant_uuid,
            Order.created_at >= today,
        )
    )
    orders_row = orders_today.mappings().one()

    # Pending orders
    pending_orders = await db.execute(
        select(func.count(Order.id)).where(
            Order.tenant_id == tenant_uuid,
            Order.status.in_([
                OrderStatus.PENDING_PAYMENT.value,
                OrderStatus.CONFIRMED.value,
                OrderStatus.PROCESSING.value,
            ]),
        )
    )

    # Today's AI usage
    ai_today = await db.execute(
        select(
            func.count(AIUsageLog.id).label("requests"),
            func.sum(AIUsageLog.cost_usd).label("cost"),
        ).where(
            AIUsageLog.tenant_id == tenant_uuid,
            AIUsageLog.created_at >= today,
        )
    )
    ai_row = ai_today.mappings().one()

    return {
        "today": {
            "conversations": conv_today.scalar() or 0,
            "active_conversations": active_conv.scalar() or 0,
            "orders": orders_row.count or 0,
            "revenue_kes": float(orders_row.revenue or 0),
            "pending_orders": pending_orders.scalar() or 0,
            "ai_requests": ai_row.requests or 0,
            "ai_cost_usd": float(ai_row.cost or 0),
        },
        "tenant_id": user.tenant_id,
    }
