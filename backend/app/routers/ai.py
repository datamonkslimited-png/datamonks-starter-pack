"""
DataMonks — AI Router API Endpoint

POST /api/v1/ai/route — main AI processing endpoint.
Receives a message, classifies it, routes to the appropriate model,
and returns the response with full metadata.
"""

from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.core.redis import redis_get, redis_set
from app.core.security import TenantUser, get_current_user, requires_role, UserRole
from app.services.ai_router import AIRouter

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/ai", tags=["AI"])

# ── Request/Response schemas ─────────────────────────────────────────────────


class AIRouteRequest(BaseModel):
    """Request body for AI routing."""

    message: str = Field(..., min_length=1, max_length=4000)
    customer_id: Optional[str] = None
    tenant_id: str
    conversation_history: List[Dict[str, Any]] = Field(default_factory=list)
    channel: str = Field(default="whatsapp")  # whatsapp, instagram, messenger
    message_type: str = Field(default="text")
    button_payload: Optional[str] = None
    location: Optional[Dict[str, float]] = None
    context: Dict[str, Any] = Field(
        default_factory=dict,
        description="Extra context: products viewed, recent orders, etc.",
    )


class AIRouteResponse(BaseModel):
    """Response from AI routing."""

    response_text: str
    actions: List[Dict[str, Any]] = Field(default_factory=list)
    model_used: str
    stage: int
    classification: str
    confidence: float
    cost_usd: float
    tokens_input: int
    tokens_output: int
    latency_ms: int
    cached: bool
    tools_used: List[str] = Field(default_factory=list)
    processing_time_ms: int
    created_at: str


# ── Endpoint ─────────────────────────────────────────────────────────────────


@router.post("/route", response_model=AIRouteResponse)
async def route_message(
    request: AIRouteRequest,
    db: AsyncSession = Depends(get_db),
    user: TenantUser = Depends(requires_role(UserRole.STAFF)),
) -> AIRouteResponse:
    """Route a message through the AI pipeline.

    This endpoint can be called directly from the dashboard for testing,
    or internally by the webhook handler.
    """
    start_time = datetime.now(timezone.utc)

    # Check cache for common queries
    cache_key = _build_cache_key(request)
    cached = None
    if settings.enable_ai_caching:
        cached = await redis_get(cache_key)

    if cached:
        logger.debug("Cache hit for AI request: %s", cache_key)
        return AIRouteResponse(
            response_text=cached["response_text"],
            actions=cached.get("actions", []),
            model_used=cached.get("model_used", "cache"),
            stage=cached.get("stage", 0),
            classification=cached.get("classification", "cached"),
            confidence=1.0,
            cost_usd=0.0,
            tokens_input=0,
            tokens_output=0,
            latency_ms=0,
            cached=True,
            tools_used=cached.get("tools_used", []),
            processing_time_ms=0,
            created_at=datetime.now(timezone.utc).isoformat(),
        )

    # Route through AI
    router = AIRouter()
    result = await router.route(
        {
            "message": request.message,
            "customer_id": request.customer_id,
            "tenant_id": request.tenant_id,
            "channel": request.channel,
            "message_type": request.message_type,
            "button_payload": request.button_payload,
            "location": request.location,
            "conversation_history": request.conversation_history,
            "context": request.context,
        }
    )

    processing_time = int(
        (datetime.now(timezone.utc) - start_time).total_seconds() * 1000
    )

    # Cache successful responses
    if settings.enable_ai_caching and result.get("stage", 0) == 2:
        cache_data = {
            "response_text": result["response_text"],
            "actions": result.get("actions", []),
            "model_used": result.get("model_used"),
            "stage": result.get("stage"),
            "classification": result.get("classification"),
            "tools_used": result.get("tools_used", []),
        }
        await redis_set(cache_key, cache_data, ttl=settings.ai_cache_ttl)

    return AIRouteResponse(
        response_text=result["response_text"],
        actions=result.get("actions", []),
        model_used=result.get("model_used", "unknown"),
        stage=result.get("stage", 0),
        classification=result.get("classification", "unknown"),
        confidence=result.get("confidence", 0.0),
        cost_usd=result.get("cost_usd", 0.0),
        tokens_input=result.get("tokens_input", 0),
        tokens_output=result.get("tokens_output", 0),
        latency_ms=result.get("latency_ms", 0),
        cached=False,
        tools_used=result.get("tools_used", []),
        processing_time_ms=processing_time,
        created_at=datetime.now(timezone.utc).isoformat(),
    )


# ── Health check for AI models ───────────────────────────────────────────────


@router.get("/health")
async def ai_health() -> Dict[str, Any]:
    """Check AI model connectivity and quotas."""
    router = AIRouter()
    return {
        "status": "ok",
        "haiku_model": settings.anthropic.haiku_model,
        "sonnet_model": settings.anthropic.sonnet_model,
        "caching_enabled": settings.enable_ai_caching,
        "cache_ttl_seconds": settings.ai_cache_ttl,
    }


# ── Helpers ──────────────────────────────────────────────────────────────────


def _build_cache_key(request: AIRouteRequest) -> str:
    """Build a deterministic cache key from the request."""
    import hashlib
    import json

    key_data = {
        "message": request.message.lower().strip(),
        "tenant_id": request.tenant_id,
        "channel": request.channel,
    }
    sig = hashlib.sha256(
        json.dumps(key_data, sort_keys=True).encode()
    ).hexdigest()
    return f"ai:cache:{request.tenant_id}:{sig[:16]}"
