"""
DataMonks — Celery Configuration

Redis broker and backend for distributed task processing.
"""

from __future__ import annotations

import os

from celery import Celery

from app.core.config import settings

# ── Celery app ───────────────────────────────────────────────────────────────

celery_app = Celery(
    "datamonks",
    broker=settings.redis.celery_broker_url,
    backend=settings.redis.celery_result_backend,
    include=[
        "app.tasks.messaging_tasks",
        "app.tasks.ai_tasks",
        "app.tasks.notification_tasks",
    ],
)

# ── Configuration ────────────────────────────────────────────────────────────

celery_app.conf.update(
    # Serialization
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",

    # Timezone
    timezone="Africa/Nairobi",
    enable_utc=True,

    # Task execution
    task_track_started=True,
    task_time_limit=300,  # 5 minutes max per task
    task_soft_time_limit=240,  # 4 minutes soft limit

    # Result backend
    result_expires=3600,  # Results expire after 1 hour
    result_backend=settings.redis.celery_result_backend,

    # Worker
    worker_prefetch_multiplier=4,
    worker_max_tasks_per_child=1000,

    # Retry
    task_default_retry_delay=60,  # 1 minute
    task_max_retries=3,

    # Broker
    broker_connection_retry_on_startup=True,
    broker_transport_options={
        "visibility_timeout": 43200,  # 12 hours
    },

    # Beat schedule (periodic tasks)
    beat_schedule={
        "cleanup-old-sessions": {
            "task": "app.tasks.ai_tasks.cleanup_old_sessions",
            "schedule": 3600,  # Every hour
        },
        "expire-old-carts": {
            "task": "app.tasks.notification_tasks.expire_old_carts",
            "schedule": 1800,  # Every 30 minutes
        },
    },
)


# ── Startup ──────────────────────────────────────────────────────────────────

@celery_app.task(bind=True)
def debug_task(self) -> str:
    """A simple debug task to verify Celery is working."""
    return f"Request: {self.request!r}"
