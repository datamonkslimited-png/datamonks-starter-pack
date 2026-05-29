"""
DataMonks — Authentication & Authorization Utilities

- bcrypt password hashing
- JWT token creation / verification
- Tenant-aware token payload (tenant_id, role)
- Role-based access control (RBAC) dependencies
"""

from __future__ import annotations

import logging
from datetime import datetime, timedelta, timezone
from enum import Enum
from typing import Any, Dict, Optional

from fastapi import Depends, HTTPException, Security, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import JWTError, jwt
from passlib.context import CryptContext

from app.core.config import settings

logger = logging.getLogger(__name__)

# ── Password hashing ─────────────────────────────────────────────────────────

pwd_context = CryptContext(schemes=["bcrypt"], deprecated="auto")


def hash_password(plain_password: str) -> str:
    """Hash a plaintext password using bcrypt."""
    return pwd_context.hash(plain_password)


def verify_password(plain_password: str, hashed_password: str) -> bool:
    """Verify a plaintext password against a bcrypt hash."""
    return pwd_context.verify(plain_password, hashed_password)


# ── Role enum ────────────────────────────────────────────────────────────────


class UserRole(str, Enum):
    SUPER_ADMIN = "super_admin"
    TENANT_OWNER = "tenant_owner"
    TENANT_ADMIN = "tenant_admin"
    STAFF = "staff"
    SUPPORT_AGENT = "support_agent"


# Role hierarchy: higher index = more permissions
ROLE_WEIGHTS = {
    UserRole.STAFF: 0,
    UserRole.SUPPORT_AGENT: 1,
    UserRole.TENANT_ADMIN: 2,
    UserRole.TENANT_OWNER: 3,
    UserRole.SUPER_ADMIN: 4,
}


# ── JWT tokens ───────────────────────────────────────────────────────────────


def create_access_token(
    user_id: str,
    tenant_id: str,
    role: UserRole,
    email: Optional[str] = None,
    extra_claims: Optional[Dict[str, Any]] = None,
) -> str:
    """Create a short-lived JWT access token with tenant context."""
    expire = datetime.now(timezone.utc) + timedelta(
        minutes=settings.jwt.access_token_expire_minutes
    )
    payload: Dict[str, Any] = {
        "sub": str(user_id),
        "tenant_id": str(tenant_id),
        "role": role.value,
        "email": email,
        "type": "access",
        "exp": expire,
        "iat": datetime.now(timezone.utc),
    }
    if extra_claims:
        payload.update(extra_claims)
    return jwt.encode(
        payload, settings.jwt.secret_key, algorithm=settings.jwt.algorithm
    )


def create_refresh_token(user_id: str, tenant_id: str) -> str:
    """Create a long-lived refresh token."""
    expire = datetime.now(timezone.utc) + timedelta(
        days=settings.jwt.refresh_token_expire_days
    )
    payload = {
        "sub": str(user_id),
        "tenant_id": str(tenant_id),
        "type": "refresh",
        "exp": expire,
        "iat": datetime.now(timezone.utc),
    }
    return jwt.encode(
        payload, settings.jwt.secret_key, algorithm=settings.jwt.algorithm
    )


def decode_token(token: str) -> Dict[str, Any]:
    """Decode and verify a JWT token. Raises ValueError on failure."""
    try:
        payload = jwt.decode(
            token,
            settings.jwt.secret_key,
            algorithms=[settings.jwt.algorithm],
            options={"require": ["sub", "exp", "type"]},
        )
        return payload
    except JWTError as exc:
        raise ValueError(f"Invalid token: {exc}") from exc


# ── Bearer scheme ────────────────────────────────────────────────────────────

bearer_scheme = HTTPBearer(auto_error=False)


# ── Typed user context ───────────────────────────────────────────────────────


class TenantUser:
    """Represents the currently authenticated user extracted from JWT."""

    def __init__(
        self,
        user_id: str,
        tenant_id: str,
        role: UserRole,
        email: Optional[str] = None,
    ):
        self.user_id = user_id
        self.tenant_id = tenant_id
        self.role = role
        self.email = email

    def has_role(self, minimum_role: UserRole) -> bool:
        """Check if user's role weight meets or exceeds the minimum."""
        return ROLE_WEIGHTS.get(self.role, -1) >= ROLE_WEIGHTS.get(
            minimum_role, 999
        )


# ── Dependencies ─────────────────────────────────────────────────────────────


async def get_current_user(
    credentials: HTTPAuthorizationCredentials = Security(bearer_scheme),
) -> TenantUser:
    """FastAPI dependency: extract and verify the current tenant user.

    Raises 401 if token is missing, expired, or malformed.
    """
    if not credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authorization header missing",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        payload = decode_token(credentials.credentials)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=str(exc),
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    if payload.get("type") != "access":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token type — access token required",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user_id: Optional[str] = payload.get("sub")
    tenant_id: Optional[str] = payload.get("tenant_id")
    role_str: Optional[str] = payload.get("role")

    if not all([user_id, tenant_id, role_str]):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Token payload incomplete",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        role = UserRole(role_str)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Unknown role: {role_str}",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    return TenantUser(
        user_id=user_id,
        tenant_id=tenant_id,
        role=role,
        email=payload.get("email"),
    )


# ── RBAC dependency factory ──────────────────────────────────────────────────


def requires_role(minimum_role: UserRole):
    """Factory that returns a FastAPI dependency enforcing a minimum role.

    Usage:
        @router.post("/admin-only")
        async def admin_endpoint(
            user: TenantUser = Depends(requires_role(UserRole.TENANT_ADMIN))
        ):
            ...
    """

    async def _role_checker(
        user: TenantUser = Depends(get_current_user),
    ) -> TenantUser:
        if not user.has_role(minimum_role):
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail=(
                    f"Role '{user.role.value}' insufficient. "
                    f"Minimum required: '{minimum_role.value}'."
                ),
            )
        return user

    return _role_checker


# ── Optional user (for endpoints that work with or without auth) ────────────


async def get_optional_user(
    credentials: HTTPAuthorizationCredentials = Security(bearer_scheme),
) -> Optional[TenantUser]:
    """Return the current user if a valid token is present, else None."""
    if not credentials:
        return None
    try:
        return await get_current_user(credentials)
    except HTTPException:
        return None


# ── Tenant isolation helper ──────────────────────────────────────────────────


def tenant_filter(
    tenant_user: TenantUser, model_tenant_column_name: str = "tenant_id"
) -> Dict[str, str]:
    """Return a dict suitable for SQLAlchemy filter_by scoped to the tenant.

    Super-admin bypasses tenant isolation.
    """
    if tenant_user.role == UserRole.SUPER_ADMIN:
        return {}
    return {model_tenant_column_name: tenant_user.tenant_id}
