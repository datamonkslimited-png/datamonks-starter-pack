"""
DataMonks AI Business Assistant — Main FastAPI Application

App factory with:
- Lifespan context manager (startup/shutdown)
- CORS middleware
- Router registration with prefixes
- Socket.IO mount at /socket.io
- Health check endpoint
- Global exception handlers
- DB and Redis connection verification on startup
"""

from __future__ import annotations

import logging
import time
from contextlib import asynccontextmanager
from datetime import datetime, timezone
from typing import AsyncGenerator

import socketio
from fastapi import FastAPI, Request, status
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.core.config import settings
from app.core.database import check_db_connection, engine
from app.core.events import EventBus
from app.core.redis import check_redis_connection, close_redis
from app.routers import (
    ai,
    analytics,
    auth,
    conversations,
    orders,
    products,
    webhooks,
)

logger = logging.getLogger(__name__)

# ── Socket.IO server ─────────────────────────────────────────────────────────

sio = socketio.AsyncServer(
    async_mode="asgi",
    cors_allowed_origins="*",
    namespace="/dashboard",
    logger=True,
    engineio_logger=False,
)

socket_app = socketio.ASGIApp(sio, socketio_path="")


# ── Lifespan context manager ─────────────────────────────────────────────────


@asynccontextmanager
async def lifespan(app: FastAPI) -> AsyncGenerator[None, None]:
    """Handle startup and shutdown events."""
    # ── Startup ──────────────────────────────────────────────────────────────
    logger.info("🚀 DataMonks AI Business Assistant starting up...")
    logger.info("Environment: %s", settings.environment)
    logger.info("Version: %s", settings.version)

    # Verify database connection
    db_healthy = await check_db_connection()
    if db_healthy:
        logger.info("✅ Database connection: OK")
    else:
        logger.error("❌ Database connection: FAILED")

    # Verify Redis connection
    redis_healthy = await check_redis_connection()
    if redis_healthy:
        logger.info("✅ Redis connection: OK")
    else:
        logger.error("❌ Redis connection: FAILED")

    # Attach Socket.IO to event bus
    EventBus.attach_socketio(sio)
    logger.info("✅ Socket.IO event bus: CONNECTED")

    logger.info("✅ DataMonks is ready!")

    yield

    # ── Shutdown ─────────────────────────────────────────────────────────────
    logger.info("🛑 DataMonks shutting down...")

    # Close Redis
    await close_redis()
    logger.info("✅ Redis connection: CLOSED")

    # Close DB engine
    await engine.dispose()
    logger.info("✅ Database engine: DISPOSED")

    logger.info("👋 Goodbye!")


# ── App factory ──────────────────────────────────────────────────────────────


def create_app() -> FastAPI:
    """Create and configure the FastAPI application."""
    app = FastAPI(
        title=settings.app_name,
        description="AI-powered business assistant for African SMEs via WhatsApp, Instagram DM, and Messenger.",
        version=settings.version,
        docs_url="/docs" if settings.is_development else None,
        redoc_url="/redoc" if settings.is_development else None,
        openapi_url="/openapi.json" if settings.is_development else None,
        lifespan=lifespan,
    )

    # ── CORS ─────────────────────────────────────────────────────────────────
    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.allowed_hosts,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # ── Middleware: request timing ───────────────────────────────────────────
    @app.middleware("http")
    async def add_request_timing(request: Request, call_next):
        start = time.time()
        response = await call_next(request)
        duration = time.time() - start
        response.headers["X-Response-Time"] = f"{duration:.3f}s"
        return response

    # ── Socket.IO mount ──────────────────────────────────────────────────────
    app.mount("/socket.io", socket_app)

    # ── Router registration ──────────────────────────────────────────────────
    api_prefix = settings.api_prefix

    # Public routes (no auth required)
    app.include_router(webhooks.router, prefix="")

    # Protected API routes
    app.include_router(auth.router, prefix=f"{api_prefix}/auth")
    app.include_router(ai.router, prefix=api_prefix)
    app.include_router(orders.router, prefix=f"{api_prefix}/orders")
    app.include_router(products.router, prefix=f"{api_prefix}/products")
    app.include_router(
        conversations.router, prefix=f"{api_prefix}/conversations"
    )
    app.include_router(analytics.router, prefix=f"{api_prefix}/analytics")

    # ── Health check ─────────────────────────────────────────────────────────
    @app.get("/health", tags=["Health"])
    async def health_check():
        """Health check endpoint for load balancers and monitoring."""
        db_ok = await check_db_connection()
        redis_ok = await check_redis_connection()

        status_code = (
            status.HTTP_200_OK
            if (db_ok and redis_ok)
            else status.HTTP_503_SERVICE_UNAVAILABLE
        )

        return JSONResponse(
            status_code=status_code,
            content={
                "status": "healthy" if (db_ok and redis_ok) else "degraded",
                "version": settings.version,
                "environment": settings.environment,
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "services": {
                    "database": "up" if db_ok else "down",
                    "redis": "up" if redis_ok else "down",
                },
            },
        )

    # ── Global exception handlers ────────────────────────────────────────────
    @app.exception_handler(Exception)
    async def global_exception_handler(request: Request, exc: Exception):
        """Catch-all exception handler."""
        logger.error(
            "Unhandled exception at %s %s: %s",
            request.method,
            request.url.path,
            exc,
            exc_info=True,
        )
        return JSONResponse(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            content={
                "error": "Internal server error",
                "detail": str(exc) if settings.is_development else None,
                "timestamp": datetime.now(timezone.utc).isoformat(),
            },
        )

    @app.exception_handler(404)
    async def not_found_handler(request: Request, exc):
        """Handle 404 errors."""
        return JSONResponse(
            status_code=status.HTTP_404_NOT_FOUND,
            content={
                "error": "Not found",
                "path": request.url.path,
                "method": request.method,
            },
        )

    # ── Socket.IO events ─────────────────────────────────────────────────────
    @sio.on("connect", namespace="/dashboard")
    async def on_connect(sid, environ, auth):
        """Handle dashboard client connection."""
        logger.debug("Dashboard client connected: %s", sid)

    @sio.on("disconnect", namespace="/dashboard")
    async def on_disconnect(sid):
        """Handle dashboard client disconnection."""
        logger.debug("Dashboard client disconnected: %s", sid)

    @sio.on("join_tenant", namespace="/dashboard")
    async def on_join_tenant(sid, data):
        """Join a tenant room for scoped real-time updates."""
        tenant_id = data.get("tenant_id")
        if tenant_id:
            room = f"tenant:{tenant_id}"
            await sio.enter_room(sid, room, namespace="/dashboard")
            logger.debug("Client %s joined room %s", sid, room)

    @sio.on("leave_tenant", namespace="/dashboard")
    async def on_leave_tenant(sid, data):
        """Leave a tenant room."""
        tenant_id = data.get("tenant_id")
        if tenant_id:
            room = f"tenant:{tenant_id}"
            await sio.leave_room(sid, room, namespace="/dashboard")
            logger.debug("Client %s left room %s", sid, room)

    return app


# ── Application singleton ────────────────────────────────────────────────────

app = create_app()
