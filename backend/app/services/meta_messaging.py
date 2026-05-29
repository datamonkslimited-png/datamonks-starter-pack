"""
DataMonks — Meta Cloud API Messaging Service

Send messages via WhatsApp, Instagram DM, and Messenger.
Supports: text, templates, interactive (buttons/lists), media.
Includes rate limiting and delivery tracking.
"""

from __future__ import annotations

import logging
from typing import Any, Dict, List, Optional

import httpx

from app.core.config import settings
from app.core.redis import rate_limit_or_429

logger = logging.getLogger(__name__)

# ── Base URL builder ─────────────────────────────────────────────────────────

META_API_BASE = f"{settings.meta.base_url}/{settings.meta.api_version}"


class MetaMessagingService:
    """Unified service for sending messages via Meta Cloud APIs."""

    def __init__(self):
        self.client = httpx.AsyncClient(timeout=30.0)

    async def _send(
        self,
        endpoint: str,
        payload: dict,
        access_token: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Send a POST request to Meta Graph API."""
        token = access_token or settings.meta.whatsapp_access_token
        url = f"{META_API_BASE}/{endpoint}"
        headers = {
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
        }

        try:
            response = await self.client.post(url, json=payload, headers=headers)
            response.raise_for_status()
            data = response.json()
            logger.debug("Meta API response: %s", data)
            return {"success": True, "data": data}
        except httpx.HTTPStatusError as exc:
            logger.error(
                "Meta API error: %s - %s", exc.response.status_code, exc.response.text
            )
            return {"success": False, "error": exc.response.text}
        except Exception as exc:
            logger.error("Meta API request failed: %s", exc)
            return {"success": False, "error": str(exc)}

    # ── WhatsApp ─────────────────────────────────────────────────────────────

    async def send_whatsapp_text(
        self,
        to: str,
        message: str,
        preview_url: bool = False,
    ) -> Dict[str, Any]:
        """Send a plain text WhatsApp message.

        Args:
            to: Recipient phone number in international format (2547XXXXXXXX)
            message: Message text (max 4096 chars)
            preview_url: Whether to show link previews
        """
        await rate_limit_or_429(
            key="meta:whatsapp:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        payload = {
            "messaging_product": "whatsapp",
            "recipient_type": "individual",
            "to": to,
            "type": "text",
            "text": {"body": message, "preview_url": preview_url},
        }

        return await self._send(
            f"{settings.meta.whatsapp_phone_id}/messages",
            payload,
        )

    async def send_whatsapp_template(
        self,
        to: str,
        template_name: str,
        language_code: str = "en",
        components: Optional[List[dict]] = None,
    ) -> Dict[str, Any]:
        """Send a WhatsApp message template (required for first contact)."""
        await rate_limit_or_429(
            key="meta:whatsapp:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        payload: Dict[str, Any] = {
            "messaging_product": "whatsapp",
            "to": to,
            "type": "template",
            "template": {
                "name": template_name,
                "language": {"code": language_code},
            },
        }
        if components:
            payload["template"]["components"] = components

        return await self._send(
            f"{settings.meta.whatsapp_phone_id}/messages",
            payload,
        )

    async def send_whatsapp_interactive_buttons(
        self,
        to: str,
        body_text: str,
        buttons: List[Dict[str, str]],
        header_text: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Send a WhatsApp interactive message with buttons.

        Args:
            buttons: [{"id": "btn_1", "title": "Yes"}, ...] max 3 buttons
        """
        await rate_limit_or_429(
            key="meta:whatsapp:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        interactive: Dict[str, Any] = {
            "type": "button",
            "body": {"text": body_text},
            "action": {
                "buttons": [
                    {"type": "reply", "reply": {"id": b["id"], "title": b["title"]}}
                    for b in buttons[:3]
                ]
            },
        }
        if header_text:
            interactive["header"] = {"type": "text", "text": header_text}

        payload = {
            "messaging_product": "whatsapp",
            "to": to,
            "type": "interactive",
            "interactive": interactive,
        }

        return await self._send(
            f"{settings.meta.whatsapp_phone_id}/messages",
            payload,
        )

    async def send_whatsapp_interactive_list(
        self,
        to: str,
        body_text: str,
        button_label: str,
        sections: List[Dict[str, Any]],
        header_text: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Send a WhatsApp interactive list message.

        Args:
            sections: [{"title": "Category", "rows": [{"id": "r1", "title": "Item", "description": "Desc"}]}]
        """
        await rate_limit_or_429(
            key="meta:whatsapp:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        interactive: Dict[str, Any] = {
            "type": "list",
            "body": {"text": body_text},
            "action": {
                "button": button_label,
                "sections": sections,
            },
        }
        if header_text:
            interactive["header"] = {"type": "text", "text": header_text}

        payload = {
            "messaging_product": "whatsapp",
            "to": to,
            "type": "interactive",
            "interactive": interactive,
        }

        return await self._send(
            f"{settings.meta.whatsapp_phone_id}/messages",
            payload,
        )

    async def send_whatsapp_location_request(
        self,
        to: str,
        body_text: str = "Please share your location so we can find the nearest branch or calculate delivery.",
    ) -> Dict[str, Any]:
        """Send a WhatsApp message requesting the user's location."""
        return await self.send_whatsapp_text(to, body_text)

    # ── Instagram DM ─────────────────────────────────────────────────────────

    async def send_instagram_dm(
        self,
        to_ig_id: str,
        message: str,
    ) -> Dict[str, Any]:
        """Send a direct message via Instagram."""
        await rate_limit_or_429(
            key="meta:instagram:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        payload = {
            "recipient": {"id": to_ig_id},
            "message": {"text": message},
        }

        return await self._send(
            f"me/messages",
            payload,
            access_token=settings.meta.instagram_access_token,
        )

    # ── Messenger ────────────────────────────────────────────────────────────

    async def send_messenger_message(
        self,
        to_psid: str,
        message: str,
    ) -> Dict[str, Any]:
        """Send a message via Facebook Messenger."""
        await rate_limit_or_429(
            key="meta:messenger:outbound",
            max_requests=settings.rate_limit.meta_outbound_per_second,
            window_seconds=1,
        )

        payload = {
            "recipient": {"id": to_psid},
            "message": {"text": message},
        }

        return await self._send(
            f"me/messages",
            payload,
            access_token=settings.meta.messenger_access_token,
        )

    # ── Unified send ─────────────────────────────────────────────────────────

    async def send_message(
        self,
        channel: str,
        recipient_id: str,
        message: str,
        message_type: str = "text",
    ) -> Dict[str, Any]:
        """Send a message via any channel (unified interface)."""
        if channel == "whatsapp":
            return await self.send_whatsapp_text(recipient_id, message)
        elif channel == "instagram":
            return await self.send_instagram_dm(recipient_id, message)
        elif channel == "messenger":
            return await self.send_messenger_message(recipient_id, message)
        else:
            return {"success": False, "error": f"Unknown channel: {channel}"}

    # ── Templates ────────────────────────────────────────────────────────────

    async def send_welcome_message(self, channel: str, recipient_id: str, name: str) -> Dict[str, Any]:
        """Send a personalized welcome message."""
        message = (
            f"Hello {name}! 👋 Welcome to DataMonks.\n\n"
            "I'm your AI assistant. I can help you:\n"
            "🛍️ Browse products & place orders\n"
            "📅 Make bookings & reservations\n"
            "❓ Answer questions about our services\n\n"
            "What can I help you with today?"
        )
        return await self.send_message(channel, recipient_id, message)

    async def send_order_confirmation(
        self,
        channel: str,
        recipient_id: str,
        order_number: str,
        total_kes: float,
        items: List[Dict[str, Any]],
    ) -> Dict[str, Any]:
        """Send an order confirmation message."""
        items_text = "\n".join(
            f"• {item.get('name', 'Item')} x{item.get('quantity', 1)} — KES {item.get('price', 0)}"
            for item in items
        )
        message = (
            f"✅ Order Confirmed!\n\n"
            f"Order: {order_number}\n"
            f"\n{items_text}\n"
            f"\n💰 Total: KES {total_kes:,.2f}\n\n"
            f"You'll receive an M-Pesa payment prompt shortly. "
            f"Once paid, we'll start preparing your order!"
        )
        return await self.send_message(channel, recipient_id, message)

    async def send_booking_reminder(
        self,
        channel: str,
        recipient_id: str,
        service_name: str,
        date: str,
        time: str,
        branch_name: str,
    ) -> Dict[str, Any]:
        """Send a booking reminder."""
        message = (
            f"⏰ Reminder: You have a {service_name} appointment tomorrow!\n\n"
            f"📅 Date: {date}\n"
            f"🕐 Time: {time}\n"
            f"📍 Location: {branch_name}\n\n"
            f"Need to reschedule? Just reply 'reschedule' and I'll help you."
        )
        return await self.send_message(channel, recipient_id, message)

    async def close(self) -> None:
        """Close the HTTP client."""
        await self.client.aclose()
