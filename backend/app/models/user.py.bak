"""
DataMonks — User model for tenant staff, owners, admins, and support agents.
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import List, Optional

from sqlalchemy import (
    Boolean,
    Column,
    DateTime,
    ForeignKey,
    String,
    Text,
)
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship

from app.core.database import Base
from app.core.security import UserRole


class User(Base):
    """A staff member, admin, or owner within a tenant organisation."""

    __tablename__ = "users"

    id = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
    )
    tenant_id = Column(
        UUID(as_uuid=True),
        ForeignKey("tenants.id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )

    # Identity
    email = Column(String(255), nullable=False, unique=True, index=True)
    phone = Column(String(20), index=True)
    first_name = Column(String(100), nullable=False)
    last_name = Column(String(100), nullable=False)
    display_name = Column(String(200))

    # Auth
    password_hash = Column(String(255), nullable=False)
    role = Column(String(30), nullable=False, default=UserRole.STAFF.value)
    is_active = Column(Boolean, default=True)

    # Profile
    avatar_url = Column(String(500))
    timezone = Column(String(50), default="Africa/Nairobi")
    language = Column(String(10), default="en")

    # Two-factor auth
    totp_secret = Column(String(255))
    totp_enabled = Column(Boolean, default=False)

    # Notifications
    notify_new_conversation = Column(Boolean, default=True)
    notify_handoff = Column(Boolean, default=True)
    notify_order = Column(Boolean, default=False)

    # Activity
    last_login_at = Column(DateTime(timezone=True))
    last_active_at = Column(DateTime(timezone=True))
    login_count = Column(Integer, default=0)  # type: ignore[name-defined]

    # Meta
    metadata = Column(Text)  # JSON string for extra fields

    created_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )
    updated_at = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    # Relationships
    tenant = relationship("Tenant", back_populates="users")
    assigned_conversations: List["Conversation"] = relationship(
        "Conversation",
        back_populates="assigned_agent",
        foreign_keys="Conversation.assigned_to",
        lazy="selectin",
    )

    @property
    def full_name(self) -> str:
        return f"{self.first_name} {self.last_name}".strip()

    @property
    def user_role(self) -> UserRole:
        return UserRole(self.role)

    def is_owner_or_admin(self) -> bool:
        return self.role in {
            UserRole.TENANT_OWNER.value,
            UserRole.TENANT_ADMIN.value,
            UserRole.SUPER_ADMIN.value,
        }

    def to_dict(self, *, include_sensitive: bool = False) -> dict:
        data = {
            "id": str(self.id),
            "tenant_id": str(self.tenant_id),
            "email": self.email,
            "phone": self.phone,
            "first_name": self.first_name,
            "last_name": self.last_name,
            "display_name": self.display_name or self.full_name,
            "role": self.role,
            "is_active": self.is_active,
            "avatar_url": self.avatar_url,
            "language": self.language,
            "notify_new_conversation": self.notify_new_conversation,
            "notify_handoff": self.notify_handoff,
            "notify_order": self.notify_order,
            "last_login_at": (
                self.last_login_at.isoformat() if self.last_login_at else None
            ),
            "created_at": self.created_at.isoformat(),
        }
        if include_sensitive:
            data["totp_enabled"] = self.totp_enabled
        return data
