"""
DataMonks — Authentication Router

POST /api/v1/auth/login       — authenticate with email/password, get tokens
POST /api/v1/auth/refresh     — refresh access token with refresh token
GET  /api/v1/auth/me          — get current user profile
POST /api/v1/auth/change-password — change password
"""

from __future__ import annotations

import logging
from datetime import datetime, timezone
from typing import Any, Dict, Optional

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.config import settings
from app.core.database import get_db
from app.core.security import (
    UserRole,
    create_access_token,
    create_refresh_token,
    decode_token,
    hash_password,
    verify_password,
)
from app.core.security import get_current_user as get_user_from_token
from app.models.user import User

logger = logging.getLogger(__name__)

router = APIRouter(prefix="/auth", tags=["Authentication"])

# ── Schemas ──────────────────────────────────────────────────────────────────


class LoginRequest(BaseModel):
    email: str = Field(..., pattern=r"^[^@]+@[^@]+\.[^@]+$")
    password: str = Field(..., min_length=1)


class LoginResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    expires_in: int
    user: Dict[str, Any]


class RefreshRequest(BaseModel):
    refresh_token: str


class PasswordChangeRequest(BaseModel):
    current_password: str
    new_password: str = Field(..., min_length=8)


class UserProfileResponse(BaseModel):
    id: str
    email: str
    first_name: str
    last_name: str
    display_name: Optional[str]
    role: str
    tenant_id: str
    avatar_url: Optional[str]
    language: str
    last_login_at: Optional[str]


# ── Endpoints ────────────────────────────────────────────────────────────────


@router.post("/login", response_model=LoginResponse)
async def login(
    request: LoginRequest,
    db: AsyncSession = Depends(get_db),
) -> LoginResponse:
    """Authenticate a user and return JWT tokens.

    Rate limiting should be applied at the middleware/gateway level.
    """
    # Find user by email
    result = await db.execute(
        select(User).where(
            User.email == request.email.lower().strip(),
            User.is_active == True,
        )
    )
    user = result.scalar_one_or_none()

    if not user:
        logger.warning("Login failed: user not found for email %s", request.email)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Verify password
    if not verify_password(request.password, user.password_hash):
        logger.warning("Login failed: wrong password for user %s", user.id)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Update last login
    user.last_login_at = datetime.now(timezone.utc)
    user.login_count = (user.login_count or 0) + 1
    await db.commit()

    # Generate tokens
    access_token = create_access_token(
        user_id=str(user.id),
        tenant_id=str(user.tenant_id),
        role=UserRole(user.role),
        email=user.email,
    )
    refresh_token = create_refresh_token(
        user_id=str(user.id),
        tenant_id=str(user.tenant_id),
    )

    logger.info("User %s logged in successfully", user.id)

    return LoginResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        token_type="bearer",
        expires_in=settings.jwt.access_token_expire_minutes * 60,
        user=user.to_dict(),
    )


@router.post("/refresh", response_model=Dict[str, str])
async def refresh_token(
    request: RefreshRequest,
    db: AsyncSession = Depends(get_db),
) -> Dict[str, str]:
    """Refresh the access token using a valid refresh token."""
    try:
        payload = decode_token(request.refresh_token)
    except ValueError as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail=f"Invalid refresh token: {exc}",
            headers={"WWW-Authenticate": "Bearer"},
        ) from exc

    if payload.get("type") != "refresh":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token type",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user_id = payload.get("sub")
    tenant_id = payload.get("tenant_id")

    if not user_id or not tenant_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid token payload",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Verify user still exists and is active
    result = await db.execute(
        select(User).where(
            User.id == user_id,
            User.is_active == True,
        )
    )
    user = result.scalar_one_or_none()

    if not user:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User no longer exists",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Generate new access token
    new_access_token = create_access_token(
        user_id=str(user.id),
        tenant_id=str(user.tenant_id),
        role=UserRole(user.role),
        email=user.email,
    )

    return {
        "access_token": new_access_token,
        "token_type": "bearer",
        "expires_in": str(settings.jwt.access_token_expire_minutes * 60),
    }


@router.get("/me", response_model=UserProfileResponse)
async def get_me(
    user=Depends(get_user_from_token),
    db: AsyncSession = Depends(get_db),
) -> UserProfileResponse:
    """Get the current authenticated user's profile."""
    result = await db.execute(
        select(User).where(User.id == user.user_id)
    )
    db_user = result.scalar_one_or_none()

    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")

    return UserProfileResponse(
        id=str(db_user.id),
        email=db_user.email,
        first_name=db_user.first_name,
        last_name=db_user.last_name,
        display_name=db_user.display_name,
        role=db_user.role,
        tenant_id=str(db_user.tenant_id),
        avatar_url=db_user.avatar_url,
        language=db_user.language,
        last_login_at=(
            db_user.last_login_at.isoformat() if db_user.last_login_at else None
        ),
    )


@router.post("/change-password")
async def change_password(
    request: PasswordChangeRequest,
    user=Depends(get_user_from_token),
    db: AsyncSession = Depends(get_db),
) -> Dict[str, str]:
    """Change the current user's password."""
    result = await db.execute(
        select(User).where(User.id == user.user_id)
    )
    db_user = result.scalar_one_or_none()

    if not db_user:
        raise HTTPException(status_code=404, detail="User not found")

    # Verify current password
    if not verify_password(request.current_password, db_user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Current password is incorrect",
        )

    # Set new password
    db_user.password_hash = hash_password(request.new_password)
    await db.commit()

    logger.info("User %s changed password", user.user_id)
    return {"message": "Password changed successfully"}


@router.post("/logout")
async def logout(
    user=Depends(get_user_from_token),
) -> Dict[str, str]:
    """Logout the current user.

    In a stateless JWT system, the client discards the token.
    For token revocation, implement a deny-list in Redis.
    """
    logger.info("User %s logged out", user.user_id)
    return {"message": "Logged out successfully"}
