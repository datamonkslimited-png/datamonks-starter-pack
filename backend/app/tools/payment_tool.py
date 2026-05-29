"""
DataMonks — Payment Tool: trigger_mpesa_push(phone, amount, account_reference)

Initiates M-Pesa STK Push for in-chat payments.
"""

from __future__ import annotations

import logging
import re
from typing import Any, Dict, Optional

from app.services.mpesa_service import MPesaService

logger = logging.getLogger(__name__)


async def trigger_mpesa_push(
    phone_number: str,
    amount: float,
    account_reference: str,
    tenant_id: Optional[str] = None,
) -> Dict[str, Any]:
    """Trigger an M-Pesa STK Push payment request.

    The customer receives a popup on their phone to enter their M-Pesa PIN.

    Args:
        phone_number: Customer phone number (2547XXXXXXXX, 07XX, or +2547XX)
        amount: Amount in Kenyan Shillings (KES)
        account_reference: Order number or payment reference
        tenant_id: Optional tenant ID for multi-tenant M-Pesa configs

    Returns:
        {"success": bool, "checkout_request_id": str, "message": str}
    """
    try:
        # Validate phone number
        normalized = _normalize_phone(phone_number)
        if not normalized:
            return {
                "success": False,
                "error": "Invalid phone number. Please use format: 07XX XXX XXX or 2547XX XXX XXX",
                "checkout_request_id": None,
            }

        # Validate amount
        if amount <= 0:
            return {
                "success": False,
                "error": "Amount must be greater than 0",
                "checkout_request_id": None,
            }

        if amount < 1:
            return {
                "success": False,
                "error": "Minimum M-Pesa amount is KES 1",
                "checkout_request_id": None,
            }

        if amount > 150000:
            return {
                "success": False,
                "error": "Maximum M-Pesa amount is KES 150,000",
                "checkout_request_id": None,
            }

        # Initiate STK Push
        mpesa = MPesaService()
        result = await mpesa.initiate_stk_push(
            phone_number=normalized,
            amount=amount,
            account_reference=account_reference,
            transaction_desc=f"Payment for {account_reference}",
        )

        await mpesa.close()

        if result.get("success"):
            checkout_id = result.get("checkout_request_id", "")
            return {
                "success": True,
                "checkout_request_id": checkout_id,
                "merchant_request_id": result.get("merchant_request_id"),
                "message": (
                    f"✅ Payment request sent!\n\n"
                    f"Amount: *KES {amount:,.2f}*\n"
                    f"Phone: *{normalized}*\n\n"
                    f"Please check your phone and enter your M-Pesa PIN to complete the payment.\n\n"
                    f"Reference: {account_reference}"
                ),
            }
        else:
            error_msg = result.get("error", "Payment initiation failed")
            logger.error("M-Pesa STK Push failed: %s", error_msg)
            return {
                "success": False,
                "error": error_msg,
                "checkout_request_id": None,
                "message": (
                    "❌ Sorry, I couldn't initiate the payment.\n"
                    f"Error: {error_msg}\n\n"
                    "Please try again or use a different payment method."
                ),
            }

    except Exception as exc:
        logger.error("Payment tool failed: %s", exc)
        return {
            "success": False,
            "error": str(exc),
            "checkout_request_id": None,
            "message": "Sorry, something went wrong with the payment. Please try again.",
        }


def _normalize_phone(phone: str) -> Optional[str]:
    """Normalize a phone number to 2547XXXXXXXX format.

    Handles various input formats common in Kenya:
    - 0712 345 678
    - 712345678
    - +254712345678
    - 254712345678
    """
    if not phone:
        return None

    # Remove all non-digit characters
    digits = re.sub(r"\D", "", phone)

    # Remove leading + if present
    digits = digits.lstrip("+")

    # Handle different formats
    if digits.startswith("254") and len(digits) == 12:
        # Already in correct format: 2547XXXXXXXX
        return digits

    if digits.startswith("0") and len(digits) == 10:
        # Format: 07XXXXXXXX -> 2547XXXXXXXX
        return "254" + digits[1:]

    if len(digits) == 9 and digits.startswith("7"):
        # Format: 7XXXXXXXX -> 2547XXXXXXXX
        return "254" + digits

    if len(digits) == 12 and digits.startswith("254"):
        return digits

    # Doesn't match known Kenyan formats
    return None


async def validate_phone_for_mpesa(phone_number: str) -> Dict[str, Any]:
    """Check if a phone number is valid for M-Pesa payments."""
    normalized = _normalize_phone(phone_number)

    if not normalized:
        return {
            "valid": False,
            "normalized": None,
            "error": "Invalid phone number format",
        }

    # Check it's a Safaricom number
    safaricom_prefixes = ("25470", "25471", "25472", "25479", "25474", "25475", "25476", "25477", "25478")
    is_safaricom = any(normalized.startswith(p) for p in safaricom_prefixes)

    return {
        "valid": True,
        "normalized": normalized,
        "is_safaricom": is_safaricom,
        "warning": None if is_safaricom else "This may not be a Safaricom number. M-Pesa requires a Safaricom line.",
    }
