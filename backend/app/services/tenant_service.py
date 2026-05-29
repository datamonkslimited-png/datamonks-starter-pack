"""
DataMonks — Tenant Management Service

- Check subscription status
- Enforce feature flags
- Check AI token quotas
- Graceful degradation when quota exceeded
"""

from __future__ import annotations

import logging
import uuid
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.tenant import Tenant, TenantUsage

logger = logging.getLogger(__name__)


class TenantService:
    """Manages tenant lifecycle, quotas, and feature enforcement."""

    def __init__(self, db: AsyncSession):
        self.db = db

    async def get_tenant(self, tenant_id: str) -> Optional[Tenant]:
        """Fetch a tenant by ID."""
        result = await self.db.execute(
            select(Tenant).where(Tenant.id == uuid.UUID(tenant_id))
        )
        return result.scalar_one_or_none()

    # ── Subscription ───────────────────────────────────────────────────────────

    async def is_subscription_active(self, tenant_id: str) -> bool:
        """Check if a tenant has an active subscription or valid trial."""
        tenant = await self.get_tenant(tenant_id)
        if not tenant:
            return False
        return tenant.is_subscription_active()

    async def get_subscription_status(self, tenant_id: str) -> Dict[str, Any]:
        """Get full subscription status for a tenant."""
        tenant = await self.get_tenant(tenant_id)
        if not tenant:
            return {"error": "Tenant not found"}

        return {
            "status": tenant.subscription_status,
            "is_active": tenant.is_subscription_active(),
            "plan": tenant.plan.name if tenant.plan else None,
            "trial_ends_at": (
                tenant.trial_ends_at.isoformat() if tenant.trial_ends_at else None
            ),
            "subscription_ends_at": (
                tenant.subscription_ends_at.isoformat()
                if tenant.subscription_ends_at
                else None
            ),
            "auto_renew": tenant.auto_renew,
        }

    # ── Feature flags ──────────────────────────────────────────────────────────

    async def get_features(self, tenant_id: str) -> Dict[str, Any]:
        """Get all enabled features for a tenant (merged plan + overrides)."""
        tenant = await self.get_tenant(tenant_id)
        if not tenant:
            return {}

        # Start with plan defaults
        features = dict(tenant.plan.features) if tenant.plan else {}

        # Apply tenant overrides
        overrides = tenant.feature_overrides or {}
        features.update(overrides)

        return features

    async def is_feature_enabled(self, tenant_id: str, feature_key: str) -> bool:
        """Check if a specific feature is enabled for a tenant."""
        features = await self.get_features(tenant_id)
        return features.get(feature_key, False)

    async def require_feature(self, tenant_id: str, feature_key: str) -> None:
        """Raise an exception if a feature is not enabled.

        Use as a guard at the start of feature-specific endpoints.
        """
        if not await self.is_feature_enabled(tenant_id, feature_key):
            raise FeatureNotEnabledError(
                f"Feature '{feature_key}' is not enabled for this tenant. "
                f"Please upgrade your plan."
            )

    # ── AI Quotas ──────────────────────────────────────────────────────────────

    async def get_usage(self, tenant_id: str) -> Optional[TenantUsage]:
        """Get current usage for a tenant."""
        result = await self.db.execute(
            select(TenantUsage).where(
                TenantUsage.tenant_id == uuid.UUID(tenant_id)
            )
        )
        return result.scalar_one_or_none()

    async def check_ai_quota(self, tenant_id: str) -> Dict[str, Any]:
        """Check if a tenant has remaining AI quota.

        Returns:
            {"allowed": bool, "remaining": int, "used": int, "limit": int,
             "percent_used": float, "warning_threshold": int}
        """
        tenant = await self.get_tenant(tenant_id)
        if not tenant:
            return {"allowed": False, "error": "Tenant not found"}

        # Get or create usage record
        usage = await self.get_usage(tenant_id)
        if not usage:
            # Create usage record
            usage = TenantUsage(
                tenant_id=uuid.UUID(tenant_id),
                max_ai_requests=tenant.plan.max_ai_requests_per_month if tenant.plan else 500,
                period_start=datetime.now(timezone.utc),
                period_end=datetime.now(timezone.utc),
            )
            self.db.add(usage)
            await self.db.flush()

        quota_limit = usage.max_ai_requests or 500
        used = usage.ai_requests_this_month or 0
        remaining = max(0, quota_limit - used)
        percent_used = (used / quota_limit * 100) if quota_limit > 0 else 100.0

        # Warnings at 80% and 95%
        warning_level = None
        if percent_used >= 95:
            warning_level = "critical"
        elif percent_used >= 80:
            warning_level = "warning"

        return {
            "allowed": remaining > 0,
            "remaining": remaining,
            "used": used,
            "limit": quota_limit,
            "percent_used": round(percent_used, 2),
            "warning_level": warning_level,
        }

    async def increment_ai_usage(
        self,
        tenant_id: str,
        tokens_input: int = 0,
        tokens_output: int = 0,
        cost_usd: float = 0.0,
    ) -> None:
        """Increment AI usage counters for a tenant."""
        usage = await self.get_usage(tenant_id)
        if not usage:
            logger.warning("No usage record for tenant %s, skipping increment", tenant_id)
            return

        usage.ai_requests_this_month = (usage.ai_requests_this_month or 0) + 1
        usage.ai_tokens_input_this_month = (
            usage.ai_tokens_input_this_month or 0
        ) + tokens_input
        usage.ai_tokens_output_this_month = (
            usage.ai_tokens_output_this_month or 0
        ) + tokens_output
        usage.ai_cost_usd_this_month = (
            (usage.ai_cost_usd_this_month or 0) + cost_usd
        )

        await self.db.flush()

    async def enforce_ai_quota(self, tenant_id: str) -> bool:
        """Enforce AI quota — return True if allowed, False if exceeded.

        When quota is exceeded, AI falls back to automation only (Stage 1).
        """
        quota = await self.check_ai_quota(tenant_id)
        if not quota.get("allowed", False):
            logger.warning(
                "AI quota exceeded for tenant %s: %s/%s requests used",
                tenant_id,
                quota.get("used", 0),
                quota.get("limit", 0),
            )
            return False
        return True

    # ── Graceful degradation ───────────────────────────────────────────────────

    async def get_ai_model_for_request(
        self, tenant_id: str, preferred_stage: int = 3
    ) -> int:
        """Determine the appropriate AI stage based on tenant status.

        Returns the stage to use (1, 2, or 3), potentially downgrading
        based on subscription status and quota.
        """
        # Check subscription
        if not await self.is_subscription_active(tenant_id):
            logger.info("Tenant %s subscription inactive, using automation only", tenant_id)
            return 1

        # Check AI quota
        quota_allowed = await self.enforce_ai_quota(tenant_id)
        if not quota_allowed:
            logger.info("Tenant %s AI quota exceeded, using automation only", tenant_id)
            return 1

        # Check plan tier limits
        tenant = await self.get_tenant(tenant_id)
        if tenant and tenant.plan:
            # Starter plan: max Stage 2
            if tenant.plan.tier == "starter" and preferred_stage > 2:
                return 2
            # Free plan: Stage 1 only
            if tenant.plan.tier == "free" and preferred_stage > 1:
                return 1

        return preferred_stage


class FeatureNotEnabledError(Exception):
    """Raised when a tenant tries to use a feature not in their plan."""
    pass
