"""
DataMonks — Celery AI Tasks

Background tasks for AI processing:
- process_ai_response: Offload AI calls to worker queue
- generate_embeddings_for_catalog: Batch embedding generation
- summarize_conversation: Summarize long conversations
- cleanup_old_sessions: Remove stale sessions
"""

from __future__ import annotations

import asyncio
import logging
from datetime import datetime, timedelta, timezone
from typing import Any, Dict, List, Optional

from celery import shared_task

logger = logging.getLogger(__name__)


# ── process_ai_response ──────────────────────────────────────────────────────

@shared_task(bind=True, max_retries=3, default_retry_delay=30)
def process_ai_response(
    self,
    message_data: Dict[str, Any],
) -> Dict[str, Any]:
    """Process an AI response asynchronously.

    Offloads AI model calls from the webhook handler to prevent
    timeouts on Meta's 20-second retry window.

    Args:
        message_data: Full message data dict for the AI router

    Returns:
        The AI router result dict
    """
    try:
        from app.services.ai_router import AIRouter

        router = AIRouter()

        # Run async in sync context
        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(router.route(message_data))
        finally:
            loop.close()

        logger.info(
            "AI response processed: stage=%s, model=%s, cost=$%s",
            result.get("stage"),
            result.get("model_used"),
            result.get("cost_usd", 0),
        )

        return result

    except Exception as exc:
        logger.error("AI processing failed: %s", exc)
        raise self.retry(exc=exc) from exc


# ── generate_embeddings_for_catalog ──────────────────────────────────────────

@shared_task(bind=True, max_retries=2)
def generate_embeddings_for_catalog(
    self,
    tenant_id: str,
    product_ids: Optional[List[str]] = None,
) -> Dict[str, Any]:
    """Generate embeddings for products in a tenant's catalog.

    Args:
        tenant_id: Tenant UUID
        product_ids: Optional list of specific product IDs to index.
                     If None, indexes all visible products.

    Returns:
        {"indexed": int, "failed": int, "total": int}
    """
    try:
        from app.core.database import AsyncSessionLocal
        from app.models.product import Product
        from app.services.rag_service import RAGService
        from sqlalchemy import select

        async def _do_index():
            rag = RAGService()
            async with AsyncSessionLocal() as db:
                if product_ids:
                    uuids = [uuid.UUID(pid) for pid in product_ids]
                    result = await db.execute(
                        select(Product).where(
                            Product.tenant_id == uuid.UUID(tenant_id),
                            Product.id.in_(uuids),
                        )
                    )
                else:
                    result = await db.execute(
                        select(Product).where(
                            Product.tenant_id == uuid.UUID(tenant_id),
                            Product.is_visible == True,
                        )
                    )

                products = result.scalars().all()
                indexed = 0
                failed = 0

                for product in products:
                    try:
                        success = await rag.index_product(db, product)
                        if success:
                            indexed += 1
                        else:
                            failed += 1
                    except Exception as exc:
                        logger.error(
                            "Failed to index product %s: %s", product.id, exc
                        )
                        failed += 1

                return {
                    "indexed": indexed,
                    "failed": failed,
                    "total": len(products),
                }

        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(_do_index())
        finally:
            loop.close()

        logger.info(
            "Catalog embeddings completed for tenant %s: %s indexed, %s failed",
            tenant_id,
            result["indexed"],
            result["failed"],
        )

        return result

    except Exception as exc:
        logger.error("Embedding generation failed: %s", exc)
        raise self.retry(exc=exc) from exc


# ── summarize_conversation ───────────────────────────────────────────────────

@shared_task(bind=True, max_retries=2)
def summarize_conversation(
    self,
    conversation_id: str,
    tenant_id: str,
) -> Dict[str, Any]:
    """Summarize a long conversation using the AI model.

    Reduces context window for future interactions.
    """
    try:
        from app.core.database import AsyncSessionLocal
        from app.models.conversation import Conversation, Message
        from sqlalchemy import select

        async def _do_summarize():
            async with AsyncSessionLocal() as db:
                # Get conversation and messages
                result = await db.execute(
                    select(Conversation).where(
                        Conversation.id == uuid.UUID(conversation_id),
                        Conversation.tenant_id == uuid.UUID(tenant_id),
                    )
                )
                conversation = result.scalar_one_or_none()

                if not conversation:
                    return {"error": "Conversation not found"}

                if conversation.summary:
                    return {"error": "Already summarized"}

                # Get all messages
                msg_result = await db.execute(
                    select(Message).where(
                        Message.conversation_id == uuid.UUID(conversation_id)
                    )
                    .order_by(Message.created_at)
                )
                messages = msg_result.scalars().all()

                if len(messages) < 20:
                    return {"error": "Too few messages to summarize"}

                # Build conversation transcript
                transcript = "\n".join(
                    f"{'Customer' if m.direction == 'inbound' else 'AI'}: {m.content or ''}"
                    for m in messages
                )

                # Use Haiku for summarization (cost-effective)
                from app.services.ai_router import AIRouter

                router = AIRouter()
                summary_prompt = (
                    f"Summarize this customer service conversation briefly. "
                    f"Include: main topic, customer needs, actions taken, "
                    f"outstanding issues. Keep under 100 words.\n\n"
                    f"Conversation:\n{transcript[:3000]}"
                )

                result = await router.route(
                    {
                        "message": summary_prompt,
                        "customer_id": str(conversation.customer_id),
                        "tenant_id": tenant_id,
                        "channel": conversation.channel,
                        "context": {"skip_classification": True},
                    }
                )

                summary = result.get("response_text", "")
                conversation.summary = summary
                conversation.summary_tokens = result.get("tokens_output", 0)
                await db.commit()

                return {
                    "conversation_id": conversation_id,
                    "summary": summary,
                    "tokens_used": result.get("tokens_output", 0),
                    "cost_usd": result.get("cost_usd", 0),
                }

        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(_do_summarize())
        finally:
            loop.close()

        logger.info("Conversation %s summarized", conversation_id)
        return result

    except Exception as exc:
        logger.error("Conversation summarization failed: %s", exc)
        raise self.retry(exc=exc) from exc


# ── cleanup_old_sessions ─────────────────────────────────────────────────────

@shared_task(bind=True)
def cleanup_old_sessions(self) -> Dict[str, Any]:
    """Clean up old inactive conversations and sessions.

    Runs periodically via Celery Beat.
    """
    try:
        from app.core.database import AsyncSessionLocal
        from app.models.conversation import Conversation
        from sqlalchemy import delete

        cutoff = datetime.now(timezone.utc) - timedelta(days=30)

        async def _do_cleanup():
            async with AsyncSessionLocal() as db:
                # Archive resolved conversations older than 30 days
                result = await db.execute(
                    delete(Conversation).where(
                        Conversation.status == "resolved",
                        Conversation.updated_at < cutoff,
                    )
                )
                deleted = result.rowcount or 0
                await db.commit()
                return {"deleted_old_conversations": deleted}

        loop = asyncio.new_event_loop()
        try:
            result = loop.run_until_complete(_do_cleanup())
        finally:
            loop.close()

        logger.info("Session cleanup completed: %s", result)
        return result

    except Exception as exc:
        logger.error("Session cleanup failed: %s", exc)
        return {"error": str(exc)}
