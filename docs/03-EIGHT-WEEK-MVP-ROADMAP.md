# DataMonks AI — Eight-Week MVP Implementation Roadmap

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Sprint Duration:** 8 weeks (56 days)  
> **Team Size:** 2–3 developers (backend-heavy)  
> **Philosophy:** "Ship fast, iterate faster. Working AI assistant by Week 4."

---

## Pre-Week Checklist (Complete Before Day 1)

These must be completed before writing a single line of application code.

### Accounts & Access

| Item | Action | Time |
|------|--------|------|
| Meta Business Account | Register at business.facebook.com, verify business | 2 hours |
| Meta Developer App | Create at developers.facebook.com | 30 min |
| Anthropic Console | Sign up at console.anthropic.com, get API key | 30 min |
| AWS Account | Create root account, set up IAM users with MFA | 2 hours |
| Cloudflare Account | Sign up, add domain, configure DNS | 1 hour |
| Safaricom Developer | Register at developer.safaricom.co.ke for M-Pesa | 1 hour |
| GitHub Organization | Create org, set up repo structure | 30 min |
| Clerk.dev | Sign up, configure application | 30 min |

### Local Environment

| Item | Action | Time |
|------|--------|------|
| Docker Desktop | Install, verify `docker-compose` works | 30 min |
| Python 3.11+ | Install via pyenv or asdf | 15 min |
| Node.js 20+ | Install via nvm or asdf | 15 min |
| PostgreSQL 15 | Verify via Docker (we'll use containerized) | 10 min |
| Redis 7 | Verify via Docker | 10 min |
| ngrok | Install for local webhook testing | 10 min |
| IDE Setup | VS Code/Cursor with Python + TypeScript extensions | 30 min |

### Development Tools

| Item | Action | Time |
|------|--------|------|
| `.env` file | Create with all API keys (DO NOT COMMIT) | 30 min |
| Git hooks | Install pre-commit with black, ruff, mypy | 15 min |
| Postman/Insomnia | Import Meta API collection | 15 min |
| pgAdmin/DBeaver | Connect to local PostgreSQL | 15 min |
| Redis Insight | Install for Redis debugging | 10 min |

---

## Week 1: Foundation & Meta Integration

> **Theme:** "Hello, WhatsApp." — Get a message from Meta and respond.

### Day 1–2: Docker Setup, Project Scaffolding, Database Schema

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–1 | Initialize Git repo, create branch protection rules | `main` branch protected |
| 1–3 | Create Docker Compose: PostgreSQL 15 + PostGIS + pgvector, Redis 7, FastAPI, Nginx | `docker-compose.yml` |
| 3–5 | Set up FastAPI project structure: `app/api`, `app/services`, `app/db`, `app/core`, `app/models` | Project skeleton |
| 5–8 | Configure environment management (Pydantic Settings), logging (structlog), database connection (SQLAlchemy async) | `.env` template, DB connection working |

```yaml
# docker-compose.yml — Day 1 deliverable
datamonks:
  version: "3.8"
  services:
    db:
      image: ankane/pgvector:latest
      environment:
        POSTGRES_DB: datamonks
        POSTGRES_USER: datamonks
        POSTGRES_PASSWORD: ${DB_PASSWORD}
      ports:
        - "5432:5432"
      volumes:
        - postgres_data:/var/lib/postgresql/data
        - ./init-db:/docker-entrypoint-initdb.d
      healthcheck:
        test: ["CMD-SHELL", "pg_isready -U datamonks"]
        interval: 5s
        timeout: 5s
        retries: 5

    redis:
      image: redis:7-alpine
      ports:
        - "6379:6379"
      volumes:
        - redis_data:/data
      command: redis-server --appendonly yes

    api:
      build:
        context: ./backend
        dockerfile: Dockerfile
      ports:
        - "8000:8000"
      environment:
        - DATABASE_URL=postgresql+asyncpg://datamonks:${DB_PASSWORD}@db:5432/datamonks
        - REDIS_URL=redis://redis:6379/0
      env_file:
        - .env
      depends_on:
        db:
          condition: service_healthy
        redis:
          condition: service_started
      volumes:
        - ./backend:/app
      command: uvicorn app.main:app --host 0.0.0.0 --reload

    nginx:
      image: nginx:alpine
      ports:
        - "80:80"
        - "443:443"
      volumes:
        - ./nginx/nginx.conf:/etc/nginx/nginx.conf
      depends_on:
        - api

  volumes:
    postgres_data:
    redis_data:
```

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create database schema: `tenants`, `subscription_plans`, `customers`, `conversations`, `messages`, `products`, `orders` | SQL migration files |
| 2–4 | Create SQLAlchemy models with async support | `app/models/` directory |
| 4–6 | Set up Alembic for database migrations | First migration applied |
| 6–8 | Create repository pattern base classes | `app/db/repositories/base.py` |

```sql
-- V1__initial_schema.sql — Core tables
-- Run via Alembic or init script

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS postgis;
CREATE EXTENSION IF NOT EXISTS vector;

-- Platform tables (public schema, no RLS)
CREATE TABLE tenants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    slug VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    business_type VARCHAR(100) NOT NULL,
    description TEXT,
    plan VARCHAR(20) DEFAULT 'free',
    is_active BOOLEAN DEFAULT true,
    is_suspended BOOLEAN DEFAULT false,
    ai_name VARCHAR(100),
    ai_personality VARCHAR(20) DEFAULT 'friendly',
    settings JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE subscription_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name VARCHAR(50) UNIQUE NOT NULL,
    display_name VARCHAR(100),
    price_kes INTEGER NOT NULL,
    features JSONB NOT NULL DEFAULT '{}',
    limits JSONB NOT NULL DEFAULT '{}',
    is_active BOOLEAN DEFAULT true
);

-- Seed plans
INSERT INTO subscription_plans (name, display_name, price_kes, features, limits) VALUES
('free', 'Free', 0, '{"whatsapp": true, "ai_assistant": true, "products": true, "branches": true}', 
 '{"products": 20, "branches": 1, "messages_per_day": 100, "ai_calls_per_day": 50}'),
('starter', 'Starter', 2900, '{"whatsapp": true, "instagram": true, "ai_assistant": true, "products": true, "orders": true, "mpesa": true, "branches": true}', 
 '{"products": 100, "branches": 3, "team_members": 2, "messages_per_day": 1000, "ai_calls_per_day": 500}'),
('growth', 'Growth', 7900, '{"whatsapp": true, "instagram": true, "messenger": true, "ai_assistant": true, "ai_personality": true, "rag_search": true, "products": true, "orders": true, "mpesa": true, "appointments": true, "branches": true, "human_handoff": true}', 
 '{"products": 500, "branches": 10, "team_members": 5, "messages_per_day": 5000, "ai_calls_per_day": 2000}'),
('pro', 'Pro', 19900, '{"all_features": true}', 
 '{"products": -1, "branches": -1, "team_members": -1, "messages_per_day": -1, "ai_calls_per_day": -1}');

-- Tenant-scoped tables (will have RLS)
CREATE TABLE customers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    phone VARCHAR(20),
    name VARCHAR(255),
    email VARCHAR(255),
    platform VARCHAR(20), -- 'whatsapp', 'instagram', 'messenger'
    platform_id VARCHAR(100), -- Meta user ID
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW(),
    UNIQUE(tenant_id, phone)
);

CREATE TABLE conversations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id UUID NOT NULL REFERENCES customers(id),
    platform VARCHAR(20) NOT NULL,
    status VARCHAR(20) DEFAULT 'active', -- 'active', 'closed', 'archived'
    last_message_at TIMESTAMPTZ,
    ai_enabled BOOLEAN DEFAULT true,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE messages (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    conversation_id UUID NOT NULL REFERENCES conversations(id),
    customer_id UUID REFERENCES customers(id),
    content TEXT NOT NULL,
    direction VARCHAR(10) NOT NULL, -- 'inbound', 'outbound'
    message_type VARCHAR(20) DEFAULT 'text', -- 'text', 'image', 'template', 'interactive'
    platform VARCHAR(20) NOT NULL,
    platform_message_id VARCHAR(100),
    media_url TEXT,
    metadata JSONB DEFAULT '{}',
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE INDEX idx_messages_tenant_conversation ON messages(tenant_id, conversation_id, created_at DESC);
CREATE INDEX idx_messages_platform_id ON messages(platform_message_id);
```

---

### Day 3–4: Meta App Creation, Webhook Verification, Basic Message Echo

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–1 | Follow [01-META-DEVELOPER-PLATFORM-SETUP.md](01-META-DEVELOPER-PLATFORM-SETUP.md) Steps 1–4 | Meta app created with WA, IG, Messenger |
| 1–2 | Configure webhook endpoint in Meta dashboard | Callback URL configured |
| 2–4 | Implement `GET /webhooks/meta` verification handler | Webhook verification working |
| 4–6 | Implement `POST /webhooks/meta` message receiver with signature verification | Receives WhatsApp messages |
| 6–8 | Parse incoming WhatsApp message payload, extract text + sender | Message parsing working |

```python
# Day 3-4: Minimal webhook handler
# app/api/webhooks.py

from fastapi import APIRouter, Request, HTTPException, Header
from fastapi.responses import PlainTextResponse
import hmac, hashlib, json, os

router = APIRouter()

VERIFY_TOKEN = os.getenv("WEBHOOK_VERIFY_TOKEN")
APP_SECRET = os.getenv("META_APP_SECRET")

@router.get("/meta")
async def verify_webhook(hub_mode: str, hub_verify_token: str, hub_challenge: str):
    if hub_mode == "subscribe" and hub_verify_token == VERIFY_TOKEN:
        return PlainTextResponse(hub_challenge)
    raise HTTPException(403, "Verification failed")

@router.post("/meta")
async def receive_webhook(request: Request, x_hub_signature_256: str = Header(None)):
    body = await request.body()
    
    # Verify signature
    if APP_SECRET:
        expected = hmac.new(APP_SECRET.encode(), body, hashlib.sha256).hexdigest()
        if not hmac.compare_digest(f"sha256={expected}", x_hub_signature_256):
            raise HTTPException(403, "Invalid signature")
    
    payload = json.loads(body)
    
    # Route by platform
    if payload.get("object") == "whatsapp_business_account":
        for entry in payload.get("entry", []):
            for change in entry.get("changes", []):
                for msg in change.get("value", {}).get("messages", []):
                    print(f"📩 From {msg['from']}: {msg.get('text', {}).get('body', '')}")
    
    return {"status": "received"}
```

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement basic echo: reply with the same message received | Message echo working |
| 2–4 | Add message storage: save incoming + outgoing messages to DB | Messages persisted |
| 4–6 | Create conversation tracking: group messages by sender | Conversations created |
| 6–8 | Test end-to-end: send WhatsApp message → receive → verify echo | ✅ E2E test passed |

**Day 4 End — Success Criteria:**
- [ ] Send a WhatsApp message to your test number
- [ ] Message appears in your database
- [ ] Receive an echo reply within 2 seconds
- [ ] Webhook verification passes Meta's check

---

### Day 5–7: Outbound Messaging, Message Templates, Channel Abstraction

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement outbound WhatsApp message sender (Cloud API) | Can send messages to any number |
| 2–4 | Create unified message schema (abstracts WA/IG/Messenger) | `UnifiedMessage` dataclass |
| 5–6 | Implement channel adapters (WhatsAppAdapter, InstagramAdapter, MessengerAdapter) | `app/services/messaging/adapters/` |
| 6–8 | Create message template system + template definitions | Template manager class |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create welcome, order_confirmation, payment_request templates | 3 templates defined in code |
| 2–4 | Implement template submission API (create templates in Meta) | Templates submitted for review |
| 4–6 | Add template variable substitution (`{{1}}` → actual value) | Dynamic template rendering |
| 6–8 | Support for button/quick reply templates | Interactive messages working |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Add message status tracking (sent, delivered, read) | Status updates in DB |
| 3–5 | Implement media message handling (images, audio) | Media download + storage |
| 5–7 | Add typing indicator support (Instagram/Messenger) | `typing_on` sent before responses |
| 7–8 | Clean up code, write tests for messaging layer | Unit tests passing |

**Week 1 Deliverables:**
- [ ] Docker environment running locally
- [ ] Database schema created and migrated
- [ ] Meta webhook verified
- [ ] WhatsApp message echo working
- [ ] Message storage (DB persistence)
- [ ] Outbound messaging (templates + text)
- [ ] Channel abstraction layer

---

## Week 2: Multi-Tenant Core

> **Theme:** "Many businesses, one platform." — Every feature is now tenant-aware.

### Day 1–2: Tenant Schema, RLS Policies, User Auth

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Add `tenant_id` to all tenant-scoped tables | Schema updated |
| 2–4 | Implement Row-Level Security policies | RLS policies created |
| 4–6 | Create tenant context setter (SET LOCAL app.current_tenant) | Context switching working |
| 6–8 | Build tenant resolution middleware (subdomain, header, API key) | `TenantResolutionMiddleware` |

```sql
-- Day 1: RLS Policies
CREATE OR REPLACE FUNCTION get_current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_tenant', true), '')::UUID;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Enable RLS
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;

-- Tenant isolation policy
CREATE POLICY tenant_isolation ON customers
    USING (tenant_id = get_current_tenant_id());
CREATE POLICY tenant_isolation ON conversations
    USING (tenant_id = get_current_tenant_id());
CREATE POLICY tenant_isolation ON messages
    USING (tenant_id = get_current_tenant_id());
```

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement JWT token validation middleware | `JWTAuthMiddleware` |
| 2–4 | Create user authentication endpoints (login, register) via Clerk | Auth endpoints |
| 4–6 | Build tenant membership system (users belong to tenants) | `tenant_members` table |
| 6–8 | Add role-based access control (owner, admin, agent) | RBAC middleware |

### Day 3–4: Tenant Onboarding API, Plan/Feature Management

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create tenant registration endpoint | `POST /tenants` |
| 2–4 | Implement plan assignment + feature flags | Plan-based feature access |
| 4–6 | Build tenant settings API (AI name, personality, hours) | `PATCH /tenants/{id}/settings` |
| 6–8 | Create tenant channel configuration (phone numbers, IG accounts) | Channel config API |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement subscription enforcement middleware | Feature gating working |
| 2–4 | Build usage tracking system (messages, AI calls, products) | `usage_logs` table |
| 4–6 | Add plan upgrade/downgrade logic | Subscription changes handled |
| 6–8 | Create seed data + test tenants | Dev environment populated |

### Day 5–7: Admin Dashboard Tenant Management, Subscription Enforcement

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Next.js project scaffold with App Router, Tailwind, shadcn/ui | Frontend project running |
| 3–6 | Build tenant onboarding wizard (step-by-step form) | Onboarding UI |
| 6–8 | Add Clerk authentication integration (login/signup pages) | Auth flow working |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build dashboard layout (sidebar, header, main content) | `app/(dashboard)/layout.tsx` |
| 3–6 | Create tenant settings page (business info, AI config) | Settings form |
| 6–8 | Build plan selection + billing preview page | Plans UI |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Add subscription gating UI (upgrade prompts, feature locks) | Gated features |
| 3–5 | Create team member invitation flow | Invite system |
| 5–7 | Write API integration layer (React Query setup) | `lib/api.ts` with hooks |
| 7–8 | End-to-end test: register tenant → configure → send message | ✅ Full flow working |

**Week 2 Deliverables:**
- [ ] Multi-tenant database with RLS
- [ ] Tenant resolution middleware
- [ ] JWT authentication (Clerk)
- [ ] Role-based access control
- [ ] Tenant onboarding API + UI
- [ ] Plan/feature management
- [ ] Subscription enforcement
- [ ] Dashboard scaffold with auth

---

## Week 3: AI Router & Conversations

> **Theme:** "The brain turns on." — AI classifies intent and responds intelligently.

### Day 1–2: AI Router with 3-Stage Classification

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Anthropic SDK, configure API keys | Claude client working |
| 2–4 | Build intent classifier (Stage 1: Haiku, AUTOMATION/AI_SIMPLE/AI_COMPLEX) | Classifier function |
| 4–6 | Implement automation path (keyword matching, no AI cost) | Automation handler |
| 6–8 | Build AI simple path (Haiku for FAQ, basic responses) | `handle_ai_simple()` |

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build AI complex path (Sonnet for multi-step reasoning) | `handle_ai_complex()` |
| 3–5 | Create AI cost tracking (log every call: model, tokens, cost) | Cost logger |
| 5–7 | Add AI circuit breaker (failover to templates if AI down) | Graceful degradation |
| 7–8 | Test all 3 paths with real messages | ✅ Classification accurate |

```python
# Day 1-2: Intent Classifier
async def classify_intent(message: str, tenant_context: dict) -> IntentDecision:
    """Stage 1: Fast classification with Haiku."""
    
    prompt = f"""Classify the user message for a {tenant_context['business_type']}.
Message: "{message}"

Respond with ONLY a JSON object:
{{
    "intent": "order|booking|faq|complaint|greeting|location|general",
    "complexity": "automation|simple|complex",
    "confidence": 0.0-1.0
}}"""

    response = await anthropic_client.messages.create(
        model="claude-3-haiku-20240307",
        max_tokens=150,
        temperature=0,
        messages=[{"role": "user", "content": prompt}]
    )
    
    return parse_classification(response.content[0].text)
```

### Day 3–4: Prompt System, Tool Calling Framework

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create prompt template system with tenant customization | `PromptManager` class |
| 2–4 | Build system prompt generator (business context, personality) | Dynamic system prompts |
| 4–6 | Implement tool registry (search_products, create_order, etc.) | `ToolRegistry` |
| 6–8 | Create tool calling format for Claude (XML-style) | Tool definitions |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Implement tool execution framework (parse → execute → respond) | Tool runner |
| 3–5 | Build `search_products` tool (text search + vector search) | Product search tool |
| 5–7 | Add `get_order_status` and `create_order` tools | Order tools |
| 7–8 | Test tool calling end-to-end | ✅ Tools execute correctly |

```python
# Day 3-4: Tool Registry
TOOLS = [
    {
        "name": "search_products",
        "description": "Search the product catalog by name, category, or description",
        "input_schema": {
            "type": "object",
            "properties": {
                "query": {"type": "string", "description": "Search query"},
                "category": {"type": "string", "description": "Optional category filter"},
                "limit": {"type": "integer", "default": 5}
            },
            "required": ["query"]
        }
    },
    {
        "name": "create_order",
        "description": "Create a new order for the customer",
        "input_schema": {
            "type": "object",
            "properties": {
                "items": {
                    "type": "array",
                    "items": {
                        "type": "object",
                        "properties": {
                            "product_id": {"type": "string"},
                            "quantity": {"type": "integer"}
                        }
                    }
                },
                "delivery_method": {"type": "string", "enum": ["pickup", "delivery"]}
            },
            "required": ["items"]
        }
    }
]
```

### Day 5–7: Conversation Management, Context/Memory, Socket.IO Real-Time

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build conversation memory (fetch last N messages as context) | `ConversationMemory` |
| 2–4 | Implement conversation context injection into prompts | Context-aware responses |
| 4–6 | Add customer profile enrichment (order history, preferences) | Customer context |
| 6–8 | Create conversation summary for long conversations | Summarization function |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Socket.IO server with Redis adapter | Socket.IO working |
| 2–4 | Build real-time message broadcasting (new messages to dashboard) | `broadcast_new_message()` |
| 5–6 | Add typing indicator sync (AI typing → dashboard shows typing) | Typing indicators |
| 6–8 | Implement unread message counters | Badge counters |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build real-time inbox UI (conversation list + message thread) | Inbox page |
| 3–5 | Add conversation actions (assign, close, AI toggle) | Action buttons |
| 5–7 | Implement human handoff (pause AI, notify team) | Handoff flow |
| 7–8 | Polish: timestamps, message bubbles, scroll behavior | Inbox polished |

**Week 3 Deliverables:**
- [ ] 3-stage AI router (automation/simple/complex)
- [ ] Intent classification with Haiku
- [ ] Prompt system with tenant customization
- [ ] Tool calling framework (3+ tools)
- [ ] Conversation memory + context injection
- [ ] Socket.IO real-time messaging
- [ ] Dashboard inbox UI
- [ ] Human handoff capability

---

## Week 4: Commerce Workflows

> **Theme:** "Show me the money." — Products, cart, orders, and M-Pesa payments.

### Day 1–2: Product Catalog CRUD, Category Management

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create products table (with pgvector embedding column) | `products` schema |
| 2–4 | Build product CRUD API | `GET/POST/PATCH/DELETE /products` |
| 4–6 | Create category system (hierarchical categories) | `categories` table + API |
| 6–8 | Add product media support (images via S3) | Image upload + storage |

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build product management UI (table, create, edit forms) | Products page |
| 3–5 | Add category tree component | Category UI |
| 5–7 | Create product AI search endpoint (pgvector similarity) | Vector search API |
| 7–8 | Seed sample products for testing | Demo data |

```sql
-- Products with vector embeddings
CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    price DECIMAL(10,2) NOT NULL,
    category_id UUID REFERENCES categories(id),
    image_url TEXT,
    is_available BOOLEAN DEFAULT true,
    metadata JSONB DEFAULT '{}',
    embedding VECTOR(1536),  -- OpenAI text-embedding-3-small
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- HNSW index for fast similarity search
CREATE INDEX idx_products_embedding ON products 
    USING hnsw (embedding vector_cosine_ops);
```

### Day 3–4: Cart Management, Order Workflow Engine

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build cart system (Redis-based, per-conversation) | Cart functions |
| 2–4 | Implement add_to_cart, remove_from_cart, view_cart | Cart API |
| 4–6 | Create order workflow state machine (pending → confirmed → paid → delivered) | State machine |
| 6–8 | Build order creation flow (cart → order → payment prompt) | Order creation |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement order confirmation messages (template + AI) | Confirmation flow |
| 2–4 | Add order status tracking + updates | Status workflow |
| 4–6 | Build order management API (list, filter, update status) | Order CRUD |
| 6–8 | Create orders dashboard page | Orders UI |

### Day 5–7: M-Pesa STK Push Integration, Payment Callbacks

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Safaricom Daraja API credentials | M-Pesa credentials |
| 2–4 | Implement access token generation | OAuth working |
| 4–6 | Build STK Push request (initiate payment) | `initiate_stk_push()` |
| 6–8 | Create callback endpoint for M-Pesa | `POST /webhooks/mpesa/callback` |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement callback handler (parse payment result, update order) | Callback processing |
| 2–4 | Add payment retry logic (failed → retry, timeout → notify) | Retry mechanism |
| 4–6 | Create payment confirmation messages (WhatsApp template) | Payment confirmation |
| 6–8 | Build payment tracking in dashboard | Payment UI |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Test full payment flow: order → STK Push → callback → confirmation | ✅ E2E payment |
| 2–4 | Add order analytics (revenue, payment success rate) | Analytics base |
| 4–6 | Implement order notification templates | Order status templates |
| 6–8 | Write payment tests, handle edge cases | Tests passing |

**Week 4 Deliverables:**
- [ ] Product catalog CRUD + categories
- [ ] AI-powered product search (pgvector)
- [ ] Cart management system
- [ ] Order workflow state machine
- [ ] M-Pesa STK Push integration
- [ ] Payment callback handling
- [ ] Order dashboard UI
- [ ] End-to-end order + payment flow

---

## Week 5: Booking & Appointments

> **Theme:** "Save me a spot." — Service catalog, availability, and scheduling.

### Day 1–2: Service Catalog, Availability Management

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create services table (service name, duration, price, description) | `services` schema |
| 2–4 | Build service CRUD API | Service endpoints |
| 4–6 | Create availability system (time slots per service per day) | `availability_slots` table |
| 6–8 | Implement availability generation (recurring schedules) | Slot generation |

```sql
-- Services and availability
CREATE TABLE services (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name VARCHAR(255) NOT NULL,
    description TEXT,
    duration_minutes INTEGER NOT NULL DEFAULT 30,
    price DECIMAL(10,2) NOT NULL,
    buffer_minutes INTEGER DEFAULT 0,
    max_bookings_per_slot INTEGER DEFAULT 1,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE availability_slots (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL,
    service_id UUID NOT NULL REFERENCES services(id),
    branch_id UUID REFERENCES branches(id),
    date DATE NOT NULL,
    start_time TIME NOT NULL,
    end_time TIME NOT NULL,
    capacity INTEGER DEFAULT 1,
    booked_count INTEGER DEFAULT 0,
    is_available BOOLEAN DEFAULT true,
    UNIQUE(service_id, branch_id, date, start_time)
);
```

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build availability management UI (calendar view) | Calendar component |
| 3–5 | Add service configuration page | Services UI |
| 5–7 | Implement slot booking validation (check capacity, prevent double-book) | Booking validation |
| 7–8 | Create branch association for services | Branch-specific services |

### Day 3–4: Booking Workflow, Calendar Integration

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create bookings table + booking workflow state machine | `bookings` schema |
| 2–4 | Build booking creation flow (select service → date → time → confirm) | Booking API |
| 4–6 | Implement booking confirmation + calendar invite generation | Confirmation flow |
| 6–8 | Add booking modification and cancellation | Edit/cancel booking |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build AI booking conversation flow (natural language to booking) | AI booking handler |
| 2–4 | Add booking tools to AI (check_availability, create_booking) | Booking tools |
| 4–6 | Create booking dashboard (list view, filters, status) | Bookings UI |
| 6–8 | Implement booking detail view with customer info | Booking detail |

### Day 5–7: Reminders, Follow-ups (Celery Scheduled Tasks)

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Celery with Redis broker + beat scheduler | Celery workers running |
| 2–4 | Implement reminder task (send 24h and 1h before appointment) | Reminder scheduler |
| 4–6 | Create reminder message templates | Reminder templates |
| 6–8 | Add follow-up task (send "How was your visit?" after appointment) | Follow-up scheduler |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build notification preferences (customer can opt in/out) | Preference system |
| 2–4 | Add reschedule flow (suggest next available slots) | Reschedule API |
| 4–6 | Implement waitlist (notify when slot becomes available) | Waitlist system |
| 6–8 | Create booking analytics (bookings per day, no-show rate) | Booking stats |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Write booking end-to-end tests | Tests passing |
| 3–5 | Add conflict detection (overlapping bookings) | Conflict prevention |
| 5–7 | Polish: validation, error messages, edge cases | Booking robust |
| 7–8 | Document booking API endpoints | API docs updated |

**Week 5 Deliverables:**
- [ ] Service catalog CRUD
- [ ] Availability management (calendar)
- [ ] Booking workflow state machine
- [ ] AI-powered booking conversation
- [ ] Celery scheduled reminders
- [ ] Booking dashboard UI
- [ ] Reschedule + waitlist

---

## Week 6: Spatial Intelligence

> **Theme:** "Where are you?" — Branches, maps, delivery zones, and routing.

### Day 1–2: PostGIS Setup, Branch Location Management

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–1 | Verify PostGIS extension is loaded | `SELECT PostGIS_Version()` |
| 1–3 | Create branches table with GEOGRAPHY(POINT) column | `branches` schema |
| 3–5 | Build branch CRUD API | Branch endpoints |
| 5–7 | Add geocoding integration (convert address to lat/lng) | Geocoding service |
| 7–8 | Create branch management UI | Branches page |

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement nearest branch search (ST_Distance) | `find_nearest_branches()` |
| 2–4 | Create location sharing handler (WhatsApp location messages) | Location parser |
| 4–6 | Build "find nearest branch" AI tool | AI location tool |
| 6–8 | Add Google Maps link generation for directions | Maps links |

```python
# Day 1-2: Nearest branch search
async def find_nearest_branches(tenant_id: str, latitude: float, longitude: float, limit: int = 3):
    query = """
    SELECT 
        b.id, b.name, b.address, b.phone, b.operating_hours,
        ST_Distance(
            b.location::geography,
            ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
        )::FLOAT as distance_meters,
        GREATEST(5, (ST_Distance(
            b.location::geography,
            ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
        ) / 1000 * 5)::INTEGER) as estimated_minutes
    FROM branches b
    WHERE b.tenant_id = :tenant_id AND b.is_active = true
    ORDER BY b.location::geography <-> ST_SetSRID(ST_MakePoint(:lng, :lat), 4326)::geography
    LIMIT :limit
    """
    
    result = await db.execute(query, {
        "tenant_id": tenant_id,
        "lat": latitude,
        "lng": longitude,
        "limit": limit
    })
    
    return result.fetchall()
```

### Day 3–4: Nearest Branch Search, Delivery Zones

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create delivery_zones table with GEOGRAPHY(POLYGON) | `delivery_zones` schema |
| 2–4 | Build delivery zone CRUD API (polygon from lat/lng points) | Zone endpoints |
| 4–6 | Implement "is point in zone" check (ST_Contains) | Zone validation |
| 6–8 | Add delivery fee calculation based on zone | Fee calculator |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build delivery zone map UI (draw polygon on map) | Zone map component |
| 3–5 | Create zone-based delivery availability check | Delivery eligibility |
| 5–7 | Add delivery ETA estimation based on distance | ETA calculator |
| 7–8 | Integrate delivery check into order workflow | Zone-aware ordering |

### Day 5–7: Delivery Ticket Generation, Location Links

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create delivery ticket system (order → dispatch → tracking) | `delivery_tickets` table |
| 2–4 | Implement delivery status workflow (preparing → dispatched → delivered) | Status flow |
| 4–6 | Build rider notification system (SMS/WhatsApp to delivery person) | Rider notifications |
| 6–8 | Add live location link generation (customer can track rider) | Tracking links |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Create delivery dashboard (active deliveries, map view) | Delivery UI |
| 2–4 | Implement delivery completion flow (confirm delivery, get feedback) | Completion flow |
| 4–6 | Add delivery analytics (avg delivery time, zones performance) | Delivery stats |
| 6–8 | Test full delivery flow: order → payment → dispatch → tracking | ✅ E2E delivery |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Add pickup order flow (simpler than delivery) | Pickup workflow |
| 3–5 | Implement pickup notification ("Your order is ready!") | Pickup alerts |
| 5–7 | Polish spatial features: error handling, edge cases | Robust spatial |
| 7–8 | Optimize spatial queries (verify index usage) | Query performance |

**Week 6 Deliverables:**
- [ ] PostGIS branches with geolocation
- [ ] Nearest branch search
- [ ] Delivery zone management (polygons)
- [ ] Zone-based delivery availability
- [ ] Delivery ticket system
- [ ] Rider notifications + tracking links
- [ ] Delivery dashboard
- [ ] Pickup workflow

---

## Week 7: Dashboard & Frontend

> **Theme:** "Command center." — Beautiful, real-time, mobile-first dashboard.

### Day 1–2: Next.js Dashboard Scaffold, Auth, Layout

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Next.js 14 project with App Router, Tailwind, TypeScript | Frontend project |
| 2–4 | Configure shadcn/ui components (button, card, input, dialog, table) | UI components |
| 4–6 | Build app layout: sidebar navigation, header with tenant switcher | `app/layout.tsx` |
| 6–8 | Implement dark/light mode with next-themes | Theme toggle |

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Add mobile-responsive sidebar (collapsible, hamburger menu) | Mobile layout |
| 2–4 | Build stats cards component (revenue, orders, messages, AI usage) | `StatsCards` |
| 4–6 | Create overview/dashboard home page with KPI grid | Dashboard page |
| 6–8 | Add recent activity feed + quick actions | Activity feed |

### Day 3–4: Real-Time Inbox with Socket.IO

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Set up Socket.IO client in Next.js (connect, auth, rooms) | Socket client hook |
| 2–4 | Build conversation list component (real-time updates) | `ConversationList` |
| 4–6 | Create message thread component (send/receive, scroll) | `MessageThread` |
| 6–8 | Implement real-time message display (new messages appear instantly) | Live messages |

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Add message sending from dashboard (reply to customers) | Send message UI |
| 2–4 | Build conversation filters (all, unread, assigned, platform) | Filter bar |
| 4–6 | Implement conversation actions (assign, close, label, star) | Action buttons |
| 6–8 | Add search conversations functionality | Search bar |

```tsx
// Day 3-4: Real-time inbox component
// app/(dashboard)/inbox/page.tsx

"use client";

import { useEffect, useState } from "react";
import { useSocket } from "@/hooks/use-socket";
import { ConversationList } from "@/components/inbox/conversation-list";
import { MessageThread } from "@/components/inbox/message-thread";

export default function InboxPage() {
  const [selectedConversation, setSelectedConversation] = useState<string | null>(null);
  const { socket, isConnected } = useSocket();

  useEffect(() => {
    if (!socket) return;

    socket.on("new_message", (message) => {
      // Play notification sound
      // Update conversation list
      // If selected conversation, append to thread
    });

    socket.on("conversation_updated", (update) => {
      // Update conversation preview in list
    });

    return () => {
      socket.off("new_message");
      socket.off("conversation_updated");
    };
  }, [socket, selectedConversation]);

  return (
    <div className="flex h-[calc(100vh-4rem)]">
      <ConversationList 
        onSelect={setSelectedConversation}
        selectedId={selectedConversation}
      />
      {selectedConversation ? (
        <MessageThread conversationId={selectedConversation} />
      ) : (
        <div className="flex-1 flex items-center justify-center text-muted-foreground">
          Select a conversation to start messaging
        </div>
      )}
    </div>
  );
}
```

### Day 5–7: Orders, Bookings, Analytics Pages

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build orders list page (table with filters, status badges) | Orders page |
| 2–4 | Create order detail view (items, customer, payment, timeline) | Order detail |
| 4–6 | Add order status actions (confirm, mark ready, dispatch, complete) | Status actions |
| 6–8 | Implement order search + export (CSV) | Search + export |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build bookings calendar view (day/week/month) | Calendar view |
| 2–4 | Create bookings list view (upcoming, past, cancelled) | Bookings list |
| 4–6 | Add booking detail + edit modal | Booking detail |
| 6–8 | Implement booking actions (confirm, reschedule, cancel, check-in) | Booking actions |

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–3 | Build analytics page with Recharts (revenue chart, orders chart) | Charts |
| 3–5 | Add AI usage analytics (cost, message distribution, model usage) | AI analytics |
| 5–7 | Create platform usage cards (messages sent, AI calls, active customers) | Usage cards |
| 7–8 | Polish: loading states, empty states, error boundaries | Polish |

**Week 7 Deliverables:**
- [ ] Next.js dashboard with layout + auth
- [ ] Dark/light mode
- [ ] Mobile-responsive design
- [ ] Real-time inbox (Socket.IO)
- [ ] Orders management (list, detail, actions)
- [ ] Bookings calendar + list
- [ ] Analytics with charts
- [ ] Export functionality

---

## Week 8: Polish & Deploy

> **Theme:** "Ship it." — Performance, security, testing, production.

### Day 1–2: AI Settings, Billing Page, Subscription Controls

#### Day 1 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build AI settings page (personality, name, tone selector) | AI settings |
| 2–4 | Add knowledge base upload (PDF/CSV for RAG) | Document upload |
| 4–6 | Create custom instructions editor (system prompt override) | Prompt editor |
| 6–8 | Implement AI response preview (test AI with sample messages) | AI playground |

#### Day 2 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Build billing page (current plan, usage, upgrade options) | Billing page |
| 2–4 | Add M-Pesa payment for plan upgrades | Upgrade payment |
| 4–6 | Implement usage tracking display (messages, AI calls, products) | Usage dashboard |
| 6–8 | Create invoice/transaction history | Billing history |

### Day 3–4: Redis Caching, Rate Limiting, Error Handling

#### Day 3 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Implement Redis caching layer (tenant config, product catalog) | Cache decorators |
| 2–4 | Add per-tenant rate limiting (messages/minute, AI calls/day) | Rate limiter |
| 4–6 | Create global rate limiting (API abuse prevention) | Global limits |
| 6–8 | Add API response caching (GET endpoints) | Response cache |

```python
# Day 3: Rate limiting
def rate_limit(key_prefix: str, requests: int, window: int):
    """Rate limit decorator using Redis."""
    def decorator(func):
        async def wrapper(*args, **kwargs):
            tenant_id = kwargs.get("tenant_id") or args[0].state.tenant_id
            key = f"rate_limit:{key_prefix}:{tenant_id}"
            
            pipe = redis.pipeline()
            pipe.incr(key)
            pipe.expire(key, window)
            results = pipe.execute()
            
            current = results[0]
            if current > requests:
                raise HTTPException(429, f"Rate limit: {requests}/{window}s")
            
            return await func(*args, **kwargs)
        return wrapper
    return decorator

# Usage
@rate_limit("messages", requests=60, window=60)  # 60 msg/min
async def send_message(...):
    ...
```

#### Day 4 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Add comprehensive error handling (custom exceptions, handlers) | Error handlers |
| 2–4 | Implement structured logging (structlog, correlation IDs) | Logging setup |
| 4–6 | Add request/response logging middleware | Request logging |
| 6–8 | Create error monitoring integration (Sentry) | Sentry setup |

### Day 5–6: Testing (End-to-End, Load, Security)

#### Day 5 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Write unit tests for core services (AI router, messaging, workflow) | Unit tests |
| 2–4 | Create integration tests (webhook → AI → response → DB) | Integration tests |
| 4–6 | Build end-to-end tests (simulate full conversation flows) | E2E tests |
| 6–8 | Add API contract tests (verify response schemas) | Contract tests |

#### Day 6 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–2 | Run load tests (Locust: 1000 concurrent webhook requests) | Load test results |
| 2–4 | Perform security audit (checklist + automated scan) | Security report |
| 4–6 | Fix any critical issues found in testing | Issues resolved |
| 6–8 | Final code review + documentation update | Code reviewed |

### Day 7: Production Deployment, Monitoring Setup

#### Day 7 Tasks

| Hour | Task | Deliverable |
|------|------|-------------|
| 0–1 | Final environment variable check (all secrets set) | `.env.prod` verified |
| 1–3 | Deploy to staging: `docker-compose -f compose.prod.yml up` | Staging live |
| 3–5 | Run smoke tests on staging | Smoke tests pass |
| 5–6 | Deploy to production (zero-downtime with rolling update) | Production live |
| 6–7 | Set up Prometheus metrics collection + Grafana dashboards | Monitoring active |
| 7–8 | Configure alerting (PagerDuty/Slack for critical errors) | Alerts configured |

```yaml
# compose.prod.yml — Production deployment
services:
  api:
    image: datamonks/api:latest
    deploy:
      replicas: 3
      update_config:
        parallelism: 1
        delay: 10s
        failure_action: rollback
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
    environment:
      - DATABASE_URL=${DATABASE_URL}
      - REDIS_URL=${REDIS_URL}
      - ENV=production
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8000/health"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 10s

  celery-worker:
    image: datamonks/api:latest
    command: celery -A app.celery worker -l info -Q webhooks,ai_response,payments,notifications
    deploy:
      replicas: 5

  celery-beat:
    image: datamonks/api:latest
    command: celery -A app.celery beat -l info
    deploy:
      replicas: 1

  nginx:
    image: nginx:alpine
    ports:
      - "80:80"
      - "443:443"
    volumes:
      - ./nginx/nginx.prod.conf:/etc/nginx/nginx.conf
      - ./nginx/ssl:/etc/nginx/ssl
```

**Week 8 Deliverables:**
- [ ] AI settings + personality configuration
- [ ] Knowledge base upload
- [ ] Billing page with M-Pesa payments
- [ ] Redis caching layer
- [ ] Rate limiting per tenant
- [ ] Comprehensive error handling + logging
- [ ] Unit + integration + E2E tests
- [ ] Load test results
- [ ] Security audit
- [ ] Production deployment
- [ ] Monitoring + alerting

---

## Post-MVP Priorities & Expansion Plan

### Month 3: Polish & Scale

| Priority | Feature | Impact | Effort |
|----------|---------|--------|--------|
| 1 | Instagram DM full support (App Review) | High | 1 week |
| 2 | Messenger full support | Medium | 3 days |
| 3 | Push notifications (mobile) | High | 3 days |
| 4 | Advanced analytics (cohorts, retention) | Medium | 1 week |
| 5 | Web chat widget (embed on websites) | High | 1 week |

### Month 4: Growth Features

| Priority | Feature | Impact | Effort |
|----------|---------|--------|--------|
| 1 | Multi-language AI (Swahili, Sheng, French) | High | 1 week |
| 2 | Customer segmentation + targeted campaigns | High | 1 week |
| 3 | Advanced RAG (PDF/CSV upload for knowledge) | Medium | 1 week |
| 4 | Team collaboration (mentions, internal notes) | Medium | 4 days |
| 5 | Zapier/Make.com integration | Medium | 3 days |

### Month 5–6: Enterprise

| Priority | Feature | Impact | Effort |
|----------|---------|--------|--------|
| 1 | White-label (custom branding) | High | 1 week |
| 2 | API access for tenants (webhooks, REST) | High | 1 week |
| 3 | Advanced reporting (SQL queries, exports) | Medium | 1 week |
| 4 | SLA management + priority support | Medium | 4 days |
| 5 | Multi-region deployment (Nairobi, Lagos) | High | 2 weeks |

---

## Risk Mitigation Strategies

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| **Meta App Review rejection** | Medium | High | Submit Week 2; include detailed video walkthrough; have backup messaging strategy |
| **M-Pesa API downtime** | Low | High | Implement queue + retry; offer cash on delivery fallback |
| **Anthropic API rate limits** | Medium | Medium | Implement circuit breaker; cache responses; use Haiku for most tasks |
| **Team member unavailable** | Medium | Medium | Document everything; pair programming; bus factor > 1 |
| **Scope creep** | High | Medium | Strict MVP definition; weekly scope review; defer non-MVP features |
| **Performance issues at scale** | Medium | High | Load test Week 8; horizontal scaling ready; CDN + caching from Day 1 |
| **Security breach** | Low | Critical | RLS from Day 1; security audit Week 8; dependency scanning; secrets management |

---

## Weekly Success Criteria Summary

| Week | Must Have | Nice to Have |
|------|-----------|-------------|
| **1** | Webhook verified, message echo, outbound text + templates | Signature verification, media handling |
| **2** | RLS, tenant resolution, auth, onboarding | RBAC full implementation, team invites |
| **3** | 3-stage AI router, tool calling, conversation memory, Socket.IO inbox | Human handoff, conversation summary |
| **4** | Products CRUD, cart, order workflow, M-Pesa STK Push + callback | Vector search, order analytics |
| **5** | Services, availability, booking workflow, reminders | Waitlist, Google Calendar sync |
| **6** | Branches (PostGIS), nearest search, delivery zones, tickets | Real-time rider tracking, route optimization |
| **7** | Dashboard layout, real-time inbox, orders + bookings UI, analytics charts | Dark mode, mobile app shell |
| **8** | AI settings, billing, rate limiting, tests, production deploy | Sentry, advanced monitoring |

---

> **Next Document:** [04-AI-AGENT-PROMPTS.md](04-AI-AGENT-PROMPTS.md) — High-impact prompts for AI coding agents.
