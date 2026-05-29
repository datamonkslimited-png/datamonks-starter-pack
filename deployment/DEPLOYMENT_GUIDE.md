# DataMonks AI Business Assistant Platform - Deployment Guide

> **Version:** 1.0.0 | **Last Updated:** 2025-01-15 | **Author:** DataMonks Engineering Team

---

## Table of Contents

1. [Quick Start Decision Matrix](#1-quick-start-decision-matrix)
2. [Platform Comparison](#2-platform-comparison)
3. [Render.com Deployment (Recommended for MVP)](#3-rendercom-deployment-recommended-for-mvp)
4. [Railway.app Deployment](#4-railwayapp-deployment)
5. [AWS Production Deployment](#5-aws-production-deployment)
6. [Domain & SSL Configuration](#6-domain--ssl-configuration)
7. [Monitoring & Logging](#7-monitoring--logging)
8. [Backup Strategies](#8-backup-strategies)
9. [Scaling Roadmap](#9-scaling-roadmap)
10. [Migration: Render MVP to AWS Production](#10-migration-render-mvp-to-aws-production)
11. [Cost Optimization](#11-cost-optimization)
12. [Troubleshooting](#12-troubleshooting)
13. [Security Checklist](#13-security-checklist)
14. [Appendix](#14-appendix)

---

## 1. Quick Start Decision Matrix

```
                    Are you building an MVP?
                           |
           +---------------+---------------+
           | YES                           | NO
           |                               |
    Do you need African     Are you serving 1000+
    data residency?          concurrent users?
           |                               |
    +------+------+              +--------+--------+
    | YES         | NO           | YES              | NO
    |             |              |                  |
  Use AWS      Use Render    Use AWS              Use Render
  (af-south-1)  (fastest)    (full control)       (cost-effective)
```

| Scenario | Recommended Platform | Why |
|----------|---------------------|-----|
| Fastest time to market | **Render** | Zero-config deployment, auto-scaling |
| African data residency | **AWS af-south-1** | Data stays in Cape Town |
| Predictable costs | **Railway** | Credit-based, transparent pricing |
| Enterprise compliance | **AWS** | Full audit trail, HIPAA/SOC2 ready |
| Developer experience | **Railway** | Modern UI, great CLI |
| Budget < $50/month | **Render** | Cheapest for low traffic |

---

## 2. Platform Comparison

### Feature Comparison Table

| Feature | Render | Railway | AWS |
|---------|--------|---------|-----|
| **Setup time** | 10 mins | 15 mins | 2-4 hours |
| **Monthly cost (MVP)** | $25-45 | $30-60 | $150-200 |
| **Monthly cost (1K tenants)** | $150-300 | $200-400 | $400-800 |
| **SSL** | Auto (Let's Encrypt) | Auto (Let's Encrypt) | Manual (ACM) |
| **Scaling** | Vertical | Horizontal | Full (vertical + horizontal) |
| **PostgreSQL** | Managed (v16) | Docker (configurable) | RDS (v16 + PostGIS) |
| **Redis** | Docker service | Docker service | ElastiCache |
| **Custom domain** | Yes | Yes | Yes + Route53 |
| **CDN** | Built-in | Built-in | CloudFront |
| **DDoS protection** | Basic | Basic | Shield Advanced |
| **Data residency (Africa)** | No | No | Yes (af-south-1) |
| **Free tier** | Yes ($0) | Yes ($5 credit) | Yes (12 months) |
| **CLI tool** | Limited | Excellent (railway CLI) | AWS CLI (comprehensive) |
| **Terraform support** | Limited | No | Full (native) |
| **Backup automation** | Manual | Manual | Full (AWS Backup) |
| **Monitoring** | Dashboard | Dashboard | CloudWatch + X-Ray |
| **Log retention** | 7 days | 30 days | Configurable (unlimited) |

### Pricing Calculator

#### Render.com (MVP: ~50 tenants)

| Service | Plan | Price |
|---------|------|-------|
| PostgreSQL | Starter (1GB RAM, 10GB) | $15/mo |
| Redis | Starter (Docker) | $7/mo |
| FastAPI Backend | Starter (1 CPU) | $7/mo |
| Next.js Frontend | Static Site (Free) | $0/mo |
| Celery Worker | Starter (1 CPU) | $7/mo |
| Celery Beat | Starter (1 CPU) | $7/mo |
| **Total** | | **~$43/mo** |

#### Railway.app (MVP: ~50 tenants)

| Service | Resources | Price |
|---------|-----------|-------|
| PostgreSQL | 1 vCPU, 1GB RAM, 10GB | ~$15/mo |
| Redis | 0.5 vCPU, 0.5GB RAM | ~$8/mo |
| FastAPI Backend | 1 vCPU, 2GB RAM | ~$15/mo |
| Next.js Frontend | Static | ~$5/mo |
| Celery Worker | 1 vCPU, 1GB RAM | ~$10/mo |
| **Total** | | **~$53/mo** |

#### AWS af-south-1 (MVP: ~50 tenants)

| Service | Instance | Price |
|---------|----------|-------|
| ECS Fargate (backend) | 0.5 vCPU, 1GB | ~$18/mo |
| ECS Fargate (celery) | 0.5 vCPU, 1GB | ~$18/mo |
| ECS Fargate (frontend) | 0.25 vCPU, 0.5GB | ~$9/mo |
| RDS PostgreSQL | db.t3.medium | ~$65/mo |
| ElastiCache Redis | cache.t3.micro | ~$15/mo |
| Application Load Balancer | | ~$22/mo |
| S3 (10GB media) | | ~$0.25/mo |
| NAT Gateway (1) | | ~$35/mo |
| CloudWatch Logs | | ~$5/mo |
| **Total** | | **~$187/mo** |

#### AWS Savings with Reserved Instances

| Commitment | RDS Savings | ElastiCache Savings | Total Monthly |
|------------|-------------|---------------------|---------------|
| On-Demand (no commitment) | 0% | 0% | ~$187 |
| 1-year Reserved | 35% | 35% | ~$155 |
| 3-year Reserved | 55% | 55% | ~$135 |
| Savings Plans (Fargate) | - | - | -15% compute |

---

## 3. Render.com Deployment (Recommended for MVP)

### Prerequisites

- [ ] GitHub or GitLab repository with your code
- [ ] Render account (free at [render.com](https://render.com))
- [ ] Domain name (optional, free `.onrender.com` subdomain provided)
- [ ] API keys for: OpenAI, WhatsApp, Paystack

### Step-by-Step Deployment

#### Step 1: Prepare Your Repository

1. Ensure your `render.yaml` is in the repository root:
   ```bash
   cp deployment/render.yaml ./render.yaml
   git add render.yaml
   git commit -m "chore: add Render deployment blueprint"
   git push origin main
   ```

2. Verify your Dockerfiles exist:
   - `backend/Dockerfile` - FastAPI backend
   - `deployment/Dockerfile.celery` - Celery worker
   - `frontend/Dockerfile` or static build config

#### Step 2: Connect to Render

1. Go to [dashboard.render.com/blueprints](https://dashboard.render.com/blueprints)
2. Click **"New Blueprint Instance"**
3. Connect your GitHub/GitLab account if not already connected
4. Select your DataMonks repository
5. Render will detect the `render.yaml` blueprint file automatically

#### Step 3: Configure Environment Variables

During the blueprint setup, Render will prompt for:

| Variable | Required | Description |
|----------|----------|-------------|
| `OPENAI_API_KEY` | Yes | For AI assistant features |
| `WHATSAPP_API_TOKEN` | Yes | For WhatsApp Business API |
| `PAYSTACK_SECRET_KEY` | Yes | For payment processing |
| `ENCRYPTION_KEY` | Yes | 32-byte encryption key |
| `SENTRY_DSN` | No | Error tracking (recommended) |

> **Security Tip:** Use `generateValue: true` in `render.yaml` for auto-generated secrets like `SECRET_KEY` and `JWT_SECRET`.

#### Step 4: Deploy

1. Click **"Apply"** to provision all services
2. Wait 5-10 minutes for all services to come online
3. Your services will be available at:
   - API: `https://datamonks-api.onrender.com`
   - Frontend: `https://datamonks-web.onrender.com`

#### Step 5: Configure Webhooks

1. Go to your WhatsApp Business account
2. Set webhook URL to: `https://datamonks-api.onrender.com/webhooks/whatsapp`
3. Verify with the webhook verify token from Render environment variables

#### Step 6: Verify Deployment

```bash
# Check API health
curl https://datamonks-api.onrender.com/api/v1/health

# Expected response:
# {"status": "healthy", "version": "1.0.0", "timestamp": "2025-01-15T10:30:00Z"}
```

### Render Dashboard Overview

```
Render Dashboard
|
+-- Blueprints
|   +-- datamonks (your blueprint instance)
|
+-- Services
|   +-- datamonks-api (Web Service - FastAPI)
|   +-- datamonks-worker (Worker - Celery)
|   +-- datamonks-beat (Worker - Celery Beat)
|   +-- datamonks-web (Static Site - Next.js)
|   +-- datamonks-db (Private Service - PostgreSQL)
|   +-- datamonks-redis (Private Service - Redis)
|
+-- Environment
|   +-- Environment Variables (all your secrets)
|
+-- Settings
|   +-- Auto-deploy: ON (deploys on git push)
```

### Scaling on Render

| Tier | CPU | RAM | Price | When to Upgrade |
|------|-----|-----|-------|-----------------|
| Free | Shared | 512MB | $0 | Development only |
| Starter | 1 CPU | 2GB | $7/mo | MVP (up to 100 tenants) |
| Standard | 2 CPU | 4GB | $25/mo | 100-500 tenants |
| Pro | 4 CPU | 8GB | $85/mo | 500-2000 tenants |

---

## 4. Railway.app Deployment

### Prerequisites

- [ ] Railway account ([railway.app](https://railway.app))
- [ ] Railway CLI (optional but recommended): `npm i -g @railway/cli`
- [ ] Git repository with your code

### Step-by-Step Deployment

#### Step 1: Install Railway CLI

```bash
npm install -g @railway/cli
railway login
```

#### Step 2: Create Project

```bash
# Navigate to your project
cd /path/to/datamonks-platform

# Initialize Railway project
railway init --name datamonks

# Link to existing project
# railway link
```

#### Step 3: Add Services

```bash
# Add PostgreSQL database
railway add --database postgresql

# Add Redis
railway add --database redis

# Add backend service from Dockerfile
railway add --dockerfile backend/Dockerfile

# Add Celery worker
railway add --dockerfile deployment/Dockerfile.celery
```

#### Step 4: Configure Environment Variables

```bash
# Set environment variables
railway variables --set "OPENAI_API_KEY=sk-..."
railway variables --set "WHATSAPP_API_TOKEN=..."
railway variables --set "DATABASE_URL=${{Postgres.DATABASE_URL}}"
railway variables --set "REDIS_URL=${{Redis.REDIS_URL}}"

# View all variables
railway variables
```

#### Step 5: Deploy

```bash
# Deploy from current directory
railway up

# Or deploy specific service
railway up --service datamonks-api

# View logs
railway logs --service datamonks-api

# Open deployed URL
railway open
```

### Railway.json Configuration

The `railway.json` file in this repository defines service settings. Railway will detect it automatically.

### Railway Pricing Tiers

| Plan | Credits | Price | Suitable For |
|------|---------|-------|-------------|
| Hobby | 500 GB-mo + $5 | $5/mo | MVP, side project |
| Pro | Team usage | $20/seat/mo | Production, team |
| Enterprise | Custom | Custom | Large scale |

---

## 5. AWS Production Deployment

### Architecture Overview

```
                        [ Internet Users ]
                                |
                    [ CloudFront CDN (optional) ]
                                |
                    [ Route53 DNS ]
                                |
                    [ Application Load Balancer ]
                    (HTTPS termination, path-based routing)
                                |
                +---------------+---------------+
                |                               |
        [ /api/*, /webhooks/* ]          [ /* (default) ]
                |                               |
    [ ECS Fargate: Backend ]       [ ECS Fargate: Frontend ]
    (FastAPI + Uvicorn)            (Next.js SSR or static)
                |
    +-----------+-----------+
    |                       |
[RDS PostgreSQL]    [ElastiCache Redis]
(+ PostGIS)          (Celery broker + cache)
    |                       |
[S3 Backups]          [CloudWatch Logs]
```

### Prerequisites

- [ ] AWS Account ([aws.amazon.com](https://aws.amazon.com))
- [ ] AWS CLI installed and configured: `aws configure`
- [ ] Terraform >= 1.7.0 installed: `terraform version`
- [ ] Docker installed and running
- [ ] Domain name registered (Route53 or external registrar)
- [ ] ACM SSL certificate (or let Terraform create one)

### Step-by-Step Deployment

#### Step 1: Clone and Configure

```bash
# Clone the repository
git clone https://github.com/datamonks/platform.git
cd platform/deployment/aws-terraform

# Copy example variables
cp terraform.tfvars.example terraform.tfvars

# Edit terraform.tfvars with your values
nano terraform.tfvars
```

#### Step 2: Configure terraform.tfvars

Key settings to customize:

```hcl
# Required settings
project_name    = "datamonks"
environment     = "production"
aws_region      = "af-south-1"  # or your preferred region

domain_name     = "app.datamonks.africa"
api_subdomain   = "api.datamonks.africa"
route53_zone_id = "Z1234567890ABCDEF"

# Database
db_instance_class = "db.t3.medium"
db_multi_az       = false  # Enable for production HA

# Container resources
backend_task_cpu    = 512
backend_task_memory = 1024
backend_min_count   = 1
backend_max_count   = 4
```

#### Step 3: Initialize Terraform

```bash
terraform init
```

This will download the AWS provider and initialize the backend.

#### Step 4: Review the Plan

```bash
terraform plan
```

Review all resources that will be created:
- VPC with public/private/database subnets
- RDS PostgreSQL with PostGIS
- ElastiCache Redis
- ECS Fargate cluster with 4 services
- Application Load Balancer
- S3 buckets (media, logs, backups)
- CloudWatch log groups
- IAM roles and policies
- Security groups
- Auto-scaling policies

#### Step 5: Apply

```bash
# Set sensitive variables via environment
export TF_VAR_db_password="your-super-secure-password"
export TF_VAR_app_secret_key="your-50-char-secret-key"
export TF_VAR_encryption_key="your-32-byte-encryption-key"
export TF_VAR_openai_api_key="sk-..."
export TF_VAR_whatsapp_api_token="..."
export TF_VAR_paystack_secret_key="sk_..."

# Apply the configuration
terraform apply

# Confirm with 'yes' when prompted
```

This will take 15-25 minutes to complete.

#### Step 6: Build and Push Docker Images

```bash
# Authenticate with ECR
export AWS_REGION=af-south-1
export ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
aws ecr get-login-password --region $AWS_REGION | \
  docker login --username AWS --password-stdin $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com

# Build and push backend
cd ../../backend
docker build -t datamonks-backend:v1.0.0 .
docker tag datamonks-backend:v1.0.0 \
  $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-backend:v1.0.0
docker push $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-backend:v1.0.0

# Build and push Celery worker
docker build -f ../deployment/Dockerfile.celery -t datamonks-celery:v1.0.0 ..
docker tag datamonks-celery:v1.0.0 \
  $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-celery:v1.0.0
docker push $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-celery:v1.0.0

# Build and push frontend
cd ../frontend
docker build -t datamonks-frontend:v1.0.0 .
docker tag datamonks-frontend:v1.0.0 \
  $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-frontend:v1.0.0
docker push $ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-frontend:v1.0.0
```

#### Step 7: Update Terraform with Image Tags

```bash
cd ../deployment/aws-terraform

terraform apply \
  -var="backend_image_repository=$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-backend" \
  -var="backend_image_tag=v1.0.0" \
  -var="celery_image_tag=v1.0.0" \
  -var="frontend_image_repository=$ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com/datamonks-frontend" \
  -var="frontend_image_tag=v1.0.0"
```

#### Step 8: Run Database Migrations

```bash
# Get the cluster name
CLUSTER_NAME=$(terraform output -raw ecs_cluster_name)

# Run migration task
aws ecs run-task \
  --cluster $CLUSTER_NAME \
  --launch-type FARGATE \
  --task-definition datamonks-production-backend \
  --overrides '{"containerOverrides": [{"name": "backend", "command": ["alembic", "upgrade", "head"]}]}' \
  --network-configuration "awsvpcConfiguration={subnets=[$(terraform output -json private_subnet_ids | jq -r '.[0]')],securityGroups=[$(terraform output -raw security_group_ecs)],assignPublicIp=DISABLED}"
```

#### Step 9: Verify Deployment

```bash
# Get the API URL
API_URL=$(terraform output -raw api_url)
echo "API URL: $API_URL"

# Health check
curl -s $API_URL/api/v1/health | jq .

# Expected: {"status": "healthy", "version": "1.0.0", ...}
```

#### Step 10: Configure DNS

If using Route53, Terraform has already created the records. Otherwise, create CNAME/ALIAS records:

| Record Type | Name | Value |
|-------------|------|-------|
| A (ALIAS) | app.datamonks.africa | [ALB DNS name] |
| A (ALIAS) | api.datamonks.africa | [ALB DNS name] |

### AWS Resource Map

| Terraform Resource | AWS Service | Purpose |
|-------------------|-------------|---------|
| `aws_vpc.main` | VPC | Network isolation |
| `aws_subnet.public[]` | Subnet | ALB placement |
| `aws_subnet.private[]` | Subnet | ECS tasks |
| `aws_subnet.database[]` | Subnet | RDS + ElastiCache |
| `aws_db_instance.main` | RDS | PostgreSQL + PostGIS |
| `aws_elasticache_cluster.main` | ElastiCache | Redis |
| `aws_ecs_cluster.main` | ECS | Fargate cluster |
| `aws_ecs_service.backend` | ECS Service | FastAPI containers |
| `aws_ecs_service.celery` | ECS Service | Celery workers |
| `aws_lb.main` | ALB | Load balancing |
| `aws_s3_bucket.media` | S3 | File storage |
| `aws_secretsmanager_secret.app` | Secrets Manager | API keys |
| `aws_cloudwatch_log_group.*` | CloudWatch | Logging |
| `aws_appautoscaling_target.*` | Auto Scaling | Dynamic scaling |

---

## 6. Domain & SSL Configuration

### Free Subdomains (Built-in)

| Platform | API URL | Frontend URL |
|----------|---------|-------------|
| Render | `datamonks-api.onrender.com` | `datamonks-web.onrender.com` |
| Railway | `datamonks-api.railway.app` | `datamonks-web.railway.app` |
| AWS | Set via ALB + Route53 | Set via ALB + Route53 |

### Custom Domain Setup

#### Render

1. Go to **Dashboard > [Service] > Settings > Custom Domains**
2. Click **"Add Custom Domain"**
3. Enter: `app.datamonks.africa`
4. Render provides a CNAME target
5. Add CNAME record in your DNS provider:
   - Name: `app`
   - Value: `[render-provided].onrender.com`
6. SSL certificate is provisioned automatically (Let's Encrypt)

#### Railway

```bash
railway domain --add app.datamonks.africa
# Railway handles SSL automatically
```

#### AWS (Route53 + ACM)

Terraform creates these automatically when `enable_custom_domain = true`:

```bash
# Request certificate
aws acm request-certificate \
  --domain-name app.datamonks.africa \
  --subject-alternative-names api.datamonks.africa \
  --validation-method DNS \
  --region af-south-1

# Validate via DNS (add CNAME records as shown)
# Certificate auto-attaches to ALB via Terraform
```

### SSL Configuration Summary

| Platform | Certificate | Renewal | Wildcard Support |
|----------|------------|---------|-----------------|
| Render | Let's Encrypt | Auto | Yes |
| Railway | Let's Encrypt | Auto | Yes |
| AWS | ACM | Auto | Yes |
| Manual | Certbot | Cron job | No |

---

## 7. Monitoring & Logging

### Render Monitoring

- **Dashboard:** Render provides built-in metrics (CPU, memory, requests)
- **Logs:** `Dashboard > Service > Logs` (7-day retention on free tier)
- **Alerts:** Configure email alerts for service failures

### Railway Monitoring

- **Dashboard:** Resource usage graphs per service
- **Logs:** Real-time log streaming with filtering
- **Metrics:** CPU, memory, network usage

### AWS CloudWatch Monitoring

#### CloudWatch Dashboard

```bash
# Create dashboard
aws cloudwatch put-dashboard --dashboard-name datamonks-production \
  --dashboard-body file://dashboard.json
```

#### Key Metrics to Monitor

| Metric | Namespace | Threshold | Action |
|--------|-----------|-----------|--------|
| CPU Utilization | AWS/ECS | > 70% for 5 min | Scale out |
| Memory Utilization | AWS/ECS | > 75% for 5 min | Scale out |
| Request Count | AWS/ApplicationELB | > 1000/target | Scale out |
| DB CPU | AWS/RDS | > 80% for 10 min | Upgrade instance |
| DB Free Storage | AWS/RDS | < 5GB | Expand storage |
| Redis Memory | AWS/ElastiCache | > 80% | Upgrade node |
| 5xx Errors | AWS/ApplicationELB | > 10/min | Alert on-call |

#### Setting Up Alerts

```bash
# Create SNS topic for alerts
aws sns create-topic --name datamonks-alerts

# Subscribe email
aws sns subscribe \
  --topic-arn arn:aws:sns:af-south-1:ACCOUNT:datamonks-alerts \
  --protocol email \
  --notification-endpoint ops@datamonks.africa

# CloudWatch alarms are created automatically by Terraform
# when enable_alarms = true
```

### Third-Party Monitoring (Recommended)

| Tool | Purpose | Integration |
|------|---------|-------------|
| **Sentry** | Error tracking | Set `SENTRY_DSN` env var |
| **Datadog** | Full observability | Agent on ECS or AWS integration |
| **New Relic** | APM | Python agent in Dockerfile |
| **UptimeRobot** | External uptime checks | Ping `/api/v1/health` every 5 min |
| **Statuspage** | Public status page | Integrate with CloudWatch |

### Logging Best Practices

```python
# In your FastAPI app, use structured logging
import structlog

logger = structlog.get_logger()

# Good: Structured log with context
logger.info(
    "conversation_completed",
    tenant_id=tenant.id,
    conversation_id=conv.id,
    message_count=len(messages),
    duration_ms=elapsed,
    ai_model_used="gpt-4o-mini"
)

# Bad: Unstructured log
logger.info(f"Conversation {conv.id} completed with {len(messages)} messages")
```

---

## 8. Backup Strategies

### Database Backups

#### Render PostgreSQL

```bash
# Manual backup via pg_dump
pg_dump $DATABASE_URL > backup_$(date +%Y%m%d).sql

# Restore
psql $DATABASE_URL < backup_20250115.sql
```

Render provides automated daily backups (7-day retention on Starter plan).

#### AWS RDS Automated Backups

```bash
# Automated backups are configured in Terraform:
# backup_retention_period = 7
# backup_window = "02:00-03:00"

# Create manual snapshot
aws rds create-db-snapshot \
  --db-instance-identifier datamonks-production-postgres \
  --db-snapshot-identifier datamonks-$(date +%Y%m%d)

# Restore from snapshot
aws rds restore-db-instance-from-db-snapshot \
  --db-instance-identifier datamonks-production-postgres-restored \
  --db-snapshot-identifier datamonks-20250115
```

#### Cross-Region Backup to S3

```bash
# Automated daily backup to S3
pg_dump $DATABASE_URL | gzip | \
  aws s3 cp - s3://datamonks-backups/db/$(date +%Y%m%d_%H%M%S).sql.gz

# Lifecycle: 30 days in S3 Standard, then move to Glacier
# Retention: 1 year
```

### S3 Media Backups

```bash
# Enable versioning (already done in Terraform)
# Cross-region replication:

aws s3api put-bucket-replication \
  --bucket datamonks-media-production \
  --replication-configuration file://replication.json
```

### Disaster Recovery Plan

| Scenario | RTO | RPO | Recovery Steps |
|----------|-----|-----|----------------|
| Single AZ failure | 15 min | 0 (Multi-AZ) | Auto-failover |
| Full region failure | 4 hours | 1 hour | Restore snapshot to secondary region |
| Accidental data deletion | 30 min | 1 hour | Point-in-time restore |
| Ransomware/encryption | 2 hours | 24 hours | Restore from S3 backup |

---

## 9. Scaling Roadmap

### Phase 1: MVP (0-100 tenants)

| Resource | Config | Monthly Cost |
|----------|--------|-------------|
| Backend | 1x 0.5 vCPU, 1GB | $18 (AWS) |
| Database | db.t3.medium | $65 (AWS) |
| Redis | cache.t3.micro | $15 (AWS) |
| **Total** | | **~$150** |

### Phase 2: Growth (100-1,000 tenants)

| Resource | Config | Monthly Cost |
|----------|--------|-------------|
| Backend | 2-4x 1 vCPU, 2GB | $75-150 |
| Celery | 2x 1 vCPU, 2GB | $75 |
| Database | db.r6g.large (Multi-AZ) | $200 |
| Redis | cache.r6g.large | $100 |
| CDN | CloudFront | $50 |
| **Total** | | **~$500-650** |

### Phase 3: Scale (1,000-10,000 tenants)

| Resource | Config | Monthly Cost |
|----------|--------|-------------|
| Backend | 4-10x 2 vCPU, 4GB | $300-750 |
| Celery | 4-8x 1 vCPU, 2GB | $150-300 |
| Database | db.r6g.xlarge (Multi-AZ) | $500 |
| Redis | cache.r6g.xlarge (cluster) | $300 |
| CDN | CloudFront + Edge | $200 |
| **Total** | | **~$1,450-2,050** |

### Scaling Triggers

Monitor these metrics to know when to scale:

```python
# auto_scale_rules.py
SCALING_RULES = {
    "backend_cpu": {
        "threshold": 70,      # Scale out if > 70% for 5 min
        "cooldown": 300,       # 5 minutes between scale actions
        "max_tasks": 10,
    },
    "db_cpu": {
        "threshold": 80,
        "action": "upgrade_instance",  # db.t3.medium -> db.r6g.large
    },
    "db_storage": {
        "threshold_gb": 80,   # Alert at 80% storage usage
        "action": "expand_storage",
    },
    "redis_memory": {
        "threshold": 80,
        "action": "upgrade_node",
    },
    "response_time_p99": {
        "threshold_ms": 2000,  # Scale if P99 latency > 2s
        "action": "scale_out",
    },
}
```

---

## 10. Migration: Render MVP to AWS Production

### When to Migrate

| Signal | Meaning | Action |
|--------|---------|--------|
| Render bill > $150/mo | Outgrowing Render | Plan migration |
| Need African data residency | Compliance requirement | Migrate to AWS af-south-1 |
| Need dedicated resources | Noisy neighbors | Move to AWS |
| Need advanced security | WAF, GuardDuty | Migrate to AWS |
| Multi-region requirement | Disaster recovery | AWS is the answer |

### Migration Steps

```
Week 1: Preparation
|- Day 1-2: Set up AWS infrastructure with Terraform
|- Day 3: Create migration script for data export/import
|- Day 4: Test migration in staging environment
|- Day 5: Performance testing on AWS

Week 2: Data Migration
|- Day 1: Export PostgreSQL data from Render
|- Day 2: Import to AWS RDS
|- Day 3: Verify data integrity
|- Day 4: Set up replication (optional)
|- Day 5: DNS cutover rehearsal

Week 3: Cutover
|- Day 1: Deploy application to AWS
|- Day 2: Run smoke tests
|- Day 3: Update DNS (lower TTL first)
|- Day 4: Monitor closely
|- Day 5: Decommission Render (keep as backup)
```

### Migration Script

```bash
#!/bin/bash
# migrate-render-to-aws.sh

set -euo pipefail

# Configuration
RENDER_DB_URL="postgresql://..."
AWS_DB_URL="postgresql://datamonks_admin:password@datamonks-production-postgres.XXXXXXXX.af-south-1.rds.amazonaws.com:5432/datamonks"
S3_BACKUP_BUCKET="datamonks-backups-production"

TIMESTAMP=$(date +%Y%m%d_%H%M%S)
DUMP_FILE="datamonks_migration_${TIMESTAMP}.sql"

echo "=== DataMonks Migration: Render -> AWS ==="
echo "Timestamp: $TIMESTAMP"

# Step 1: Export from Render
echo "[1/5] Exporting from Render PostgreSQL..."
pg_dump "$RENDER_DB_URL" \
  --verbose \
  --no-owner \
  --no-privileges \
  --clean \
  --if-exists \
  > "$DUMP_FILE"
echo "Export complete: $(du -h $DUMP_FILE | cut -f1)"

# Step 2: Upload to S3 for safety
echo "[2/5] Uploading to S3..."
gzip "$DUMP_FILE"
aws s3 cp "${DUMP_FILE}.gz" "s3://${S3_BACKUP_BUCKET}/migrations/"
echo "Upload complete"

# Step 3: Prepare target database
echo "[3/5] Preparing AWS RDS..."
psql "$AWS_DB_URL" -c "DROP SCHEMA public CASCADE; CREATE SCHEMA public;"
psql "$AWS_DB_URL" -c "CREATE EXTENSION IF NOT EXISTS postgis;"
psql "$AWS_DB_URL" -c "CREATE EXTENSION IF NOT EXISTS pg_trgm;"
echo "Target database prepared"

# Step 4: Import to AWS
echo "[4/5] Importing to AWS RDS..."
gunzip "${DUMP_FILE}.gz"
psql "$AWS_DB_URL" < "$DUMP_FILE"
echo "Import complete"

# Step 5: Verify
echo "[5/5] Verifying migration..."
RENDER_COUNT=$(psql "$RENDER_DB_URL" -t -c "SELECT count(*) FROM conversations;" | xargs)
AWS_COUNT=$(psql "$AWS_DB_URL" -t -c "SELECT count(*) FROM conversations;" | xargs)

echo "Table counts comparison:"
echo "  Render: $RENDER_COUNT conversations"
echo "  AWS:    $AWS_COUNT conversations"

if [ "$RENDER_COUNT" = "$AWS_COUNT" ]; then
    echo "SUCCESS: Migration verified!"
else
    echo "WARNING: Count mismatch detected! Manual verification needed."
fi

# Cleanup
rm -f "$DUMP_FILE" "${DUMP_FILE}.gz"
echo "Migration complete!"
```

### Zero-Downtime Migration Strategy

1. **Preparation Phase** (1 week before):
   - Set up AWS infrastructure
   - Lower DNS TTL to 300 seconds
   - Set up database replication (optional)

2. **Sync Phase**:
   - Continuous sync from Render to AWS
   - Run both platforms in parallel

3. **Cutover Phase** (5 minutes downtime):
   - Pause writes to Render
   - Final data sync
   - Switch DNS to AWS
   - Verify health checks pass

4. **Rollback Plan**:
   - Keep Render running for 48 hours
   - DNS switch takes ~5 minutes to propagate
   - Database can be re-synced if needed

---

## 11. Cost Optimization

### AWS Cost Optimization Strategies

| Strategy | Savings | Implementation |
|----------|---------|----------------|
| Reserved Instances (1-year) | 35-40% | Commit to 1-year RDS/ElastiCache |
| Reserved Instances (3-year) | 55-60% | Commit to 3-year RDS/ElastiCache |
| Savings Plans (Fargate) | 15-30% | Compute commitment |
| Fargate Spot | 70% | Use for non-critical Celery workers |
| S3 Intelligent-Tiering | 40% | Auto-archive old media |
| RDS Storage Autoscaling | Prevent waste | Only pay for what you use |

### Free Tier Maximization (First 12 Months on AWS)

| Service | Free Tier | Usage |
|---------|-----------|-------|
| EC2 | 750 hours/month t3.micro | Dev/test servers |
| S3 | 5GB standard storage | Media storage |
| RDS | 750 hours db.t3.micro | Development DB |
| CloudWatch | 10 metrics, 10 alarms | Basic monitoring |
| Lambda | 1M requests/month | Utility functions |

### Cost Monitoring

```bash
# Set up AWS Budgets
aws budgets create-budget \
  --account-id $(aws sts get-caller-identity --query Account --output text) \
  --budget file://budget.json \
  --notifications-with-subscribers file://notifications.json
```

---

## 12. Troubleshooting

### Common Issues

#### Render

| Issue | Cause | Solution |
|-------|-------|----------|
| Build fails | Dockerfile error | Check `docker build` locally first |
| Service "crashed" | Health check failing | Check `/api/v1/health` endpoint |
| High memory usage | Memory leak | Set `max_tasks_per_child` for Celery |
| Slow response | Cold start | Upgrade to paid plan (no sleep) |

#### Railway

| Issue | Cause | Solution |
|-------|-------|----------|
| Service "deploying" forever | Build issue | Check `railway logs` |
| Out of credits | Usage exceeded | Upgrade plan or add credits |
| Database connection refused | Network issue | Check service linking |

#### AWS

| Issue | Cause | Solution |
|-------|-------|----------|
| ECS task won't start | Image not found | Push image to ECR |
| Health check failing | Security group | Allow ALB -> ECS traffic |
| 502 Bad Gateway | Target group | Verify container port matches |
| High latency | RDS undersized | Upgrade db.t3.medium to db.r6g.large |
| Out of memory | Fargate too small | Increase task memory in Terraform |
| Task cycling | App crash | Check CloudWatch Logs |

### Debug Commands

```bash
# Check ECS service status
aws ecs describe-services \
  --cluster datamonks-cluster \
  --services datamonks-production-backend

# View recent logs
aws logs tail /ecs/datamonks-production/backend --follow

# Check task stopped reason
aws ecs describe-tasks \
  --cluster datamonks-cluster \
  --tasks $(aws ecs list-tasks --cluster datamonks-cluster --query 'taskArns[0]' --output text) \
  --query 'tasks[0].stoppedReason'

# Test database connectivity from ECS
aws ecs execute-command \
  --cluster datamonks-cluster \
  --task [TASK_ID] \
  --container backend \
  --interactive \
  --command "psql \$DATABASE_URL -c 'SELECT version();'"

# Check ALB target health
aws elbv2 describe-target-health \
  --target-group-arn [TARGET_GROUP_ARN]

# Redis connectivity test
redis-cli -h [REDIS_ENDPOINT] -p 6379 ping
```

---

## 13. Security Checklist

### Pre-Deployment Security Review

- [ ] All secrets stored in Secrets Manager / environment variables (not in code)
- [ ] Database encryption at rest enabled
- [ ] SSL/TLS enforced (HTTPS only, HSTS headers)
- [ ] Security groups restrict access (least privilege)
- [ ] No database public accessibility
- [ ] Container images scanned for vulnerabilities
- [ ] Rate limiting configured on API endpoints
- [ ] CORS properly configured (not `*`)
- [ ] Input validation on all user inputs
- [ ] SQL injection prevention (parameterized queries)
- [ ] XSS protection headers enabled
- [ ] Webhook verification tokens implemented
- [ ] API keys rotated regularly
- [ ] MFA enabled on all cloud accounts
- [ ] Backups encrypted and tested
- [ ] Logging enabled for all security events
- [ ] DDoS protection considered (AWS Shield)

### WhatsApp Webhook Security

```python
# webhook_verification.py
import hmac
import hashlib

def verify_whatsapp_signature(payload: bytes, signature: str, app_secret: str) -> bool:
    """Verify WhatsApp webhook signature."""
    expected = hmac.new(
        app_secret.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()
    return hmac.compare_digest(f"sha256={expected}", signature)
```

---

## 14. Appendix

### A. Environment Variables Reference

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `APP_ENV` | Yes | `production` | Environment name |
| `DEBUG` | No | `false` | Enable debug mode |
| `SECRET_KEY` | Yes | - | JWT/session encryption |
| `ENCRYPTION_KEY` | Yes | - | Database field encryption |
| `DATABASE_URL` | Yes | - | PostgreSQL connection string |
| `REDIS_URL` | Yes | - | Redis connection string |
| `CELERY_BROKER_URL` | Yes | - | Celery message broker |
| `OPENAI_API_KEY` | Yes | - | OpenAI API key |
| `WHATSAPP_API_TOKEN` | Yes | - | WhatsApp Business API |
| `PAYSTACK_SECRET_KEY` | Yes | - | Payment processing |
| `SENTRY_DSN` | No | - | Error tracking |
| `FRONTEND_URL` | Yes | - | Frontend application URL |
| `API_URL` | Yes | - | API base URL |
| `S3_MEDIA_BUCKET` | No | - | S3 bucket for uploads |
| `AWS_REGION` | No | `af-south-1` | AWS region |
| `LOG_LEVEL` | No | `INFO` | Logging level |
| `RATE_LIMIT_PER_MINUTE` | No | `100` | API rate limit |

### B. Useful Commands

```bash
# Docker
# ------
docker-compose up -d                    # Start all services locally
docker-compose logs -f api              # Follow API logs
docker-compose exec api bash            # Shell into API container
docker system prune -f                  # Clean up unused Docker resources

# Terraform
# ----------
terraform plan                          # Preview changes
terraform apply                         # Apply changes
terraform destroy                       # Destroy all resources
terraform state list                    # List managed resources
terraform show                          # Show current state
terraform output                        # Show outputs
terraform fmt -recursive                # Format all files
terraform validate                      # Validate configuration

# AWS
# ---
aws ecs list-services --cluster NAME    # List ECS services
aws logs tail GROUP --follow            # Follow CloudWatch logs
aws rds describe-db-instances           # List RDS instances
aws elasticache describe-cache-clusters # List ElastiCache clusters

# Database
# --------
alembic revision --autogenerate -m "description"  # Create migration
alembic upgrade head                                # Run migrations
alembic downgrade -1                                # Rollback one
pg_dump $DATABASE_URL > backup.sql                  # Backup
psql $DATABASE_URL < backup.sql                     # Restore

# Redis
# -----
redis-cli -h HOST -p 6379 ping                      # Test connection
redis-cli -h HOST -p 6379 monitor                   # Monitor commands
redis-cli -h HOST -p 6379 info memory               # Memory usage
```

### C. Support Contacts

| Platform | Support Channel | Response Time |
|----------|----------------|---------------|
| Render | render.com/support | 24-48 hours |
| Railway | discord.gg/railway | Community (fast) |
| AWS | AWS Support Center | 12-24 hours (Business) |
| DataMonks | engineering@datamonks.africa | 4-8 hours |

### D. Changelog

| Version | Date | Changes |
|---------|------|---------|
| 1.0.0 | 2025-01-15 | Initial deployment guide |

---

**Copyright (c) 2025 DataMonks. All rights reserved.**

For questions or issues with this guide, contact:
- Email: engineering@datamonks.africa
- Slack: #deployments
