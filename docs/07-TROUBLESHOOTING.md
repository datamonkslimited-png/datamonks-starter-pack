# DataMonks AI — Troubleshooting Guide

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Purpose:** Common issues and step-by-step solutions  
> **For:** Developers, DevOps, Support Engineers

---

## Table of Contents

1. [Meta Webhook Verification Failing](#1-meta-webhook-verification-failing)
2. [Database Connection Errors](#2-database-connection-errors)
3. [AI Model Rate Limiting](#3-ai-model-rate-limiting)
4. [Socket.IO Connection Issues](#4-socketio-connection-issues)
5. [M-Pesa Callback Failures](#5-mpesa-callback-failures)
6. [Redis Connection Problems](#6-redis-connection-problems)
7. [CORS Errors](#7-cors-errors)
8. [JWT Token Expiration](#8-jwt-token-expiration)
9. [Performance Bottlenecks](#9-performance-bottlenecks)
10. [Quick Diagnostic Commands](#10-quick-diagnostic-commands)

---

## 1. Meta Webhook Verification Failing

### 1.1 Symptom

```
Facebook app dashboard shows:
"Webhook verification failed. Please check your callback URL and verify token."
```

### 1.2 Diagnostic Flow

```
Is your server publicly accessible?
├── NO → Use ngrok/Cloudflare Tunnel
│   └─ Run: ngrok http 8000
│   └─ Copy HTTPS URL → paste as callback URL
│
├── YES → Is the URL using HTTPS?
│   ├── NO → Meta requires HTTPS
│   │   └─ Set up SSL (Let's Encrypt or Cloudflare)
│   │
│   ├── YES → Is the verify token matching?
│   │   ├── NO → Fix token mismatch
│   │   │   └─ Check WEBHOOK_VERIFY_TOKEN env var
│   │   │   └─ Must match what's in Meta dashboard
│   │   │
│   │   ├── YES → Is the endpoint returning hub_challenge?
│   │   │   ├── NO → Fix verification handler
│   │   │   │   └─ Must return hub_challenge as plain text
│   │   │   │   └─ Must return 200 status
│   │   │   │
│   │   │   ├── YES → Is the endpoint returning quickly?
│   │   │   │   ├── NO → Meta times out after 20 seconds
│   │   │   │   │   └─ Add caching or optimize handler
│   │   │   │   │
│   │   │   │   └── YES → Check Cloudflare/WAF blocking
│   │   │   │       └─ Whitelist Meta IP ranges
│   │   │   │       └─ Check firewall logs
```

### 1.3 Solutions

**Problem: Server not publicly accessible**
```bash
# Install ngrok (macOS)
brew install ngrok
ngrok authtoken YOUR_NGROK_TOKEN

# Start tunnel
ngrok http 8000

# Output:
# Forwarding  https://abc123.ngrok-free.app -> http://localhost:8000

# Use https://abc123.ngrok-free.app/webhooks/meta as callback URL
# Note: URL changes every restart — use a static domain for persistent setup
```

**Problem: Token mismatch**
```python
# Verify in your code:
WEBHOOK_VERIFY_TOKEN = os.environ.get("WEBHOOK_VERIFY_TOKEN")
print(f"Server verify token: '{WEBHOOK_VERIFY_TOKEN}'")

# Verify in Meta dashboard:
# App → WhatsApp → Configuration → Callback URL → Verify Token
# Must match character-for-character (case-sensitive)
```

**Problem: Not returning hub_challenge**
```python
# WRONG — returns JSON
return {"hub.challenge": hub_challenge}

# CORRECT — returns plain text
return PlainTextResponse(content=hub_challenge)

# In Flask:
# WRONG: return jsonify({"challenge": hub_challenge})
# CORRECT: return hub_challenge, 200
```

**Problem: Cloudflare/WAF blocking Meta**
```
# Meta webhook IP ranges (check current at https://developers.facebook.com/docs/graph-api/webhooks#ip-addresses)
# Whitelist these in Cloudflare:
# 31.13.70.0/24
# 66.220.144.0/20
# 69.63.176.0/20

# In Cloudflare:
# Security → WAF → Tools → IP Access Rules → Allow Meta ranges
```

### 1.4 Verification Test

```bash
# Test webhook verification manually
curl -X GET "https://your-api.com/webhooks/meta?\
hub.mode=subscribe&\
hub.verify_token=YOUR_VERIFY_TOKEN&\
hub.challenge=test_challenge_123"

# Expected response:
test_challenge_123

# If you get anything else, fix your handler first
```

---

## 2. Database Connection Errors

### 2.1 Symptom

```
asyncpg.exceptions.ConnectionDoesNotExistError: connection was closed in the middle of operation
# OR
sqlalchemy.exc.OperationalError: (psycopg2.OperationalError) connection to server failed
# OR
FATAL: sorry, too many clients already
```

### 2.2 Diagnostic Steps

```bash
# 1. Check database connectivity
docker-compose exec db pg_isready -U datamonks
# Should return: /var/run/postgresql:5432 - accepting connections

# 2. Check current connections
docker-compose exec db psql -U datamonks -d datamonks -c "
SELECT count(*), state 
FROM pg_stat_activity 
GROUP BY state;
"
# Look for many 'idle' connections (connection pool not releasing)

# 3. Check max connections
docker-compose exec db psql -U datamonks -d datamonks -c "SHOW max_connections;"
# Default: 100

# 4. Check connection pool status (in app)
# Add to your health check endpoint:
curl http://localhost:8000/health/database
```

### 2.3 Solutions

**Problem: Connection pool exhausted**
```python
# In your database.py, configure proper pool settings:
from sqlalchemy.ext.asyncio import create_async_engine

engine = create_async_engine(
    DATABASE_URL,
    pool_size=20,           # Base pool size
    max_overflow=30,        # Additional connections under load
    pool_timeout=30,        # Wait up to 30s for available connection
    pool_recycle=3600,      # Recycle connections after 1 hour
    pool_pre_ping=True,     # Verify connection before use
    echo=False,
)
```

**Problem: Too many idle connections**
```sql
-- Set idle connection timeout
ALTER SYSTEM SET idle_in_transaction_session_timeout = '60s';

-- Set statement timeout
ALTER SYSTEM SET statement_timeout = '30s';

-- Reload configuration
SELECT pg_reload_conf();
```

**Problem: Connection leak (not closing sessions)**
```python
# WRONG — connection not closed
async def get_product(db, product_id):
    result = await db.execute(select(Product).where(Product.id == product_id))
    return result.scalar()
# Connection remains open!

# CORRECT — use context manager
async def get_product(db, product_id):
    async with db.begin():
        result = await db.execute(select(Product).where(Product.id == product_id))
        return result.scalar()

# CORRECT — FastAPI dependency
async def get_db():
    async with AsyncSessionLocal() as session:
        yield session
        # Session auto-closes here
```

**Problem: RLS context not set**
```python
# Error: tenant sees no data despite data existing

# FIX: Set RLS context before each query
async with db.begin():
    await db.execute(f"SET LOCAL app.current_tenant = '{tenant_id}'")
    # Now queries will return data for this tenant
```

**Problem: Migration locked**
```bash
# If Alembic migration is stuck:

# Check for lock
psql $DATABASE_URL -c "
SELECT pid, state, query_start, query 
FROM pg_stat_activity 
WHERE query LIKE '%alembic%';
"

# Kill blocking process (careful!)
psql $DATABASE_URL -c "SELECT pg_terminate_pid(PID_HERE);"

# Re-run migration
alembic upgrade head
```

### 2.4 Recovery Procedure

```bash
# Emergency: restart database connections
# 1. Restart application (forces new connections)
docker-compose restart api worker

# 2. If still failing, restart database
docker-compose restart db

# 3. Check connections after restart
docker-compose exec db psql -U datamonks -d datamonks -c "
SELECT count(*) FROM pg_stat_activity WHERE datname = 'datamonks';
"
# Should be < 20 after restart
```

---

## 3. AI Model Rate Limiting

### 3.1 Symptom

```
anthropic.RateLimitError: Error code: 429 - {'type': 'error', 'error': 
{'type': 'rate_limit_error', 'message': 'This request would exceed your rate limit...'}}
```

### 3.2 Anthropic Rate Limits

| Model | Requests/min | Tokens/min | Requests/day |
|-------|-------------|-----------|-------------|
| Claude 3 Haiku | 50 | 50,000 | 10,000 |
| Claude 3 Sonnet | 50 | 50,000 | 10,000 |
| Claude 3 Opus | 50 | 50,000 | 10,000 |

**Limits are per API key, shared across all models.**

### 3.3 Solutions

**Problem: Hitting rate limits during peak traffic**
```python
# Solution 1: Implement request queue with backoff
import asyncio
from tenacity import retry, stop_after_attempt, wait_exponential

class AIRateLimiter:
    def __init__(self, max_requests_per_minute=50):
        self.max_requests = max_requests_per_minute
        self.requests = []
        self.lock = asyncio.Lock()
    
    async def acquire(self):
        async with self.lock:
            now = asyncio.get_event_loop().time()
            # Remove requests older than 60 seconds
            self.requests = [r for r in self.requests if now - r < 60]
            
            if len(self.requests) >= self.max_requests:
                # Wait until oldest request expires
                wait_time = 60 - (now - self.requests[0]) + 1
                await asyncio.sleep(wait_time)
            
            self.requests.append(now)

# Solution 2: Use retry with exponential backoff
@retry(
    stop=stop_after_attempt(5),
    wait=wait_exponential(multiplier=1, min=4, max=60),
    retry=retry_if_exception_type(RateLimitError)
)
async def call_ai_with_retry(prompt):
    return await anthropic_client.messages.create(...)

# Solution 3: Circuit breaker — switch to templates during outages
class AICircuitBreaker:
    def __init__(self, failure_threshold=5, recovery_timeout=300):
        self.failure_count = 0
        self.failure_threshold = failure_threshold
        self.recovery_timeout = recovery_timeout
        self.last_failure_time = None
        self.state = "closed"  # closed, open, half_open
    
    async def call(self, func, *args, **kwargs):
        if self.state == "open":
            if time.time() - self.last_failure_time > self.recovery_timeout:
                self.state = "half_open"
            else:
                raise CircuitBreakerOpen("AI service temporarily unavailable")
        
        try:
            result = await func(*args, **kwargs)
            if self.state == "half_open":
                self.state = "closed"
                self.failure_count = 0
            return result
        except RateLimitError:
            self.failure_count += 1
            self.last_failure_time = time.time()
            if self.failure_count >= self.failure_threshold:
                self.state = "open"
            raise
```

**Problem: Token limit exceeded**
```python
# Count tokens before sending
import tiktoken

def count_tokens(text, model="claude-3-haiku-20240307"):
    # Approximate: Claude uses ~same tokenizer as GPT-4
    encoding = tiktoken.encoding_for_model("gpt-4")
    return len(encoding.encode(text))

# Truncate context to fit within limits
def truncate_context(messages, max_tokens=150000):
    total = sum(count_tokens(m["content"]) for m in messages)
    
    while total > max_tokens and len(messages) > 1:
        removed = messages.pop(0)  # Remove oldest
        total -= count_tokens(removed["content"])
    
    return messages
```

**Problem: High AI costs**
```python
# Solution: Cache responses for common queries
# Use Haiku for 95% of requests (cheaper)
# Reserve Sonnet for complex queries only

# Intent classification → always use Haiku
# Simple FAQ → Haiku
# Multi-step reasoning → Sonnet (with approval)
# Product search → RAG + Haiku for response

# Track costs per tenant
async def track_ai_cost(tenant_id, model, input_tokens, output_tokens):
    pricing = {
        "claude-3-haiku-20240307": {"input": 0.25, "output": 1.25},
        "claude-3-sonnet-20241022": {"input": 3.00, "output": 15.00},
    }
    p = pricing.get(model, pricing["claude-3-haiku-20240307"])
    cost = (input_tokens / 1_000_000 * p["input"] + 
            output_tokens / 1_000_000 * p["output"])
    
    # Store in usage_logs
    await UsageRepository.log_ai_call(tenant_id, model, input_tokens, output_tokens, cost)
    
    # Alert if cost > threshold
    if cost > 0.10:  # 10 cents per call
        logger.warning(f"High AI cost for tenant {tenant_id}: ${cost:.4f}")
```

### 3.4 Quick Checks

```bash
# Check current usage in dashboard
# Anthropic Console → Usage → View by model

# Test API key validity
curl -s https://api.anthropic.com/v1/messages \
  -H "x-api-key: $ANTHROPIC_API_KEY" \
  -H "anthropic-version: 2023-06-01" \
  -H "content-type: application/json" \
  -d '{"model": "claude-3-haiku-20240307", "max_tokens": 10, "messages": [{"role": "user", "content": "Hi"}]}'

# If you get 401, regenerate your API key
# If you get 429, wait 1 minute and retry
```

---

## 4. Socket.IO Connection Issues

### 4.1 Symptom

```
Browser console: 
"WebSocket connection to 'wss://api.datamonks.ai/socket.io/' failed"
"Error: websocket error"
"transport close"

Dashboard: Real-time messages not appearing
```

### 4.2 Diagnostic Flow

```
Is the Socket.IO server running?
├── NO → Start the server
│   └─ Check: docker-compose ps (should show api running)
│
├── YES → Is the connection using WebSocket transport?
│   ├── NO → Socket.IO falls back to HTTP polling
│   │   └─ Check client configuration
│   │   └─ Ensure transports: ["websocket", "polling"]
│   │
│   ├── YES → Is Nginx proxying WebSocket correctly?
│   │   ├── NO → Fix Nginx config
│   │   │   └─ Add: proxy_set_header Upgrade $http_upgrade
│   │   │   └─ Add: proxy_set_header Connection "upgrade"
│   │   │
│   │   ├── YES → Is the path correct?
│   │   │   ├── NO → Fix client connection URL
│   │   │   │   └─ Must match server namespace path
│   │   │   │
│   │   │   └── YES → Is auth token valid?
│   │   │       ├── NO → Token expired or invalid
│   │   │       │   └─ Refresh token, reconnect
│   │   │       │
│   │   │       └── YES → Check Redis adapter
│   │   │           └─ Verify Redis is accessible from API
│   │   │           └─ Check: redis-cli ping → PONG
```

### 4.3 Solutions

**Problem: Nginx not proxying WebSocket**
```nginx
# nginx.conf — WebSocket proxy configuration
location /socket.io/ {
    proxy_pass http://api:8000;
    proxy_http_version 1.1;
    
    # CRITICAL: These headers enable WebSocket upgrade
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection "upgrade";
    
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    
    # Long timeouts for persistent connections
    proxy_read_timeout 86400s;
    proxy_send_timeout 86400s;
}
```

**Problem: Client not connecting to correct URL**
```typescript
// WRONG
const socket = io("https://api.datamonks.ai");

// CORRECT — include namespace and auth
const socket = io("https://api.datamonks.ai/dashboard", {
  transports: ["websocket", "polling"],  // Allow fallback
  auth: {
    token: getAuthToken()  // Pass JWT for authentication
  },
  reconnection: true,
  reconnectionAttempts: 5,
  reconnectionDelay: 1000,
  timeout: 20000,
});

// Handle connection errors
socket.on("connect_error", (error) => {
  if (error.message === "Authentication failed") {
    // Refresh token and reconnect
    refreshToken().then(() => socket.connect());
  }
});

// Handle disconnect
socket.on("disconnect", (reason) => {
  console.log("Disconnected:", reason);
  if (reason === "io server disconnect") {
    // Server forced disconnect, need to reconnect manually
    socket.connect();
  }
  // Other reasons auto-reconnect
});
```

**Problem: CORS blocking WebSocket**
```python
# server.py — Configure CORS for Socket.IO
import socketio

sio = socketio.AsyncServer(
    async_mode="asgi",
    cors_allowed_origins=[
        "https://app.datamonks.ai",
        "https://*.datamonks.ai",
        "http://localhost:3000",  # Dev only
    ],
    # Allow credentials (cookies/auth headers)
    cookie=None,  # We use auth header instead
)
```

**Problem: Redis adapter not working (multi-instance)**
```python
# Check Redis adapter configuration
import socketio

# For single instance (dev):
sio = socketio.AsyncServer(async_mode="asgi")

# For multi-instance (production):
sio = socketio.AsyncServer(
    async_mode="asgi",
    client_manager=socketio.AsyncRedisManager(
        "redis://:password@redis:6379/0",
        write_key="socketio",  # Channel prefix
    )
)

# Test Redis connectivity:
# docker-compose exec redis redis-cli ping
# Expected: PONG
```

### 4.4 Testing WebSocket Connection

```bash
# Test with wscat
npm install -g wscat

# Connect to WebSocket
wscat -c "wss://api.datamonks.ai/socket.io/?EIO=4&transport=websocket"

# Should connect. Type: 40/dashboard (connect to namespace)
# If you get "Error: Unexpected server response: 400"
# → Check Nginx config, path matching, or auth

# Test via curl (HTTP polling fallback)
curl "https://api.datamonks.ai/socket.io/?EIO=4&transport=polling"
# Should return: <some_binary_data> (SID and config)
```

---

## 5. M-Pesa Callback Failures

### 5.1 Symptom

```
- Customer receives STK Push prompt
- Enters M-Pesa PIN
- Payment succeeds (seen in M-Pesa app)
- But system shows "payment pending" indefinitely
- Order stuck in "awaiting_payment" state
```

### 5.2 Diagnostic Flow

```
Did Safaricom send the callback?
├── Check: Log all incoming requests to /webhooks/mpesa/callback
│   └─ If no log entry → Callback URL issue
│       └─ Verify callback URL is publicly accessible
│       └─ Check SSL certificate validity
│       └─ Verify M-Pesa environment (sandbox vs production)
│
├── Callback received but not processed?
│   ├── Check: Is the callback body being parsed correctly?
│   │   └─ Log full callback payload
│   │   └─ Check ResultCode (0 = success, anything else = failure)
│   │
│   ├── Body parsed but order not updated?
│   │   ├── Is CheckoutRequestID matching stored value?
│   │   │   └─ Must match what was sent in STK Push request
│   │   │
│   │   ├── Is the order workflow handling the callback?
│   │   │   └─ Check workflow engine event handler
│   │   │   └─ Verify event is being dispatched
│   │   │
│   │   └── Is database transaction committing?
│   │       └─ Check for unhandled exceptions
│   │       └─ Verify database connection
```

### 5.3 Solutions

**Problem: Callback URL not publicly accessible**
```bash
# Test from external server:
curl -X POST https://api.datamonks.ai/webhooks/mpesa/callback \
  -H "Content-Type: application/json" \
  -d '{"test": true}'

# Should return 200. If timeout or connection refused:
# → Check firewall, security groups, Nginx config

# For local development, use ngrok:
ngrok http 8000
# Set callback URL: https://xxx.ngrok.io/webhooks/mpesa/callback
```

**Problem: SSL certificate issue**
```bash
# M-Pesa API requires valid SSL (no self-signed certs)
# Test SSL:
openssl s_client -connect api.datamonks.ai:443 -servername api.datamonks.ai

# Should show: Verify return code: 0 (ok)
# If not: Renew certificate (Let's Encrypt or Cloudflare)

# For sandbox, callback URL must be HTTPS too
# Let's Encrypt works fine: certbot --nginx -d your-domain.com
```

**Problem: Callback body parsing error**
```python
# Log the FULL callback payload (for debugging)
@app.post("/webhooks/mpesa/callback")
async def mpesa_callback(request: Request):
    body = await request.body()
    logger.info(f"M-Pesa callback RAW: {body.decode()}")
    
    data = await request.json()
    logger.info(f"M-Pesa callback PARSED: {json.dumps(data, indent=2)}")
    
    # Extract the callback data
    callback = data.get("Body", {}).get("stkCallback", {})
    result_code = callback.get("ResultCode")
    result_desc = callback.get("ResultDesc")
    checkout_request_id = callback.get("CheckoutRequestID")
    
    logger.info(f"ResultCode: {result_code}, Desc: {result_desc}, CheckoutID: {checkout_request_id}")
    
    if result_code == 0:
        # Extract payment details from CallbackMetadata
        callback_metadata = callback.get("CallbackMetadata", {}).get("Item", [])
        
        # Find values by name
        receipt_number = next(
            (item["Value"] for item in callback_metadata if item["Name"] == "MpesaReceiptNumber"),
            None
        )
        amount = next(
            (item["Value"] for item in callback_metadata if item["Name"] == "Amount"),
            None
        )
        phone = next(
            (item["Value"] for item in callback_metadata if item["Name"] == "PhoneNumber"),
            None
        )
        
        logger.info(f"Payment success: Receipt={receipt_number}, Amount={amount}, Phone={phone}")
        
        # Update order
        await update_order_payment(checkout_request_id, receipt_number, amount)
    else:
        logger.warning(f"Payment failed: {result_desc}")
        await mark_payment_failed(checkout_request_id, result_desc)
    
    return {"ResultCode": 0, "ResultDesc": "Accepted"}
```

**Problem: CheckoutRequestID mismatch**
```python
# Store CheckoutRequestID when initiating STK Push:
async def initiate_payment(order_id, phone, amount):
    result = await mpesa_client.stk_push(phone, amount, account_reference=order_id)
    checkout_request_id = result["CheckoutRequestID"]
    
    # Store mapping: checkout_request_id → order_id
    await redis.setex(
        f"mpesa:checkout:{checkout_request_id}",
        3600,  # 1 hour TTL
        order_id
    )
    
    # Also store in database
    await PaymentRepository.create(
        order_id=order_id,
        checkout_request_id=checkout_request_id,
        status="pending"
    )

# In callback handler, look up by CheckoutRequestID:
async def handle_callback(checkout_request_id, ...):
    # Check Redis first (faster)
    order_id = await redis.get(f"mpesa:checkout:{checkout_request_id}")
    
    if not order_id:
        # Fallback to database
        payment = await PaymentRepository.get_by_checkout_id(checkout_request_id)
        order_id = payment.order_id
    
    if not order_id:
        logger.error(f"Unknown CheckoutRequestID: {checkout_request_id}")
        return
    
    # Update order status
    await OrderRepository.update_status(order_id, "paid")
```

**Problem: Never receiving callbacks (Safaricom issue)**
```python
# Fallback: Query transaction status manually
@app.task(bind=True, max_retries=3)
def query_mpesa_status(self, checkout_request_id):
    """Query M-Pesa transaction status if callback not received."""
    
    # Check if already processed
    payment = PaymentRepository.get_by_checkout_id(checkout_request_id)
    if payment.status != "pending":
        return  # Already handled
    
    # Query Safaricom
    result = mpesa_client.query_stk_push(checkout_request_id)
    
    if result["ResultCode"] == "0":
        # Payment was successful, process it
        handle_successful_payment(checkout_request_id, result)
    elif "not found" in result.get("ResultDesc", "").lower():
        # Transaction doesn't exist, mark as failed
        mark_payment_failed(checkout_request_id, "Transaction not found")
    else:
        # Retry later
        raise self.retry(countdown=60)

# Schedule this task 2 minutes after STK Push:
query_mpesa_status.apply_async(
    args=[checkout_request_id],
    countdown=120  # 2 minutes
)
```

### 5.4 M-Pesa Environment Checklist

```
□ Using sandbox URL for development: https://sandbox.safaricom.co.ke
□ Using production URL for live: https://api.safaricom.co.ke
□ Consumer Key matches the environment
□ Consumer Secret matches the environment
□ Passkey matches the environment
□ Shortcode matches the environment
□ Callback URL is HTTPS with valid certificate
□ Callback URL is publicly accessible
□ Server firewall allows POST requests to callback endpoint
□ Callback handler returns {ResultCode: 0, ResultDesc: "Accepted"}
□ CheckoutRequestID is stored and mapped to order
```

---

## 6. Redis Connection Problems

### 6.1 Symptom

```
redis.exceptions.ConnectionError: Error 111 connecting to localhost:6379. Connection refused.
# OR
redis.exceptions.TimeoutError: Timeout reading from socket
# OR
Celery: [ERROR] consumer: Cannot connect to redis://redis:6379/0: Error 111 connecting
```

### 6.2 Solutions

**Problem: Redis not running**
```bash
# Check Redis status
docker-compose ps redis

# Start Redis
docker-compose up -d redis

# Verify
docker-compose exec redis redis-cli ping
# Expected: PONG

# Check logs
docker-compose logs redis
```

**Problem: Wrong connection URL**
```python
# Local development:
REDIS_URL = "redis://localhost:6379/0"

# Docker (from another container):
REDIS_URL = "redis://redis:6379/0"  # 'redis' is the service name

# Production (ElastiCache):
REDIS_URL = "rediss://:password@cluster.endpoint.cache.amazonaws.com:6379/0"
# Note: 'rediss://' for TLS

# Check connection:
import redis
r = redis.from_url(REDIS_URL)
r.ping()  # Should return True
```

**Problem: Memory exhausted**
```bash
# Check memory usage
docker-compose exec redis redis-cli INFO memory

# Look for:
# used_memory_human: 200M
# maxmemory: 256M
# maxmemory_policy: allkeys-lru

# If maxmemory reached, Redis rejects writes:
# OOM command not allowed when used memory > 'maxmemory'

# Solutions:
# 1. Increase maxmemory
docker-compose exec redis redis-cli CONFIG SET maxmemory 512mb

# 2. Check what's consuming memory
docker-compose exec redis redis-cli --bigkeys

# 3. Clear old/unnecessary keys (BE CAREFUL)
docker-compose exec redis redis-cli EVAL "
    for _, k in ipairs(redis.call('keys', 'old_prefix:*')) do
        redis.call('del', k)
    end
" 0
```

**Problem: Connection pool exhausted**
```python
# Configure connection pool properly:
import redis

# With connection pool:
pool = redis.ConnectionPool(
    host='redis',
    port=6379,
    db=0,
    max_connections=100,  # Increase from default 50
    socket_connect_timeout=5,
    socket_timeout=5,
    health_check_interval=30,
)

r = redis.Redis(connection_pool=pool)

# For Celery (in config):
CELERY_BROKER_URL = "redis://redis:6379/0"
CELERY_BROKER_CONNECTION_RETRY_ON_STARTUP = True
CELERY_BROKER_CONNECTION_MAX_RETRIES = 10
CELERY_RESULT_BACKEND = "redis://redis:6379/1"
```

**Problem: Celery can't connect to Redis**
```bash
# Check Celery broker URL
docker-compose exec api python -c "from app.core.config import settings; print(settings.REDIS_URL)"

# Test from API container:
docker-compose exec api python -c "
import redis
r = redis.from_url('redis://redis:6379/0')
print(r.ping())
"

# If False from API but True from Redis container:
# → Network issue between containers
# → Check docker-compose network configuration
```

### 6.3 Redis Health Check

```bash
# Full Redis health check script
#!/bin/bash
# redis-health-check.sh

echo "=== Redis Health Check ==="

# 1. Connectivity
echo "1. Testing connectivity..."
docker-compose exec -T redis redis-cli ping

# 2. Memory
echo "2. Memory usage..."
docker-compose exec -T redis redis-cli INFO memory | grep used_memory_human

# 3. Connected clients
echo "3. Connected clients..."
docker-compose exec -T redis redis-cli INFO clients | grep connected_clients

# 4. Key count (approximate)
echo "4. Key count..."
docker-compose exec -T redis redis-cli DBSIZE

# 5. Slow log
echo "5. Slow queries..."
docker-compose exec -T redis redis-cli SLOWLOG GET 5

# 6. Replication (if applicable)
echo "6. Replication status..."
docker-compose exec -T redis redis-cli INFO replication | grep role

echo "=== Check complete ==="
```

---

## 7. CORS Errors

### 7.1 Symptom

```
Browser console:
"Access to fetch at 'https://api.datamonks.ai/...' from origin 
'https://app.datamonks.ai' has been blocked by CORS policy: 
No 'Access-Control-Allow-Origin' header is present on the requested resource."
```

### 7.2 FastAPI CORS Configuration

```python
# app/main.py — CORS configuration
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

app = FastAPI()

# Add CORS middleware BEFORE routers
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "https://app.datamonks.ai",
        "https://*.datamonks.ai",
        "http://localhost:3000",      # Local dev
        "http://127.0.0.1:3000",
    ],
    allow_credentials=True,  # IMPORTANT: for cookies/auth headers
    allow_methods=["GET", "POST", "PUT", "DELETE", "PATCH", "OPTIONS"],
    allow_headers=[
        "*",  # Or list specific headers
        # "Authorization",
        # "Content-Type",
        # "X-Tenant-ID",
        # "X-API-Key",
    ],
    expose_headers=["X-Request-ID"],
    max_age=600,  # Cache preflight for 10 minutes
)

# IMPORTANT: CORS middleware must be added BEFORE routes
# If added after, it won't intercept OPTIONS requests
```

### 7.3 Nginx CORS Headers

```nginx
# If handling CORS at Nginx level:
location / {
    # Handle preflight (OPTIONS)
    if ($request_method = 'OPTIONS') {
        add_header 'Access-Control-Allow-Origin' 'https://app.datamonks.ai' always;
        add_header 'Access-Control-Allow-Methods' 'GET, POST, PUT, DELETE, OPTIONS' always;
        add_header 'Access-Control-Allow-Headers' 'Authorization, Content-Type, X-Tenant-ID' always;
        add_header 'Access-Control-Allow-Credentials' 'true' always;
        add_header 'Access-Control-Max-Age' 1728000 always;
        add_header 'Content-Type' 'text/plain; charset=utf-8' always;
        add_header 'Content-Length' 0 always;
        return 204;
    }
    
    # Add CORS headers to all responses
    add_header 'Access-Control-Allow-Origin' 'https://app.datamonks.ai' always;
    add_header 'Access-Control-Allow-Credentials' 'true' always;
    add_header 'Access-Control-Expose-Headers' 'X-Request-ID' always;
    
    proxy_pass http://api:8000;
}
```

### 7.4 Common CORS Issues

| Issue | Cause | Fix |
|-------|-------|-----|
| `allow_credentials=True` but no cookie sent | `Access-Control-Allow-Origin: *` | Must specify exact origin, not `*` |
| Preflight fails (OPTIONS) | `allow_methods` missing OPTIONS | Add OPTIONS to allow_methods |
| Custom headers rejected | `allow_headers` missing header | Add `X-Tenant-ID`, `X-API-Key` to list |
| Works locally, fails in production | Origin mismatch | Add production URL to allow_origins |
| Intermittent failures | `max_age` too short | Increase max_age for preflight caching |

### 7.5 Testing CORS

```bash
# Test preflight request
curl -X OPTIONS https://api.datamonks.ai/api/v1/tenants \
  -H "Origin: https://app.datamonks.ai" \
  -H "Access-Control-Request-Method: GET" \
  -H "Access-Control-Request-Headers: Authorization, X-Tenant-ID" \
  -v

# Should return 200 with headers:
# Access-Control-Allow-Origin: https://app.datamonks.ai
# Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS
# Access-Control-Allow-Headers: Authorization, Content-Type, X-Tenant-ID

# Test actual request
curl https://api.datamonks.ai/api/v1/tenants \
  -H "Origin: https://app.datamonks.ai" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -v

# Should include in response:
# Access-Control-Allow-Origin: https://app.datamonks.ai
```

---

## 8. JWT Token Expiration

### 8.1 Symptom

```
API response:
{"detail": "Authentication required", "code": "token_expired"}

# OR
{"detail": "Invalid authentication credentials"}
```

### 8.2 Token Lifecycle

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│   Sign In    │────▶│ Access Token │────▶│  API Calls   │
│  (Clerk)     │     │  (15 min)    │     │  (Bearer)    │
└──────────────┘     └──────────────┘     └──────┬───────┘
                                                  │
                                                  ▼
┌──────────────┐     ┌──────────────┐     ┌──────────────┐
│  Token       │◀────│  401 Error   │◀────│ Token Expired│
│  Refresh     │     │  Received    │     │  (15 min)    │
└──────────────┘     └──────────────┘     └──────────────┘
```

### 8.3 Solutions

**Problem: Access token expired**
```typescript
// Frontend: Implement token refresh
// lib/auth.ts

import { useAuth } from '@clerk/nextjs';

export async function authenticatedFetch(
  url: string, 
  options: RequestInit = {}
) {
  const { getToken } = useAuth();
  
  const token = await getToken();
  
  const response = await fetch(url, {
    ...options,
    headers: {
      ...options.headers,
      'Authorization': `Bearer ${token}`,
      'Content-Type': 'application/json',
    },
  });
  
  if (response.status === 401) {
    // Token expired, Clerk auto-refreshes
    // Just retry once
    const newToken = await getToken({ skipCache: true });
    
    return fetch(url, {
      ...options,
      headers: {
        ...options.headers,
        'Authorization': `Bearer ${newToken}`,
        'Content-Type': 'application/json',
      },
    });
  }
  
  return response;
}
```

**Problem: Backend token validation failing**
```python
# app/middleware/auth.py
from jose import jwt, JWTError
from fastapi import HTTPException, Request

async def verify_token(request: Request):
    auth_header = request.headers.get("Authorization")
    
    if not auth_header or not auth_header.startswith("Bearer "):
        raise HTTPException(status_code=401, detail="Missing authentication token")
    
    token = auth_header.replace("Bearer ", "")
    
    try:
        # Verify with Clerk's JWKS
        payload = jwt.decode(
            token,
            key=CLERK_JWKS_KEY,  # Fetch from https://clerk.your-domain.com/.well-known/jwks.json
            algorithms=["RS256"],
            audience=CLERK_AUDIENCE,
            issuer=CLERK_ISSUER,
            options={
                "verify_exp": True,      # Check expiration
                "verify_iat": True,      # Check issued at
                "require": ["sub", "exp", "iat"],
            }
        )
        
        request.state.user_id = payload["sub"]
        request.state.user_email = payload.get("email")
        
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Token has expired")
    except jwt.JWTClaimsError as e:
        raise HTTPException(status_code=401, detail=f"Invalid claims: {str(e)}")
    except JWTError as e:
        raise HTTPException(status_code=401, detail=f"Invalid token: {str(e)}")
```

**Problem: JWKS key rotation**
```python
# Cache JWKS with periodic refresh
import httpx
from cachetools import TTLCache

jwks_cache = TTLCache(maxsize=1, ttl=3600)  # Cache for 1 hour

async def get_clerk_jwks():
    if "jwks" not in jwks_cache:
        async with httpx.AsyncClient() as client:
            response = await client.get(
                f"https://{CLERK_DOMAIN}/.well-known/jwks.json",
                timeout=10.0
            )
            response.raise_for_status()
            jwks_cache["jwks"] = response.json()
    
    return jwks_cache["jwks"]
```

### 8.4 Token Debugging

```bash
# Decode token (without verification) to check claims
echo "YOUR_TOKEN" | cut -d'.' -f2 | base64 -d 2>/dev/null | python -m json.tool

# Check:
# - "exp": expiration timestamp (should be in future)
# - "iat": issued at timestamp
# - "sub": user ID
# - "iss": should match your Clerk domain

# Current timestamp:
date +%s
# Compare with "exp" in token
```

---

## 9. Performance Bottlenecks

### 9.1 Symptom

```
- API response time > 3 seconds
- AI responses taking > 10 seconds
- Dashboard loading slowly
- Messages not being delivered in real-time
- High CPU/memory usage
```

### 9.2 Diagnostic Checklist

```bash
# 1. API Response Time
curl -w "@curl-format.txt" -o /dev/null -s https://api.datamonks.ai/health
# curl-format.txt:
# time_namelookup: %{time_namelookup}\n
# time_connect: %{time_connect}\n
# time_total: %{time_total}\n

# 2. Database Query Time
docker-compose exec db psql -U datamonks -d datamonks -c "
SELECT query, mean_exec_time, calls 
FROM pg_stat_statements 
ORDER BY mean_exec_time DESC 
LIMIT 10;
"

# 3. Redis Memory
docker-compose exec redis redis-cli INFO memory

# 4. Celery Queue Depth
docker-compose exec redis redis-cli LLEN celery

# 5. Container Resources
docker stats --no-stream

# 6. API Logs (slow requests)
docker-compose logs api | grep "slow"
```

### 9.3 Common Bottlenecks & Solutions

**Bottleneck: Slow database queries**
```sql
-- Find slow queries:
SELECT query, mean_exec_time, calls, total_exec_time
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 20;

-- Add missing indexes:
CREATE INDEX CONCURRENTLY idx_messages_tenant_created 
    ON messages(tenant_id, created_at DESC);

-- Analyze table after index:
ANALYZE messages;

-- Check if index is used:
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM messages 
WHERE tenant_id = 'xxx' 
ORDER BY created_at DESC 
LIMIT 20;
-- Should show "Index Scan" not "Seq Scan"
```

**Bottleneck: AI response time**
```python
# Solution 1: Use streaming responses
response = await anthropic_client.messages.create(
    model=model,
    max_tokens=1000,
    messages=messages,
    stream=True,  # Enable streaming
)

async for chunk in response:
    if chunk.type == "content_block_delta":
        yield chunk.delta.text  # Send partial response immediately

# Solution 2: Use Haiku for simple queries
if intent_complexity == "simple":
    model = "claude-3-haiku-20240307"  # Faster
else:
    model = "claude-3-sonnet-20241022"  # Slower but smarter

# Solution 3: Send typing indicator while processing
await message_sender.send_typing_indicator(platform, recipient_id)

# Solution 4: Cache common responses
CACHEABLE_INTENTS = ["greeting", "hours", "location"]
if intent in CACHEABLE_INTENTS:
    cached = await redis.get(f"response:{tenant_id}:{intent}")
    if cached:
        return cached
```

**Bottleneck: High Celery queue depth**
```bash
# Check queue sizes:
docker-compose exec redis redis-cli LLEN celery
docker-compose exec redis redis-cli LLEN webhooks
docker-compose exec redis redis-cli LLEN ai_response

# If queue growing faster than processing:
# 1. Scale workers:
docker-compose up -d --scale worker=5

# 2. Check worker processing rate:
docker-compose logs worker | grep "Task completed"

# 3. If specific queue is slow, prioritize:
# In celery config, assign more workers to slow queue:
# command: celery -A app.celery worker -Q ai_response -c 8
```

**Bottleneck: Memory leaks**
```python
# Check for common memory leaks:

# 1. Database sessions not closed
# WRONG:
session = AsyncSessionLocal()
result = await session.execute(query)
return result  # Session never closed!

# CORRECT:
async with AsyncSessionLocal() as session:
    result = await session.execute(query)
    return result

# 2. Large objects in memory
# Don't load entire tables:
result = await session.execute(select(Product))  # BAD if 10K products
products = result.scalars().all()  # All in memory!

# Use pagination:
result = await session.execute(
    select(Product).limit(100).offset(0)
)

# 3. Redis keys without TTL
# Set expiration on all cache entries:
await redis.setex(key, 3600, value)  # 1 hour TTL
# Don't use: await redis.set(key, value)  # Lives forever!

# 4. Clear old data periodically
# app/tasks/cleanup.py
@shared_task
def cleanup_old_data():
    # Delete conversations older than 90 days
    # Archive orders older than 1 year
    # Clear expired cache keys
    pass
```

**Bottleneck: Nginx as bottleneck**
```nginx
# nginx.conf optimizations
worker_processes auto;  # Match CPU cores
worker_connections 4096;  # Increase from default 1024

# Enable gzip compression
gzip on;
gzip_types text/plain text/css application/json application/javascript;
gzip_min_length 1000;

# Enable keepalive
keepalive_timeout 65;
keepalive_requests 1000;

# Buffer sizes
client_body_buffer_size 128k;
client_max_body_size 10m;
client_header_buffer_size 4k;
```

### 9.4 Performance Monitoring

```python
# Add to FastAPI for automatic performance tracking
from fastapi import Request
import time

@app.middleware("http")
async def performance_monitoring(request: Request, call_next):
    start = time.time()
    
    response = await call_next(request)
    
    duration = time.time() - start
    
    # Log slow requests
    if duration > 1.0:  # > 1 second
        logger.warning(
            f"Slow request: {request.method} {request.url.path} "
            f"took {duration:.2f}s"
        )
    
    # Add timing header
    response.headers["X-Response-Time"] = f"{duration:.3f}s"
    
    return response
```

---

## 10. Quick Diagnostic Commands

### 10.1 Full System Health Check

```bash
#!/bin/bash
# health-check.sh — Run all diagnostic checks

echo "╔══════════════════════════════════════════════════════════╗"
echo "║         DATAMONKS SYSTEM HEALTH CHECK                    ║"
echo "╚══════════════════════════════════════════════════════════╝"

# 1. Container Status
echo -e "\n📦 Container Status:"
docker-compose ps

# 2. API Health
echo -e "\n🏥 API Health:"
curl -s http://localhost:8000/health | python -m json.tool 2>/dev/null || echo "❌ API not responding"

# 3. Database
echo -e "\n🗄️  Database:"
docker-compose exec -T db pg_isready -U datamonks 2>/dev/null && echo "✅ PostgreSQL OK" || echo "❌ PostgreSQL down"

# 4. Redis
echo -e "\n⚡ Redis:"
docker-compose exec -T redis redis-cli ping 2>/dev/null && echo "✅ Redis OK" || echo "❌ Redis down"

# 5. Celery
echo -e "\n🥬 Celery Workers:"
docker-compose logs --tail=5 worker 2>/dev/null | grep "ready" && echo "✅ Workers running" || echo "⚠️  Check worker logs"

# 6. Disk Space
echo -e "\n💾 Disk Space:"
df -h / | tail -1

# 7. Memory
echo -e "\n🧠 Memory:"
free -h | grep "Mem:"

# 8. Database Connections
echo -e "\n🔗 DB Connections:"
docker-compose exec -T db psql -U datamonks -d datamonks -c "SELECT count(*) FROM pg_stat_activity;" 2>/dev/null

# 9. Recent Errors
echo -e "\n⚠️  Recent Errors (last 10):"
docker-compose logs --tail=100 api 2>/dev/null | grep -i "error\|exception" | tail -5 || echo "No recent errors"

# 10. Queue Sizes
echo -e "\n📊 Celery Queue Sizes:"
for queue in celery webhooks ai_response payments; do
    size=$(docker-compose exec -T redis redis-cli LLEN $queue 2>/dev/null || echo "N/A")
    echo "  $queue: $size"
done

echo -e "\n✅ Health check complete"
```

### 10.2 Emergency Procedures

```bash
# EMERGENCY: Full system restart
docker-compose down
docker-compose up -d

# EMERGENCY: Restart just the API
docker-compose restart api

# EMERGENCY: Clear Redis (WARNING: loses all sessions/cache)
docker-compose exec redis redis-cli FLUSHALL

# EMERGENCY: Reset database (WARNING: DESTROYS ALL DATA)
docker-compose down -v  # -v removes volumes
docker-compose up -d

# EMERGENCY: Scale up workers immediately
docker-compose up -d --scale worker=10

# EMERGENCY: Check who's consuming database connections
docker-compose exec db psql -U datamonks -d datamonks -c "
SELECT pid, usename, application_name, state, query_start, query 
FROM pg_stat_activity 
WHERE state = 'active' 
ORDER BY query_start;
"

# EMERGENCY: Kill a specific database query
# docker-compose exec db psql -U datamonks -d datamonks -c "SELECT pg_terminate_pid(PID_HERE);"
```

### 10.3 Log Investigation

```bash
# Follow all logs
docker-compose logs -f

# Follow specific service
docker-compose logs -f api

# Search for errors
docker-compose logs api | grep -i "error"

# Search by time range
docker-compose logs --since "2024-01-15 10:00:00" api

# Export logs to file
docker-compose logs api > api-logs-$(date +%Y%m%d).txt

# Real-time error monitoring
docker-compose logs -f api | grep --line-buffered "ERROR"
```

---

## Support Escalation

| Severity | Response Time | Action |
|----------|--------------|--------|
| **P1 — Critical** | 15 min | System down, payments failing, data loss risk |
| **P2 — High** | 1 hour | Major feature broken, significant performance degradation |
| **P3 — Medium** | 4 hours | Minor feature issue, workaround available |
| **P4 — Low** | 24 hours | Cosmetic issue, documentation update |

**Escalation Path:**
1. Check this troubleshooting guide first
2. Run `health-check.sh`
3. Review logs for specific error messages
4. Check [GitHub Issues](https://github.com/datamonks-ai/platform/issues)
5. Post in `#support` Slack channel with:
   - Error message
   - Steps to reproduce
   - Output of `health-check.sh`
   - Recent changes deployed

---

> **Complete Documentation Set:**
> - [01-META-DEVELOPER-PLATFORM-SETUP.md](01-META-DEVELOPER-PLATFORM-SETUP.md)
> - [02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md](02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md)
> - [03-EIGHT-WEEK-MVP-ROADMAP.md](03-EIGHT-WEEK-MVP-ROADMAP.md)
> - [04-AI-AGENT-PROMPTS.md](04-AI-AGENT-PROMPTS.md)
> - [05-RAG-SETUP-GUIDE.md](05-RAG-SETUP-GUIDE.md)
> - [06-DEPLOYMENT-GUIDE.md](06-DEPLOYMENT-GUIDE.md)
> - [07-TROUBLESHOOTING.md](07-TROUBLESHOOTING.md)
