"""
DataMonks — Base model mixin with UUID PK, tenant_id, timestamps, and to_dict().
"""

from __future__ import annotations

import uuid
from datetime import datetime, timezone
from typing import Any, Dict

from sqlalchemy import Column, DateTime, String
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import declared_attr

from app.core.database import Base


class BaseModelMixin(Base):
    """Abstract base mixin providing:
    - UUID primary key (auto-generated)
    - tenant_id column for multi-tenant row-level isolation
    - created_at / updated_at timestamps (UTC)
    - to_dict() serialisation helper
    """

    __abstract__ = True

    id: str = Column(
        UUID(as_uuid=True),
        primary_key=True,
        default=uuid.uuid4,
        nullable=False,
    )

    tenant_id: str = Column(
        UUID(as_uuid=True),
        nullable=False,
        index=True,
        doc="Row-level tenant isolation — every query must filter by this.",
    )

    created_at: datetime = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    updated_at: datetime = Column(
        DateTime(timezone=True),
        default=lambda: datetime.now(timezone.utc),
        onupdate=lambda: datetime.now(timezone.utc),
        nullable=False,
    )

    @declared_attr.directive
    def __tablename__(cls) -> str:
        """Auto-generate table name from class name: CamelCase -> camel_case."""
        name = cls.__name__
        return "".join(
            ["_" + c.lower() if c.isupper() else c for c in name]
        ).lstrip("_")

    def to_dict(self, *, exclude: set[str] | None = None) -> Dict[str, Any]:
        """Serialise the model instance to a dictionary.

        Args:
            exclude: Set of column names to omit from the output.
        """
        exclude = exclude or set()
        result: Dict[str, Any] = {}
        for column in self.__table__.columns:
            col_name = column.name
            if col_name in exclude:
                continue
            value = getattr(self, col_name)
            if isinstance(value, uuid.UUID):
                value = str(value)
            elif isinstance(value, datetime):
                value = value.isoformat()
            result[col_name] = value
        return result
