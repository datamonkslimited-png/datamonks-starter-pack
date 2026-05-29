# DataMonks — Deploy & Test Guide

> Step-by-step instructions to deploy the complete DataMonks platform locally, run tests, and prepare for production launch.

---

## Table of Contents

1. [Local Development Setup (Docker)](#1-local-development-setup)
2. [Local Development Setup (No Docker — Your Current Path)](#2-local-development-no-docker)
3. [Database Setup](#3-database-setup)
4. [Running the Backend](#4-running-the-backend)
5. [Running the Frontend](#5-running-the-frontend)
6. [Testing Everything](#6-testing-everything)
7. [Production Deployment](#7-production-deployment)
8. [Pre-Launch Checklist](#8-pre-launch-checklist)

---

## 1. Local Development Setup (Docker)

### Prerequisites
- Docker Desktop + Docker Compose (you already have this!)
- At least 4GB RAM allocated to Docker
- Ports 80, 3000, 5432, 6379, 8000 available (or modify docker-compose.yml)

### Quick Start

```bash
# Navigate to your project
cd ~/projects/datamonks-starter-pack

# 1. Configure environment
cp .env.example .env
# Edit .env with your credentials
nano .env

# 2. Build and start all services
make build
make up

# 3. Run database migrations
make migrate

# 4. Seed with demo data
make seed

# 5. Check health
make health
```

**Services available:**
| URL | Service |
|-----|---------|
| http://localhost | Main app (Nginx) |
| http://localhost:8000/docs | API documentation |
| http://localhost:3000 | Next.js frontend |

---

## 2. Local Development (No Docker — Your Current Path)

Since you've already set up WSL2 with Python and Node.js, here's the fastest path:

### 2A: Install PostgreSQL + PostGIS + pgvector

```bash
# Install PostgreSQL 16
sudo apt update
sudo apt install -y postgresql-16 postgresql-contrib-16 postgresql-16-postgis-3

# Start PostgreSQL
sudo service postgresql start

# Create database and user
sudo -u postgres psql -c "CREATE USER datamonks WITH PASSWORD 'your-password' CREATEDB;"
sudo -u postgres psql -c "CREATE DATABASE datamonks OWNER datamonks;"
sudo -u postgres psql -c "GRANT ALL PRIVILEGES ON DATABASE datamonks TO datamonks;"

# Enable extensions
sudo -u postgres psql -d datamonks -c "CREATE EXTENSION IF NOT EXISTS postgis;"
sudo -u postgres psql -d datamonks -c "CREATE EXTENSION IF NOT EXISTS vector;"
sudo -u postgres psql -d datamonks -c "CREATE EXTENSION IF NOT EXISTS \"uuid-ossp\";"
```

### 2B: Install Redis

```bash
sudo apt install -y redis-server
sudo service redis-server start
redis-cli ping  # Should return PONG
```

### 2C: Update .env for Local Database

```bash
# In your .env file
POSTGRES_USER=datamonks
POSTGRES_PASSWORD=your-password
POSTGRES_DB=datamonks
DATABASE_URL=postgresql+asyncpg://datamonks:your-password@localhost:5432/datamonks
REDIS_URL=redis://localhost:6379/0
```

---

## 3. Database Setup

### Option A: Run SQL Scripts Directly

```bash
# Run schema scripts in order
cd database

# 1. Extensions
sudo -u postgres psql -d datamonks -f 001_extensions.sql

# 2. Schema (all tables)
sudo -u postgres psql -d datamonks -f 002_schema.sql

# 3. RLS Policies
sudo -u postgres psql -d datamonks -f 003_rls_policies.sql

# 4. Spatial Setup
sudo -u postgres psql -d datamonks -f 004_spatial_setup.sql

# 5. Functions & Triggers
sudo -u postgres psql -d datamonks -f 005_functions.sql

# 6. Seed Data
sudo -u postgres psql -d datamonks -f 006_seed.sql
```

### Option B: Use Alembic Migrations

```bash
cd backend

# Initialize Alembic (first time only)
alembic init alembic

# Create migration from current models
alembic revision --autogenerate -m "initial schema"

# Apply migration
alembic upgrade head

# View current version
alembic current

# Rollback one step (if needed)
alembic downgrade -1
```

### Verify Database

```bash
sudo -u postgres psql -d datamonks -c "\dt"
# Should show all tables: branches, carts, conversations, customers, etc.

sudo -u postgres psql -d datamonks -c "SELECT COUNT(*) FROM tenants;"
# Should return 1 (demo tenant)
```

---

## 4. Running the Backend

### Start the FastAPI Server

```bash
cd ~/projects/datamonks-starter-pack/backend

# Activate virtual environment
source venv/bin/activate

# Start with auto-reload (development)
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000

# Or start with more workers (closer to production)
uvicorn app.main:app --host 0.0.0.0 --port 8000 --workers 2
```

**Expected output:**
```
INFO:     Started server process [12345]
INFO:     Waiting for application startup.
INFO:     DataMonks AI Business Assistant starting up...
INFO:     Environment: development
INFO:     Database connection: OK
INFO:     Redis connection: OK
INFO:     Socket.IO event bus: CONNECTED
INFO:     DataMonks is ready!
INFO:     Application startup complete.
INFO:     Uvicorn running on http://0.0.0.0:8000
```

### Test API Endpoints

```bash
# Health check
curl http://localhost:8000/health
# Expected: {"status":"healthy","version":"1.0.0",...}

# API docs (open in browser)
# http://localhost:8000/docs

# Test auth (login with demo user)
curl -X POST http://localhost:8000/api/v1/auth/login \
  -H "Content-Type: application/json" \
  -d '{"email":"admin@tasteofafrica.co.ke","password":"demo123"}'

# List products (tenant-scoped)
curl http://localhost:8000/api/v1/products \
  -H "Authorization: Bearer YOUR_TOKEN"
```

### Start Celery Workers (for background tasks)

```bash
# In a new terminal
cd ~/projects/datamonks-starter-pack/backend
source venv/bin/activate

# Worker (processes tasks)
celery -A app.tasks.celery_app worker --loglevel=info

# Beat (schedules recurring tasks) — another terminal
celery -A app.tasks.celery_app beat --loglevel=info
```

---

## 5. Running the Frontend

### Install Dependencies

```bash
cd ~/projects/datamonks-starter-pack/frontend

# Install packages
npm install

# If you get peer dependency issues:
npm install --legacy-peer-deps
```

### Start Development Server

```bash
npm run dev
# Or: next dev
```

**Expected output:**
```
ready started server on 0.0.0.0:3000, url: http://localhost:3000
```

Open http://localhost:3000 in your browser.

### Build for Production

```bash
npm run build
# Then start:
npm start
```

---

## 6. Testing Everything

### 6A: Backend Unit Tests

```bash
cd backend
source venv/bin/activate

# Install test dependencies
pip install pytest pytest-asyncio httpx

# Run all tests
pytest -v

# Run specific test file
pytest tests/test_webhooks.py -v

# Run with coverage
pytest --cov=app --cov-report=html
```

### 6B: Manual Test Checklist

#### Database Tests
```bash
# Verify tenant isolation (RLS working)
sudo -u postgres psql -d datamonks -c "
SET app.current_tenant = 'demo-tenant-uuid';
SELECT COUNT(*) FROM products;
"
# Should return only demo tenant's products
```

#### API Tests
| Test | Command | Expected |
|------|---------|----------|
| Health check | `curl http://localhost:8000/health` | `{"status":"healthy"}` |
| Webhook verify | `curl "http://localhost:8000/webhook?hub.mode=subscribe&hub.challenge=123&hub.verify_token=YOUR_TOKEN"` | `123` |
| Auth login | `curl -X POST /api/v1/auth/login -d '{"email":"...","password":"..."}'` | JWT token |
| List products | `curl /api/v1/products -H "Authorization: Bearer TOKEN"` | Product list |
| AI route (if Claude key set) | `curl -X POST /api/v1/ai/route -d '{"message":"hello"}'` | AI response |

#### WebSocket Tests
1. Open frontend at http://localhost:3000
2. Log in with demo credentials
3. Open browser DevTools > Network > WS
4. Verify WebSocket connection to `ws://localhost:8000/socket.io`
5. Connection state should show as "connected"

#### End-to-End Test (Full Flow)
```bash
# 1. Start ngrok for webhook testing
ngrok http 8000

# 2. Configure Meta webhook URL with ngrok URL

# 3. Send WhatsApp message to your test number
# Expected: Message appears in dashboard inbox within 2 seconds

# 4. Reply from dashboard
# Expected: Message received on phone within 5 seconds

# 5. Place a test order via WhatsApp
# Expected: Order created, M-Pesa prompt sent

# 6. Complete M-Pesa payment (sandbox)
# Expected: Order status changes to "paid"
```

### 6C: Load Testing

```bash
# Install locust
pip install locust

# Create locustfile.py
# Then run:
locust -f locustfile.py --host=http://localhost:8000

# Open http://localhost:8089
# Set: 50 users, 10 spawn rate
# Watch for: response times < 500ms, no 500 errors
```

---

## 7. Production Deployment

### Option A: Render.com (Easiest for MVP)

1. Create account at https://render.com
2. Create **PostgreSQL** database
3. Create **Redis** instance (or use Redis Cloud)
4. Create **Web Service** for backend:
   - Build Command: `pip install -r requirements.txt`
   - Start Command: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
   - Environment: Copy all variables from .env
5. Create **Static Site** for frontend:
   - Build Command: `npm install && npm run build`
   - Publish Directory: `out` or `.next/standalone`

### Option B: AWS EC2 (More Control)

```bash
# 1. Launch EC2 instance (t3.medium minimum)
#    AMI: Ubuntu 22.04 LTS
#    Security Group: Allow ports 22, 80, 443, 8000

# 2. SSH into instance
ssh -i your-key.pem ubuntu@your-ec2-ip

# 3. Install Docker
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker ubuntu
newgrp docker

# 4. Clone your repo
git clone https://github.com/your-repo/datamonks.git
cd datamonks

# 5. Create production .env
cp .env.example .env
nano .env  # Fill in production credentials

# 6. Start with Docker Compose
docker-compose -f docker-compose.yml up -d

# 7. Verify
docker-compose ps
curl http://localhost/health
```

### SSL with Let's Encrypt (on EC2)

```bash
# Install certbot
sudo apt install -y certbot

# Get certificate
sudo certbot certonly --standalone -d yourdomain.com -d www.yourdomain.com

# Certificates will be at:
# /etc/letsencrypt/live/yourdomain.com/fullchain.pem
# /etc/letsencrypt/live/yourdomain.com/privkey.pem

# Update nginx.conf to use these certificate paths
# Then restart: docker-compose restart nginx
```

---

## 8. Pre-Launch Checklist

### Technical
- [ ] Backend starts without errors
- [ ] Frontend compiles and loads
- [ ] Database migrations run successfully
- [ ] RLS policies are active
- [ ] WebSocket real-time updates working
- [ ] Meta webhook verified (green checkmark)
- [ ] Outbound WhatsApp messages deliver
- [ ] M-Pesa STK Push works (sandbox)
- [ ] AI responses are generated (if Claude key set)
- [ ] Celery workers process background jobs
- [ ] Redis caching operational
- [ ] Health check endpoint returns 200

### Security
- [ ] JWT secret is strong (32+ random characters)
- [ ] Meta App Secret kept secure (not in git)
- [ ] RLS policies preventing cross-tenant data access
- [ ] Webhook signature verification enabled
- [ ] Rate limiting configured
- [ ] CORS restricted to known origins

### Performance
- [ ] API response times < 500ms (p95)
- [ ] WebSocket connection stable
- [ ] Database queries use indexes
- [ ] Redis caching reduces DB load

### Monitoring
- [ ] Sentry configured for error tracking (optional)
- [ ] Health checks running
- [ ] Log rotation configured
- [ ] Backup strategy in place (database snapshots)

### Business
- [ ] Demo tenant data seeded
- [ ] Welcome message configured
- [ ] M-Pesa payment flow tested end-to-end
- [ ] Human handoff workflow tested
- [ ] Graceful subscription degradation tested

---

## Emergency Commands

```bash
# View all running containers
docker-compose ps

# View logs
docker-compose logs -f backend
docker-compose logs -f frontend
docker-compose logs -f postgres

# Restart a service
docker-compose restart backend

# Full reset (WARNING: deletes all data!)
docker-compose down -v
make build && make up && make migrate && make seed

# Database backup
pg_dump -h localhost -U datamonks datamonks > backup_$(date +%Y%m%d).sql

# Database restore
psql -h localhost -U datamonks datamonks < backup_20240101.sql

# Check Redis
redis-cli ping
redis-cli info memory
redis-cli monitor  # Watch real-time commands
```
