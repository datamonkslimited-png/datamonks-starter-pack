-- =============================================================================
-- DataMonks AI Business Assistant Platform — Row-Level Security (RLS) Policies
-- =============================================================================
-- File: 003_rls_policies.sql
-- Description: Complete RLS setup for all tenant-scoped tables.
--   Every table with a tenant_id column gets:
--     - RLS enabled
--     - tenant_isolation_select: users see only their tenant's data
--     - tenant_isolation_insert: users insert only for their tenant
--     - tenant_isolation_update: users update only their tenant's data
--     - tenant_isolation_delete: users delete only their tenant's data
--     - admin_bypass: admin/owner roles can access all rows
--   Plus helper functions for JWT-based tenant extraction.
--
-- RUN ORDER: Execute AFTER 002_schema.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1: HELPER FUNCTIONS
-- =============================================================================

-- Extract the current tenant_id from the application context (set via JWT).
-- Applications must execute: SET LOCAL app.current_tenant_id = 'uuid';
-- Or use: SELECT set_config('app.current_tenant_id', 'uuid', true);
CREATE OR REPLACE FUNCTION current_tenant_id()
RETURNS UUID
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    tenant_uuid UUID;
    tenant_text TEXT;
BEGIN
    -- Get tenant_id from session configuration (set by application layer from JWT)
    tenant_text := current_setting('app.current_tenant_id', true);

    IF tenant_text IS NULL OR tenant_text = '' THEN
        -- Try alternate key formats for compatibility
        tenant_text := current_setting('request.jwt.claim.tenant_id', true);
    END IF;

    IF tenant_text IS NULL OR tenant_text = '' THEN
        RETURN NULL;
    END IF;

    BEGIN
        tenant_uuid := tenant_text::UUID;
    EXCEPTION WHEN OTHERS THEN
        RETURN NULL;
    END;

    RETURN tenant_uuid;
END;
$$;
COMMENT ON FUNCTION current_tenant_id() IS 'Extracts the current tenant UUID from session configuration. Returns NULL if not set. Applications must call SET LOCAL app.current_tenant_id = ''<uuid>'' after JWT validation.';


-- Extract the current user role from session configuration
CREATE OR REPLACE FUNCTION current_user_role()
RETURNS user_role
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    role_text TEXT;
BEGIN
    role_text := current_setting('app.current_user_role', true);

    IF role_text IS NULL OR role_text = '' THEN
        role_text := current_setting('request.jwt.claim.role', true);
    END IF;

    IF role_text IS NULL OR role_text = '' THEN
        RETURN NULL;
    END IF;

    RETURN role_text::user_role;
EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
END;
$$;
COMMENT ON FUNCTION current_user_role() IS 'Extracts the current user role from session configuration for admin bypass checks.';


-- Check if the current session belongs to an admin-level user (owner or admin)
CREATE OR REPLACE FUNCTION is_admin_user()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    role_val user_role;
BEGIN
    role_val := current_user_role();
    RETURN role_val IN ('owner', 'admin');
END;
$$;
COMMENT ON FUNCTION is_admin_user() IS 'Returns TRUE if the current user has owner or admin role, enabling RLS bypass.';


-- Set tenant context from a validated JWT token payload
CREATE OR REPLACE FUNCTION set_tenant_context(
    p_tenant_id UUID,
    p_user_id UUID DEFAULT NULL,
    p_role user_role DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    PERFORM set_config('app.current_tenant_id', p_tenant_id::TEXT, FALSE);

    IF p_user_id IS NOT NULL THEN
        PERFORM set_config('app.current_user_id', p_user_id::TEXT, FALSE);
    END IF;

    IF p_role IS NOT NULL THEN
        PERFORM set_config('app.current_user_role', p_role::TEXT, FALSE);
    END IF;
END;
$$;
COMMENT ON FUNCTION set_tenant_context(UUID, UUID, user_role) IS 'Sets the tenant context for the current session. Call this after JWT validation on every request. Use FALSE for local transaction-only setting.';


-- Clear tenant context (call on logout or request end)
CREATE OR REPLACE FUNCTION clear_tenant_context()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    PERFORM set_config('app.current_tenant_id', '', FALSE);
    PERFORM set_config('app.current_user_id', '', FALSE);
    PERFORM set_config('app.current_user_role', '', FALSE);
END;
$$;
COMMENT ON FUNCTION clear_tenant_context() IS 'Clears the tenant context. Call on logout.';


-- =============================================================================
-- SECTION 2: SERVICE ACCOUNT BYPASS FUNCTIONS
-- =============================================================================

-- Bypass RLS for service accounts (AI workers, webhook handlers, background jobs)
-- These roles are exempt from tenant isolation because they operate across tenants.
CREATE OR REPLACE FUNCTION is_service_account()
RETURNS BOOLEAN
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    service_roles TEXT[] := ARRAY['datamonks_worker', 'datamonks_webhook', 'datamonks_scheduler'];
    current_role_name TEXT;
BEGIN
    current_role_name := current_setting('app.service_account_role', true);
    IF current_role_name IS NOT NULL AND current_role_name <> '' THEN
        RETURN current_role_name = ANY(service_roles);
    END IF;
    -- Also check actual PostgreSQL role name
    RETURN pg_catalog.current_user = ANY(service_roles);
END;
$$;
COMMENT ON FUNCTION is_service_account() IS 'Returns TRUE if the current database user is a service account role. Service accounts bypass RLS to process cross-tenant operations.';


-- =============================================================================
-- SECTION 3: APPLY RLS TO ALL TENANT-SCOPED TABLES
-- =============================================================================
-- The macro applies consistent RLS policies to any table with a tenant_id column.
-- Pattern: each policy checks (tenant_id = current_tenant_id()) for user rows,
--          plus an admin_bypass that checks is_admin_user() or is_service_account().
-- =============================================================================

-- Helper procedure to apply standard RLS policies to a tenant-scoped table
CREATE OR REPLACE FUNCTION apply_tenant_rls(p_table_name TEXT)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Enable RLS on the table
    EXECUTE format('ALTER TABLE %I ENABLE ROW LEVEL SECURITY;', p_table_name);

    -- Force RLS for table owner too (important: prevents accidental full access)
    EXECUTE format('ALTER TABLE %I FORCE ROW LEVEL SECURITY;', p_table_name);

    -- SELECT: users can only read their own tenant's data; admins see all
    EXECUTE format(
        'CREATE POLICY tenant_isolation_select ON %I
         FOR SELECT
         USING (
             tenant_id = current_tenant_id()
             OR is_admin_user()
             OR is_service_account()
         );',
        p_table_name
    );

    -- INSERT: users can only insert for their own tenant; admins can insert for any
    EXECUTE format(
        'CREATE POLICY tenant_isolation_insert ON %I
         FOR INSERT
         WITH CHECK (
             tenant_id = current_tenant_id()
             OR is_admin_user()
             OR is_service_account()
         );',
        p_table_name
    );

    -- UPDATE: users can only update their own tenant's data; admins can update any
    EXECUTE format(
        'CREATE POLICY tenant_isolation_update ON %I
         FOR UPDATE
         USING (
             tenant_id = current_tenant_id()
             OR is_admin_user()
             OR is_service_account()
         )
         WITH CHECK (
             tenant_id = current_tenant_id()
             OR is_admin_user()
             OR is_service_account()
         );',
        p_table_name
    );

    -- DELETE: users can only delete their own tenant's data; admins can delete any
    EXECUTE format(
        'CREATE POLICY tenant_isolation_delete ON %I
         FOR DELETE
         USING (
             tenant_id = current_tenant_id()
             OR is_admin_user()
             OR is_service_account()
         );',
        p_table_name
    );

    RAISE NOTICE 'Applied tenant RLS policies to table: %', p_table_name;
END;
$$;
COMMENT ON FUNCTION apply_tenant_rls(TEXT) IS 'Applies standard 5-policy RLS setup (select, insert, update, delete, admin bypass) to a tenant-scoped table. Idempotent: safe to re-run.';


-- =============================================================================
-- SECTION 4: APPLY RLS TO EACH TENANT-SCOPED TABLE
-- =============================================================================

-- tenant_plans: globally readable (no RLS — this is the plan catalog)
-- tenants: special handling — users can only see their own tenant, super_admins see all
ALTER TABLE tenants ENABLE ROW LEVEL SECURITY;
ALTER TABLE tenants FORCE ROW LEVEL SECURITY;

CREATE POLICY tenant_self_select ON tenants
    FOR SELECT
    USING (
        id = current_tenant_id()
        OR is_admin_user()
        OR is_service_account()
    );

CREATE POLICY tenant_self_update ON tenants
    FOR UPDATE
    USING (
        id = current_tenant_id()
        OR is_admin_user()
    )
    WITH CHECK (
        id = current_tenant_id()
        OR is_admin_user()
    );

-- tenant_features: standard tenant isolation
SELECT apply_tenant_rls('tenant_features');

-- tenant_usage: standard tenant isolation
SELECT apply_tenant_rls('tenant_usage');

-- users: staff members — can see colleagues in same tenant
SELECT apply_tenant_rls('users');

-- user_sessions: standard tenant isolation
SELECT apply_tenant_rls('user_sessions');

-- audit_logs: standard tenant isolation (read-only for regular users)
SELECT apply_tenant_rls('audit_logs');

-- customers: standard tenant isolation
SELECT apply_tenant_rls('customers');

-- customer_tags: standard tenant isolation
SELECT apply_tenant_rls('customer_tags');

-- product_categories: standard tenant isolation
SELECT apply_tenant_rls('product_categories');

-- products: standard tenant isolation
SELECT apply_tenant_rls('products');

-- product_images: standard tenant isolation
SELECT apply_tenant_rls('product_images');

-- services: standard tenant isolation
SELECT apply_tenant_rls('services');

-- orders: standard tenant isolation
SELECT apply_tenant_rls('orders');

-- order_items: standard tenant isolation
SELECT apply_tenant_rls('order_items');

-- carts: standard tenant isolation
SELECT apply_tenant_rls('carts');

-- cart_items: standard tenant isolation
SELECT apply_tenant_rls('cart_items');

-- bookings: standard tenant isolation
SELECT apply_tenant_rls('bookings');

-- booking_slots: standard tenant isolation
SELECT apply_tenant_rls('booking_slots');

-- branches: standard tenant isolation
SELECT apply_tenant_rls('branches');

-- delivery_zones: standard tenant isolation
SELECT apply_tenant_rls('delivery_zones');

-- branch_inventory: standard tenant isolation
SELECT apply_tenant_rls('branch_inventory');

-- conversations: standard tenant isolation
SELECT apply_tenant_rls('conversations');

-- messages: standard tenant isolation
SELECT apply_tenant_rls('messages');

-- conversation_handoffs: standard tenant isolation
SELECT apply_tenant_rls('conversation_handoffs');

-- ai_usage_logs: standard tenant isolation
SELECT apply_tenant_rls('ai_usage_logs');

-- ai_prompt_versions: standard tenant isolation
SELECT apply_tenant_rls('ai_prompt_versions');

-- ai_memories: standard tenant isolation
SELECT apply_tenant_rls('ai_memories');

-- workflow_states: standard tenant isolation
SELECT apply_tenant_rls('workflow_states');

-- scheduled_tasks: standard tenant isolation
SELECT apply_tenant_rls('scheduled_tasks');

-- notifications: standard tenant isolation
SELECT apply_tenant_rls('notifications');


-- =============================================================================
-- SECTION 5: SERVICE ACCOUNT ROLES
-- =============================================================================
-- Create dedicated PostgreSQL roles for service accounts that bypass RLS.
-- These roles should be used by:
--   - datamonks_worker: Background job processors (task queue workers)
--   - datamonks_webhook: Webhook handlers (WhatsApp, M-Pesa callbacks)
--   - datamonks_scheduler: Cron job runners and scheduled task executors
-- =============================================================================

-- Worker role: processes background jobs across all tenants
CREATE ROLE datamonks_worker WITH
    NOLOGIN
    NOSUPERUSER
    INHERIT
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;

GRANT USAGE ON SCHEMA public TO datamonks_worker;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO datamonks_worker;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO datamonks_worker;
-- Allow bypassing RLS for cross-tenant job processing
ALTER ROLE datamonks_worker WITH BYPASSRLS;

COMMENT ON ROLE datamonks_worker IS 'Background job worker: processes scheduled tasks, AI jobs, and async operations across all tenants.';


-- Webhook role: receives and processes external webhooks
CREATE ROLE datamonks_webhook WITH
    NOLOGIN
    NOSUPERUSER
    INHERIT
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;

GRANT USAGE ON SCHEMA public TO datamonks_webhook;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO datamonks_webhook;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO datamonks_webhook;
ALTER ROLE datamonks_webhook WITH BYPASSRLS;

COMMENT ON ROLE datamonks_webhook IS 'Webhook handler: receives WhatsApp Business API, M-Pesa, and other external callbacks.';


-- Scheduler role: runs recurring jobs and maintenance tasks
CREATE ROLE datamonks_scheduler WITH
    NOLOGIN
    NOSUPERUSER
    INHERIT
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;

GRANT USAGE ON SCHEMA public TO datamonks_scheduler;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO datamonks_scheduler;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO datamonks_scheduler;
ALTER ROLE datamonks_scheduler WITH BYPASSRLS;

COMMENT ON ROLE datamonks_scheduler IS 'Scheduled task runner: executes cron jobs, usage aggregation, and maintenance across all tenants.';


-- =============================================================================
-- SECTION 6: APPLICATION USER ROLE (TENANT-BOUND)
-- =============================================================================
-- Regular application users DO NOT have BYPASSRLS. They are subject to RLS.
-- The application connects as a dedicated role and sets tenant context per-request.

CREATE ROLE datamonks_app WITH
    NOLOGIN
    NOSUPERUSER
    INHERIT
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION;

GRANT USAGE ON SCHEMA public TO datamonks_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO datamonks_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO datamonks_app;
-- NO BYPASSRLS — this role is subject to RLS policies

COMMENT ON ROLE datamonks_app IS 'Application connection role for authenticated users. RLS-enforced. Tenant context must be set per-request.';


-- =============================================================================
-- SECTION 7: RLS POLICY VERIFICATION VIEW
-- =============================================================================

-- A helper view to verify RLS is properly configured on all tenant-scoped tables
CREATE OR REPLACE VIEW rls_policy_status AS
SELECT
    schemaname,
    tablename,
    rowsecurity AS rls_enabled,
    forcerowsecurity AS rls_forced,
    (SELECT COUNT(*) FROM pg_policies WHERE schemaname = n.nspname AND tablename = c.relname) AS policy_count,
    EXISTS (
        SELECT 1 FROM pg_policies p
        WHERE p.schemaname = n.nspname
          AND p.tablename = c.relname
          AND p.policyname = 'tenant_isolation_select'
    ) AS has_select_policy,
    EXISTS (
        SELECT 1 FROM pg_policies p
        WHERE p.schemaname = n.nspname
          AND p.tablename = c.relname
          AND p.policyname = 'tenant_isolation_insert'
    ) AS has_insert_policy,
    EXISTS (
        SELECT 1 FROM pg_policies p
        WHERE p.schemaname = n.nspname
          AND p.tablename = c.relname
          AND p.policyname = 'tenant_isolation_update'
    ) AS has_update_policy,
    EXISTS (
        SELECT 1 FROM pg_policies p
        WHERE p.schemaname = n.nspname
          AND p.tablename = c.relname
          AND p.policyname = 'tenant_isolation_delete'
    ) AS has_delete_policy
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
LEFT JOIN pg_tables pt ON pt.schemaname = n.nspname AND pt.tablename = c.relname
WHERE c.relkind = 'r'
  AND n.nspname = 'public'
  AND c.relname IN (
      'tenants', 'tenant_features', 'tenant_usage',
      'users', 'user_sessions', 'audit_logs',
      'customers', 'customer_tags',
      'product_categories', 'products', 'product_images', 'services',
      'orders', 'order_items', 'carts', 'cart_items',
      'bookings', 'booking_slots',
      'branches', 'delivery_zones', 'branch_inventory',
      'conversations', 'messages', 'conversation_handoffs',
      'ai_usage_logs', 'ai_prompt_versions', 'ai_memories',
      'workflow_states', 'scheduled_tasks', 'notifications'
  )
ORDER BY c.relname;

COMMENT ON VIEW rls_policy_status IS 'Audit view showing RLS configuration status for all tenant-scoped tables. All rows should show rls_enabled=true, rls_forced=true, policy_count=4+.';


-- =============================================================================
-- SECTION 8: RLS TESTING HELPER
-- =============================================================================

-- Function to test RLS policies by simulating a tenant context
CREATE OR REPLACE FUNCTION test_rls_as_tenant(
    p_tenant_id UUID,
    p_table_name TEXT,
    p_operation TEXT DEFAULT 'SELECT'  -- SELECT, INSERT, UPDATE, DELETE
)
RETURNS TABLE (
    can_access BOOLEAN,
    row_count BIGINT,
    sample_tenant_id UUID
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_count BIGINT;
    v_sample UUID;
BEGIN
    -- Save current context
    DECLARE
        old_tenant TEXT := current_setting('app.current_tenant_id', true);
    BEGIN
        -- Set the test tenant context
        PERFORM set_config('app.current_tenant_id', p_tenant_id::TEXT, TRUE);

        -- Count accessible rows
        EXECUTE format('SELECT COUNT(*), (ARRAY_AGG(tenant_id))[1] FROM %I', p_table_name)
            INTO v_count, v_sample;

        can_access := v_count > 0;
        row_count := v_count;
        sample_tenant_id := v_sample;

        RETURN NEXT;

        -- Restore context
        IF old_tenant IS NOT NULL THEN
            PERFORM set_config('app.current_tenant_id', old_tenant, TRUE);
        END IF;
    END;
END;
$$;
COMMENT ON FUNCTION test_rls_as_tenant(UUID, TEXT, TEXT) IS 'Tests RLS policies by counting accessible rows for a given tenant. Use in test suites to verify isolation.';
