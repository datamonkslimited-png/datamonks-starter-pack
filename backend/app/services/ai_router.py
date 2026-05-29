"""
DataMonks — AI Router Service (THE MOST IMPORTANT FILE)

Intelligent request classification and routing across 3 stages:
  Stage 1: Deterministic automation (zero AI cost) — button taps, confirmations, status checks
  Stage 2: Haiku (lightweight) — greetings, simple FAQ, data extraction
  Stage 3: Sonnet (full reasoning) — recommendations, multilingual, negotiation

Features:
- Prompt templates per stage (greeting, FAQ, recommendation, order, booking)
- Kenyan multilingual support (English, Kiswahili, Sheng)
- Tool calling schema (search_catalog, check_availability, create_booking, etc.)
- Cost tracking per tenant
- Response caching for common FAQs
- Fallback chain: Sonnet → Haiku → automation response
"""

from __future__ import annotations

import hashlib
import json
import logging
import time
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

import anthropic
import httpx

from app.core.config import settings
from app.core.redis import redis_get, redis_set

logger = logging.getLogger(__name__)

# ── Cost constants (USD per 1K tokens, Anthropic pricing 2024) ───────────────
COST_PER_1K_INPUT_HAIKU = 0.00025
COST_PER_1K_OUTPUT_HAIKU = 0.00125
COST_PER_1K_INPUT_SONNET = 0.003
COST_PER_1K_OUTPUT_SONNET = 0.015

# ── Stage 1: Deterministic automation keywords ───────────────────────────────

STAGE1_KEYWORDS: Dict[str, list] = {
    "confirm": [
        "yes",
        "confirm",
        "ndio",
        "sawa",
        "ok",
        "okay",
        "sure",
        "nitake",
        "chukua",
    ],
    "cancel": [
        "cancel",
        "stop",
        "acha",
        "hapana",
        "no",
        "kataa",
        "nyamaza",
    ],
    "status_check": [
        "status",
        "wapi order yangu",
        "where is my order",
        "track",
        "order yangu iko wapi",
        "ni check status",
        "natafuta order",
    ],
    "menu_request": [
        "menu",
        "pricelist",
        "bei's",
        "prices",
        "mnauza nini",
        "what do you sell",
        "show me products",
        "nione vitu mnauza",
    ],
    "hours_request": [
        "hours",
        "mnafungua saa ngapi",
        "what time do you open",
        "closing time",
        "mpo hadi saa ngapi",
    ],
    "location_request": [
        "where are you",
        "mko wapi",
        "location",
        "address yenu",
        "branch",
        "shop yenu iko wapi",
    ],
    "agent_request": [
        "talk to human",
        "agent",
        "patia mtu",
        "nataka kuzungumza na mtu",
        "human being",
        "mteja huduma",
    ],
}

# ── Prompt templates ─────────────────────────────────────────────────────────

SYSTEM_PROMPT_TEMPLATE = """You are {assistant_name}, an AI business assistant for {business_name}.
You help customers via WhatsApp, Instagram DM, and Messenger.

## Language Support
- Primary: {primary_language}
- Respond in the same language the customer uses (English, Kiswahili, or Sheng)
- Use a warm, friendly, professional tone
- Keep responses concise (under 300 words for WhatsApp readability)
- Use appropriate Kenyan cultural context

## Your Capabilities
{capabilities}

## Business Context
{context}

## Important Rules
- Never share internal pricing, margins, or sensitive business data
- If unsure, ask clarifying questions
- For complex complaints, offer to connect to a human agent
- Always confirm actions before executing (creating orders, bookings, payments)
- Include prices in Kenyan Shillings (KES)

## Tool Access
You have access to these tools:
{tools_description}
"""

STAGE1_RESPONSES: Dict[str, str] = {
    "confirm": "✅ Confirmed! I'll proceed with that right away.",
    "cancel": "❌ Cancelled. No problem! Let me know if you need anything else.",
    "status_check": "Let me check on your order. Could you share your order number? You can find it in your confirmation message (starts with ORD-).",
    "menu_request": "🛍️ Here's what we have! What are you looking for?\n\nReply with:\n• A product name (e.g., 'chicken burger')\n• A category (e.g., 'drinks', 'meals')\n• Or say 'show everything' to browse our full catalog",
    "hours_request": "🕐 Our working hours are:\n{operating_hours}\n\nWe're here to help during these hours!",
    "location_request": "📍 {branch_info}\n\nYou can also share your location and I'll find the nearest branch for you!",
    "agent_request": "👨‍💼 No problem! I'm connecting you to a human agent now. They'll be with you shortly.\n\nIn the meantime, feel free to share any details about what you need help with.",
}

STAGE2_PROMPT = """You are a helpful customer service AI for a Kenyan business.
Respond briefly and helpfully in the same language the customer used.

Customer message: {message}

Context:
- Recent conversation: {history_summary}
- Customer: {customer_name} ({language})
- Business: {business_name}

Respond naturally. If the customer is asking about products, use the catalog tool.
If they want to book, use the booking tool. Keep responses under 200 words."""

STAGE3_PROMPT = """You are an expert AI business assistant for {business_name} in Kenya.
Provide detailed, helpful responses with full reasoning.

Customer message: {message}

Full context:
- Conversation history: {full_history}
- Customer profile: {customer_profile}
- Available products (top matches): {product_matches}
- Recent orders: {recent_orders}
- Business branches: {branch_info}
- Current promotions: {promotions}

Respond in the same language as the customer (English/Kiswahili/Sheng).
Be warm, persuasive for sales, and thorough for support.
For recommendations, explain WHY each option fits their needs.
Always include prices in KES.

If creating an order or booking, confirm details before proceeding.
If the customer is frustrated, be empathetic and offer human handoff."""

# ── Tool schemas ─────────────────────────────────────────────────────────────

AVAILABLE_TOOLS: List[Dict[str, Any]] = [
    {
        "name": "search_catalog",
        "description": "Search for products by name, category, or description",
        "parameters": {
            "query": "string (e.g., 'red t-shirt', 'chicken meal')",
            "category": "optional string",
            "max_results": "integer (default 5)",
            "price_min": "optional float",
            "price_max": "optional float",
        },
    },
    {
        "name": "check_availability",
        "description": "Check if a service/time slot is available",
        "parameters": {
            "service_id": "string",
            "date": "string (YYYY-MM-DD)",
            "time": "optional string (HH:MM)",
            "branch_id": "optional string",
        },
    },
    {
        "name": "create_booking",
        "description": "Create a new booking/reservation",
        "parameters": {
            "service_id": "string",
            "customer_id": "string",
            "date": "string (YYYY-MM-DD)",
            "time": "string (HH:MM)",
            "branch_id": "optional string",
            "notes": "optional string",
        },
    },
    {
        "name": "trigger_payment",
        "description": "Initiate M-Pesa STK push payment",
        "parameters": {
            "phone_number": "string (2547XXXXXXXX)",
            "amount": "float (KES)",
            "account_reference": "string (order number or description)",
        },
    },
    {
        "name": "find_branch",
        "description": "Find the nearest branch to a location",
        "parameters": {
            "latitude": "float",
            "longitude": "float",
            "product_id": "optional string",
        },
    },
    {
        "name": "create_order",
        "description": "Create a new order",
        "parameters": {
            "customer_id": "string",
            "items": "list of {product_id, quantity, unit_price}",
            "delivery_address": "optional string",
            "delivery_lat": "optional float",
            "delivery_lon": "optional float",
            "notes": "optional string",
        },
    },
]

TOOLS_DESCRIPTION = "\n".join(
    f"- {t['name']}: {t['description']}" for t in AVAILABLE_TOOLS
)


# ── AIRouter class ───────────────────────────────────────────────────────────


class AIRouter:
    """Intelligent AI request router with 3-stage classification."""

    def __init__(self):
        self.haiku_client = anthropic.AsyncAnthropic(
            api_key=settings.anthropic.api_key,
        )
        self.sonnet_client = anthropic.AsyncAnthropic(
            api_key=settings.anthropic.api_key,
        )
        self.haiku_model = settings.anthropic.haiku_model
        self.sonnet_model = settings.anthropic.sonnet_model

    async def classify_request(
        self, message: str, context: Optional[dict] = None
    ) -> Dict[str, Any]:
        """Classify a message into Stage 1, 2, or 3.

        Returns: {"stage": int, "confidence": float, "reasoning": str}
        """
        message_lower = message.lower().strip()
        context = context or {}

        # Stage 1: Check deterministic keywords first
        for intent, keywords in STAGE1_KEYWORDS.items():
            for kw in keywords:
                if kw in message_lower:
                    return {
                        "stage": 1,
                        "confidence": 0.95,
                        "reasoning": f"Matched keyword '{kw}' for intent '{intent}'",
                        "intent": intent,
                    }

        # Stage 2: Simple patterns (short messages, greetings, simple questions)
        stage2_patterns = [
            message_lower in ["hi", "hello", "hey", "hujambo", "habari", "niaje", "mambo", "vipi", "sasa"],
            len(message_lower) < 30 and any(
                q in message_lower for q in ["?", "how much", "bei", "price", "available", "do you have"]
            ),
            any(g in message_lower for g in ["good morning", "good afternoon", "good evening", "habari ya"]),
            len(message_lower) < 50 and "thank" in message_lower,
        ]
        if any(stage2_patterns):
            return {
                "stage": 2,
                "confidence": 0.85,
                "reasoning": "Short message matching lightweight patterns",
                "intent": "lightweight",
            }

        # Stage 3: Everything else
        return {
            "stage": 3,
            "confidence": 0.7,
            "reasoning": "Complex message requiring full reasoning",
            "intent": "complex",
        }

    async def route(self, message_data: Dict[str, Any]) -> Dict[str, Any]:
        """Main routing method — process a message through the AI pipeline.

        1. Check if deterministic/automation → return workflow action, ZERO AI cost
        2. Check if lightweight → call Haiku with cached prompt
        3. Full reasoning → call Sonnet with full RAG context
        4. Track cost and return response with metadata

        Args:
            message_data: {
                message: str,
                customer_id: str,
                tenant_id: str,
                channel: str,
                conversation_history: list,
                context: dict,
                ...
            }

        Returns:
            {
                response_text: str,
                actions: list[dict],
                model_used: str,
                stage: int,
                classification: str,
                cost_usd: float,
                tokens_input: int,
                tokens_output: int,
                latency_ms: int,
                confidence: float,
                tools_used: list[str],
            }
        """
        start_time = time.time()
        message = message_data.get("message", "")
        tenant_id = message_data.get("tenant_id", "")
        channel = message_data.get("channel", "whatsapp")
        history = message_data.get("conversation_history", [])
        context = message_data.get("context", {})

        # ── Step 1: Classification ──────────────────────────────────────
        classification = await self.classify_request(message, context)
        stage = classification["stage"]
        intent = classification.get("intent", "unknown")

        # ── Step 2: Execute by stage ────────────────────────────────────

        if stage == 1:
            # Stage 1: Deterministic automation — ZERO AI cost
            response = self._handle_stage1(intent, message_data)
            latency_ms = int((time.time() - start_time) * 1000)
            return {
                "response_text": response,
                "actions": [{"type": "automation", "intent": intent}],
                "model_used": "automation",
                "stage": 1,
                "classification": intent,
                "cost_usd": 0.0,
                "tokens_input": 0,
                "tokens_output": 0,
                "latency_ms": latency_ms,
                "confidence": classification["confidence"],
                "tools_used": [],
            }

        # Check cache for Stage 2 and 3
        cache_key = self._build_cache_key(message, tenant_id)
        cached = await redis_get(cache_key)
        if cached:
            latency_ms = int((time.time() - start_time) * 1000)
            return {
                "response_text": cached["response_text"],
                "actions": cached.get("actions", []),
                "model_used": "cache",
                "stage": stage,
                "classification": intent,
                "cost_usd": 0.0,
                "tokens_input": 0,
                "tokens_output": 0,
                "latency_ms": latency_ms,
                "confidence": 1.0,
                "tools_used": cached.get("tools_used", []),
            }

        if stage == 2:
            # Stage 2: Haiku — lightweight AI
            try:
                result = await self._call_haiku(message, history, context, message_data)
            except Exception as exc:
                logger.error("Haiku call failed, trying Sonnet fallback: %s", exc)
                try:
                    result = await self._call_sonnet(message, history, context, message_data)
                except Exception as exc2:
                    logger.error("Sonnet fallback also failed: %s", exc2)
                    # Ultimate fallback: automation
                    result = {
                        "response_text": "I'm sorry, I'm having trouble right now. Let me connect you to a human agent who can help. 👨‍💼",
                        "actions": [{"type": "handoff", "reason": "AI failure"}],
                        "model_used": "fallback",
                        "stage": 1,
                        "cost_usd": 0.0,
                        "tokens_input": 0,
                        "tokens_output": 0,
                    }
        else:
            # Stage 3: Sonnet — full reasoning
            try:
                result = await self._call_sonnet(message, history, context, message_data)
            except Exception as exc:
                logger.error("Sonnet call failed, trying Haiku fallback: %s", exc)
                try:
                    result = await self._call_haiku(message, history, context, message_data)
                except Exception as exc2:
                    logger.error("Haiku fallback also failed: %s", exc2)
                    result = {
                        "response_text": "I'm sorry, I'm having trouble processing that. Could you rephrase, or I can connect you to a human agent?",
                        "actions": [{"type": "handoff", "reason": "AI failure"}],
                        "model_used": "fallback",
                        "stage": 2,
                        "cost_usd": 0.0,
                        "tokens_input": 0,
                        "tokens_output": 0,
                    }

        latency_ms = int((time.time() - start_time) * 1000)
        result["latency_ms"] = latency_ms
        result["confidence"] = classification["confidence"]
        result["classification"] = intent

        # Cache Stage 2 responses
        if stage == 2 and settings.enable_ai_caching:
            await redis_set(
                cache_key,
                {
                    "response_text": result["response_text"],
                    "actions": result.get("actions", []),
                    "tools_used": result.get("tools_used", []),
                },
                ttl=settings.ai_cache_ttl,
            )

        # Track cost
        await self._track_usage(tenant_id, result, message_data)

        return result

    def _handle_stage1(self, intent: str, message_data: Dict[str, Any]) -> str:
        """Handle deterministic Stage 1 intents with pre-built responses."""
        response_template = STAGE1_RESPONSES.get(intent, "Got it! How can I help you today?")

        # Personalize with business context if available
        business_name = message_data.get("context", {}).get("business_name", "us")
        branch_info = message_data.get("context", {}).get("branch_info", "We're located in Nairobi.")
        operating_hours = message_data.get("context", {}).get(
            "operating_hours", "Mon-Sat: 8AM-6PM, Sun: Closed"
        )

        response = response_template.format(
            business_name=business_name,
            branch_info=branch_info,
            operating_hours=operating_hours,
        )
        return response

    async def _call_haiku(
        self,
        message: str,
        history: List[dict],
        context: Dict[str, Any],
        message_data: Dict[str, Any],
    ) -> Dict[str, Any]:
        """Call Claude Haiku for lightweight tasks."""
        system_prompt = SYSTEM_PROMPT_TEMPLATE.format(
            assistant_name="DataMonks AI",
            business_name=context.get("business_name", "our business"),
            primary_language=context.get("language", "en"),
            capabilities="Answer questions, help with orders, provide product info, book services.",
            context=f"Industry: {context.get('industry', 'general')}",
            tools_description=TOOLS_DESCRIPTION,
        )

        history_summary = self._summarize_history(history, max_messages=5)

        user_prompt = STAGE2_PROMPT.format(
            message=message,
            history_summary=history_summary,
            customer_name=context.get("customer_name", "Customer"),
            language=context.get("language", "en"),
            business_name=context.get("business_name", "our business"),
        )

        call_start = time.time()
        response = await self.haiku_client.messages.create(
            model=self.haiku_model,
            max_tokens=settings.anthropic.haiku_max_tokens,
            temperature=settings.anthropic.haiku_temperature,
            system=system_prompt,
            messages=[{"role": "user", "content": user_prompt}],
        )
        call_latency = int((time.time() - call_start) * 1000)

        # Calculate cost
        input_tokens = response.usage.input_tokens
        output_tokens = response.usage.output_tokens
        cost = (
            (input_tokens / 1000 * COST_PER_1K_INPUT_HAIKU)
            + (output_tokens / 1000 * COST_PER_1K_OUTPUT_HAIKU)
        )

        response_text = response.content[0].text if response.content else ""

        return {
            "response_text": response_text,
            "actions": self._extract_actions(response_text),
            "model_used": self.haiku_model,
            "stage": 2,
            "cost_usd": round(cost, 6),
            "tokens_input": input_tokens,
            "tokens_output": output_tokens,
            "tools_used": [],
            "latency_ms": call_latency,
        }

    async def _call_sonnet(
        self,
        message: str,
        history: List[dict],
        context: Dict[str, Any],
        message_data: Dict[str, Any],
    ) -> Dict[str, Any]:
        """Call Claude Sonnet for complex reasoning tasks."""
        system_prompt = SYSTEM_PROMPT_TEMPLATE.format(
            assistant_name="DataMonks AI",
            business_name=context.get("business_name", "our business"),
            primary_language=context.get("language", "en"),
            capabilities="Full sales assistance, complex problem solving, multilingual support, detailed recommendations, negotiation.",
            context=f"Industry: {context.get('industry', 'general')}. Provide comprehensive, well-reasoned responses.",
            tools_description=TOOLS_DESCRIPTION,
        )

        full_history = self._format_full_history(history, max_messages=20)
        product_matches = context.get("product_matches", "No specific product context.")
        recent_orders = context.get("recent_orders", "No recent orders.")
        branch_info = context.get("branch_info", "")
        promotions = context.get("promotions", "")
        customer_profile = json.dumps(
            {
                "name": context.get("customer_name", "Customer"),
                "language": context.get("language", "en"),
                "total_orders": context.get("total_orders", 0),
                "tags": context.get("customer_tags", []),
            },
            indent=2,
        )

        user_prompt = STAGE3_PROMPT.format(
            message=message,
            full_history=full_history,
            customer_profile=customer_profile,
            product_matches=product_matches,
            recent_orders=recent_orders,
            branch_info=branch_info,
            promotions=promotions,
            business_name=context.get("business_name", "our business"),
        )

        # Include tool definitions for function calling
        tools_param = [
            {
                "name": t["name"],
                "description": t["description"],
                "input_schema": {
                    "type": "object",
                    "properties": t["parameters"],
                },
            }
            for t in AVAILABLE_TOOLS
        ]

        call_start = time.time()
        response = await self.sonnet_client.messages.create(
            model=self.sonnet_model,
            max_tokens=settings.anthropic.sonnet_max_tokens,
            temperature=settings.anthropic.sonnet_temperature,
            system=system_prompt,
            messages=[{"role": "user", "content": user_prompt}],
            tools=tools_param,  # type: ignore[arg-type]
        )
        call_latency = int((time.time() - call_start) * 1000)

        # Calculate cost
        input_tokens = response.usage.input_tokens
        output_tokens = response.usage.output_tokens
        cost = (
            (input_tokens / 1000 * COST_PER_1K_INPUT_SONNET)
            + (output_tokens / 1000 * COST_PER_1K_OUTPUT_SONNET)
        )

        response_text = response.content[0].text if response.content else ""

        # Extract tool calls from response
        tools_used = []
        for block in response.content:
            if block.type == "tool_use":
                tools_used.append(block.name)

        return {
            "response_text": response_text,
            "actions": self._extract_actions(response_text),
            "model_used": self.sonnet_model,
            "stage": 3,
            "cost_usd": round(cost, 6),
            "tokens_input": input_tokens,
            "tokens_output": output_tokens,
            "tools_used": tools_used,
            "latency_ms": call_latency,
        }

    @staticmethod
    def _summarize_history(history: List[dict], max_messages: int = 5) -> str:
        """Create a brief summary of recent conversation history."""
        if not history:
            return "No previous messages."
        recent = history[-max_messages:]
        lines = []
        for msg in recent:
            role = msg.get("role", "user")
            content = msg.get("content", "")
            if len(content) > 100:
                content = content[:100] + "..."
            lines.append(f"{role}: {content}")
        return "\n".join(lines)

    @staticmethod
    def _format_full_history(history: List[dict], max_messages: int = 20) -> str:
        """Format full conversation history for Sonnet context."""
        if not history:
            return "No conversation history."
        recent = history[-max_messages:]
        lines = []
        for msg in recent:
            role = msg.get("role", "user")
            content = msg.get("content", "")
            lines.append(f"{role}: {content}")
        return "\n".join(lines)

    @staticmethod
    def _extract_actions(response_text: str) -> List[Dict[str, Any]]:
        """Extract action hints from the AI response text.

        Simple heuristic: look for patterns suggesting actions.
        In production, use structured output or tool calls.
        """
        actions = []
        text_lower = response_text.lower()

        if any(w in text_lower for w in ["order", "chukua", "nunua", "buy"]):
            actions.append({"type": "suggest_order"})
        if any(w in text_lower for w in ["book", "booking", "reserve", "hifadhi"]):
            actions.append({"type": "suggest_booking"})
        if any(w in text_lower for w in ["pay", "payment", "lipa"]):
            actions.append({"type": "suggest_payment"})
        if any(w in text_lower for w in ["human agent", "handoff", " mtu"]):
            actions.append({"type": "suggest_handoff"})
        if any(w in text_lower for w in ["location", "branch", "wapi"]):
            actions.append({"type": "suggest_location"})

        return actions

    @staticmethod
    def _build_cache_key(message: str, tenant_id: str) -> str:
        """Build a deterministic cache key from message content."""
        normalized = message.lower().strip()[:200]
        sig = hashlib.sha256(normalized.encode()).hexdigest()[:16]
        return f"ai:v2:{tenant_id}:{sig}"

    @staticmethod
    async def _track_usage(
        tenant_id: str, result: Dict[str, Any], message_data: Dict[str, Any]
    ) -> None:
        """Track AI usage for cost monitoring and billing."""
        try:
            from app.core.events import AIResponseGenerated, EventBus

            event = AIResponseGenerated(
                tenant_id=tenant_id,
                conversation_id=message_data.get("conversation_id", ""),
                customer_id=message_data.get("customer_id", ""),
                model=result.get("model_used", "unknown"),
                stage=result.get("stage", 0),
                input_tokens=result.get("tokens_input", 0),
                output_tokens=result.get("tokens_output", 0),
                cost_usd=result.get("cost_usd", 0),
                response_text_preview=result.get("response_text", "")[:200],
                actions=[a.get("type", "") for a in result.get("actions", [])],
            )
            await EventBus.publish(event)
        except Exception as exc:
            logger.error("Failed to track AI usage: %s", exc)

    async def generate_system_prompt(
        self,
        tenant_id: str,
        business_name: str,
        industry: str,
        products_summary: str,
        operating_hours: str,
        tone: str = "friendly",
    ) -> str:
        """Generate a custom system prompt for a tenant.

        This allows personalization of the AI's personality per business.
        """
        capabilities_map = {
            "retail": "Product recommendations, order taking, stock checks, delivery coordination, returns handling.",
            "hospitality": "Room bookings, table reservations, menu recommendations, special requests, check-in/out.",
            "healthcare": "Appointment scheduling, prescription refills, general health info, doctor referrals.",
            "beauty": "Service bookings, style recommendations, product sales, appointment reminders.",
            "food": "Menu browsing, order placement, delivery tracking, dietary recommendations, reservations.",
        }

        return SYSTEM_PROMPT_TEMPLATE.format(
            assistant_name=f"{business_name} Assistant",
            business_name=business_name,
            primary_language="English and Kiswahili",
            capabilities=capabilities_map.get(industry, "Customer support, order taking, and general inquiries."),
            context=f"Industry: {industry}. Operating hours: {operating_hours}. {products_summary}",
            tools_description=TOOLS_DESCRIPTION,
        )
