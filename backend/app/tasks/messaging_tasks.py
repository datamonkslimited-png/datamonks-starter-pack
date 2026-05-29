"""
DataMonks — Celery Messaging Tasks

Background tasks for outbound messaging:
- send_delayed_message: Schedule a message for later delivery
- send_follow_up: Automated follow-up after conversation or order
- send_abandoned_cart_reminder: Nudge customers with items in cart
- process_bulk_message: Send messages to a list of recipients
"""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from celery import shared_task

from app.core.events import emit_event, MessageSent

logger = logging.getLogger(__name__)


# ── send_delayed_message ─────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=3, default_retry_delay=60)
def send_delayed_message(
    self,
    channel: str,
    recipient_id: str,
    message: str,
    tenant_id: str,
    scheduled_at: Optional[str] = None,
) -> Dict[str, Any]:
    """Send a message after a delay.

    Args:
        channel: whatsapp, instagram, or messenger
        recipient_id: Phone number, IG ID, or PSID
        message: Message text
        tenant_id: Tenant UUID
        scheduled_at: ISO timestamp (for logging)
    """
    try:
        # Import here to avoid circular imports
        from app.services.meta_messaging import MetaMessagingService

        service = MetaMessagingService()

        # Run async function in sync context
        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(
                service.send_message(channel, recipient_id, message)
            )
        finally:
            loop.run_until_complete(service.close())
            loop.close()

        if result.get("success"):
            logger.info(
                "Delayed message sent to %s on %s for tenant %s",
                recipient_id,
                channel,
                tenant_id,
            )

            # Emit event
            emit_event(
                MessageSent(
                    tenant_id=tenant_id,
                    channel=channel,
                    customer_id=recipient_id,
                    conversation_id="",
                    message_text=message,
                )
            )

            return {
                "success": True,
                "channel": channel,
                "recipient": recipient_id,
                "sent_at": datetime.now(timezone.utc).isoformat(),
            }
        else:
            error = result.get("error", "Unknown error")
            logger.error("Failed to send delayed message: %s", error)
            raise self.retry(exc=Exception(error))

    except Exception as exc:
        logger.error("send_delayed_message failed: %s", exc)
        raise self.retry(exc=exc) from exc


# ── send_follow_up ───────────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=2)
def send_follow_up(
    self,
    channel: str,
    recipient_id: str,
    tenant_id: str,
    context: str,  # 'order_placed', 'booking_made', 'conversation_closed'
    context_data: Optional[Dict[str, Any]] = None,
) -> Dict[str, Any]:
    """Send an automated follow-up message based on context.

    Context-aware templates for different follow-up scenarios.
    """
    context_data = context_data or {}

    # Context-specific templates
    templates = {
        "order_placed": (
            "👋 Hi! Just checking in — how was your order?\n\n"
            "We hope you loved it! If you need anything else, just reply here.\n\n"
            "Reply with:\n• *Reorder* — to order again\n• *Help* — for support"
        ),
        "booking_made": (
            "⏰ Reminder: You have an upcoming appointment!\n\n"
            "We're looking forward to seeing you. If you need to reschedule, "
            "just reply 'reschedule' and I'll help you."
        ),
        "conversation_closed": (
            "Hello! 👋 We noticed we haven't heard from you in a while.\n\n"
            "Is there anything else I can help you with today?\n\n"
            "Reply with what you need, or say 'menu' to see options."
        ),
        "payment_pending": (
            "💳 Friendly reminder: Your payment is still pending.\n\n"
            "Reference: {account_reference}\n"
            "Amount: KES {amount}\n\n"
            "Would you like me to send the payment prompt again? Reply *YES* to proceed."
        ),
        "feedback_request": (
            "🌟 We'd love your feedback!\n\n"
            "How would you rate your experience with us?\n"
            "Reply: ⭐ (1-5)\n\n"
            "Your feedback helps us improve!"
        ),
    }

    template = templates.get(context, "Hello! Is there anything else I can help you with?")

    # Format template with context data
    try:
        message = template.format(**context_data)
    except KeyError:
        message = template

    # Send the message
    return send_delayed_message.delay(
        channel=channel,
        recipient_id=recipient_id,
        message=message,
        tenant_id=tenant_id,
    ).get(timeout=30)


# ── send_abandoned_cart_reminder ─────────────────────────────────────────────

@shared_task(bind=True, max_retries=2)
def send_abandoned_cart_reminder(
    self,
    channel: str,
    recipient_id: str,
    tenant_id: str,
    cart_items: List[Dict[str, Any]],
    cart_total: float,
    hours_abandoned: int = 2,
) -> Dict[str, Any]:
    """Send a reminder to customers with abandoned carts.

    Typically scheduled 2-24 hours after cart was last active.
    """
    # Format cart items
    items_text = "\n".join(
        f"• {item.get('name', 'Item')} x{item.get('quantity', 1)} — "
        f"KES {item.get('price_kes', 0):,.0f}"
        for item in cart_items[:5]  # Max 5 items
    )

    if hours_abandoned <= 2:
        message = (
            f"👋 Hi! You still have items in your cart:\n\n"
            f"{items_text}\n\n"
            f"💰 Total: KES {cart_total:,.2f}\n\n"
            f"Would you like to complete your order? Reply *CHECKOUT* to proceed!"
        )
    elif hours_abandoned <= 24:
        message = (
            f"🛒 Don't forget about your cart!\n\n"
            f"{items_text}\n\n"
            f"💰 Total: KES {cart_total:,.2f}\n\n"
            f"Your cart is still saved. Reply *ORDER* to complete it, "
            f"or *CLEAR* to empty your cart."
        )
    else:
        # Final attempt with discount incentive
        discount = min(cart_total * 0.1, 500)  # 10% off, max 500 KES
        discounted_total = cart_total - discount
        message = (
            f"🎁 Special offer just for you!\n\n"
            f"Your cart is still waiting:\n"
            f"{items_text}\n\n"
            f"Original: ~~KES {cart_total:,.2f}~~\n"
            f"*Now: KES {discounted_total:,.2f}* (10% off!)\n\n"
            f"Reply *BUY* to claim this offer! Limited time. ⏰"
        )

    return send_delayed_message.delay(
        channel=channel,
        recipient_id=recipient_id,
        message=message,
        tenant_id=tenant_id,
    ).get(timeout=30)


# ── process_bulk_message ─────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=1)
def process_bulk_message(
    self,
    channel: str,
    tenant_id: str,
    recipients: List[str],
    message: str,
    rate_limit_per_second: int = 10,
) -> Dict[str, Any]:
    """Send a message to multiple recipients with rate limiting.

    Used for broadcast announcements, promotions, etc.
    """
    import time

    from app.services.meta_messaging import MetaMessagingService

    service = MetaMessagingService()
    sent = 0
    failed = 0
    errors = []

    loop = asyncio.new_event_loop()
    try:
        for recipient in recipients:
            try:
                result = loop.run_until_complete(
                    service.send_message(channel, recipient, message)
                )
                if result.get("success"):
                    sent += 1
                else:
                    failed += 1
                    errors.append(f"{recipient}: {result.get('error')}")

                # Rate limiting
                time.sleep(1.0 / rate_limit_per_second)

            except Exception as exc:
                failed += 1
                errors.append(f"{recipient}: {str(exc)}")
    finally:
        loop.run_until_complete(service.close())
        loop.close()

    logger.info(
        "Bulk message completed: %s sent, %s failed out of %s recipients",
        sent,
        failed,
        len(recipients),
    )

    return {
        "total_recipients": len(recipients),
        "sent": sent,
        "failed": failed,
        "errors": errors[:10],  # Return first 10 errors
    }
