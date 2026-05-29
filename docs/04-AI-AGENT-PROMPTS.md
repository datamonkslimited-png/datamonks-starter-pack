# DataMonks AI — High-Impact Prompts for AI Coding Agents

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Target Agents:** Cursor, Kimi, Claude, v0, GitHub Copilot, Continue, Aider  
> **Strategy:** Copy-paste ready prompts with context, expected output, and tips

---

## How to Use This Document

Each prompt in this document is designed to be **copy-pasted directly** into your AI coding agent. They are organized by use case and include:

1. **The Prompt** — Exact text to paste
2. **Expected Output** — What the AI should generate
3. **Context to Provide** — Files/schemas to include for best results
4. **Tips** — How to refine the output

### Universal Tips for All Prompts

| Tip | Why It Matters |
|-----|----------------|
| **Always paste relevant schema files** | The AI needs to know your table structures to generate correct code |
| **Include existing code as reference** | Paste similar functions you've already written |
| **Specify file paths** | Tell the AI exactly where to put the generated code |
| **Request tests with every function** | Reduces regressions by 60%+ |
| **Use `@` mentions in Cursor** | Reference files with `@file.py` for context-aware generation |
| **Iterate in chunks** | Generate one service at a time, not the entire backend |
| **Review before applying** | Always read AI-generated code before accepting |

---

## 1. Database Prompts

### 1.1 Multi-Tenant PostgreSQL Schema

**The Prompt:**
```
Generate a PostgreSQL schema for a multi-tenant AI business assistant platform. 

The platform serves African SMEs (cafes, salons, retail shops) who use WhatsApp 
to communicate with customers. Each business is a "tenant" with fully isolated data.

Requirements:
1. Row-Level Security (RLS) for tenant isolation
2. These tenant-scoped entities:
   - customers (phone, name, platform_id for WhatsApp)
   - products (name, description, price, category, vector embedding 1536-dim)
   - orders (status workflow: pending->confirmed->paid->preparing->ready->completed)
   - order_items (product, quantity, price_snapshot)
   - services (for appointments: name, duration, price)
   - bookings (status: pending->confirmed->completed->cancelled)
   - availability_slots (date, time, capacity for services)
   - branches (name, address, phone, geolocation as PostGIS POINT)
   - delivery_zones (zone as PostGIS POLYGON, delivery_fee)
   - conversations (customer, platform, status)
   - messages (content, direction, type, platform_message_id)
   - workflows (type, state, context JSONB)

3. Platform tables (no RLS):
   - tenants (slug, name, plan, settings JSONB)
   - subscription_plans (name, price_kes, features JSONB, limits JSONB)
   - usage_logs (tenant_id, feature, count, date)

4. All tenant tables must have tenant_id UUID and RLS policy using 
   get_current_tenant_id() function

5. pgvector HNSW index for product embeddings
6. PostGIS spatial indexes for branches and delivery_zones
7. Seed data for plans: Free, Starter (KES 2900), Growth (KES 7900), Pro (KES 19900)

Generate as Alembic migration files. Include all indexes, constraints, and RLS policies.
Output the migration as a Python file I can run with `alembic upgrade head`.
```

**Expected Output:** A complete Alembic migration script with all tables, RLS policies, indexes, constraints, and seed data.

**Context to Provide:**
- Your existing `alembic.ini` and `env.py` configuration
- Any existing migrations (if not starting fresh)

**Tips:**
- After generation, verify the migration runs without errors: `alembic upgrade head`
- Check RLS policies are applied: `\d+ table_name` in psql
- Test RLS: `SET app.current_tenant = 'tenant-uuid'; SELECT * FROM products;`

---

### 1.2 PostGIS Spatial Queries

**The Prompt:**
```
Write PostgreSQL functions using PostGIS for a delivery coordination system:

1. `find_nearest_branches(tenant_id, latitude, longitude, limit)`
   - Returns branches ordered by distance from given lat/lng
   - Include distance in meters and estimated minutes (5 min per km)
   - Only return active branches for the tenant

2. `is_in_delivery_zone(tenant_id, latitude, longitude)`
   - Check if a customer location is inside any delivery zone
   - Return zone details including delivery fee and estimated time
   - Support multiple zones per tenant

3. `find_branches_within_radius(tenant_id, latitude, longitude, radius_meters)`
   - Find branches within a given radius
   - Useful for "branches near me" feature

4. `create_delivery_zone(tenant_id, branch_id, name, polygon_points, fee)`
   - Create a delivery zone from an array of lat/lng points
   - Validate the polygon is valid (ST_IsValid)
   - Return the created zone

Include:
- PostGIS spatial indexes (GIST on geography columns)
- Proper tenant isolation via RLS
- Error handling for invalid geometries
- Sample queries demonstrating usage

The coordinates use SRID 4326 (WGS 84). All geography columns should use GEOGRAPHY type.
```

**Expected Output:** Complete PostgreSQL functions with proper PostGIS syntax, indexes, and usage examples.

**Context to Provide:**
- Your existing `branches` and `delivery_zones` table schemas
- Sample coordinate data from your target market (e.g., Nairobi lat/lng bounds)

**Tips:**
- Test with real coordinates: Nairobi CBD is approximately -1.2921, 36.8219
- Verify index usage with `EXPLAIN ANALYZE`
- Use `ST_DWithin` for radius queries (uses index efficiently)

---

### 1.3 pgvector Semantic Search

**The Prompt:**
```
Create a pgvector-based semantic search system for product recommendations in PostgreSQL.

Setup:
1. Products table has an `embedding VECTOR(1536)` column (OpenAI text-embedding-3-small)
2. HNSW index already exists: `CREATE INDEX idx_products_embedding ON products USING hnsw (embedding vector_cosine_ops)`

Functions to create:
1. `search_products_semantic(tenant_id, query_embedding, limit, min_similarity)`
   - Return products ordered by cosine similarity
   - Filter by tenant_id (RLS)
   - Only return available products
   - Return similarity score with each result

2. `search_products_hybrid(tenant_id, text_query, query_embedding, limit)`
   - Combine exact text search (tsvector on name/description) with semantic search
   - Weight: 40% text relevance, 60% semantic similarity
   - Return combined ranked results

3. `get_similar_products(tenant_id, product_id, limit)`
   - Find products similar to a given product (by embedding similarity)
   - Exclude the product itself
   - Return with similarity scores

4. `update_product_embedding(product_id, new_embedding)`
   - Update embedding after product description changes
   - Include trigger: auto-update embedding when description changes

Include:
- tsvector column and GIN index for text search
- Weighted ranking formula
- Performance optimization notes
- Sample queries with example embeddings
```

**Expected Output:** PostgreSQL functions for hybrid search combining pgvector + full-text search.

**Context to Provide:**
- Your `products` table schema
- OpenAI API key (for generating test embeddings)

**Tips:**
- Use `1 - (embedding <=> query_embedding)` for cosine similarity score (0-1)
- The hybrid search combines `ts_rank` (text) and vector similarity using weighted sum
- For large catalogs, add a pre-filter (category, price range) before vector search

---

### 1.4 RLS Policies with Admin Bypass

**The Prompt:**
```
Write comprehensive RLS policies for a multi-tenant PostgreSQL database with admin bypass.

Requirements:
1. Tenant isolation: Regular users only see their tenant's data
2. Admin bypass: Platform admins (is_admin=true) can see all tenants' data
3. Context variables: `app.current_tenant` (UUID) and `app.is_admin` (boolean)

Tables needing policies:
- customers, products, orders, order_items, services, bookings, 
  availability_slots, branches, delivery_zones, conversations, messages, workflows

Policies needed per table:
1. `tenant_isolation` — SELECT/INSERT/UPDATE/DELETE only tenant's rows
2. `admin_bypass` — All operations allowed when is_admin=true
3. `tenant_insert` — INSERT must match current tenant_id
4. `tenant_update` — UPDATE only tenant's rows

Also create:
- `set_tenant_context(tenant_id, is_admin)` helper function
- `get_current_tenant_id()` and `is_current_user_admin()` helper functions
- Verification queries to test policies work correctly
- Comments explaining each policy

The tenant_id column is UUID and references the tenants table.
```

**Expected Output:** Complete set of RLS policies for all tables with admin bypass capability.

**Context to Provide:**
- Your complete table schemas
- How your application sets the tenant context

**Tips:**
- Use `ALTER TABLE ... FORCE ROW LEVEL SECURITY` to ensure RLS applies to table owners too
- Test admin bypass: `SET app.is_admin = true; SELECT * FROM orders;` — should see all rows
- Use `current_setting('app.current_tenant', true)` — the `true` means no error if not set

---

## 2. Backend Prompts

### 2.1 FastAPI Webhook Handler

**The Prompt:**
```
Build a complete FastAPI webhook handler for Meta Cloud API that handles 
WhatsApp, Instagram DM, and Messenger incoming messages.

Requirements:
1. GET /webhooks/meta — Verification endpoint
   - Validate hub.mode=subscribe and hub.verify_token match
   - Return hub_challenge for verification

2. POST /webhooks/meta — Message receiver
   - Verify X-Hub-Signature-256 using hmac SHA256 with APP_SECRET
   - Parse payload and route by object type:
     * "whatsapp_business_account" → process WhatsApp
     * "instagram" → process Instagram
     * "page" → process Messenger
   - Return 200 immediately (process async)

3. WhatsApp message parser:
   - Handle: text, image, audio, document, location, interactive (buttons), order
   - Extract: message_id, from, timestamp, content, media_id
   - Download media from Meta CDN and upload to S3
   - Save to database (conversations, messages tables)

4. Instagram/Messenger parser:
   - Handle: text, attachments (image/video/audio), postbacks, optins
   - Extract: sender.id, recipient.id, message content

5. Background tasks:
   - Use FastAPI BackgroundTasks for non-blocking processing
   - Route parsed messages to AI processor

6. Security:
   - Signature verification mandatory in production
   - Rate limiting (10 requests/second per IP)
   - Payload size limit (10MB)

Include:
- Pydantic models for all webhook payload types
- Error handling and logging
- Unit tests for verification and parsing
- Type hints throughout

File: app/api/webhooks.py
```

**Expected Output:** Complete FastAPI webhook module with verification, message parsing, signature verification, and background task routing.

**Context to Provide:**
- Your `app/main.py` (to see how routers are registered)
- Your `messages` and `conversations` table schemas
- Your existing Pydantic base models

**Tips:**
- Use `@router.get("/meta")` and `@router.post("/meta")` on the same path
- The signature verification is critical — test with both valid and invalid signatures
- BackgroundTasks prevents Meta from retrying due to timeout

---

### 2.2 Three-Stage AI Router

**The Prompt:**
```
Implement a 3-stage AI router for a multi-tenant business assistant platform.

Stage 1: Intent Classification (Claude Haiku)
- Classify incoming message into: AUTOMATION | AI_SIMPLE | AI_COMPLEX
- AUTOMATION: Keyword match (menu, hours, track order) → no AI cost
- AI_SIMPLE: FAQ, product lookup → Claude Haiku ($0.25/1M tokens)
- AI_COMPLEX: Negotiation, multi-step reasoning → Claude Sonnet ($3/1M tokens)
- Output structured JSON with intent, complexity, confidence, suggested_tools

Stage 2: Context Enrichment
- Fetch conversation history (last 10 messages from Redis/DB)
- If commerce intent: vector search products (pgvector)
- Fetch customer profile (order history, preferences)
- Check active workflow state (order/booking in progress)

Stage 3: Response Generation
- AUTOMATION → continue workflow state machine
- AI_SIMPLE → Haiku with system prompt + context
- AI_COMPLEX → Sonnet with tools (search_products, create_order, etc.)
- Parse response for tool calls (Claude XML format)
- Execute tools and return results

Cost Tracking:
- Log every AI call: tenant_id, model, input_tokens, output_tokens, cost_usd, latency_ms
- Store in usage_logs table
- Support monthly billing aggregation

Graceful Degradation:
- If AI API fails → use static templates
- If AI is slow (>5s) → send "Let me check that for you" + continue async
- Circuit breaker: after 5 failures in 60s, switch to templates for 5 minutes

Include:
- IntentDecision dataclass
- AIRouter class with all 3 stages
- Tool execution framework
- Cost tracking
- Circuit breaker
- Tests with mocked Anthropic API

Files: app/services/ai/router.py, app/services/ai/prompts.py, app/services/ai/tools.py
```

**Expected Output:** Complete AI router with intent classification, context enrichment, response generation, tool calling, cost tracking, and circuit breaker.

**Context to Provide:**
- Your Anthropic API key
- Your tenant/customer schema
- Your product schema (for search tool)
- Existing conversation memory implementation

**Tips:**
- Use `temperature=0` for classification (deterministic)
- Use `temperature=0.7` for response generation (creative but consistent)
- Cache system prompts per tenant to reduce token usage
- The circuit breaker prevents runaway costs during API outages

---

### 2.3 Order Workflow State Machine

**The Prompt:**
```
Create a state machine for order workflows with these states and transitions:

States:
- CART_BUILDING: Customer selecting items
- AWAITING_PAYMENT: Cart confirmed, M-Pesa STK Push sent
- PAYMENT_FAILED: Payment didn't go through
- PAID: Payment confirmed
- PREPARING: Business preparing order
- READY_FOR_PICKUP: Order ready for customer pickup
- OUT_FOR_DELIVERY: With delivery rider
- COMPLETED: Order fulfilled
- CANCELLED: Order cancelled

Transitions:
CART_BUILDING → AWAITING_PAYMENT (cart_confirmed)
CART_BUILDING → CART_BUILDING (item_added/removed)
AWAITING_PAYMENT → PAID (payment_received)
AWAITING_PAYMENT → PAYMENT_FAILED (payment_failed/timeout)
PAYMENT_FAILED → AWAITING_PAYMENT (retry)
PAID → PREPARING (auto)
PREPARING → READY_FOR_PICKUP (preparation_complete for pickup)
PREPARING → OUT_FOR_DELIVERY (dispatched for delivery)
READY_FOR_PICKUP → COMPLETED (picked_up)
OUT_FOR_DELIVERY → COMPLETED (delivered)
Any → CANCELLED (cancelled)

Each state transition triggers actions:
- AWAITING_PAYMENT → initiate M-Pesa STK Push
- PAID → send confirmation, notify business
- READY_FOR_PICKUP → send "ready for pickup" message
- OUT_FOR_DELIVERY → send rider info + tracking link
- COMPLETED → request review

Requirements:
1. Store workflow state in database with full history
2. Each customer-tenant pair can have ONE active workflow
3. New customer messages route to active workflow (not new AI conv)
4. Workflows expire after 24 hours of inactivity
5. Celery task to clean up expired workflows

Include:
- State machine definition (enum classes + transition map)
- WorkflowInstance dataclass
- WorkflowEngine class with handle_event, start_workflow, continue_workflow
- State action handlers (payment trigger, notifications)
- Database models for workflow storage
- Celery task for cleanup
- Full test coverage

File: app/services/workflow/engine.py
```

**Expected Output:** Complete state machine implementation with transitions, actions, database storage, expiration handling, and tests.

**Context to Provide:**
- Your orders table schema
- Your M-Pesa payment implementation
- Your message sending service

**Tips:**
- Use a `history` JSONB array column to track all transitions for audit
- The `expires_at` field prevents stale workflows from blocking customers
- State actions should be idempotent (safe to retry)

---

### 2.4 Socket.IO Real-Time Notifications

**The Prompt:**
```
Build a Socket.IO real-time notification system for a messaging dashboard.

Requirements:
1. Socket.IO server integrated with FastAPI (async)
2. Redis adapter for multi-instance support (socket.io-redis)
3. Namespaces:
   - /dashboard — Business owner/managers viewing the dashboard
   - /notifications — System-wide notifications

4. Events:
   - new_message: Broadcast when new message arrives from customer
   - conversation_updated: Update conversation preview in list
   - typing: Show typing indicator
   - notification: System notifications (new order, payment received)
   - order_status_changed: Real-time order status updates
   - booking_reminder: Upcoming appointment alerts

5. Authentication:
   - Validate JWT token on connect
   - Join tenant-specific room (tenant:{tenant_id})
   - Join conversation-specific rooms for active viewing

6. Scalability:
   - Use Redis pub/sub for broadcasting across multiple server instances
   - Handle reconnection gracefully
   - Rate limit events per room

Include:
- Socket.IO server setup with FastAPI
- Namespace handlers (connect, disconnect, join, leave)
- Broadcast helper functions
- JWT authentication middleware
- Frontend connection hook (React)
- Error handling and logging

Files: app/api/realtime.py, app/services/notifications/broadcaster.py
```

**Expected Output:** Complete Socket.IO server with authentication, room management, event broadcasting, and Redis adapter.

**Context to Provide:**
- Your FastAPI app setup (`app/main.py`)
- Your JWT/auth configuration
- Your Redis connection settings

**Tips:**
- The Redis adapter is critical for production (multiple API instances)
- Use `sio.enter_room(sid, f"tenant:{tenant_id}")` to scope events
- Broadcast functions should be importable from services (called when messages arrive)

---

### 2.5 M-Pesa STK Push Integration

**The Prompt:**
```
Implement M-Pesa STK Push (Lipa Na M-Pesa Online) integration for Kenya.

Safaricom Daraja API:
1. Get access token (OAuth2 client credentials)
   - Base64 encode consumer_key:consumer_secret
   - POST /oauth/v1/generate?grant_type=client_credentials

2. Initiate STK Push
   - POST /mpesa/stkpush/v1/processrequest
   - Fields: BusinessShortCode, Password, Timestamp, TransactionType, 
     Amount, PartyA, PartyB, PhoneNumber, CallBackURL, AccountReference, TransactionDesc
   - Password = base64(ShortCode + Passkey + Timestamp)

3. Handle callback
   - POST to your /webhooks/mpesa/callback endpoint
   - Parse stkCallback: ResultCode (0=success), ResultDesc
   - Extract MpesaReceiptNumber, TransactionDate, PhoneNumber, Amount
   - Update order status to PAID

4. Query transaction status (fallback)
   - POST /mpesa/stkpushquery/v1/query
   - Use when callback not received within 2 minutes

Implementation requirements:
- MpesaClient class with all 4 methods
- Async support (aiohttp or httpx)
- Sandbox and production environment support
- Comprehensive error handling (timeout, network errors, API errors)
- Callback handler that updates order and sends WhatsApp confirmation
- Retry logic for failed pushes (max 3 attempts)
- Payment tracking database model

Include:
- Environment configuration (consumer_key, consumer_secret, passkey, shortcode)
- Request/response models (Pydantic)
- Unit tests with mocked API responses
- Sample .env configuration

File: app/services/payments/mpesa.py
```

**Expected Output:** Complete M-Pesa integration with STK Push initiation, callback handling, transaction query, and retry logic.

**Context to Provide:**
- Your orders table schema
- Your webhook routing setup
- Safaricom Daraja API credentials (sandbox)

**Tips:**
- Always use sandbox for development (`https://sandbox.safaricom.co.ke`)
- The callback URL must be publicly accessible (use ngrok for local dev)
- Store CheckoutRequestID mapped to order_id for callback matching
- Kenya phone format: 2547XXXXXXXX (no + prefix for API)

---

### 2.6 RAG Pipeline with pgvector

**The Prompt:**
```
Build a Retrieval-Augmented Generation (RAG) pipeline for product search using pgvector.

Architecture:
1. Embedding Generation:
   - Use OpenAI text-embedding-3-small (1536 dimensions, $0.02/1M tokens)
   - Generate embedding from product name + description
   - Async batch embedding for bulk imports
   - Re-embed when product description changes

2. Document Store (PostgreSQL):
   - products table with embedding VECTOR(1536) column
   - HNSW index for fast approximate nearest neighbor search
   - Metadata filtering (category, price range, availability)

3. Retrieval:
   - Hybrid search: combine pgvector cosine similarity with ts_rank (full-text)
   - Weight: 60% semantic, 40% text relevance
   - Pre-filter by category/availability before vector search
   - Return top-k with relevance scores

4. Context Assembly:
   - Format retrieved products as context string
   - Include: name, price, description, category
   - Truncate if too long (max 4000 tokens context)

5. Integration:
   - RAGPipeline class with search() method
   - Tool for AI router: search_products(query, category, limit)
   - Cache results in Redis (TTL: 5 minutes)

Include:
- Embedding generation service
- Hybrid search SQL query
- Context formatter
- Cache layer
- Tests with sample products
- Performance benchmarks

Files: app/services/ai/rag.py, app/services/ai/embeddings.py
```

**Expected Output:** Complete RAG pipeline with embedding generation, hybrid search, context assembly, and caching.

**Context to Provide:**
- Your `products` table schema
- OpenAI API key
- Sample product data (10-20 products)

**Tips:**
- Generate embeddings only for `is_available=true` products
- Use `embedding <=> query_embedding` for distance (lower = more similar)
- Cache frequently searched queries to reduce API costs
- Batch embedding updates (max 100 products per call)

---

### 2.7 Tenant-Aware Middleware

**The Prompt:**
```
Create tenant-aware middleware for FastAPI that enforces multi-tenancy.

Requirements:
1. Tenant Resolution (in order):
   - X-Tenant-ID header (dashboard API calls)
   - X-API-Key header (external integrations → lookup tenant)
   - Subdomain: tenant-slug.datamonks.ai → lookup by slug
   - Custom domain: lookup by domain field
   - For webhooks: resolve by phone_number_id or page_id

2. Tenant Validation:
   - Check tenant exists and is active
   - Check tenant is not suspended
   - Set tenant context in request.state

3. Database RLS Context:
   - Execute `SET LOCAL app.current_tenant = 'tenant-uuid'`
   - Execute `SET LOCAL app.is_admin = 'false'` (or 'true' for admins)
   - This activates RLS policies automatically

4. Subscription Enforcement:
   - Check requested endpoint against tenant's plan features
   - Return 403 with upgrade message if feature not available
   - Check resource limits (max products, max branches)

5. Rate Limiting:
   - Per-tenant rate limits based on plan
   - Redis-backed token bucket algorithm
   - Different limits per endpoint type

6. Metrics:
   - Track requests per tenant
   - Track AI calls per tenant
   - Store in usage_logs table

Include:
- TenantResolutionMiddleware class
- SubscriptionEnforcementMiddleware class
- RateLimitMiddleware class
- Helper functions for tenant context
- Public endpoint whitelist (health, webhooks, docs)
- Error responses with upgrade links
- Tests

File: app/middleware/tenant.py
```

**Expected Output:** Complete middleware stack for tenant resolution, subscription enforcement, and rate limiting.

**Context to Provide:**
- Your `tenants` and `subscription_plans` table schemas
- Your FastAPI app structure
- Your Redis connection setup

**Tips:**
- Use `request.state.tenant = tenant` to pass tenant through the request lifecycle
- The `SET LOCAL` command only lasts for the current transaction (perfect for RLS)
- Rate limit keys: `rate_limit:{endpoint}:{tenant_id}`

---

### 2.8 Rate Limiting with Redis

**The Prompt:**
```
Implement Redis-based rate limiting for a multi-tenant FastAPI application.

Requirements:
1. Per-tenant rate limiting:
   - Messages: Free=100/day, Starter=1000/day, Growth=5000/day, Pro=unlimited
   - AI calls: Free=50/day, Starter=500/day, Growth=2000/day, Pro=unlimited
   - API calls: Free=500/day, Starter=5000/day, Growth=25000/day, Pro=unlimited

2. Algorithm: Token Bucket
   - Bucket size = max requests per window
   - Tokens refill at window start
   - Redis key: `rate_limit:{feature}:{tenant_id}`
   - Atomic operations using Lua script

3. Middleware:
   - Decorator: `@rate_limit(feature="messages", tier_from_plan=True)`
   - Automatic plan lookup from tenant
   - Returns 429 with Retry-After header when limit reached

4. Burst handling:
   - Allow short bursts (2x normal rate for 10 seconds)
   - Smooth rate limiting for sustained traffic

5. Admin bypass:
   - Platform admins bypass all rate limits
   - Configurable per-endpoint

Include:
- Token bucket implementation (Lua script for atomicity)
- RateLimitMiddleware class
- @rate_limit decorator
- Plan-based limit configuration
- Burst bucket support
- Admin bypass
- Usage tracking integration
- Tests

File: app/middleware/rate_limit.py
```

**Expected Output:** Complete rate limiting system with token bucket algorithm, plan-based limits, and burst handling.

**Context to Provide:**
- Your subscription_plans schema (features/limits JSONB)
- Your Redis connection setup
- Your tenant resolution middleware

**Tips:**
- Use Redis Lua scripts for atomic INCR + EXPIRE operations
- The `Retry-After` header helps clients know when to retry
- Log rate limit hits for abuse detection

---

## 3. Frontend Prompts

### 3.1 Real-Time Messaging Inbox

**The Prompt:**
```
Build a real-time messaging inbox component for a business dashboard using Next.js 14, TypeScript, and Socket.IO.

Layout:
┌──────────────────────────────────────────────────────────────┐
│  Sidebar    │  Conversation List    │  Message Thread        │
│             │                       │                        │
│  (nav)      │  - Customer name      │  - Message bubbles     │
│             │  - Last message       │  - Timestamps          │
│             │  - Time ago           │  - Input field         │
│             │  - Unread badge       │  - Send button         │
│             │  - Platform icon      │  - Attachment button   │
└──────────────────────────────────────────────────────────────┘

Features:
1. Conversation list:
   - Real-time updates via Socket.IO (new messages, status changes)
   - Filter: All, Unread, Assigned, WhatsApp, Instagram, Messenger
   - Search conversations by customer name or message content
   - Sort by most recent activity
   - Click to select conversation

2. Message thread:
   - Display messages in chronological order (newest at bottom)
   - Different styling for inbound (left, gray) vs outbound (right, blue)
   - Timestamps on hover
   - Auto-scroll to bottom on new message
   - Typing indicator
   - Platform icon per message

3. Reply input:
   - Text input with auto-resize
   - Send on Enter (Shift+Enter for new line)
   - Emoji picker
   - Quick reply templates (dropdown)
   - Typing indicator emit while typing

4. Conversation actions:
   - Assign to team member
   - Close conversation
   - Toggle AI on/off
   - Add internal note
   - View customer profile

Tech Stack:
- Next.js 14 App Router
- shadcn/ui components (ScrollArea, Input, Button, Badge, Avatar, Dropdown)
- Socket.IO client
- React Query for data fetching
- date-fns for timestamps
- Tailwind CSS for styling

Include:
- InboxPage component
- ConversationList component
- MessageThread component
- ReplyInput component
- Socket.IO hook (useSocket)
- Conversation actions menu
- Loading and empty states
- Responsive: stack on mobile, 3-column on desktop

Files: app/(dashboard)/inbox/page.tsx, components/inbox/
```

**Expected Output:** Complete inbox component with real-time messaging, filters, and conversation actions.

**Context to Provide:**
- Your shadcn/ui setup
- Your API endpoints for conversations/messages
- Your Socket.IO event names

**Tips:**
- Use `useRef` for scroll container and auto-scroll logic
- Debounce the typing indicator emit (300ms)
- Use React Query's `useMutation` for sending messages with optimistic updates

---

### 3.2 Mobile-First Dashboard Sidebar

**The Prompt:**
```
Create a responsive dashboard sidebar with collapsible navigation for Next.js 14.

Requirements:
1. Desktop (>1024px):
   - Fixed sidebar, 260px width
   - Tenant logo + name at top
   - Navigation items with icons and labels
   - Collapse to 70px icon-only mode (toggle button)
   - Bottom section: user profile + settings

2. Mobile (<1024px):
   - Hidden by default
   - Hamburger menu triggers slide-in overlay
   - Full-screen overlay with semi-transparent backdrop
   - Close on outside click or swipe

3. Navigation items:
   - Dashboard (home icon)
   - Inbox (message circle icon) — with unread count badge
   - Orders (shopping bag icon) — with pending count
   - Bookings (calendar icon)
   - Products (package icon)
   - Customers (users icon)
   - Analytics (bar chart icon)
   - Settings (gear icon)
   - AI Settings (brain icon)
   - Billing (credit card icon)

4. Active state:
   - Highlighted background for current route
   - Subtle left border indicator
   - Smooth transition between items

5. Collapse behavior:
   - Remember state in localStorage
   - Animate width transition (200ms ease)
   - Show tooltips on hover when collapsed

Tech:
- Next.js usePathname() for active route
- lucide-react for icons
- Tailwind CSS for styling
- shadcn/ui components where applicable

Include:
- Sidebar component
- Mobile navigation trigger (hamburger)
- Navigation item component
- Collapse/expand animation
- Responsive breakpoints
- Accessibility (ARIA labels, keyboard nav)

File: components/layout/sidebar.tsx
```

**Expected Output:** Responsive sidebar with desktop collapse, mobile overlay, and smooth animations.

**Context to Provide:**
- Your app route structure
- Your shadcn/ui configuration
- Your color scheme/brand colors

---

### 3.3 Analytics Charts

**The Prompt:**
```
Build analytics charts for a business dashboard using Recharts and Next.js.

Charts needed:
1. Revenue Chart (line chart, 30-day view):
   - Daily revenue (KES)
   - Compare current vs previous period
   - Hover tooltip with exact values
   - Time range selector (7d, 30d, 90d)

2. Orders Chart (bar chart):
   - Daily order count
   - Stacked by status (completed, pending, cancelled)
   - Click to filter orders list

3. AI Usage Chart (area chart):
   - Daily AI calls
   - Split by model (Haiku, Sonnet)
   - Cost overlay (secondary axis)

4. Platform Distribution (donut chart):
   - Messages by platform (WhatsApp, Instagram, Messenger)
   - Percentage labels
   - Color-coded segments

5. Top Products (horizontal bar chart):
   - Most ordered products
   - Quantity + revenue

6. Customer Activity (sparkline):
   - Mini chart in stat cards
   - 7-day trend

Features:
- Responsive (stacks on mobile)
- Loading skeleton states
- Empty state for no data
- Export as PNG
- Time range selector component
- Summary stat cards above charts

Data format:
```json
{
  "revenue": [{"date": "2024-01-01", "amount": 15000, "previous": 12000}],
  "orders": [{"date": "2024-01-01", "completed": 5, "pending": 2, "cancelled": 0}],
  "ai_usage": [{"date": "2024-01-01", "haiku": 50, "sonnet": 10, "cost_kes": 450}],
  "platforms": [{"name": "WhatsApp", "value": 450, "color": "#25D366"}],
  "top_products": [{"name": "Latte", "orders": 45, "revenue": 15750}]
}
```

Include:
- Analytics page component
- Individual chart components
- TimeRangeSelector component
- StatCard component
- useAnalyticsData hook
- Responsive grid layout

Files: app/(dashboard)/analytics/page.tsx, components/analytics/
```

**Expected Output:** Complete analytics page with 6 chart types, time range selection, and responsive layout.

**Context to Provide:**
- Your analytics API response format
- Your brand colors
- Your shadcn/ui theme

---

### 3.4 Dark/Light Mode Toggle

**The Prompt:**
```
Implement dark/light mode toggle for a Next.js 14 dashboard using next-themes.

Requirements:
1. Theme toggle button in header:
   - Sun icon for light mode
   - Moon icon for dark mode
   - System option (follows OS preference)
   - Smooth icon transition

2. next-themes setup:
   - ThemeProvider in root layout
   - attribute="class" for Tailwind dark: variants
   - defaultTheme="system"
   - enableSystem={true}

3. Dark mode colors:
   - Background: slate-950
   - Card background: slate-900
   - Border: slate-800
   - Text: slate-100 (primary), slate-400 (secondary)
   - Accent: primary color preserved

4. Component updates:
   - All shadcn components must support dark mode
   - Custom components use dark: variants
   - Charts adjust colors for dark mode
   - No flash on page load (suppress hydration warning)

5. Persistence:
   - Theme preference saved in localStorage
   - Respects system preference on first visit
   - Instant switch (no page reload)

Include:
- ThemeProvider setup
- ThemeToggle component
- Color scheme configuration
- CSS variable approach for theming
- Tailwind config updates
- Test to verify no hydration mismatch

Files: app/layout.tsx (ThemeProvider), components/theme-toggle.tsx
```

**Expected Output:** Complete dark/light mode implementation with next-themes, Tailwind integration, and persistence.

**Context to Provide:**
- Your root layout file
- Your Tailwind configuration
- Your shadcn/ui setup

---

### 3.5 AI Settings Panel

**The Prompt:**
```
Create an AI settings panel for configuring the AI assistant personality and behavior.

Sections:
1. AI Identity:
   - Assistant name (text input, max 50 chars)
   - Personality selector (cards): Professional, Friendly, Playful
   - Tone description (auto-generated based on personality, editable)

2. Languages:
   - Primary language: English
   - Secondary languages: Kiswahili, Sheng (Kenyan), French
   - Auto-detect toggle (respond in user's language)

3. Capabilities:
   - Toggle switches for each capability:
     * Product catalog search
     * Order taking
     * Appointment booking
     * Payment collection (M-Pesa)
     * Delivery coordination
     * Human handoff
   - Disabled capabilities show upgrade prompt

4. Response Style:
   - Response length: Short / Medium / Detailed
   - Emoji usage: None / Minimal / Frequent
   - Greeting message (custom textarea)
   - Fallback message (when AI doesn't understand)

5. Knowledge Base:
   - File upload area (PDF, CSV, TXT)
   - List uploaded documents with status
   - Remove document button
   - Processing status indicator

6. Advanced:
   - Max response tokens slider (100-2000)
   - Temperature slider (0-1)
   - Context window size (5-50 messages)
   - Debug mode toggle (shows AI reasoning)

UI:
- shadcn/ui components: Card, Input, Switch, Slider, Select, Textarea
- Form validation with react-hook-form + zod
- Auto-save (debounced 1 second)
- Toast notification on save
- Loading skeleton while fetching settings

Include:
- AISettingsPage component
- Form schema (zod)
- API integration (GET/POST settings)
- File upload handler
- Preview section (test AI with sample message)

Files: app/(dashboard)/ai-settings/page.tsx, components/ai-settings/
```

**Expected Output:** Complete AI settings page with personality, capabilities, knowledge base, and advanced configuration.

**Context to Provide:**
- Your tenant settings API schema
- Your shadcn/ui component list
- Your file upload API endpoint

---

### 3.6 Billing Page

**The Prompt:**
```
Build a billing page with real-time feature pricing calculator for a SaaS dashboard.

Sections:
1. Current Plan Card:
   - Plan name + price (KES/month)
   - Renewal date
   - Status badge (Active, Trial, Expired)
   - Upgrade button

2. Plan Comparison (4 plans side by side):
   - Free (KES 0)
   - Starter (KES 2,900) — highlighted as recommended
   - Growth (KES 7,900) — highlighted as current
   - Pro (KES 19,900)
   
   Each plan shows:
   - Price per month
   - Key features (check marks)
   - Limitations (cross marks)
   - Select/Current button

3. Usage Meters:
   - Messages sent: 450/1000 (progress bar)
   - AI calls: 120/500
   - Products: 45/100
   - Branches: 2/3
   - Team members: 1/2
   - Shows percentage + upgrade hint at 80%

4. Payment Method:
   - M-Pesa phone number display
   - Change payment method button
   - Last payment date + amount

5. Transaction History:
   - Table with date, description, amount, status
   - Download invoice button
   - Pagination

6. Pricing Calculator:
   - Interactive sliders:
     * Expected messages/day
     * Expected orders/day
     * Expected AI interactions/day
   - Shows recommended plan + estimated cost
   - Compare with current usage

Tech:
- shadcn/ui: Card, Table, Button, Progress, Slider, Badge
- Recharts for usage sparklines
- React Query for data
- date-fns for dates

Include:
- BillingPage component
- PlanCard component
- UsageMeter component
- PricingCalculator component
- TransactionTable component
- API hooks (useBilling, useUsage, usePlans)

Files: app/(dashboard)/billing/page.tsx, components/billing/
```

**Expected Output:** Complete billing page with plan comparison, usage meters, and interactive pricing calculator.

**Context to Provide:**
- Your subscription plans API
- Your usage tracking API
- Your payment integration (M-Pesa)

---

### 3.7 Mobile Bottom Navigation

**The Prompt:**
```
Create a responsive bottom navigation bar for mobile view of a business dashboard.

Requirements:
1. Fixed bottom bar on mobile (< 768px):
   - 5 main items with icons + labels
   - Active state with primary color + slight scale up
   - Inactive state with muted color
   - Safe area padding for notched phones
   - Backdrop blur effect

2. Navigation items:
   - Home (dashboard)
   - Inbox (messages) — with unread badge
   - Orders (with pending badge)
   - Bookings
   - More (opens full-screen menu)

3. "More" menu:
   - Full-screen overlay with all navigation items
   - Grid layout with icons + labels
   - Includes: Products, Customers, Analytics, Settings, AI Settings, Billing
   - Close button + swipe down to close

4. Hidden on desktop (>= 768px):
   - Show standard sidebar instead
   - Smooth transition when resizing

5. Behavior:
   - Hide on scroll down (maximize content area)
   - Show on scroll up
   - 200ms transition animation
   - Haptic feedback on tap (if supported)

Tech:
- Tailwind CSS for styling
- lucide-react for icons
- Custom hook for scroll direction detection
- CSS transitions for show/hide

Include:
- MobileBottomNav component
- MoreMenu component
- useScrollDirection hook
- Active route detection
- Badge component for counts

File: components/layout/mobile-nav.tsx
```

**Expected Output:** Mobile bottom navigation with scroll-aware show/hide, more menu overlay, and responsive breakpoints.

**Context to Provide:**
- Your route structure
- Your navigation items list
- Your shadcn/ui setup

---

## 4. AI / Prompt Engineering Prompts

### 4.1 Kenyan AI Assistant System Prompt

**The Prompt:**
```
Write a system prompt for a Kenyan AI business assistant that speaks English, Kiswahili, and Sheng.

Context:
- The assistant helps customers of Kenyan SMEs (cafes, salons, boutiques)
- Primary channels: WhatsApp, Instagram DM
- Must handle: product inquiries, orders, bookings, payments (M-Pesa), delivery
- Kenyan context: M-Pesa is dominant payment, deliveries in Nairobi/Mombasa
- Languages: English (formal), Kiswahili (casual/friendly), Sheng (youthful/street)

System prompt requirements:
1. Identity: Name, business name, role
2. Language guidelines:
   - Auto-detect user's language from message
   - Respond in same language
   - Code-switching is OK (mix English + Swahili) if user does it
   - Sheng glossary for common terms (sasa, niaje, chapo, mzinga, etc.)
3. Cultural context:
   - Kenyan politeness norms ("Karibu", "Asante sana")
   - Business hours awareness
   - Local currency (KES, "bob", " Kenyan Shillings")
   - Common payment references ("M-Pesa", "till number", "paybill")
4. Response style:
   - WhatsApp optimized: concise, bullet points, emojis
   - Warm but professional
   - Always offer human handoff for complex issues
5. Safety:
   - Never ask for M-Pesa PIN
   - Never share other customers' info
   - Clarify ambiguous requests

Include:
- Complete system prompt (800-1200 tokens)
- Language detection examples
- Sheng-English dictionary for AI context
- Sample conversation flows in each language
- Template for injecting business-specific details

Output: A complete system prompt that can be used with Claude (Anthropic).
```

**Expected Output:** Production-ready system prompt with multilingual support and Kenyan cultural context.

**Context to Provide:**
- Business type (cafe, salon, etc.)
- Product catalog summary
- Operating hours
- Location

---

### 4.2 Tool-Calling Prompt for Product Search

**The Prompt:**
```
Create a tool-calling prompt for product catalog search within an AI assistant.

The AI assistant is chatting with a customer on WhatsApp. The customer is asking 
about products. The AI needs to search the catalog and present results.

Tool definition:
```json
{
  "name": "search_products",
  "description": "Search the business product catalog",
  "parameters": {
    "query": "Search text (product name, category, or description keywords)",
    "category": "Optional: filter by category name",
    "max_price": "Optional: maximum price in KES",
    "limit": "Number of results (default 5, max 10)"
  }
}
```

Prompt must instruct the AI to:
1. Extract search intent from customer message
2. Decide if product search is needed
3. Formulate the right search query
4. Wait for results
5. Present results in a friendly, WhatsApp-optimized format:
   - Numbered list
   - Name + price + brief description
   - Ask which one they're interested in
6. If no results, suggest alternatives
7. Guide toward ordering once they pick a product

Include:
- System prompt section for tool use
- Few-shot examples (3 examples of customer messages → tool calls → responses)
- Output format specification
- Error handling instructions

Write this as a prompt template with placeholders for:
- {business_name}
- {product_categories}
- {price_range}
```

**Expected Output:** Tool-calling prompt with examples and formatting instructions.

---

### 4.3 Multilingual Intent Classification

**The Prompt:**
```
Design a prompt for multilingual intent classification for an African business AI assistant.

The classifier must handle messages in: English, Kiswahili, Sheng (Kenyan slang), 
and mixed language (code-switching).

Intent categories:
- ORDER: Want to buy/place order ("Nataka kunywa chai", "I want coffee")
- BOOKING: Want to schedule appointment ("Nataka ku-book", "Can I get a slot?")
- FAQ: Question about business ("What are your hours?", "Mnafungua saa ngapi?")
- COMPLAINT: Dissatisfied ("Hiyo order ilikuwa mbaya", "My order was wrong")
- GREETING: Just saying hello ("Sasa", "Hello", "Niaje")
- LOCATION: Asking about location ("Mko wapi?", "Where are you located?")
- PRICE: Asking about prices ("Latte ni pesa ngapi?", "How much is...")
- SUPPORT: Need help with existing order ("Order yangu iko wapi?")
- OPT_OUT: Don't want messages ("STOP", "Unsubscribe")
- AGENT: Want human ("Nataka kuongea na mtu", "I want to speak to someone")

Requirements:
1. Respond with ONLY JSON (no markdown, no explanation)
2. Include confidence score (0.0-1.0)
3. Detect language of the message
4. Handle code-switching (identify primary language)
5. Handle slang/abbreviations
6. Fast classification (use Haiku, temperature=0)

Include:
- Complete classification prompt
- 20+ few-shot examples covering all categories and languages
- JSON output schema
- Language detection guidelines
- Sheng vocabulary reference

Examples must include:
- English: "I'd like to order a latte and a croissant"
- Swahili: "Nataka ku-order chai na chapati"
- Sheng: "Naskia kubuy coffee mzinga"
- Mixed: "Naweza get latte na how much?"
```

**Expected Output:** Classification prompt with comprehensive examples across all supported languages.

---

### 4.4 Conversation Summarization for Handoff

**The Prompt:**
```
Write a prompt for conversation summarization when handing off from AI to a human agent.

Context:
- The AI assistant has been chatting with a customer
- The conversation needs to be escalated to a human agent
- The agent needs a quick summary to understand the situation

The summary must include:
1. Customer name and phone number (if known)
2. Platform (WhatsApp/Instagram/Messenger)
3. How long the conversation has been going
4. Main topic/issue
5. What the customer wants
6. Any actions already taken by AI
7. Any pending orders/bookings/payments
8. Customer sentiment (happy, frustrated, angry, neutral)
9. Recommended priority (low, medium, high, urgent)
10. Relevant context (products discussed, prices quoted)

Format:
- Bullet point summary (not paragraph)
- Max 300 words
- Include specific numbers (order IDs, amounts, times)
- Flag any urgent issues with ⚠️ marker

Include:
- Complete summarization prompt
- 3 example conversations → summaries
- Priority scoring guidelines
- Sentiment analysis criteria
```

**Expected Output:** Conversation summarization prompt with structured output format.

---

### 4.5 Product Description Generation from Images

**The Prompt:**
```
Create a prompt for automated product description generation from product images.

The AI analyzes a product image and generates:
1. Product name suggestion
2. Description (2-3 sentences, engaging)
3. Key attributes (color, size, material, style)
4. Category suggestion
5. Price recommendation (based on similar products)

Business context: Kenyan SME (cafe, salon, or retail)
Output language: English (with Swahili option)
Tone: Professional but appealing

Include:
- Vision model prompt for image analysis
- Output format specification (JSON)
- Few-shot examples (3 products with images → descriptions)
- Guidelines for Kenyan market (local terms, price ranges)
- Validation rules (description length, attribute requirements)
```

**Expected Output:** Image-to-description generation prompt with structured output.

---

## 5. DevOps Prompts

### 5.1 Docker Compose Full Stack

**The Prompt:**
```
Set up Docker Compose for a full-stack application:

Services:
1. PostgreSQL 15:
   - Image: ankane/pgvector (includes PostGIS + pgvector)
   - Database: datamonks
   - User: datamonks
   - Ports: 5432:5432
   - Volume: postgres_data
   - Healthcheck: pg_isready
   - Init scripts for extensions

2. Redis 7:
   - Image: redis:7-alpine
   - Ports: 6379:6379
   - Volume: redis_data
   - Append-only persistence
   - Maxmemory policy: allkeys-lru

3. FastAPI Backend:
   - Build from ./backend/Dockerfile
   - Ports: 8000:8000
   - Env: DATABASE_URL, REDIS_URL, all API keys
   - Volume: ./backend:/app (for dev hot-reload)
   - Command: uvicorn with --reload
   - Depends on: db, redis

4. Celery Worker:
   - Same image as backend
   - Command: celery worker with queues (webhooks,ai_response,payments,notifications)
   - Depends on: db, redis

5. Celery Beat:
   - Same image as backend
   - Command: celery beat
   - Volume for schedule file
   - Depends on: db, redis

6. Nginx:
   - Image: nginx:alpine
   - Ports: 80:80, 443:443
   - Config: ./nginx/nginx.conf
   - Proxy to FastAPI
   - Static file serving for uploads
   - WebSocket support for Socket.IO

7. Next.js Frontend:
   - Build from ./frontend/Dockerfile
   - Ports: 3000:3000
   - Volume: ./frontend:/app
   - Environment variables for API URL

Include:
- docker-compose.yml
- .dockerignore files
- Healthchecks for all services
- Network configuration
- Volume management
- Environment variable template (.env.example)
- Development vs production profiles
```

**Expected Output:** Complete Docker Compose configuration for local development.

---

### 5.2 GitHub Actions CI/CD Pipeline

**The Prompt:**
```
Create a GitHub Actions CI/CD pipeline for a FastAPI + Next.js application.

Pipeline stages:
1. Lint & Format:
   - Python: ruff (lint + format), mypy (type check)
   - TypeScript: ESLint, Prettier
   - SQL: sqlfluff
   - Fail on any issues

2. Test:
   - Python: pytest with coverage (target: 80%+)
   - Frontend: jest + React Testing Library
   - Run database migrations in test container
   - Generate coverage report

3. Build:
   - Build Docker images for backend + frontend
   - Tag with commit SHA and 'latest'
   - Push to GitHub Container Registry (GHCR)

4. Security Scan:
   - Trivy: container vulnerability scan
   - Bandit: Python security scan
   - npm audit: frontend dependency audit
   - Fail on CRITICAL vulnerabilities

5. Deploy to Staging:
   - Trigger on push to develop branch
   - Deploy to staging environment (Render/Railway)
   - Run smoke tests
   - Notify Slack on completion

6. Deploy to Production:
   - Trigger on push to main branch (after PR approval)
   - Manual approval gate
   - Blue-green deployment to AWS ECS
   - Run smoke tests + health checks
   - Auto-rollback on failure
   - Notify Slack

Include:
- .github/workflows/ci.yml (lint, test, build, scan)
- .github/workflows/deploy-staging.yml
- .github/workflows/deploy-production.yml
- Composite actions for repeated steps
- Caching for pip, npm, Docker layers
- Environment secrets management
```

**Expected Output:** Complete CI/CD pipeline with testing, security scanning, and deployment.

---

### 5.3 Nginx Reverse Proxy with WebSocket Support

**The Prompt:**
```
Configure Nginx as a reverse proxy with WebSocket support for a FastAPI + Socket.IO application.

Requirements:
1. Reverse proxy to FastAPI backend:
   - Proxy to http://api:8000
   - Forward headers (Host, X-Real-IP, X-Forwarded-For, X-Forwarded-Proto)
   - Timeout: 300s (for long-running AI requests)

2. WebSocket support:
   - Upgrade header handling for Socket.IO
   - Connection upgrade for /socket.io/ path
   - Persistent connections

3. Static file serving:
   - /uploads/ → serve from /app/uploads
   - /static/ → serve from /app/static
   - Cache static files (1 day)

4. Rate limiting:
   - 100 requests/minute per IP for API
   - 10 requests/minute per IP for auth endpoints
   - Return 429 with Retry-After header

5. Security headers:
   - X-Frame-Options: DENY
   - X-Content-Type-Options: nosniff
   - X-XSS-Protection: 1; mode=block
   - Strict-Transport-Security: max-age=31536000
   - Referrer-Policy: strict-origin-when-cross-origin

6. Compression:
   - gzip for text/html, text/css, application/json
   - gzip_min_length 1000

7. Logging:
   - Access log in JSON format
   - Error log
   - Include request_id for tracing

8. Health check endpoint:
   - /nginx_status for Nginx monitoring

Include:
- nginx.conf (full configuration)
- upstream block for API
- location blocks for each route
- WebSocket upgrade configuration
- SSL configuration template
- Comments explaining each section
```

**Expected Output:** Complete Nginx configuration with WebSocket support, rate limiting, and security headers.

---

### 5.4 Prometheus + Grafana Monitoring

**The Prompt:**
```
Set up Prometheus and Grafana monitoring for a FastAPI application.

Metrics to collect:
1. Application metrics (Prometheus client):
   - Request count by endpoint, method, status
   - Request latency histogram (p50, p95, p99)
   - Active WebSocket connections
   - AI calls by model and tenant
   - AI token usage and cost
   - M-Pesa transaction success/failure rate
   - Order workflow state transitions
   - Database query count and duration
   - Redis cache hit/miss ratio
   - Celery task queue depth
   - Celery task execution time

2. Infrastructure metrics (node-exporter + cAdvisor):
   - CPU usage
   - Memory usage
   - Disk I/O
   - Network I/O
   - Container resource usage

3. Database metrics (postgres_exporter):
   - Connection count
   - Query duration
   - Lock waits
   - Cache hit ratio
   - Transaction rate

Grafana dashboards:
1. Application Overview:
   - Request rate, error rate, latency
   - AI usage + cost
   - Active conversations
   - Revenue (from order data)

2. Infrastructure:
   - CPU, memory, disk for all nodes
   - Container resource usage
   - Network traffic

3. Database:
   - Connection pool status
   - Query performance
   - Lock contention
   - Replication lag

4. Business Metrics:
   - Orders per hour/day
   - Revenue trend
   - AI response quality
   - Customer satisfaction

Alerting rules:
- Error rate > 5% for 5 minutes → P1
- P95 latency > 5s for 5 minutes → P1
- AI cost > $100/hour → P2
- Database connections > 80% → P2
- Disk usage > 85% → P2
- M-Pesa failure rate > 10% → P1

Include:
- prometheus.yml configuration
- Grafana dashboard JSON files
- Alertmanager configuration
- Docker Compose services for monitoring stack
- FastAPI metrics middleware
- Recording rules
```

**Expected Output:** Complete monitoring stack with Prometheus metrics, Grafana dashboards, and alerting rules.

---

## 6. Infrastructure Prompts

### 6.1 Terraform for AWS

**The Prompt:**
```
Generate Terraform configuration for AWS infrastructure:

Architecture:
- Region: us-east-1 (primary), eu-west-1 (DR)
- VPC with public and private subnets (3 AZs)
- ECS Fargate for FastAPI (auto-scaling 2-20 tasks)
- RDS PostgreSQL 15 (Multi-AZ, db.r6g.xlarge)
- ElastiCache Redis (cluster mode, 2 shards)
- S3 for media storage + CloudFront CDN
- Application Load Balancer (ALB)
- Route 53 for DNS
- CloudWatch for logging
- IAM roles and policies

Resources:
1. VPC:
   - CIDR: 10.0.0.0/16
   - 3 public subnets (10.0.1.0/24, 10.0.2.0/24, 10.0.3.0/24)
   - 3 private subnets (10.0.10.0/24, 10.0.20.0/24, 10.0.30.0/24)
   - NAT Gateway in each AZ
   - Internet Gateway
   - VPC endpoints for S3, ECR, CloudWatch

2. ECS:
   - Fargate launch type
   - Service: api (2 min, 20 max tasks)
   - Service: celery-worker (3 min, 10 max)
   - Service: celery-beat (1 task)
   - Task definitions with environment variables from Secrets Manager
   - Auto-scaling based on CPU + request count

3. RDS:
   - PostgreSQL 15.4
   - Instance: db.r6g.xlarge
   - Multi-AZ deployment
   - Encrypted storage (KMS)
   - Automated backups (7 days)
   - Parameter group with PostGIS + pgvector

4. ElastiCache:
   - Redis 7
   - Cluster mode enabled
   - Node type: cache.r6g.large
   - 2 shards, 2 replicas per shard
   - Encryption in transit + at rest

5. S3 + CloudFront:
   - Private bucket for media
   - CloudFront distribution with OAI
   - Origin Access Identity

6. Security:
   - Security groups (least privilege)
   - WAF rules (OWASP Top 10)
   - Shield Standard (DDoS)
   - Secrets Manager for all credentials

7. DNS:
   - Route 53 hosted zone
   - A record → ALB
   - Health checks
   - Failover to DR region

Include:
- main.tf with all resources
- variables.tf
- outputs.tf
- terraform.tfvars.example
- modules/ directory structure
- README with deployment instructions
```

**Expected Output:** Complete Terraform configuration for AWS infrastructure.

---

### 6.2 Cloudflare Configuration

**The Prompt:**
```
Create Cloudflare configuration for DNS, SSL, WAF, and caching.

Requirements:
1. DNS:
   - Zone: datamonks.ai
   - A record: api.datamonks.ai → ALB
   - A record: app.datamonks.ai → Vercel/ALB
   - CNAME: *.datamonks.ai → datamonks.ai
   - TXT: SPF, DKIM, DMARC for email

2. SSL/TLS:
   - Full (strict) mode
   - Origin certificate (15-year)
   - Automatic HTTPS rewriting
   - HSTS enabled

3. WAF:
   - OWASP Core Ruleset
   - Rate limiting: 100 req/10s per IP
   - Custom rules:
     * Block known bad bots
     * Challenge suspicious IPs
     * Allow Meta webhook IPs

4. Caching:
   - Static assets: 1 month
   - API responses: no cache (dynamic)
   - WebSocket passthrough
   - Browser cache TTL: 4 hours

5. Performance:
   - Auto minify (JS, CSS, HTML)
   - Brotli compression
   - HTTP/2 + HTTP/3
   - Early Hints
   - Argo Smart Routing

6. Page Rules:
   - /uploads/* → Cache Level: Cache Everything, Edge TTL: 1 month
   - /health → Security Level: Essentially Off
   - /webhooks/* → Security Level: Low, Challenge TTL: 1 hour

Include:
- Terraform Cloudflare provider config
- Zone settings
- DNS records
- WAF rules
- Page rules
- Worker script for API routing (optional)
```

**Expected Output:** Cloudflare configuration with DNS, SSL, WAF, and caching rules.

---

### 6.3 AWS ECS Auto-Scaling

**The Prompt:**
```
Configure AWS ECS Fargate with auto-scaling for a FastAPI application.

Requirements:
1. ECS Cluster:
   - Name: datamonks-production
   - Fargate launch type
   - Container Insights enabled

2. Task Definitions:
   - API task: 1 CPU, 2GB memory
   - Worker task: 0.5 CPU, 1GB memory
   - Beat task: 0.25 CPU, 0.5GB memory
   - Log driver: awslogs → CloudWatch

3. Services:
   - API service: target group + ALB
   - Worker service: no load balancer
   - Beat service: DAEMON scheduling

4. Auto-scaling:
   - API: scale on CPU > 70%, memory > 80%, ALB request count > 1000/min
   - Min: 2, Max: 20, Desired: 3
   - Scale out: +2 tasks, cooldown 60s
   - Scale in: -1 task, cooldown 300s

5. Deployment:
   - Rolling update
   - Minimum healthy: 100%
   - Maximum: 200%
   - Circuit breaker: enabled

6. Health checks:
   - Grace period: 60s
   - Interval: 30s
   - Timeout: 5s
   - Unhealthy threshold: 3

Include:
- ECS cluster configuration
- Task definition templates
- Service definitions
- Auto-scaling policies (CloudWatch alarms)
- Deployment configuration
- IAM roles (task execution + task role)
- CloudWatch log groups
```

**Expected Output:** ECS Fargate configuration with auto-scaling policies and deployment settings.

---

> **Next Document:** [05-RAG-SETUP-GUIDE.md](05-RAG-SETUP-GUIDE.md) — RAG pipeline implementation guide.
