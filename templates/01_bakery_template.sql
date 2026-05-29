-- ============================================================
-- DataMonks AI Business Assistant Platform
-- Template 01: Bakery / Cake Shop
-- Business: Taste of Africa Bakery
-- Location: Nairobi, Kenya
-- ============================================================

BEGIN;

-- ------------------------------------------------------------
-- 1. TENANT
-- ------------------------------------------------------------
INSERT INTO tenants (
    id,
    name,
    slug,
    business_type,
    description,
    phone,
    email,
    website,
    currency,
    timezone,
    country,
    city,
    address,
    logo_url,
    is_active,
    subscription_tier,
    created_at,
    updated_at,
    "metadata"
) VALUES (
    '550e8400-e29b-41d4-a716-446655440001',
    'Taste of Africa Bakery',
    'taste-of-africa-bakery',
    'bakery',
    'Artisan bakery specializing in custom celebration cakes, traditional Kenyan pastries, and European-style baked goods. Every cake tells a story.',
    '+254712345678',
    'hello@tasteofafrica.co.ke',
    'https://tasteofafrica.co.ke',
    'KES',
    'Africa/Nairobi',
    'Kenya',
    'Nairobi',
    'Kimathi Street, Nairobi CBD',
    'https://cdn.datamonks.io/logos/taste-of-africa.png',
    true,
    'premium',
    NOW(),
    NOW(),
    '{
        "social_media": {"instagram": "@tasteofafrica_bakery", "facebook": "TasteOfAfricaBakery"},
        "tax_pin": "P051234567X",
        "business_hours": {"mon_fri": "07:00-20:00", "sat": "08:00-21:00", "sun": "09:00-18:00"},
        "delivery": {"available": true, "radius_km": 15, "fee_kes": 300, "free_above_kes": 5000},
        "mpesa_till": "123456",
        "specialties": ["custom_cakes", "wedding_cakes", "sourdough", "cupcakes"],
        "halal": true,
        "custom_orders_lead_time": "48_hours"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 2. OWNER USER
-- ------------------------------------------------------------
INSERT INTO users (
    id,
    tenant_id,
    full_name,
    email,
    phone,
    role,
    password_hash,
    is_active,
    last_login,
    created_at,
    updated_at,
    "metadata"
) VALUES (
    '550e8400-e29b-41d4-a716-446655440101',
    '550e8400-e29b-41d4-a716-446655440001',
    'Mwende Kioko',
    'mwende@tasteofafrica.co.ke',
    '+254712345678',
    'owner',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6G',
    true,
    NOW(),
    NOW(),
    NOW(),
    '{
        "whatsapp_business": true,
        "notifications": {"orders": true, "reviews": true, "low_stock": true}
    }'::JSONB
);

-- ------------------------------------------------------------
-- 3. BRANCHES (with PostGIS coordinates)
-- ------------------------------------------------------------
INSERT INTO branches (
    id,
    tenant_id,
    name,
    address,
    city,
    phone,
    email,
    location_geom,
    is_active,
    created_at,
    "metadata"
) VALUES 
(
    '550e8400-e29b-41d4-a716-446655440201',
    '550e8400-e29b-41d4-a716-446655440001',
    'CBD Flagship Store',
    'Kimathi House, Ground Floor, Kimathi Street, Nairobi CBD',
    'Nairobi',
    '+254712345679',
    'cbd@tasteofafrica.co.ke',
    ST_SetSRID(ST_MakePoint(36.8167, -1.2833), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_fri": "07:00-20:00", "sat": "08:00-21:00", "sun": "09:00-18:00"},
        "facilities": ["pickup", "dine_in", "custom_orders", "wheelchair_accessible"],
        "manager": "James Ochieng",
        "seating_capacity": 12
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440202',
    '550e8400-e29b-41d4-a716-446655440001',
    'Westlands Branch',
    'Sarit Centre, Food Court Level, Westlands',
    'Nairobi',
    '+254712345680',
    'westlands@tasteofafrica.co.ke',
    ST_SetSRID(ST_MakePoint(36.8020, -1.2680), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_sat": "08:00-20:00", "sun": "10:00-18:00"},
        "facilities": ["pickup", "delivery_hub", "custom_orders", "free_parking"],
        "manager": "Grace Wanjiku",
        "seating_capacity": 8
    }'::JSONB
);

-- ------------------------------------------------------------
-- 4. PRODUCT CATEGORIES
-- ------------------------------------------------------------
INSERT INTO categories (
    id,
    tenant_id,
    name,
    slug,
    description,
    sort_order,
    is_active,
    created_at,
    "metadata"
) VALUES
(
    '550e8400-e29b-41d4-a716-446655440301',
    '550e8400-e29b-41d4-a716-446655440001',
    'Cakes',
    'cakes',
    'Custom celebration cakes, wedding cakes, birthday cakes, and specialty cakes for every occasion',
    1,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440302',
    '550e8400-e29b-41d4-a716-446655440001',
    'Pastries',
    'pastries',
    'Freshly baked croissants, cookies, bread, cupcakes, and daily pastries',
    2,
    true,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 5. PRODUCTS (10+ products with variants, attributes, tags)
-- ------------------------------------------------------------
INSERT INTO products (
    id,
    tenant_id,
    category_id,
    name,
    slug,
    description,
    price_kes,
    quantity,
    unit,
    sku,
    is_active,
    tags,
    attributes,
    created_at,
    updated_at,
    "metadata"
) VALUES
-- CAKES
(
    '550e8400-e29b-41d4-a716-446655440401',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    'Classic Birthday Cake',
    'classic-birthday-cake',
    'Moist vanilla sponge with buttercream frosting. Perfect for birthdays. Custom message and decorations included. Serves 8-10 people.',
    2500,
    5,
    'piece',
    'CK-BDAY-001',
    true,
    ARRAY['birthday', 'vanilla', 'buttercream', 'custom_message'],
    '{
        "flavor": "Vanilla",
        "size": "1kg (8-10 servings)",
        "dietary": ["halal", "contains_dairy", "contains_gluten"],
        "occasion": "Birthday",
        "lead_time": "24_hours",
        "tiers": 1,
        "decorations": "Buttercream with custom message"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "1kg", "price_kes": 2500, "sku": "CK-BDAY-001-1KG"},
            {"name": "2kg", "price_kes": 4500, "sku": "CK-BDAY-001-2KG"},
            {"name": "3kg", "price_kes": 6500, "sku": "CK-BDAY-001-3KG"}
        ],
        "popular": true,
        "image_url": "https://cdn.datamonks.io/products/birthday-cake.jpg"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440402',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    'Chocolate Fudge Cake',
    'chocolate-fudge-cake',
    'Rich dark chocolate layers with decadent fudge ganache. For the true chocolate lover. Made with imported Belgian chocolate.',
    3200,
    3,
    'piece',
    'CK-CHOC-001',
    true,
    ARRAY['chocolate', 'fudge', 'premium', 'ganache'],
    '{
        "flavor": "Dark Chocolate",
        "size": "1kg (8-10 servings)",
        "dietary": ["halal", "contains_dairy", "contains_gluten"],
        "occasion": "Any celebration",
        "lead_time": "24_hours",
        "chocolate_type": "Belgian dark chocolate",
        "decorations": "Chocolate ganache drip with gold leaf"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "1kg", "price_kes": 3200, "sku": "CK-CHOC-001-1KG"},
            {"name": "2kg", "price_kes": 5800, "sku": "CK-CHOC-001-2KG"}
        ],
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440403',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    '3-Tier Wedding Cake',
    '3-tier-wedding-cake',
    'Elegant 3-tier wedding cake with fondant finish. Bottom tier: vanilla sponge, Middle tier: red velvet, Top tier: fruit cake. Includes fresh flower arrangement and cake topper.',
    15000,
    2,
    'piece',
    'CK-WED-001',
    true,
    ARRAY['wedding', 'premium', 'fondant', '3_tier', 'flowers'],
    '{
        "flavor": "Mixed (Vanilla, Red Velvet, Fruit Cake)",
        "size": "3-tier (serves 80-100)",
        "dietary": ["halal", "contains_dairy", "contains_gluten", "contains_alcohol_in_fruit_cake"],
        "occasion": "Wedding",
        "lead_time": "14_days",
        "tiers": 3,
        "decorations": "Fondant with fresh flowers and custom topper",
        "consultation_required": true
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "3-tier Standard", "price_kes": 15000, "sku": "CK-WED-001-3T"},
            {"name": "4-tier Premium", "price_kes": 22000, "sku": "CK-WED-001-4T"},
            {"name": "5-tier Luxury", "price_kes": 35000, "sku": "CK-WED-001-5T"}
        ],
        "popular": true,
        "requires_consultation": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440404',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    'Red Velvet Cake',
    'red-velvet-cake',
    'Classic Southern red velvet with cream cheese frosting. Our signature recipe. Beautiful deep red crumb with tangy cream cheese.',
    2800,
    4,
    'piece',
    'CK-RV-001',
    true,
    ARRAY['red_velvet', 'cream_cheese', 'signature', 'classic'],
    '{
        "flavor": "Red Velvet",
        "size": "1kg (8-10 servings)",
        "dietary": ["halal", "contains_dairy", "contains_gluten"],
        "occasion": "Birthday, Anniversary",
        "lead_time": "24_hours"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "1kg", "price_kes": 2800, "sku": "CK-RV-001-1KG"},
            {"name": "2kg", "price_kes": 5200, "sku": "CK-RV-001-2KG"}
        ]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440405',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    'Assorted Cupcakes (Box of 12)',
    'assorted-cupcakes-12',
    'A dozen beautifully decorated cupcakes in assorted flavors: vanilla, chocolate, red velvet, and lemon. Perfect for parties and office celebrations.',
    1800,
    10,
    'box',
    'CK-CUP-001',
    true,
    ARRAY['cupcakes', 'party', 'assorted', 'dozen'],
    '{
        "flavor": "Assorted (Vanilla, Chocolate, Red Velvet, Lemon)",
        "size": "12 pieces",
        "dietary": ["halal", "contains_dairy", "contains_gluten"],
        "occasion": "Party, Office celebration, Kids birthday",
        "lead_time": "12_hours"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "Box of 6", "price_kes": 1000, "sku": "CK-CUP-001-6"},
            {"name": "Box of 12", "price_kes": 1800, "sku": "CK-CUP-001-12"},
            {"name": "Box of 24", "price_kes": 3400, "sku": "CK-CUP-001-24"}
        ],
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440406',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440301',
    'Custom Designer Cake',
    'custom-designer-cake',
    'Fully customized cake designed to your specifications. Any theme, any shape, any design. From superhero cakes to corporate logo cakes. Consultation required for complex designs.',
    5000,
    3,
    'piece',
    'CK-CUST-001',
    true,
    ARRAY['custom', 'designer', 'themed', 'bespoke'],
    '{
        "flavor": "Customer choice",
        "size": "Starting from 1kg",
        "dietary": ["halal"],
        "occasion": "Any",
        "lead_time": "3-7_days",
        "consultation_required": true,
        "pricing": "Custom quote based on design complexity"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "starting_price_kes": 5000,
        "requires_consultation": true,
        "note": "Price varies by design complexity"
    }'::JSONB
),

-- PASTRIES
(
    '550e8400-e29b-41d4-a716-446655440407',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440302',
    'Butter Croissants',
    'butter-croissants',
    'Flaky, buttery French-style croissants baked fresh every morning. Made with real butter, hand-rolled for perfect layers.',
    250,
    30,
    'piece',
    'PA-CRS-001',
    true,
    ARRAY['croissant', 'fresh', 'breakfast', 'french'],
    '{
        "flavor": "Butter",
        "size": "Standard (80g)",
        "dietary": ["vegetarian", "contains_dairy", "contains_gluten"],
        "baked": "Fresh daily at 6:00 AM",
        "best_before": "Same day"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "Single", "price_kes": 250, "sku": "PA-CRS-001-1"},
            {"name": "Box of 4", "price_kes": 900, "sku": "PA-CRS-001-4"},
            {"name": "Box of 8", "price_kes": 1700, "sku": "PA-CRS-001-8"}
        ],
        "fresh_daily": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440408',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440302',
    'Chocolate Chip Cookies',
    'chocolate-chip-cookies',
    'Chewy chocolate chip cookies with premium chocolate chunks. Crispy edges, soft center. A classic favorite for all ages.',
    150,
    50,
    'piece',
    'PA-CK-001',
    true,
    ARRAY['cookies', 'chocolate_chip', 'snack', 'classic'],
    '{
        "flavor": "Chocolate Chip",
        "size": "Large (60g each)",
        "dietary": ["vegetarian", "contains_dairy", "contains_gluten", "contains_eggs"],
        "shelf_life": "5 days in sealed container"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "variants": [
            {"name": "Single", "price_kes": 150, "sku": "PA-CK-001-1"},
            {"name": "Pack of 5", "price_kes": 700, "sku": "PA-CK-001-5"},
            {"name": "Pack of 10", "price_kes": 1300, "sku": "PA-CK-001-10"}
        ],
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440409',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440302',
    'Sourdough Bread',
    'sourdough-bread',
    'Traditional sourdough made with our 5-year-old starter. Crispy crust, airy crumb, tangy flavor. Naturally fermented for 24 hours. No commercial yeast.',
    450,
    15,
    'loaf',
    'PA-SD-001',
    true,
    ARRAY['sourdough', 'artisan', 'fermented', 'healthy', 'vegan'],
    '{
        "flavor": "Tangy sourdough",
        "size": "Large loaf (800g)",
        "dietary": ["vegan", "contains_gluten", "naturally_leavened"],
        "shelf_life": "5 days",
        "baked": "Tuesday, Thursday, Saturday"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "fresh_bake_days": ["Tuesday", "Thursday", "Saturday"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440410',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440302',
    'Mandazi (Pack of 6)',
    'mandazi-pack',
    'Soft, fluffy Kenyan-style mandazi with a hint of cardamom and coconut milk. Perfect for breakfast with chai. Made fresh every morning.',
    300,
    25,
    'pack',
    'PA-MAN-001',
    true,
    ARRAY['mandazi', 'kenyan', 'traditional', 'chai', 'breakfast'],
    '{
        "flavor": "Cardamom & coconut",
        "size": "Pack of 6 pieces",
        "dietary": ["vegan", "contains_gluten"],
        "occasion": "Breakfast, Snack",
        "baked": "Fresh daily"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "local_favorite": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440411',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440302',
    'Swiss Roll',
    'swiss-roll',
    'Light vanilla sponge rolled with strawberry jam and fresh cream. A nostalgic treat that melts in your mouth.',
    550,
    8,
    'piece',
    'PA-SR-001',
    true,
    ARRAY['swiss_roll', 'classic', "strawberry", "cream"],
    '{
        "flavor": "Strawberry & cream",
        "size": "Standard (serves 6-8)",
        "dietary": ["vegetarian", "contains_dairy", "contains_gluten", "contains_eggs"],
        "shelf_life": "3 days refrigerated"
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 6. SERVICES
-- ------------------------------------------------------------
INSERT INTO services (
    id,
    tenant_id,
    name,
    slug,
    description,
    price_kes,
    duration_minutes,
    is_active,
    tags,
    attributes,
    created_at,
    "metadata"
) VALUES
(
    '550e8400-e29b-41d4-a716-446655440501',
    '550e8400-e29b-41d4-a716-446655440001',
    'Cake Design Consultation',
    'cake-design-consultation',
    'One-on-one consultation with our cake designer to discuss your vision, theme, flavors, and decorations. We sketch the design together. Book at least 1 week before your event.',
    0,
    45,
    true,
    ARRAY['consultation', 'custom', 'design', 'free'],
    '{
        "location": "CBD Flagship Store",
        "booking_required": true,
        "lead_time": "7_days_before_event",
        "includes": "Tasting of 3 flavors, sketch design, quote",
        "price": "Free with order, KES 500 standalone (deducted from final order)"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440502',
    '550e8400-e29b-41d4-a716-446655440001',
    'Cake Tasting Session',
    'cake-tasting-session',
    'Sample up to 6 cake flavors and 4 frosting options. Perfect for wedding couples or anyone choosing a large celebration cake. Includes a glass of sparkling juice.',
    1500,
    60,
    true,
    ARRAY['tasting', 'wedding', 'flavors', 'premium'],
    '{
        "location": "CBD Flagship Store",
        "booking_required": true,
        "max_people": 4,
        "includes": "6 cake samples, 4 frosting samples, sparkling juice, consultation",
        "note": "KES 1,500 fee waived if wedding cake order is placed"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440503',
    '550e8400-e29b-41d4-a716-446655440001',
    'Cake Delivery',
    'cake-delivery',
    'Professional cake delivery within Nairobi. Our delivery team handles cakes with care, ensuring they arrive in perfect condition. Temperature-controlled vehicle.',
    300,
    60,
    true,
    ARRAY['delivery', "nairobi", "careful_handling"],
    '{
        "coverage_area": "Within 15km of CBD",
        "vehicle": "Temperature-controlled van",
        "free_above": "KES 5,000",
        "same_day_available": true,
        "time_slots": ["10:00-12:00", "12:00-14:00", "14:00-16:00", "16:00-18:00"]
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440504',
    '550e8400-e29b-41d4-a716-446655440001',
    'Same-Day Rush Order',
    'same-day-rush',
    'Need a cake TODAY? We offer same-day baking for select designs and sizes. Subject to availability. Call before 10 AM for best selection.',
    500,
    180,
    true,
    ARRAY['rush', 'same_day', 'urgent', 'premium'],
    '{
        "surcharge": "KES 500 rush fee",
        "available_for": ["1kg birthday cakes", "cupcakes", "croissants", "cookies"],
        "cutoff_time": "10:00 AM",
        "note": "Limited designs available for same-day"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 7. SAMPLE CUSTOMERS
-- ------------------------------------------------------------
INSERT INTO customers (
    id,
    tenant_id,
    full_name,
    phone,
    email,
    address,
    city,
    tags,
    created_at,
    "metadata"
) VALUES
(
    '550e8400-e29b-41d4-a716-446655440601',
    '550e8400-e29b-41d4-a716-446655440001',
    'Wanjiru Mwangi',
    '+254722111222',
    'wanjiru.m@gmail.com',
    'Kilimani, near Yaya Centre',
    'Nairobi',
    ARRAY['repeat_customer', 'wedding_cake'],
    NOW(),
    '{
        "orders_count": 3,
        "total_spent_kes": 18500,
        "preferences": ["red_velvet", "less_sweet"],
        "events": ["Wedding - Dec 2024"],
        "source": "Instagram"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440602',
    '550e8400-e29b-41d4-a716-446655440001',
    'Brian Omondi',
    '+254733444555',
    'brian.omondi@yahoo.com',
    'Lavington, Gitanga Road',
    'Nairobi',
    ARRAY['new_customer', 'corporate'],
    NOW(),
    '{
        "orders_count": 0,
        "company": "TechStart Africa",
        "interested_in": ["office_cupcakes", "monthly_orders"],
        "source": "Google"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440603',
    '550e8400-e29b-41d4-a716-446655440001',
    'Amina Hassan',
    '+254711222333',
    'amina.hassan@outlook.co.ke',
    'South C, along Muhoho Avenue',
    'Nairobi',
    ARRAY['repeat_customer', 'mom', 'kids_parties'],
    NOW(),
    '{
        "orders_count": 7,
        "total_spent_kes": 12300,
        "children_ages": [4, 7],
        "preferences": ["character_cakes", "cupcakes"],
        "source": "Referral"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 8. SAMPLE MESSAGES (Cake ordering conversation - English + Swahili mix)
-- ------------------------------------------------------------
INSERT INTO messages (
    id,
    tenant_id,
    customer_id,
    channel,
    direction,
    content,
    sender_type,
    created_at,
    "metadata"
) VALUES
(
    '550e8400-e29b-41d4-a716-446655440701',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    'whatsapp',
    'incoming',
    'Habari! I need a birthday cake for my daughter turning 5 next Saturday. She loves unicorns 😊 Do you have unicorn cakes?',
    'customer',
    NOW() - INTERVAL '2 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440702',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    'whatsapp',
    'outgoing',
    'Jambo! Karibu sana to Taste of Africa Bakery! 🎂 Yes, we absolutely make unicorn-themed cakes and they are a favorite for little princesses! 

For a 5th birthday, I\'d recommend our Custom Designer Cake starting at KES 5,000. We can create a magical unicorn cake with rainbow mane, golden horn, and sparkly decorations. 

What size are you thinking? 
- 1kg serves 8-10 kids (KES 5,000-6,500)
- 2kg serves 15-20 (KES 8,000-10,000)

Also, what flavor would she prefer? Our popular options are vanilla, chocolate, or red velvet.',
    'ai_assistant',
    NOW() - INTERVAL '1 hour 50 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440703',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    'whatsapp',
    'incoming',
    'Vanilla please! The 1kg one should be enough. Can I see a photo of what it would look like? Also, do you deliver to South C?',
    'customer',
    NOW() - INTERVAL '1 hour 30 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440704',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    'whatsapp',
    'outgoing',
    'Perfect choice! Vanilla unicorn cake coming up! 🦄✨

I\'ve attached some photos of unicorn cakes we\'ve done recently. Each one is hand-crafted so yours will be unique!

Yes, we deliver to South C! Delivery fee is KES 300, but it\'s FREE for orders above KES 5,000 (yours qualifies 🎉). 

Our delivery slots are:
- 10:00 AM - 12:00 PM
- 12:00 PM - 2:00 PM  
- 2:00 PM - 4:00 PM
- 4:00 PM - 6:00 PM

What time works best for the party? I can also add a "Happy 5th Birthday" message and candles at no extra cost. 

To confirm your order, I\'ll need:
1. Your daughter\'s name for the cake message
2. Preferred delivery time
3. Exact address in South C

Payment can be done via M-Pesa Buy Goods Till: 123456',
    'ai_assistant',
    NOW() - INTERVAL '1 hour 15 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440705',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    'whatsapp',
    'incoming',
    'Her name is Zara! Let\'s do 2:00 PM delivery. Address is Apartment 4B, Muhoho Avenue, South C. I\'ll pay now via M-Pesa. Asante sana! 🙏',
    'customer',
    NOW() - INTERVAL '1 hour',
    '{
        "order_status": "pending_payment",
        "items": ["Unicorn Custom Cake 1kg Vanilla"],
        "total_kes": 5000,
        "delivery_address": "Apartment 4B, Muhoho Avenue, South C",
        "delivery_time": "14:00-16:00",
        "custom_message": "Happy 5th Birthday Zara!"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 9. SAMPLE BOOKINGS (Consultation appointments)
-- ------------------------------------------------------------
INSERT INTO bookings (
    id,
    tenant_id,
    customer_id,
    service_id,
    branch_id,
    status,
    scheduled_at,
    duration_minutes,
    notes,
    created_at,
    updated_at,
    "metadata"
) VALUES
(
    '550e8400-e29b-41d4-a716-446655440801',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440601',
    '550e8400-e29b-41d4-a716-446655440501',
    '550e8400-e29b-41d4-a716-446655440201',
    'confirmed',
    '2025-02-15 10:00:00+03',
    45,
    'Wedding cake consultation for December 2024. Bride wants 3-tier with fresh flowers. Budget around KES 18,000.',
    NOW(),
    NOW(),
    '{
        "flavor_preferences": ["red_velvet", "vanilla"],
        "event_date": "2025-12-20",
        "guest_count": 100,
        "theme": "Garden elegant",
        "reminder_sent": false
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440802',
    '550e8400-e29b-41d4-a716-446655440001',
    '550e8400-e29b-41d4-a716-446655440603',
    '550e8400-e29b-41d4-a716-446655440502',
    '550e8400-e29b-41d4-a716-446655440201',
    'pending',
    '2025-02-20 14:00:00+03',
    60,
    'Cake tasting for son\'s 7th birthday party. Interested in superhero themed cake. Will bring the birthday boy!',
    NOW(),
    NOW(),
    '{
        "party_size": 20,
        "theme": "Spider-Man",
        "budget_range": "KES 4,000-6,000",
        "attendees": 2,
        "reminder_sent": false
    }'::JSONB
);

COMMIT;

-- ============================================================
-- Template loaded successfully!
-- Business: Taste of Africa Bakery
-- Products: 11 | Services: 4 | Customers: 3 | Messages: 5 | Bookings: 2
-- ============================================================
