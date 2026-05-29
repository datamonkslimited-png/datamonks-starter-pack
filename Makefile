# =============================================================================
# DataMonks AI Business Assistant Platform — Makefile
# =============================================================================
# Convenient commands for development, deployment, and operations.
# Run `make help` to see all available commands.
# =============================================================================

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
COMPOSE_FILE := docker-compose.yml
COMPOSE_DEV := docker-compose.yml
PROJECT_NAME := datamonks
BACKEND_SERVICE := backend
FRONTEND_SERVICE := frontend
POSTGRES_SERVICE := postgres
REDIS_SERVICE := redis
CELERY_WORKER := celery-worker
CELERY_BEAT := celery-beat
NGINX_SERVICE := nginx

# Colors for terminal output
BLUE := \033[36m
GREEN := \033[32m
YELLOW := \033[33m
RED := \033[31m
RESET := \033[0m

# ---------------------------------------------------------------------------
# Default Target
# ---------------------------------------------------------------------------
.DEFAULT_GOAL := help

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------
.PHONY: help
help: ## Show this help message
	@echo ""
	@echo "$(BLUE)╔══════════════════════════════════════════════════════════════╗$(RESET)"
	@echo "$(BLUE)║     DataMonks AI Business Assistant Platform — Makefile      ║$(RESET)"
	@echo "$(BLUE)╚══════════════════════════════════════════════════════════════╝$(RESET)"
	@echo ""
	@echo "$(GREEN)Available Commands:$(RESET)"
	@echo ""
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | sort | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(YELLOW)%-20s$(RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo "$(GREEN)Examples:$(RESET)"
	@echo "  make build          # Build all Docker images"
	@echo "  make up             # Start all services in detached mode"
	@echo "  make logs           # Follow logs from all services"
	@echo "  make shell          # Open a shell in the backend container"
	@echo ""

# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------
.PHONY: build
build: ## Build all Docker images (backend, frontend, nginx)
	@echo "$(BLUE)🔨 Building DataMonks Docker images...$(RESET)"
	DOCKER_BUILDKIT=1 docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) build --parallel
	@echo "$(GREEN)✅ Build complete!$(RESET)"

.PHONY: build-backend
build-backend: ## Build only the backend image
	@echo "$(BLUE)🔨 Building backend image...$(RESET)"
	DOCKER_BUILDKIT=1 docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) build $(BACKEND_SERVICE)

.PHONY: build-frontend
build-frontend: ## Build only the frontend image
	@echo "$(BLUE)🔨 Building frontend image...$(RESET)"
	DOCKER_BUILDKIT=1 docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) build $(FRONTEND_SERVICE)

.PHONY: build-no-cache
build-no-cache: ## Build all images without cache (clean build)
	@echo "$(BLUE)🧹 Building all images without cache...$(RESET)"
	DOCKER_BUILDKIT=1 docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) build --no-cache --parallel
	@echo "$(GREEN)✅ Clean build complete!$(RESET)"

# ---------------------------------------------------------------------------
# Start / Stop
# ---------------------------------------------------------------------------
.PHONY: up
up: ## Start all services in detached mode
	@echo "$(BLUE)🚀 Starting DataMonks services...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) up -d
	@echo ""
	@echo "$(GREEN)✅ All services started!$(RESET)"
	@echo ""
	@echo "$(BLUE)Service URLs:$(RESET)"
	@echo "  Frontend:  http://localhost       (via Nginx)"
	@echo "  Backend:   http://localhost:8000  (direct)"
	@echo "  API Docs:  http://localhost:8000/docs"
	@echo "  Frontend:  http://localhost:3000  (direct)"
	@echo ""
	@sleep 2
	@make status

.PHONY: up-frontend
up-frontend: ## Start only frontend and nginx (for frontend development)
	@echo "$(BLUE)🚀 Starting frontend + nginx only...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) up -d $(FRONTEND_SERVICE) $(NGINX_SERVICE)

.PHONY: up-backend
up-backend: ## Start only backend infrastructure (postgres, redis, backend, celery)
	@echo "$(BLUE)🚀 Starting backend services only...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) up -d $(POSTGRES_SERVICE) $(REDIS_SERVICE) $(BACKEND_SERVICE) $(CELERY_WORKER) $(CELERY_BEAT)

.PHONY: down
down: ## Stop and remove all containers
	@echo "$(BLUE)🛑 Stopping DataMonks services...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) down
	@echo "$(GREEN)✅ All services stopped!$(RESET)"

.PHONY: down-volumes
down-volumes: ## Stop and remove all containers AND volumes (⚠️ DATA LOSS)
	@echo "$(RED)⚠️  This will REMOVE all data volumes including the database!$(RESET)"
	@read -p "Are you sure? [y/N] " confirm && [ "$$confirm" = "y" ] || exit 1
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) down -v
	@echo "$(GREEN)✅ All services and volumes removed!$(RESET)"

.PHONY: restart
restart: down up ## Restart all services (stop + start)

.PHONY: restart-backend
restart-backend: ## Restart only the backend service
	@echo "$(BLUE)🔄 Restarting backend...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) restart $(BACKEND_SERVICE)

# ---------------------------------------------------------------------------
# Logs
# ---------------------------------------------------------------------------
.PHONY: logs
logs: ## Follow logs from all services
	@echo "$(BLUE)📜 Following logs (Ctrl+C to exit)...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100

.PHONY: logs-backend
logs-backend: ## Follow backend logs only
	@echo "$(BLUE)📜 Following backend logs...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100 $(BACKEND_SERVICE)

.PHONY: logs-frontend
logs-frontend: ## Follow frontend logs only
	@echo "$(BLUE)📜 Following frontend logs...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100 $(FRONTEND_SERVICE)

.PHONY: logs-celery
logs-celery: ## Follow celery worker logs only
	@echo "$(BLUE)📜 Following celery worker logs...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100 $(CELERY_WORKER)

.PHONY: logs-postgres
logs-postgres: ## Follow PostgreSQL logs only
	@echo "$(BLUE)📜 Following PostgreSQL logs...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100 $(POSTGRES_SERVICE)

.PHONY: logs-nginx
logs-nginx: ## Follow Nginx logs only
	@echo "$(BLUE)📜 Following Nginx logs...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) logs -f --tail=100 $(NGINX_SERVICE)

# ---------------------------------------------------------------------------
# Status & Health
# ---------------------------------------------------------------------------
.PHONY: status
status: ## Show status of all services
	@echo "$(BLUE)📊 DataMonks Service Status:$(RESET)"
	@echo ""
	@docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) ps
	@echo ""
	@echo "$(BLUE)Health Summary:$(RESET)"
	@docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) ps --format "table {{.Name}}\t{{.Status}}\t{{.Health}}" 2>/dev/null || true

.PHONY: health
health: ## Run comprehensive health checks on all services
	@echo "$(BLUE)🏥 Running health checks...$(RESET)"
	@echo ""
	@docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) /app/infrastructure/healthcheck.sh all 2>/dev/null || \
		bash infrastructure/healthcheck.sh all

# ---------------------------------------------------------------------------
# Database Operations
# ---------------------------------------------------------------------------
.PHONY: migrate
migrate: ## Run database migrations (Alembic upgrade)
	@echo "$(BLUE)🗄️  Running database migrations...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		alembic upgrade head
	@echo "$(GREEN)✅ Migrations complete!$(RESET)"

.PHONY: migrate-down
migrate-down: ## Rollback last database migration (Alembic downgrade)
	@echo "$(YELLOW)⚠️  Rolling back last migration...$(RESET)"
	@read -p "Are you sure? [y/N] " confirm && [ "$$confirm" = "y" ] || exit 1
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		alembic downgrade -1
	@echo "$(GREEN)✅ Rollback complete!$(RESET)"

.PHONY: migrate-history
migrate-history: ## Show migration history
	@echo "$(BLUE)📜 Migration History:$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		alembic history --verbose

.PHONY: migrate-create
migrate-create: ## Create a new migration (prompt for message)
	@echo "$(BLUE)📝 Creating new migration...$(RESET)"
	@read -p "Migration message: " message; \
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		alembic revision --autogenerate -m "$$message"

.PHONY: seed
seed: ## Seed the database with initial data
	@echo "$(BLUE)🌱 Seeding database...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		python -m app.seed
	@echo "$(GREEN)✅ Database seeded!$(RESET)"

.PHONY: db-shell
db-shell: ## Open PostgreSQL interactive shell
	@echo "$(BLUE)🐘 Opening PostgreSQL shell...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(POSTGRES_SERVICE) \
		psql -U $(POSTGRES_USER) -d $(POSTGRES_DB)

.PHONY: db-backup
db-backup: ## Backup PostgreSQL database to ./backups/
	@echo "$(BLUE)💾 Backing up database...$(RESET)"
	@mkdir -p backups
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec -T $(POSTGRES_SERVICE) \
		pg_dump -U $(POSTGRES_USER) -d $(POSTGRES_DB) --clean --if-exists \
		> backups/datamonks_backup_$$(date +%Y%m%d_%H%M%S).sql
	@echo "$(GREEN)✅ Backup saved to ./backups/$(RESET)"

.PHONY: db-restore
db-restore: ## Restore PostgreSQL database from backup file
	@echo "$(BLUE)📂 Available backups:$(RESET)"
	@ls -1t backups/*.sql 2>/dev/null | head -5 || echo "  No backups found!"
	@echo ""
	@read -p "Backup filename (from backups/): " file; \
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec -T $(POSTGRES_SERVICE) \
		psql -U $(POSTGRES_USER) -d $(POSTGRES_DB) < "backups/$$file"
	@echo "$(GREEN)✅ Database restored!$(RESET)"

# ---------------------------------------------------------------------------
# Shell Access
# ---------------------------------------------------------------------------
.PHONY: shell
shell: ## Open a bash shell in the backend container
	@echo "$(BLUE)🐚 Opening backend shell...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) /bin/bash

.PHONY: shell-frontend
shell-frontend: ## Open a shell in the frontend container
	@echo "$(BLUE)🐚 Opening frontend shell...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(FRONTEND_SERVICE) /bin/sh

.PHONY: shell-postgres
shell-postgres: ## Open a shell in the PostgreSQL container
	@echo "$(BLUE)🐚 Opening PostgreSQL shell...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(POSTGRES_SERVICE) /bin/bash

# ---------------------------------------------------------------------------
# Testing
# ---------------------------------------------------------------------------
.PHONY: test
test: ## Run backend tests
	@echo "$(BLUE)🧪 Running backend tests...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		pytest app/tests/ -v --tb=short --color=yes
	@echo "$(GREEN)✅ Tests complete!$(RESET)"

.PHONY: test-coverage
test-coverage: ## Run backend tests with coverage report
	@echo "$(BLUE)🧪 Running tests with coverage...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		pytest app/tests/ -v --tb=short --color=yes \
		--cov=app --cov-report=term-missing --cov-report=html
	@echo "$(GREEN)✅ Coverage report generated!$(RESET)"

.PHONY: test-integration
test-integration: ## Run integration tests
	@echo "$(BLUE)🔗 Running integration tests...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		pytest app/tests/integration/ -v --tb=short --color=yes
	@echo "$(GREEN)✅ Integration tests complete!$(RESET)"

# ---------------------------------------------------------------------------
# Linting & Formatting
# ---------------------------------------------------------------------------
.PHONY: lint
lint: ## Run linting on backend code
	@echo "$(BLUE)🔍 Running linter...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		flake8 app/ --count --select=E9,F63,F7,F82 --show-source --statistics
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		flake8 app/ --count --exit-zero --max-complexity=10 --max-line-length=127 --statistics

.PHONY: format
format: ## Format backend code with black
	@echo "$(BLUE)✨ Formatting code...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		black app/

.PHONY: typecheck
typecheck: ## Run type checking with mypy
	@echo "$(BLUE)🔍 Running type checker...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) exec $(BACKEND_SERVICE) \
		mypy app/ --ignore-missing-imports

# ---------------------------------------------------------------------------
# Cleanup
# ---------------------------------------------------------------------------
.PHONY: clean
clean: ## Stop all services, remove volumes, and rebuild from scratch
	@echo "$(RED)🧹 Cleaning everything...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) down -v --rmi local --remove-orphans
	docker system prune -f --volumes
	@echo "$(GREEN)✅ Cleanup complete! Run 'make build up' to start fresh.$(RESET)"

.PHONY: clean-images
clean-images: ## Remove all DataMonks Docker images
	@echo "$(RED)🧹 Removing DataMonks Docker images...$(RESET)"
	@docker images --filter "reference=$(PROJECT_NAME)*" --format "{{.Repository}}:{{.Tag}}" | xargs -r docker rmi -f
	@echo "$(GREEN)✅ Images removed!$(RESET)"

.PHONY: prune
prune: ## Prune Docker system (images, containers, networks, volumes)
	@echo "$(RED)🧹 Pruning Docker system...$(RESET)"
	@read -p "Are you sure? This removes unused data across ALL projects. [y/N] " confirm && [ "$$confirm" = "y" ] || exit 1
	docker system prune -f --all --volumes
	@echo "$(GREEN)✅ Docker system pruned!$(RESET)"

# ---------------------------------------------------------------------------
# Development Helpers
# ---------------------------------------------------------------------------
.PHONY: dev-backend
dev-backend: ## Start backend in development mode with hot reload
	@echo "$(BLUE)🔧 Starting backend in development mode...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) run --rm --service-ports \
		$(BACKEND_SERVICE) uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload

.PHONY: makemigrations
makemigrations: migrate-create ## Alias for migrate-create

.PHONY: requirements
requirements: ## Generate requirements.txt from pyproject.toml or poetry.lock
	@echo "$(BLUE)📋 Updating requirements...$(RESET)"
	cd backend && poetry export -f requirements.txt --output requirements.txt --without-hashes 2>/dev/null || \
	pip freeze > requirements.txt
	@echo "$(GREEN)✅ requirements.txt updated!$(RESET)"

# ---------------------------------------------------------------------------
# Production Deployment
# ---------------------------------------------------------------------------
.PHONY: prod-build
prod-build: ## Build production-optimized images
	@echo "$(BLUE)🏭 Building production images...$(RESET)"
	DOCKER_BUILDKIT=1 docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) build --parallel --no-cache

.PHONY: prod-up
prod-up: ## Start services in production mode (detached, restart always)
	@echo "$(BLUE)🚀 Starting production deployment...$(RESET)"
	docker compose -f $(COMPOSE_FILE) -p $(PROJECT_NAME) up -d --remove-orphans

.PHONY: prod-logs
prod-logs: ## Follow production logs
	@make logs

# ---------------------------------------------------------------------------
# SSL / HTTPS Setup
# ---------------------------------------------------------------------------
.PHONY: ssl-selfsigned
ssl-selfsigned: ## Generate self-signed SSL certificates for local HTTPS testing
	@echo "$(BLUE)🔐 Generating self-signed SSL certificates...$(RESET)"
	@mkdir -p infrastructure/ssl
	@openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
		-keyout infrastructure/ssl/key.pem \
		-out infrastructure/ssl/cert.pem \
		-subj "/C=KE/ST=Nairobi/L=Nairobi/O=DataMonks/OU=Engineering/CN=localhost" \
		-addext "subjectAltName=DNS:localhost,DNS:*.localhost,IP:127.0.0.1"
	@echo "$(GREEN)✅ Self-signed certificates created in infrastructure/ssl/$(RESET)"

# ---------------------------------------------------------------------------
# Info
# ---------------------------------------------------------------------------
.PHONY: info
info: ## Show project information and service endpoints
	@echo "$(BLUE)╔══════════════════════════════════════════════════════════════╗$(RESET)"
	@echo "$(BLUE)║              DataMonks Platform Information                  ║$(RESET)"
	@echo "$(BLUE)╚══════════════════════════════════════════════════════════════╝$(RESET)"
	@echo ""
	@echo "$(GREEN)Services:$(RESET)"
	@echo "  PostgreSQL  172.20.0.10:5432   (PostGIS + pgvector)"
	@echo "  Redis       172.20.0.20:6379   (Cache + Celery Broker)"
	@echo "  Backend     172.20.0.30:8000   (FastAPI + Uvicorn)"
	@echo "  Celery      172.20.0.31        (Background Workers)"
	@echo "  Celery Beat 172.20.0.32        (Task Scheduler)"
	@echo "  Frontend    172.20.0.40:3000   (Next.js 14)"
	@echo "  Nginx       172.20.0.50:80/443 (Reverse Proxy)"
	@echo ""
	@echo "$(GREEN)Public URLs:$(RESET)"
	@echo "  Application: http://localhost/"
	@echo "  API:         http://localhost/api/v1/"
	@echo "  API Docs:    http://localhost/docs"
	@echo "  Health:      http://localhost/api/v1/health"
	@echo ""
	@echo "$(GREEN)Internal URLs (container-to-container):$(RESET)"
	@echo "  Backend:     http://backend:8000"
	@echo "  Frontend:    http://frontend:3000"
	@echo "  PostgreSQL:  postgres:5432"
	@echo "  Redis:       redis:6379"
	@echo ""

# =============================================================================
# End of Makefile
# =============================================================================