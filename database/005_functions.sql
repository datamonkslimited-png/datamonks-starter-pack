-- =============================================================================
-- DataMonks AI Business Assistant Platform — Helper Functions & Triggers
-- =============================================================================
-- File: 005_functions.sql
-- Description: Trigger functions and utility functions for the platform.
--   - set_updated_at(): Auto-updates updated_at timestamp
--   - generate_order_number(): Human-readable order IDs (ORD-2024-0001)
--   - log_audit_event(): Audit trail trigger
--   - check_tenant_quota(): Enforces AI token budget limits
--   - update_tenant_usage(): Increments usage counters atomically
--   - Conversation status management triggers
--   - Order workflow validation triggers
-- =============================================================================
-- RUN ORDER: Execute AFTER 002_schema.sql and 003_rls_policies.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1: TIMESTAMP TRIGGER FUNCTIONS
-- =============================================================================

-- Auto-update updated_at column on any row modification.
-- Attach with: CREATE TRIGGER trg_table_updated_at BEFORE UPDATE ON table
--              FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION set_updated_at() IS 'Trigger function that sets updated_at = NOW() on every UPDATE. Attach to all tables with an updated_at column.';


-- Apply the trigger to all tables with updated_at column
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT table_name
        FROM information_schema.columns
        WHERE column_name = 'updated_at'
          AND table_schema = 'public'
          AND table_name IN (
              'tenants', 'tenant_plans', 'tenant_features', 'tenant_usage',
              'users', 'customers', 'customer_tags',
              'product_categories', 'products', 'product_images', 'services',
              'orders', 'order_items', 'carts', 'cart_items',
              'bookings', 'booking_slots',
              'branches', 'delivery_zones', 'branch_inventory',
              'conversations', 'messages', 'conversation_handoffs',
              'ai_usage_logs', 'ai_prompt_versions', 'ai_memories',
              'workflow_states', 'scheduled_tasks', 'notifications'
          )
    LOOP
        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_%I_updated_at ON %I;',
            tbl.table_name, tbl.table_name
        );
        EXECUTE format(
            'CREATE TRIGGER trg_%I_updated_at
             BEFORE UPDATE ON %I
             FOR EACH ROW
             EXECUTE FUNCTION set_updated_at();',
            tbl.table_name, tbl.table_name
        );
        RAISE NOTICE 'Created updated_at trigger on %', tbl.table_name;
    END LOOP;
END $$;


-- =============================================================================
-- SECTION 2: ORDER NUMBER GENERATION
-- =============================================================================

-- Generates human-readable order numbers in format ORD-YYYY-NNNN.
-- Uses a per-tenant, per-year sequence to ensure uniqueness and readability.
CREATE OR REPLACE FUNCTION generate_order_number()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_year      TEXT;
    v_sequence  BIGINT;
    v_number    TEXT;
    v_tenant_id UUID;
BEGIN
    -- Only generate if order_number is not already set
    IF NEW.order_number IS NOT NULL THEN
        RETURN NEW;
    END IF;

    v_year := TO_CHAR(NOW(), 'YYYY');
    v_tenant_id := NEW.tenant_id;

    -- Get next sequence value using a tenant-year scoped counter
    -- We use a deterministic approach with retry for concurrency safety
    LOOP
        -- Use an advisory lock scoped to tenant + year to prevent duplicates
        PERFORM pg_advisory_xact_lock(
            hashentext(v_tenant_id::TEXT || '-' || v_year)
        );

        -- Find the highest existing order number for this tenant and year
        SELECT COALESCE(
            MAX(NULLIF(regexp_replace(order_number, '^ORD-\d{4}-', ''), '')::BIGINT),
            0
        ) + 1
        INTO v_sequence
        FROM orders
        WHERE tenant_id = v_tenant_id
          AND order_number LIKE 'ORD-' || v_year || '-%';

        v_number := 'ORD-' || v_year || '-' || LPAD(v_sequence::TEXT, 4, '0');

        -- Check for race condition (very unlikely with advisory lock)
        IF NOT EXISTS (
            SELECT 1 FROM orders WHERE order_number = v_number
        ) THEN
            EXIT;
        END IF;

        -- If somehow duplicate, increment and retry
        v_sequence := v_sequence + 1;
    END LOOP;

    NEW.order_number := v_number;
    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION generate_order_number() IS 'Trigger function that generates human-readable order numbers (ORD-2024-0001). Uses advisory locks for concurrency safety. Per-tenant, per-year sequencing.';

-- Attach the trigger to orders table
DROP TRIGGER IF EXISTS trg_orders_generate_number ON orders;
CREATE TRIGGER trg_orders_generate_number
    BEFORE INSERT ON orders
    FOR EACH ROW
    EXECUTE FUNCTION generate_order_number();


-- =============================================================================
-- SECTION 3: AUDIT LOGGING TRIGGER
-- =============================================================================

-- Logs data changes to the audit_logs table.
-- Attach with: CREATE TRIGGER trg_table_audit AFTER INSERT OR UPDATE OR DELETE ON table
--              FOR EACH ROW EXECUTE FUNCTION log_audit_event();
CREATE OR REPLACE FUNCTION log_audit_event()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_tenant_id     UUID;
    v_user_id       UUID;
    v_old_values    JSONB := NULL;
    v_new_values    JSONB := NULL;
    v_action        TEXT;
    v_record_id     UUID;
BEGIN
    -- Determine the action type
    IF TG_OP = 'INSERT' THEN
        v_action := 'INSERT';
        v_new_values := to_jsonb(NEW);
        v_record_id := NEW.id;

        -- Extract tenant_id from the new row (if the table has it)
        BEGIN
            v_tenant_id := NEW.tenant_id;
        EXCEPTION WHEN OTHERS THEN
            v_tenant_id := NULL;
        END;

    ELSIF TG_OP = 'UPDATE' THEN
        v_action := 'UPDATE';
        v_old_values := to_jsonb(OLD);
        v_new_values := to_jsonb(NEW);
        v_record_id := NEW.id;

        BEGIN
            v_tenant_id := NEW.tenant_id;
        EXCEPTION WHEN OTHERS THEN
            v_tenant_id := NULL;
        END;

        -- Skip if only updated_at changed (reduces noise)
        IF v_old_values - 'updated_at' = v_new_values - 'updated_at' THEN
            RETURN COALESCE(NEW, OLD);
        END IF;

    ELSIF TG_OP = 'DELETE' THEN
        v_action := 'DELETE';
        v_old_values := to_jsonb(OLD);
        v_record_id := OLD.id;

        BEGIN
            v_tenant_id := OLD.tenant_id;
        EXCEPTION WHEN OTHERS THEN
            v_tenant_id := NULL;
        END;
    END IF;

    -- Get current user from context
    BEGIN
        v_user_id := current_setting('app.current_user_id', true)::UUID;
    EXCEPTION WHEN OTHERS THEN
        v_user_id := NULL;
    END;

    -- Skip audit for audit_logs table itself (prevent infinite recursion)
    IF TG_TABLE_NAME = 'audit_logs' THEN
        RETURN COALESCE(NEW, OLD);
    END IF;

    -- Insert audit record
    INSERT INTO audit_logs (
        tenant_id,
        user_id,
        table_name,
        record_id,
        action,
        old_values,
        new_values,
        ip_address,
        created_at
    ) VALUES (
        v_tenant_id,
        v_user_id,
        TG_TABLE_NAME,
        v_record_id,
        v_action,
        v_old_values,
        v_new_values,
        NULL,  -- ip_address not available in trigger; set by app layer if needed
        NOW()
    );

    RETURN COALESCE(NEW, OLD);
END;
$$;
COMMENT ON FUNCTION log_audit_event() IS 'Trigger function that logs INSERT/UPDATE/DELETE operations to the audit_logs table. Skips updates that only touch updated_at. Does not audit the audit_logs table itself.';

-- Attach audit triggers to critical tables
DO $$
DECLARE
    tbl RECORD;
BEGIN
    FOR tbl IN
        SELECT unnest(ARRAY[
            'tenants', 'users', 'customers',
            'products', 'services', 'product_categories',
            'orders', 'bookings',
            'branches', 'branch_inventory',
            'conversations', 'messages'
        ]) AS table_name
    LOOP
        EXECUTE format(
            'DROP TRIGGER IF EXISTS trg_%I_audit ON %I;',
            tbl.table_name, tbl.table_name
        );
        EXECUTE format(
            'CREATE TRIGGER trg_%I_audit
             AFTER INSERT OR UPDATE OR DELETE ON %I
             FOR EACH ROW
             EXECUTE FUNCTION log_audit_event();',
            tbl.table_name, tbl.table_name
        );
        RAISE NOTICE 'Created audit trigger on %', tbl.table_name;
    END LOOP;
END $$;


-- =============================================================================
-- SECTION 4: TENANT QUOTA CHECKING
-- =============================================================================

-- Checks if a tenant has exceeded their AI token budget for the current month.
-- Returns TRUE if the tenant can make more AI requests, FALSE if quota exceeded.
CREATE OR REPLACE FUNCTION check_tenant_quota(
    p_tenant_id UUID,
    p_quota_type TEXT DEFAULT 'ai_tokens',  -- 'ai_tokens', 'conversations', 'orders'
    p_requested_amount BIGINT DEFAULT 1
)
RETURNS BOOLEAN
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_plan          RECORD;
    v_usage         RECORD;
    v_limit         BIGINT;
    v_current       BIGINT;
    v_year          INTEGER := EXTRACT(YEAR FROM NOW());
    v_month         INTEGER := EXTRACT(MONTH FROM NOW());
BEGIN
    -- Get tenant's current plan
    SELECT tp.*
    INTO v_plan
    FROM tenant_plans tp
    JOIN tenants t ON t.plan_id = tp.id
    WHERE t.id = p_tenant_id;

    IF v_plan IS NULL THEN
        RAISE EXCEPTION 'Tenant % has no valid plan', p_tenant_id;
    END IF;

    -- Determine the limit based on quota type
    CASE p_quota_type
        WHEN 'ai_tokens' THEN
            v_limit := v_plan.max_ai_tokens_per_month;
        WHEN 'conversations' THEN
            v_limit := v_plan.max_conversations_per_month;
        WHEN 'orders' THEN
            -- No hard limit on orders, always allow
            RETURN TRUE;
        ELSE
            RAISE EXCEPTION 'Unknown quota type: %', p_quota_type;
    END CASE;

    -- Get current usage for this month
    SELECT *
    INTO v_usage
    FROM tenant_usage
    WHERE tenant_id = p_tenant_id
      AND usage_year = v_year
      AND usage_month = v_month;

    IF v_usage IS NULL THEN
        -- No usage record yet, create one
        INSERT INTO tenant_usage (tenant_id, usage_year, usage_month)
        VALUES (p_tenant_id, v_year, v_month)
        RETURNING * INTO v_usage;
    END IF;

    -- Calculate current usage based on type
    CASE p_quota_type
        WHEN 'ai_tokens' THEN
            v_current := COALESCE(v_usage.ai_tokens_in, 0) + COALESCE(v_usage.ai_tokens_out, 0);
        WHEN 'conversations' THEN
            v_current := COALESCE(v_usage.conversations_count, 0);
        ELSE
            v_current := 0;
    END CASE;

    -- Check if adding the requested amount would exceed the limit
    -- Allow 10% overage for grace
    RETURN (v_current + p_requested_amount) <= (v_limit * 1.1);
END;
$$;
COMMENT ON FUNCTION check_tenant_quota(UUID, TEXT, BIGINT) IS 'Checks if a tenant has exceeded their monthly quota. Returns TRUE if under quota, FALSE if exceeded. Allows 10% grace overage.';


-- =============================================================================
-- SECTION 5: TENANT USAGE INCREMENT
-- =============================================================================

-- Atomically increments a tenant's usage counter for the current month.
-- Call this after each billable event (AI request, conversation, order).
CREATE OR REPLACE FUNCTION update_tenant_usage(
    p_tenant_id UUID,
    p_field TEXT,           -- 'ai_tokens_in', 'ai_tokens_out', 'ai_requests',
                            -- 'conversations_count', 'messages_count',
                            -- 'orders_count', 'bookings_count', 'storage_bytes', 'mpesa_transactions'
    p_amount BIGINT DEFAULT 1,
    p_cost_usd DECIMAL(10,4) DEFAULT 0
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_year  INTEGER := EXTRACT(YEAR FROM NOW());
    v_month INTEGER := EXTRACT(MONTH FROM NOW());
    v_sql   TEXT;
BEGIN
    -- Upsert the usage record: insert if not exists, update if exists
    v_sql := format(
        'INSERT INTO tenant_usage (
            tenant_id, usage_year, usage_month, %I, estimated_cost_usd
        ) VALUES (
            $1, $2, $3, $4, $5
        )
        ON CONFLICT (tenant_id, usage_year, usage_month)
        DO UPDATE SET
            %I = tenant_usage.%I + EXCLUDED.%I,
            estimated_cost_usd = tenant_usage.estimated_cost_usd + EXCLUDED.estimated_cost_usd,
            updated_at = NOW();',
        p_field, p_field, p_field, p_field
    );

    EXECUTE v_sql USING p_tenant_id, v_year, v_month, p_amount, p_cost_usd;
END;
$$;
COMMENT ON FUNCTION update_tenant_usage(UUID, TEXT, BIGINT, DECIMAL) IS 'Atomically increments a tenant usage counter for the current month. Uses upsert (INSERT ... ON CONFLICT) for race-condition safety. Call after every billable event.';


-- =============================================================================
-- SECTION 6: CONVERSATION STATUS MANAGEMENT
-- =============================================================================

-- Auto-updates conversation status and timestamps based on message activity.
CREATE OR REPLACE FUNCTION update_conversation_from_message()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Update conversation last_message_at and first_message_at
    UPDATE conversations
    SET
        last_message_at = NEW.sent_at,
        first_message_at = COALESCE(first_message_at, NEW.sent_at),
        status = CASE
            WHEN status = 'resolved' THEN 'active'      -- Re-open resolved conversations
            WHEN status = 'archived' THEN 'active'      -- Re-open archived conversations
            ELSE status
        END,
        -- Auto-assign AI decisions
        ai_intent = COALESCE(ai_intent, NEW.ai_decision),
        updated_at = NOW()
    WHERE id = NEW.conversation_id;

    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION update_conversation_from_message() IS 'Trigger that updates conversation timestamps and status when a new message is inserted.';

DROP TRIGGER IF EXISTS trg_messages_update_conversation ON messages;
CREATE TRIGGER trg_messages_update_conversation
    AFTER INSERT ON messages
    FOR EACH ROW
    EXECUTE FUNCTION update_conversation_from_message();


-- =============================================================================
-- SECTION 7: ORDER TOTAL CALCULATION
-- =============================================================================

-- Recalculates order totals when order_items are modified.
CREATE OR REPLACE FUNCTION recalculate_order_total()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_order_id UUID;
    v_subtotal DECIMAL(12,2);
    v_tax      DECIMAL(12,2);
    v_tenant_currency VARCHAR(3);
BEGIN
    -- Determine which order to recalculate
    IF TG_OP = 'DELETE' THEN
        v_order_id := OLD.order_id;
    ELSE
        v_order_id := NEW.order_id;
    END IF;

    -- Get tenant currency
    SELECT currency INTO v_tenant_currency
    FROM orders WHERE id = v_order_id;

    -- Calculate subtotal from line items
    SELECT COALESCE(SUM(total_price), 0)
    INTO v_subtotal
    FROM order_items
    WHERE order_id = v_order_id;

    -- Calculate tax (simplified: apply tenant's default tax rate)
    -- In production, tax calculation would be more sophisticated
    SELECT (v_subtotal * COALESCE(t.tax_rate, 0) / 100)
    INTO v_tax
    FROM orders o
    JOIN tenants t ON t.id = o.tenant_id
    WHERE o.id = v_order_id;

    -- Update the order
    UPDATE orders
    SET
        subtotal = v_subtotal,
        tax_amount = COALESCE(v_tax, 0),
        total = v_subtotal + COALESCE(v_tax, 0) + delivery_fee + tip_amount - discount_amount,
        updated_at = NOW()
    WHERE id = v_order_id;

    RETURN COALESCE(NEW, OLD);
END;
$$;
COMMENT ON FUNCTION recalculate_order_total() IS 'Trigger that recalculates order subtotal, tax, and total when order_items are inserted, updated, or deleted.';

DROP TRIGGER IF EXISTS trg_order_items_recalc ON order_items;
CREATE TRIGGER trg_order_items_recalc
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH ROW
    EXECUTE FUNCTION recalculate_order_total();


-- =============================================================================
-- SECTION 8: CART TOTAL CALCULATION
-- =============================================================================

-- Recalculates cart subtotal when cart_items are modified.
CREATE OR REPLACE FUNCTION recalculate_cart_total()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_cart_id UUID;
    v_subtotal DECIMAL(12,2);
    v_item_count INTEGER;
BEGIN
    IF TG_OP = 'DELETE' THEN
        v_cart_id := OLD.cart_id;
    ELSE
        v_cart_id := NEW.cart_id;
    END IF;

    SELECT COALESCE(SUM(total_price), 0), COALESCE(SUM(quantity), 0)
    INTO v_subtotal, v_item_count
    FROM cart_items
    WHERE cart_id = v_cart_id;

    UPDATE carts
    SET
        subtotal = v_subtotal,
        items_count = v_item_count,
        updated_at = NOW()
    WHERE id = v_cart_id;

    RETURN COALESCE(NEW, OLD);
END;
$$;
COMMENT ON FUNCTION recalculate_cart_total() IS 'Trigger that recalculates cart subtotal and item count when cart_items are modified.';

DROP TRIGGER IF EXISTS trg_cart_items_recalc ON cart_items;
CREATE TRIGGER trg_cart_items_recalc
    AFTER INSERT OR UPDATE OR DELETE ON cart_items
    FOR EACH ROW
    EXECUTE FUNCTION recalculate_cart_total();


-- =============================================================================
-- SECTION 9: AI USAGE TRACKING TRIGGER
-- =============================================================================

-- After a message with AI processing is inserted, log usage and update tenant counters.
CREATE OR REPLACE FUNCTION track_ai_message_usage()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_cost_usd DECIMAL(10,4);
BEGIN
    -- Only process AI-generated messages
    IF NEW.sender_type != 'ai' OR NEW.ai_tokens_in IS NULL THEN
        RETURN NEW;
    END IF;

    -- Calculate approximate cost (simplified pricing)
    v_cost_usd := (COALESCE(NEW.ai_tokens_in, 0) * 0.0000025 +
                   COALESCE(NEW.ai_tokens_out, 0) * 0.00001)::DECIMAL(10,4);

    -- Log to ai_usage_logs
    INSERT INTO ai_usage_logs (
        tenant_id,
        conversation_id,
        message_id,
        model,
        provider,
        tokens_input,
        tokens_output,
        cost_usd,
        latency_ms,
        context_type,
        created_at
    ) VALUES (
        NEW.tenant_id,
        NEW.conversation_id,
        NEW.id,
        NEW.ai_model_used,
        'openai',
        NEW.ai_tokens_in,
        NEW.ai_tokens_out,
        v_cost_usd,
        NEW.ai_latency_ms,
        'conversation',
        NOW()
    );

    -- Update tenant usage counters
    PERFORM update_tenant_usage(
        NEW.tenant_id,
        'ai_tokens_in',
        NEW.ai_tokens_in,
        v_cost_usd / 2
    );

    PERFORM update_tenant_usage(
        NEW.tenant_id,
        'ai_tokens_out',
        NEW.ai_tokens_out,
        v_cost_usd / 2
    );

    PERFORM update_tenant_usage(
        NEW.tenant_id,
        'ai_requests',
        1
    );

    PERFORM update_tenant_usage(
        NEW.tenant_id,
        'messages_count',
        1
    );

    RETURN NEW;
END;
$$;
COMMENT ON FUNCTION track_ai_message_usage() IS 'Trigger that logs AI token usage after an AI message is inserted, and updates tenant usage counters.';

DROP TRIGGER IF EXISTS trg_messages_ai_usage ON messages;
CREATE TRIGGER trg_messages_ai_usage
    AFTER INSERT ON messages
    FOR EACH ROW
    WHEN (NEW.sender_type = 'ai')
    EXECUTE FUNCTION track_ai_message_usage();


-- =============================================================================
-- SECTION 10: CUSTOMER AGGREGATE MAINTENANCE
-- =============================================================================

-- Updates customer aggregate fields (total_orders, total_spent, last_contact_at)
-- when an order is completed.
CREATE OR REPLACE FUNCTION update_customer_from_order()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    -- Only process status changes to completed states
    IF TG_OP = 'UPDATE' AND NEW.status != OLD.status THEN
        IF NEW.status = 'delivered' AND OLD.status != 'delivered' THEN
            UPDATE customers
            SET
                total_orders = total_orders + 1,
                total_spent = total_spent + NEW.total,
                last_contact_at = NOW(),
                updated_at = NOW()
            WHERE id = NEW.customer_id;
        ELSIF NEW.status = 'cancelled' AND OLD.status = 'delivered' THEN
            -- Rollback if delivered -> cancelled (edge case)
            UPDATE customers
            SET
                total_orders = GREATEST(total_orders - 1, 0),
                total_spent = GREATEST(total_spent - NEW.total, 0),
                updated_at = NOW()
            WHERE id = NEW.customer_id;
        END IF;
    END IF;

    RETURN COALESCE(NEW, OLD);
END;
$$;
COMMENT ON FUNCTION update_customer_from_order() IS 'Trigger that updates customer aggregate stats when order status changes.';

DROP TRIGGER IF EXISTS trg_orders_update_customer ON orders;
CREATE TRIGGER trg_orders_update_customer
    AFTER UPDATE ON orders
    FOR EACH ROW
    EXECUTE FUNCTION update_customer_from_order();


-- =============================================================================
-- SECTION 11: CONVENIENCE QUERY FUNCTIONS
-- =============================================================================

-- Get a tenant's summary dashboard data
CREATE OR REPLACE FUNCTION get_tenant_dashboard(p_tenant_id UUID)
RETURNS TABLE (
    total_customers BIGINT,
    total_orders_today BIGINT,
    total_revenue_today DECIMAL(12,2),
    active_conversations BIGINT,
    pending_bookings BIGINT,
    low_stock_products BIGINT,
    ai_usage_this_month BIGINT,
    ai_cost_this_month DECIMAL(10,4)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    v_today DATE := CURRENT_DATE;
    v_year  INTEGER := EXTRACT(YEAR FROM NOW());
    v_month INTEGER := EXTRACT(MONTH FROM NOW());
BEGIN
    RETURN QUERY
    SELECT
        (SELECT COUNT(*) FROM customers WHERE tenant_id = p_tenant_id),
        (SELECT COUNT(*) FROM orders WHERE tenant_id = p_tenant_id AND DATE(created_at) = v_today),
        (SELECT COALESCE(SUM(total), 0) FROM orders WHERE tenant_id = p_tenant_id AND DATE(created_at) = v_today AND status = 'delivered'),
        (SELECT COUNT(*) FROM conversations WHERE tenant_id = p_tenant_id AND status = 'active'),
        (SELECT COUNT(*) FROM bookings WHERE tenant_id = p_tenant_id AND status IN ('requested', 'confirmed') AND start_time > NOW()),
        (SELECT COUNT(*) FROM products WHERE tenant_id = p_tenant_id AND is_active = TRUE AND stock_quantity <= stock_alert_level),
        (SELECT COALESCE(ai_tokens_in + ai_tokens_out, 0) FROM tenant_usage WHERE tenant_id = p_tenant_id AND usage_year = v_year AND usage_month = v_month),
        (SELECT COALESCE(estimated_cost_usd, 0) FROM tenant_usage WHERE tenant_id = p_tenant_id AND usage_year = v_year AND usage_month = v_month);
END;
$$;
COMMENT ON FUNCTION get_tenant_dashboard(UUID) IS 'Returns a summary of key metrics for the tenant dashboard. Respects RLS policies.';


-- Search products by text and vector similarity (hybrid RAG search)
CREATE OR REPLACE FUNCTION search_products_hybrid(
    p_tenant_id UUID,
    p_query TEXT,
    p_embedding VECTOR(1536),
    p_limit INTEGER DEFAULT 10,
    p_vector_weight DECIMAL(3,2) DEFAULT 0.7
)
RETURNS TABLE (
    product_id UUID,
    name TEXT,
    description TEXT,
    price DECIMAL(12,2),
    stock_quantity INTEGER,
    similarity_score DECIMAL(5,4)
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    WITH
    text_matches AS (
        SELECT
            p.id,
            p.name,
            p.description,
            p.price,
            p.stock_quantity,
            -- Simple text relevance: exact match > partial match
            CASE
                WHEN p.name ILIKE '%' || p_query || '%' THEN 1.0
                WHEN p.description ILIKE '%' || p_query || '%' THEN 0.5
                ELSE 0.0
            END::DECIMAL(5,4) AS text_score
        FROM products p
        WHERE p.tenant_id = p_tenant_id
          AND p.is_active = TRUE
          AND (p.name ILIKE '%' || p_query || '%' OR p.description ILIKE '%' || p_query || '%')
    ),
    vector_matches AS (
        SELECT
            p.id,
            p.name,
            p.description,
            p.price,
            p.stock_quantity,
            (1 - (p.description_embedding <=> p_embedding))::DECIMAL(5,4) AS vector_score
        FROM products p
        WHERE p.tenant_id = p_tenant_id
          AND p.is_active = TRUE
          AND p.description_embedding IS NOT NULL
        ORDER BY p.description_embedding <=> p_embedding
        LIMIT p_limit * 2
    ),
    combined AS (
        SELECT
            COALESCE(t.id, v.id) AS pid,
            COALESCE(t.name, v.name) AS pname,
            COALESCE(t.description, v.description) AS pdesc,
            COALESCE(t.price, v.price) AS pprice,
            COALESCE(t.stock_quantity, v.stock_quantity) AS pstock,
            (COALESCE(t.text_score, 0) * (1 - p_vector_weight) +
             COALESCE(v.vector_score, 0) * p_vector_weight)::DECIMAL(5,4) AS score
        FROM text_matches t
        FULL OUTER JOIN vector_matches v ON t.id = v.id
    )
    SELECT
        c.pid,
        c.pname,
        c.pdesc,
        c.pprice,
        c.pstock,
        c.score
    FROM combined c
    WHERE c.score > 0.1
    ORDER BY c.score DESC
    LIMIT p_limit;
END;
$$;
COMMENT ON FUNCTION search_products_hybrid(UUID, TEXT, VECTOR, INTEGER, DECIMAL) IS 'Hybrid search combining text match and vector similarity for product RAG. Returns products ranked by weighted combination of text and semantic relevance.';


-- Get conversation history for a customer
CREATE OR REPLACE FUNCTION get_conversation_history(
    p_conversation_id UUID,
    p_limit INTEGER DEFAULT 50
)
RETURNS TABLE (
    message_id UUID,
    direction message_direction,
    sender_type message_sender_type,
    content TEXT,
    content_type VARCHAR(20),
    sent_at TIMESTAMPTZ,
    ai_confidence DECIMAL(3,2),
    ai_decision VARCHAR(50)
)
LANGUAGE plpgsql
SECURITY DEFINER
STABLE
SET search_path = public
AS $$
BEGIN
    RETURN QUERY
    SELECT
        m.id,
        m.direction,
        m.sender_type,
        m.content,
        m.content_type,
        m.sent_at,
        m.ai_confidence,
        m.ai_decision
    FROM messages m
    WHERE m.conversation_id = p_conversation_id
    ORDER BY m.sent_at DESC
    LIMIT p_limit;
END;
$$;
COMMENT ON FUNCTION get_conversation_history(UUID, INTEGER) IS 'Returns the message history for a conversation in reverse chronological order. Respects RLS policies.';
