"""
DataMonks — M-Pesa Daraja API Integration

- STK Push (customer enters PIN on their phone)
- Callback handling for payment confirmation
- Query transaction status
- Sandbox support for testing
"""

from __future__ import annotations

import base64
import json
import logging
from datetime import datetime
from typing import Any, Dict, Optional

import httpx

from app.core.config import settings

logger = logging.getLogger(__name__)


class MPesaService:
    """M-Pesa Daraja API client for payment processing."""

    def __init__(self):
        self.environment = settings.mpesa.environment
        self.consumer_key = settings.mpesa.consumer_key
        self.consumer_secret = settings.mpesa.consumer_secret
        self.shortcode = settings.mpesa.shortcode
        self.passkey = settings.mpesa.passkey
        self.callback_url = settings.mpesa.callback_url
        self.client = httpx.AsyncClient(timeout=30.0)

    # ── Auth ───────────────────────────────────────────────────────────────────

    async def _get_access_token(self) -> str:
        """Get OAuth access token from Safaricom."""
        if self.environment == "production":
            url = settings.mpesa.oauth_url_production
        else:
            url = settings.mpesa.oauth_url_sandbox

        credentials = base64.b64encode(
            f"{self.consumer_key}:{self.consumer_secret}".encode()
        ).decode()

        headers = {"Authorization": f"Basic {credentials}"}

        response = await self.client.get(url, headers=headers)
        response.raise_for_status()
        data = response.json()

        return data["access_token"]

    # ── STK Push ───────────────────────────────────────────────────────────────

    async def initiate_stk_push(
        self,
        phone_number: str,
        amount: float,
        account_reference: str,
        transaction_desc: str = "DataMonks Payment",
    ) -> Dict[str, Any]:
        """Initiate an M-Pesa STK Push (Lipa na M-Pesa Online).

        Args:
            phone_number: Customer phone in format 2547XXXXXXXX
            amount: Amount in KES
            account_reference: Order number or identifier
            transaction_desc: Description shown to customer

        Returns:
            {"success": bool, "checkout_request_id": str, "merchant_request_id": str,
             "response_code": str, "response_description": str}
        """
        try:
            access_token = await self._get_access_token()

            # Normalize phone number
            phone = self._normalize_phone(phone_number)

            # Generate password and timestamp
            timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
            password = base64.b64encode(
                f"{self.shortcode}{self.passkey}{timestamp}".encode()
            ).decode()

            payload = {
                "BusinessShortCode": self.shortcode,
                "Password": password,
                "Timestamp": timestamp,
                "TransactionType": "CustomerPayBillOnline",
                "Amount": int(amount),
                "PartyA": phone,
                "PartyB": self.shortcode,
                "PhoneNumber": phone,
                "CallBackURL": self.callback_url,
                "AccountReference": account_reference[:12],  # Max 12 chars
                "TransactionDesc": transaction_desc[:13],  # Max 13 chars
            }

            if self.environment == "production":
                url = settings.mpesa.stk_push_url_production
            else:
                url = settings.mpesa.stk_push_url_sandbox

            headers = {
                "Authorization": f"Bearer {access_token}",
                "Content-Type": "application/json",
            }

            logger.info(
                "Initiating STK push: phone=%s, amount=%s, ref=%s",
                phone,
                amount,
                account_reference,
            )

            response = await self.client.post(url, json=payload, headers=headers)
            response.raise_for_status()
            data = response.json()

            if data.get("ResponseCode") == "0":
                return {
                    "success": True,
                    "checkout_request_id": data.get("CheckoutRequestID"),
                    "merchant_request_id": data.get("MerchantRequestID"),
                    "response_code": data.get("ResponseCode"),
                    "response_description": data.get("ResponseDescription"),
                    "customer_message": data.get("CustomerMessage"),
                }
            else:
                logger.error("STK Push failed: %s", data)
                return {
                    "success": False,
                    "error": data.get("ResponseDescription", "Unknown error"),
                    "response_code": data.get("ResponseCode"),
                }

        except httpx.HTTPStatusError as exc:
            logger.error("M-Pesa HTTP error: %s", exc.response.text)
            return {"success": False, "error": f"M-Pesa API error: {exc.response.status_code}"}
        except Exception as exc:
            logger.error("STK Push failed: %s", exc)
            return {"success": False, "error": str(exc)}

    # ── Callback processing ────────────────────────────────────────────────────

    @staticmethod
    def process_callback(callback_body: dict) -> Dict[str, Any]:
        """Process M-Pesa callback payload.

        Safaricom sends a POST to our callback URL with payment result.
        """
        try:
            stk_callback = callback_body.get("Body", {}).get("stkCallback", {})

            result_code = stk_callback.get("ResultCode")
            result_desc = stk_callback.get("ResultDesc")
            merchant_request_id = stk_callback.get("MerchantRequestID")
            checkout_request_id = stk_callback.get("CheckoutRequestID")

            if result_code == 0:
                # Success — extract payment details
                callback_metadata = stk_callback.get("CallbackMetadata", {}).get(
                    "Item", []
                )
                metadata = {item.get("Name"): item.get("Value") for item in callback_metadata}

                return {
                    "success": True,
                    "status": "paid",
                    "result_code": result_code,
                    "result_desc": result_desc,
                    "merchant_request_id": merchant_request_id,
                    "checkout_request_id": checkout_request_id,
                    "amount": metadata.get("Amount"),
                    "mpesa_receipt": metadata.get("MpesaReceiptNumber"),
                    "phone_number": metadata.get("PhoneNumber"),
                    "transaction_date": metadata.get("TransactionDate"),
                }
            else:
                # Failed
                logger.warning(
                    "M-Pesa payment failed: %s - %s", result_code, result_desc
                )
                return {
                    "success": False,
                    "status": "failed",
                    "result_code": result_code,
                    "result_desc": result_desc,
                    "merchant_request_id": merchant_request_id,
                    "checkout_request_id": checkout_request_id,
                }

        except Exception as exc:
            logger.error("Failed to process M-Pesa callback: %s", exc)
            return {"success": False, "error": str(exc)}

    # ── Query transaction status ───────────────────────────────────────────────

    async def query_transaction_status(
        self, checkout_request_id: str
    ) -> Dict[str, Any]:
        """Query the status of an STK Push transaction."""
        try:
            access_token = await self._get_access_token()

            timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
            password = base64.b64encode(
                f"{self.shortcode}{self.passkey}{timestamp}".encode()
            ).decode()

            payload = {
                "BusinessShortCode": self.shortcode,
                "Password": password,
                "Timestamp": timestamp,
                "CheckoutRequestID": checkout_request_id,
            }

            if self.environment == "production":
                url = "https://api.safaricom.co.ke/mpesa/stkpushquery/v1/query"
            else:
                url = "https://sandbox.safaricom.co.ke/mpesa/stkpushquery/v1/query"

            headers = {
                "Authorization": f"Bearer {access_token}",
                "Content-Type": "application/json",
            }

            response = await self.client.post(url, json=payload, headers=headers)
            response.raise_for_status()
            data = response.json()

            return {
                "success": data.get("ResultCode") == "0",
                "result_code": data.get("ResultCode"),
                "result_desc": data.get("ResultDesc"),
                "checkout_request_id": checkout_request_id,
            }

        except Exception as exc:
            logger.error("Transaction query failed: %s", exc)
            return {"success": False, "error": str(exc)}

    # ── Helpers ────────────────────────────────────────────────────────────────

    @staticmethod
    def _normalize_phone(phone: str) -> str:
        """Normalize phone number to 2547XXXXXXXX format."""
        phone = phone.strip().replace(" ", "").replace("-", "")
        if phone.startswith("0"):
            phone = "254" + phone[1:]
        if phone.startswith("+"):
            phone = phone[1:]
        if not phone.startswith("254"):
            phone = "254" + phone
        return phone

    async def close(self) -> None:
        """Close the HTTP client."""
        await self.client.aclose()
