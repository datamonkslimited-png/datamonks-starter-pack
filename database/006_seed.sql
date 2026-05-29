-- =============================================================================
-- DataMonks AI Business Assistant Platform — Seed Data
-- =============================================================================
-- File: 006_seed.sql
-- Description: Initial seed data for the platform.
--   - Subscription plans (Starter, Growth, Business, Enterprise)
--   - Demo tenant ("Taste of Africa Bakery")
--   - Demo user (owner)
--   - Sample branches with real Kenyan coordinates
--   - Product categories
--   - Sample products (with placeholder embeddings)
--   - Sample services
--   - Sample customers
-- =============================================================================
-- RUN ORDER: Execute AFTER all schema, RLS, functions, and spatial setup.
-- =============================================================================

-- =============================================================================
-- SECTION 1: TENANT PLANS
-- =============================================================================

INSERT INTO tenant_plans (
    id, name, slug, description,
    monthly_price, annual_price,
    max_users, max_branches, max_products, max_conversations_per_month, max_ai_tokens_per_month,
    ai_model_tier,
    includes_postgis, includes_advanced_ai, includes_booking_engine, includes_analytics, includes_api_access, includes_mpesa,
    created_at, updated_at
) VALUES
(
    '00000000-0000-0000-0000-000000000001',
    'Starter', 'starter',
    'Perfect for small businesses just getting started with AI. Includes basic AI assistant for up to 100 conversations per month.',
    29.00, 290.00,
    2, 1, 50, 100, 50000,
    'basic',        -- gpt-4o-mini
    FALSE, FALSE, TRUE, FALSE, FALSE, FALSE,
    NOW(), NOW()
),
(
    '00000000-0000-0000-0000-000000000002',
    'Growth', 'growth',
    'For growing businesses with multiple channels. Advanced AI, booking engine, and M-Pesa integration included.',
    79.00, 790.00,
    5, 3, 500, 1000, 200000,
    'advanced',     -- gpt-4o
    TRUE, TRUE, TRUE, TRUE, FALSE, TRUE,
    NOW(), NOW()
),
(
    '00000000-0000-0000-0000-000000000003',
    'Business', 'business',
    'Full-featured platform for established businesses. Priority AI, analytics dashboard, and API access.',
    199.00, 1990.00,
    15, 10, 5000, 5000, 1000000,
    'premium',      -- gpt-4 + vision
    TRUE, TRUE, TRUE, TRUE, TRUE, TRUE,
    NOW(), NOW()
),
(
    '00000000-0000-0000-0000-000000000004',
    'Enterprise', 'enterprise',
    'Custom solution for large chains and franchises. Dedicated support, custom AI models, unlimited usage.',
    499.00, 4990.00,
    100, 50, 50000, 50000, 10000000,
    'premium',
    TRUE, TRUE, TRUE, TRUE, TRUE, TRUE,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 2: DEMO TENANT
-- =============================================================================

INSERT INTO tenants (
    id, name, slug, description, industry,
    email, phone, website,
    timezone, currency, language,
    plan_id, plan_slug, subscription_status,
    trial_ends_at, subscription_renewal_date,

    -- AI Configuration
    ai_enabled, ai_auto_reply, ai_personality, ai_temperature, ai_max_tokens,
    ai_welcome_message, ai_fallback_message,

    -- M-Pesa
    mpesa_enabled, mpesa_environment,

    -- Feature flags
    feature_flags,

    created_at, updated_at
) VALUES (
    '11111111-1111-1111-1111-111111111111',
    'Taste of Africa Bakery',
    'tasteofafrica',
    'A beloved bakery chain specializing in traditional African pastries, custom cakes, and freshly baked bread across Kenya.',
    'food',
    'hello@tasteofafrica.co.ke', '+254712345678', 'https://tasteofafrica.co.ke',
    'Africa/Nairobi', 'KES', 'en',
    '00000000-0000-0000-0000-000000000002', 'growth', 'active',  -- Growth plan
    NULL, '2025-12-31 23:59:59+03',

    TRUE, TRUE, 'friendly', 0.75, 800,
    'Jambo! Welcome to Taste of Africa Bakery. I''m your AI assistant and I''d love to help you order our delicious pastries or book a custom cake consultation. What can I get for you today?',
    'Let me connect you with one of our team members who can help you further. Please hold on for a moment.',

    TRUE, 'production',

    '{"loyalty_program": true, "birthday_discounts": true, "custom_cakes": true, "catering": true}'::jsonb,

    NOW(), NOW()
);


-- =============================================================================
-- SECTION 3: DEMO USER (OWNER)
-- =============================================================================

INSERT INTO users (
    id, tenant_id, email, password_hash, first_name, last_name,
    phone, role, is_active, email_verified_at, preferences,
    created_at, updated_at
) VALUES (
    '22222222-2222-2222-2222-222222222222',
    '11111111-1111-1111-1111-111111111111',
    'wanjiku@tasteofafrica.co.ke',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6',  -- bcrypt hash of 'DemoPass123!'
    'Wanjiku',
    'Mwangi',
    '+254712345678',
    'owner',
    TRUE,
    NOW(),
    '{"theme": "light", "notifications": {"order_alert": true, "booking_alert": true, "daily_summary": true}}'::jsonb,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 4: SAMPLE BRANCHES (Kenyan locations)
-- =============================================================================

INSERT INTO branches (
    id, tenant_id, name, code,
    phone, email, manager_id,
    address_line1, city, state, postal_code, country,
    location,  -- PostGIS POINT(longitude, latitude) WGS 84
    opening_hours_json,
    is_active, is_primary, accepts_orders, accepts_bookings,
    max_delivery_distance_km,
    waba_phone,
    created_at, updated_at
) VALUES
(
    '33333333-3333-3333-3333-333333333331',
    '11111111-1111-1111-1111-111111111111',
    'Nairobi CBD Branch', 'NBO-CBD',
    '+254720000001', 'cbd@tasteofafrica.co.ke', NULL,
    'Kimathi Street, Sarova Stanley Arcade, Shop 12',
    'Nairobi', 'Nairobi County', '00100', 'KE',
    ST_SetSRID(ST_MakePoint(36.8219, -1.2921), 4326)::GEOGRAPHY(POINT, 4326),
    '{"mon":{"open":"07:00","close":"20:00"},"tue":{"open":"07:00","close":"20:00"},"wed":{"open":"07:00","close":"20:00"},"thu":{"open":"07:00","close":"20:00"},"fri":{"open":"07:00","close":"20:00"},"sat":{"open":"08:00","close":"21:00"},"sun":{"open":"09:00","close":"18:00"}}'::jsonb,
    TRUE, TRUE, TRUE, TRUE,
    15,  -- 15km delivery radius
    '+254720000001',
    NOW(), NOW()
),
(
    '33333333-3333-3333-3333-333333333332',
    '11111111-1111-1111-1111-111111111111',
    'Westlands Branch', 'NBO-WST',
    '+254720000002', 'westlands@tasteofafrica.co.ke', NULL,
    'Sarit Centre, Food Court Level, Stall 8',
    'Nairobi', 'Nairobi County', '00800', 'KE',
    ST_SetSRID(ST_MakePoint(36.8111, -1.2682), 4326)::GEOGRAPHY(POINT, 4326),
    '{"mon":{"open":"08:00","close":"21:00"},"tue":{"open":"08:00","close":"21:00"},"wed":{"open":"08:00","close":"21:00"},"thu":{"open":"08:00","close":"21:00"},"fri":{"open":"08:00","close":"21:00"},"sat":{"open":"09:00","close":"21:00"},"sun":{"open":"10:00","close":"19:00"}}'::jsonb,
    TRUE, FALSE, TRUE, TRUE,
    10,  -- 10km delivery radius
    NULL,
    NOW(), NOW()
),
(
    '33333333-3333-3333-3333-333333333333',
    '11111111-1111-1111-1111-111111111111',
    'Mombasa Old Town Branch', 'MSA-OLD',
    '+254720000003', 'mombasa@tasteofafrica.co.ke', NULL,
    'Nyerere Avenue, Bondeni Complex, Ground Floor',
    'Mombasa', 'Mombasa County', '80100', 'KE',
    ST_SetSRID(ST_MakePoint(39.6682, -4.0435), 4326)::GEOGRAPHY(POINT, 4326),
    '{"mon":{"open":"07:30","close":"20:00"},"tue":{"open":"07:30","close":"20:00"},"wed":{"open":"07:30","close":"20:00"},"thu":{"open":"07:30","close":"20:00"},"fri":{"open":"07:30","close":"20:00"},"sat":{"open":"08:00","close":"20:00"},"sun":{"open":"09:00","close":"18:00"}}'::jsonb,
    TRUE, FALSE, TRUE, FALSE,  -- No bookings at Mombasa
    12,
    NULL,
    NOW(), NOW()
),
(
    '33333333-3333-3333-3333-333333333334',
    '11111111-1111-1111-1111-111111111111',
    'Kisumu Mega City Branch', 'KSM-MGC',
    '+254720000004', 'kisumu@tasteofafrica.co.ke', NULL,
    'Oginga Odinga Street, Mega City Mall, Shop 24',
    'Kisumu', 'Kisumu County', '40100', 'KE',
    ST_SetSRID(ST_MakePoint(34.7617, -0.0917), 4326)::GEOGRAPHY(POINT, 4326),
    '{"mon":{"open":"08:00","close":"20:00"},"tue":{"open":"08:00","close":"20:00"},"wed":{"open":"08:00","close":"20:00"},"thu":{"open":"08:00","close":"20:00"},"fri":{"open":"08:00","close":"20:00"},"sat":{"open":"08:30","close":"20:30"},"sun":{"open":"10:00","close":"17:00"}}'::jsonb,
    TRUE, FALSE, TRUE, TRUE,
    8,
    NULL,
    NOW(), NOW()
),
(
    '33333333-3333-3333-3333-333333333335',
    '11111111-1111-1111-1111-111111111111',
    'Nakuru Branch', 'NKU-CBD',
    '+254720000005', 'nakuru@tasteofafrica.co.ke', NULL,
    'Kenyatta Avenue, Westside Mall, Shop 15',
    'Nakuru', 'Nakuru County', '20100', 'KE',
    ST_SetSRID(ST_MakePoint(36.0667, -0.3031), 4326)::GEOGRAPHY(POINT, 4326),
    '{"mon":{"open":"07:00","close":"19:00"},"tue":{"open":"07:00","close":"19:00"},"wed":{"open":"07:00","close":"19:00"},"thu":{"open":"07:00","close":"19:00"},"fri":{"open":"07:00","close":"19:00"},"sat":{"open":"08:00","close":"20:00"},"sun":{"open":"09:00","close":"17:00"}}'::jsonb,
    TRUE, FALSE, TRUE, FALSE,
    10,
    NULL,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 5: PRODUCT CATEGORIES
-- =============================================================================

INSERT INTO product_categories (
    id, tenant_id, parent_id, name, slug, description, sort_order, is_active
) VALUES
-- Top-level categories
('44444444-4444-4444-4444-444444444441',
 '11111111-1111-1111-1111-111111111111', NULL,
 'Breads', 'breads', 'Freshly baked traditional and modern breads', 1, TRUE),

('44444444-4444-4444-4444-444444444442',
 '11111111-1111-1111-1111-111111111111', NULL,
 'Cakes', 'cakes', 'Custom and ready-made cakes for all occasions', 2, TRUE),

('44444444-4444-4444-4444-444444444443',
 '11111111-1111-1111-1111-111111111111', NULL,
 'Pastries', 'pastries', 'Sweet and savory pastries', 3, TRUE),

('44444444-4444-4444-4444-444444444444',
 '11111111-1111-1111-1111-111111111111', NULL,
 'Beverages', 'beverages', 'Hot and cold drinks', 4, TRUE),

('44444444-4444-4444-4444-444444444445',
 '11111111-1111-1111-1111-111111111111', NULL,
 'Snacks', 'snacks', 'Light bites and treats', 5, TRUE),

-- Sub-categories (Cakes)
('44444444-4444-4444-4444-444444444451',
 '11111111-1111-1111-1111-111111111111',
 '44444444-4444-4444-4444-444444444442',
 'Birthday Cakes', 'birthday-cakes', 'Custom birthday cakes', 1, TRUE),

('44444444-4444-4444-4444-444444444452',
 '11111111-1111-1111-1111-111111111111',
 '44444444-4444-4444-4444-444444444442',
 'Wedding Cakes', 'wedding-cakes', 'Elegant wedding cakes', 2, TRUE),

('44444444-4444-4444-4444-444444444453',
 '11111111-1111-1111-1111-111111111111',
 '44444444-4444-4444-4444-444444444442',
 'Cupcakes', 'cupcakes', 'Individual cupcakes in various flavors', 3, TRUE),

-- Sub-categories (Breads)
('44444444-4444-4444-4444-444444444461',
 '11111111-1111-1111-1111-111111111111',
 '44444444-4444-4444-4444-444444444441',
 'Traditional Breads', 'traditional-breads', 'Chapati, mandazi, and more', 1, TRUE),

('44444444-4444-4444-4444-444444444462',
 '11111111-1111-1111-1111-111111111111',
 '44444444-4444-4444-4444-444444444441',
 'Artisan Breads', 'artisan-breads', 'Sourdough, focaccia, and specialty loaves', 2, TRUE);


-- =============================================================================
-- SECTION 6: SAMPLE PRODUCTS
-- =============================================================================

INSERT INTO products (
    id, tenant_id, category_id, name, slug, description,
    description_embedding,  -- Placeholder embedding (768 dims for demo - use 1536 in production)
    short_description, sku, price, compare_at_price,
    stock_quantity, stock_alert_level, track_inventory,
    weight_grams, is_active, is_featured, is_available_for_ai,
    tags, attributes, created_at, updated_at
) VALUES
-- Breads
(
    '55555555-5555-5555-5555-555555555551',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444461',
    'Fresh Chapati (Pack of 5)', 'fresh-chapati-5pack',
    'Soft, layered chapati made fresh daily using whole wheat flour and a touch of oil. Perfect accompaniment for stews and curries. Our chapati is cooked on a traditional flat griddle for that authentic taste.',
    NULL,  -- Embedding would be set by AI pipeline
    'Soft fresh chapati, 5 pieces per pack',
    'CHP-001', 120.00, 150.00,
    50, 10, TRUE,
    250, TRUE, TRUE, TRUE,
    ARRAY['halal', 'fresh', 'traditional'],
    '{"dietary": "vegetarian", "allergens": ["gluten"]}'::jsonb,
    NOW(), NOW()
),
(
    '55555555-5555-5555-5555-555555555552',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444461',
    'Mandazi (Pack of 10)', 'mandazi-10pack',
    'Sweet, fluffy East African doughnuts lightly spiced with cardamom and coconut milk. Deep-fried to golden perfection. A perfect snack for breakfast or tea time.',
    NULL,
    'Sweet cardamom-spiced doughnuts, 10 pieces',
    'MAN-001', 200.00, 250.00,
    30, 8, TRUE,
    400, TRUE, TRUE, TRUE,
    ARRAY['halal', 'popular', 'sweet'],
    '{"dietary": "vegetarian", "allergens": ["gluten", "dairy"]}'::jsonb,
    NOW(), NOW()
),
(
    '55555555-5555-5555-5555-555555555553',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444462',
    'Sourdough Country Loaf', 'sourdough-country-loaf',
    'Artisan sourdough bread with a crispy crust and soft, tangy interior. Fermented for 24 hours using our house starter culture. Made with unbleached wheat flour and sea salt.',
    NULL,
    '24-hour fermented artisan sourdough',
    'ART-001', 350.00, 450.00,
    20, 5, TRUE,
    500, TRUE, TRUE, TRUE,
    ARRAY['artisan', 'healthy', 'vegan'],
    '{"dietary": "vegan", "shelf_life_days": 3}'::jsonb,
    NOW(), NOW()
),

-- Cakes
(
    '55555555-5555-5555-5555-555555555554',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444451',
    'Black Forest Birthday Cake', 'black-forest-birthday',
    'Rich chocolate sponge layers with whipped cream, cherries, and dark chocolate shavings. Our bestselling birthday cake! Serves 12-15 people. Can be customized with a message.',
    NULL,
    'Chocolate, cream and cherry birthday cake, serves 12-15',
    'CKE-BF-001', 2800.00, 3500.00,
    5, 2, TRUE,
    1500, TRUE, TRUE, TRUE,
    ARRAY['bestseller', 'customizable', 'birthday'],
    '{"serves": "12-15", "layers": 3, "custom_message": true}'::jsonb,
    NOW(), NOW()
),
(
    '55555555-5555-5555-5555-555555555555',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444451',
    'Red Velvet Celebration Cake', 'red-velvet-celebration',
    'Moist red velvet cake with cream cheese frosting and edible rose decorations. Perfect for anniversaries and special celebrations. Serves 10-12 people.',
    NULL,
    'Red velvet with cream cheese frosting, serves 10-12',
    'CKE-RV-001', 2500.00, 3000.00,
    3, 1, TRUE,
    1200, TRUE, TRUE, TRUE,
    ARRAY['elegant', 'celebration', 'customizable'],
    '{"serves": "10-12", "layers": 2, "custom_message": true}'::jsonb,
    NOW(), NOW()
),
(
    '55555555-5555-5555-5555-555555555556',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444453',
    'Assorted Cupcakes (Box of 6)', 'assorted-cupcakes-6',
    'A delightful box of 6 cupcakes in assorted flavors: vanilla, chocolate, red velvet, lemon, caramel, and strawberry. Topped with buttercream frosting and decorative sprinkles.',
    NULL,
    '6 mixed flavor cupcakes with buttercream frosting',
    'CUP-AST-001', 900.00, 1200.00,
    15, 5, TRUE,
    600, TRUE, TRUE, TRUE,
    ARRAY['gift', 'assorted', 'popular'],
    '{"flavors": ["vanilla", "chocolate", "red velvet", "lemon", "caramel", "strawberry"]}'::jsonb,
    NOW(), NOW()
),

-- Pastries
(
    '55555555-5555-5555-5555-555555555557',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444443',
    'Meat Pie', 'meat-pie',
    'Flaky pastry filled with seasoned ground beef, onions, and spices. A savory favorite baked fresh every morning.',
    NULL,
    'Flaky pastry with seasoned beef filling',
    'PAS-MP-001', 180.00, 220.00,
    40, 10, TRUE,
    150, TRUE, TRUE, TRUE,
    ARRAY['halal', 'savory', 'breakfast'],
    '{"dietary": "non-vegetarian", "spice_level": "mild"}'::jsonb,
    NOW(), NOW()
),
(
    '55555555-5555-5555-5555-555555555558',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444443',
    'Cinnamon Danish', 'cinnamon-danish',
    'Buttery laminated pastry with cinnamon-sugar swirl and vanilla glaze. Perfect with your morning coffee.',
    NULL,
    'Buttery cinnamon swirl pastry with vanilla glaze',
    'PAS-CD-001', 220.00, 280.00,
    25, 8, TRUE,
    120, TRUE, TRUE, TRUE,
    ARRAY['sweet', 'breakfast', 'vegetarian'],
    '{"dietary": "vegetarian", "allergens": ["gluten", "dairy"]}'::jsonb,
    NOW(), NOW()
),

-- Beverages
(
    '55555555-5555-5555-5555-555555555559',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444444',
    'Kenyan AA Coffee (250g)', 'kenyan-aa-coffee-250g',
    'Premium single-origin Arabica coffee from the highlands of Nyeri. Medium roast with notes of blackcurrant, citrus, and chocolate. Whole beans, freshly roasted.',
    NULL,
    'Premium Kenyan AA coffee beans, 250g',
    'BEV-COF-001', 850.00, 1000.00,
    20, 5, TRUE,
    250, TRUE, TRUE, TRUE,
    ARRAY['premium', 'local', 'gift'],
    '{"origin": "Nyeri", "roast": "medium", "grind": "whole bean"}'::jsonb,
    NOW(), NOW()
),

-- Snacks
(
    '55555555-5555-5555-5555-55555555555a',
    '11111111-1111-1111-1111-111111111111',
    '44444444-4444-4444-4444-444444444445',
    'Groundnut Brittle (200g)', 'groundnut-brittle-200g',
    'Crunchy caramelized peanut brittle made with roasted Kenyan groundnuts. A sweet, nostalgic treat. Perfect for gifting or snacking.',
    NULL,
    'Caramel peanut brittle, 200g pack',
    'SNK-GB-001', 250.00, 300.00,
    30, 8, TRUE,
    200, TRUE, FALSE, TRUE,
    ARRAY['sweet', 'traditional', 'snack'],
    '{"dietary": "vegan", "allergens": ["peanuts"]}'::jsonb,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 7: SAMPLE SERVICES
-- =============================================================================

INSERT INTO services (
    id, tenant_id, name, slug, description,
    duration_minutes, price, currency,
    deposit_required, color,
    is_active, requires_staff,
    metadata, created_at, updated_at
) VALUES
(
    '66666666-6666-6666-6666-666666666661',
    '11111111-1111-1111-1111-111111111111',
    'Custom Cake Consultation', 'custom-cake-consultation',
    'One-on-one consultation with our head baker to design your custom cake. We discuss flavors, design, size, dietary requirements, and delivery. A 50% deposit is required to confirm the order.',
    30, 0.00, 'KES',
    NULL,  -- Free consultation
    '#FF6B6B',  -- Red
    TRUE, TRUE,
    '{"deposit_percent": 50, "advance_booking_days": 3}'::jsonb,
    NOW(), NOW()
),
(
    '66666666-6666-6666-6666-666666666662',
    '11111111-1111-1111-1111-111111111111',
    'Cake Tasting Session', 'cake-tasting-session',
    'Sample up to 6 cake flavors and frosting options. Perfect for wedding couples or anyone ordering a large celebration cake. Includes a complimentary beverage.',
    45, 1500.00, 'KES',
    500.00,  -- KES 500 deposit
    '#4ECDC4',  -- Teal
    TRUE, TRUE,
    '{"max_participants": 4, "includes": ["6 flavors", "beverage", "consultation"]}'::jsonb,
    NOW(), NOW()
),
(
    '66666666-6666-6666-6666-666666666663',
    '11111111-1111-1111-1111-111111111111',
    'Baking Class - Beginners', 'baking-class-beginners',
    'Learn to bake bread, cakes, and pastries in our hands-on baking class. All ingredients and equipment provided. Take home everything you bake!',
    180, 3500.00, 'KES',
    1000.00,
    '#45B7D1',  -- Blue
    TRUE, TRUE,
    '{"max_participants": 8, "includes": ["ingredients", "equipment", "recipe book", "take-home box"]}'::jsonb,
    NOW(), NOW()
),
(
    '66666666-6666-6666-6666-666666666664',
    '11111111-1111-1111-1111-111111111111',
    'Catering - Small Event (up to 30 people)', 'catering-small-event',
    'Full catering package for small gatherings, office meetings, and family events. Includes assorted pastries, sandwiches, beverages, and a custom cake.',
    60, 25000.00, 'KES',  -- This is the base price, actual depends on menu
    10000.00,
    '#96CEB4',  -- Green
    TRUE, TRUE,
    '{"min_guests": 10, "max_guests": 30, "includes": ["setup", "serving", "cleanup"]}'::jsonb,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 8: SAMPLE CUSTOMERS
-- =============================================================================

INSERT INTO customers (
    id, tenant_id, phone, email, first_name, last_name, display_name,
    location, location_address, preferences_json, notes,
    whatsapp_id, instagram_id, messenger_id,
    last_contact_at, total_orders, total_spent,
    created_at, updated_at
) VALUES
(
    '77777777-7777-7777-7777-777777777771',
    '11111111-1111-1111-1111-111111111111',
    '+254712345001', 'james.k@email.co.ke', 'James', 'Kamau', 'James K.',
    ST_SetSRID(ST_MakePoint(36.8011, -1.3001), 4326)::GEOGRAPHY(POINT, 4326),
    'Kilimani, Nairobi - Near Yaya Centre',
    '{"favorite_flavor": "chocolate", "dietary": "none", "language": "en", "order_frequency": "weekly"}'::jsonb,
    'Regular customer, orders chapati every Friday. Prefers delivery.',
    '254712345001', NULL, NULL,
    NOW(), 12, 15600.00,
    NOW(), NOW()
),
(
    '77777777-7777-7777-7777-777777777772',
    '11111111-1111-1111-1111-111111111111',
    '+254723456002', NULL, 'Amina', 'Hassan', 'Amina H.',
    ST_SetSRID(ST_MakePoint(36.8256, -1.2845), 4326)::GEOGRAPHY(POINT, 4326),
    'Lavington, Nairobi - Gitanga Road',
    '{"dietary": "halal", "occasion": "family gatherings", "language": "sw"}'::jsonb,
    'Orders large quantities for family events. Always halal. Pays via M-Pesa.',
    '254723456002', 'amina_hassan_ig', NULL,
    NOW(), 8, 42300.00,
    NOW(), NOW()
),
(
    '77777777-7777-7777-7777-777777777773',
    '11111111-1111-1111-1111-111111111111',
    '+254734567003', 'peter.otieno@company.co.ke', 'Peter', 'Otieno', 'Peter O.',
    ST_SetSRID(ST_MakePoint(36.8167, -1.2611), 4326)::GEOGRAPHY(POINT, 4326),
    'Westlands, Nairobi - Waiyaki Way',
    '{"office_orders": true, "company": "TechStart Africa", "language": "en"}'::jsonb,
    'Corporate client. Orders office snacks weekly for 20 staff. Needs invoice.',
    '254734567003', NULL, NULL,
    NOW(), 20, 78500.00,
    NOW(), NOW()
),
(
    '77777777-7777-7777-7777-777777777774',
    '11111111-1111-1111-1111-111111111111',
    '+254745678004', NULL, 'Wanjiru', 'Muthoni', 'Wanjiru M.',
    ST_SetSRID(ST_MakePoint(36.8890, -1.3234), 4326)::GEOGRAPHY(POINT, 4326),
    'Eastleigh, Nairobi - First Avenue',
    '{"celebration_reminders": true, "language": "sw", "budget_range": "mid"}'::jsonb,
    'Always orders birthday cakes for family members. Keep track of family birthdays.',
    '254745678004', 'wanjiru_bakes_fan', NULL,
    NOW(), 5, 18700.00,
    NOW(), NOW()
),
(
    '77777777-7777-7777-7777-777777777775',
    '11111111-1111-1111-1111-111111111111',
    '+254756789005', 'david.kimani@gmail.com', 'David', 'Kimani', 'David K.',
    NULL,  -- No location yet
    NULL,
    '{"first_visit": true, "language": "en", "source": "instagram_ad"}'::jsonb,
    'New customer from Instagram. Hasn''t placed first order yet. Send welcome offer.',
    NULL, 'david.kimani.ig', 'david_kimani_fb',
    NOW(), 0, 0.00,
    NOW(), NOW()
);


-- =============================================================================
-- SECTION 9: SAMPLE CUSTOMER TAGS
-- =============================================================================

INSERT INTO customer_tags (id, tenant_id, customer_id, tag, created_at) VALUES
('88888888-8888-8888-8888-888888888881', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777771', 'regular', NOW()),
('88888888-8888-8888-8888-888888888882', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777771', 'delivery', NOW()),
('88888888-8888-8888-8888-888888888883', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777772', 'vip', NOW()),
('88888888-8888-8888-8888-888888888884', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777772', 'halal', NOW()),
('88888888-8888-8888-8888-888888888885', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777772', 'bulk-order', NOW()),
('88888888-8888-8888-8888-888888888886', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777773', 'corporate', NOW()),
('88888888-8888-8888-8888-888888888887', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777773', 'invoice', NOW()),
('88888888-8888-8888-8888-888888888888', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777774', 'cake-lover', NOW()),
('88888888-8888-8888-8888-888888888889', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777775', 'new-lead', NOW()),
('88888888-8888-8888-8888-88888888888a', '11111111-1111-1111-1111-111111111111', '77777777-7777-7777-7777-777777777775', 'instagram', NOW());


-- =============================================================================
-- SECTION 10: SAMPLE CONVERSATION AND MESSAGES
-- =============================================================================

-- A sample conversation showing AI-assisted order taking
INSERT INTO conversations (
    id, tenant_id, customer_id, channel, channel_identity,
    status, priority, ai_mode, ai_intent, ai_summary,
    language_detected, first_message_at, last_message_at, updated_at
) VALUES (
    '99999999-9999-9999-9999-999999999991',
    '11111111-1111-1111-1111-111111111111',
    '77777777-7777-7777-7777-777777777771',
    'whatsapp', '254712345001',
    'active', 'normal', 'auto', 'order',
    'Customer wants to order chapati and mandazi for Friday delivery',
    'en',
    NOW() - INTERVAL '15 minutes',
    NOW() - INTERVAL '2 minutes',
    NOW()
);

-- Messages in the conversation
INSERT INTO messages (
    id, tenant_id, conversation_id, direction, sender_type, sender_id,
    content, content_type, sent_at, received_at,
    ai_decision, ai_confidence, ai_model_used, ai_tokens_in, ai_tokens_out, ai_latency_ms,
    platform_message_id, created_at
) VALUES
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa1',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'inbound', 'customer', NULL,
    'Hi, I need to place my usual Friday order',
    'text',
    NOW() - INTERVAL '15 minutes',
    NOW() - INTERVAL '15 minutes',
    'recognize_intent', 0.95, 'gpt-4o', 450, 120, 890,
    'wamid.1234567890',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa2',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'outbound', 'ai', NULL,
    'Hello James! I''d be happy to help with your Friday order. Based on your history, I know you usually order Fresh Chapati and sometimes Mandazi. Would you like your usual 2 packs of chapati this Friday?',
    'text',
    NOW() - INTERVAL '14 minutes',
    NOW() - INTERVAL '14 minutes',
    'suggest_order', 0.88, 'gpt-4o', 620, 280, 1200,
    'wamid.ai.1234567891',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa3',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'inbound', 'customer', NULL,
    'Yes please, 2 packs of chapati and add 1 pack of mandazi too. Same delivery address',
    'text',
    NOW() - INTERVAL '10 minutes',
    NOW() - INTERVAL '10 minutes',
    'confirm_order', 0.92, 'gpt-4o', 380, 95, 750,
    'wamid.1234567892',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa4',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'outbound', 'ai', NULL,
    'Perfect! I''ve added to your cart:
- 2x Fresh Chapati (KES 240)
- 1x Mandazi pack of 10 (KES 200)
- Delivery to Kilimani, near Yaya Centre (KES 100)
Total: KES 540

Would you like me to confirm this order for Friday delivery?',
    'text',
    NOW() - INTERVAL '9 minutes',
    NOW() - INTERVAL '9 minutes',
    'cart_summary', 0.90, 'gpt-4o', 410, 340, 1350,
    'wamid.ai.1234567893',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa5',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'inbound', 'customer', NULL,
    'Yes confirm please',
    'text',
    NOW() - INTERVAL '8 minutes',
    NOW() - INTERVAL '8 minutes',
    'confirm_order', 0.98, 'gpt-4o', 250, 45, 520,
    'wamid.1234567894',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa6',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'outbound', 'ai', NULL,
    'Great! Your order ORD-2024-0001 is confirmed for Friday delivery. You''ll receive an M-Pesa payment request shortly. Your order:
- 2x Fresh Chapati (KES 240)
- 1x Mandazi pack of 10 (KES 200)
- Delivery (KES 100)
Total: KES 540

Thank you for choosing Taste of Africa Bakery!',
    'text',
    NOW() - INTERVAL '7 minutes',
    NOW() - INTERVAL '7 minutes',
    'order_confirmed', 0.95, 'gpt-4o', 520, 380, 1560,
    'wamid.ai.1234567895',
    NOW()
),
(
    'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaa7',
    '11111111-1111-1111-1111-111111111111',
    '99999999-9999-9999-9999-999999999991',
    'inbound', 'customer', NULL,
    'Thanks! Also do you have any red velvet cupcakes?',
    'text',
    NOW() - INTERVAL '2 minutes',
    NOW() - INTERVAL '2 minutes',
    'product_inquiry', 0.87, 'gpt-4o', 340, 78, 680,
    'wamid.1234567896',
    NOW()
);


-- =============================================================================
-- SECTION 11: SAMPLE WORKFLOW STATES
-- =============================================================================

INSERT INTO workflow_states (
    id, tenant_id, entity_type, current_status, next_status,
    allowed_roles, requires_payment, notification_template, auto_transition_delay
) VALUES
-- Order workflow transitions
('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb1',
 '11111111-1111-1111-1111-111111111111', 'order', 'pending', 'confirmed',
 '{staff,admin,owner}', FALSE, 'Your order {{order_number}} has been confirmed!', 5),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb2',
 '11111111-1111-1111-1111-111111111111', 'order', 'confirmed', 'paid',
 '{staff,admin,owner}', TRUE, NULL, NULL),  -- Requires payment

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb3',
 '11111111-1111-1111-1111-111111111111', 'order', 'paid', 'processing',
 '{staff,admin,owner}', FALSE, 'Payment received for {{order_number}}. We''re preparing your order!', 2),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb4',
 '11111111-1111-1111-1111-111111111111', 'order', 'processing', 'ready',
 '{staff,admin,owner}', FALSE, 'Your order {{order_number}} is ready!', 30),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb5',
 '11111111-1111-1111-1111-111111111111', 'order', 'ready', 'out_for_delivery',
 '{staff,admin,owner}', FALSE, 'Your order {{order_number}} is out for delivery!', 5),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb6',
 '11111111-1111-1111-1111-111111111111', 'order', 'out_for_delivery', 'delivered',
 '{staff,admin,owner}', FALSE, 'Your order {{order_number}} has been delivered. Enjoy!', 45),

-- Cancellation (from any status)
('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb7',
 '11111111-1111-1111-1111-111111111111', 'order', 'pending', 'cancelled',
 '{staff,admin,owner,customer}', FALSE, 'Your order {{order_number}} has been cancelled.', NULL),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb8',
 '11111111-1111-1111-1111-111111111111', 'order', 'confirmed', 'cancelled',
 '{staff,admin,owner}', FALSE, 'Your order {{order_number}} has been cancelled.', NULL),

-- Booking workflow transitions
('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbb9',
 '11111111-1111-1111-1111-111111111111', 'booking', 'requested', 'confirmed',
 '{staff,admin,owner}', FALSE, 'Your appointment has been confirmed for {{start_time}}.', 30),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbba',
 '11111111-1111-1111-1111-111111111111', 'booking', 'confirmed', 'checked_in',
 '{staff,admin,owner}', FALSE, NULL, NULL),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
 '11111111-1111-1111-1111-111111111111', 'booking', 'confirmed', 'completed',
 '{staff,admin,owner}', FALSE, 'Thank you for visiting! How was your experience?', NULL),

('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbc',
 '11111111-1111-1111-1111-111111111111', 'booking', 'confirmed', 'cancelled',
 '{staff,admin,owner,customer}', FALSE, 'Your appointment has been cancelled.', NULL);


-- =============================================================================
-- SECTION 12: INITIAL USAGE RECORD
-- =============================================================================

INSERT INTO tenant_usage (
    id, tenant_id, usage_year, usage_month,
    ai_tokens_in, ai_tokens_out, ai_requests,
    conversations_count, messages_count,
    orders_count, bookings_count,
    estimated_cost_usd
) VALUES (
    'cccccccc-cccc-cccc-cccc-ccccccccccc1',
    '11111111-1111-1111-1111-111111111111',
    EXTRACT(YEAR FROM NOW())::INTEGER,
    EXTRACT(MONTH FROM NOW())::INTEGER,
    2890, 1420, 7,  -- AI usage from sample conversation
    1, 7,            -- 1 conversation, 7 messages
    1, 0,            -- 1 order, 0 bookings
    0.0152           -- ~1.5 cents in AI costs
);


-- =============================================================================
-- SECTION 13: VERIFY SEED DATA
-- =============================================================================

-- Verification query: show counts for all seeded tables
SELECT 'tenant_plans' AS table_name, COUNT(*) AS row_count FROM tenant_plans
UNION ALL SELECT 'tenants', COUNT(*) FROM tenants
UNION ALL SELECT 'users', COUNT(*) FROM users
UNION ALL SELECT 'branches', COUNT(*) FROM branches
UNION ALL SELECT 'product_categories', COUNT(*) FROM product_categories
UNION ALL SELECT 'products', COUNT(*) FROM products
UNION ALL SELECT 'services', COUNT(*) FROM services
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'customer_tags', COUNT(*) FROM customer_tags
UNION ALL SELECT 'conversations', COUNT(*) FROM conversations
UNION ALL SELECT 'messages', COUNT(*) FROM messages
UNION ALL SELECT 'workflow_states', COUNT(*) FROM workflow_states
UNION ALL SELECT 'tenant_usage', COUNT(*) FROM tenant_usage
ORDER BY table_name;
