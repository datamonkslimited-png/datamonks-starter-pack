# DataMonks AI Business Assistant Platform

> **Starter Execution Pack v2.0** — Multi-tenant, multi-channel AI-powered business operating platform for African SMEs. Now with 5 business templates + 3 deployment platforms + complete 3rd-party setup guides.

---

## What's Inside This Pack

This starter pack contains everything you need to build and deploy the DataMonks AI platform — a conversational commerce and operations infrastructure that lets African SMEs deploy AI assistants on WhatsApp, Instagram DM, and Messenger.

### Pack Contents

| # | Component | Files | Description |
|---|-----------|-------|-------------|
| 1 | **Docker Infrastructure** | 9 | Full Docker Compose (PostgreSQL + PostGIS + Redis + FastAPI + Next.js + Celery + Nginx) |
| 2 | **Database Schema + RLS** | 7 | 29 tables, full RLS policies, PostGIS spatial setup, seed data |
| 3 | **FastAPI Backend** | 45 | Complete API — webhooks, AI router, M-Pesa, tools, services, tasks |
| 4 | **Next.js Dashboard** | 48 | Real-time inbox, orders, bookings, analytics, AI settings, billing |
| 5 | **Business Templates** | 7 | Bakery, Salon, Safari, Retail, Pharmacy + AI prompts + guide |
| 6 | **Deployment Configs** | 10 | Render, Railway, AWS (Terraform), GitHub Actions, Celery Dockerfile |
| 7 | **Documentation** | 10 | Setup guides, architecture, roadmap, prompts, troubleshooting |

**Total: 148+ files** ready to run, customize, and deploy.

---

## Quick Start (5 minutes)

### Prerequisites
- [Docker](https://docs.docker.com/get-docker/) + Docker Compose
- [Node.js 20+](https://nodejs.org/) (for local frontend dev)
- [Python 3.11+](https://python.org/) (for local backend dev)
- [ngrok](https://ngrok.com/) (for Meta webhook development)

### 1. Clone and Configure

```bash
git clone <your-repo> datamonks
cd datamonks

# Copy environment variables
cp .env.example .env

# Edit .env with your keys:
# - PostgreSQL credentials
# - Redis password
# - Anthropic API key (get from https://console.anthropic.com)
# - Meta app credentials (see docs/01-META-DEVELOPER-PLATFORM-SETUP.md)
# - JWT secret (generate with: openssl rand -hex 32)
nano .env
```

### 2. Start All Services

```bash
# Build everything
make build

# Start all services
make up

# Check health
make health
```

Services will be available at:
| Service | URL |
|---------|-----|
| Main App (via Nginx) | http://localhost |
| API Documentation | http://localhost:8000/docs |
| Frontend Dev | http://localhost:3000 |
| Backend API | http://localhost:8000 |

### 3. Initialize Database

```bash
# Run migrations
make migrate

# Seed with demo data
make seed
```

### 4. Connect Meta (WhatsApp)

Follow the step-by-step guide in `docs/01-META-DEVELOPER-PLATFORM-SETUP.md` to:
1. Create your Meta app
2. Configure webhooks (use ngrok for local dev)
3. Send your first test message

### 5. Start Building

Use the AI prompts in `docs/04-AI-AGENT-PROMPTS.md` with Cursor, Kimi, or Claude to accelerate development.

---

## Project Structure

```
datamonks-starter-pack/
|-- docker-compose.yml           # All services orchestration
|-- .env.example                 # Environment variables template
|-- Makefile                     # Common commands (make build, make up, etc.)
|
|-- backend/                     # FastAPI Python backend
|   |-- requirements.txt
|   |-- alembic.ini              # Database migrations config
|   |-- app/
|   |   |-- main.py              # FastAPI app entry point
|   |   |-- core/                # Config, database, security, Redis, events
|   |   |-- models/              # SQLAlchemy models (all 15+ models)
|   |   |-- routers/             # API endpoints (webhooks, AI, orders, etc.)
|   |   |-- services/            # Business logic (AI router, messaging, M-Pesa)
|   |   |-- tasks/               # Celery background jobs
|   |   |-- tools/               # AI callable tools (catalog, booking, branch, payment)
|
|-- frontend/                    # Next.js 14 dashboard
|   |-- package.json
|   |-- next.config.js
|   |-- tailwind.config.ts
|   |-- app/                     # App Router pages
|   |   |-- layout.tsx           # Root layout with theme/socket providers
|   |   |-- login/page.tsx       # Auth login
|   |   |-- dashboard/
|   |   |   |-- layout.tsx       # Dashboard shell with sidebar
|   |   |   |-- inbox/page.tsx   # Real-time messaging inbox
|   |   |   |-- orders/page.tsx  # Order management
|   |   |   |-- bookings/page.tsx # Appointment calendar
|   |   |   |-- analytics/page.tsx # Revenue & AI usage charts
|   |   |   |-- ai-settings/page.tsx # AI personality config
|   |   |   |-- billing/page.tsx  # Subscription & feature management
|   |   |-- globals.css
|   |-- components/              # UI components (sidebar, chat, mobile nav)
|   |   |-- ui/                  # shadcn/ui primitives
|   |-- hooks/                   # React hooks (auth, socket, conversations)
|   |-- lib/                     # API client, socket client, utilities
|   |-- types/                   # TypeScript type definitions
|
|-- database/                    # PostgreSQL schema & policies
|   |-- 001_extensions.sql      # Enable PostGIS, pgvector, uuid-ossp
|   |-- 002_schema.sql           # All 29 tables with indexes & constraints
|   |-- 003_rls_policies.sql     # Row-Level Security for tenant isolation
|   |-- 004_spatial_setup.sql    # PostGIS functions & spatial indexes
|   |-- 005_functions.sql        # Helper functions, triggers, audit
|   |-- 006_seed.sql             # Demo data (tenant, branches, products, customers)
|   |-- TENANT_ISOLATION_GUIDE.md # Complete RLS guide
|
|-- infrastructure/              # Docker files & deployment configs
|   |-- Dockerfile.backend
|   |-- Dockerfile.frontend
|   |-- Dockerfile.nginx
|   |-- Dockerfile.postgres
|   |-- nginx.conf                # Production reverse proxy
|   |-- healthcheck.sh            # Service health checks
|
|-- templates/                   # 5 Pre-built business templates
|   |-- 01_bakery_template.sql
|   |-- 02_salon_template.sql
|   |-- 03_safari_template.sql
|   |-- 04_retail_template.sql
|   |-- 05_pharmacy_template.sql
|   |-- ai_prompts.py            # AI system prompts for all 5 templates
|   |-- README.md                # How to apply and customize templates
|
|-- deployment/                  # Production deployment configs
|   |-- render.yaml              # Render.com (recommended for MVP)
|   |-- railway.json             # Railway.app
|   |-- github-actions.yml       # CI/CD pipeline
|   |-- Dockerfile.celery        # Dedicated Celery worker image
|   |-- aws-terraform/           # AWS infrastructure (full production)
|   |   |-- main.tf              # VPC, ECS, RDS, ElastiCache, ALB, S3
|   |   |-- variables.tf
|   |   |-- outputs.tf
|   |   |-- terraform.tfvars.example
|   |   |-- userdata.sh
|   |-- DEPLOYMENT_GUIDE.md      # Platform comparison + step-by-step guide
|
|-- docs/                        # Complete documentation
    |-- 01-META-DEVELOPER-PLATFORM-SETUP.md
    |-- 02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md
    |-- 03-EIGHT-WEEK-MVP-ROADMAP.md
    |-- 04-AI-AGENT-PROMPTS.md
    |-- 05-RAG-SETUP-GUIDE.md
    |-- 06-DEPLOYMENT-GUIDE.md
    |-- 07-TROUBLESHOOTING.md
    |-- 08-THIRD-PARTY-SETUP-GUIDE.md
    |-- 09-DEPLOY-AND-TEST.md
    |-- 10-META-VERIFICATION-WAITLIST.md
```

---

## Architecture Overview

```
Client Channels          Dashboard            Infrastructure
-------------            ---------            -------------
WhatsApp                    |                        |
Instagram DM  ------>  Next.js  <----->  Nginx  <----->  FastAPI API
Messenger                   |                        |         |
                            |                        |    +--------+--------+
                            |                        |    |                 |
                            |                   PostgreSQL  +  Redis  +  Celery
                            |                   (PostGIS)   (Cache/   (Workers/
                            |                   (pgvector)  Queues)   Scheduler)
                            |                        |
                            |                        v
                       Socket.IO  <-------------  AI Router
                       (Real-time)              (Haiku / Sonnet)
                                                  |
                                            +-----+-----+
                                            |     |     |
                                        Tools  RAG   M-Pesa
                                        (6)   (Search) (Daraja)
```

### Key Design Principles

1. **Deterministic Core + Intelligent Edge** — Backend guarantees correctness; AI improves engagement
2. **Multi-Tenant Isolation** — PostgreSQL RLS ensures every tenant only sees their data
3. **3-Stage AI Router** — Automation (zero cost) → Haiku (light) → Sonnet (heavy reasoning)
4. **Event-Driven** — Celery + Redis for async workflows, reminders, follow-ups
5. **Spatial Awareness** — PostGIS for branch management, delivery zones, nearest-location queries
6. **Graceful Degradation** — If AI fails, automation works. If subscription lapses, human communication stays alive.

---

## Core Features

### AI Assistant Capabilities
- Multilingual conversations (English, Kiswahili, Sheng)
- Product recommendations with RAG (Retrieval-Augmented Generation)
- Order taking with cart management
- Appointment booking with availability checking
- M-Pesa payment integration (STK Push)
- Human handoff with context preservation
- Automated follow-ups and reminders
- Delivery coordination with location links

### 5 Pre-Built Business Templates
Each template includes ready-to-use SQL seed data, AI system prompts, and feature configs:

| Template | Business Type | Key Features |
|----------|--------------|-------------|
| **Bakery** | Cakes, pastries, bread | Custom orders, flavors/sizes, delivery scheduling |
| **Salon/Spa** | Hair, nails, massage, spa | Appointment booking, service menu, stylist assignment |
| **Safari/Travel** | Tours, safaris, packages | Package recommendations, itinerary building, lead qualification |
| **Generic Retail** | Electronics, fashion, hardware | Product catalog, inventory, promotions, bulk orders |
| **Pharmacy** | GoodLife-style pharmacy | Prescription handling, OTC guidance, pharmacist handoff, stock checking |

Apply a template in 30 seconds: `psql -d datamonks -f templates/01_bakery_template.sql`

### Business Dashboard
- Real-time omnichannel inbox (WhatsApp + IG + Messenger)
- Order management with status workflow
- Booking calendar
- Revenue & AI usage analytics
- AI personality & behavior configuration
- Subscription & feature billing
- Multi-branch management

### Multi-Tenant SaaS
- 4 subscription tiers (Starter, Growth, Business, Enterprise)
- Dynamic feature add-ons with real-time price calculation
- AI token budgeting per tenant
- Row-Level Security (RLS) at database level
- Tenant onboarding wizard (15-minute setup goal)
- Graceful subscription failure handling

---

## Technology Stack

| Layer | Technology | Purpose |
|-------|------------|---------|
| **Backend** | FastAPI (Python 3.11) | Async API server |
| **AI** | Anthropic Claude (Haiku + Sonnet) | Conversational intelligence |
| **AI Orchestration** | LangChain | Tool calling, prompt management |
| **Database** | PostgreSQL 16 + PostGIS + pgvector | Relational + Spatial + Vector |
| **Cache/Queue** | Redis 7 | Sessions, caching, message broker |
| **Tasks** | Celery + Celery Beat | Background jobs, scheduled tasks |
| **Frontend** | Next.js 14 + TypeScript + Tailwind | Dashboard |
| **UI Components** | shadcn/ui | Accessible, customizable components |
| **Charts** | Recharts | Analytics visualizations |
| **Real-time** | Socket.IO | Live inbox updates |
| **Auth** | JWT + bcrypt | Authentication & authorization |
| **Payments** | M-Pesa Daraja API | Mobile money (Kenya) |
| **Messaging** | Meta Cloud API | WhatsApp, Instagram, Messenger |
| **Storage** | AWS S3 / Cloudflare R2 | Files, images, receipts |
| **Container** | Docker + Docker Compose | Local development |
| **Reverse Proxy** | Nginx | Routing, SSL, compression |

---

## Make Commands

```bash
make build          # Build all Docker images
make up             # Start all services
make down           # Stop all services
make logs           # View logs from all services
make logs-backend   # View backend logs only
make logs-frontend  # View frontend logs only
make migrate        # Run database migrations
make seed           # Seed database with demo data
make shell          # Open backend shell
make test           # Run test suite
make clean          # Remove all containers and volumes
make health         # Check service health
make db-backup      # Backup PostgreSQL database
make status         # Show running services status
```

---

## 8-Week MVP Roadmap

| Week | Focus | Key Deliverables |
|------|-------|-----------------|
| **W1** | Meta Integration & Webhooks | WhatsApp sandbox, webhook verification, message echo |
| **W2** | Multi-Tenant Core | PostgreSQL schema, RLS policies, JWT auth, tenant onboarding |
| **W3** | AI Router & Prompts | 3-stage AI router, prompt system, tool calling |
| **W4** | RAG & Catalog | Product catalog, embeddings, semantic search |
| **W5** | Commerce Workflows | Cart, orders, M-Pesa integration |
| **W6** | Spatial Intelligence | PostGIS branches, delivery zones, nearest search |
| **W7** | Frontend Dashboard | Real-time inbox, orders, bookings, analytics |
| **W8** | Deploy & Optimize | Caching, testing, production deployment |

See `docs/03-EIGHT-WEEK-MVP-ROADMAP.md` for day-by-day breakdown.

---

## AI Agent Prompts

Use the prompts in `docs/04-AI-AGENT-PROMPTS.md` to accelerate development with:
- **Cursor** — Code generation and refactoring
- **Kimi** — Complex multi-file changes
- **Claude** — Architecture decisions and debugging
- **v0** — UI component generation

Categories: Database, Backend, Frontend, AI/Prompt Engineering, DevOps, Infrastructure

---

## Documentation Index

| # | Document | What's Covered |
|---|----------|---------------|
| 1 | `docs/01-META-DEVELOPER-PLATFORM-SETUP.md` | Complete Meta app setup, webhook configuration, message templates |
| 2 | `docs/02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md` | Full system architecture, security model, scaling strategy |
| 3 | `docs/03-EIGHT-WEEK-MVP-ROADMAP.md` | Day-by-day implementation plan with deliverables |
| 4 | `docs/04-AI-AGENT-PROMPTS.md` | 20+ copy-paste prompts for Cursor, Kimi, Claude, v0 |
| 5 | `docs/05-RAG-SETUP-GUIDE.md` | pgvector setup, embedding generation, hybrid search |
| 6 | `docs/06-DEPLOYMENT-GUIDE.md` | Docker local, Render staging, AWS production with Terraform |
| 7 | `docs/07-TROUBLESHOOTING.md` | Common issues, diagnostic scripts, emergency procedures |
| 8 | `docs/08-THIRD-PARTY-SETUP-GUIDE.md` | Meta, M-Pesa, Anthropic, Cloudflare, AWS — all with code |
| 9 | `docs/09-DEPLOY-AND-TEST.md` | Local dev, database setup, testing, production deployment |
| 10 | `docs/10-META-VERIFICATION-WAITLIST.md` | What to do while waiting for Meta verification |

## Deployment Options

| Platform | Best For | Setup Time | Monthly Cost (MVP) |
|----------|----------|-----------|-------------------|
| **Render.com** | MVP, quick launch | 10 min | $25-45 |
| **Railway.app** | Alternative MVP | 15 min | $30-60 |
| **AWS (Terraform)** | Production scale | 2-4 hours | $150-200 |

MVP recommendation: Start with **Render**, migrate to **AWS** when scaling.

See `deployment/DEPLOYMENT_GUIDE.md` for full platform comparison.

---

## Environment Variables

Copy `.env.example` to `.env` and fill in your values:

| Category | Key Variables |
|----------|--------------|
| **Database** | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_DB`, `DATABASE_URL` |
| **Redis** | `REDIS_URL`, `REDIS_PASSWORD` |
| **JWT** | `JWT_SECRET`, `JWT_ALGORITHM`, `JWT_EXPIRATION_HOURS` |
| **Meta/WhatsApp** | `META_APP_SECRET`, `META_VERIFY_TOKEN`, `META_ACCESS_TOKEN`, `WHATSAPP_PHONE_NUMBER_ID` |
| **AI/Claude** | `ANTHROPIC_API_KEY`, `AI_ROUTER_DEFAULT_MODEL` |
| **M-Pesa** | `MPESA_CONSUMER_KEY`, `MPESA_CONSUMER_SECRET`, `MPESA_PASSKEY`, `MPESA_SHORTCODE` |
| **AWS** | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_S3_BUCKET`, `AWS_REGION` |
| **Rate Limiting** | `RATE_LIMIT_RPM`, `RATE_LIMIT_AI_TOKENS_PER_TENANT` |
| **App** | `APP_ENV`, `DEBUG`, `LOG_LEVEL`, `API_BASE_URL`, `FRONTEND_URL` |

---

## Kenyan Market Notes

This platform is designed specifically for the Kenyan market:

- **M-Pesa Integration** — STK Push for mobile money payments
- **Multilingual AI** — English, Kiswahili, and Sheng support
- **Low-End Device Optimized** — Dashboard works on budget Android phones
- **Unstable Internet Resilient** — Retry logic, offline indicators, minimal data usage
- **Mobile-First** — Most SME operators manage businesses from phones
- **ODPC Compliance** — Data protection considerations built in
- **Local Context** — Kenyan conversational patterns, business types, payment behaviors

---

## Security Highlights

- **Row-Level Security (RLS)** — Database-level tenant isolation
- **JWT Authentication** — Short-lived access tokens + refresh tokens
- **HMAC Signature Verification** — Meta webhook authenticity
- **Rate Limiting** — Per-tenant AI token budgets and request limits
- **Input Sanitization** — Protection against prompt injection
- **Audit Logging** — Append-only logs for all critical actions
- **Encryption** — Sensitive data encrypted at rest and in transit

---

## Contributing

This is a starter pack. Customize it for your needs:

1. **Add business categories** — Define new tenant templates in `database/006_seed.sql`
2. **Add AI tools** — Create new tool files in `backend/app/tools/`
3. **Customize prompts** — Edit prompt templates in `backend/app/services/ai_router.py`
4. **Add channels** — Extend `backend/app/routers/webhooks.py` for new platforms
5. **Customize dashboard** — Add pages in `frontend/app/dashboard/`

---

## License

MIT License — Use freely, build something amazing for African SMEs.

---

## Support

| Resource | Location |
|----------|----------|
| Documentation | `docs/` folder |
| API Docs | http://localhost:8000/docs (after `make up`) |
| Troubleshooting | `docs/07-TROUBLESHOOTING.md` |
| AI Prompts | `docs/04-AI-AGENT-PROMPTS.md` |

---

**Built for African SMEs. Powered by AI. Ready to deploy.**
