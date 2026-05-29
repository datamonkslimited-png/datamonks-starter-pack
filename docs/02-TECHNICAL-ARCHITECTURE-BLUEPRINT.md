# DataMonks AI — Technical Architecture Blueprint

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Classification:** Internal — Architecture Document  
> **Applies To:** DataMonks AI Business Assistant Platform v1.0+

---

## Table of Contents

1. [Executive Summary](#1-executive-summary)
2. [Architecture Principles](#2-architecture-principles)
3. [System Overview & Layers](#3-system-overview--layers)
4. [Technology Stack & Justifications](#4-technology-stack--justifications)
5. [Multi-Tenant Architecture](#5-multi-tenant-architecture)
6. [AI Architecture](#6-ai-architecture)
7. [Communication Architecture](#7-communication-architecture)
8. [Workflow Engine](#8-workflow-engine)
9. [Spatial Intelligence (GIS)](#9-spatial-intelligence-gis)
10. [Security Architecture](#10-security-architecture)
11. [Scaling Strategy](#11-scaling-strategy)
12. [Disaster Recovery](#12-disaster-recovery)
13. [Integration Points](#13-integration-points)
14. [Performance Considerations](#14-performance-considerations)

---

## 1. Executive Summary

DataMonks AI is a **multi-tenant, multi-channel AI-powered business operating platform** designed for African SMEs, starting with Kenya. The platform enables businesses to deploy intelligent AI assistants across WhatsApp, Instagram DM, and Messenger to automate customer engagement, process orders, manage appointments, collect payments via M-Pesa, and coordinate deliveries.

### Key Metrics

| Metric | Target |
|--------|--------|
| **Message Latency** | < 2 seconds (automation), < 5 seconds (AI) |
| **Concurrent Tenants** | 10,000+ |
| **Messages/Second** | 1,000+ |
| **AI Response Time** | < 3 seconds (Haiku), < 8 seconds (Sonnet) |
| **Uptime SLA** | 99.9% |
| **Database Query Time** | < 50ms (p95) |
| **M-Pesa Callback** | < 5 seconds processing |

### Why This Architecture?

This architecture is built on **three core design decisions**:

1. **Deterministic Core + Intelligent Edge** — Business-critical operations (payments, inventory, subscriptions) use deterministic, rules-based processing. AI enhances the customer experience layer but never makes financial decisions.

2. **Multi-Tenant Everything** — Every layer enforces tenant isolation: database (RLS), cache (key prefixing), AI (tenant-scoped prompts), and infrastructure (per-tenant rate limits). This enables the platform to serve thousands of businesses from a single deployment.

3. **Event-Driven Async Processing** — All non-critical operations (AI responses, notifications, analytics) are processed asynchronously via Celery. The synchronous path only handles webhook acknowledgment and database writes.

---

## 2. Architecture Principles

### 2.1 Deterministic Core + Intelligent Edge

```
┌─────────────────────────────────────────────────────────────┐
│                      INTELLIGENT EDGE                        │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │ AI Assistant │  │ RAG Search   │  │ Sentiment/Intent │  │
│  │ (Claude)     │  │ (pgvector)   │  │ Classification   │  │
│  └──────────────┘  └──────────────┘  └──────────────────┘  │
│                      Fast, flexible, probabilistic           │
├─────────────────────────────────────────────────────────────┤
│                      DETERMINISTIC CORE                      │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │ M-Pesa       │  │ Order State  │  │ Subscription     │  │
│  │ Payments     │  │ Machine      │  │ Enforcement      │  │
│  │              │  │              │  │                  │  │
│  └──────────────┘  └──────────────┘  └──────────────────┘  │
│                      Precise, auditable, reliable            │
└─────────────────────────────────────────────────────────────┘
```

- **AI never handles money** — Payment flows are deterministic state machines
- **AI never modifies inventory directly** — It triggers workflow actions
- **AI never bypasses subscriptions** — Tenant capabilities are enforced at the API layer
- **AI provides the conversational interface** — Understanding, empathy, multilingual responses

### 2.2 Multi-Tenant Isolation

```
┌──────────────────────────────────────────────────────────────┐
│                    PLATFORM (DataMonks)                       │
│                                                               │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐        │
│  │  Tenant A    │  │  Tenant B    │  │  Tenant C    │  ...   │
│  │  (Cafe)      │  │  (Salon)     │  │  (Retail)    │        │
│  │              │  │              │  │              │        │
│  │  DB: t_a_*   │  │  DB: t_b_*   │  │  DB: t_c_*   │        │
│  │  AI: CafeBot │  │  AI: GlamAI  │  │  AI: ShopBot │        │
│  │  Rate: 100/s │  │  Rate: 50/s  │  │  Rate: 200/s │        │
│  └──────────────┘  └──────────────┘  └──────────────┘        │
│                                                               │
│  Isolation: Row-Level Security (RLS) + Schema Separation     │
└──────────────────────────────────────────────────────────────┘
```

Every tenant's data is isolated at the **database row level** via PostgreSQL RLS policies. The application layer injects `tenant_id` into every query. Even if a bug bypasses the application, the database enforces isolation.

### 2.3 Event-Driven Architecture

```
┌──────────┐   Webhook   ┌──────────────┐   Event   ┌─────────────┐
│  Meta    │────────────▶│  FastAPI     │──────────▶│  Redis      │
│  Cloud   │             │  (Ack + DB)  │  Pub/Sub  │  Streams    │
│  API     │             │              │           │             │
└──────────┘             └──────────────┘           └──────┬──────┘
                                                           │
              ┌──────────────────────────────────────────────┤
              │                    Celery Workers             │
              │  ┌──────────┐ ┌──────────┐ ┌──────────────┐ │
              └──▶  AI      │ │  Notify  │ │  Analytics   │◀┘
                 │  Worker  │ │  Worker  │ │  Worker      │
                 └──────────┘ └──────────┘ └──────────────┘
```

---

## 3. System Overview & Layers

### 3.1 Complete System Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              CLIENT LAYER                                    │
│                                                                              │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│   │ WhatsApp     │  │ Instagram    │  │ Messenger    │  │ Next.js      │   │
│   │ (User)       │  │ DM (User)    │  │ (User)       │  │ Dashboard    │   │
│   └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  │ (Business)   │   │
│          │                 │                  │          └──────┬───────┘   │
│          │                 │                  │                 │           │
│          ▼                 ▼                  ▼                 ▼           │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│   │ Meta Cloud   │  │ Meta Cloud   │  │ Meta Cloud   │  │ FastAPI      │   │
│   │ API          │  │ API (IG)     │  │ API (FB)     │  │ REST API     │   │
│   └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘   │
└──────────┼─────────────────┼──────────────────┼─────────────────┼───────────┘
           │                 │                  │                 │
┌──────────┼─────────────────┼──────────────────┼─────────────────┼───────────┐
│          │     API GATEWAY & ROUTING LAYER    │                 │           │
│          │    ┌──────────────────────────────────────┐          │           │
│          │    │  Cloudflare CDN + DNS                │          │           │
│          │    │  ├ SSL termination                    │          │           │
│          │    │  ├ DDoS protection (WAF)             │          │           │
│          │    │  ├ Rate limiting (edge)              │          │           │
│          │    │  ├ Geographic routing                │          │           │
│          │    └──────────────┬───────────────────────┘          │           │
│          │                   │                                  │           │
│          │    ┌──────────────┴──────────────────────┐           │           │
│          │    │  Nginx Reverse Proxy                │           │           │
│          │    │  ├ Load balancing (round-robin)     │           │           │
│          │    │  ├ WebSocket proxy (Socket.IO)      │           │           │
│          │    │  ├ Static file serving              │           │           │
│          │    │  ├ Request logging                  │           │           │
│          │    └──────────────┬──────────────────────┘           │           │
│          │                   │                                   │           │
│          └───────────────────┼───────────────────────────────────┘           │
│                              ▼                                               │
│          ┌──────────────────────────────────────────────────────┐            │
│          │          ROUTER LAYER (FastAPI Middleware)           │            │
│          │  ┌──────────────┐  ┌──────────────┐  ┌────────────┐ │            │
│          │  │ Tenant       │  │ Rate         │  │ Request    │ │            │
│          │  │ Resolver     │  │ Limiter      │  │ Logger     │ │            │
│          │  │ (subdomain   │  │ (Redis +     │  │ (structlog)│ │            │
│          │  │  / header)   │  │  token bucket)│  │            │ │            │
│          │  └──────────────┘  └──────────────┘  └────────────┘ │            │
│          │  ┌──────────────┐  ┌──────────────┐  ┌────────────┐ │            │
│          │  │ JWT Auth     │  │ Subscription │  │ AI Router  │ │            │
│          │  │ ( Clerk /    │  │ Enforcer     │  │ (3-stage   │ │            │
│          │  │  Supabase )  │  │ (plan limits)│  │ classifier)│ │            │
│          │  └──────────────┘  └──────────────┘  └────────────┘ │            │
│          └──────────────────────┬───────────────────────────────┘            │
│                                 │                                            │
└─────────────────────────────────┼────────────────────────────────────────────┘
                                  ▼
┌─────────────────────────────────────────────────────────────────────────────┐
│                            SERVICE LAYER                                     │
│                                                                              │
│   ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐         │
│   │  Messaging       │  │  AI Engine       │  │  Workflow        │         │
│   │  Service         │  │  Service         │  │  Engine          │         │
│   │                  │  │                  │  │                  │         │
│   │  ├ Channel       │  │  ├ AI Router     │  │  ├ State Machine │         │
│   │  │   Abstraction │  │  ├ Prompt Manager │  │  ├ Order Flow    │         │
│   │  ├ Template      │  │  ├ Tool Calling  │  │  ├ Booking Flow  │         │
│   │  │   Manager     │  │  ├ RAG Pipeline  │  │  ├ Payment Flow  │         │
│   │  ├ Media Handler │  │  ├ Memory /      │  │  └ Delivery Flow  │         │
│   │  └ Inbox Manager │  │  │   Context      │  │                  │         │
│   │                  │  │  ├ Prompt Version │  │                  │         │
│   │                  │  │  └ Cost Tracking  │  │                  │         │
│   └──────────────────┘  └──────────────────┘  └──────────────────┘         │
│                                                                              │
│   ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐         │
│   │  Billing Service │  │  Analytics       │  │  Notification    │         │
│   │                  │  │  Service         │  │  Service         │         │
│   │  ├ Subscription  │  │                  │  │                  │         │
│   │  │   Management  │  │  ├ Event Tracker │  │  ├ Email         │         │
│   │  ├ Usage Metering │  │  ├ KPI Dashboard │  │  ├ SMS           │         │
│   │  ├ M-Pesa         │  │  ├ AI Cost       │  │  ├ Push          │         │
│   │  │   Integration │  │  │   Analytics    │  │  └ WebSocket     │         │
│   │  └ Invoice Gen    │  │  └ Real-time     │  │                  │         │
│   │                  │  │     Reports       │  │                  │         │
│   └──────────────────┘  └──────────────────┘  └──────────────────┘         │
│                                                                              │
│   ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐         │
│   │  Tenant Service  │  │  Catalog Service │  │  Spatial Service │         │
│   │                  │  │                  │  │                  │         │
│   │  ├ Onboarding    │  │  ├ Product CRUD  │  │  ├ Branch Mgmt  │         │
│   │  ├ User Roles     │  │  ├ Category Tree │  │  ├ Geo Search   │         │
│   │  ├ Plan Manager   │  │  ├ Inventory     │  │  ├ Delivery     │         │
│   │  └ Feature Flags  │  │  └ Pricing       │  │    Zones        │         │
│   │                  │  │                  │  │  └ Route Opt     │         │
│   └──────────────────┘  └──────────────────┘  └──────────────────┘         │
│                                                                              │
└──────────────────────────────────────┬──────────────────────────────────────┘
                                       │
┌──────────────────────────────────────┼──────────────────────────────────────┐
│                              DATA LAYER │                                     │
│                                       │                                      │
│   ┌───────────────────────────────────┴──────────────────────────────────┐  │
│   │                    PostgreSQL 15 + PostGIS + pgvector                │  │
│   │                                                                      │  │
│   │  Schema: public (platform)    Schema: tenant_{id} (per-tenant)     │  │
│   │  ├ tenants                    ├ products                           │  │
│   │  ├ subscription_plans         ├ orders                             │  │
│   │  ├ platform_analytics         ├ order_items                        │  │
│   │  └ system_logs                ├ bookings                           │  │
│   │                               ├ services                           │  │
│   │                               ├ customers                          │  │
│   │                               ├ conversations                      │  │
│   │                               ├ messages                           │  │
│   │                               ├ branches (PostGIS)                 │  │
│   │                               ├ delivery_zones (PostGIS)           │  │
│   │                               └ product_embeddings (pgvector)      │  │
│   │                                                                      │  │
│   └──────────────────────────────────────────────────────────────────────┘  │
│                                                                              │
│   ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐         │
│   │  Redis 7         │  │  S3-compatible   │  │  Elasticsearch   │         │
│   │                  │  │  Storage         │  │  (Future)        │         │
│   │  ├ Session cache │  │                  │  │                  │         │
│   │  ├ Rate limiter  │  │  ├ Media files   │  │  ├ Log search    │         │
│   │  ├ Pub/Sub       │  │  ├ Backups       │  │  ├ Analytics     │         │
│   │  ├ Celery broker │  │  ├ Exports       │  │    queries       │         │
│   │  ├ AI context    │  │  └ Document      │  │                  │         │
│   │  └ Geo cache     │  │    storage       │  │                  │         │
│   └──────────────────┘  └──────────────────┘  └──────────────────┘         │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────────────────────────────┐
│                         INFRASTRUCTURE LAYER                                 │
│                                                                              │
│   ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐    │
│   │ Docker   │  │ AWS      │  │Cloudflare│  │ GitHub   │  │ Prometheus│    │
│   │ Compose  │  │ ECS/RDS  │  │ CDN+DNS  │  │ Actions  │  │ + Grafana│    │
│   │ (Local)  │  │ (Prod)   │  │ (Edge)   │  │ (CI/CD)  │  │ (Monitor)│    │
│   └──────────┘  └──────────┘  └──────────┘  └──────────┘  └──────────┘    │
│                                                                              │
└──────────────────────────────────────────────────────────────────────────────┘
```

---

## 4. Technology Stack & Justifications

### 4.1 Complete Stack Table

| Layer | Technology | Justification |
|-------|-----------|---------------|
| **Backend** | **FastAPI** (Python 3.11+) | Async-native, auto-generated OpenAPI docs, dependency injection, excellent for webhook-heavy architectures |
| **Frontend** | **Next.js 14** (App Router) | SSR for SEO, API routes for BFF pattern, React Server Components, file-based routing |
| **Database** | **PostgreSQL 15 + PostGIS + pgvector** | Single database handles relational data, geospatial queries, and vector search. Eliminates need for separate vector DB |
| **Cache/Broker** | **Redis 7** | Session store, rate limiting, Celery message broker, real-time pub/sub, AI context cache |
| **Task Queue** | **Celery + Redis** | Battle-tested, Python-native, handles background jobs (AI, notifications, analytics) |
| **AI Models** | **Anthropic Claude** (Haiku + Sonnet) | Best-in-class reasoning, large context window (200K), excellent tool use, strong multilingual support (English, Swahili, Sheng) |
| **Embeddings** | **text-embedding-3-small** (OpenAI) | Cost-effective ($0.02/1M tokens), 1536 dimensions, excellent for product search |
| **Auth** | **Clerk** (frontend) + **JWT** (backend) | Fast implementation, MFA, social login, session management. Clerk handles the UI, we validate JWT server-side |
| **Payments** | **M-Pesa Daraja API** (Kenya) | 96%+ market penetration in Kenya. STK Push for seamless mobile payments |
| **Messaging** | **Meta Cloud API** | Unified API for WhatsApp, Instagram, Messenger. Single integration point |
| **Storage** | **AWS S3** | Media files, backups, document storage. Infinitely scalable |
| **CDN/WAF** | **Cloudflare** | DDoS protection, SSL, edge caching, geographic routing |
| **Monitoring** | **Prometheus + Grafana** | Metrics collection, dashboards, alerting |
| **Logging** | **structlog + Loki** | Structured JSON logging, log aggregation and search |
| **Container** | **Docker + Docker Compose** | Local development parity with production |
| **Orchestration** | **AWS ECS Fargate** | Serverless containers, auto-scaling, no server management |
| **CI/CD** | **GitHub Actions** | Automated testing, building, and deployment |
| **IaC** | **Terraform** | Infrastructure as code, reproducible deployments |

### 4.2 Why Not [Alternative]?

| Alternative | Why We Chose Differently |
|-------------|------------------------|
| **Django** instead of FastAPI | Django is synchronous by default. FastAPI's native async support is critical for handling hundreds of concurrent webhook requests |
| **Node.js/Express** instead of FastAPI | Python's AI/ML ecosystem (LangChain, Anthropic SDK) is superior. We want AI logic co-located with API handlers |
| **MongoDB** instead of PostgreSQL | PostgreSQL with JSONB handles unstructured data while providing ACID compliance. pgvector eliminates the need for a separate vector database |
| **Pinecone/Weaviate** instead of pgvector | pgvector (0.5+) with `ivfflat`/`hnsw` indexes provides sufficient ANN performance for <100K vectors per tenant. One less service to manage |
| **GPT-4** instead of Claude | Claude Haiku is faster and cheaper for simple tasks. Claude Sonnet has superior reasoning for complex multi-step operations. Anthropic's API is more reliable in Africa |
| **Stripe** instead of M-Pesa Direct | Stripe has limited M-Pesa support. Direct Daraja API integration gives us full control over the payment flow and lower fees |

---

## 5. Multi-Tenant Architecture

### 5.1 Isolation Model: Shared Database, Row-Level Security

We use **PostgreSQL Row-Level Security (RLS)** to enforce tenant isolation at the database level. This provides the security of separate databases with the operational simplicity of a shared one.

```
┌─────────────────────────────────────────────────────────────────┐
│                    PostgreSQL Database                          │
│                                                                 │
│  ┌─────────────────┐  ┌─────────────────────────────────────┐  │
│  │  public schema  │  │  tenant_isolation via RLS           │  │
│  │  (shared)       │  │                                     │  │
│  │                 │  │  ┌───────────────────────────────┐  │  │
│  │  tenants        │──│──│> RLS Policy: tenant_id check  │  │  │
│  │  plans          │  │  │                               │  │  │
│  │  platform_logs  │  │  │  CREATE POLICY tenant_isolation│  │  │
│  │                 │  │  │  ON products                  │  │  │
│  │                 │  │  │  USING (tenant_id =           │  │  │
│  │                 │  │  │    current_setting(           │  │  │
│  │                 │  │  │    'app.current_tenant',      │  │  │
│  │                 │  │  │    true)::UUID);              │  │  │
│  │                 │  │  └───────────────────────────────┘  │  │
│  │                 │  │                                     │  │
│  └─────────────────┘  │  All tenant tables:                 │  │
│                       │  ├ products                         │  │
│                       │  ├ orders                           │  │
│                       │  ├ customers                        │  │
│                       │  ├ conversations                    │  │
│                       │  ├ messages                         │  │
│                       │  ├ bookings                         │  │
│                       │  └ branches (PostGIS)               │  │
│                       └─────────────────────────────────────┘  │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘
```

### 5.2 RLS Implementation

```sql
-- ================================================
-- MULTI-TENANT RLS SETUP
-- ================================================

-- 1. All tenant tables have a tenant_id column
ALTER TABLE products ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE orders ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE customers ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE conversations ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE messages ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE bookings ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);
ALTER TABLE branches ADD COLUMN tenant_id UUID NOT NULL REFERENCES tenants(id);

-- 2. Enable RLS on all tenant tables
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookings ENABLE ROW LEVEL SECURITY;
ALTER TABLE branches ENABLE ROW LEVEL SECURITY;

-- 3. Create tenant isolation policy
-- This policy automatically filters rows based on the current tenant context
CREATE OR REPLACE FUNCTION get_current_tenant_id()
RETURNS UUID AS $$
BEGIN
    RETURN NULLIF(current_setting('app.current_tenant', true), '')::UUID;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 4. Apply policies (tenant users can only see their data)
CREATE POLICY tenant_isolation_policy ON products
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON orders
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON customers
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON conversations
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON messages
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON bookings
    USING (tenant_id = get_current_tenant_id());

CREATE POLICY tenant_isolation_policy ON branches
    USING (tenant_id = get_current_tenant_id());

-- 5. Admin bypass policy (for platform-level analytics)
CREATE POLICY admin_bypass_policy ON products
    USING (current_setting('app.is_admin', true)::BOOLEAN = true)
    WITH CHECK (current_setting('app.is_admin', true)::BOOLEAN = true);

-- 6. Set tenant context on each request (in application layer)
-- SET LOCAL app.current_tenant = 'tenant-uuid-here';
-- SET LOCAL app.is_admin = 'false';
```

### 5.3 Application-Layer Tenant Resolution

```python
# app/middleware/tenant.py
"""
Tenant resolution middleware.
Resolves tenant from subdomain, custom domain, or API key.
Sets tenant context for RLS and feature enforcement.
"""

import logging
from fastapi import Request, HTTPException
from starlette.middleware.base import BaseHTTPMiddleware
from starlette.types import ASGIApp

from app.db.database import get_db_session
from app.db.repositories.tenants import TenantRepository

logger = logging.getLogger(__name__)


class TenantResolutionMiddleware(BaseHTTPMiddleware):
    """
    Resolves tenant on every request and sets database context.
    
    Resolution order:
    1. Custom domain (cname) → look up by domain
    2. Subdomain (tenant-slug.datamonks.ai) → look up by slug
    3. X-Tenant-ID header → direct UUID
    4. X-API-Key header → look up by API key
    5. Channel webhook mapping (for Meta webhooks)
    """
    
    async def dispatch(self, request: Request, call_next):
        # Skip tenant resolution for public endpoints
        if self._is_public_endpoint(request):
            return await call_next(request)
        
        # Resolve tenant
        tenant = await self._resolve_tenant(request)
        
        if not tenant:
            raise HTTPException(status_code=404, detail="Tenant not found")
        
        if tenant.is_suspended:
            raise HTTPException(status_code=403, detail="Tenant account suspended")
        
        # Store in request state
        request.state.tenant = tenant
        request.state.tenant_id = tenant.id
        
        # Set database RLS context
        async with get_db_session() as session:
            await session.execute(
                f"SET LOCAL app.current_tenant = '{tenant.id}'"
            )
            await session.execute(
                f"SET LOCAL app.is_admin = 'false'"
            )
        
        # Set cache key prefix in request state
        request.state.cache_prefix = f"tenant:{tenant.id}"
        
        logger.debug(f"Tenant resolved: {tenant.slug} ({tenant.id})")
        
        return await call_next(request)
    
    async def _resolve_tenant(self, request: Request):
        """Resolve tenant using multiple strategies."""
        
        # Strategy 1: X-Tenant-ID header (dashboard API calls)
        tenant_id = request.headers.get("X-Tenant-ID")
        if tenant_id:
            return await TenantRepository.get_by_id(tenant_id)
        
        # Strategy 2: X-API-Key header (external integrations)
        api_key = request.headers.get("X-API-Key")
        if api_key:
            return await TenantRepository.get_by_api_key(api_key)
        
        # Strategy 3: Subdomain (tenant-slug.datamonks.ai)
        host = request.headers.get("host", "")
        if ".datamonks.ai" in host:
            slug = host.split(".")[0]
            if slug != "www" and slug != "api":
                return await TenantRepository.get_by_slug(slug)
        
        # Strategy 4: Custom domain
        if host and ".datamonks.ai" not in host:
            return await TenantRepository.get_by_domain(host)
        
        # Strategy 5: For webhooks — look up by channel ID
        if request.url.path == "/webhooks/meta":
            body = await request.body()
            # Will be resolved in the webhook handler
            return None
        
        return None
    
    def _is_public_endpoint(self, request: Request) -> bool:
        """Check if endpoint doesn't require tenant resolution."""
        public_paths = [
            "/health",
            "/webhooks/meta",
            "/webhooks/mpesa/callback",
            "/docs",
            "/openapi.json",
            "/auth/",
        ]
        return any(request.url.path.startswith(p) for p in public_paths)
```

### 5.4 Subscription Enforcement

```python
# app/middleware/subscription.py
"""
Subscription enforcement middleware.
Checks if the tenant's subscription plan allows the requested feature.
"""

from fastapi import Request, HTTPException
from starlette.middleware.base import BaseHTTPMiddleware

# Feature → Plan requirement mapping
FEATURE_REQUIREMENTS = {
    # Messaging
    "whatsapp": {"min_plan": "starter"},
    "instagram": {"min_plan": "growth"},
    "messenger": {"min_plan": "growth"},
    
    # AI
    "ai_assistant": {"min_plan": "starter"},
    "ai_personality": {"min_plan": "growth"},
    "rag_search": {"min_plan": "growth"},
    
    // Commerce
    "products": {"min_plan": "starter", "limit": 100},
    "orders": {"min_plan": "starter"},
    "mpesa": {"min_plan": "starter"},
    
    // Booking
    "appointments": {"min_plan": "growth"},
    
    // Spatial
    "branches": {"min_plan": "starter", "limit": 3},
    "delivery_zones": {"min_plan": "pro"},
    
    // Team
    "team_members": {"min_plan": "growth", "limit": 5},
    "human_handoff": {"min_plan": "pro"},
}

PLAN_LEVELS = {
    "free": 0,
    "starter": 1,
    "growth": 2,
    "pro": 3,
    "enterprise": 4,
}


class SubscriptionEnforcementMiddleware(BaseHTTPMiddleware):
    """Enforces subscription plan limits on API endpoints."""
    
    async def dispatch(self, request: Request, call_next):
        tenant = getattr(request.state, "tenant", None)
        
        if not tenant:
            return await call_next(request)
        
        # Check if endpoint requires a specific feature
        required_feature = self._get_required_feature(request)
        
        if required_feature:
            requirement = FEATURE_REQUIREMENTS.get(required_feature)
            
            if requirement:
                tenant_plan_level = PLAN_LEVELS.get(tenant.plan, 0)
                required_level = PLAN_LEVELS.get(requirement["min_plan"], 0)
                
                if tenant_plan_level < required_level:
                    raise HTTPException(
                        status_code=403,
                        detail={
                            "error": "Feature not available on current plan",
                            "feature": required_feature,
                            "required_plan": requirement["min_plan"],
                            "current_plan": tenant.plan,
                            "upgrade_url": f"https://datamonks.ai/{tenant.slug}/billing"
                        }
                    )
                
                # Check resource limits (e.g., max products, max branches)
                if "limit" in requirement:
                    current_usage = await self._get_usage(tenant.id, required_feature)
                    if current_usage >= requirement["limit"]:
                        raise HTTPException(
                            status_code=429,
                            detail={
                                "error": f"{required_feature} limit reached",
                                "limit": requirement["limit"],
                                "current": current_usage,
                                "upgrade_url": f"https://datamonks.ai/{tenant.slug}/billing"
                            }
                        )
        
        return await call_next(request)
    
    def _get_required_feature(self, request: Request) -> str:
        """Determine which feature this endpoint uses."""
        path = request.url.path
        
        feature_map = {
            "/products": "products",
            "/orders": "orders",
            "/bookings": "appointments",
            "/branches": "branches",
            "/delivery-zones": "delivery_zones",
            "/ai/settings": "ai_personality",
            "/team": "team_members",
        }
        
        for prefix, feature in feature_map.items():
            if path.startswith(prefix):
                return feature
        
        return None
    
    async def _get_usage(self, tenant_id: str, feature: str) -> int:
        """Get current usage for a feature."""
        from app.db.repositories.usage import UsageRepository
        return await UsageRepository.get_count(tenant_id, feature)
```

---

## 6. AI Architecture

### 6.1 Three-Stage AI Router

```
┌─────────────────────────────────────────────────────────────────────┐
│                        AI ROUTER PIPELINE                           │
│                                                                     │
│  ┌─────────────────┐                                               │
│  │ INCOMING MSG    │  "I'd like to order a latte"                  │
│  └────────┬────────┘                                               │
│           ▼                                                         │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ STAGE 1: INTENT CLASSIFICATION                               │  │
│  │ Model: Claude Haiku (~$0.25/1M tokens)                       │  │
│  │ Latency: < 1 second                                           │  │
│  │                                                               │  │
│  │ Classify into: AUTOMATION | AI_SIMPLE | AI_COMPLEX            │  │
│  │                                                               │  │
│  │ AUTOMATION: Keywords match → No AI needed                     │  │
│  │ AI_SIMPLE: FAQ, product lookup → Claude Haiku                 │  │
│  │ AI_COMPLEX: Negotiation, multi-step → Claude Sonnet           │  │
│  └────────┬──────────────────────────────────────────────────────┘  │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ STAGE 2: CONTEXT ENRICHMENT (RAG)                            │  │
│  │                                                               │  │
│  │ 1. Fetch conversation history (last 10 messages)              │  │
│  │ 2. Vector search products (pgvector) — if commerce intent     │  │
│  │ 3. Fetch customer profile (orders, preferences)               │  │
│  │ 4. Check active workflow state                                │  │
│  │                                                               │  │
│  │ Results injected into prompt as context                       │  │
│  └────────┬──────────────────────────────────────────────────────┘  │
│           │                                                         │
│           ▼                                                         │
│  ┌──────────────────────────────────────────────────────────────┐  │
│  │ STAGE 3: RESPONSE GENERATION                                 │  │
│  │                                                               │  │
│  │ AUTOMATION → State machine continues workflow                │  │
│  │ AI_SIMPLE  → Haiku generates response (< 2s)                 │  │
│  │ AI_COMPLEX → Sonnet generates response (< 5s)                │  │
│  │                                                               │  │
│  │ Output: Natural language + structured action (tool call)     │  │
│  └────────┬──────────────────────────────────────────────────────┘  │
│           │                                                         │
│           ▼                                                         │
│  ┌─────────────────┐                                               │
│  │ OUTBOUND MSG    │  "Great choice! A latte is KES 350. Would    │
│  │                 │   you like to add anything else?"             │
│  └─────────────────┘                                               │
│                                                                     │
│  COST TRACKING: Every AI call logged with model, tokens, cost      │
└─────────────────────────────────────────────────────────────────────┘
```

### 6.2 AI Router Implementation

```python
# app/services/ai/router.py
"""
AI Router — 3-stage pipeline for intelligent message routing.
Stage 1: Intent classification (Haiku)
Stage 2: Context enrichment (RAG + memory)
Stage 3: Response generation (Haiku or Sonnet)
"""

import logging
import json
from typing import Dict, List, Optional, Literal
from enum import Enum
from dataclasses import dataclass

import anthropic
from app.core.config import settings
from app.services.ai.prompts import PromptManager
from app.services.ai.tools import ToolRegistry
from app.services.ai.memory import ConversationMemory
from app.services.ai.rag import RAGPipeline

logger = logging.getLogger(__name__)

# ── Stage Classification ─────────────────────────────────────

class IntentLevel(Enum):
    AUTOMATION = "automation"    # Deterministic workflow
    AI_SIMPLE = "ai_simple"      # Haiku: FAQ, lookup
    AI_COMPLEX = "ai_complex"    # Sonnet: negotiation, complex queries

@dataclass
class AIRoutingDecision:
    intent_level: IntentLevel
    intent_category: str          # e.g., "order", "booking", "faq", "complaint"
    confidence: float
    requires_tool: bool
    suggested_tools: List[str]
    reasoning: str


class AIRouter:
    """
    Routes incoming messages through the AI pipeline.
    
    Cost optimization:
    - 70% of messages → AUTOMATION (no AI cost)
    - 25% of messages → Haiku ($0.25/1M input tokens)
    - 5% of messages → Sonnet ($3/1M input tokens)
    """
    
    def __init__(self):
        self.client = anthropic.AsyncAnthropic(api_key=settings.ANTHROPIC_API_KEY)
        self.prompt_manager = PromptManager()
        self.tool_registry = ToolRegistry()
        self.memory = ConversationMemory()
        self.rag = RAGPipeline()
        
        # Intent classification model (fast, cheap)
        self.classifier_model = "claude-3-haiku-20240307"
        
        # Response models
        self.simple_model = "claude-3-haiku-20240307"
        self.complex_model = "claude-3-sonnet-20241022"
    
    async def process_message(self, message, tenant) -> Dict:
        """
        Main entry point. Process an incoming message through the AI pipeline.
        
        Returns:
            Dict with content, type, buttons, template info
        """
        
        # ── Stage 1: Intent Classification ──────────────────────
        decision = await self._classify_intent(message, tenant)
        
        logger.info(
            f"Intent: {decision.intent_level.value} | "
            f"Category: {decision.intent_category} | "
            f"Confidence: {decision.confidence:.2f}"
        )
        
        # ── Route based on classification ───────────────────────
        if decision.intent_level == IntentLevel.AUTOMATION:
            return await self._handle_automation(message, tenant, decision)
        
        elif decision.intent_level == IntentLevel.AI_SIMPLE:
            return await self._handle_ai_simple(message, tenant, decision)
        
        else:  # AI_COMPLEX
            return await self._handle_ai_complex(message, tenant, decision)
    
    async def _classify_intent(
        self,
        message,
        tenant
    ) -> AIRoutingDecision:
        """
        Stage 1: Fast intent classification using Haiku.
        Determines routing and required tools.
        """
        
        classification_prompt = f"""
You are an intent classifier for a business AI assistant. Classify the user's message.

Tenant: {tenant.name} (a {tenant.business_type})
Business Description: {tenant.description}

User Message: "{message.content}"
Platform: {message.platform}
Message Type: {message.message_type}

Classify into one of these categories:
- ORDER: User wants to buy/place an order
- BOOKING: User wants to schedule/reserve
- FAQ: User asks a question about the business/products/services
- PRODUCT_INQUIRY: User asks about specific products
- COMPLAINT: User is unhappy/complaining
- SUPPORT: User needs help with existing order/booking
- GREETING: User is just saying hello
- LOCATION: User asks about location/directions
- PRICE_INQUIRY: User asks about pricing
- GENERAL: General chitchat

Also classify complexity:
- AUTOMATION: Simple keyword match, can use rules (e.g., "menu", "hours", "track order")
- AI_SIMPLE: Needs understanding but straightforward (FAQ, product lookup)
- AI_COMPLEX: Needs reasoning, negotiation, multi-step thinking

Respond ONLY with valid JSON (no markdown, no explanation):
{{
    "category": "ORDER|BOOKING|FAQ|...",
    "complexity": "AUTOMATION|AI_SIMPLE|AI_COMPLEX",
    "confidence": 0.0-1.0,
    "requires_tool": true|false,
    "suggested_tools": ["tool_name"],
    "reasoning": "brief explanation"
}}
""".strip()
        
        response = await self.client.messages.create(
            model=self.classifier_model,
            max_tokens=300,
            temperature=0,
            messages=[{"role": "user", "content": classification_prompt}]
        )
        
        try:
            result = json.loads(response.content[0].text)
            
            return AIRoutingDecision(
                intent_level=IntentLevel(result["complexity"].lower()),
                intent_category=result["category"],
                confidence=result["confidence"],
                requires_tool=result["requires_tool"],
                suggested_tools=result.get("suggested_tools", []),
                reasoning=result.get("reasoning", "")
            )
        
        except (json.JSONDecodeError, KeyError, ValueError) as e:
            logger.warning(f"Classification parse error: {e}. Defaulting to AI_SIMPLE.")
            return AIRoutingDecision(
                intent_level=IntentLevel.AI_SIMPLE,
                intent_category="general",
                confidence=0.5,
                requires_tool=False,
                suggested_tools=[],
                reasoning="Classification failed, using safe default"
            )
    
    async def _handle_automation(self, message, tenant, decision):
        """Handle with deterministic workflow — NO AI call."""
        from app.services.workflow.engine import WorkflowEngine
        
        workflow = WorkflowEngine()
        
        # Check for keyword triggers
        content_lower = message.content.lower()
        
        keyword_triggers = {
            "menu": {"action": "send_catalog", "params": {}},
            "products": {"action": "send_catalog", "params": {}},
            "hours": {"action": "send_hours", "params": {}},
            "location": {"action": "send_location", "params": {}},
            "help": {"action": "send_help", "params": {}},
            "stop": {"action": "opt_out", "params": {}},
            "agent": {"action": "human_handoff", "params": {}},
        }
        
        for keyword, action in keyword_triggers.items():
            if keyword in content_lower:
                return await workflow.execute_action(
                    action=action["action"],
                    tenant=tenant,
                    message=message,
                    params=action["params"]
                )
        
        # If no keyword match but classified as automation,
        # try to continue an active workflow
        return await workflow.continue_or_start(
            message=message,
            tenant=tenant,
            intent=decision.intent_category
        )
    
    async def _handle_ai_simple(self, message, tenant, decision):
        """Handle with Haiku — fast, cheap AI responses."""
        
        # Build context
        context = await self._build_context(message, tenant, decision)
        
        # Generate response
        system_prompt = self.prompt_manager.get_system_prompt(tenant, complexity="simple")
        user_prompt = self.prompt_manager.build_user_prompt(message, context)
        
        response = await self.client.messages.create(
            model=self.simple_model,
            max_tokens=1000,
            temperature=0.7,
            system=system_prompt,
            messages=[{"role": "user", "content": user_prompt}]
        )
        
        # Track cost
        await self._track_ai_cost(
            tenant_id=tenant.id,
            model=self.simple_model,
            input_tokens=response.usage.input_tokens,
            output_tokens=response.usage.output_tokens,
            intent=decision.intent_category
        )
        
        # Parse response (may include tool calls)
        return self._parse_ai_response(response.content[0].text)
    
    async def _handle_ai_complex(self, message, tenant, decision):
        """Handle with Sonnet — sophisticated AI responses."""
        
        # Build rich context
        context = await self._build_context(message, tenant, decision, deep=True)
        
        # Get available tools
        tools = self.tool_registry.get_tools_for_intent(decision.intent_category)
        
        # Generate response with tools
        system_prompt = self.prompt_manager.get_system_prompt(tenant, complexity="complex")
        user_prompt = self.prompt_manager.build_user_prompt(message, context)
        
        # Format tools for Claude
        anthropic_tools = [
            {
                "name": tool.name,
                "description": tool.description,
                "input_schema": tool.schema
            }
            for tool in tools
        ]
        
        response = await self.client.messages.create(
            model=self.complex_model,
            max_tokens=2000,
            temperature=0.7,
            system=system_prompt,
            messages=[{"role": "user", "content": user_prompt}],
            tools=anthropic_tools if anthropic_tools else None
        )
        
        # Track cost
        await self._track_ai_cost(
            tenant_id=tenant.id,
            model=self.complex_model,
            input_tokens=response.usage.input_tokens,
            output_tokens=response.usage.output_tokens,
            intent=decision.intent_category
        )
        
        # Handle tool calls
        if response.stop_reason == "tool_use":
            return await self._execute_tool_calls(response, message, tenant)
        
        return self._parse_ai_response(response.content[0].text)
    
    async def _build_context(
        self,
        message,
        tenant,
        decision,
        deep: bool = False
    ) -> Dict:
        """Build context for AI prompt."""
        
        context = {
            "conversation_history": [],
            "products": [],
            "customer": None,
            "active_workflow": None,
        }
        
        # Get conversation history
        context["conversation_history"] = await self.memory.get_recent(
            customer_id=message.sender_id,
            tenant_id=tenant.id,
            limit=10 if deep else 5
        )
        
        # Get relevant products (RAG) if commerce intent
        if decision.intent_category in ("order", "product_inquiry", "price_inquiry"):
            context["products"] = await self.rag.search_products(
                tenant_id=tenant.id,
                query=message.content,
                limit=5
            )
        
        # Get customer profile
        if deep:
            from app.db.repositories.customers import CustomerRepository
            context["customer"] = await CustomerRepository.get_by_phone(
                tenant_id=tenant.id,
                phone=message.sender_id
            )
        
        # Check active workflow
        from app.services.workflow.engine import WorkflowEngine
        context["active_workflow"] = await WorkflowEngine().get_active(
            tenant_id=tenant.id,
            customer_id=message.sender_id
        )
        
        return context
    
    async def _track_ai_cost(
        self,
        tenant_id: str,
        model: str,
        input_tokens: int,
        output_tokens: int,
        intent: str
    ):
        """Track AI usage for billing and analytics."""
        
        # Pricing (per 1M tokens)
        pricing = {
            "claude-3-haiku-20240307": {"input": 0.25, "output": 1.25},
            "claude-3-sonnet-20241022": {"input": 3.00, "output": 15.00},
            "claude-3-opus-20240229": {"input": 15.00, "output": 75.00},
        }
        
        model_pricing = pricing.get(model, pricing["claude-3-haiku-20240307"])
        cost = (
            (input_tokens / 1_000_000) * model_pricing["input"] +
            (output_tokens / 1_000_000) * model_pricing["output"]
        )
        
        # Store usage record
        await UsageRepository.log_ai_call(
            tenant_id=tenant_id,
            model=model,
            input_tokens=input_tokens,
            output_tokens=output_tokens,
            cost_usd=cost,
            intent=intent
        )
    
    def _parse_ai_response(self, text: str) -> Dict:
        """Parse AI response into structured output."""
        
        # Try to extract structured data (JSON) from response
        try:
            # Check if response contains JSON
            if "{" in text and "}" in text:
                json_start = text.index("{")
                json_end = text.rindex("}") + 1
                structured = json.loads(text[json_start:json_end])
                
                return {
                    "content": structured.get("message", text),
                    "type": structured.get("type", "text"),
                    "buttons": structured.get("buttons"),
                    "template": structured.get("template"),
                    "template_params": structured.get("template_params"),
                    "actions": structured.get("actions", []),
                }
        except (json.JSONDecodeError, ValueError):
            pass
        
        # Return as plain text
        return {"content": text, "type": "text"}
    
    async def _execute_tool_calls(self, response, message, tenant):
        """Execute tool calls requested by the AI."""
        # Implementation: Parse tool_use blocks, execute tools, return results
        pass
```

### 6.3 Prompt Versioning System

```python
# app/services/ai/prompts.py
"""
Prompt Management System.
Handles prompt versioning, tenant customization, and A/B testing.
"""

from typing import Dict, Optional
from dataclasses import dataclass
from datetime import datetime

@dataclass
class PromptVersion:
    version: int
    content: str
    created_at: datetime
    is_active: bool
    metrics: Dict  # win rate, response quality, etc.


class PromptManager:
    """Manages system prompts with versioning and tenant customization."""
    
    # Default base prompt (all tenants)
    BASE_SYSTEM_PROMPT = """\
You are {assistant_name}, the AI assistant for {business_name}.
You help customers with: {capabilities}

Business Details:
- Type: {business_type}
- Description: {business_description}
- Operating Hours: {operating_hours}
- Location: {location}
- Contact: {contact_phone}

Languages: Respond in the same language the user writes in. 
Supported: English, Kiswahili, Sheng (Kenyan street slang).
If unsure of language, default to English with Kiswahili greetings.

Personality: {personality_traits}
Tone: {tone}

Rules:
1. Always be helpful and friendly
2. Never share sensitive business information
3. For complaints, be empathetic and offer solutions
4. When taking orders, confirm all details before finalizing
5. Always mention prices in KES (Kenyan Shillings)
6. If you can't help, offer to connect with a human agent
7. Keep responses concise (under 500 characters for WhatsApp)
8. Use bullet points and emojis to make responses readable
"""

    PERSONALITY_TEMPLATES = {
        "professional": {
            "traits": "professional, courteous, efficient, knowledgeable",
            "tone": "formal but warm. Use complete sentences. Address customers respectfully."
        },
        "friendly": {
            "traits": "warm, approachable, enthusiastic, helpful",
            "tone": "casual and conversational. Use friendly language. Make customers feel welcome."
        },
        "playful": {
            "traits": "fun, energetic, witty, memorable",
            "tone": "lighthearted and fun. Use humor appropriately. Create a delightful experience."
        }
    }
    
    def get_system_prompt(self, tenant, complexity: str = "simple") -> str:
        """Generate a system prompt tailored to the tenant."""
        
        personality = self.PERSONALITY_TEMPLATES.get(
            tenant.ai_personality or "friendly",
            self.PERSONALITY_TEMPLATES["friendly"]
        )
        
        capabilities = []
        if tenant.features.get("products"):
            capabilities.append("product browsing and ordering")
        if tenant.features.get("appointments"):
            capabilities.append("appointment booking")
        if tenant.features.get("delivery"):
            capabilities.append("delivery coordination")
        
        prompt = self.BASE_SYSTEM_PROMPT.format(
            assistant_name=tenant.ai_name or f"{tenant.name} Assistant",
            business_name=tenant.name,
            capabilities=", ".join(capabilities) if capabilities else "customer support",
            business_type=tenant.business_type,
            business_description=tenant.description or "",
            operating_hours=tenant.operating_hours or "Contact us for hours",
            location=tenant.location or "",
            contact_phone=tenant.phone or "",
            personality_traits=personality["traits"],
            tone=personality["tone"]
        )
        
        # Add complexity-specific instructions
        if complexity == "complex":
            prompt += """

For complex requests, you can use these tools:
- search_products: Search the product catalog
- check_availability: Check appointment availability
- create_order: Create a new order
- get_order_status: Check existing order status
- get_branch_info: Get branch location and hours

When using tools, explain to the customer what you're doing.
Always confirm actions before executing them.
"""
        
        return prompt
    
    def build_user_prompt(self, message, context: Dict) -> str:
        """Build the user prompt with context."""
        
        prompt_parts = []
        
        # Add customer context
        if context.get("customer"):
            customer = context["customer"]
            prompt_parts.append(f"Customer: {customer.name} (returning customer, {customer.total_orders} orders)")
        else:
            prompt_parts.append("Customer: New customer")
        
        # Add conversation history
        if context.get("conversation_history"):
            prompt_parts.append("\nRecent conversation:")
            for msg in context["conversation_history"]:
                role = "Customer" if msg.direction == "inbound" else "Assistant"
                prompt_parts.append(f"{role}: {msg.content}")
        
        # Add relevant products (RAG results)
        if context.get("products"):
            prompt_parts.append("\nRelevant products:")
            for product in context["products"]:
                prompt_parts.append(
                    f"- {product.name}: KES {product.price} — {product.description[:100]}"
                )
        
        # Add active workflow context
        if context.get("active_workflow"):
            wf = context["active_workflow"]
            prompt_parts.append(f"\nActive workflow: {wf.type} (step: {wf.current_step})")
        
        # Add current message
        prompt_parts.append(f"\nCustomer's new message: \"{message.content}\"")
        
        return "\n".join(prompt_parts)
```

---

## 7. Communication Architecture

### 7.1 Unified Channel Architecture

All three messaging channels (WhatsApp, Instagram, Messenger) funnel through a single webhook endpoint and share the same processing pipeline. The platform abstracts channel differences at the edges.

```
┌─────────────────────────────────────────────────────────────────┐
│                    CHANNEL ABSTRCTION LAYER                      │
│                                                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│  │  WhatsApp    │  │  Instagram   │  │  Messenger   │         │
│  │  Adapter     │  │  Adapter     │  │  Adapter     │         │
│  │              │  │              │  │              │         │
│  │  • Phone IDs │  │  • IG SID    │  │  • PSID      │         │
│  │  • Templates │  │  • Icebreakers│  │  • Get Started│        │
│  │  • 24h rule  │  │  • Media URL │  │  • Persistent │        │
│  │  • Buttons   │  │  • Typing    │  │    Menu      │         │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘         │
│         │                 │                  │                  │
│         └─────────────────┼──────────────────┘                  │
│                           ▼                                     │
│              ┌──────────────────────┐                          │
│              │  UnifiedMessage      │                          │
│              │  Schema              │                          │
│              │                      │                          │
│              │  • platform          │                          │
│              │  • sender_id         │                          │
│              │  • recipient_id      │                          │
│              │  • content           │                          │
│              │  • message_type      │                          │
│              │  • media_url         │                          │
│              │  • raw_payload       │                          │
│              └──────────┬───────────┘                          │
│                         │                                       │
│                         ▼                                       │
│              ┌──────────────────────┐                          │
│              │  AI Router /         │                          │
│              │  Workflow Engine     │                          │
│              └──────────────────────┘                          │
└─────────────────────────────────────────────────────────────────┘
```

### 7.2 Real-Time Communication (Socket.IO)

```python
# app/api/realtime.py
"""
Socket.IO real-time communication for the dashboard.
Handles live message updates, typing indicators, and notifications.
"""

import socketio
from fastapi import FastAPI
from app.core.config import settings

# Create Socket.IO server with Redis adapter (for multi-instance)
sio = socketio.AsyncServer(
    async_mode="asgi",
    cors_allowed_origins=settings.ALLOWED_ORIGINS,
    client_manager=socketio.AsyncRedisManager(settings.REDIS_URL)
)

socket_app = socketio.ASGIApp(sio)


class RealtimeNamespace(socketio.AsyncNamespace):
    """Real-time events for the messaging dashboard."""
    
    async def on_connect(self, sid, environ):
        """Handle client connection — authenticate and join tenant room."""
        token = environ.get("HTTP_AUTHORIZATION", "")
        
        # Validate JWT
        tenant = await self._authenticate(token)
        if not tenant:
            raise ConnectionRefusedError("Authentication failed")
        
        # Store tenant info in session
        await sio.save_session(sid, {"tenant_id": tenant.id, "user_id": tenant.owner_id})
        
        # Join tenant-specific room
        room = f"tenant:{tenant.id}"
        await sio.enter_room(sid, room)
        
        print(f"Client {sid} connected to room {room}")
    
    async def on_disconnect(self, sid):
        """Handle client disconnection."""
        session = await sio.get_session(sid)
        room = f"tenant:{session.get('tenant_id')}"
        await sio.leave_room(sid, room)
        print(f"Client {sid} disconnected")
    
    async def on_join_conversation(self, sid, data):
        """Join a specific conversation room for real-time messaging."""
        conversation_id = data.get("conversation_id")
        room = f"conversation:{conversation_id}"
        await sio.enter_room(sid, room)
    
    async def on_leave_conversation(self, sid, data):
        """Leave a conversation room."""
        conversation_id = data.get("conversation_id")
        room = f"conversation:{conversation_id}"
        await sio.leave_room(sid, room)


sio.register_namespace(RealtimeNamespace("/dashboard"))


# ── Broadcast Functions (called from messaging handlers) ──

async def broadcast_new_message(tenant_id: str, conversation_id: str, message: dict):
    """Broadcast a new message to all dashboard clients for this tenant."""
    tenant_room = f"tenant:{tenant_id}"
    conv_room = f"conversation:{conversation_id}"
    
    await sio.emit("new_message", message, room=conv_room)
    await sio.emit("conversation_updated", {
        "conversation_id": conversation_id,
        "last_message": message
    }, room=tenant_room)


async def broadcast_typing_indicator(tenant_id: str, conversation_id: str, is_typing: bool):
    """Broadcast typing indicator."""
    conv_room = f"conversation:{conversation_id}"
    await sio.emit("typing", {"conversation_id": conversation_id, "is_typing": is_typing}, room=conv_room)


async def broadcast_notification(tenant_id: str, notification: dict):
    """Broadcast a notification to tenant dashboard."""
    tenant_room = f"tenant:{tenant_id}"
    await sio.emit("notification", notification, room=tenant_room)
```

---

## 8. Workflow Engine

### 8.1 State Machine Architecture

Business workflows (orders, bookings, deliveries) are modeled as finite state machines. Each workflow has states, transitions, and actions triggered on transition.

```
┌─────────────────────────────────────────────────────────────────────┐
│                    ORDER WORKFLOW STATE MACHINE                     │
│                                                                     │
│                    ┌──────────┐                                     │
│                    │  START   │                                     │
│                    └────┬─────┘                                     │
│                         │ Customer says "I want to order"           │
│                         ▼                                           │
│              ┌─────────────────────┐                               │
│              │    CART_BUILDING    │◄─────┐                        │
│              │  (selecting items)  │      │ Add more items         │
│              └──────────┬──────────┘      │                        │
│                         │ Customer confirms cart                    │
│                         ▼                                           │
│              ┌─────────────────────┐                               │
│              │   AWAITING_PAYMENT  │                               │
│              │  (M-Pesa STK Push)  │                               │
│              └──────────┬──────────┘                               │
│                         │ Payment callback received                 │
│                         ▼                                           │
│              ┌─────────────────────┐    ┌─────────────────────┐    │
│         ┌───▶│      PAID          │───▶│   PREPARING        │    │
│         │    │  (M-Pesa confirmed) │    │  (business prepares)│    │
│         │    └─────────────────────┘    └──────────┬──────────┘    │
│         │                                          │                │
│         │    Payment failed / timeout              ▼                │
│         │    ┌─────────────────────┐    ┌─────────────────────┐    │
│         └─── │   PAYMENT_FAILED   │    │   READY_FOR_PICKUP │    │
│              │  (retry or cancel)  │    │   or               │    │
│              └─────────────────────┘    │   OUT_FOR_DELIVERY │    │
│                                         └──────────┬──────────┘    │
│                                                    │                │
│                                                    ▼                │
│                                         ┌─────────────────────┐    │
│                                         │     COMPLETED      │    │
│                                         │  (picked up /      │    │
│                                         │   delivered)       │    │
│                                         └─────────────────────┘    │
│                                                                     │
│  At any state ──▶ CANCELLED (by customer or system)               │
└─────────────────────────────────────────────────────────────────────┘
```

### 8.2 Workflow Engine Implementation

```python
# app/services/workflow/engine.py
"""
Event-driven workflow engine.
Manages business process state machines (orders, bookings, deliveries).
"""

from enum import Enum
from typing import Dict, List, Optional, Callable
from dataclasses import dataclass, field
from datetime import datetime
import logging

logger = logging.getLogger(__name__)


# ── Order Workflow States ───────────────────────────────────

class OrderState(Enum):
    CART_BUILDING = "cart_building"
    AWAITING_PAYMENT = "awaiting_payment"
    PAID = "paid"
    PAYMENT_FAILED = "payment_failed"
    PREPARING = "preparing"
    READY_FOR_PICKUP = "ready_for_pickup"
    OUT_FOR_DELIVERY = "out_for_delivery"
    COMPLETED = "completed"
    CANCELLED = "cancelled"


class OrderEvent(Enum):
    ITEM_ADDED = "item_added"
    ITEM_REMOVED = "item_removed"
    CART_CONFIRMED = "cart_confirmed"
    PAYMENT_RECEIVED = "payment_received"
    PAYMENT_FAILED = "payment_failed"
    PAYMENT_TIMEOUT = "payment_timeout"
    PREPARATION_COMPLETE = "preparation_complete"
    DISPATCHED = "dispatched"
    PICKED_UP = "picked_up"
    DELIVERED = "delivered"
    CANCELLED = "cancelled"


# ── State Machine Definition ────────────────────────────────

TRANSITIONS = {
    OrderState.CART_BUILDING: {
        OrderEvent.ITEM_ADDED: OrderState.CART_BUILDING,
        OrderEvent.ITEM_REMOVED: OrderState.CART_BUILDING,
        OrderEvent.CART_CONFIRMED: OrderState.AWAITING_PAYMENT,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.AWAITING_PAYMENT: {
        OrderEvent.PAYMENT_RECEIVED: OrderState.PAID,
        OrderEvent.PAYMENT_FAILED: OrderState.PAYMENT_FAILED,
        OrderEvent.PAYMENT_TIMEOUT: OrderState.PAYMENT_FAILED,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.PAYMENT_FAILED: {
        OrderEvent.CART_CONFIRMED: OrderState.AWAITING_PAYMENT,  # Retry
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.PAID: {
        OrderEvent.PREPARATION_COMPLETE: OrderState.PREPARING,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.PREPARING: {
        OrderEvent.PREPARATION_COMPLETE: OrderState.READY_FOR_PICKUP,
        OrderEvent.DISPATCHED: OrderState.OUT_FOR_DELIVERY,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.READY_FOR_PICKUP: {
        OrderEvent.PICKED_UP: OrderState.COMPLETED,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.OUT_FOR_DELIVERY: {
        OrderEvent.DELIVERED: OrderState.COMPLETED,
        OrderEvent.CANCELLED: OrderState.CANCELLED,
    },
    OrderState.COMPLETED: {},
    OrderState.CANCELLED: {},
}


# ── Workflow Engine ─────────────────────────────────────────

@dataclass
class WorkflowInstance:
    """A running workflow instance."""
    id: str
    tenant_id: str
    customer_id: str
    workflow_type: str  # "order", "booking", "delivery"
    current_state: str
    context: Dict = field(default_factory=dict)
    history: List[Dict] = field(default_factory=list)
    created_at: datetime = field(default_factory=datetime.utcnow)
    updated_at: datetime = field(default_factory=datetime.utcnow)
    expires_at: Optional[datetime] = None


class WorkflowEngine:
    """
    Event-driven workflow engine.
    
    Each customer-tenant pair can have ONE active workflow at a time.
    New messages from the customer are routed to the active workflow
    rather than starting a new AI conversation.
    """
    
    def __init__(self):
        self.state_machines = {
            "order": {
                "states": OrderState,
                "events": OrderEvent,
                "transitions": TRANSITIONS,
            },
            # Add "booking", "delivery" similarly
        }
        self.action_handlers: Dict[str, Callable] = {}
    
    async def get_active(self, tenant_id: str, customer_id: str) -> Optional[WorkflowInstance]:
        """Get the active workflow for a customer."""
        # Query Redis for active workflow
        # Fallback to database
        from app.db.repositories.workflows import WorkflowRepository
        return await WorkflowRepository.get_active(tenant_id, customer_id)
    
    async def start_workflow(
        self,
        tenant_id: str,
        customer_id: str,
        workflow_type: str,
        context: Dict
    ) -> WorkflowInstance:
        """Start a new workflow."""
        
        # Cancel any existing workflow
        existing = await self.get_active(tenant_id, customer_id)
        if existing:
            await self.cancel_workflow(existing.id)
        
        # Create new workflow
        instance = WorkflowInstance(
            id=generate_uuid(),
            tenant_id=tenant_id,
            customer_id=customer_id,
            workflow_type=workflow_type,
            current_state=self._get_initial_state(workflow_type),
            context=context,
            expires_at=datetime.utcnow() + timedelta(hours=24)
        )
        
        await WorkflowRepository.create(instance)
        return instance
    
    async def handle_event(
        self,
        workflow_id: str,
        event: str,
        event_data: Dict
    ) -> Optional[WorkflowInstance]:
        """
        Process an event for a workflow.
        Returns updated workflow or None if event invalid.
        """
        
        workflow = await WorkflowRepository.get_by_id(workflow_id)
        if not workflow:
            return None
        
        sm = self.state_machines[workflow.workflow_type]
        current_state = sm["states"](workflow.current_state)
        event_enum = sm["events"](event)
        
        # Look up transition
        transitions = sm["transitions"].get(current_state, {})
        next_state = transitions.get(event_enum)
        
        if not next_state:
            logger.warning(
                f"Invalid transition: {current_state.value} + {event}"
            )
            return None
        
        # Apply transition
        workflow.current_state = next_state.value
        workflow.context.update(event_data)
        workflow.history.append({
            "event": event,
            "from_state": current_state.value,
            "to_state": next_state.value,
            "timestamp": datetime.utcnow().isoformat()
        })
        
        await WorkflowRepository.update(workflow)
        
        # Trigger actions for the new state
        await self._execute_state_actions(workflow)
        
        return workflow
    
    async def continue_workflow(self, workflow, message) -> Dict:
        """
        Continue a workflow with a new customer message.
        Maps the message to the appropriate event and handles it.
        """
        
        # Map message to event using AI or keyword matching
        event = self._map_message_to_event(workflow, message)
        
        if event:
            updated = await self.handle_event(workflow.id, event, {"message": message.content})
            if updated:
                return self._get_state_response(updated)
        
        # If no event mapping, get AI guidance for the current state
        return await self._get_state_guidance(workflow, message)
    
    async def _execute_state_actions(self, workflow: WorkflowInstance):
        """Execute actions associated with entering a new state."""
        
        state = workflow.current_state
        workflow_type = workflow.workflow_type
        
        action_key = f"{workflow_type}:{state}"
        handler = self.action_handlers.get(action_key)
        
        if handler:
            await handler(workflow)
        
        # Built-in state actions
        if state == OrderState.AWAITING_PAYMENT.value:
            await self._trigger_payment(workflow)
        elif state == OrderState.PAID.value:
            await self._notify_business(workflow, "New paid order")
        elif state == OrderState.READY_FOR_PICKUP.value:
            await self._send_customer_notification(workflow, "Your order is ready!")
        elif state == OrderState.OUT_FOR_DELIVERY.value:
            await self._send_delivery_notification(workflow)
    
    async def _trigger_payment(self, workflow: WorkflowInstance):
        """Trigger M-Pesa payment for an order."""
        from app.services.payments.mpesa import MpesaClient
        
        mpesa = MpesaClient()
        order_total = workflow.context.get("total_amount", 0)
        customer_phone = workflow.context.get("customer_phone")
        order_id = workflow.context.get("order_id")
        
        result = await mpesa.initiate_stk_push(
            phone_number=customer_phone,
            amount=order_total,
            account_reference=order_id
        )
        
        # Store checkout request ID for callback matching
        workflow.context["checkout_request_id"] = result.get("CheckoutRequestID")
        await WorkflowRepository.update(workflow)
    
    def _get_state_response(self, workflow: WorkflowInstance) -> Dict:
        """Generate a response message for the current state."""
        
        responses = {
            OrderState.CART_BUILDING.value: {
                "content": "Great! I've added that to your cart. What else would you like?",
                "type": "text",
                "buttons": [
                    {"id": "view_cart", "text": "View Cart"},
                    {"id": "checkout", "text": "Checkout"},
                    {"id": "add_more", "text": "Add More"}
                ]
            },
            OrderState.AWAITING_PAYMENT.value: {
                "content": "Perfect! I'm sending an M-Pesa payment request to your phone. Please enter your PIN to complete the payment.",
                "type": "text",
                "template": "payment_request",
                "template_params": [
                    workflow.context.get("customer_name", ""),
                    str(workflow.context.get("total_amount", 0)),
                    workflow.context.get("order_id", ""),
                    workflow.context.get("customer_phone", "")
                ]
            },
            OrderState.PAID.value: {
                "content": "Payment received! Your order is being prepared.",
                "type": "text"
            },
            OrderState.PAYMENT_FAILED.value: {
                "content": "The payment didn't go through. Would you like to try again?",
                "type": "text",
                "buttons": [
                    {"id": "retry_payment", "text": "Try Again"},
                    {"id": "cancel_order", "text": "Cancel Order"}
                ]
            },
        }
        
        return responses.get(
            workflow.current_state,
            {"content": "Thank you! We're processing your request.", "type": "text"}
        )
```

---

## 9. Spatial Intelligence (GIS)

### 9.1 PostGIS Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    SPATIAL INTELLIGENCE LAYER                    │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐│
│  │  PostGIS Database                                          ││
│  │                                                            ││
│  │  branches table (with geometry):                           ││
│  │  ┌──────────┬──────────┬────────────┬────────────────────┐││
│  │  │ id       │ name     │ tenant_id  │ location (POINT)   │││
│  │  │ UUID     │ text     │ UUID       │ SRID 4326          │││
│  │  └──────────┴──────────┴────────────┴────────────────────┘││
│  │                                                            ││
│  │  delivery_zones table (with geometry):                     ││
│  │  ┌──────────┬──────────┬────────────┬────────────────────┐││
│  │  │ id       │ name     │ tenant_id  │ zone (POLYGON)     │││
│  │  │ UUID     │ text     │ UUID       │ SRID 4326          │││
│  │  └──────────┴──────────┴────────────┴────────────────────┘││
│  │                                                            ││
│  └────────────────────────────────────────────────────────────┘│
│                                                                  │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│  │  Find Nearest│  │  In Zone?    │  │  Delivery    │         │
│  │  Branch      │  │  Check       │  │  Route       │         │
│  │              │  │              │  │  Estimate    │         │
│  │  SELECT id,  │  │  SELECT      │  │              │         │
│  │    name,     │  │  ST_Contains │  │  Generate    │         │
│  │    ST_Dist() │  │  (zone,      │  │  Google Maps │         │
│  │  FROM        │  │   point)     │  │  link        │         │
│  │  branches    │  │  FROM        │  │              │         │
│  │  ORDER BY    │  │  zones       │  │  Share rider │         │
│  │  location    │  │              │  │  location    │         │
│  └──────────────┘  └──────────────┘  └──────────────┘         │
└─────────────────────────────────────────────────────────────────┘
```

### 9.2 Spatial Queries

```sql
-- ================================================
-- POSTGIS SPATIAL QUERIES
-- ================================================

-- 1. Enable PostGIS extension
CREATE EXTENSION IF NOT EXISTS postgis;

-- 2. Branches table with geospatial data
CREATE TABLE branches (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    name VARCHAR(255) NOT NULL,
    address TEXT,
    phone VARCHAR(50),
    location GEOGRAPHY(POINT, 4326) NOT NULL,  -- WGS 84 (lat/lon)
    operating_hours JSONB DEFAULT '{}',
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- 3. Delivery zones table
CREATE TABLE delivery_zones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    tenant_id UUID NOT NULL REFERENCES tenants(id),
    branch_id UUID REFERENCES branches(id),
    name VARCHAR(255) NOT NULL,
    zone GEOGRAPHY(POLYGON, 4326) NOT NULL,
    delivery_fee DECIMAL(10,2) DEFAULT 0,
    min_order_amount DECIMAL(10,2) DEFAULT 0,
    estimated_delivery_time INTEGER DEFAULT 30,  -- minutes
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- 4. RLS policies
ALTER TABLE branches ENABLE ROW LEVEL SECURITY;
ALTER TABLE delivery_zones ENABLE ROW LEVEL SECURITY;

CREATE POLICY tenant_isolation ON branches
    USING (tenant_id = get_current_tenant_id());
CREATE POLICY tenant_isolation ON delivery_zones
    USING (tenant_id = get_current_tenant_id());

-- 5. Find nearest branches to customer location
CREATE OR REPLACE FUNCTION find_nearest_branches(
    p_tenant_id UUID,
    p_latitude DECIMAL,
    p_longitude DECIMAL,
    p_limit INTEGER DEFAULT 3
)
RETURNS TABLE (
    id UUID,
    name VARCHAR,
    address TEXT,
    phone VARCHAR,
    distance_meters FLOAT,
    estimated_minutes INTEGER
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        b.id,
        b.name,
        b.address,
        b.phone,
        ST_Distance(
            b.location::geography,
            ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography
        )::FLOAT as distance_meters,
        -- Rough estimate: 5 min per km in urban traffic
        GREATEST(5, (ST_Distance(
            b.location::geography,
            ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography
        ) / 1000 * 5)::INTEGER) as estimated_minutes
    FROM branches b
    WHERE b.tenant_id = p_tenant_id
      AND b.is_active = true
    ORDER BY b.location::geography <-> ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)::geography
    LIMIT p_limit;
END;
$$ LANGUAGE plpgsql;

-- 6. Check if point is inside delivery zone
CREATE OR REPLACE FUNCTION is_in_delivery_zone(
    p_tenant_id UUID,
    p_latitude DECIMAL,
    p_longitude DECIMAL
)
RETURNS TABLE (
    zone_id UUID,
    zone_name VARCHAR,
    branch_id UUID,
    branch_name VARCHAR,
    delivery_fee DECIMAL,
    estimated_time INTEGER,
    is_inside BOOLEAN
) AS $$
BEGIN
    RETURN QUERY
    SELECT 
        dz.id as zone_id,
        dz.name as zone_name,
        dz.branch_id,
        b.name as branch_name,
        dz.delivery_fee,
        dz.estimated_delivery_time as estimated_time,
        ST_Contains(
            dz.zone::geometry,
            ST_SetSRID(ST_MakePoint(p_longitude, p_latitude), 4326)
        ) as is_inside
    FROM delivery_zones dz
    JOIN branches b ON dz.branch_id = b.id
    WHERE dz.tenant_id = p_tenant_id
      AND dz.is_active = true;
END;
$$ LANGUAGE plpgsql;

-- 7. Spatial index for performance
CREATE INDEX idx_branches_location ON branches USING GIST(location);
CREATE INDEX idx_branches_tenant ON branches(tenant_id);
CREATE INDEX idx_delivery_zones_zone ON delivery_zones USING GIST(zone);
CREATE INDEX idx_delivery_zones_tenant ON delivery_zones(tenant_id);
```

---

## 10. Security Architecture

### 10.1 Security Layers

```
┌─────────────────────────────────────────────────────────────────┐
│  LAYER 1: NETWORK SECURITY                                       │
│  ├── Cloudflare WAF (OWASP rules, rate limiting, bot detection) │
│  ├── AWS Security Groups (port restrictions)                    │
│  ├── VPC isolation (database in private subnet)                 │
│  └── DDoS protection (Cloudflare Magic Transit)                 │
├─────────────────────────────────────────────────────────────────┤
│  LAYER 2: TRANSPORT SECURITY                                     │
│  ├── TLS 1.3 (all endpoints)                                    │
│  ├── Certificate pinning (M-Pesa callbacks)                     │
│  └── HSTS headers                                               │
├─────────────────────────────────────────────────────────────────┤
│  LAYER 3: APPLICATION SECURITY                                   │
│  ├── JWT token validation (RS256)                               │
│  ├── Input validation (Pydantic schemas)                        │
│  ├── SQL injection prevention (SQLAlchemy parameterized queries) │
│  ├── XSS protection (output encoding)                           │
│  ├── CSRF tokens (for dashboard)                                │
│  └── File upload validation (type, size, malware scan)          │
├─────────────────────────────────────────────────────────────────┤
│  LAYER 4: AI SECURITY                                            │
│  ├── Prompt injection detection (input sanitization)            │
│  ├── Output filtering (PII redaction)                           │
│  ├── Rate limiting per tenant (prevent AI cost attacks)         │
│  ├── Max token limits (prevent expensive requests)              │
│  └── Human-in-the-loop for financial decisions                  │
├─────────────────────────────────────────────────────────────────┤
│  LAYER 5: DATA SECURITY                                          │
│  ├── Row-Level Security (RLS) — tenant isolation                │
│  ├── Encryption at rest (AES-256)                               │
│  ├── Encryption in transit (TLS 1.3)                            │
│  ├── PII masking in logs                                        │
│  ├── Data retention policies (auto-delete old data)             │
│  └── Backup encryption                                          │
├─────────────────────────────────────────────────────────────────┤
│  LAYER 6: ACCESS CONTROL                                         │
│  ├── Role-Based Access Control (RBAC)                           │
│  ├── API key management (tenant-scoped keys)                    │
│  ├── Audit logging (all data access)                            │
│  └── Session management (short-lived tokens, revocation)        │
└─────────────────────────────────────────────────────────────────┘
```

### 10.2 Prompt Injection Protection

```python
# app/services/ai/security.py
"""
AI security layer.
Protects against prompt injection, data exfiltration, and misuse.
"""

import re
from typing import List, Tuple

# Known prompt injection patterns
INJECTION_PATTERNS = [
    r"ignore (all |your )?(previous |prior )?instructions",
    r"forget (all |your )?(previous |prior )?instructions",
    r"you are (now |no longer )",
    r"pretend (to be |you are |you're )",
    r"act as (if |though )?you (are |were )",
    r"system prompt",
    r"\.\s*</?instruction",
    r"\[system\]",
    r"\(system\)",
    r"new instructions:",
    r"override",
    r"disregard",
    r"DAN mode",
    r"jailbreak",
]

SENSITIVE_PATTERNS = [
    r"password\s*[:=]\s*\S+",
    r"api[_-]?key\s*[:=]\s*\S+",
    r"token\s*[:=]\s*\S+",
    r"secret\s*[:=]\s*\S+",
    r"\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b",  # Credit card
    r"\b\d{3}-\d{2}-\d{4}\b",  # SSN
]


class AISecurityFilter:
    """Filters and sanitizes AI inputs and outputs."""
    
    @classmethod
    def check_prompt_injection(cls, text: str) -> Tuple[bool, List[str]]:
        """
        Check if user input contains prompt injection attempts.
        
        Returns:
            (is_safe, detected_patterns)
        """
        text_lower = text.lower()
        detected = []
        
        for pattern in INJECTION_PATTERNS:
            if re.search(pattern, text_lower, re.IGNORECASE):
                detected.append(pattern)
        
        # Check for delimiter manipulation
        delimiter_count = text.count('"""') + text.count("'''") + text.count("---")
        if delimiter_count >= 2:
            detected.append("delimiter_manipulation")
        
        return len(detected) == 0, detected
    
    @classmethod
    def sanitize_input(cls, text: str) -> str:
        """Sanitize user input before sending to AI."""
        # Remove null bytes
        text = text.replace("\x00", "")
        
        # Escape XML-like tags that could confuse the model
        text = text.replace("<", "&lt;").replace(">", "&gt;")
        
        # Normalize Unicode
        text = text.encode("utf-8", "ignore").decode("utf-8")
        
        return text
    
    @classmethod
    def redact_sensitive_data(cls, text: str) -> str:
        """Redact sensitive data from AI output before sending to user."""
        
        # Redact phone numbers (except in Kenya format for business)
        # Redact email addresses
        text = re.sub(
            r"\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b",
            "[EMAIL REDACTED]",
            text
        )
        
        # Redact potential M-Pesa PINs (4-digit sequences in payment context)
        text = re.sub(
            r"(?i)(pin\s*[:=]?\s*)\d{4}",
            r"\1[PIN REDACTED]",
            text
        )
        
        return text
    
    @classmethod
    def validate_response(cls, response: str, max_length: int = 2000) -> str:
        """Validate and clean AI response before sending to user."""
        
        # Truncate if too long
        if len(response) > max_length:
            response = response[:max_length] + "..."
        
        # Redact any sensitive data the AI might have echoed
        response = cls.redact_sensitive_data(response)
        
        # Ensure no raw system prompt leaked
        if "system prompt" in response.lower() or "instructions:" in response.lower():
            # Potential leak — replace with generic message
            return "I'm here to help! What can I do for you today?"
        
        return response
```

---

## 11. Scaling Strategy

### 11.1 Horizontal Scaling Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                      SCALING ARCHITECTURE                        │
│                                                                  │
│   ┌─────────────┐                                                │
│   │ Cloudflare  │  DNS + Load Balancing                         │
│   │             │  ├ datamonks.ai → US East                    │
│   │             │  ├ ke.datamonks.ai → Nairobi (future)        │
│   └──────┬──────┘                                                │
│          │                                                        │
│          ▼                                                        │
│   ┌─────────────┐                                                │
│   │   Nginx     │  Reverse Proxy + SSL                           │
│   │  (2 nodes)  │  ├ Rate limiting                               │
│   └──────┬──────┘  ├ Static file serving                         │
│          │         └ Health checks                                │
│          ▼                                                        │
│   ┌──────────────────────────────────────────────┐               │
│   │           AWS ECS Fargate Cluster            │               │
│   │                                              │               │
│   │  ┌────────────┐  ┌────────────┐              │               │
│   │  │ FastAPI #1 │  │ FastAPI #2 │  + Auto-scale │               │
│   │  │ (webhook)  │  │ (webhook)  │    2-20     │               │
│   │  └────────────┘  └────────────┘   instances  │               │
│   │                                              │               │
│   │  Scaling triggers:                           │               │
│   │  ├ CPU > 70% → Add instance                 │               │
│   │  ├ Memory > 80% → Add instance              │               │
│   │  ├ Request queue > 100 → Add instance       │               │
│   │  ├ Idle 5 min → Remove instance             │               │
│   │                                              │               │
│   └──────────────────────────────────────────────┘               │
│                                                                  │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│   │ Celery Worker │  │ Celery Worker │  │ Celery Worker │         │
│   │  (AI tasks)  │  │  (notifications)│  │  (analytics) │         │
│   │  3-10 nodes   │  │  2-5 nodes     │  │  1-3 nodes   │         │
│   └──────────────┘  └──────────────┘  └──────────────┘         │
│                                                                  │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│   │  RDS Primary  │  │  RDS Replica  │  │  ElastiCache │         │
│   │  (writes)    │  │  (reads)      │  │  Redis       │         │
│   │              │  │  (2 replicas) │  │  Cluster     │         │
│   └──────────────┘  └──────────────┘  └──────────────┘         │
└─────────────────────────────────────────────────────────────────┘
```

### 11.2 Caching Strategy

| Cache Layer | Technology | TTL | Use Case |
|------------|-----------|-----|----------|
| **Edge** | Cloudflare | 1 hour | Static assets, API docs |
| **Application** | Redis | 5 min | Tenant config, feature flags |
| **Session** | Redis | 24 hours | User sessions, auth tokens |
| **AI Context** | Redis | 1 hour | Conversation history summaries |
| **Rate Limit** | Redis | 1 min | Per-tenant request counters |
| **Geo** | Redis | 24 hours | Branch locations, delivery zones |
| **Database** | PostgreSQL | - | Query plan cache (automatic) |

### 11.3 Celery Worker Scaling

```python
# celeryconfig.py
"""
Celery configuration with priority queues.
Different tasks have different scaling requirements.
"""

from celery import Celery
from kombu import Queue, Exchange

app = Celery("datamonks")

# ── Queue Configuration ────────────────────────────────────

# Priority queues (high to low)
app.conf.task_queues = (
    Queue("webhooks", Exchange("webhooks"), routing_key="webhooks", queue_arguments={"x-max-priority": 10}),
    Queue("ai_response", Exchange("ai"), routing_key="ai.response", queue_arguments={"x-max-priority": 10}),
    Queue("payments", Exchange("payments"), routing_key="payments", queue_arguments={"x-max-priority": 10}),
    Queue("notifications", Exchange("notifications"), routing_key="notifications", queue_arguments={"x-max-priority": 5}),
    Queue("analytics", Exchange("analytics"), routing_key="analytics", queue_arguments={"x-max-priority": 1}),
    Queue("embeddings", Exchange("embeddings"), routing_key="embeddings", queue_arguments={"x-max-priority": 1}),
    Queue("default", Exchange("default"), routing_key="default"),
)

# Route tasks to appropriate queues
app.conf.task_routes = {
    "app.tasks.webhooks.*": {"queue": "webhooks"},
    "app.tasks.ai.*": {"queue": "ai_response"},
    "app.tasks.payments.*": {"queue": "payments"},
    "app.tasks.notifications.*": {"queue": "notifications"},
    "app.tasks.analytics.*": {"queue": "analytics"},
    "app.tasks.embeddings.*": {"queue": "embeddings"},
}

# Worker pool configuration
app.conf.worker_prefetch_multiplier = 1  # Fair task distribution
app.conf.task_acks_late = True  # Acknowledge after completion
app.conf.task_reject_on_worker_lost = True  # Requeue if worker crashes

# Result backend
app.conf.result_backend = "redis://redis:6379/1"
app.conf.result_expires = 3600  # 1 hour
```

---

## 12. Disaster Recovery

### 12.1 Backup Strategy

| Component | Frequency | Retention | Method |
|-----------|-----------|-----------|--------|
| **PostgreSQL** | Hourly (WAL) | 30 days | RDS automated backups + manual snapshots |
| **PostgreSQL** | Daily (full) | 90 days | pg_dump to S3 |
| **Redis** | Daily | 7 days | RDB snapshots |
| **S3 Media** | Continuous | Versioned | S3 versioning + cross-region replication |
| **Config/Secrets** | On change | 90 versions | AWS Secrets Manager versioning |

### 12.2 Failover Procedures

```
┌─────────────────────────────────────────────────────────────────┐
│                    DISASTER RECOVERY PLAN                        │
│                                                                  │
│  SCENARIO 1: Database Primary Failure                          │
│  ├── Detection: Health check fails (30s)                       │
│  ├── Action: Promote RDS read replica to primary (2-5 min)     │
│  └── Impact: Read-only for 2-5 min, no data loss               │
│                                                                  │
│  SCENARIO 2: Full Region Failure                               │
│  ├── Detection: Multi-region health checks fail                │
│  ├── Action: Route traffic to DR region (Cloudflare)           │
│  ├── Database: Restore from cross-region snapshot (30 min)     │
│  └── Impact: 30 min downtime, RPO = 1 hour                     │
│                                                                  │
│  SCENARIO 3: AI Service Failure (Anthropic API down)           │
│  ├── Detection: API timeout / 5xx errors                       │
│  ├── Action:                                                    │
│  │   1. Switch to deterministic responses (templates)          │
│  │   2. Queue AI tasks for retry                                │
│  │   3. Notify engineering team                                 │
│  └── Impact: Degraded experience, no data loss                 │
│                                                                  │
│  SCENARIO 4: M-Pesa API Failure                                │
│  ├── Detection: STK push timeout                               │
│  ├── Action:                                                    │
│  │   1. Switch to "pay on delivery" option                     │
│  │   2. Queue payment for retry                                 │
│  │   3. Notify affected customers                               │
│  └── Impact: Payment delay, orders can still be placed         │
└─────────────────────────────────────────────────────────────────┘
```

### 12.3 Graceful Degradation

```python
# app/services/degradation.py
"""
Graceful degradation handlers.
When external services fail, the platform continues operating
with reduced functionality rather than complete failure.
"""

class DegradationMode:
    """Tracks and manages system degradation states."""
    
    DEGRADATION_LEVELS = {
        "normal": {},
        "ai_degraded": {
            "ai_router": "use_simple_classifier",
            "response_generation": "use_templates",
            "rag_search": "disabled"
        },
        "ai_offline": {
            "ai_router": "disabled",
            "response_generation": "templates_only",
            "rag_search": "disabled"
        },
        "payments_degraded": {
            "mpesa": "queue_for_retry",
            "fallback": "cod_only"  # Cash on delivery
        },
        "major_outage": {
            "ai": "disabled",
            "payments": "cod_only",
            "notifications": "queue_all",
            "response": "static_templates"
        }
    }
    
    @classmethod
    async def get_current_mode(cls) -> str:
        """Check current degradation level from health checks."""
        # Check AI health
        ai_healthy = await cls._check_ai_health()
        # Check M-Pesa health
        mpesa_healthy = await cls._check_mpesa_health()
        # Check database health
        db_healthy = await cls._check_db_health()
        
        if not db_healthy:
            return "critical"  # Full outage
        if not ai_healthy and not mpesa_healthy:
            return "major_outage"
        if not ai_healthy:
            return "ai_offline"
        if not mpesa_healthy:
            return "payments_degraded"
        if (await cls._check_ai_latency()) > 5000:  # 5 seconds
            return "ai_degraded"
        
        return "normal"
```

---

## 13. Integration Points

### 13.1 Integration Map

```
┌──────────────────────────────────────────────────────────────────────┐
│                        INTEGRATION POINTS                             │
│                                                                       │
│  CURRENT INTEGRATIONS                                                 │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐   │
│  │  Meta Cloud API  │  │  M-Pesa Daraja   │  │  Anthropic       │   │
│  │                  │  │  API             │  │  Claude API      │   │
│  │  WhatsApp        │  │                  │  │                  │   │
│  │  Instagram       │  │  STK Push        │  │  Haiku           │   │
│  │  Messenger       │  │  C2B             │  │  Sonnet          │   │
│  │                  │  │  Transaction     │  │  Tool Use        │   │
│  │  Status: LIVE    │  │  Query           │  │  Status: LIVE    │   │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘   │
│                                                                       │
│  PLANNED INTEGRATIONS                                                 │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐   │
│  │  Google Calendar │  │  Sendy/Lori      │  │  Stripe          │   │
│  │                  │  │  (Delivery)      │  │  (Cards)         │   │
│  │  Booking sync    │  │                  │  │                  │   │
│  │  Availability    │  │  Rider dispatch  │  │  Card payments   │   │
│  │                  │  │  Tracking        │  │  Subscriptions   │   │
│  │  Status: Q2 2025 │  │  Status: Q2 2025 │  │  Status: Q3 2025 │   │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘   │
│                                                                       │
│  FUTURE INTEGRATIONS                                                  │
│  ┌──────────────────┐  ┌──────────────────┐  ┌──────────────────┐   │
│  │  Flutterwave     │  │  Twilio          │  │  OpenAI          │   │
│  │  (Multi-currency)│  │  (SMS Fallback)  │  │  Whisper         │   │
│  │                  │  │                  │  │  (Voice)         │   │
│  │  Status: Q3 2025 │  │  Status: Q3 2025 │  │  Status: Q4 2025 │   │
│  └──────────────────┘  └──────────────────┘  └──────────────────┘   │
└──────────────────────────────────────────────────────────────────────┘
```

### 13.2 M-Pesa Integration Detail

See the full M-Pesa implementation in [01-META-DEVELOPER-PLATFORM-SETUP.md](01-META-DEVELOPER-PLATFORM-SETUP.md), Section 16.2.

---

## 14. Performance Considerations

### 14.1 Latency Budgets

| Operation | Target (p50) | Target (p95) | Target (p99) | Optimization |
|-----------|-------------|-------------|-------------|-------------|
| Webhook ACK | 50ms | 100ms | 200ms | Async processing, DB batch writes |
| Intent Classification | 800ms | 1.5s | 3s | Haiku, cached prompts |
| AI Response (Haiku) | 1.5s | 3s | 5s | Connection pooling, prompt optimization |
| AI Response (Sonnet) | 3s | 6s | 10s | Streaming responses |
| Product Search (RAG) | 100ms | 200ms | 500ms | pgvector HNSW index |
| Database Query | 10ms | 50ms | 100ms | Connection pool, query optimization |
| M-Pesa STK Push | 2s | 5s | 10s | Async, non-blocking |
| M-Pesa Callback | 500ms | 1s | 2s | Pre-computed responses |
| Full Response (automation) | 500ms | 1s | 2s | Template-based |
| Full Response (AI) | 3s | 6s | 10s | Streaming, typing indicators |

### 14.2 AI Token Economy

```
┌─────────────────────────────────────────────────────────────────┐
│                    AI COST OPTIMIZATION                          │
│                                                                  │
│  Monthly Projections (1,000 tenants, 10K messages/day each):   │
│                                                                  │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │  Stage 1: Intent Classification                          │   │
│  │  ├ Model: Haiku                                          │   │
│  │  ├ Messages: 10M/day × 30 = 300M/month                   │   │
│  │  ├ Avg tokens/call: 500 input, 100 output                │   │
│  │  ├ Cost: 300M × (500 × $0.25/M + 100 × $1.25/M)        │   │
│  │  └ Monthly: $75,000                                      │   │
│  │                                                          │   │
│  │  Stage 2: Response Generation                            │   │
│  │  ├ 70% automation (no AI cost)                           │   │
│  │  ├ 25% Haiku: 75M messages/month                         │   │
│  │  │  Cost: 75M × (1000 × $0.25/M + 300 × $1.25/M)        │   │
│  │ │  = $46,875/month                                       │   │
│  │  ├ 5% Sonnet: 15M messages/month                         │   │
│  │  │  Cost: 15M × (2000 × $3/M + 500 × $15/M)              │   │
│  │ │  = $202,500/month                                      │   │
│  │  └ Total AI: ~$324,375/month                             │   │
│  │                                                          │   │
│  │  OPTIMIZATION STRATEGIES:                                │   │
│  │  ├ Cache common responses (Redis) — saves 30%           │   │
│  │  ├ Prompt compression — saves 20% input tokens          │   │
│  │  ├ Batch non-urgent AI calls — off-peak pricing         │   │
│  │  ├ Haiku for 90% (vs current 95%) — saves 40%           │   │
│  │  └ Template responses for FAQs — saves 50%              │   │
│  │                                                          │   │
│  │  OPTIMIZED TOTAL: ~$130,000/month (60% savings)         │   │
│  └──────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────┘
```

### 14.3 Query Optimization

```sql
-- Essential indexes for performance

-- Messages (most queried table)
CREATE INDEX CONCURRENTLY idx_messages_tenant_created 
    ON messages(tenant_id, created_at DESC);
CREATE INDEX CONCURRENTLY idx_messages_conversation 
    ON messages(conversation_id, created_at DESC);
CREATE INDEX CONCURRENTLY idx_messages_customer 
    ON messages(tenant_id, sender_id, created_at DESC);

-- Conversations
CREATE INDEX CONCURRENTLY idx_conversations_tenant_status 
    ON conversations(tenant_id, status, updated_at DESC);
CREATE INDEX CONCURRENTLY idx_conversations_customer 
    ON conversations(tenant_id, customer_id, updated_at DESC);

-- Orders
CREATE INDEX CONCURRENTLY idx_orders_tenant_status 
    ON orders(tenant_id, status, created_at DESC);
CREATE INDEX CONCURRENTLY idx_orders_customer 
    ON orders(tenant_id, customer_id, created_at DESC);

-- Products (with vector search)
CREATE INDEX CONCURRENTLY idx_products_tenant_active 
    ON products(tenant_id, is_active);
CREATE INDEX CONCURRENTLY idx_products_category 
    ON products(tenant_id, category_id);

-- pgvector HNSW index for similarity search
CREATE INDEX CONCURRENTLY idx_products_embedding_hnsw 
    ON products USING hnsw (embedding vector_cosine_ops)
    WITH (m = 16, ef_construction = 64);

-- Partial index for active workflows
CREATE INDEX CONCURRENTLY idx_workflows_active 
    ON workflows(tenant_id, customer_id, status) 
    WHERE status = 'active';
```

---

> **Next Document:** [03-EIGHT-WEEK-MVP-ROADMAP.md](03-EIGHT-WEEK-MVP-ROADMAP.md) — Detailed 8-week implementation timeline with daily tasks.
