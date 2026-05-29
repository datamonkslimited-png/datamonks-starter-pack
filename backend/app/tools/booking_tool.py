"""
DataMonks — Booking Tool: check_availability(service_id, date, branch_id)

Check availability of services/time slots and create bookings.
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, time, timedelta, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import and_, select
from sqlalchemy.ext.asyncio import AsyncSession

logger = logging.getLogger(__name__)

# ── Simulated booking data ───────────────────────────────────────────────────
# In production, this would query a bookings table

SERVICE_SLOTS: Dict[str, Dict[str, Any]] = {
    "haircut": {
        "name": "Haircut",
        "duration_minutes": 30,
        "default_price_kes": 500,
    },
    "massage": {
        "name": "Massage",
        "duration_minutes": 60,
        "default_price_kes": 2000,
    },
    "consultation": {
        "name": "Consultation",
        "duration_minutes": 45,
        "default_price_kes": 1500,
    },
    "facial": {
        "name": "Facial",
        "duration_minutes": 45,
        "default_price_kes": 1800,
    },
}


async def check_availability(
    service_id: str,
    date: str,
    tenant_id: str,
    branch_id: Optional[str] = None,
    db: Optional[AsyncSession] = None,
) -> Dict[str, Any]:
    """Check available time slots for a service on a given date.

    Args:
        service_id: Service identifier (e.g., 'haircut', 'massage')
        date: Date in YYYY-MM-DD format
        tenant_id: Tenant UUID string
        branch_id: Optional branch filter

    Returns:
        {"available": bool, "slots": [...], "service_name": str}
    """
    try:
        # Parse date
        check_date = datetime.strptime(date, "%Y-%m-%d").date()
        today = datetime.now(timezone.utc).date()

        if check_date < today:
            return {
                "available": False,
                "slots": [],
                "service_name": SERVICE_SLOTS.get(service_id, {}).get("name", service_id),
                "error": "Cannot book for past dates",
            }

        # Generate time slots (9 AM to 5 PM, 30-min intervals)
        service_info = SERVICE_SLOTS.get(service_id, {})
        duration = service_info.get("duration_minutes", 30)

        slots = []
        start_time = time(9, 0)
        end_time = time(17, 0)

        current = datetime.combine(check_date, start_time)
        end = datetime.combine(check_date, end_time)

        # Simulate some slots being booked
        booked_slots = _get_simulated_booked_slots(service_id, check_date)

        while current + timedelta(minutes=duration) <= end:
            slot_time = current.strftime("%H:%M")
            is_booked = slot_time in booked_slots

            slots.append({
                "time": slot_time,
                "available": not is_booked,
                "duration_minutes": duration,
            })
            current += timedelta(minutes=30)

        available_slots = [s for s in slots if s["available"]]

        return {
            "available": len(available_slots) > 0,
            "slots": slots,
            "available_count": len(available_slots),
            "service_id": service_id,
            "service_name": service_info.get("name", service_id),
            "date": date,
            "branch_id": branch_id,
            "price_kes": service_info.get("default_price_kes", 0),
        }

    except ValueError as exc:
        return {
            "available": False,
            "slots": [],
            "service_name": service_id,
            "error": f"Invalid date format. Use YYYY-MM-DD: {exc}",
        }


async def create_booking(
    service_id: str,
    customer_id: str,
    date: str,
    time_slot: str,
    tenant_id: str,
    branch_id: Optional[str] = None,
    notes: Optional[str] = None,
    db: Optional[AsyncSession] = None,
) -> Dict[str, Any]:
    """Create a new booking.

    Args:
        service_id: Service identifier
        customer_id: Customer UUID
        date: Date in YYYY-MM-DD format
        time_slot: Time in HH:MM format
        tenant_id: Tenant UUID
        branch_id: Optional branch
        notes: Optional booking notes

    Returns:
        {"success": bool, "booking_id": str, "details": {...}}
    """
    try:
        # Verify slot is available
        availability = await check_availability(
            service_id=service_id,
            date=date,
            tenant_id=tenant_id,
            branch_id=branch_id,
        )

        slot = next(
            (s for s in availability.get("slots", []) if s["time"] == time_slot),
            None,
        )

        if not slot:
            return {
                "success": False,
                "error": f"Time slot {time_slot} not found",
            }

        if not slot["available"]:
            return {
                "success": False,
                "error": f"Time slot {time_slot} is already booked",
            }

        # In production: insert into bookings table
        booking_id = f"BK-{uuid.uuid4().hex[:8].upper()}"

        return {
            "success": True,
            "booking_id": booking_id,
            "details": {
                "service_id": service_id,
                "service_name": availability["service_name"],
                "customer_id": customer_id,
                "date": date,
                "time": time_slot,
                "duration_minutes": slot["duration_minutes"],
                "branch_id": branch_id,
                "price_kes": availability["price_kes"],
                "notes": notes,
                "status": "confirmed",
            },
            "message": (
                f"Booking confirmed! Your {availability['service_name']} "
                f"is scheduled for {date} at {time_slot}. "
                f"Booking ID: {booking_id}"
            ),
        }

    except Exception as exc:
        logger.error("Booking creation failed: %s", exc)
        return {
            "success": False,
            "error": str(exc),
        }


def _get_simulated_booked_slots(service_id: str, date) -> set:
    """Simulate some booked slots for demo purposes."""
    # Deterministic "random" based on date and service
    import hashlib

    seed = hashlib.md5(f"{service_id}-{date.isoformat()}".encode()).hexdigest()
    # Mark ~30% of slots as booked
    all_slots = [
        "09:00", "09:30", "10:00", "10:30", "11:00", "11:30",
        "12:00", "12:30", "13:00", "13:30", "14:00", "14:30",
        "15:00", "15:30", "16:00", "16:30",
    ]
    booked = set()
    for i, slot in enumerate(all_slots):
        if int(seed[i % len(seed)], 16) % 3 == 0:
            booked.add(slot)
    return booked


async def get_services(tenant_id: str) -> List[Dict[str, Any]]:
    """Get list of available services for a tenant."""
    # In production: query services table filtered by tenant
    return [
        {
            "id": sid,
            "name": info.get("name", sid.title()),
            "duration_minutes": info.get("duration_minutes", 30),
            "price_kes": info.get("default_price_kes", 0),
        }
        for sid, info in SERVICE_SLOTS.items()
    ]
