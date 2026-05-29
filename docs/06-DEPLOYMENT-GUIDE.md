# DataMonks AI — Deployment Guide

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Environments:** Local (Docker), Staging (Render/Railway), Production (AWS)  
> **Time to Complete:** Local: 30 min | Staging: 1 hour | Production: 3 hours

---

## Table of Contents

1. [Local Development Setup](#1-local-development-setup-docker)
2. [Staging Environment](#2-staging-environment-render)
3. [Production Environment (AWS)](#3-production-environment-aws)
4. [Environment Variable Configuration](#4-environment-variable-configuration)
5. [SSL Certificate Setup](#5-ssl-certificate-setup)
6. [Database Migration Steps](#6-database-migration-steps)
7. [Monitoring & Alerting](#7-monitoring--alerting-setup)
8. [Backup & Recovery](#8-backup--recovery-procedures)
9. [Scaling Checklist](#9-scaling-checklist)

---

## 1. Local Development Setup (Docker)

### 1.1 Prerequisites

| Tool | Version | Check Command |
|------|---------|--------------|
| Docker Desktop | 4.25+ | `docker --version` |
| Docker Compose | 2.23+ | `docker-compose --version` |
| Python | 3.11+ | `python3 --version` |
| Node.js | 20+ | `node --version` |
| Git | 2.40+ | `git --version` |
| Make | any | `make --version` |

### 1.2 Clone & Setup

```bash
# 1. Clone repository
git clone https://github.com/datamonks-ai/platform.git datamonks
cd datamonks

# 2. Create environment file
cp .env.example .env

# 3. Edit .env with your keys (see Section 4 for full reference)
nano .env

# 4. Start all services
docker-compose up -d

# 5. Verify everything is running
docker-compose ps
# Should show: db, redis, api, worker, beat, nginx all "Up"

# 6. Run database migrations
docker-compose exec api alembic upgrade head

# 7. Seed initial data (plans, admin tenant)
docker-compose exec api python -m app.cli.seed

# 8. Verify API is accessible
curl http://localhost:8000/health
# Expected: {"status":"healthy","version":"1.0.0"}
```

### 1.3 Local Docker Compose Configuration

```yaml
# docker-compose.yml — Local development
version: "3.8"

services:
  # ── Database ─────────────────────────────────────────
  db:
    image: ankane/pgvector:latest
    container_name: datamonks-db
    environment:
      POSTGRES_DB: datamonks
      POSTGRES_USER: datamonks
      POSTGRES_PASSWORD: ${DB_PASSWORD:-datamonks_dev}
    ports:
      - "5432:5432"
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./backend/sql/init:/docker-entrypoint-initdb.d
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U datamonks"]
      interval: 5s
      timeout: 5s
      retries: 5
    networks:
      - datamonks

  # ── Redis ────────────────────────────────────────────
  redis:
    image: redis:7-alpine
    container_name: datamonks-redis
    ports:
      - "6379:6379"
    volumes:
      - redis_data:/data
    command: redis-server --appendonly yes --maxmemory 256mb --maxmemory-policy allkeys-lru
    healthcheck:
      test: ["CMD", "redis-cli", "ping"]
      interval: 5s
      timeout: 3s
      retries: 5
    networks:
      - datamonks

  # ── FastAPI Backend ──────────────────────────────────
  api:
    build:
      context: ./backend
      dockerfile: Dockerfile.dev
    container_name: datamonks-api
    ports:
      - "8000:8000"
    environment:
      - DATABASE_URL=postgresql+asyncpg://datamonks:${DB_PASSWORD:-datamonks_dev}@db:5432/datamonks
      - REDIS_URL=redis://redis:6379/0
      - ENV=development
      - LOG_LEVEL=debug
    env_file:
      - .env
    volumes:
      - ./backend:/app
      - uploads_data:/app/uploads
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_healthy
    command: uvicorn app.main:app --host 0.0.0.0 --reload --log-level debug
    networks:
      - datamonks

  # ── Celery Worker ────────────────────────────────────
  worker:
    build:
      context: ./backend
      dockerfile: Dockerfile.dev
    container_name: datamonks-worker
    environment:
      - DATABASE_URL=postgresql+asyncpg://datamonks:${DB_PASSWORD:-datamonks_dev}@db:5432/datamonks
      - REDIS_URL=redis://redis:6379/0
      - ENV=development
    env_file:
      - .env
    volumes:
      - ./backend:/app
      - uploads_data:/app/uploads
    depends_on:
      - db
      - redis
    command: celery -A app.celery worker -l info -Q webhooks,ai_response,payments,notifications,analytics,embeddings
    networks:
      - datamonks

  # ── Celery Beat ──────────────────────────────────────
  beat:
    build:
      context: ./backend
      dockerfile: Dockerfile.dev
    container_name: datamonks-beat
    environment:
      - DATABASE_URL=postgresql+asyncpg://datamonks:${DB_PASSWORD:-datamonks_dev}@db:5432/datamonks
      - REDIS_URL=redis://redis:6379/0
      - ENV=development
    env_file:
      - .env
    volumes:
      - ./backend:/app
      - ./celerybeat-schedule:/app/celerybeat-schedule
    depends_on:
      - db
      - redis
    command: celery -A app.celery beat -l info --scheduler redbeat.RedBeatScheduler
    networks:
      - datamonks

  # ── Nginx ────────────────────────────────────────────
  nginx:
    image: nginx:alpine
    container_name: datamonks-nginx
    ports:
      - "80:80"
    volumes:
      - ./nginx/nginx.dev.conf:/etc/nginx/nginx.conf
    depends_on:
      - api
    networks:
      - datamonks

  # ── Frontend (Next.js) ───────────────────────────────
  frontend:
    build:
      context: ./frontend
      dockerfile: Dockerfile.dev
    container_name: datamonks-frontend
    ports:
      - "3000:3000"
    environment:
      - NEXT_PUBLIC_API_URL=http://localhost:8000
      - NEXT_PUBLIC_SOCKET_URL=http://localhost:8000
    env_file:
      - ./frontend/.env.local
    volumes:
      - ./frontend:/app
      - /app/node_modules
    command: npm run dev
    networks:
      - datamonks

  # ── Monitoring ───────────────────────────────────────
  prometheus:
    image: prom/prometheus:latest
    container_name: datamonks-prometheus
    ports:
      - "9090:9090"
    volumes:
      - ./monitoring/prometheus.yml:/etc/prometheus/prometheus.yml
      - prometheus_data:/prometheus
    networks:
      - datamonks

  grafana:
    image: grafana/grafana:latest
    container_name: datamonks-grafana
    ports:
      - "3001:3000"
    environment:
      - GF_SECURITY_ADMIN_PASSWORD=admin
    volumes:
      - ./monitoring/grafana/dashboards:/etc/grafana/provisioning/dashboards
      - ./monitoring/grafana/datasources:/etc/grafana/provisioning/datasources
      - grafana_data:/var/lib/grafana
    networks:
      - datamonks

volumes:
  postgres_data:
  redis_data:
  uploads_data:
  prometheus_data:
  grafana_data:

networks:
  datamonks:
    driver: bridge
```

### 1.4 Local Development URLs

| Service | URL | Notes |
|---------|-----|-------|
| FastAPI API | http://localhost:8000 | Auto-reload on code change |
| API Documentation | http://localhost:8000/docs | Swagger UI |
| Next.js Dashboard | http://localhost:3000 | Hot reload |
| Prometheus | http://localhost:9090 | Metrics |
| Grafana | http://localhost:3001 | Dashboards (admin/admin) |
| PostgreSQL | localhost:5432 | Connect with any client |
| Redis | localhost:6379 | Use Redis Insight |

### 1.5 Useful Local Commands

```bash
# View logs
docker-compose logs -f api
docker-compose logs -f worker

# Restart a service
docker-compose restart api

# Run database migrations
docker-compose exec api alembic upgrade head

# Create new migration
docker-compose exec api alembic revision --autogenerate -m "description"

# Access database
docker-compose exec db psql -U datamonks -d datamonks

# Access Redis
docker-compose exec redis redis-cli

# Run tests
docker-compose exec api pytest -xvs

# Generate embeddings for test tenant
docker-compose exec api python -m app.cli.embeddings generate --tenant-id TEST_TENANT_ID

# Scale workers
docker-compose up -d --scale worker=3

# Full reset (DESTROYS ALL DATA)
docker-compose down -v
docker-compose up -d
```

---

## 2. Staging Environment (Render)

### 2.1 Why Render for Staging?

| Aspect | Render | Railway | Fly.io |
|--------|--------|---------|--------|
| **Cost** | Free tier available | $5/month min | Free tier |
| **PostgreSQL** | Managed (15GB free) | Managed | Attach your own |
| **Redis** | Managed | Managed | Attach your own |
| **Docker** | Native support | Native support | Native support |
| **SSL** | Auto (Let's Encrypt) | Auto | Auto |
| **Deploy** | Git push → auto deploy | Git push → auto deploy | fly deploy |
| **Logs** | Built-in | Built-in | Built-in |

**Recommended: Render** — Best free tier for our stack.

### 2.2 Render Blueprint (render.yaml)

```yaml
# render.yaml — Infrastructure as Code for Render
# Deploy: Push to GitHub, connect Render, auto-deploys

services:
  # ── FastAPI Web Service ──────────────────────────────
  - type: web
    name: datamonks-api
    runtime: docker
    repo: https://github.com/datamonks-ai/platform
    branch: develop
    dockerfilePath: ./backend/Dockerfile
    dockerContext: ./backend
    envVars:
      - key: DATABASE_URL
        fromDatabase:
          name: datamonks-db
          property: connectionString
      - key: REDIS_URL
        fromService:
          type: redis
          name: datamonks-redis
          property: connectionString
      - key: ENV
        value: staging
      - key: META_APP_SECRET
        sync: false  # Set manually in Render dashboard
      - key: META_ACCESS_TOKEN
        sync: false
      - key: ANTHROPIC_API_KEY
        sync: false
      - key: OPENAI_API_KEY
        sync: false
      - key: MPESA_CONSUMER_KEY
        sync: false
      - key: MPESA_CONSUMER_SECRET
        sync: false
      - key: SECRET_KEY
        generateValue: true
    healthCheckPath: /health
    autoDeploy: true
    plan: starter  # $7/month — upgrade to standard for production

  # ── Celery Worker ────────────────────────────────────
  - type: worker
    name: datamonks-worker
    runtime: docker
    repo: https://github.com/datamonks-ai/platform
    branch: develop
    dockerfilePath: ./backend/Dockerfile
    dockerContext: ./backend
    envVars:
      - key: DATABASE_URL
        fromDatabase:
          name: datamonks-db
          property: connectionString
      - key: REDIS_URL
        fromService:
          type: redis
          name: datamonks-redis
          property: connectionString
      - key: ENV
        value: staging
      # Copy all secret env vars from API service
    startCommand: celery -A app.celery worker -l info -Q webhooks,ai_response,payments,notifications,analytics,embeddings
    autoDeploy: true
    plan: starter

  # ── Celery Beat ──────────────────────────────────────
  - type: worker
    name: datamonks-beat
    runtime: docker
    repo: https://github.com/datamonks-ai/platform
    branch: develop
    dockerfilePath: ./backend/Dockerfile
    dockerContext: ./backend
    envVars:
      - key: DATABASE_URL
        fromDatabase:
          name: datamonks-db
          property: connectionString
      - key: REDIS_URL
        fromService:
          type: redis
          name: datamonks-redis
          property: connectionString
    startCommand: celery -A app.celery beat -l info
    autoDeploy: true
    plan: free

  # ── Next.js Frontend ─────────────────────────────────
  - type: web
    name: datamonks-dashboard
    runtime: node
    repo: https://github.com/datamonks-ai/platform
    branch: develop
    buildCommand: cd frontend && npm install && npm run build
    startCommand: cd frontend && npm start
    envVars:
      - key: NEXT_PUBLIC_API_URL
        value: https://datamonks-api.onrender.com
      - key: NEXT_PUBLIC_SOCKET_URL
        value: https://datamonks-api.onrender.com
    autoDeploy: true
    plan: free

databases:
  - name: datamonks-db
    databaseName: datamonks
    user: datamonks
    plan: free  # 1GB — upgrade for staging
    ipAllowList: []  # Allow from anywhere (Render services only)

  - name: datamonks-redis
    type: redis
    plan: free  # 25MB — upgrade for staging
    ipAllowList: []
```

### 2.3 Render Deployment Steps

```bash
# 1. Push code to develop branch
git checkout develop
git push origin develop

# 2. In Render Dashboard:
#    - Click "New +" → "Blueprint"
#    - Connect your GitHub repo
#    - Select the develop branch
#    - Render reads render.yaml and creates all services

# 3. Set secret environment variables:
#    - Go to each service → Environment
#    - Add manually (won't be in render.yaml for security):
#      * META_APP_SECRET
#      * META_ACCESS_TOKEN
#      * ANTHROPIC_API_KEY
#      * OPENAI_API_KEY
#      * MPESA_CONSUMER_KEY
#      * MPESA_CONSUMER_SECRET
#      * CLERK_SECRET_KEY

# 4. Run migrations (first deploy only):
#    - Open shell in API service (Render dashboard)
render shell  # In datamonks-api service
alembic upgrade head
python -m app.cli.seed

# 5. Verify deployment
curl https://datamonks-api.onrender.com/health
# Expected: {"status":"healthy","environment":"staging"}

# 6. Configure Meta webhook callback URL:
#    - Go to developers.facebook.com
#    - Set webhook URL: https://datamonks-api.onrender.com/webhooks/meta
#    - Update M-Pesa callback: https://datamonks-api.onrender.com/webhooks/mpesa/callback
```

### 2.4 Staging Environment Checklist

```
□ Code pushed to develop branch
□ Render Blueprint deployed successfully
□ All 5 services running (API, worker, beat, dashboard, DB, Redis)
□ Environment variables set (secrets in dashboard)
□ Database migrations applied
□ Seed data created
□ Health check endpoint responds
□ Meta webhook URL updated to staging
□ M-Pesa callback URL updated to staging
□ Front-end can connect to staging API
□ Basic smoke tests pass (send message → AI responds)
□ Team notified: staging is ready for testing
```

---

## 3. Production Environment (AWS)

### 3.1 Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────┐
│                              AWS PRODUCTION                              │
│                                                                          │
│   ┌──────────────┐                                                       │
│   │  Cloudflare  │  DNS, SSL, WAF, DDoS Protection                      │
│   │              │  ├ api.datamonks.ai → ALB                             │
│   │              │  ├ app.datamonks.ai → CloudFront → S3/ALB            │
│   └──────┬───────┘                                                       │
│          │                                                               │
│          ▼                                                               │
│   ┌──────────────┐                                                       │
│   │  Route 53    │  Health checks, failover                             │
│   └──────┬───────┘                                                       │
│          │                                                               │
│          ▼                                                               │
│   ┌──────────────────────────────────────────────────────────────────┐   │
│   │  Application Load Balancer (ALB)                                 │   │
│   │  ├ HTTPS listener (443) → ECS services                          │   │
│   │  ├ HTTP listener (80) → Redirect to HTTPS                       │   │
│   │  ├ WebSocket support (Socket.IO)                                │   │
│   └────────────────────┬─────────────────────────────────────────────┘   │
│                        │                                                 │
│          ┌─────────────┼─────────────┐                                   │
│          ▼             ▼             ▼                                   │
│   ┌────────────┐ ┌───────────┐ ┌──────────────┐                        │
│   │ ECS: API   │ │ECS: Worker│ │ECS: Beat     │                        │
│   │ 2-20 tasks │ │3-10 tasks │ │1 task        │                        │
│   │ Fargate    │ │Fargate    │ │Fargate       │                        │
│   └─────┬──────┘ └─────┬─────┘ └──────┬───────┘                        │
│         │              │              │                                  │
│         └──────────────┼──────────────┘                                  │
│                        │                                                │
│          ┌─────────────┼─────────────┐                                  │
│          ▼             ▼             ▼                                  │
│   ┌────────────┐ ┌──────────┐ ┌──────────┐                            │\n│   │ RDS        │ │ElastiCache│ │  S3      │                            │
│   │ PostgreSQL │ │  Redis    │ │  Media   │                            │
│   │ Multi-AZ   │ │ Cluster  │ │  Files   │                            │
│   │ 15.4       │ │ mode     │ │          │                            │
│   └────────────┘ └──────────┘ └──────────┘                            │
│                                                                          │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                 │
│   │ CloudWatch   │  │  AWS Secrets │  │  AWS WAF     │                 │
│   │ Logs/Metrics │  │  Manager     │  │  (via CF)    │                 │
│   └──────────────┘  └──────────────┘  └──────────────┘                 │
│                                                                          │
└─────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Deploy with Terraform

```hcl
# terraform/main.tf — AWS Infrastructure
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  backend "s3" {
    bucket = "datamonks-terraform-state"
    key    = "production/terraform.tfstate"
    region = "us-east-1"
    encrypt = true
  }
}

provider "aws" {
  region = var.aws_region
}

# ── Variables ──────────────────────────────────────────

variable "aws_region" {
  default = "us-east-1"
}

variable "app_name" {
  default = "datamonks"
}

variable "environment" {
  default = "production"
}

# ── VPC ────────────────────────────────────────────────

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.app_name}-${var.environment}"
  cidr = "10.0.0.0/16"

  azs             = ["us-east-1a", "us-east-1b", "us-east-1c"]
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnets  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

  enable_nat_gateway     = true
  single_nat_gateway     = false  # One per AZ for HA
  enable_dns_hostnames   = true
  enable_dns_support     = true

  tags = {
    Name        = "${var.app_name}-${var.environment}"
    Environment = var.environment
  }
}

# ── Security Groups ────────────────────────────────────

resource "aws_security_group" "alb" {
  name_prefix = "${var.app_name}-alb-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from anywhere (behind Cloudflare)"
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP redirect to HTTPS"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.app_name}-alb"
  }
}

resource "aws_security_group" "ecs_tasks" {
  name_prefix = "${var.app_name}-ecs-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 8000
    to_port         = 8000
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
    description     = "From ALB only"
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.app_name}-ecs"
  }
}

resource "aws_security_group" "rds" {
  name_prefix = "${var.app_name}-rds-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks.id]
    description     = "From ECS tasks only"
  }

  tags = {
    Name = "${var.app_name}-rds"
  }
}

resource "aws_security_group" "redis" {
  name_prefix = "${var.app_name}-redis-"
  vpc_id      = module.vpc.vpc_id

  ingress {
    from_port       = 6379
    to_port         = 6379
    protocol        = "tcp"
    security_groups = [aws_security_group.ecs_tasks.id]
    description     = "From ECS tasks only"
  }

  tags = {
    Name = "${var.app_name}-redis"
  }
}

# ── RDS PostgreSQL ─────────────────────────────────────

resource "aws_db_subnet_group" "main" {
  name       = "${var.app_name}-${var.environment}"
  subnet_ids = module.vpc.private_subnets

  tags = {
    Name = "${var.app_name}-db-subnet"
  }
}

resource "aws_db_parameter_group" "main" {
  family = "postgres15"
  name   = "${var.app_name}-${var.environment}"

  parameter {
    name  = "shared_preload_libraries"
    value = "pg_stat_statements,pgvector,postgis"
  }

  parameter {
    name  = "max_connections"
    value = "200"
  }
}

resource "aws_db_instance" "main" {
  identifier = "${var.app_name}-${var.environment}"

  engine         = "postgres"
  engine_version = "15.4"
  instance_class = "db.r6g.xlarge"  # 4 vCPU, 32GB RAM

  allocated_storage     = 100
  max_allocated_storage = 1000
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = "datamonks"
  username = "datamonks_admin"
  password = random_password.db_password.result

  multi_az               = true
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rds.id]
  parameter_group_name   = aws_db_parameter_group.main.name

  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "Mon:04:00-Mon:05:00"

  deletion_protection = true
  skip_final_snapshot = false
  final_snapshot_identifier = "${var.app_name}-${var.environment}-final"

  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]

  tags = {
    Name        = "${var.app_name}-postgres"
    Environment = var.environment
  }
}

resource "random_password" "db_password" {
  length  = 32
  special = false
}

# ── ElastiCache Redis ──────────────────────────────────

resource "aws_elasticache_subnet_group" "main" {
  name       = "${var.app_name}-${var.environment}"
  subnet_ids = module.vpc.private_subnets
}

resource "aws_elasticache_replication_group" "main" {
  replication_group_id = "${var.app_name}-${var.environment}"
  description          = "Redis cluster for DataMonks"

  node_type = "cache.r6g.large"  # 2 vCPU, 13GB

  num_cache_clusters = 2
  automatic_failover_enabled = true
  multi_az_enabled           = true

  engine_version       = "7.1"
  port                 = 6379
  parameter_group_name = "default.redis7"

  subnet_group_name  = aws_elasticache_subnet_group.main.name
  security_group_ids = [aws_security_group.redis.id]

  at_rest_encryption_enabled  = true
  transit_encryption_enabled  = true
  auth_token                  = random_password.redis_password.result

  snapshot_retention_limit = 7
  snapshot_window          = "05:00-06:00"

  tags = {
    Name        = "${var.app_name}-redis"
    Environment = var.environment
  }
}

resource "random_password" "redis_password" {
  length  = 32
  special = false
}

# ── ECS Cluster ────────────────────────────────────────

resource "aws_ecs_cluster" "main" {
  name = "${var.app_name}-${var.environment}"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = {
    Name        = "${var.app_name}-ecs"
    Environment = var.environment
  }
}

# ── ECR Repository ─────────────────────────────────────

resource "aws_ecr_repository" "api" {
  name                 = "${var.app_name}/api"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  force_delete = true

  tags = {
    Name = "${var.app_name}-api"
  }
}

# ── IAM Roles ──────────────────────────────────────────

resource "aws_iam_role" "ecs_task_execution" {
  name = "${var.app_name}-ecs-task-execution"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_task_execution" {
  role       = aws_iam_role.ecs_task_execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "ecs_task" {
  name = "${var.app_name}-ecs-task"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "ecs-tasks.amazonaws.com"
      }
    }]
  })
}

# ── Secrets Manager ────────────────────────────────────

resource "aws_secretsmanager_secret" "app" {
  name = "${var.app_name}/${var.environment}/app"
}

# ── Application Load Balancer ──────────────────────────

resource "aws_lb" "main" {
  name               = "${var.app_name}-${var.environment}"
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb.id]
  subnets            = module.vpc.public_subnets

  enable_deletion_protection = true
  enable_http2              = true

  tags = {
    Name = "${var.app_name}-alb"
  }
}

resource "aws_lb_target_group" "api" {
  name     = "${var.app_name}-api"
  port     = 8000
  protocol = "HTTP"
  vpc_id   = module.vpc.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    timeout             = 5
    unhealthy_threshold = 3
  }

  deregistration_delay = 30

  stickiness {
    type            = "lb_cookie"
    cookie_duration = 86400
    enabled         = true  # Required for Socket.IO
  }
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.main.arn
  port              = "443"
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = aws_acm_certificate.main.arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

resource "aws_lb_listener" "http_redirect" {
  load_balancer_arn = aws_lb.main.arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

# ── ECS Task Definition ────────────────────────────────

resource "aws_ecs_task_definition" "api" {
  family                   = "${var.app_name}-api"
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  cpu                      = "1024"    # 1 vCPU
  memory                   = "2048"    # 2 GB
  execution_role_arn       = aws_iam_role.ecs_task_execution.arn
  task_role_arn            = aws_iam_role.ecs_task.arn

  container_definitions = jsonencode([
    {
      name  = "api"
      image = "${aws_ecr_repository.api.repository_url}:latest"
      portMappings = [
        {
          containerPort = 8000
          protocol      = "tcp"
        }
      ]
      environment = [
        { name = "ENV", value = "production" },
        { name = "LOG_LEVEL", value = "info" }
      ]
      secrets = [
        { name = "DATABASE_URL", valueFrom = "${aws_secretsmanager_secret.app.arn}:database_url::" },
        { name = "REDIS_URL", valueFrom = "${aws_secretsmanager_secret.app.arn}:redis_url::" },
        { name = "SECRET_KEY", valueFrom = "${aws_secretsmanager_secret.app.arn}:secret_key::" },
        { name = "META_APP_SECRET", valueFrom = "${aws_secretsmanager_secret.app.arn}:meta_app_secret::" },
        { name = "META_ACCESS_TOKEN", valueFrom = "${aws_secretsmanager_secret.app.arn}:meta_access_token::" },
        { name = "ANTHROPIC_API_KEY", valueFrom = "${aws_secretsmanager_secret.app.arn}:anthropic_api_key::" },
        { name = "OPENAI_API_KEY", valueFrom = "${aws_secretsmanager_secret.app.arn}:openai_api_key::" }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.ecs.name
          "awslogs-region"        = var.aws_region
          "awslogs-stream-prefix" = "api"
        }
      }
      healthCheck = {
        command     = ["CMD-SHELL", "curl -f http://localhost:8000/health || exit 1"]
        interval    = 30
        timeout     = 5
        retries     = 3
        startPeriod = 60
      }
    }
  ])

  tags = {
    Name = "${var.app_name}-api-task"
  }
}

# ── ECS Service ────────────────────────────────────────

resource "aws_ecs_service" "api" {
  name            = "api"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.api.arn
  desired_count   = 3
  launch_type     = "FARGATE"

  network_configuration {
    subnets          = module.vpc.private_subnets
    security_groups  = [aws_security_group.ecs_tasks.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.api.arn
    container_name   = "api"
    container_port   = 8000
  }

  deployment_controller {
    type = "ECS"
  }

  deployment_configuration {
    minimum_healthy_percent = 100
    maximum_percent         = 200
    deployment_circuit_breaker {
      enable   = true
      rollback = true
    }
  }

  depends_on = [aws_lb_listener.https]

  tags = {
    Name = "${var.app_name}-api-service"
  }
}

# ── Auto Scaling ───────────────────────────────────────

resource "aws_appautoscaling_target" "api" {
  max_capacity       = 20
  min_capacity       = 2
  resource_id        = "service/${aws_ecs_cluster.main.name}/${aws_ecs_service.api.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "api_cpu" {
  name               = "${var.app_name}-api-cpu"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.api.resource_id
  scalable_dimension = aws_appautoscaling_target.api.scalable_dimension
  service_namespace  = aws_appautoscaling_target.api.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = 70.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

resource "aws_appautoscaling_policy" "api_memory" {
  name               = "${var.app_name}-api-memory"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.api.resource_id
  scalable_dimension = aws_appautoscaling_target.api.scalable_dimension
  service_namespace  = aws_appautoscaling_target.api.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }
    target_value       = 80.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

# ── CloudWatch Logs ────────────────────────────────────

resource "aws_cloudwatch_log_group" "ecs" {
  name              = "/ecs/${var.app_name}"
  retention_in_days = 30

  tags = {
    Name = "${var.app_name}-logs"
  }
}

# ── S3 Bucket ──────────────────────────────────────────

resource "aws_s3_bucket" "media" {
  bucket = "${var.app_name}-media-${var.environment}"

  tags = {
    Name        = "${var.app_name}-media"
    Environment = var.environment
  }
}

resource "aws_s3_bucket_versioning" "media" {
  bucket = aws_s3_bucket.media.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "media" {
  bucket = aws_s3_bucket.media.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "media" {
  bucket = aws_s3_bucket.media.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# ── Outputs ────────────────────────────────────────────

output "alb_dns_name" {
  value = aws_lb.main.dns_name
}

output "rds_endpoint" {
  value = aws_db_instance.main.endpoint
}

output "redis_endpoint" {
  value = aws_elasticache_replication_group.main.primary_endpoint_address
}

output "ecr_repository_url" {
  value = aws_ecr_repository.api.repository_url
}
```

### 3.3 Deploy to AWS

```bash
# 1. Initialize Terraform
cd terraform
terraform init

# 2. Plan (review changes)
terraform plan -var="environment=production"

# 3. Apply (create infrastructure)
terraform apply -var="environment=production"
# Type 'yes' to confirm

# 4. Store secrets in AWS Secrets Manager
aws secretsmanager put-secret-value \
  --secret-id datamonks/production/app \
  --secret-string '{
    "database_url": "postgresql+asyncpg://datamonks_admin:PASSWORD@RDS_ENDPOINT:5432/datamonks",
    "redis_url": "rediss://:PASSWORD@REDIS_ENDPOINT:6379/0",
    "secret_key": "GENERATE_A_RANDOM_64_CHAR_STRING",
    "meta_app_secret": "YOUR_META_APP_SECRET",
    "meta_access_token": "YOUR_META_ACCESS_TOKEN",
    "anthropic_api_key": "YOUR_ANTHROPIC_KEY",
    "openai_api_key": "YOUR_OPENAI_KEY",
    "mpesa_consumer_key": "YOUR_MPESA_KEY",
    "mpesa_consumer_secret": "YOUR_MPESA_SECRET",
    "mpesa_passkey": "YOUR_MPESA_PASSKEY"
  }'

# 5. Build and push Docker image
cd ../backend
aws ecr get-login-password | docker login --username AWS --password-stdin $ECR_REPOSITORY_URL
docker build -t datamonks/api:latest .
docker tag datamonks/api:latest $ECR_REPOSITORY_URL:latest
docker push $ECR_REPOSITORY_URL:latest

# 6. Force ECS deployment (pulls new image)
aws ecs update-service --cluster datamonks-production --service api --force-new-deployment

# 7. Run migrations
aws ecs run-task \
  --cluster datamonks-production \
  --task-definition datamonks-api \
  --launch-type FARGATE \
  --network-configuration "awsvpcConfiguration={subnets=[subnet-xxx],securityGroups=[sg-xxx],assignPublicIp=ENABLED}" \
  --overrides '{"containerOverrides": [{"name": "api", "command": ["alembic", "upgrade", "head"]}]}'

# 8. Verify
export API_URL=$(terraform output -raw alb_dns_name)
curl https://$API_URL/health
```

---

## 4. Environment Variable Configuration

### 4.1 Complete .env Reference

```bash
# ═══════════════════════════════════════════════════════════
# DATA MONKS — Environment Variables
# ═══════════════════════════════════════════════════════════

# ── Application ──────────────────────────────────────────
ENV=production                    # development | staging | production
DEBUG=false                       # true for local dev
LOG_LEVEL=info                    # debug | info | warning | error
SECRET_KEY=                       # 64-char random string (openssl rand -hex 32)
API_BASE_URL=https://api.datamonks.ai
FRONTEND_URL=https://app.datamonks.ai

# ── Database ─────────────────────────────────────────────
DATABASE_URL=                     # postgresql+asyncpg://user:pass@host:5432/db
DATABASE_POOL_SIZE=20
DATABASE_MAX_OVERFLOW=30

# ── Redis ────────────────────────────────────────────────
REDIS_URL=                        # redis://host:6379/0 or rediss:// for TLS
REDIS_POOL_SIZE=50

# ── Meta / WhatsApp ──────────────────────────────────────
META_APP_ID=                      # From developers.facebook.com
META_APP_SECRET=                  # From App Dashboard → Settings → Basic
META_ACCESS_TOKEN=                # Permanent System User token
META_VERIFY_TOKEN=                # Random string for webhook verification
META_WABA_ID=                     # WhatsApp Business Account ID
META_WHATSAPP_PHONE_ID=           # Phone Number ID for sending
META_INSTAGRAM_PAGE_ID=           # Facebook Page ID for Instagram
META_MESSENGER_PAGE_ID=           # Facebook Page ID for Messenger

# ── AI / Anthropic ───────────────────────────────────────
ANTHROPIC_API_KEY=                # From console.anthropic.com
AI_CLASSIFIER_MODEL=claude-3-haiku-20240307
AI_SIMPLE_MODEL=claude-3-haiku-20240307
AI_COMPLEX_MODEL=claude-3-sonnet-20241022
AI_MAX_TOKENS=2000
AI_TEMPERATURE=0.7

# ── OpenAI (Embeddings) ──────────────────────────────────
OPENAI_API_KEY=                   # From platform.openai.com
EMBEDDING_MODEL=text-embedding-3-small
EMBEDDING_DIMENSIONS=1536

# ── M-Pesa (Kenya) ───────────────────────────────────────
MPESA_ENVIRONMENT=production      # sandbox | production
MPESA_CONSUMER_KEY=               # From developer.safaricom.co.ke
MPESA_CONSUMER_SECRET=            # From developer.safaricom.co.ke
MPESA_PASSKEY=                    # From Safaricom portal
MPESA_SHORTCODE=                  # Business shortcode
MPESA_CALLBACK_URL=https://api.datamonks.ai/webhooks/mpesa/callback

# ── Authentication (Clerk) ───────────────────────────────
CLERK_SECRET_KEY=                 # From clerk.dev
CLERK_PUBLISHABLE_KEY=            # pk_xxx
NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY= # Frontend key

# ── AWS ──────────────────────────────────────────────────
AWS_REGION=us-east-1
AWS_ACCESS_KEY_ID=                # IAM user with limited permissions
AWS_SECRET_ACCESS_KEY=            #
S3_BUCKET=datamonks-media-production
S3_REGION=us-east-1

# ── Cloudflare ───────────────────────────────────────────
CLOUDFLARE_API_TOKEN=             # For DNS management
CLOUDFLARE_ZONE_ID=               # For your domain

# ── Monitoring ───────────────────────────────────────────
SENTRY_DSN=                       # From sentry.io
PROMETHEUS_MULTIPROC_DIR=/tmp/prometheus
GRAFANA_ADMIN_PASSWORD=           # For Grafana dashboard

# ── Celery ───────────────────────────────────────────────
CELERY_BROKER_URL=                # Same as REDIS_URL
CELERY_RESULT_BACKEND=            # Same as REDIS_URL but /1
CELERY_WORKER_CONCURRENCY=4
CELERY_TASK_ALWAYS_EAGER=false    # true for testing only

# ── Email / Notifications ────────────────────────────────
SMTP_HOST=
SMTP_PORT=587
SMTP_USER=
SMTP_PASSWORD=
SMTP_FROM=noreply@datamonks.ai
```

### 4.2 Environment-Specific Values

| Variable | Local | Staging | Production |
|----------|-------|---------|------------|
| `ENV` | `development` | `staging` | `production` |
| `DEBUG` | `true` | `false` | `false` |
| `LOG_LEVEL` | `debug` | `info` | `warning` |
| `DATABASE_POOL_SIZE` | `10` | `20` | `50` |
| `AI_CLASSIFIER_MODEL` | `haiku` | `haiku` | `haiku` |
| `MPESA_ENVIRONMENT` | `sandbox` | `sandbox` | `production` |
| `CELERY_WORKER_CONCURRENCY` | `2` | `4` | `8` |
| `S3_BUCKET` | `local` | `datamonks-media-staging` | `datamonks-media-prod` |

---

## 5. SSL Certificate Setup

### 5.1 Cloudflare (Recommended)

Cloudflare handles SSL automatically when you proxy through their DNS:

```bash
# 1. Add your domain to Cloudflare
# 2. Change nameservers at your registrar
# 3. In Cloudflare SSL/TLS settings:
#    - Mode: Full (strict)
#    - Always Use HTTPS: ON
#    - Automatic HTTPS Rewrites: ON
#    - HSTS: ON (max-age: 31536000)

# 4. No certificate management needed — Cloudflare handles everything
```

### 5.2 Let's Encrypt (Alternative)

```bash
# 1. Install certbot
sudo apt install certbot python3-certbot-nginx

# 2. Obtain certificate
sudo certbot --nginx -d api.datamonks.ai -d app.datamonks.ai

# 3. Auto-renewal (test)
sudo certbot renew --dry-run

# 4. Certbot adds renewal to cron automatically
```

### 5.3 AWS ACM (for ALB)

```bash
# Request certificate
aws acm request-certificate \
  --domain-name api.datamonks.ai \
  --subject-alternative-names app.datamonks.ai \
  --validation-method DNS \
  --region us-east-1

# Add validation CNAME records to Route 53 (Cloudflare)
# Certificate will be issued automatically

# Attach to ALB (done in Terraform)
```

---

## 6. Database Migration Steps

### 6.1 First-Time Setup

```bash
# 1. Verify database is accessible
psql $DATABASE_URL -c "SELECT version();"

# 2. Create extensions
psql $DATABASE_URL -c "CREATE EXTENSION IF NOT EXISTS 'uuid-ossp';"
psql $DATABASE_URL -c "CREATE EXTENSION IF NOT EXISTS postgis;"
psql $DATABASE_URL -c "CREATE EXTENSION IF NOT EXISTS vector;"

# 3. Run all migrations
alembic upgrade head

# 4. Verify tables exist
psql $DATABASE_URL -c "\dt"

# 5. Seed initial data
python -m app.cli.seed

# 6. Verify seed data
psql $DATABASE_URL -c "SELECT * FROM subscription_plans;"
```

### 6.2 Ongoing Migrations

```bash
# 1. Create migration after model changes
alembic revision --autogenerate -m "add_delivery_tickets_table"

# 2. Review generated migration
#    - Check upgrade() function
#    - Verify downgrade() is safe
#    - Review for data migration needs

# 3. Test migration locally
docker-compose exec api alembic upgrade head
docker-compose exec api alembic downgrade -1
docker-compose exec api alembic upgrade head

# 4. Deploy migration (staging)
git push origin develop
# Render auto-deploys, migrations run via CI

# 5. Deploy migration (production)
git checkout main
git merge develop
git push origin main
# Run migration manually on production:
python -m alembic.config upgrade head

# 6. Verify migration applied
alembic current
# Should show the latest revision
```

### 6.3 Rollback Procedure

```bash
# If migration fails:

# 1. Identify current version
alembic current

# 2. Rollback one step
alembic downgrade -1

# 3. If multiple steps needed
alembic downgrade <target_revision>

# 4. Fix the migration file
# Edit: backend/migrations/versions/xxx_faulty_migration.py

# 5. Re-run
alembic upgrade head
```

---

## 7. Monitoring & Alerting Setup

### 7.1 Prometheus Configuration

```yaml
# monitoring/prometheus.yml
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  # FastAPI application metrics
  - job_name: "datamonks-api"
    static_configs:
      - targets: ["api:8000"]
    metrics_path: /metrics
    scrape_interval: 15s

  # Celery worker metrics
  - job_name: "datamonks-worker"
    static_configs:
      - targets: ["worker:8000"]
    metrics_path: /metrics

  # PostgreSQL
  - job_name: "postgres"
    static_configs:
      - targets: ["postgres-exporter:9187"]

  # Redis
  - job_name: "redis"
    static_configs:
      - targets: ["redis-exporter:9121"]

  # Node metrics
  - job_name: "node"
    static_configs:
      - targets: ["node-exporter:9100"]

alerting:
  alertmanagers:
    - static_configs:
        - targets: ["alertmanager:9093"]

rule_files:
  - /etc/prometheus/alerts.yml
```

### 7.2 Alert Rules

```yaml
# monitoring/alerts.yml
groups:
  - name: datamonks-alerts
    rules:
      # High error rate
      - alert: HighErrorRate
        expr: rate(http_requests_total{status=~"5.."}[5m]) / rate(http_requests_total[5m]) > 0.05
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "High error rate detected"
          description: "Error rate is {{ $value | humanizePercentage }} over last 5 minutes"

      # High latency
      - alert: HighLatency
        expr: histogram_quantile(0.95, rate(http_request_duration_seconds_bucket[5m])) > 5
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "High latency detected"
          description: "P95 latency is {{ $value }}s"

      # AI cost spike
      - alert: AICostSpike
        expr: rate(ai_cost_usd_total[1h]) * 3600 > 100
        for: 15m
        labels:
          severity: warning
        annotations:
          summary: "AI cost spike detected"
          description: "AI cost is ${{ $value }}/hour"

      # M-Pesa failures
      - alert: MpesaFailureRate
        expr: rate(mpesa_failures_total[10m]) / rate(mpesa_attempts_total[10m]) > 0.1
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "High M-Pesa failure rate"
          description: "{{ $value | humanizePercentage }} of M-Pesa transactions failing"

      # Database connections
      - alert: DatabaseConnectionsHigh
        expr: pg_stat_activity_count / pg_settings_max_connections > 0.8
        for: 5m
        labels:
          severity: warning
        annotations:
          summary: "Database connections high"
          description: "{{ $value | humanizePercentage }} of max connections in use"

      # Disk usage
      - alert: DiskSpaceLow
        expr: (node_filesystem_avail_bytes / node_filesystem_size_bytes) < 0.15
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "Disk space low"
          description: "Only {{ $value | humanizePercentage }} disk space remaining"
```

### 7.3 Grafana Dashboards

Import these dashboards in Grafana:

**Dashboard 1: API Overview (ID: custom)**
- Request rate (req/sec)
- Error rate (%)
- P50/P95/P99 latency
- Active connections
- WebSocket connections

**Dashboard 2: AI Usage (ID: custom)**
- AI calls per minute (by model)
- Token usage (input/output)
- Cost per hour (USD)
- Intent distribution
- Response quality metrics

**Dashboard 3: Business Metrics (ID: custom)**
- Orders per hour
- Revenue (KES)
- M-Pesa success rate
- Active conversations
- New customers

**Dashboard 4: Infrastructure (ID: 1860)**
- CPU/Memory/Disk per node
- Container resource usage
- Network I/O

---

## 8. Backup & Recovery Procedures

### 8.1 Automated Backups (RDS)

```bash
# RDS automated backups are enabled in Terraform
# Configuration:
#   backup_retention_period = 7
#   backup_window = "03:00-04:00"

# Create manual snapshot before major changes
aws rds create-db-snapshot \
  --db-instance-identifier datamonks-production \
  --db-snapshot-identifier pre-migration-$(date +%Y%m%d)

# List snapshots
aws rds describe-db-snapshots \
  --db-instance-identifier datamonks-production
```

### 8.2 Database Restore

```bash
# Restore from snapshot to a new instance
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier datamonks-production-restored \
  --db-snapshot-identifier SNAPSHOT_ID \
  --db-instance-class db.r6g.xlarge

# After verification, rename instances to swap
aws rds modify-db-instance \
  --db-instance-identifier datamonks-production \
  --new-db-instance-identifier datamonks-production-old \
  --apply-immediately
```

### 8.3 S3 Backup (Media Files)

```bash
# Cross-region replication is enabled
# Daily backup script:
#!/bin/bash
# backup-s3.sh
DATE=$(date +%Y%m%d)
aws s3 sync s3://datamonks-media-production s3://datamonks-media-backup/$DATE/
aws s3api put-object \
  --bucket datamonks-media-backup \
  --key $DATE/README \
  --body <(echo "Backup created: $(date)")

# Run via cron: 0 2 * * * /opt/datamonks/backup-s3.sh
```

### 8.4 Disaster Recovery Runbook

```
SCENARIO: Complete database failure
IMPACT: All data inaccessible
RTO: 30 minutes
RPO: 1 hour (max data loss)

Steps:
1. [0 min]  Alert fired: Database connection failures
2. [1 min]  Confirm failure: Try connecting to RDS directly
3. [2 min]  Notify team via Slack #incidents
4. [3 min]  Identify last successful snapshot
5. [5 min]  Create new RDS instance from snapshot
6. [20 min] New instance available (automated)
7. [22 min] Update application DATABASE_URL to new endpoint
8. [25 min] Restart ECS services to pick up new URL
9. [28 min] Verify: curl /health
10.[30 min] Verify data integrity: run smoke tests
11.[35 min] Post-incident review scheduled
```

---

## 9. Scaling Checklist

### 9.1 Vertical Scaling (Bigger Instances)

```
□ CPU > 70% consistently → Upgrade ECS task CPU
□ Memory > 80% consistently → Upgrade ECS task memory
□ Database CPU > 80% → Upgrade RDS instance class
□ Redis memory > 80% → Upgrade ElastiCache node type
□ Slow queries → Add read replicas
```

### 9.2 Horizontal Scaling (More Instances)

```
□ Request latency P95 > 3s → Increase ECS desired_count
□ Queue depth > 100 → Increase Celery workers
□ Connection pool exhausted → Increase DB pool size
□ WebSocket connections > 1000 per instance → Add instances
```

### 9.3 Database Scaling

```
□ 10K tenants → Current setup handles this
□ 100K tenants → Add RDS read replicas (2-3)
□ 1M+ tenants → Shard by region (Nairobi, Lagos, etc.)
□ Slow queries → Add covering indexes, materialized views
```

### 9.4 Cost Optimization

| Optimization | Savings | Effort |
|-------------|---------|--------|
| Use Graviton instances (ARM) | 20% | Low |
| Reserved Instances (1-year) | 30-40% | Low |
| Savings Plans for Fargate | 20% | Low |
| S3 Intelligent Tiering | 40% (old files) | Low |
| Cloudflare caching | 30% bandwidth | Low |
| Right-size instances | 10-20% | Medium |
| Aurora Serverless v2 | Pay per use | Medium |

---

> **Next Document:** [07-TROUBLESHOOTING.md](07-TROUBLESHOOTING.md) — Common issues and solutions.
