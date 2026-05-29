-- =============================================================================
-- DataMonks AI Business Assistant Platform — Complete Database Schema
-- =============================================================================
-- File: 002_schema.sql
-- Description: All tables, indexes, constraints, and comments for the platform.
--   PostgreSQL 16 + PostGIS + pgvector
--   Every tenant-scoped table has a tenant_id UUID column for RLS isolation.
-- =============================================================================
-- RUN ORDER: Execute AFTER 001_extensions.sql
-- =============================================================================

-- =============================================================================
-- SECTION 1: ENUM TYPES
-- =============================================================================

CREATE TYPE user_role AS ENUM ('owner', 'admin', 'staff', 'support');
COMMENT ON TYPE user_role IS 'Staff roles within a tenant business';

CREATE TYPE subscription_plan AS ENUM ('starter', 'growth', 'business', 'enterprise');
COMMENT ON TYPE subscription_plan IS 'Tenant subscription tiers';

CREATE TYPE subscription_status AS ENUM ('trial', 'active', 'past_due', 'suspended', 'cancelled');
COMMENT ON TYPE subscription_status IS 'Lifecycle state of a tenant subscription';

CREATE TYPE conversation_channel AS ENUM ('whatsapp', 'instagram', 'messenger', 'web', 'sms', 'email');
COMMENT ON TYPE conversation_channel IS 'Messaging channel for customer conversations';

CREATE TYPE conversation_status AS ENUM ('active', 'pending', 'resolved', 'archived', 'spam');
COMMENT ON TYPE conversation_status IS 'Lifecycle state of a conversation';

CREATE TYPE message_direction AS ENUM ('inbound', 'outbound');
COMMENT ON TYPE message_direction IS 'Message flow direction relative to the business';

CREATE TYPE message_sender_type AS ENUM ('customer', 'ai', 'human', 'system');
COMMENT ON TYPE message_sender_type IS 'Who sent the message';

CREATE TYPE order_status AS ENUM (
    'pending', 'confirmed', 'paid', 'processing', 'ready', 'out_for_delivery',
    'delivered', 'cancelled', 'refunded', 'disputed'
);
COMMENT ON TYPE order_status IS 'Order workflow state machine states';

CREATE TYPE booking_status AS ENUM (
    'requested', 'confirmed', 'checked_in', 'in_progress',
    'completed', 'no_show', 'cancelled', 'rescheduled'
);
COMMENT ON TYPE booking_status IS 'Booking/appointment lifecycle states';

CREATE TYPE payment_status AS ENUM ('pending', 'paid', 'partial', 'failed', 'refunded');
COMMENT ON TYPE payment_status IS 'Payment state for orders and bookings';

CREATE TYPE payment_method AS ENUM ('mpesa', 'card', 'bank_transfer', 'cash', 'coupon', 'mixed');
COMMENT ON TYPE payment_method IS 'Supported payment methods';

CREATE TYPE notification_type AS ENUM ('order_update', 'booking_reminder', 'payment', 'system', 'ai_alert');
COMMENT ON TYPE notification_type IS 'Types of notifications sent to users';

CREATE TYPE notification_channel AS ENUM ('in_app', 'push', 'email', 'sms', 'whatsapp');
COMMENT ON TYPE notification_channel IS 'Delivery channel for notifications';

CREATE TYPE task_status AS ENUM ('pending', 'running', 'completed', 'failed', 'cancelled');
COMMENT ON TYPE task_status IS 'Status of scheduled background tasks';

CREATE TYPE task_type AS ENUM (
    'follow_up', 'abandoned_cart', 'booking_reminder',
    'review_request', 'payment_reminder', 'ai_retrain'
);
COMMENT ON TYPE task_type IS 'Categories of scheduled tasks';


-- =============================================================================
-- SECTION 2: CORE TENANT TABLES
-- =============================================================================

-- Tenant subscription plan definitions
CREATE TABLE tenant_plans (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name        VARCHAR(50) NOT NULL,                    -- "Starter", "Growth", etc.
    slug        VARCHAR(20) NOT NULL UNIQUE,              -- URL-friendly identifier
    description TEXT,
    monthly_price   DECIMAL(10,2) NOT NULL DEFAULT 0,    -- Price in USD
    annual_price    DECIMAL(10,2) NOT NULL DEFAULT 0,    -- Price in USD
    max_users       INTEGER NOT NULL DEFAULT 1,          -- Staff seats included
    max_branches    INTEGER NOT NULL DEFAULT 1,
    max_products    INTEGER NOT NULL DEFAULT 50,
    max_conversations_per_month INTEGER NOT NULL DEFAULT 100,
    max_ai_tokens_per_month     BIGINT NOT NULL DEFAULT 50000,
    ai_model_tier   VARCHAR(20) NOT NULL DEFAULT 'basic', -- "basic", "advanced", "premium"
    includes_postgis        BOOLEAN NOT NULL DEFAULT FALSE,
    includes_advanced_ai    BOOLEAN NOT NULL DEFAULT FALSE,
    includes_booking_engine BOOLEAN NOT NULL DEFAULT FALSE,
    includes_analytics      BOOLEAN NOT NULL DEFAULT FALSE,
    includes_api_access     BOOLEAN NOT NULL DEFAULT FALSE,
    includes_mpesa          BOOLEAN NOT NULL DEFAULT FALSE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE tenant_plans IS 'Subscription plan definitions. Populate via seed data.';
COMMENT ON COLUMN tenant_plans.slug IS 'URL-friendly plan identifier used in signup flows';
COMMENT ON COLUMN tenant_plans.ai_model_tier IS 'GPT model access level: basic=gpt-4o-mini, advanced=gpt-4o, premium=gpt-4 + vision';

-- Main tenant/business table — the root of all tenant-scoped data
CREATE TABLE tenants (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name                VARCHAR(255) NOT NULL,              -- Business name (e.g., "Taste of Africa Bakery")
    slug                VARCHAR(100) NOT NULL UNIQUE,       -- URL subdomain identifier
    description         TEXT,
    industry            VARCHAR(50),                        -- "retail", "services", "travel", "food", "health", "other"
    email               VARCHAR(255),
    phone               VARCHAR(30),                        -- Primary business phone (E.164 format)
    website             VARCHAR(255),
    logo_url            VARCHAR(500),                       -- S3/CloudFront URL
    timezone            VARCHAR(50) NOT NULL DEFAULT 'Africa/Nairobi',
    currency            VARCHAR(3) NOT NULL DEFAULT 'KES',  -- ISO 4217
    language            VARCHAR(5) NOT NULL DEFAULT 'en',   -- ISO 639-1
    plan_id             UUID REFERENCES tenant_plans(id) ON DELETE SET NULL,
    plan_slug           subscription_plan NOT NULL DEFAULT 'starter',
    subscription_status subscription_status NOT NULL DEFAULT 'trial',
    trial_ends_at       TIMESTAMPTZ,
    subscription_renewal_date TIMESTAMPTZ,

    -- AI Configuration
    ai_enabled              BOOLEAN NOT NULL DEFAULT TRUE,
    ai_auto_reply           BOOLEAN NOT NULL DEFAULT TRUE,  -- AI responds without human approval
    ai_personality          VARCHAR(20) NOT NULL DEFAULT 'professional', -- "professional", "friendly", "casual", "luxury"
    ai_temperature          DECIMAL(3,2) NOT NULL DEFAULT 0.7 CHECK (ai_temperature BETWEEN 0.0 AND 1.0),
    ai_max_tokens           INTEGER NOT NULL DEFAULT 500,
    ai_welcome_message      TEXT,                           -- Custom greeting sent to new customers
    ai_fallback_message     TEXT NOT NULL DEFAULT 'Let me connect you with a human agent who can help further.',
    ai_handoff_threshold    DECIMAL(3,2) NOT NULL DEFAULT 0.3, -- Confidence score below which to handoff
    business_hours_json     JSONB NOT NULL DEFAULT '{"mon":{"open":"08:00","close":"18:00"},"tue":{"open":"08:00","close":"18:00"},"wed":{"open":"08:00","close":"18:00"},"thu":{"open":"08:00","close":"18:00"},"fri":{"open":"08:00","close":"18:00"},"sat":{"open":"09:00","close":"14:00"},"sun":null}'::jsonb,

    -- M-Pesa Configuration
    mpesa_enabled           BOOLEAN NOT NULL DEFAULT FALSE,
    mpesa_shortcode         VARCHAR(20),
    mpesa_passkey           VARCHAR(255),
    mpesa_consumer_key      VARCHAR(255),
    mpesa_consumer_secret   VARCHAR(255),
    mpesa_environment       VARCHAR(10) NOT NULL DEFAULT 'sandbox', -- "sandbox" or "production"

    -- WhatsApp Business API Configuration
    waba_phone_id           VARCHAR(50),                    -- WhatsApp Business Account phone number ID
    waba_access_token       TEXT,                           -- Encrypted access token
    waba_webhook_verify_token VARCHAR(255),                 -- Webhook verification token

    -- Feature Flags (overrides plan defaults)
    feature_flags           JSONB NOT NULL DEFAULT '{}'::jsonb,

    -- Billing
    billing_email           VARCHAR(255),
    billing_address         JSONB,

    -- Metadata
    metadata                JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE tenants IS 'Root tenant table. Every business on the platform has one row. All other tenant-scoped tables reference this.';
COMMENT ON COLUMN tenants.slug IS 'Unique subdomain identifier, e.g., "tasteofafrica" -> tasteofafrica.datamonks.app';
COMMENT ON COLUMN tenants.ai_personality IS 'Controls the tone/personality of AI responses';
COMMENT ON COLUMN tenants.business_hours_json IS 'JSON object with day-of-week keys and open/close times';

CREATE INDEX idx_tenants_slug ON tenants(slug);
CREATE INDEX idx_tenants_plan ON tenants(plan_id);
CREATE INDEX idx_tenants_status ON tenants(subscription_status);
CREATE INDEX idx_tenants_created ON tenants(created_at);


-- Per-tenant feature flag overrides
CREATE TABLE tenant_features (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    feature_key     VARCHAR(50) NOT NULL,     -- e.g., "mpesa", "booking_engine", "ai_follow_up"
    enabled         BOOLEAN NOT NULL DEFAULT FALSE,
    config_json     JSONB NOT NULL DEFAULT '{}'::jsonb,  -- Feature-specific configuration
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, feature_key)
);
COMMENT ON TABLE tenant_features IS 'Granular feature flags per tenant. Allows plan features to be toggled individually.';

CREATE INDEX idx_tenant_features_tenant ON tenant_features(tenant_id);


-- Monthly usage tracking per tenant (for billing and quotas)
CREATE TABLE tenant_usage (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id               UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    usage_year              INTEGER NOT NULL,     -- 2024
    usage_month             INTEGER NOT NULL CHECK (usage_month BETWEEN 1 AND 12),
    ai_tokens_in            BIGINT NOT NULL DEFAULT 0,
    ai_tokens_out           BIGINT NOT NULL DEFAULT 0,
    ai_requests             BIGINT NOT NULL DEFAULT 0,
    conversations_count     BIGINT NOT NULL DEFAULT 0,
    messages_count          BIGINT NOT NULL DEFAULT 0,
    orders_count            BIGINT NOT NULL DEFAULT 0,
    bookings_count          BIGINT NOT NULL DEFAULT 0,
    storage_bytes           BIGINT NOT NULL DEFAULT 0,      -- Media storage
    mpesa_transactions      BIGINT NOT NULL DEFAULT 0,
    estimated_cost_usd      DECIMAL(10,4) NOT NULL DEFAULT 0,  -- AI compute cost
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, usage_year, usage_month)
);
COMMENT ON TABLE tenant_usage IS 'Aggregated monthly usage per tenant for billing and quota enforcement.';

CREATE INDEX idx_tenant_usage_tenant ON tenant_usage(tenant_id);
CREATE INDEX idx_tenant_usage_period ON tenant_usage(usage_year, usage_month);


-- =============================================================================
-- SECTION 3: USER & AUTH TABLES
-- =============================================================================

-- Staff users (members of tenant businesses)
CREATE TABLE users (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    email           VARCHAR(255) NOT NULL,
    password_hash   VARCHAR(255) NOT NULL,          -- bcrypt hash
    first_name      VARCHAR(100) NOT NULL,
    last_name       VARCHAR(100) NOT NULL,
    phone           VARCHAR(30),
    avatar_url      VARCHAR(500),
    role            user_role NOT NULL DEFAULT 'staff',
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    last_login_at   TIMESTAMPTZ,
    email_verified_at TIMESTAMPTZ,
    preferences     JSONB NOT NULL DEFAULT '{}'::jsonb,   -- UI preferences, notification settings
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, email)  -- Email unique within tenant, not globally
);
COMMENT ON TABLE users IS 'Staff members of tenant businesses. Scoped per-tenant; same person can be staff at multiple tenants with separate accounts.';
COMMENT ON COLUMN users.role IS 'owner = full access including billing; admin = full access except billing; staff = day-to-day operations; support = read-only + conversations';

CREATE INDEX idx_users_tenant ON users(tenant_id);
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_role ON users(role);
CREATE INDEX idx_users_active ON users(tenant_id, is_active);


-- JWT session tracking
CREATE TABLE user_sessions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    token_hash      VARCHAR(255) NOT NULL,          -- SHA-256 hash of JWT token
    device_info     JSONB,                          -- browser, OS, device type
    ip_address      INET,
    expires_at      TIMESTAMPTZ NOT NULL,
    revoked_at      TIMESTAMPTZ,                    -- Set when user logs out
    last_active_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE user_sessions IS 'JWT session tracking for security and logout functionality.';

CREATE INDEX idx_sessions_user ON user_sessions(user_id);
CREATE INDEX idx_sessions_tenant ON user_sessions(tenant_id);
CREATE INDEX idx_sessions_expires ON user_sessions(expires_at);
CREATE INDEX idx_sessions_token ON user_sessions(token_hash);


-- Append-only audit trail
CREATE TABLE audit_logs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id         UUID REFERENCES users(id) ON DELETE SET NULL,
    table_name      VARCHAR(64) NOT NULL,           -- Table that was modified
    record_id       UUID,                           -- Primary key of modified row
    action          VARCHAR(10) NOT NULL,            -- INSERT, UPDATE, DELETE, SELECT (for sensitive tables)
    old_values      JSONB,                          -- Previous values (for UPDATE/DELETE)
    new_values      JSONB,                          -- New values (for INSERT/UPDATE)
    ip_address      INET,
    user_agent      VARCHAR(500),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE audit_logs IS 'Append-only audit trail of all data modifications. Use TimescaleDB or pg_partman for partitioning on large deployments.';

CREATE INDEX idx_audit_tenant ON audit_logs(tenant_id);
CREATE INDEX idx_audit_user ON audit_logs(user_id);
CREATE INDEX idx_audit_table ON audit_logs(table_name);
CREATE INDEX idx_audit_record ON audit_logs(record_id);
CREATE INDEX idx_audit_created ON audit_logs(created_at);


-- =============================================================================
-- SECTION 4: CUSTOMER TABLES
-- =============================================================================

-- End customers (people who message the business via WhatsApp/Instagram/etc)
CREATE TABLE customers (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id           UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    phone               VARCHAR(30),                    -- Primary phone (E.164 format, e.g., +254712345678)
    email               VARCHAR(255),
    first_name          VARCHAR(100),
    last_name           VARCHAR(100),
    display_name        VARCHAR(200),                   -- Preferred name for AI to use
    profile_picture_url VARCHAR(500),

    -- Location (for delivery orders)
    location            GEOGRAPHY(POINT, 4326),         -- Customer's delivery address coordinates
    location_address    TEXT,                           -- Human-readable address
    location_updated_at TIMESTAMPTZ,                    -- When location was last updated

    -- Preferences (AI-learned)
    preferences_json    JSONB NOT NULL DEFAULT '{}'::jsonb,  -- e.g., {"dietary": "halal", "language": "sw"}
    notes               TEXT,                           -- Internal notes about customer

    -- Channel identities (link same person across channels)
    whatsapp_id         VARCHAR(50),                    -- WhatsApp phone number ID
    instagram_id        VARCHAR(50),                    -- Instagram scoped user ID
    messenger_id        VARCHAR(50),                    -- Messenger PSID

    -- Metadata
    last_contact_at     TIMESTAMPTZ,                    -- Last time customer messaged
    total_orders        INTEGER NOT NULL DEFAULT 0,
    total_spent         DECIMAL(12,2) NOT NULL DEFAULT 0,
    loyalty_points      INTEGER NOT NULL DEFAULT 0,
    metadata            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(tenant_id, phone)
);
COMMENT ON TABLE customers IS 'End customers who interact with the business via messaging channels. One row per tenant, so the same phone number can exist across multiple tenants.';
COMMENT ON COLUMN customers.phone IS 'E.164 format: +{country_code}{number}, e.g., +254712345678';
COMMENT ON COLUMN customers.whatsapp_id IS 'WhatsApp Business API phone number ID for this customer';
COMMENT ON COLUMN customers.preferences_json IS 'AI-learned customer preferences used for personalization';

CREATE INDEX idx_customers_tenant ON customers(tenant_id);
CREATE INDEX idx_customers_phone ON customers(phone);
CREATE INDEX idx_customers_name ON customers(display_name);
CREATE INDEX idx_customers_location ON customers USING GIST(location);
CREATE INDEX idx_customers_whatsapp ON customers(tenant_id, whatsapp_id);
CREATE INDEX idx_customers_instagram ON customers(tenant_id, instagram_id);
CREATE INDEX idx_customers_messenger ON customers(tenant_id, messenger_id);
CREATE INDEX idx_customers_created ON customers(created_at);


-- Customer tagging system
CREATE TABLE customer_tags (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id   UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    tag         VARCHAR(50) NOT NULL,     -- e.g., "vip", "first-time", "allergic-nuts", "halal"
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, customer_id, tag)
);
COMMENT ON TABLE customer_tags IS 'Tags for customer segmentation and AI personalization.';

CREATE INDEX idx_customer_tags_tenant ON customer_tags(tenant_id);
CREATE INDEX idx_customer_tags_customer ON customer_tags(customer_id);
CREATE INDEX idx_customer_tags_tag ON customer_tags(tag);


-- =============================================================================
-- SECTION 5: PRODUCT & CATALOG TABLES
-- =============================================================================

-- Product category tree
CREATE TABLE product_categories (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    parent_id       UUID REFERENCES product_categories(id) ON DELETE SET NULL,  -- Self-referential for tree
    name            VARCHAR(100) NOT NULL,
    slug            VARCHAR(100) NOT NULL,
    description     TEXT,
    image_url       VARCHAR(500),
    sort_order      INTEGER NOT NULL DEFAULT 0,
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, slug)
);
COMMENT ON TABLE product_categories IS 'Hierarchical product categories per tenant. Self-referential for sub-categories.';

CREATE INDEX idx_categories_tenant ON product_categories(tenant_id);
CREATE INDEX idx_categories_parent ON product_categories(parent_id);
CREATE INDEX idx_categories_slug ON product_categories(tenant_id, slug);


-- Products catalog — the main item table
CREATE TABLE products (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    category_id     UUID REFERENCES product_categories(id) ON DELETE SET NULL,
    name            VARCHAR(255) NOT NULL,
    slug            VARCHAR(255),
    description     TEXT,                           -- Rich text / HTML
    description_embedding VECTOR(1536),             -- pgvector: text embedding for RAG semantic search
    short_description VARCHAR(280),                 -- For quick AI responses
    sku             VARCHAR(100),                   -- Stock keeping unit
    barcode         VARCHAR(50),                    -- EAN/UPC
    price           DECIMAL(12,2) NOT NULL DEFAULT 0,
    compare_at_price DECIMAL(12,2),                 -- Original price for "was/now" display
    cost_price      DECIMAL(12,2),                  -- For margin calculations
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',
    tax_rate        DECIMAL(5,2) NOT NULL DEFAULT 0, -- Percentage, e.g., 16.00 for 16% VAT
    stock_quantity  INTEGER NOT NULL DEFAULT 0,
    stock_alert_level INTEGER NOT NULL DEFAULT 10,  -- Alert when stock below this
    track_inventory BOOLEAN NOT NULL DEFAULT TRUE,
    allow_backorder BOOLEAN NOT NULL DEFAULT FALSE,
    weight_grams    INTEGER,                        -- For shipping calculations
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    is_featured     BOOLEAN NOT NULL DEFAULT FALSE,
    is_available_for_ai BOOLEAN NOT NULL DEFAULT TRUE,  -- Include in AI product recommendations
    tags            VARCHAR(50)[] DEFAULT '{}',     -- Array of tags for filtering
    attributes      JSONB NOT NULL DEFAULT '{}'::jsonb,  -- Custom attributes: {"color": "red", "size": "XL"}
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, sku)
);
COMMENT ON TABLE products IS 'Product catalog per tenant. Includes vector embedding for AI semantic search (RAG).';
COMMENT ON COLUMN products.description_embedding IS '1536-dimensional vector embedding of product description for semantic similarity search. Updated via AI pipeline.';
COMMENT ON COLUMN products.is_available_for_ai IS 'Whether this product should be included in AI recommendations and RAG context';

CREATE INDEX idx_products_tenant ON products(tenant_id);
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_products_name ON products(name);
CREATE INDEX idx_products_sku ON products(tenant_id, sku);
CREATE INDEX idx_products_active ON products(tenant_id, is_active);
CREATE INDEX idx_products_featured ON products(tenant_id, is_featured);
CREATE INDEX idx_products_price ON products(price);
-- pgvector HNSW index for fast approximate nearest neighbor search
CREATE INDEX idx_products_embedding ON products USING hnsw (description_embedding vector_cosine_ops);


-- Product images (S3/CloudFront references)
CREATE TABLE product_images (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    product_id      UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    s3_key          VARCHAR(500) NOT NULL,            -- S3 object key
    cdn_url         VARCHAR(500) NOT NULL,            -- CloudFront/public URL
    alt_text        VARCHAR(255),                     -- Accessibility
    sort_order      INTEGER NOT NULL DEFAULT 0,
    is_primary      BOOLEAN NOT NULL DEFAULT FALSE,   -- Main image shown in listings
    file_size       INTEGER,                          -- Bytes
    mime_type       VARCHAR(50),
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE product_images IS 'Product image references stored in S3. CDN URL for fast delivery.';

CREATE INDEX idx_product_images_product ON product_images(product_id);
CREATE INDEX idx_product_images_primary ON product_images(product_id, is_primary);


-- Services (for salons, clinics, tour companies, etc.)
CREATE TABLE services (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    name            VARCHAR(255) NOT NULL,
    slug            VARCHAR(255),
    description     TEXT,
    description_embedding VECTOR(1536),             -- pgvector for RAG
    duration_minutes INTEGER NOT NULL DEFAULT 30,   -- Service duration
    price           DECIMAL(12,2) NOT NULL DEFAULT 0,
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',
    deposit_required DECIMAL(12,2),                 -- Upfront deposit amount
    deposit_percent  INTEGER,                       -- Alternative: deposit as % of price
    max_participants INTEGER NOT NULL DEFAULT 1,    -- For group services/tours
    buffer_minutes   INTEGER NOT NULL DEFAULT 0,    -- Gap between bookings
    color            VARCHAR(7),                    -- Hex color for calendar display
    is_active        BOOLEAN NOT NULL DEFAULT TRUE,
    requires_staff   BOOLEAN NOT NULL DEFAULT TRUE, -- Does this service need a staff assignment?
    metadata         JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE services IS 'Services offered by the tenant: salon treatments, tour packages, clinic appointments, etc.';
COMMENT ON COLUMN services.description_embedding IS 'Vector embedding for AI service recommendations';

CREATE INDEX idx_services_tenant ON services(tenant_id);
CREATE INDEX idx_services_active ON services(tenant_id, is_active);
CREATE INDEX idx_services_embedding ON services USING hnsw (description_embedding vector_cosine_ops);


-- =============================================================================
-- SECTION 6: ORDER TABLES
-- =============================================================================

-- Orders with workflow state machine
CREATE TABLE orders (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id     UUID NOT NULL REFERENCES customers(id) ON DELETE RESTRICT,
    branch_id       UUID,                            -- FK to branches added after branches table creation
    order_number    VARCHAR(20) NOT NULL UNIQUE,    -- Human-readable: ORD-2024-0001

    -- Order status workflow
    status          order_status NOT NULL DEFAULT 'pending',
    previous_status order_status,                   -- For rollback tracking

    -- Financials
    subtotal        DECIMAL(12,2) NOT NULL DEFAULT 0,
    discount_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
    tax_amount      DECIMAL(12,2) NOT NULL DEFAULT 0,
    delivery_fee    DECIMAL(12,2) NOT NULL DEFAULT 0,
    tip_amount      DECIMAL(12,2) NOT NULL DEFAULT 0,
    total           DECIMAL(12,2) NOT NULL DEFAULT 0,
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',

    -- Payment
    payment_status  payment_status NOT NULL DEFAULT 'pending',
    payment_method  payment_method,
    mpesa_receipt   VARCHAR(50),                    -- M-Pesa transaction receipt
    paid_at         TIMESTAMPTZ,

    -- Delivery
    delivery_type   VARCHAR(20) NOT NULL DEFAULT 'pickup',  -- "pickup", "delivery", "dine_in"
    delivery_address TEXT,
    delivery_location GEOGRAPHY(POINT, 4326),       -- Customer coordinates for delivery
    delivery_distance_km DECIMAL(6,2),              -- Calculated distance
    delivery_estimated_at TIMESTAMPTZ,              -- Estimated delivery time
    delivered_at    TIMESTAMPTZ,

    -- Source tracking
    source_channel  conversation_channel NOT NULL DEFAULT 'whatsapp',  -- Where order originated
    conversation_id UUID,                           -- Link to conversation if from messaging

    -- Timestamps
    confirmed_at    TIMESTAMPTZ,                    -- When order was confirmed
    processed_at    TIMESTAMPTZ,                    -- When processing started
    ready_at        TIMESTAMPTZ,                    -- When ready for pickup/delivery
    cancelled_at    TIMESTAMPTZ,
    cancellation_reason TEXT,

    -- AI tracking
    ai_assisted     BOOLEAN NOT NULL DEFAULT FALSE, -- Was AI involved in this order?
    ai_confidence   DECIMAL(3,2),                   -- AI confidence in understanding the order

    notes           TEXT,
    internal_notes  TEXT,                           -- Staff-only notes
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE orders IS 'Customer orders with full workflow state machine. Status transitions: pending -> confirmed -> paid -> processing -> ready -> out_for_delivery -> delivered.';
COMMENT ON COLUMN orders.order_number IS 'Human-readable order ID generated by trigger function';
COMMENT ON COLUMN orders.ai_assisted IS 'TRUE if the order was created or processed with AI assistance';

CREATE INDEX idx_orders_tenant ON orders(tenant_id);
CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_orders_status ON orders(tenant_id, status);
CREATE INDEX idx_orders_payment ON orders(tenant_id, payment_status);
CREATE INDEX idx_orders_number ON orders(order_number);
CREATE INDEX idx_orders_created ON orders(created_at);
CREATE INDEX idx_orders_branch ON orders(branch_id);
CREATE INDEX idx_orders_conversation ON orders(conversation_id);
CREATE INDEX idx_orders_delivery_location ON orders USING GIST(delivery_location);


-- Order line items
CREATE TABLE order_items (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    order_id        UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id      UUID REFERENCES products(id) ON DELETE SET NULL,
    service_id      UUID REFERENCES services(id) ON DELETE SET NULL,

    name            VARCHAR(255) NOT NULL,           -- Denormalized product name at time of order
    description     TEXT,                           -- Denormalized description
    quantity        INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price      DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_price     DECIMAL(12,2) NOT NULL DEFAULT 0,
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',

    -- For product variants
    variant_label   VARCHAR(100),                   -- e.g., "Large", "Chocolate"
    attributes      JSONB NOT NULL DEFAULT '{}'::jsonb,

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE order_items IS 'Individual line items within an order. Denormalizes product name/price for historical accuracy.';

CREATE INDEX idx_order_items_order ON order_items(order_id);
CREATE INDEX idx_order_items_product ON order_items(product_id);
CREATE INDEX idx_order_items_service ON order_items(service_id);
CREATE INDEX idx_order_items_tenant ON order_items(tenant_id);


-- Shopping carts (session-based, also AI-assisted ordering)
CREATE TABLE carts (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id     UUID REFERENCES customers(id) ON DELETE CASCADE,
    session_id      VARCHAR(255),                   -- For anonymous/guest carts
    conversation_id UUID,                           -- Link to messaging conversation

    -- Cart state
    status          VARCHAR(20) NOT NULL DEFAULT 'active',  -- "active", "converted", "abandoned", "expired"
    items_count     INTEGER NOT NULL DEFAULT 0,
    subtotal        DECIMAL(12,2) NOT NULL DEFAULT 0,
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',

    -- AI
    ai_suggested    BOOLEAN NOT NULL DEFAULT FALSE, -- Were items AI-suggested?

    -- Expiry
    expires_at      TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '24 hours'),
    converted_to_order_id UUID REFERENCES orders(id) ON DELETE SET NULL,

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE carts IS 'Active shopping carts. Can be linked to customers or anonymous sessions. AI can populate carts from conversation context.';

CREATE INDEX idx_carts_tenant ON carts(tenant_id);
CREATE INDEX idx_carts_customer ON carts(customer_id);
CREATE INDEX idx_carts_session ON carts(session_id);
CREATE INDEX idx_carts_status ON carts(tenant_id, status);
CREATE INDEX idx_carts_expires ON carts(expires_at);


-- Cart line items
CREATE TABLE cart_items (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    cart_id         UUID NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
    product_id      UUID REFERENCES products(id) ON DELETE CASCADE,
    service_id      UUID REFERENCES services(id) ON DELETE CASCADE,
    quantity        INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
    unit_price      DECIMAL(12,2) NOT NULL DEFAULT 0,
    total_price     DECIMAL(12,2) NOT NULL DEFAULT 0,
    currency        VARCHAR(3) NOT NULL DEFAULT 'KES',
    variant_label   VARCHAR(100),
    ai_suggested    BOOLEAN NOT NULL DEFAULT FALSE,
    notes           TEXT,                           -- e.g., "No onions"
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(cart_id, product_id, variant_label)  -- Prevent duplicate items
);
COMMENT ON TABLE cart_items IS 'Individual items within a shopping cart.';

CREATE INDEX idx_cart_items_cart ON cart_items(cart_id);
CREATE INDEX idx_cart_items_product ON cart_items(product_id);


-- =============================================================================
-- SECTION 7: BOOKING TABLES
-- =============================================================================

-- Appointments and reservations
CREATE TABLE bookings (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id     UUID NOT NULL REFERENCES customers(id) ON DELETE RESTRICT,
    service_id      UUID NOT NULL REFERENCES services(id) ON DELETE RESTRICT,
    branch_id       UUID REFERENCES branches(id) ON DELETE SET NULL,
    staff_id        UUID REFERENCES users(id) ON DELETE SET NULL,  -- Assigned staff member

    -- Timing
    start_time      TIMESTAMPTZ NOT NULL,
    end_time        TIMESTAMPTZ NOT NULL,
    timezone        VARCHAR(50) NOT NULL DEFAULT 'Africa/Nairobi',

    -- Status
    status          booking_status NOT NULL DEFAULT 'requested',
    previous_status booking_status,

    -- Participants
    participant_count INTEGER NOT NULL DEFAULT 1,
    participant_names TEXT[],                         -- For group bookings

    -- Financials
    price           DECIMAL(12,2) NOT NULL DEFAULT 0,
    deposit_amount  DECIMAL(12,2) NOT NULL DEFAULT 0,
    deposit_paid    BOOLEAN NOT NULL DEFAULT FALSE,
    deposit_receipt VARCHAR(50),
    payment_status  payment_status NOT NULL DEFAULT 'pending',

    -- Source
    source_channel  conversation_channel NOT NULL DEFAULT 'whatsapp',
    conversation_id UUID,

    -- AI
    ai_assisted     BOOLEAN NOT NULL DEFAULT FALSE,

    -- Reminders
    reminder_sent_at TIMESTAMPTZ,
    follow_up_sent_at TIMESTAMPTZ,

    -- Customer notes
    customer_notes  TEXT,                           -- What the customer requested
    staff_notes     TEXT,                           -- Internal notes

    -- Cancellation
    cancelled_at    TIMESTAMPTZ,
    cancellation_reason TEXT,

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CHECK (end_time > start_time)
);
COMMENT ON TABLE bookings IS 'Appointments, reservations, and tour bookings. Supports group bookings with participant_names array.';

CREATE INDEX idx_bookings_tenant ON bookings(tenant_id);
CREATE INDEX idx_bookings_customer ON bookings(customer_id);
CREATE INDEX idx_bookings_service ON bookings(service_id);
CREATE INDEX idx_bookings_branch ON bookings(branch_id);
CREATE INDEX idx_bookings_staff ON bookings(staff_id);
CREATE INDEX idx_bookings_status ON bookings(tenant_id, status);
CREATE INDEX idx_bookings_time ON bookings(start_time, end_time);
CREATE INDEX idx_bookings_created ON bookings(created_at);


-- Available time slots per service/branch (for displaying availability)
CREATE TABLE booking_slots (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    service_id      UUID NOT NULL REFERENCES services(id) ON DELETE CASCADE,
    branch_id       UUID REFERENCES branches(id) ON DELETE CASCADE,
    staff_id        UUID REFERENCES users(id) ON DELETE SET NULL,

    slot_date       DATE NOT NULL,
    start_time      TIME NOT NULL,
    end_time        TIME NOT NULL,
    is_available    BOOLEAN NOT NULL DEFAULT TRUE,
    is_blocked      BOOLEAN NOT NULL DEFAULT FALSE, -- Manually blocked by staff
    capacity        INTEGER NOT NULL DEFAULT 1,     -- Slots remaining
    booking_id      UUID REFERENCES bookings(id) ON DELETE SET NULL,  -- Filled by

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE booking_slots IS 'Generated availability slots for booking calendar. Can be pre-generated or created on-demand.';

CREATE INDEX idx_booking_slots_tenant ON booking_slots(tenant_id);
CREATE INDEX idx_booking_slots_service ON booking_slots(service_id);
CREATE INDEX idx_booking_slots_date ON booking_slots(slot_date);
CREATE INDEX idx_booking_slots_available ON booking_slots(tenant_id, is_available, is_blocked);
CREATE INDEX idx_booking_slots_booking ON booking_slots(booking_id);


-- =============================================================================
-- SECTION 8: BRANCH & SPATIAL TABLES
-- =============================================================================

-- Business locations
CREATE TABLE branches (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    name            VARCHAR(255) NOT NULL,           -- e.g., "Nairobi CBD Branch"
    code            VARCHAR(20),                      -- Short code: "NBO", "MSA"

    -- Contact
    phone           VARCHAR(30),
    email           VARCHAR(255),
    manager_id      UUID REFERENCES users(id) ON DELETE SET NULL,

    -- Address
    address_line1   VARCHAR(255) NOT NULL,
    address_line2   VARCHAR(255),
    city            VARCHAR(100) NOT NULL,
    state           VARCHAR(100),                     -- County/State
    postal_code     VARCHAR(20),
    country         VARCHAR(2) NOT NULL DEFAULT 'KE', -- ISO 3166-1 alpha-2

    -- Spatial: exact location using PostGIS
    location        GEOGRAPHY(POINT, 4326) NOT NULL,  -- WGS 84 coordinate

    -- Operating hours
    opening_hours_json  JSONB NOT NULL DEFAULT '{}'::jsonb,  -- {"mon":{"open":"08:00","close":"18:00"}}

    -- Settings
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    is_primary      BOOLEAN NOT NULL DEFAULT FALSE,   -- Main/default branch
    accepts_orders  BOOLEAN NOT NULL DEFAULT TRUE,
    accepts_bookings BOOLEAN NOT NULL DEFAULT TRUE,
    max_delivery_distance_km INTEGER,                 -- NULL = no delivery

    -- WhatsApp Business per branch (optional)
    waba_phone      VARCHAR(30),

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE branches IS 'Business branch/locations with PostGIS geospatial data. Each tenant can have multiple branches.';
COMMENT ON COLUMN branches.location IS 'PostGIS geography POINT in WGS 84 (EPSG:4326). Used for nearest-branch queries and delivery zone checks.';
COMMENT ON COLUMN branches.is_primary IS 'The default branch used when customer location cannot be determined';

CREATE INDEX idx_branches_tenant ON branches(tenant_id);
CREATE INDEX idx_branches_active ON branches(tenant_id, is_active);
CREATE INDEX idx_branches_city ON branches(city);
CREATE INDEX idx_branches_location ON branches USING GIST(location);


-- Delivery zones per branch (polygon areas)
CREATE TABLE delivery_zones (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    branch_id       UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    name            VARCHAR(100) NOT NULL,           -- e.g., "Westlands Zone"
    description     TEXT,

    -- Spatial: delivery area polygon
    area            GEOGRAPHY(POLYGON, 4326) NOT NULL, -- WGS 84 polygon

    -- Delivery rules
    delivery_fee    DECIMAL(10,2) NOT NULL DEFAULT 0,
    min_order_amount DECIMAL(10,2) NOT NULL DEFAULT 0,
    estimated_minutes INTEGER,                       -- Estimated delivery time
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE delivery_zones IS 'Polygon delivery zones per branch. Used to check if a customer location is deliverable.';

CREATE INDEX idx_delivery_zones_tenant ON delivery_zones(tenant_id);
CREATE INDEX idx_delivery_zones_branch ON delivery_zones(branch_id);
CREATE INDEX idx_delivery_zones_area ON delivery_zones USING GIST(area);


-- Branch-level inventory tracking
CREATE TABLE branch_inventory (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    branch_id       UUID NOT NULL REFERENCES branches(id) ON DELETE CASCADE,
    product_id      UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    stock_quantity  INTEGER NOT NULL DEFAULT 0,
    stock_alert_level INTEGER NOT NULL DEFAULT 5,
    last_counted_at TIMESTAMPTZ,                    -- Last physical stock count
    is_available    BOOLEAN NOT NULL DEFAULT TRUE,  -- Is this product sold at this branch?
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(branch_id, product_id)
);
COMMENT ON TABLE branch_inventory IS 'Per-branch stock levels for products that vary by location.';

CREATE INDEX idx_branch_inventory_branch ON branch_inventory(branch_id);
CREATE INDEX idx_branch_inventory_product ON branch_inventory(product_id);
CREATE INDEX idx_branch_inventory_tenant ON branch_inventory(tenant_id);


-- =============================================================================
-- SECTION 9: CONVERSATION TABLES
-- =============================================================================

-- Chat sessions / conversations
CREATE TABLE conversations (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id           UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id         UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,

    -- Channel info
    channel             conversation_channel NOT NULL,
    channel_identity    VARCHAR(50) NOT NULL,         -- Phone number, IG username, etc.
    channel_thread_id   VARCHAR(100),                 -- Platform-specific thread ID

    -- Status
    status              conversation_status NOT NULL DEFAULT 'active',
    priority            VARCHAR(10) NOT NULL DEFAULT 'normal',  -- "low", "normal", "high", "urgent"

    -- Assignment
    assigned_to         UUID REFERENCES users(id) ON DELETE SET NULL,  -- Human agent
    assigned_at         TIMESTAMPTZ,

    -- AI handling
    ai_mode             VARCHAR(20) NOT NULL DEFAULT 'auto',  -- "auto", "assist", "manual"
    ai_handoff_count    INTEGER NOT NULL DEFAULT 0,            -- Times AI handed off to human
    ai_summary          TEXT,                                   -- Auto-generated conversation summary
    ai_intent           VARCHAR(50),                            -- Detected intent: "order", "booking", "support"
    ai_sentiment        VARCHAR(10),                            -- "positive", "neutral", "negative"

    -- Context
    language_detected   VARCHAR(5),                         -- Auto-detected language
    source_url          VARCHAR(500),                       -- Referring URL if web
    utm_params          JSONB,                              -- Marketing attribution

    -- Timestamps
    first_message_at    TIMESTAMPTZ,
    last_message_at     TIMESTAMPTZ,
    resolved_at         TIMESTAMPTZ,
    archived_at         TIMESTAMPTZ,

    metadata            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE conversations IS 'Chat sessions between customers and the business across all channels. One conversation per customer-channel pair.';
COMMENT ON COLUMN conversations.ai_mode IS 'auto=AI handles all messages; assist=AI suggests replies; manual=human-only';

CREATE INDEX idx_conversations_tenant ON conversations(tenant_id);
CREATE INDEX idx_conversations_customer ON conversations(customer_id);
CREATE INDEX idx_conversations_channel ON conversations(tenant_id, channel);
CREATE INDEX idx_conversations_status ON conversations(tenant_id, status);
CREATE INDEX idx_conversations_assigned ON conversations(assigned_to);
CREATE INDEX idx_conversations_last_msg ON conversations(last_message_at);
CREATE INDEX idx_conversations_created ON conversations(created_at);


-- Individual messages
CREATE TABLE messages (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id           UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    conversation_id     UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,

    -- Sender info
    direction           message_direction NOT NULL,
    sender_type         message_sender_type NOT NULL,
    sender_id           UUID,                           -- user_id if human, NULL for customer/AI

    -- Content
    content             TEXT NOT NULL,                  -- Message text (may be JSON for rich content)
    content_type        VARCHAR(20) NOT NULL DEFAULT 'text',  -- "text", "image", "video", "audio", "location", "template", "interactive", "file"
    media_url           VARCHAR(500),                   -- URL to media file
    media_caption       TEXT,
    media_mime_type     VARCHAR(50),

    -- For interactive messages
    quick_reply_payload  JSONB,                        -- Selected button/quick reply
    interactive_payload  JSONB,                        -- Full interactive response
    location_payload     JSONB,                        -- {lat, lon, address}

    -- AI processing
    ai_decision         VARCHAR(50),                    -- e.g., "take_order", "book_appointment", "handoff"
    ai_confidence       DECIMAL(3,2),                   -- 0.00 - 1.00
    ai_model_used       VARCHAR(50),                    -- e.g., "gpt-4o-2024-08-06"
    ai_tokens_in        INTEGER,                        -- Input tokens
    ai_tokens_out       INTEGER,                        -- Output tokens
    ai_latency_ms       INTEGER,                        -- Response time
    ai_context_ids      UUID[],                         -- References to products/services used as context

    -- Timestamps
    sent_at             TIMESTAMPTZ NOT NULL,           -- When message was sent (from platform)
    received_at         TIMESTAMPTZ NOT NULL DEFAULT NOW(),  -- When we received it
    read_at             TIMESTAMPTZ,                    -- When recipient read it
    edited_at           TIMESTAMPTZ,

    -- External IDs
    platform_message_id VARCHAR(100),                   -- WhatsApp message ID, etc.
    reply_to_message_id UUID REFERENCES messages(id) ON DELETE SET NULL,

    metadata            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE messages IS 'Individual messages within conversations. Tracks AI processing details for analytics.';
COMMENT ON COLUMN messages.ai_decision IS 'Action the AI decided to take based on this message';

CREATE INDEX idx_messages_conversation ON messages(conversation_id);
CREATE INDEX idx_messages_tenant ON messages(tenant_id);
CREATE INDEX idx_messages_sender ON messages(sender_id);
CREATE INDEX idx_messages_direction ON messages(conversation_id, direction);
CREATE INDEX idx_messages_sent ON messages(sent_at);
CREATE INDEX idx_messages_platform ON messages(platform_message_id);


-- Human escalation / handoff records
CREATE TABLE conversation_handoffs (
    id                  UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id           UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    conversation_id     UUID NOT NULL REFERENCES conversations(id) ON DELETE CASCADE,
    message_id          UUID REFERENCES messages(id) ON DELETE SET NULL,  -- Triggering message

    -- Handoff details
    reason              VARCHAR(50) NOT NULL,          -- "ai_low_confidence", "customer_request", "escalation_keyword", "order_dispute"
    ai_confidence_at_handoff DECIMAL(3,2),
    requested_by        VARCHAR(20) NOT NULL DEFAULT 'system',  -- "customer", "ai", "system", "staff"

    -- Assignment
    assigned_to         UUID REFERENCES users(id) ON DELETE SET NULL,
    assigned_at         TIMESTAMPTZ,
    accepted_at         TIMESTAMPTZ,                    -- When staff accepted
    resolved_at         TIMESTAMPTZ,                    -- When handoff resolved
    resolution_notes    TEXT,

    -- SLA tracking
    first_response_sla_seconds INTEGER,                -- SLA target
    first_response_actual_seconds INTEGER,              -- Actual time to first human response

    metadata            JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at          TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE conversation_handoffs IS 'Records of AI-to-human handoffs for SLA tracking and quality improvement.';

CREATE INDEX idx_handoffs_conversation ON conversation_handoffs(conversation_id);
CREATE INDEX idx_handoffs_assigned ON conversation_handoffs(assigned_to);
CREATE INDEX idx_handoffs_created ON conversation_handoffs(created_at);


-- =============================================================================
-- SECTION 10: AI TABLES
-- =============================================================================

-- Token usage per tenant (for billing and rate limiting)
CREATE TABLE ai_usage_logs (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    conversation_id UUID REFERENCES conversations(id) ON DELETE SET NULL,
    message_id      UUID REFERENCES messages(id) ON DELETE SET NULL,

    -- Model details
    model           VARCHAR(50) NOT NULL,           -- e.g., "gpt-4o", "gpt-4o-mini"
    provider        VARCHAR(20) NOT NULL DEFAULT 'openai',  -- "openai", "anthropic", etc.

    -- Token counts
    tokens_input    INTEGER NOT NULL DEFAULT 0,     -- Including system prompt + context
    tokens_output   INTEGER NOT NULL DEFAULT 0,
    tokens_total    INTEGER GENERATED ALWAYS AS (tokens_input + tokens_output) STORED,

    -- Cost tracking
    cost_usd        DECIMAL(10,6) NOT NULL DEFAULT 0,
    estimated_local_currency DECIMAL(12,2),         -- Converted to tenant currency

    -- Performance
    latency_ms      INTEGER,                        -- Total API latency
    prompt_version_id UUID,                         -- Which prompt version was used

    -- Context
    context_type    VARCHAR(30),                    -- "rag", "conversation", "booking", "order"
    context_items_count INTEGER,                    -- How many RAG items were included
    retrieval_quality DECIMAL(3,2),                 -- RAG retrieval relevance score

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE ai_usage_logs IS 'Granular AI usage tracking per request for billing, rate limiting, and cost optimization.';

CREATE INDEX idx_ai_usage_tenant ON ai_usage_logs(tenant_id);
CREATE INDEX idx_ai_usage_conversation ON ai_usage_logs(conversation_id);
CREATE INDEX idx_ai_usage_model ON ai_usage_logs(model);
CREATE INDEX idx_ai_usage_created ON ai_usage_logs(created_at);


-- Prompt versioning for A/B testing
CREATE TABLE ai_prompt_versions (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    name            VARCHAR(100) NOT NULL,           -- e.g., "order_taking_v2"
    purpose         VARCHAR(50) NOT NULL,            -- "order", "booking", "support", "general"
    version         INTEGER NOT NULL DEFAULT 1,

    -- Prompt content
    system_prompt   TEXT NOT NULL,                  -- System prompt sent to LLM
    few_shot_examples JSONB,                        -- Example conversations
    temperature     DECIMAL(3,2) NOT NULL DEFAULT 0.7,
    max_tokens      INTEGER NOT NULL DEFAULT 500,
    model           VARCHAR(50) NOT NULL DEFAULT 'gpt-4o-mini',

    -- A/B testing
    is_active       BOOLEAN NOT NULL DEFAULT FALSE,
    traffic_percent INTEGER NOT NULL DEFAULT 0 CHECK (traffic_percent BETWEEN 0 AND 100),

    -- Performance metrics (updated periodically)
    usage_count     BIGINT NOT NULL DEFAULT 0,
    avg_tokens_per_request INTEGER,
    avg_confidence  DECIMAL(3,2),
    handoff_rate    DECIMAL(5,2),                   -- % of conversations that handoff

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, name, version)
);
COMMENT ON TABLE ai_prompt_versions IS 'Versioned prompts for A/B testing different AI behaviors per tenant.';

CREATE INDEX idx_ai_prompts_tenant ON ai_prompt_versions(tenant_id);
CREATE INDEX idx_ai_prompts_purpose ON ai_prompt_versions(tenant_id, purpose);
CREATE INDEX idx_ai_prompts_active ON ai_prompt_versions(tenant_id, is_active);


-- AI memory: customer preference storage
CREATE TABLE ai_memories (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    customer_id     UUID NOT NULL REFERENCES customers(id) ON DELETE CASCADE,

    -- Memory content
    memory_type     VARCHAR(30) NOT NULL,           -- "preference", "fact", "event", "intent"
    key             VARCHAR(100) NOT NULL,           -- e.g., "preferred_flavor", "allergy", "occasion"
    value           TEXT NOT NULL,                   -- e.g., "chocolate", "peanuts", "birthday"
    value_embedding VECTOR(1536),                   -- Semantic embedding for similarity

    -- Confidence and expiry
    confidence      DECIMAL(3,2) NOT NULL DEFAULT 0.9,
    expires_at      TIMESTAMPTZ,                    -- Some memories expire (e.g., temporary preferences)
    source_message_id UUID REFERENCES messages(id) ON DELETE SET NULL,

    -- AI context
    context_json    JSONB NOT NULL DEFAULT '{}'::jsonb,  -- Additional structured context

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    UNIQUE(tenant_id, customer_id, key)
);
COMMENT ON TABLE ai_memories IS 'AI-learned facts and preferences about customers. Used to personalize responses and recommendations.';

CREATE INDEX idx_ai_memories_tenant ON ai_memories(tenant_id);
CREATE INDEX idx_ai_memories_customer ON ai_memories(customer_id);
CREATE INDEX idx_ai_memories_type ON ai_memories(memory_type);
CREATE INDEX idx_ai_memories_embedding ON ai_memories USING hnsw (value_embedding vector_cosine_ops);


-- =============================================================================
-- SECTION 11: WORKFLOW TABLES
-- =============================================================================

-- State machine definitions for order workflow
CREATE TABLE workflow_states (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    entity_type     VARCHAR(20) NOT NULL,           -- "order", "booking"
    current_status  VARCHAR(30) NOT NULL,
    next_status     VARCHAR(30) NOT NULL,
    allowed_roles   user_role[] NOT NULL DEFAULT '{staff}',  -- Who can trigger this transition
    requires_payment BOOLEAN NOT NULL DEFAULT FALSE,
    notification_template TEXT,                     -- Message template to send
    auto_transition_delay INTEGER,                  -- Auto-advance after N minutes (NULL = manual)
    is_active       BOOLEAN NOT NULL DEFAULT TRUE,
    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE(tenant_id, entity_type, current_status, next_status)
);
COMMENT ON TABLE workflow_states IS 'Defines valid state transitions for orders and bookings. Enables customizable workflows per tenant.';

CREATE INDEX idx_workflow_tenant ON workflow_states(tenant_id);
CREATE INDEX idx_workflow_entity ON workflow_states(tenant_id, entity_type);


-- Scheduled background tasks
CREATE TABLE scheduled_tasks (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    task_type       task_type NOT NULL,

    -- Target
    entity_type     VARCHAR(30) NOT NULL,           -- "conversation", "order", "booking", "cart"
    entity_id       UUID NOT NULL,

    -- Scheduling
    scheduled_at    TIMESTAMPTZ NOT NULL,           -- When to execute
    executed_at     TIMESTAMPTZ,                    -- When actually executed
    status          task_status NOT NULL DEFAULT 'pending',
    retry_count     INTEGER NOT NULL DEFAULT 0,
    max_retries     INTEGER NOT NULL DEFAULT 3,

    -- Payload
    payload_json    JSONB NOT NULL DEFAULT '{}'::jsonb,  -- Task-specific data
    result_json     JSONB,                          -- Execution result
    error_message   TEXT,

    -- For recurring tasks
    recurrence_rule TEXT,                           -- iCal RRULE format
    parent_task_id  UUID REFERENCES scheduled_tasks(id) ON DELETE SET NULL,

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE scheduled_tasks IS 'Delayed/scheduled tasks: reminders, follow-ups, abandoned cart recovery, etc.';

CREATE INDEX idx_tasks_tenant ON scheduled_tasks(tenant_id);
CREATE INDEX idx_tasks_status ON scheduled_tasks(status);
CREATE INDEX idx_tasks_scheduled ON scheduled_tasks(scheduled_at);
CREATE INDEX idx_tasks_type ON scheduled_tasks(tenant_id, task_type);
CREATE INDEX idx_tasks_entity ON scheduled_tasks(entity_type, entity_id);


-- =============================================================================
-- SECTION 12: NOTIFICATION TABLES
-- =============================================================================

-- Notifications (in-app and external)
CREATE TABLE notifications (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    tenant_id       UUID NOT NULL REFERENCES tenants(id) ON DELETE CASCADE,
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,  -- Recipient

    notification_type   notification_type NOT NULL,
    channel             notification_channel NOT NULL DEFAULT 'in_app',

    -- Content
    title           VARCHAR(255) NOT NULL,
    body            TEXT NOT NULL,
    action_url      VARCHAR(500),                   -- Deep link
    action_label    VARCHAR(50),                    -- "View Order", "Respond"

    -- Target entity (what is this notification about?)
    entity_type     VARCHAR(30),                    -- "order", "booking", "conversation"
    entity_id       UUID,

    -- Status
    is_read         BOOLEAN NOT NULL DEFAULT FALSE,
    read_at         TIMESTAMPTZ,
    is_sent         BOOLEAN NOT NULL DEFAULT FALSE,
    sent_at         TIMESTAMPTZ,
    delivery_status VARCHAR(20) NOT NULL DEFAULT 'pending',  -- "pending", "sent", "delivered", "failed"

    -- External delivery tracking
    external_id     VARCHAR(100),                   -- Firebase/OneSignal/etc message ID

    metadata        JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
COMMENT ON TABLE notifications IS 'Notifications to staff users. Can be in-app, push, email, SMS, or WhatsApp.';

CREATE INDEX idx_notifications_user ON notifications(user_id);
CREATE INDEX idx_notifications_tenant ON notifications(tenant_id);
CREATE INDEX idx_notifications_unread ON notifications(user_id, is_read) WHERE is_read = FALSE;
CREATE INDEX idx_notifications_type ON notifications(tenant_id, notification_type);
CREATE INDEX idx_notifications_created ON notifications(created_at);


-- =============================================================================
-- SECTION 13: DEFERRED FOREIGN KEY CONSTRAINTS
-- =============================================================================
-- These FKs reference tables that are defined after the referencing table.
-- Added here to satisfy dependency order.

-- orders.branch_id -> branches.id (branches defined after orders)
ALTER TABLE orders
    ADD CONSTRAINT fk_orders_branch
    FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE SET NULL;

-- bookings.branch_id -> branches.id
ALTER TABLE bookings
    ADD CONSTRAINT fk_bookings_branch
    FOREIGN KEY (branch_id) REFERENCES branches(id) ON DELETE SET NULL;

-- bookings.staff_id -> users.id
ALTER TABLE bookings
    ADD CONSTRAINT fk_bookings_staff
    FOREIGN KEY (staff_id) REFERENCES users(id) ON DELETE SET NULL;

-- branch_inventory.product_id -> products.id (products defined after product_categories but OK)
-- This FK is already inline in the table definition, no change needed.

-- conversation_handoffs: ensure tenant_id FK exists on all tables
-- (all other FKs are inline and correct)
