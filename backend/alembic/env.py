"""
DataMonks — Alembic Environment Configuration

Async SQLAlchemy 2.0 migration environment with PostGIS support.
"""

from __future__ import annotations

import asyncio
import logging
import sys
from pathlib import Path

# Add parent to path
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from alembic import context
from sqlalchemy import pool
from sqlalchemy.ext.asyncio import async_engine_from_config

from app.core.config import settings
from app.core.database import Base

# Import all models to register them with Base metadata
from app.models.ai_usage import AIUsageLog  # noqa: F401
from app.models.branch import Branch, DeliveryZone  # noqa: F401
from app.models.conversation import Conversation, Message  # noqa: F401
from app.models.customer import Customer  # noqa: F401
from app.models.order import Cart, CartItem, Order, OrderItem  # noqa: F401
from app.models.product import Product, ProductCategory  # noqa: F401
from app.models.tenant import Tenant, TenantFeature, TenantPlan, TenantUsage  # noqa: F401
from app.models.user import User  # noqa: F401

logger = logging.getLogger("alembic.env")

# ── Alembic Config ───────────────────────────────────────────────────────────

config = context.config

# Override database URL from settings
database_url = settings.db.url
config.set_main_option("sqlalchemy.url", database_url)

# ── Target metadata ──────────────────────────────────────────────────────────

target_metadata = Base.metadata


# ── Migration functions ──────────────────────────────────────────────────────

def run_migrations_offline() -> None:
    """Run migrations in 'offline' mode.

    This configures the context with just a URL and not an Engine.
    """
    url = config.get_main_option("sqlalchemy.url")
    context.configure(
        url=url,
        target_metadata=target_metadata,
        literal_binds=True,
        dialect_opts={"paramstyle": "named"},
        compare_type=True,
        compare_server_default=True,
    )

    with context.begin_transaction():
        context.run_migrations()


async def run_async_migrations() -> None:
    """Run migrations in 'online' mode with async engine."""
    connectable = async_engine_from_config(
        config.get_section(config.config_ini_section, {}),
        prefix="sqlalchemy.",
        poolclass=pool.NullPool,
    )

    async with connectable.connect() as connection:
        await connection.run_sync(do_run_migrations)

    await connectable.dispose()


def do_run_migrations(connection):
    """Run migrations with the given connection."""
    context.configure(
        connection=connection,
        target_metadata=target_metadata,
        compare_type=True,
        compare_server_default=True,
        include_schemas=True,
    )

    with context.begin_transaction():
        context.run_migrations()


def run_migrations_online() -> None:
    """Run migrations in 'online' mode."""
    asyncio.run(run_async_migrations())


# ── Entry point ──────────────────────────────────────────────────────────────

if context.is_offline_mode():
    run_migrations_offline()
else:
    run_migrations_online()
