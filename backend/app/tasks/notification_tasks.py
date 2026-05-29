"""
DataMonks — Celery Notification Tasks

Background tasks for notifications and maintenance:
- send_notification: Generic notification delivery
- process_webhook_retry: Retry failed webhook deliveries
- expire_old_carts: Clean up abandoned carts
"""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

from celery import shared_task

logger = logging.getLogger(__name__)


# ── send_notification ────────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def send_notification(
    self,
    channel: str,
    recipient_id: str,
    tenant_id: str,
    notification_type: str,
    payload: Dict[str, Any],
) -> Dict[str, Any]:
    """Send a generic notification via the specified channel.

    Args:
        channel: whatsapp, instagram, messenger, email, sms
        recipient_id: Target recipient identifier
        tenant_id: Tenant UUID
        notification_type: Type of notification (order_update, payment, promo, etc.)
        payload: Notification-specific data

    Returns:
        {"success": bool, "notification_id": str, "sent_at": str}
    """
    try:
        # Format message based on notification type
        message = _format_notification(notification_type, payload)

        if channel in ("whatsapp", "instagram", "messenger"):
            from app.services.meta_messaging import MetaMessagingService

            service = MetaMessagingService()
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
                    "Notification sent: type=%s, channel=%s, recipient=%s",
                    notification_type,
                    channel,
                    recipient_id,
                )
                return {
                    "success": True,
                    "notification_type": notification_type,
                    "channel": channel,
                    "recipient": recipient_id,
                    "sent_at": datetime.now(timezone.utc).isoformat(),
                }
            else:
                error = result.get("error", "Unknown error")
                raise self.retry(exc=Exception(error))
        else:
            # Other channels (email, SMS) — placeholder
            logger.info(
                "Notification queued for %s channel: type=%s", channel, notification_type
            )
            return {
                "success": True,
                "notification_type": notification_type,
                "channel": channel,
                "recipient": recipient_id,
                "queued": True,
                "sent_at": datetime.now(timezone.utc).isoformat(),
            }

    except Exception as exc:
        logger.error("Notification failed: %s", exc)
        raise self.retry(exc=exc) from exc


def _format_notification(notification_type: str, payload: Dict[str, Any]) -> str:
    """Format a notification message based on type and payload."""
    templates = {
        "order_confirmed": (
            "✅ *Order Confirmed!*\n\n"
            "Order: {order_number}\n"
            "Total: KES {total_kes:,.2f}\n\n"
            "We'll start preparing your order right away!\n\n"
            "Track: Reply *STATUS {order_number}*"
        ),
        "order_ready": (
            "🎉 *Your order is ready!*\n\n"
            "Order: {order_number}\n\n"
            "{fulfillment_message}\n\n"
            "Thank you for choosing us! 🙏"
        ),
        "payment_received": (
            "💰 *Payment Received!*\n\n"
            "Amount: KES {amount:,.2f}\n"
            "Receipt: {receipt_number}\n"
            "Order: {order_number}\n\n"
            "Thank you for your payment! We'll process your order now."
        ),
        "payment_failed": (
            "❌ *Payment Failed*\n\n"
            "We couldn't process your M-Pesa payment.\n\n"
            "Please ensure you:\n"
            "• Have sufficient M-Pesa balance\n"
            "• Entered the correct PIN\n\n"
            "Reply *RETRY* to try again."
        ),
        "booking_reminder": (
            "⏰ *Appointment Reminder*\n\n"
            "Service: {service_name}\n"
            "Date: {date}\n"
            "Time: {time}\n"
            "Location: {branch_name}\n\n"
            "See you soon! 👋"
        ),
        "booking_confirmed": (
            "✅ *Booking Confirmed!*\n\n"
            "{service_name}\n"
            "📅 {date} at {time}\n"
            "📍 {branch_name}\n\n"
            "Booking ID: {booking_id}\n\n"
            "Need to reschedule? Reply *RESCHEDULE {booking_id}*"
        ),
        "promo": (
            "🎉 *Special Offer!*\n\n"
            "{promo_title}\n\n"
            "{promo_description}\n\n"
            "Valid until: {valid_until}\n\n"
            "Reply *CLAIM* to take advantage of this offer!"
        ),
        "welcome": (
            "👋 *Welcome!*\n\n"
            "Hi {customer_name}, welcome to {business_name}!\n\n"
            "I'm your AI assistant. I can help you:\n"
            "🛍️ Browse and order products\n"
            "📅 Make bookings\n"
            "❓ Answer your questions\n\n"
            "What would you like to do today?"
        ),
    }

    template = templates.get(notification_type, "You have a new notification: {message}")

    try:
        return template.format(**payload)
    except KeyError:
        # Fallback: include all payload data
        return template.format(
            message=str(payload),
            **{k: v for k, v in payload.items() if isinstance(v, (str, int, float))},
        )


# ── process_webhook_retry ────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=5, default_retry_delay=120)
def process_webhook_retry(
    self,
    webhook_url: str,
    payload: Dict[str, Any],
    headers: Optional[Dict[str, str]] = None,
) -> Dict[str, Any]:
    """Retry a failed webhook delivery.

    Implements exponential backoff for webhook retries.
    """
    import httpx

    headers = headers or {"Content-Type": "application/json"}

    try:
        # Use sync httpx for Celery tasks
        response = httpx.post(
            webhook_url,
            json=payload,
            headers=headers,
            timeout=30.0,
        )
        response.raise_for_status()

        logger.info("Webhook retry succeeded: %s", webhook_url)
        return {
            "success": True,
            "url": webhook_url,
            "status_code": response.status_code,
            "attempt": self.request.retries,
        }

    except httpx.HTTPStatusError as exc:
        logger.warning(
            "Webhook retry %s/%s failed for %s: %s",
            self.request.retries,
            5,
            webhook_url,
            exc.response.status_code,
        )
        # Exponential backoff: 2min, 4min, 8min, 16min, 32min
        retry_delay = 120 * (2 ** self.request.retries)
        raise self.retry(exc=exc, countdown=retry_delay)

    except Exception as exc:
        logger.error("Webhook retry failed: %s", exc)
        raise self.retry(exc=exc) from exc


# ── expire_old_carts ─────────────────────────────────────────────────────────

@shared_task(bind=True)
def expire_old_carts(self) -> Dict[str, Any]:
    """Expire carts that have been inactive for more than 24 hours.

    Runs every 30 minutes via Celery Beat.
    """
    try:
        from app.core.database import AsyncSessionLocal
        from app.models.order import Cart
        from sqlalchemy import delete

        cutoff = datetime.now(timezone.utc) - timedelta(hours=24)

        async def _do_expire():
            async with AsyncSessionLocal() as db:
                result = await db.execute(
                    delete(Cart).where(Cart.expires_at < cutoff)
                )
                expired = result.rowcount or 0
                await db.commit()
                return {"expired_carts": expired}

        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(_do_expire())
        finally:
            loop.close()

        logger.info("Cart expiration completed: %s carts expired", result.get("expired_carts", 0))
        return result

    except Exception as exc:
        logger.error("Cart expiration failed: %s", exc)
        return {"error": str(exc)}
