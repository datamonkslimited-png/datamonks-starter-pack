"""
DataMonks — Async SQLAlchemy Database Setup

PostgreSQL 16 + PostGIS + pgvector support via SQLAlchemy 2.0 async.
"""

from __future__ import annotations

import logging
from contextlib import asynccontextmanager
from typing import AsyncGenerator

from sqlalchemy import event, text
from sqlalchemy.ext.asyncio import (
    AsyncEngine,
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.orm import DeclarativeBase

from app.core.config import settings

logger = logging.getLogger(__name__)

# ── Base declarative class ───────────────────────────────────────────────────


class Base(DeclarativeBase):
    """Base class for all ORM models."""


# ── Engine factory ───────────────────────────────────────────────────────────

def create_engine() -> AsyncEngine:
    """Create an async SQLAlchemy engine with connection pooling."""
    return create_async_engine(
        settings.db.url,
        pool_size=settings.db.pool_size,
        max_overflow=settings.db.max_overflow,
        pool_pre_ping=settings.db.pool_pre_ping,
        echo=settings.db.echo,
        future=True,
    )


engine: AsyncEngine = create_engine()

# ── Session factory ──────────────────────────────────────────────────────────

AsyncSessionLocal = async_sessionmaker(
    bind=engine,
    class_=AsyncSession,
    expire_on_commit=False,
    autoflush=False,
    autocommit=False,
)

# ── PostGIS initializer ──────────────────────────────────────────────────────


async def init_postgis(db: AsyncSession) -> None:
    """Enable PostGIS and pgvector extensions if not already enabled."""
    await db.execute(text("CREATE EXTENSION IF NOT EXISTS postgis;"))
    await db.execute(text("CREATE EXTENSION IF NOT EXISTS vector;"))
    await db.commit()


# ── Connection event listeners ───────────────────────────────────────────────

@event.listens_for(engine.sync_engine, "connect")
def _on_connect(dbapi_connection, connection_record):
    """Enable uuid-ossp and set timezone on every new connection."""
    cursor = dbapi_connection.cursor()
    cursor.execute("CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\";")
    cursor.execute("SET TIME ZONE 'Africa/Nairobi';")
    cursor.close()


# ── FastAPI dependency ───────────────────────────────────────────────────────


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Yield an async DB session for use as a FastAPI dependency.

    Usage:
        @router.get("/items")
        async def list_items(db: AsyncSession = Depends(get_db)):
            ...
    """
    async with AsyncSessionLocal() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()


@asynccontextmanager
async def db_session() -> AsyncGenerator[AsyncSession, None]:
    """Context-manager version of get_db for use outside FastAPI requests.

    Usage:
        async with db_session() as db:
            result = await db.execute(...)
    """
    async with AsyncSessionLocal() as session:
        try:
            yield session
            await session.commit()
        except Exception:
            await session.rollback()
            raise
        finally:
            await session.close()


# ── Health check ─────────────────────────────────────────────────────────────


async def check_db_connection() -> bool:
    """Verify database connectivity. Returns True if reachable."""
    try:
        async with engine.begin() as conn:
            result = await conn.execute(text("SELECT 1;"))
            return result.scalar() == 1
    except Exception as exc:
        logger.error("Database health check failed: %s", exc)
        return False
