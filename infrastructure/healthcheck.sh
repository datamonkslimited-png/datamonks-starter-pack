#!/usr/bin/env bash
# =============================================================================
# DataMonks Platform — Comprehensive Health Check Script
# =============================================================================
# Usage: infrastructure/healthcheck.sh [service_name]
#   service_name: postgres | redis | backend | all (default: all)
#
# Exit codes:
#   0 — All checked services are healthy
#   1 — One or more services are unhealthy
#
# This script is used by Docker Compose health checks and can be run manually
# for debugging infrastructure issues.
# =============================================================================

set -euo pipefail

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
POSTGRES_HOST="${POSTGRES_HOST:-postgres}"
POSTGRES_PORT="${POSTGRES_PORT:-5432}"
POSTGRES_USER="${POSTGRES_USER:-datamonks}"
POSTGRES_DB="${POSTGRES_DB:-datamonks}"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-}"

REDIS_HOST="${REDIS_HOST:-redis}"
REDIS_PORT="${REDIS_PORT:-6379}"
REDIS_PASSWORD="${REDIS_PASSWORD:-}"

BACKEND_HOST="${BACKEND_HOST:-backend}"
BACKEND_PORT="${BACKEND_PORT:-8000}"
BACKEND_HEALTH_PATH="${BACKEND_HEALTH_PATH:-/api/v1/health}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track overall health
ALL_HEALTHY=0

# ---------------------------------------------------------------------------
# Helper Functions
# ---------------------------------------------------------------------------
log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# ---------------------------------------------------------------------------
# PostgreSQL Health Check
# ---------------------------------------------------------------------------
check_postgres() {
    log_info "Checking PostgreSQL at ${POSTGRES_HOST}:${POSTGRES_PORT}..."

    # Check if pg_isready is available
    if command -v pg_isready &>/dev/null; then
        if pg_isready -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" &>/dev/null; then
            log_info "PostgreSQL: accepting connections ✓"

            # Also verify we can execute a simple query
            if [ -n "${POSTGRES_PASSWORD}" ]; then
                export PGPASSWORD="${POSTGRES_PASSWORD}"
            fi

            if psql -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" -c "SELECT 1;" &>/dev/null; then
                log_info "PostgreSQL: query execution OK ✓"

                # Verify required extensions
                local extensions
                extensions=$(psql -h "${POSTGRES_HOST}" -p "${POSTGRES_PORT}" -U "${POSTGRES_USER}" -d "${POSTGRES_DB}" -t -c "SELECT extname FROM pg_extension WHERE extname IN ('postgis', 'vector');" 2>/dev/null | tr -d ' ')

                if echo "${extensions}" | grep -q "postgis"; then
                    log_info "PostgreSQL: PostGIS extension loaded ✓"
                else
                    log_warn "PostgreSQL: PostGIS extension NOT found"
                fi

                if echo "${extensions}" | grep -q "vector"; then
                    log_info "PostgreSQL: pgvector extension loaded ✓"
                else
                    log_warn "PostgreSQL: pgvector extension NOT found"
                fi

                unset PGPASSWORD 2>/dev/null || true
                return 0
            else
                log_error "PostgreSQL: query execution FAILED ✗"
                unset PGPASSWORD 2>/dev/null || true
                return 1
            fi
        else
            log_error "PostgreSQL: NOT accepting connections ✗"
            return 1
        fi
    else
        log_warn "pg_isready not found, falling back to netcat..."
        if nc -z "${POSTGRES_HOST}" "${POSTGRES_PORT}" 2>/dev/null; then
            log_info "PostgreSQL: port reachable ✓"
            return 0
        else
            log_error "PostgreSQL: port NOT reachable ✗"
            return 1
        fi
    fi
}

# ---------------------------------------------------------------------------
# Redis Health Check
# ---------------------------------------------------------------------------
check_redis() {
    log_info "Checking Redis at ${REDIS_HOST}:${REDIS_PORT}..."

    if command -v redis-cli &>/dev/null; then
        local redis_response
        if [ -n "${REDIS_PASSWORD}" ]; then
            redis_response=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" -a "${REDIS_PASSWORD}" ping 2>/dev/null || true)
        else
            redis_response=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" ping 2>/dev/null || true)
        fi

        if [ "${redis_response}" = "PONG" ]; then
            log_info "Redis: responding to PING ✓"

            # Check memory usage
            local mem_used
            if [ -n "${REDIS_PASSWORD}" ]; then
                mem_used=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" -a "${REDIS_PASSWORD}" INFO memory 2>/dev/null | grep "^used_memory_human:" | cut -d: -f2 | tr -d '\r')
            else
                mem_used=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" INFO memory 2>/dev/null | grep "^used_memory_human:" | cut -d: -f2 | tr -d '\r')
            fi
            [ -n "${mem_used}" ] && log_info "Redis: memory usage=${mem_used}"

            # Check connected clients
            local clients
            if [ -n "${REDIS_PASSWORD}" ]; then
                clients=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" -a "${REDIS_PASSWORD}" INFO clients 2>/dev/null | grep "^connected_clients:" | cut -d: -f2 | tr -d '\r')
            else
                clients=$(redis-cli -h "${REDIS_HOST}" -p "${REDIS_PORT}" INFO clients 2>/dev/null | grep "^connected_clients:" | cut -d: -f2 | tr -d '\r')
            fi
            [ -n "${clients}" ] && log_info "Redis: connected clients=${clients}"

            return 0
        else
            log_error "Redis: did NOT respond to PING ✗ (response: ${redis_response})"
            return 1
        fi
    else
        log_warn "redis-cli not found, falling back to netcat..."
        if nc -z "${REDIS_HOST}" "${REDIS_PORT}" 2>/dev/null; then
            log_info "Redis: port reachable ✓"
            return 0
        else
            log_error "Redis: port NOT reachable ✗"
            return 1
        fi
    fi
}

# ---------------------------------------------------------------------------
# Backend (FastAPI) Health Check
# ---------------------------------------------------------------------------
check_backend() {
    log_info "Checking Backend at ${BACKEND_HOST}:${BACKEND_PORT}..."

    local health_url="http://${BACKEND_HOST}:${BACKEND_PORT}${BACKEND_HEALTH_PATH}"
    local response
    local status_code

    if command -v curl &>/dev/null; then
        response=$(curl -sf -o /dev/null -w "%{http_code}" "${health_url}" 2>/dev/null || true)

        if [ "${response}" = "200" ]; then
            log_info "Backend: health endpoint returned 200 OK ✓"

            # Try to get detailed health info
            local health_body
            health_body=$(curl -sf "${health_url}" 2>/dev/null || true)
            [ -n "${health_body}" ] && log_info "Backend: health details: ${health_body}"

            return 0
        else
            log_error "Backend: health endpoint returned ${response} ✗"
            return 1
        fi
    elif command -v wget &>/dev/null; then
        if wget --no-verbose --tries=1 --spider "${health_url}" &>/dev/null; then
            log_info "Backend: health endpoint reachable ✓"
            return 0
        else
            log_error "Backend: health endpoint NOT reachable ✗"
            return 1
        fi
    else
        log_warn "Neither curl nor wget found, falling back to netcat..."
        if nc -z "${BACKEND_HOST}" "${BACKEND_PORT}" 2>/dev/null; then
            log_info "Backend: port reachable ✓"
            return 0
        else
            log_error "Backend: port NOT reachable ✗"
            return 1
        fi
    fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
main() {
    local target="${1:-all}"

    echo "============================================================"
    echo "  DataMonks Health Check — $(date)"
    echo "============================================================"
    echo ""

    case "${target}" in
        postgres)
            check_postgres || ALL_HEALTHY=1
            ;;
        redis)
            check_redis || ALL_HEALTHY=1
            ;;
        backend)
            check_backend || ALL_HEALTHY=1
            ;;
        all|*)
            check_postgres || ALL_HEALTHY=1
            echo ""
            check_redis || ALL_HEALTHY=1
            echo ""
            check_backend || ALL_HEALTHY=1
            ;;
    esac

    echo ""
    echo "============================================================"
    if [ ${ALL_HEALTHY} -eq 0 ]; then
        echo -e "  ${GREEN}All checks PASSED ✓${NC}"
        echo "============================================================"
        exit 0
    else
        echo -e "  ${RED}Some checks FAILED ✗${NC}"
        echo "============================================================"
        exit 1
    fi
}

main "$@"