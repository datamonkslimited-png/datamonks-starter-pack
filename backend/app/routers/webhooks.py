"""
DataMonks — Meta Webhook Router

Handles incoming webhooks from WhatsApp, Instagram, and Messenger.
- GET  /webhook — verification challenge (hub.mode, hub.challenge, hub.verify_token)
- POST /webhook — incoming messages
- HMAC-SHA256 signature verification
- Parse: text, button, interactive, media, location
- Route to AI Router for processing
- Emit Socket.IO events for real-time dashboard
- Return 200 OK quickly (Meta retries if >20s)
"""

from __future__ import annotations

import hashlib
import hmac
import json
import logging
import time
import uuid
from typing import Any, Dict, Optional

from fastapi import APIRouter, BackgroundTasks, HTTPException, Request, Response, status
from fastapi.responses import PlainTextResponse
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.core.events import (
    EventBus,
    MessageReceived,
)
from app.core.redis import redis_set
from app.models.customer import Customer

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/webhook", tags=["Webhooks"])

# ── Signature verification ───────────────────────────────────────────────────


def _verify_meta_signature(body: bytes, signature: Optional[str]) -> bool:
    """Verify X-Hub-Signature-256 using HMAC-SHA256."""
    if not signature:
        logger.warning("Missing X-Hub-Signature-256 header")
        return False
    if not settings.meta.app_secret:
        logger.warning("META_APP_SECRET not set — skipping signature check")
        return True  # Allow in dev

    expected = signature.replace("sha256=", "")
    computed = hmac.new(
        settings.meta.app_secret.encode(),
        body,
        hashlib.sha256,
    ).hexdigest()
    return hmac.compare_digest(expected, computed)


# ── Customer lookup / creation ───────────────────────────────────────────────


async def _get_or_create_customer(
    db: AsyncSession,
    tenant_id: str,
    channel: str,
    sender_id: str,
    sender_name: Optional[str] = None,
) -> Customer:
    """Look up a customer by their channel identifier, or create new."""
    # Map channel to column
    channel_col = {
        "whatsapp": Customer.whatsapp_number,
        "instagram": Customer.instagram_handle,
        "messenger": Customer.messenger_id,
    }.get(channel)

    if channel_col is None:
        raise ValueError(f"Unknown channel: {channel}")

    result = await db.execute(
        select(Customer).where(
            Customer.tenant_id == uuid.UUID(tenant_id),
            channel_col == sender_id,
        )
    )
    customer = result.scalar_one_or_none()

    if customer is None:
        customer_data: Dict[str, Any] = {
            "tenant_id": uuid.UUID(tenant_id),
            f"{channel}_number" if channel == "whatsapp" else f"{channel}_id": sender_id,
            "name": sender_name or f"Customer ({sender_id[-6:]})",
            "preferred_channel": channel,
            "first_contact_at": datetime.now(timezone.utc),  # type: ignore[name-defined]
        }
        if channel == "whatsapp":
            customer_data["whatsapp_number"] = sender_id
            customer_data["phone"] = sender_id
        elif channel == "instagram":
            customer_data["instagram_handle"] = sender_id
        elif channel == "messenger":
            customer_data["messenger_id"] = sender_id

        customer = Customer(**customer_data)
        db.add(customer)
        await db.flush()
        logger.info(
            "Created new customer %s on %s for tenant %s",
            customer.id,
            channel,
            tenant_id,
        )

    return customer


# ── Message parsing ──────────────────────────────────────────────────────────


def _extract_message_data(entry: dict) -> list[dict]:
    """Extract individual messages from a Meta webhook payload entry."""
    messages = []
    for change in entry.get("changes", []):
        value = change.get("value", {})
        messaging_product = value.get("messaging_product")  # whatsapp

        for msg in value.get("messages", []):
            message_data = {
                "messaging_product": messaging_product,
                "channel": "whatsapp",  # determined from context
                "phone_number_id": value.get("metadata", {}).get(
                    "phone_number_id"
                ),
                "sender_id": msg.get("from"),  # customer's phone / IG ID
                "message_id": msg.get("id"),
                "timestamp": msg.get("timestamp"),
                "type": msg.get("type", "text"),
                "profile_name": (
                    value.get("contacts", [{}])[0].get("profile", {}).get("name")
                    if value.get("contacts")
                    else None
                ),
                "payload": msg,
            }

            # Parse message content by type
            msg_type = message_data["type"]
            payload = msg

            if msg_type == "text":
                message_data["text"] = payload.get("text", {}).get("body", "")
                message_data["context"] = payload.get("context")

            elif msg_type == "button":
                message_data["text"] = payload.get("button", {}).get("text", "")
                message_data["button_payload"] = payload.get("button", {}).get(
                    "payload"
                )

            elif msg_type == "interactive":
                interactive = payload.get("interactive", {})
                interactive_type = interactive.get("type")
                if interactive_type == "button_reply":
                    button_reply = interactive.get("button_reply", {})
                    message_data["text"] = button_reply.get("title", "")
                    message_data["button_id"] = button_reply.get("id")
                elif interactive_type == "list_reply":
                    list_reply = interactive.get("list_reply", {})
                    message_data["text"] = list_reply.get("title", "")
                    message_data["list_id"] = list_reply.get("id")
                message_data["interactive_type"] = interactive_type

            elif msg_type == "location":
                loc = payload.get("location", {})
                message_data["location"] = {
                    "lat": loc.get("latitude"),
                    "lon": loc.get("longitude"),
                    "address": loc.get("address"),
                    "name": loc.get("name"),
                }
                message_data["text"] = "[Shared a location]"

            elif msg_type in ("image", "video", "audio", "document"):
                media = payload.get(msg_type, {})
                message_data["media_id"] = media.get("id")
                message_data["media_mime_type"] = media.get("mime_type")
                message_data["media_caption"] = media.get("caption", "")
                message_data["text"] = media.get("caption") or f"[Sent {msg_type}]"

            else:
                message_data["text"] = f"[Unknown message type: {msg_type}]"

            messages.append(message_data)

        # Status updates (delivered, read, sent)
        for status_update in value.get("statuses", []):
            messages.append(
                {
                    "type": "status_update",
                    "channel": "whatsapp",
                    "message_id": status_update.get("id"),
                    "status": status_update.get("status"),  # sent, delivered, read, failed
                    "recipient_id": status_update.get("recipient_id"),
                    "timestamp": status_update.get("timestamp"),
                    "error": status_update.get("errors", [{}])[0]
                    if status_update.get("errors")
                    else None,
                }
            )

    return messages


# ── GET /webhook — verification ──────────────────────────────────────────────


@router.get("")
async def verify_webhook(
    hub_mode: str,
    hub_verify_token: str,
    hub_challenge: str,
) -> PlainTextResponse:
    """Handle Meta webhook verification challenge."""
    if hub_mode != "subscribe":
        raise HTTPException(status_code=400, detail="Invalid hub.mode")

    if hub_verify_token != settings.meta.verify_token:
        logger.warning(
            "Webhook verification failed: token mismatch. "
            "Expected '%s...', got '%s...'",
            settings.meta.verify_token[:8],
            hub_verify_token[:8],
        )
        raise HTTPException(status_code=403, detail="Verification failed")

    logger.info("Webhook verified successfully")
    return PlainTextResponse(content=hub_challenge, status_code=200)


# ── POST /webhook — receive messages ─────────────────────────────────────────


@router.post("")
async def receive_webhook(
    request: Request,
    background_tasks: BackgroundTasks,
    db: AsyncSession = get_db,
) -> Response:
    """Receive and process incoming messages from Meta channels.

    Returns 200 immediately to prevent Meta retries.
    All processing happens in background tasks.
    """
    body = await request.body()
    signature = request.headers.get("X-Hub-Signature-256")

    # Signature verification
    if not _verify_meta_signature(body, signature):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid signature",
        )

    try:
        payload = json.loads(body)
    except json.JSONDecodeError as exc:
        logger.error("Invalid JSON payload: %s", exc)
        raise HTTPException(status_code=400, detail="Invalid JSON") from exc

    # Acknowledge immediately — Meta retries after 20s
    response = Response(status_code=200)

    # Process entries in background
    background_tasks.add_task(_process_webhook_payload, payload)

    return response


# ── Background processing ────────────────────────────────────────────────────


async def _process_webhook_payload(payload: dict) -> None:
    """Process the webhook payload asynchronously."""
    object_type = payload.get("object")

    # Route by object type (whatsapp business account, instagram, page)
    if object_type == "whatsapp_business_account":
        channel = "whatsapp"
    elif object_type == "instagram":
        channel = "instagram"
    elif object_type == "page":
        channel = "messenger"
    else:
        logger.warning("Unknown webhook object type: %s", object_type)
        return

    for entry in payload.get("entry", []):
        messages = _extract_message_data(entry)

        for msg in messages:
            # Skip status updates for now (handle separately if needed)
            if msg.get("type") == "status_update":
                await _handle_status_update(msg)
                continue

            # Process actual messages
            try:
                await _handle_incoming_message(channel, msg)
            except Exception as exc:
                logger.error(
                    "Failed to process message %s: %s", msg.get("message_id"), exc
                )


async def _handle_incoming_message(channel: str, msg: dict) -> None:
    """Process a single incoming message through the AI pipeline."""
    from app.services.ai_router import AIRouter
    from app.services.conversation_manager import ConversationManager

    tenant_id = _resolve_tenant(channel, msg)
    if not tenant_id:
        logger.error("Could not resolve tenant for message on %s", channel)
        return

    # Create/get customer
    async with get_db() as db:  # type: ignore[call-arg]
        customer = await _get_or_create_customer(
            db=db,
            tenant_id=tenant_id,
            channel=channel,
            sender_id=msg["sender_id"],
            sender_name=msg.get("profile_name"),
        )
        await db.commit()

    # Emit event for real-time dashboard
    event = MessageReceived(
        tenant_id=tenant_id,
        channel=channel,
        customer_id=str(customer.id),
        conversation_id="",  # filled by conversation manager
        message_text=msg.get("text", ""),
        message_id=msg["message_id"],
        media_urls=[msg["media_id"]] if msg.get("media_id") else [],
        location=msg.get("location"),
    )
    await EventBus.publish(event)

    # Route through AI
    router = AIRouter()
    result = await router.route(
        {
            "message": msg.get("text", ""),
            "customer_id": str(customer.id),
            "tenant_id": tenant_id,
            "channel": channel,
            "message_type": msg.get("type"),
            "button_payload": msg.get("button_payload"),
            "location": msg.get("location"),
            "media_caption": msg.get("media_caption"),
            "profile_name": msg.get("profile_name"),
            "message_id": msg["message_id"],
            "sender_id": msg["sender_id"],
        }
    )

    logger.info(
        "AI routed message %s: stage=%s, model=%s, cost=$%s",
        msg["message_id"],
        result.get("stage"),
        result.get("model"),
        result.get("cost_usd", 0),
    )


async def _handle_status_update(msg: dict) -> None:
    """Handle delivery/read status updates."""
    logger.debug(
        "Status update: message=%s status=%s",
        msg.get("message_id"),
        msg.get("status"),
    )
    # Could update message delivery_status in DB here
    # Emit event for real-time dashboard


def _resolve_tenant(channel: str, msg: dict) -> Optional[str]:
    """Resolve which tenant owns this phone number / IG account.

    In production, this maps from the phone_number_id or IG account ID
    to a tenant. For now, uses environment defaults.
    """
    # TODO: Implement tenant resolution via phone_number_id -> Tenant mapping
    # For MVP, return a default or look up from a mapping table
    phone_number_id = msg.get("phone_number_id")

    # In production: query Tenant table by whatsapp_phone_id
    # result = await db.execute(
    #     select(Tenant).where(Tenant.whatsapp_phone_id == phone_number_id)
    # )
    # tenant = result.scalar_one_or_none()
    # return str(tenant.id) if tenant else None

    # MVP fallback — single tenant mode
    import os

    return os.getenv("DEFAULT_TENANT_ID", "00000000-0000-0000-0000-000000000001")


# For type checking
from datetime import datetime, timezone  # noqa: E402
