-- ============================================================
-- DataMonks AI Business Assistant Platform
-- Template 04: Generic Retail (Electronics)
-- Business: Nairobi Electronics Hub
-- Location: Nairobi CBD & Westlands, Kenya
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
    '550e8400-e29b-41d4-a716-446655440004',
    'Nairobi Electronics Hub',
    'nairobi-electronics-hub',
    'retail',
    'Your trusted electronics retailer in Nairobi. Genuine products, warranty-backed, competitive prices. From smartphones to smart home devices — we stock the latest tech with delivery across Kenya. Authorized reseller for Samsung, Xiaomi, Anker, JBL and more.',
    '+254725678901',
    'info@nehub.co.ke',
    'https://nehub.co.ke',
    'KES',
    'Africa/Nairobi',
    'Kenya',
    'Nairobi',
    'Bihi Towers, Moi Avenue, Nairobi CBD',
    'https://cdn.datamonks.io/logos/nehub.png',
    true,
    'premium',
    NOW(),
    NOW(),
    '{
        "social_media": {"instagram": "@nehub_ke", "facebook": "NairobiElectronicsHub", "twitter": "@NEHub_KE"},
        "tax_pin": "P056789012A",
        "business_hours": {"mon_sat": "08:30-19:00", "sun": "10:00-17:00"},
        "delivery": {"available": true, "nairobi_same_day": true, "nationwide_24_48h": true, "free_above_kes": 5000},
        "mpesa_paybill": "247247",
        "mpesa_account": "NEHUB",
        "return_policy": "7-day return for unopened items, 1-year warranty on all electronics",
        "payment_methods": ["M-Pesa", "Card", "Cash on delivery"],
        "authorized_reseller": ["Samsung", "Xiaomi", "Anker", "JBL", "HP", "Logitech", "Amazon"],
        "loyalty_program": "NEHub Rewards — 1 point per KES 100 spent",
        "price_match": "We match verified competitor prices"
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
    '550e8400-e29b-41d4-a716-446655440104',
    '550e8400-e29b-41d4-a716-446655440004',
    'Peter Mwangi Maina',
    'peter@nehub.co.ke',
    '+254725678901',
    'owner',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6G',
    true,
    NOW(),
    NOW(),
    NOW(),
    '{
        "whatsapp_business": true,
        "title": "Founder & CEO",
        "experience_years": 10,
        "notifications": {"orders": true, "reviews": true, "returns": true}
    }'::JSONB
);

-- ------------------------------------------------------------
-- 3. BRANCHES (2 branches)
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
    '550e8400-e29b-41d4-a716-446655440205',
    '550e8400-e29b-41d4-a716-446655440004',
    'CBD Flagship Store',
    'Bihi Towers, Ground Floor, Shop 12, Moi Avenue',
    'Nairobi',
    '+254725678902',
    'cbd@nehub.co.ke',
    ST_SetSRID(ST_MakePoint(36.8219, -1.2921), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_sat": "08:30-19:00", "sun": "10:00-17:00"},
        "facilities": ["in_stock_display", "repair_center", "customer_service", "parking_nearby"],
        "manager": "John Kamau",
        "specialty": "Full product range + repairs"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440206',
    '550e8400-e29b-41d4-a716-446655440004',
    'Westlands Store',
    'Sarit Centre, 1st Floor, Shop 45, Westlands',
    'Nairobi',
    '+254725678903',
    'westlands@nehub.co.ke',
    ST_SetSRID(ST_MakePoint(36.8020, -1.2680), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_sat": "09:00-20:00", "sun": "10:00-18:00"},
        "facilities": ["in_stock_display", "pickup_point", "warranty_claims"],
        "manager": "Diana Akoth",
        "specialty": "Mobile devices & accessories"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 4. CATEGORIES (4 categories)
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
    '550e8400-e29b-41d4-a716-446655440307',
    '550e8400-e29b-41d4-a716-446655440004',
    'Electronics',
    'electronics',
    'Smartphones, laptops, tablets, and major electronic devices',
    1,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440308',
    '550e8400-e29b-41d4-a716-446655440004',
    'Accessories',
    'accessories',
    'Cases, chargers, cables, screen protectors and mobile accessories',
    2,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440309',
    '550e8400-e29b-41d4-a716-446655440004',
    'Home Appliances',
    'home-appliances',
    'TVs, kitchen appliances, fans, irons, and home electronics',
    3,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440310',
    '550e8400-e29b-41d4-a716-446655440004',
    'Smart Devices',
    'smart-devices',
    'Smart watches, Bluetooth speakers, wireless earbuds, and IoT gadgets',
    4,
    true,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 5. PRODUCTS (12+ products with realistic prices, stock, brands)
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
-- ELECTRONICS
(
    '550e8400-e29b-41d4-a716-446655440422',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440307',
    'Samsung Galaxy A54 5G (128GB)',
    'samsung-galaxy-a54-5g-128gb',
    '6.4-inch Super AMOLED display, 120Hz refresh rate, 50MP triple camera, 5000mAh battery, 25W fast charging. 5G-ready for Kenya\'s expanding networks. 4 years OS updates guaranteed.',
    42999,
    15,
    'piece',
    'EL-SAM-A54-128',
    true,
    ARRAY['smartphone', 'samsung', '5g', 'android', 'popular'],
    '{
        "brand": "Samsung",
        "model": "SM-A546E",
        "color": "Awesome Graphite",
        "storage_gb": 128,
        "ram_gb": 6,
        "screen_size_inch": 6.4,
        "battery_mah": 5000,
        "warranty_months": 12,
        "in_the_box": ["Phone", "USB-C cable", "25W charger", "SIM ejector", "Case"]
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "original_price_kes": 47999,
        "discount_percent": 10,
        "popular": true,
        "image_url": "https://cdn.nehub.co.ke/products/samsung-a54.jpg"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440423',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440307',
    'Xiaomi Redmi Note 13 Pro (256GB)',
    'xiaomi-redmi-note-13-pro-256gb',
    '6.67-inch AMOLED, 200MP main camera, 67W turbo charging, 5100mAh battery. Incredible value with flagship-level camera. Dual SIM — perfect for separating work and personal lines.',
    34999,
    20,
    'piece',
    'EL-XIA-RN13P-256',
    true,
    ARRAY['smartphone', 'xiaomi', 'budget_friendly', 'dual_sim'],
    '{
        "brand": "Xiaomi",
        "model": "2312DRA50G",
        "color": "Midnight Black",
        "storage_gb": 256,
        "ram_gb": 8,
        "screen_size_inch": 6.67,
        "battery_mah": 5100,
        "warranty_months": 12,
        "in_the_box": ["Phone", "67W charger", "USB-C cable", "Case", "Screen protector"]
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "best_seller": true,
        "value_pick": true
    }'::JSONB
),
-- ACCESSORIES
(
    '550e8400-e29b-41d4-a716-446655440424',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'Anker PowerCore 20000mAh Power Bank',
    'anker-powercore-20000mah',
    'High-capacity portable charger with PowerIQ and VoltageBoost technology. Charges an iPhone 15 almost 5 times. Dual USB-A ports + USB-C. Essential for Kenya\'s power outage moments and long safaris.',
    4500,
    40,
    'piece',
    'AC-ANK-PB20K',
    true,
    ARRAY['power_bank', 'anker', 'portable', 'essential'],
    '{
        "brand": "Anker",
        "capacity_mah": 20000,
        "ports": ["2x USB-A", "1x USB-C"],
        "input": "USB-C",
        "weight_g": 342,
        "warranty_months": 18,
        "charges_iphone_times": 4.8
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "everyday_carry": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440425',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'Samsung 25W USB-C Fast Charger',
    'samsung-25w-usb-c-fast-charger',
    'Genuine Samsung super fast charging adapter with USB-C cable. Charges Galaxy phones from 0-50% in just 30 minutes. Compact and travel-friendly.',
    1800,
    50,
    'piece',
    'AC-SAM-25W',
    true,
    ARRAY['charger', 'samsung', 'fast_charge', 'genuine'],
    '{
        "brand": "Samsung",
        "wattage": 25,
        "output": "USB-C PD",
        "cable_included": true,
        "cable_length_m": 1,
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440426',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'JBL Tune 760NC Wireless Headphones',
    'jbl-tune-760nc-wireless-headphones',
    'Active noise cancelling wireless over-ear headphones. 35-hour battery life, JBL Pure Bass sound, foldable design with carrying pouch. Perfect for commuting and focused work sessions.',
    8500,
    25,
    'piece',
    'AC-JBL-760NC',
    true,
    ARRAY['headphones', 'jbl', 'wireless', 'noise_cancelling'],
    '{
        "brand": "JBL",
        "type": "Over-ear wireless",
        "anc": true,
        "battery_hours": 35,
        "connectivity": ["Bluetooth 5.0", "3.5mm aux"],
        "foldable": true,
        "weight_g": 220,
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "staff_pick": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440427',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'Anker 6-in-1 USB-C Hub',
    'anker-6-in-1-usb-c-hub',
    'Expand your laptop\'s connectivity: HDMI 4K, 3x USB-A 3.0, SD card reader, microSD reader, USB-C PD pass-through charging. Aluminum build, plug and play. Essential for modern laptops with limited ports.',
    3200,
    30,
    'piece',
    'AC-ANK-HUB6',
    true,
    ARRAY['hub', 'usb_c', 'laptop_accessory', 'anker'],
    '{
        "brand": "Anker",
        "ports": ["HDMI 4K", "3x USB-A 3.0", "SD card", "microSD", "USB-C PD"],
        "compatibility": ["MacBook", "Windows USB-C laptops", "iPad Pro"],
        "material": "Aluminum",
        "warranty_months": 18
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440428',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'Tempered Glass Screen Protector (Universal 6.5-6.7")',
    'tempered-glass-screen-protector-universal',
    '9H hardness tempered glass screen protector with oleophobic coating. Bubble-free installation kit included. Fits most 6.5-6.7 inch phones. Edge-to-edge coverage with black borders.',
    500,
    100,
    'piece',
    'AC-SCP-GLS-UNI',
    true,
    ARRAY['screen_protector', 'tempered_glass', 'essential', 'budget'],
    '{
        "hardness": "9H",
        "thickness_mm": 0.33,
        "compatibility": "6.5-6.7 inch phones",
        "features": ["Oleophobic coating", "Bubble-free", "Edge-to-edge"],
        "in_the_box": ["Screen protector", "Cleaning kit", "Alignment frame"]
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "addon_item": true,
        "often_bought_with": ["smartphone"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440429',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440308',
    'Heavy Duty Phone Case (Universal)',
    'heavy-duty-phone-case-universal',
    'Rugged armor case with reinforced corners and raised lip for screen protection. Anti-slip grip and built-in kickstand. Military-grade drop protection. Available for popular Samsung, Xiaomi, iPhone, and Tecno models.',
    800,
    60,
    'piece',
    'AC-CAS-ARM-UNI',
    true,
    ARRAY['phone_case', 'protective', 'rugged', 'essential'],
    '{
        "type": "Rugged armor",
        "protection": "Military-grade drop protection",
        "features": ["Reinforced corners", "Raised lip", "Kickstand", "Anti-slip"],
        "available_for": ["Samsung A54", "Redmi Note 13", "iPhone 15", "Tecno Phantom", "Infinix Zero"]
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "addon_item": true,
        "often_bought_with": ["smartphone"]
    }'::JSONB
),
-- HOME APPLIANCES
(
    '550e8400-e29b-41d4-a716-446655440430',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440309',
    'Samsung 43" Crystal UHD 4K Smart TV',
    'samsung-43-crystal-uhd-4k-smart-tv',
    'Crystal Processor 4K, PurColor, HDR, Tizen OS with built-in apps (Netflix, YouTube, Showmax). Slim bezel design, 2 HDMI, 1 USB. Perfect size for Nairobi apartments. Voice control with Bixby.',
    38999,
    8,
    'piece',
    'HA-SAM-43UHD',
    true,
    ARRAY['tv', 'samsung', '4k', 'smart_tv', 'crystal_uhd'],
    '{
        "brand": "Samsung",
        "screen_size_inch": 43,
        "resolution": "4K UHD (3840x2160)",
        "processor": "Crystal 4K",
        "smart_os": "Tizen",
        "streaming_apps": ["Netflix", "YouTube", "Showmax", "DSTV Now", "Amazon Prime"],
        "ports": ["2x HDMI", "1x USB", "Ethernet", "Optical"],
        "warranty_months": 24
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "home_essential": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440431',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440309',
    'Mika Standing Fan 16" with Remote',
    'mika-standing-fan-16-remote',
    'Powerful 16-inch standing fan with 3 speed settings, oscillation, timer, and remote control. Height adjustable (120-140cm). Essential for Nairobi\'s warm seasons. Low power consumption.',
    3500,
    20,
    'piece',
    'HA-MIK-FAN16R',
    true,
    ARRAY['fan', 'standing_fan', 'mika', 'essential', 'cooling'],
    '{
        "brand": "Mika",
        "blade_size_inch": 16,
        "speeds": 3,
        "features": ["Oscillation", "Timer", "Remote control", "Height adjustable"],
        "height_range_cm": "120-140",
        "power_watts": 55,
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "seasonal_popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440432',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440309',
    'Extension Cable 4-Way 5M Heavy Duty',
    'extension-cable-4-way-5m-heavy-duty',
    'Heavy duty 4-socket extension cable with 5-meter cord. Surge protection, overload protection, and safety shutters. 13A rated. Kenya Power compliant. Essential for every home and office.',
    1200,
    35,
    'piece',
    'HA-EXT-4W5M',
    true,
    ARRAY['extension', 'power', 'essential', 'safety'],
    '{
        "sockets": 4,
        "cord_length_m": 5,
        "protection": ["Surge protection", "Overload protection", "Safety shutters"],
        "rating": "13A / 250V",
        "certification": "KEBS approved",
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
),
-- SMART DEVICES
(
    '550e8400-e29b-41d4-a716-446655440433',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440310',
    'Xiaomi Mi Smart Band 8',
    'xiaomi-mi-smart-band-8',
    'AMOLED color display, 16-day battery life, SpO2 monitoring, heart rate tracking, sleep analysis, 150+ workout modes, 5ATM water resistance. Best value fitness tracker in Kenya.',
    5500,
    30,
    'piece',
    'SD-XIA-MB8',
    true,
    ARRAY['smart_band', 'fitness_tracker', 'xiaomi', 'budget_friendly'],
    '{
        "brand": "Xiaomi",
        "display": "1.62-inch AMOLED",
        "battery_life_days": 16,
        "sensors": ["Heart rate", "SpO2", "Sleep", "Stress"],
        "workout_modes": 150,
        "water_resistance": "5ATM (50m)",
        "connectivity": "Bluetooth 5.1",
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "best_seller": true,
        "value_pick": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440434',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440310',
    'JBL Flip 6 Portable Bluetooth Speaker',
    'jbl-flip-6-portable-bluetooth-speaker',
    'Powerful portable speaker with JBL Original Pro Sound, 12-hour battery, IP67 waterproof and dustproof. Bold design in multiple colors. PartyBoost compatible for stereo pairing. Perfect for outdoor adventures and house parties.',
    14500,
    18,
    'piece',
    'SD-JBL-FLIP6',
    true,
    ARRAY['bluetooth_speaker', 'jbl', 'portable', 'waterproof', 'party'],
    '{
        "brand": "JBL",
        "sound": "JBL Original Pro Sound",
        "battery_hours": 12,
        "waterproof": "IP67 (waterproof & dustproof)",
        "power_watts": 30,
        "connectivity": "Bluetooth 5.1",
        "features": ["PartyBoost stereo pairing", "USB-C charging"],
        "colors": ["Black", "Blue", "Red", "Teal"],
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "gift_favorite": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440435',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440310',
    'Oraimo FreePods 3 TWS Earbuds',
    'oraimo-freepods-3-tws-earbuds',
    'True wireless earbuds with Environmental Noise Cancellation (ENC), 36-hour total battery (with case), low-latency gaming mode, touch controls. Comfortable fit for all-day wear. Great sound at an incredible price.',
    2500,
    45,
    'piece',
    'SD-ORA-FP3',
    true,
    ARRAY['earbuds', 'tws', 'wireless', 'budget_friendly', 'oraimo'],
    '{
        "brand": "Oraimo",
        "type": "TWS (True Wireless)",
        "anc": "ENC (Environmental Noise Cancellation)",
        "battery_total_hours": 36,
        "earbuds_battery_hours": 8,
        "charging_case": "USB-C",
        "features": ["Low latency mode", "Touch controls", "IPX4 sweat resistant"],
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "best_value": true,
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440436',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440310',
    'TV Wall Mount Bracket (26-55" Full Motion)',
    'tv-wall-mount-bracket-26-55-full-motion',
    'Heavy-duty full motion TV wall mount for 26-55 inch TVs. Tilts, swivels, and extends up to 400mm from wall. Supports up to 35kg. VESA compatible (100x100 to 400x400). Includes all mounting hardware and spirit level.',
    2500,
    15,
    'piece',
    'SD-MNT-FULL55',
    true,
    ARRAY['tv_mount', 'wall_bracket', 'full_motion', 'diy'],
    '{
        "size_range": "26-55 inch",
        "max_weight_kg": 35,
        "vesa_compatibility": "100x100 to 400x400",
        "movement": ["Tilt +/-15°", "Swivel 180°", "Extend 50-400mm"],
        "included": ["Mounting hardware", "Spirit level", "User manual"],
        "warranty_months": 12
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "often_bought_with": ["TV"]
    }'::JSONB
);

-- ------------------------------------------------------------
-- 6. SAMPLE CUSTOMERS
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
    '550e8400-e29b-41d4-a716-446655440612',
    '550e8400-e29b-41d4-a716-446655440004',
    'Daniel Kipchoge',
    '+254722777888',
    'd.kipchoge@gmail.com',
    'Ngong Road, Near Adams Arcade',
    'Nairobi',
    ARRAY['repeat_customer', 'tech_enthusiast'],
    NOW(),
    '{
        "orders_count": 4,
        "total_spent_kes": 127000,
        "preferred_branch": "CBD",
        "interests": ["smartphones", "accessories", "smart_home"],
        "source": "Instagram"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440613',
    '550e8400-e29b-41d4-a716-446655440004',
    'Grace Muthoni',
    '+254733999000',
    'grace.muthoni@yahoo.com',
    'Thika Road, Garden City area',
    'Nairobi',
    ARRAY['new_customer', 'budget_conscious'],
    NOW(),
    '{
        "orders_count": 0,
        "interested_in": ["smartphone", "screen_protector", "case"],
        "budget_range": "KES 30,000-40,000",
        "source": "Google"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440614',
    '550e8400-e29b-41d4-a716-446655440004',
    'Collins Otieno',
    '+254711333444',
    'c.otieno@outlook.co.ke',
    'Kisumu, Oginga Odinga Street',
    'Kisumu',
    ARRAY['upcountry', 'delivery_customer'],
    NOW(),
    '{
        "orders_count": 1,
        "total_spent_kes": 8500,
        "preferred_branch": "Westlands (for delivery)",
        "interests": ["bluetooth_speakers", "power_banks"],
        "source": "Facebook",
        "delivery_preference": "Nationwide courier"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 7. SAMPLE MESSAGES (Product inquiry + order flow)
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
    '550e8400-e29b-41d4-a716-446655440716',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440613',
    'whatsapp',
    'incoming',
    'Hi! I need a new phone. My budget is around 35k. What do you recommend? I take a lot of photos and need good battery life.',
    'customer',
    NOW() - INTERVAL '4 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440717',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440613',
    'whatsapp',
    'outgoing',
    'Hello Grace! Great budget — we have some excellent options for photography lovers in that range! 📸

My top 2 recommendations:

**1. Xiaomi Redmi Note 13 Pro (256GB) — KES 34,999** ⭐ BEST VALUE
- 200MP main camera (incredible detail!)
- 5100mAh battery (lasts 1.5+ days)
- 67W fast charging (0-50% in 15 min)
- 8GB RAM, 256GB storage
- 6.67" AMOLED display

**2. Samsung Galaxy A54 5G (128GB) — KES 42,999** (on sale from 47,999)
- 50MP triple camera with OIS
- 5000mAh battery
- 4 years of OS updates
- 5G ready
- Water resistant (IP67)

For photography, the **Redmi Note 13 Pro wins** with that 200MP sensor — it\'s genuinely impressive. Plus 256GB means tons of storage for photos.

Both come with:
✅ 1-year warranty
✅ Free screen protector
✅ Free delivery in Nairobi

Would you like to see sample photos from the 200MP camera? Or shall I reserve one for you?',
    'ai_assistant',
    NOW() - INTERVAL '3 hours 50 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440718',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440613',
    'whatsapp',
    'incoming',
    'The Redmi sounds perfect! I\'ll take it. Can I also get a case and screen protector? And how soon can I get it delivered to Thika Road?',
    'customer',
    NOW() - INTERVAL '3 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440719',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440613',
    'whatsapp',
    'outgoing',
    'Excellent choice Grace! 🎉 Let me set that up for you.

**Your order:**
📱 Xiaomi Redmi Note 13 Pro (256GB) — KES 34,999
🛡️ Heavy Duty Armor Case — KES 800
🖥️ Tempered Glass Screen Protector — KES 500
🚚 **FREE delivery** (order above KES 5,000)

**Total: KES 36,299**

Delivery to Thika Road: **Same-day delivery if you order before 3 PM!** We deliver via our courier partner — you\'ll get a tracking link.

To confirm your order, please reply with:
1. **Full name** for delivery
2. **Exact address** (building, estate, landmark)
3. **Preferred delivery time** (10-1 PM / 1-4 PM / 4-7 PM)

Payment via M-Pesa:
**Paybill: 247247**
**Account: NEHUB**

Or you can pay on delivery (small KES 500 verification deposit required).

I\'ll hold the phone for you for 2 hours. Let me know! 😊',
    'ai_assistant',
    NOW() - INTERVAL '2 hours 45 minutes',
    '{
        "order_summary": {
            "items": [
                {"name": "Xiaomi Redmi Note 13 Pro", "price_kes": 34999},
                {"name": "Heavy Duty Case", "price_kes": 800},
                {"name": "Screen Protector", "price_kes": 500}
            ],
            "total_kes": 36299,
            "delivery": "free"
        }
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440720',
    '550e8400-e29b-41d4-a716-446655440004',
    '550e8400-e29b-41d4-a716-446655440613',
    'whatsapp',
    'incoming',
    'Great! I\'m Grace Muthoni, Garden City area near Thika Road Mall. 1-4 PM works for me. I\'ll pay via M-Pesa now. Asante sana!',
    'customer',
    NOW() - INTERVAL '2 hours',
    '{
        "order_status": "confirmed_pending_payment",
        "delivery_address": "Garden City area, near Thika Road Mall",
        "delivery_name": "Grace Muthoni",
        "delivery_time": "13:00-16:00"
    }'::JSONB
);

COMMIT;

-- ============================================================
-- Template loaded successfully!
-- Business: Nairobi Electronics Hub
-- Products: 14 | Categories: 4 | Customers: 3 | Messages: 5
-- ============================================================
