"""
DataMonks — Async Redis Client

Connection pool, helper functions, cache decorator, and rate-limit counter.
"""

from __future__ import annotations

import functools
import hashlib
import json
import logging
import pickle
from typing import Any, Awaitable, Callable, Optional, TypeVar, Union

import redis.asyncio as aioredis
from fastapi import HTTPException, Request

from app.core.config import settings

logger = logging.getLogger(__name__)

T = TypeVar("T")

# ── Global pool (initialised once, re-used) ─────────────────────────────────

_redis_pool: Optional[aioredis.Redis] = None


async def get_redis() -> aioredis.Redis:
    """Return a shared async Redis client, creating the pool on first call."""
    global _redis_pool
    if _redis_pool is None:
        _redis_pool = aioredis.from_url(
            settings.redis.url,
            encoding="utf-8",
            decode_responses=False,  # we handle binary ourselves for pickle
            max_connections=100,
        )
    return _redis_pool


async def close_redis() -> None:
    """Close the shared Redis pool (call on app shutdown)."""
    global _redis_pool
    if _redis_pool is not None:
        await _redis_pool.close()
        _redis_pool = None


# ── Helper functions ─────────────────────────────────────────────────────────


async def redis_get(key: str) -> Optional[Any]:
    """Get a value from Redis (deserialised with pickle)."""
    r = await get_redis()
    raw = await r.get(key)
    if raw is None:
        return None
    try:
        return pickle.loads(raw)
    except Exception as exc:
        logger.warning("Failed to deserialise key %s: %s", key, exc)
        return None


async def redis_set(
    key: str,
    value: Any,
    ttl: Optional[int] = None,
) -> None:
    """Set a value in Redis (serialised with pickle)."""
    r = await get_redis()
    ttl = ttl or settings.redis.cache_ttl
    await r.set(key, pickle.dumps(value), ex=ttl)


async def redis_delete(key: str) -> None:
    """Delete a key from Redis."""
    r = await get_redis()
    await r.delete(key)


async def redis_exists(key: str) -> bool:
    """Check if a key exists in Redis."""
    r = await get_redis()
    return await r.exists(key) > 0


async def redis_incr(key: str, amount: int = 1) -> int:
    """Atomically increment a counter."""
    r = await get_redis()
    return await r.incrby(key, amount)


async def redis_expire(key: str, ttl: int) -> None:
    """Set a TTL on an existing key."""
    r = await get_redis()
    await r.expire(key, ttl)


async def redis_ttl(key: str) -> int:
    """Return remaining TTL for a key (-1 = no expiry, -2 = key missing)."""
    r = await get_redis()
    return await r.ttl(key)


# ── Cache decorator ──────────────────────────────────────────────────────────


def cached(
    prefix: str = "cache",
    ttl: Optional[int] = None,
    key_builder: Optional[Callable[..., str]] = None,
):
    """Decorator that caches the result of an async function in Redis.

    Usage:
        @cached(prefix="product", ttl=60)
        async def get_product(product_id: str):
            return await db.get_product(product_id)
    """

    def decorator(
        func: Callable[..., Awaitable[T]],
    ) -> Callable[..., Awaitable[T]]:
        @functools.wraps(func)
        async def wrapper(*args: Any, **kwargs: Any) -> T:
            if key_builder:
                cache_key = key_builder(*args, **kwargs)
            else:
                # deterministic hash from args/kwargs
                sig = hashlib.sha256(
                    json.dumps(
                        {"args": args, "kwargs": kwargs}, sort_keys=True, default=str
                    ).encode()
                ).hexdigest()
                cache_key = f"{prefix}:{func.__name__}:{sig}"

            # Try cache
            cached_val = await redis_get(cache_key)
            if cached_val is not None:
                return cached_val

            # Execute and cache
            result = await func(*args, **kwargs)
            await redis_set(cache_key, result, ttl=ttl)
            return result

        return wrapper

    return decorator


# ── FastAPI endpoint cache decorator ─────────────────────────────────────────


def endpoint_cache(
    prefix: str = "http",
    ttl: int = 60,
    vary_on: Optional[list[str]] = None,
):
    """Decorator for caching FastAPI endpoint responses based on request URL + query params.

    Usage:
        @router.get("/products")
        @endpoint_cache(prefix="products", ttl=120)
        async def list_products(request: Request, ...):
            ...
    """
    vary_on = vary_on or []

    def decorator(
        func: Callable[..., Awaitable[T]],
    ) -> Callable[..., Awaitable[T]]:
        @functools.wraps(func)
        async def wrapper(*args: Any, **kwargs: Any) -> T:
            # Extract request from kwargs
            request: Optional[Request] = kwargs.get("request")
            if request is None:
                # try positional
                for arg in args:
                    if isinstance(arg, Request):
                        request = arg
                        break

            if request is None:
                return await func(*args, **kwargs)

            # Build cache key from URL + vary params
            key_parts = [request.url.path, str(request.query_params)]
            for header in vary_on:
                key_parts.append(f"{header}={request.headers.get(header, '')}")
            key_hash = hashlib.sha256(
                "|".join(key_parts).encode()
            ).hexdigest()
            cache_key = f"{prefix}:{key_hash}"

            cached_val = await redis_get(cache_key)
            if cached_val is not None:
                return cached_val

            result = await func(*args, **kwargs)
            await redis_set(cache_key, result, ttl=ttl)
            return result

        return wrapper

    return decorator


# ── Rate limiter ─────────────────────────────────────────────────────────────


async def rate_limit_check(
    key: str,
    max_requests: int,
    window_seconds: int,
) -> dict:
    """Sliding-window rate-limit check using Redis.

    Returns:
        {"allowed": bool, "remaining": int, "reset_after": int}
    """
    r = await get_redis()
    window_key = f"ratelimit:{key}"

    pipe = r.pipeline()
    pipe.incr(window_key)
    pipe.expire(window_key, window_seconds)
    results = await pipe.execute()

    current_count = results[0]
    allowed = current_count <= max_requests
    remaining = max(0, max_requests - current_count)
    reset_after = window_seconds

    return {
        "allowed": allowed,
        "remaining": remaining,
        "reset_after": reset_after,
    }


async def rate_limit_or_429(
    key: str,
    max_requests: int,
    window_seconds: int,
) -> None:
    """Raise HTTP 429 if rate limit exceeded."""
    result = await rate_limit_check(key, max_requests, window_seconds)
    if not result["allowed"]:
        raise HTTPException(
            status_code=429,
            detail="Rate limit exceeded. Try again later.",
            headers={
                "X-RateLimit-Limit": str(max_requests),
                "X-RateLimit-Remaining": str(result["remaining"]),
                "Retry-After": str(result["reset_after"]),
            },
        )


# ── Health check ─────────────────────────────────────────────────────────────


async def check_redis_connection() -> bool:
    """Verify Redis connectivity. Returns True if reachable."""
    try:
        r = await get_redis()
        return await r.ping()
    except Exception as exc:
        logger.error("Redis health check failed: %s", exc)
        return False
