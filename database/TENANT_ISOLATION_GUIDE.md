# DataMonks AI Business Assistant Platform — Tenant Isolation Guide

## Table of Contents

1. [Overview](#overview)
2. [How RLS Works in This Schema](#how-rls-works-in-this-schema)
3. [Architecture Diagram](#architecture-diagram)
4. [Tenant Context Setup](#tenant-context-setup)
5. [Querying as a Tenant User](#querying-as-a-tenant-user)
6. [Querying as an Admin (Bypass RLS)](#querying-as-an-admin-bypass-rls)
7. [Service Accounts](#service-accounts)
8. [Common Pitfalls and How to Avoid Them](#common-pitfalls-and-how-to-avoid-them)
9. [Testing RLS Policies](#testing-rls-policies)
10. [Performance Considerations](#performance-considerations)
11. [Migration Strategy for Existing Tables](#migration-strategy-for-existing-tables)
12. [Security Checklist](#security-checklist)
13. [Troubleshooting](#troubleshooting)

---

## Overview

DataMonks is a **multi-tenant SaaS platform** where a single PostgreSQL database serves multiple independent businesses (tenants). Each tenant's data must be strictly isolated from all other tenants. We achieve this through **Row-Level Security (RLS)** — a PostgreSQL feature that transparently filters rows based on the current user's tenant context.

### Key Principles

- **Every tenant-scoped table** has a `tenant_id UUID` column referencing `tenants(id)`
- **RLS is mandatory** — `FORCE ROW LEVEL SECURITY` is enabled on all tenant tables
- **No application-level filtering** — the database guarantees isolation, not the application
- **Tenant context is set per-request** via PostgreSQL session configuration
- **Service accounts bypass RLS** for cross-tenant operations (workers, webhooks)

---

## How RLS Works in This Schema

### The 5-Policy Pattern

Every tenant-scoped table has these RLS policies:

| Policy | Operation | Rule |
|--------|-----------|------|
| `tenant_isolation_select` | SELECT | `tenant_id = current_tenant_id()` |
| `tenant_isolation_insert` | INSERT | `tenant_id = current_tenant_id()` |
| `tenant_isolation_update` | UPDATE | `tenant_id = current_tenant_id()` |
| `tenant_isolation_delete` | DELETE | `tenant_id = current_tenant_id()` |
| `admin_bypass` | ALL | `is_admin_user()` returns TRUE |

The `is_service_account()` function also grants access for background workers.

### Tenant Resolution Chain

When a query hits a tenant-scoped table, PostgreSQL evaluates RLS policies in this order:

```
1. Is the current role a table owner without FORCE RLS?
   → DENIED (we use FORCE RLS on all tables)

2. Does is_service_account() return TRUE?
   → ALLOWED (service workers see all rows)

3. Does is_admin_user() return TRUE?
   → ALLOWED (admins see all rows)

4. Does tenant_id = current_tenant_id()?
   → ALLOWED (regular tenant users see only their data)

5. → DENIED (all other access is blocked)
```

### Special Case: `tenants` Table

The `tenants` table uses a **self-referencing policy** — users can only see their own tenant row (`id = current_tenant_id()`), not other tenants. This prevents leaking business names, emails, and configuration across tenants.

### Tables Without RLS

| Table | Reason |
|-------|--------|
| `tenant_plans` | Global catalog — all tenants need to see available plans |

---

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         APPLICATION LAYER                        │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │
│  │   Web App    │  │  WhatsApp    │  │   Webhook    │          │
│  │  (React)     │  │   Handler    │  │   Handler    │          │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │
│         │                  │                  │                  │
│         │ JWT validated    │ JWT validated    │ Service account  │
│         │ Tenant extracted │ Tenant extracted │ (bypass RLS)     │
└─────────┼──────────────────┼──────────────────┼──────────────────┘
          │                  │                  │
          │  SET LOCAL app.current_tenant_id    │
          │  SET LOCAL app.current_user_role    │
          │                                     │
┌─────────┼──────────────────┼──────────────────┼──────────────────┐
│         ▼                  ▼                  ▼                  │
│  ┌──────────────────────────────────────────────────────────┐   │
│  │              POSTGRESQL 16 + RLS ENGINE                   │   │
│  │                                                            │   │
│  │   ┌─────────────┐    ┌─────────────┐    ┌─────────────┐  │   │
│  │   │  Tenant A   │    │  Tenant B   │    │  Tenant C   │  │   │
│  │   │  (bakery)   │    │  (safari)   │    │  (salon)    │  │   │
│  │   │             │    │             │    │             │  │   │
│  │   │ orders ─────┼────┼──── ─ ─ ─ ─ ┼────┼──── ─ ─ ─ ─ │  │   │
│  │   │ products ───┼────┼──── ─ ─ ─ ─ ┼────┼──── ─ ─ ─ ─ │  │   │
│  │   │ customers ──┼────┼──── ─ ─ ─ ─ ┼────┼──── ─ ─ ─ ─ │  │   │
│  │   │ messages ───┼────┼──── ─ ─ ─ ─ ┼────┼──── ─ ─ ─ ─ │  │   │
│  │   │ bookings ───┼────┼──── ─ ─ ─ ─ ┼────┼──── ─ ─ ─ ─ │  │   │
│  │   └─────────────┘    └─────────────┘    └─────────────┘  │   │
│  │                                                            │   │
│  │   RLS Policy: tenant_id = current_tenant_id()             │   │
│  │                                                            │   │
│  └──────────────────────────────────────────────────────────┘   │
│                                                                 │
│   Service accounts (datamonks_worker, datamonks_webhook)       │
│   → BYPASSRLS → can access all tenant rows                     │
└─────────────────────────────────────────────────────────────────┘
```

---

## Tenant Context Setup

### From Application Code (Recommended)

After validating the user's JWT, extract the tenant_id and set PostgreSQL session configuration:

**Node.js / pg:**
```javascript
const { Pool } = require('pg');
const pool = new Pool({ /* config */ });

// Middleware: runs after JWT validation
async function setTenantContext(req, res, next) {
    const client = await pool.connect();

    // Extract from validated JWT payload
    const tenantId = req.jwt.tenant_id;    // e.g., "11111111-..."
    const userId = req.jwt.user_id;
    const role = req.jwt.role;              // "owner", "admin", "staff", "support"

    // Set PostgreSQL configuration for this session
    await client.query(
        `SELECT set_tenant_context($1, $2, $3)`,
        [tenantId, userId, role]
    );

    // Alternative: use SET LOCAL (transaction-scoped)
    await client.query(`SET LOCAL app.current_tenant_id = '${tenantId}'`);
    await client.query(`SET LOCAL app.current_user_id = '${userId}'`);
    await client.query(`SET LOCAL app.current_user_role = '${role}'`);

    req.dbClient = client;
    next();
}
```

**Python / psycopg2:**
```python
import psycopg2

def set_tenant_context(conn, tenant_id, user_id, role):
    with conn.cursor() as cur:
        # Method 1: Use the helper function
        cur.execute(
            "SELECT set_tenant_context(%s, %s, %s)",
            (tenant_id, user_id, role)
        )
        # Method 2: Direct SET LOCAL
        cur.execute(f"SET LOCAL app.current_tenant_id = %s", (str(tenant_id),))
        cur.execute(f"SET LOCAL app.current_user_id = %s", (str(user_id),))
        cur.execute(f"SET LOCAL app.current_user_role = %s", (role,))
```

**Go / pgx:**
```go
func setTenantContext(ctx context.Context, conn *pgx.Conn, tenantID uuid.UUID, userID uuid.UUID, role string) error {
    _, err := conn.Exec(ctx,
        "SELECT set_tenant_context($1, $2, $3)",
        tenantID, userID, role,
    )
    return err
}
```

### Important Notes

- **`SET LOCAL`** is transaction-scoped and preferred for connection pooling
- **`SET`** (without LOCAL) is session-scoped — only use with dedicated connections
- **Always set tenant context on EVERY request** — never rely on previous state
- **Clear context on logout** by calling `SELECT clear_tenant_context()`
- The `set_tenant_context()` function uses `set_config(..., FALSE)` which is session-level; for connection pooling, use the raw `SET LOCAL` approach

---

## Querying as a Tenant User

### Normal Queries (RLS-Filtered)

Once tenant context is set, all queries are automatically filtered:

```sql
-- Set context (normally done by application middleware)
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';
SET LOCAL app.current_user_role = 'staff';

-- This query returns ONLY products for Taste of Africa Bakery
SELECT * FROM products;
-- Returns 10 rows (all seeded products)

-- This query returns ONLY customers for this tenant
SELECT * FROM customers;
-- Returns 5 rows (James, Amina, Peter, Wanjiru, David)

-- Attempt to access another tenant's data → returns 0 rows
-- (no error, just no data — this is the RLS security model)
```

### INSERT — Must Match Tenant

```sql
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';

-- This works: tenant_id matches the context
INSERT INTO products (tenant_id, name, price, sku)
VALUES ('11111111-1111-1111-1111-111111111111', 'New Product', 500, 'NEW-001');

-- This FAILS: trying to insert for a different tenant
INSERT INTO products (tenant_id, name, price, sku)
VALUES ('99999999-9999-9999-9999-999999999999', 'Hacked Product', 0, 'HACK');
-- ERROR: new row violates row-level security policy for table "products"
```

### UPDATE — Must Match Tenant

```sql
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';

-- This works: product belongs to the current tenant
UPDATE products SET price = 550 WHERE sku = 'CHP-001';

-- This silently affects 0 rows: product belongs to another tenant
UPDATE products SET price = 0 WHERE sku = 'OTHER-TENANT-SKU';
```

### DELETE — Must Match Tenant

```sql
-- This works
DELETE FROM products WHERE sku = 'CHP-001';

-- This silently affects 0 rows
DELETE FROM products WHERE tenant_id = 'other-tenant-uuid';
```

---

## Querying as an Admin (Bypass RLS)

### Admin/Super Admin Access

Users with `role = 'owner'` or `role = 'admin'` in the `users` table can see **all tenant data**:

```sql
-- Set admin context
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';
SET LOCAL app.current_user_role = 'admin';

-- Admin sees ALL products across ALL tenants
SELECT t.name AS tenant_name, p.name AS product_name, p.price
FROM products p
JOIN tenants t ON t.id = p.tenant_id;
-- Returns products from ALL tenants (admin bypass)
```

### Platform-Level Admin Queries

For platform operations (billing, analytics, support), connect as an admin:

```sql
-- Total revenue per tenant (admin query)
SELECT
    t.name AS tenant,
    COUNT(o.id) AS order_count,
    SUM(o.total) AS total_revenue
FROM tenants t
LEFT JOIN orders o ON o.tenant_id = t.id
GROUP BY t.id, t.name
ORDER BY total_revenue DESC;

-- Monthly AI usage across all tenants (admin query)
SELECT
    t.name,
    tu.usage_year,
    tu.usage_month,
    tu.ai_tokens_in + tu.ai_tokens_out AS total_tokens,
    tu.estimated_cost_usd
FROM tenants t
JOIN tenant_usage tu ON tu.tenant_id = t.id
WHERE tu.usage_year = 2024 AND tu.usage_month = 12
ORDER BY total_tokens DESC;
```

### Using SUPERUSER (Not Recommended for Production)

```sql
-- Superusers bypass RLS by default (unless FORCE RLS is enabled)
-- We have FORCE RLS enabled, so even superusers need:
SET row_security = off;  -- Temporarily disable RLS (use with caution!)

-- Better approach: use the admin role with proper context
SET LOCAL app.current_user_role = 'admin';
```

---

## Service Accounts

### Creating Service Account Connections

Service accounts are special PostgreSQL roles that bypass RLS for cross-tenant operations:

```sql
-- Create a service account for a new worker
CREATE ROLE my_worker WITH LOGIN PASSWORD 'secure_password';
GRANT datamonks_worker TO my_worker;
```

### When to Use Service Accounts

| Service Account | Use Case | Example Operations |
|-----------------|----------|-------------------|
| `datamonks_worker` | Background job processing | Send scheduled messages, process AI queues, update embeddings |
| `datamonks_webhook` | External webhook handlers | Receive WhatsApp callbacks, M-Pesa IPN, process incoming messages |
| `datamonks_scheduler` | Cron jobs and maintenance | Aggregate usage, clean up old data, generate reports |

### Important Security Note

Service accounts bypass ALL RLS. They must be:
- **Never exposed to end users**
- **Protected by strong passwords or certificate auth**
- **Restricted to specific IP addresses** via `pg_hba.conf`
- **Logged extensively** (all service account actions go to `audit_logs`)
- **Rotated regularly** (password rotation every 90 days)

```sql
-- Restrict service account to specific IP in pg_hba.conf:
-- host    datamonks    datamonks_worker    10.0.1.0/24    scram-sha-256
```

---

## Common Pitfalls and How to Avoid Them

### Pitfall 1: Forgetting to Set Tenant Context

```sql
-- ❌ WRONG: No tenant context set
SELECT * FROM orders;
-- Returns 0 rows because current_tenant_id() returns NULL

-- ✅ CORRECT: Set context first
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';
SELECT * FROM orders;
-- Returns tenant's orders
```

**Prevention:** Always set context in your database middleware. Add logging to detect unset context.

### Pitfall 2: Connection Pooling Without Context Reset

```sql
-- ❌ WRONG: Pooled connection retains previous tenant's context
-- Request 1: Tenant A sets context
-- Request 2 (reuses same connection): Still sees Tenant A's data!
```

**Prevention:**
```javascript
// Reset context at the start of EVERY request
await client.query(`SET LOCAL app.current_tenant_id = '${tenantId}'`);
await client.query(`SET LOCAL app.current_user_role = '${role}'`);

// Or clear first, then set
await client.query(`SET LOCAL app.current_tenant_id = ''`);
await client.query(`SET LOCAL app.current_tenant_id = '${tenantId}'`);
```

### Pitfall 3: Subqueries That Reference Different Tenants

```sql
-- ❌ WRONG: Subquery might return data from wrong tenant
SELECT * FROM orders o
WHERE o.customer_id IN (
    SELECT id FROM customers  -- This is RLS-filtered correctly
    WHERE preferences_json->>'dietary' = 'halal'
);
-- This works correctly because both tables are RLS-filtered

-- ⚠️ CAUTION: CTEs and temp tables
WITH all_products AS (
    SELECT * FROM products  -- RLS-filtered to current tenant
)
SELECT * FROM all_products;
-- CTE inherits RLS correctly, but be careful with materialized CTEs
```

**Prevention:** RLS applies consistently to CTEs and subqueries. Just ensure context is set.

### Pitfall 4: JOINing Tables Without tenant_id in ON Clause

```sql
-- ❌ WRONG (performance): Joining without tenant filter
SELECT o.*, c.display_name
FROM orders o
JOIN customers c ON c.id = o.customer_id;
-- This WORKS correctly due to RLS, but may be slow without tenant in the join

-- ✅ BETTER (performance): Include tenant_id in JOIN for index usage
SELECT o.*, c.display_name
FROM orders o
JOIN customers c ON c.id = o.customer_id AND c.tenant_id = o.tenant_id;
-- Enables better index utilization with composite indexes
```

**Prevention:** Include `tenant_id` in JOIN conditions even though RLS handles isolation.

### Pitfall 5: Bypassing RLS in Functions

```sql
-- ❌ WRONG: Function without proper RLS handling
CREATE FUNCTION get_all_orders() RETURNS SETOF orders AS $$
BEGIN
    RETURN QUERY SELECT * FROM orders;  -- RLS APPLIES (good if context is set)
END;
$$ LANGUAGE plpgsql;

-- ✅ CORRECT: Use SECURITY INVOKER (default) so RLS applies
CREATE FUNCTION get_all_orders() RETURNS SETOF orders
SECURITY INVOKER  -- RLS policies of the calling user apply
AS $$ ... $$;

-- ⚠️ DANGEROUS: SECURITY DEFINER bypasses RLS context
CREATE FUNCTION dangerous() RETURNS SETOF orders
SECURITY DEFINER  -- Runs as function owner, bypasses caller's RLS context!
AS $$ ... $$;
```

**Prevention:** Use `SECURITY INVOKER` (the default) for functions that access tenant data. Only use `SECURITY DEFINER` for utility functions like `current_tenant_id()` that don't access tenant tables directly.

### Pitfall 6: Copying Data Between Tenants

```sql
-- ❌ WRONG: Direct cross-tenant copy attempts fail
INSERT INTO products (tenant_id, name, ...)
SELECT 'new-tenant-id', name, ...  -- different tenant!
FROM products
WHERE tenant_id = 'old-tenant-id';
-- ERROR: violates row-level security policy
```

**Prevention:** Use service accounts for cross-tenant migrations, or implement a proper data migration function:
```sql
-- ✅ CORRECT: Use service account or admin context
SET LOCAL app.current_user_role = 'admin';
INSERT INTO products (tenant_id, name, ...)
SELECT 'new-tenant-id', name, ...
FROM products WHERE tenant_id = 'old-tenant-id';
```

### Pitfall 7: Backup and Restore

```sql
-- pg_dump includes RLS policies but NOT session context
-- Restored data is fine, but queries need context set

-- ✅ CORRECT: After restore, RLS policies are active
-- Just ensure your app sets tenant context normally
```

---

## Testing RLS Policies

### Manual Testing

```sql
-- Test 1: Verify tenant isolation
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';
SET LOCAL app.current_user_role = 'staff';

-- Should return only this tenant's data
SELECT 'products' AS table_name, COUNT(*) AS count FROM products;
SELECT 'customers' AS table_name, COUNT(*) AS count FROM customers;
SELECT 'orders' AS table_name, COUNT(*) AS count FROM orders;

-- Test 2: Verify cross-tenant access is blocked
SET LOCAL app.current_tenant_id = '99999999-9999-9999-9999-999999999999';
SELECT COUNT(*) FROM products;  -- Should return 0

-- Test 3: Verify admin bypass
SET LOCAL app.current_tenant_id = '11111111-1111-1111-1111-111111111111';
SET LOCAL app.current_user_role = 'admin';
SELECT COUNT(*) FROM products;  -- Should return ALL products across tenants
```

### Automated Testing (Using Test Function)

```sql
-- Use the built-in test helper
SELECT * FROM test_rls_as_tenant(
    '11111111-1111-1111-1111-111111111111'::UUID,
    'products',
    'SELECT'
);

-- Expected output:
-- can_access | row_count | sample_tenant_id
-- t          | 10        | 11111111-1111-...
```

### Using the RLS Status View

```sql
-- Check all tables have proper RLS configuration
SELECT * FROM rls_policy_status;

-- Expected: all rows should show:
--   rls_enabled = true
--   rls_forced = true
--   policy_count >= 4
--   has_select_policy = true
--   has_insert_policy = true
--   has_update_policy = true
--   has_delete_policy = true
```

### Test Script

```sql
-- Complete RLS test suite
DO $$
DECLARE
    v_tenant_a UUID := '11111111-1111-1111-1111-111111111111';
    v_tenant_b UUID := '99999999-9999-9999-9999-999999999999';
    v_count BIGINT;
BEGIN
    -- Test tenant isolation
    PERFORM set_config('app.current_tenant_id', v_tenant_a::TEXT, TRUE);
    PERFORM set_config('app.current_user_role', 'staff', TRUE);

    SELECT COUNT(*) INTO v_count FROM products;
    ASSERT v_count = 10, 'Tenant A should see 10 products';

    -- Test cross-tenant isolation
    PERFORM set_config('app.current_tenant_id', v_tenant_b::TEXT, TRUE);

    SELECT COUNT(*) INTO v_count FROM products;
    ASSERT v_count = 0, 'Tenant B should see 0 products';

    -- Test admin bypass
    PERFORM set_config('app.current_tenant_id', v_tenant_a::TEXT, TRUE);
    PERFORM set_config('app.current_user_role', 'admin', TRUE);

    SELECT COUNT(*) INTO v_count FROM products;
    ASSERT v_count >= 10, 'Admin should see all products';

    RAISE NOTICE 'All RLS tests passed!';
END $$;
```

---

## Performance Considerations

### 1. Index Strategy

RLS policies add a `tenant_id = current_tenant_id()` filter to every query. Ensure these indexes exist:

```sql
-- Every tenant-scoped table MUST have an index on tenant_id
CREATE INDEX idx_<table>_tenant ON <table>(tenant_id);

-- Composite indexes for common query patterns
CREATE INDEX idx_orders_tenant_status ON orders(tenant_id, status);
CREATE INDEX idx_conversations_tenant_status ON conversations(tenant_id, status);
CREATE INDEX idx_products_tenant_active ON products(tenant_id, is_active);
```

All tables in the schema already have these indexes defined.

### 2. Query Plan Impact

```sql
-- Check query plan includes tenant filter
EXPLAIN ANALYZE SELECT * FROM products WHERE is_active = TRUE;
-- Should show: Index Scan using idx_products_tenant_active
--              Filter: (tenant_id = current_tenant_id())
```

### 3. Connection Pool Sizing

With RLS, connections are tenant-agnostic (context is set per-request). Pool size depends on:
- Concurrent requests, not tenant count
- Typical: 10-50 connections for 1000+ tenants

### 4. pgvector Performance

```sql
-- HNSW index for approximate nearest neighbor search
CREATE INDEX idx_products_embedding ON products
USING hnsw (description_embedding vector_cosine_ops);

-- Vector queries with RLS: the vector search runs first, then RLS filters
-- This is efficient because HNSW returns a small candidate set
```

### 5. PostGIS Performance

```sql
-- GiST indexes are already created on all geography columns
CREATE INDEX idx_branches_location ON branches USING GIST(location);
CREATE INDEX idx_delivery_zones_area ON delivery_zones USING GIST(area);

-- Spatial queries with RLS: spatial index runs first, then tenant filter
SELECT * FROM find_nearest_branches(-1.2921, 36.8219, 10, 5, 'tenant-uuid');
```

### 6. Monitoring RLS Overhead

```sql
-- Check if RLS is causing sequential scans
SELECT
    schemaname,
    tablename,
    attname AS column_name,
    n_tup_read,
    n_tup_fetch
FROM pg_stats
WHERE tablename IN ('products', 'orders', 'customers', 'conversations')
ORDER BY n_tup_read DESC;

-- Look for missing RLS index usage
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE status = 'pending';
-- Should use idx_orders_tenant_status, not sequential scan
```

---

## Migration Strategy for Existing Tables

### Scenario: Adding RLS to an Existing Table

If you have a table without RLS that needs tenant isolation:

```sql
-- Step 1: Add tenant_id column (if not exists)
ALTER TABLE my_existing_table
ADD COLUMN IF NOT EXISTS tenant_id UUID REFERENCES tenants(id);

-- Step 2: Populate tenant_id for existing rows
-- (You need a mapping strategy — e.g., by user_id, by created_by, etc.)
UPDATE my_existing_table
SET tenant_id = 'default-tenant-uuid'
WHERE tenant_id IS NULL;

-- Step 3: Make tenant_id NOT NULL
ALTER TABLE my_existing_table
ALTER COLUMN tenant_id SET NOT NULL;

-- Step 4: Create index on tenant_id
CREATE INDEX idx_mytable_tenant ON my_existing_table(tenant_id);

-- Step 5: Apply RLS policies
SELECT apply_tenant_rls('my_existing_table');
```

### Scenario: Adding a New Tenant-Scoped Table

```sql
-- Step 1: Create the table with tenant_id
CREATE TABLE new_feature (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id   UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    -- ... other columns
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Step 2: Create index
CREATE INDEX idx_newfeature_tenant ON new_feature(tenant_id);

-- Step 3: Apply RLS
SELECT apply_tenant_rls('new_feature');
```

### Scenario: Splitting a Single-Tenant Database into Multi-Tenant

```sql
-- Step 1: Add tenant_id to all tables
-- Step 2: Create tenants table and get IDs for each business
-- Step 3: Update all rows with correct tenant_id
-- Step 4: Apply RLS to all tables
-- Step 5: Enable FORCE ROW LEVEL SECURITY
-- Step 6: Test thoroughly with the test function

-- Helper: apply RLS to ALL tables with tenant_id at once
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT table_name
        FROM information_schema.columns
        WHERE column_name = 'tenant_id'
          AND table_schema = 'public'
          AND table_name NOT IN ('tenants', 'tenant_plans')
    LOOP
        PERFORM apply_tenant_rls(tbl.table_name);
    END LOOP;
END $$;
```

---

## Security Checklist

Before deploying to production:

- [ ] All tenant-scoped tables have `tenant_id UUID NOT NULL`
- [ ] All tenant-scoped tables have RLS enabled (`ALTER TABLE ... ENABLE ROW LEVEL SECURITY`)
- [ ] All tenant-scoped tables have FORCE RLS enabled (`ALTER TABLE ... FORCE ROW LEVEL SECURITY`)
- [ ] All 4 policies (select, insert, update, delete) exist on every tenant table
- [ ] `current_tenant_id()` function returns NULL when context is not set (fail-safe)
- [ ] Application middleware sets tenant context on EVERY database request
- [ ] Connection pool resets context before each use (or uses SET LOCAL)
- [ ] Service accounts have strong passwords and IP restrictions in `pg_hba.conf`
- [ ] Service account actions are logged to `audit_logs`
- [ ] No application code uses `SET row_security = off` in production
- [ ] Admin bypass (`is_admin_user()`) is properly restricted to owner/admin roles
- [ ] `tenants` table uses self-referencing policy (`id = current_tenant_id()`)
- [ ] Indexes exist on all `tenant_id` columns
- [ ] Backup/restore procedures account for RLS policies
- [ ] RLS test suite passes in CI/CD pipeline

---

## Troubleshooting

### Issue: Query returns 0 rows unexpectedly

```sql
-- Check if tenant context is set
SELECT current_tenant_id();  -- Should return UUID, not NULL

-- If NULL, set it:
SET LOCAL app.current_tenant_id = 'your-tenant-uuid';
```

### Issue: "new row violates row-level security policy"

The `tenant_id` in your INSERT doesn't match `current_tenant_id()`. Ensure:
1. Context is set correctly
2. You're inserting the correct tenant_id

### Issue: RLS policies not working

```sql
-- Check if RLS is enabled
SELECT relname, relrowsecurity, relforcerowsecurity
FROM pg_class
WHERE relname = 'products';

-- Should show: relrowsecurity = true, relforcerowsecurity = true

-- Check policies exist
SELECT * FROM pg_policies WHERE tablename = 'products';

-- Re-apply if needed
SELECT apply_tenant_rls('products');
```

### Issue: Performance degradation after enabling RLS

```sql
-- Check query plans
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM orders WHERE status = 'pending';

-- Ensure composite index is used
-- If sequential scan, create missing index:
CREATE INDEX idx_orders_tenant_status ON orders(tenant_id, status);
```

### Issue: Admin cannot see all data

```sql
-- Check admin role is properly set
SELECT current_user_role();  -- Should return 'admin' or 'owner'

-- Check is_admin_user() returns true
SELECT is_admin_user();  -- Should return true

-- If false, the role context is not set properly
SET LOCAL app.current_user_role = 'admin';
```

### Issue: Service account cannot access data

```sql
-- Check if service account role has BYPASSRLS
SELECT rolname, rolbypassrls
FROM pg_roles
WHERE rolname LIKE 'datamonks_%';

-- Should show: rolbypassrls = true for service accounts
```

---

## Quick Reference Card

| Task | SQL Command |
|------|-------------|
| Set tenant context | `SET LOCAL app.current_tenant_id = 'uuid';` |
| Set user role | `SET LOCAL app.current_user_role = 'staff';` |
| Set full context | `SELECT set_tenant_context('uuid', 'user-uuid', 'staff');` |
| Clear context | `SELECT clear_tenant_context();` |
| Check current tenant | `SELECT current_tenant_id();` |
| Check if admin | `SELECT is_admin_user();` |
| Check RLS status | `SELECT * FROM rls_policy_status;` |
| Apply RLS to new table | `SELECT apply_tenant_rls('table_name');` |
| Test RLS for tenant | `SELECT * FROM test_rls_as_tenant('uuid', 'table');` |
| Disable RLS (dangerous!) | `SET row_security = off;` |

---

## Related Documentation

- `001_extensions.sql` — Extension setup (uuid-ossp, postgis, pgvector)
- `002_schema.sql` — Complete database schema
- `003_rls_policies.sql` — RLS policies and helper functions
- `004_spatial_setup.sql` — PostGIS configuration and spatial functions
- `005_functions.sql` — Trigger functions and utility functions
- `006_seed.sql` — Demo data and initial configuration
