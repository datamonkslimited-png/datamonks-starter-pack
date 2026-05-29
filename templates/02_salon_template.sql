-- ============================================================
-- DataMonks AI Business Assistant Platform
-- Template 02: Salon / Spa
-- Business: Tausi Salon & Spa
-- Location: Westlands, Nairobi, Kenya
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
    '550e8400-e29b-41d4-a716-446655440002',
    'Tausi Salon & Spa',
    'tausi-salon-spa',
    'salon',
    'Premium hair salon and day spa in Westlands Nairobi. Specializing in protective styling, natural hair care, braids, locs, and rejuvenating spa treatments. Tausi means "peacock" — come spread your feathers!',
    '+254723456789',
    'bookings@tausisalon.co.ke',
    'https://tausisalon.co.ke',
    'KES',
    'Africa/Nairobi',
    'Kenya',
    'Nairobi',
    'Sarit Centre, 2nd Floor, Westlands',
    'https://cdn.datamonks.io/logos/tausi-salon.png',
    true,
    'premium',
    NOW(),
    NOW(),
    '{
        "social_media": {"instagram": "@tausi_salon", "tiktok": "@tausisalon", "facebook": "TausiSalonSpa"},
        "tax_pin": "P052345678Y",
        "business_hours": {"mon_sat": "08:00-20:00", "sun": "10:00-17:00"},
        "booking": {"advance_booking_hours": 2, "max_future_days": 30, "deposit_required": false},
        "mpesa_paybill": "522522",
        "mpesa_account": "TausiSalon",
        "specialties": ["box_braids", "locs", "natural_hair", "spa_treatments"],
        "amenities": ["free_wifi", "complimentary_coffee", "parking_validation", "kids_corner"],
        "stylist_count": 8,
        "languages": ["English", "Swahili", "Sheng"],
        "cancellation_policy": "Free cancellation up to 4 hours before appointment"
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
    '550e8400-e29b-41d4-a716-446655440102',
    '550e8400-e29b-41d4-a716-446655440002',
    'Patricia Njeri',
    'patricia@tausisalon.co.ke',
    '+254723456789',
    'owner',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6G',
    true,
    NOW(),
    NOW(),
    NOW(),
    '{
        "whatsapp_business": true,
        "notifications": {"bookings": true, "reviews": true, " cancellations": true},
        "role_description": "Owner & Lead Stylist"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 3. BRANCHES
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
) VALUES (
    '550e8400-e29b-41d4-a716-446655440203',
    '550e8400-e29b-41d4-a716-446655440002',
    'Tausi Westlands',
    'Sarit Centre, 2nd Floor, Shop 234, Westlands',
    'Nairobi',
    '+254723456790',
    'westlands@tausisalon.co.ke',
    ST_SetSRID(ST_MakePoint(36.8024, -1.2685), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_sat": "08:00-20:00", "sun": "10:00-17:00"},
        "facilities": ["hair_station", "spa_room", "nail_bar", "wash_stations", "private_vip_room"],
        "manager": "Patricia Njeri",
        "stylist_count": 8,
        "parking": "Sarit Centre parking (validated for 3 hours)"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 4. SERVICE CATEGORIES (Salons have services, not products)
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
    '550e8400-e29b-41d4-a716-446655440303',
    '550e8400-e29b-41d4-a716-446655440002',
    'Hair Services',
    'hair-services',
    'Braiding, protective styling, locs maintenance, coloring, treatments, and all hair care services',
    1,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440304',
    '550e8400-e29b-41d4-a716-446655440002',
    'Spa Services',
    'spa-services',
    'Massage therapy, facials, manicure, pedicure, waxing, and relaxation treatments',
    2,
    true,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 5. SERVICES (10+ services with duration, pricing tiers, descriptions)
-- ------------------------------------------------------------
INSERT INTO services (
    id,
    tenant_id,
    category_id,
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
-- HAIR SERVICES
(
    '550e8400-e29b-41d4-a716-446655440505',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440303',
    'Box Braids',
    'box-braids',
    'Neat, long-lasting box braids using premium X-pression hair. Includes wash, deep condition, and edge styling. Perfect protective style that lasts 4-6 weeks.',
    2500,
    240,
    true,
    ARRAY['braids', 'protective_style', 'long lasting'],
    '{
        "pricing_tiers": [
            {"hair_length": "Short (bob/shoulder)", "price_kes": 2000, "duration_min": 180},
            {"hair_length": "Medium (mid-back)", "price_kes": 2500, "duration_min": 240},
            {"hair_length": "Long (waist)", "price_kes": 3000, "duration_min": 300},
            {"hair_length": "Extra Long (hip)", "price_kes": 3500, "duration_min": 360}
        ],
        "includes": ["hair_wash", "deep_condition", "braiding_hair", "edge_styling"],
        "hair_brand": "X-pression Ultra Braid",
        "lasts": "4-6 weeks",
        "suitable_for": "All hair types",
        "addon_knotless": "Add KES 500 for knotless braids"
    }'::JSONB,
    NOW(),
    '{
        "popular": true,
        "top_booked": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440506',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440303',
    'Locs Retwist',
    'locs-retwist',
    'Professional retwist and maintenance for starter, mature, and sister locs. Includes wash, scalp treatment, retwist, and style. Our loc specialists have 10+ years experience.',
    1500,
    120,
    true,
    ARRAY['locs', 'retwist', 'maintenance', 'natural_hair'],
    '{
        "pricing_tiers": [
            {"loc_stage": "Starter locs", "price_kes": 1200, "duration_min": 90},
            {"loc_stage": "Mature locs (retwist only)", "price_kes": 1500, "duration_min": 120},
            {"loc_stage": "Mature locs (retwist + style)", "price_kes": 1800, "duration_min": 150},
            {"loc_stage": "Sister locs", "price_kes": 2000, "duration_min": 180}
        ],
        "includes": ["hair_wash", "scalp_treatment", "retwist", "oil_massage"],
        "recommended_every": "4-6 weeks",
        "suitable_for": "All loc types"
    }'::JSONB,
    NOW(),
    '{
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440507',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440303',
    'Wash & Blowdry',
    'wash-blowdry',
    'Relaxing hair wash with premium sulfate-free products, deep conditioning treatment, and professional blowdry. Leaves hair soft, shiny, and manageable.',
    800,
    60,
    true,
    ARRAY['wash', 'blowdry', 'basic', 'quick'],
    '{
        "pricing_tiers": [
            {"hair_length": "Short", "price_kes": 600, "duration_min": 45},
            {"hair_length": "Medium", "price_kes": 800, "duration_min": 60},
            {"hair_length": "Long", "price_kes": 1000, "duration_min": 75}
        ],
        "includes": ["shampoo", "deep_condition", "blowdry", "light_styling"],
        "products": "Shea Moisture, Cantu, or Mizani",
        "addon_flat_iron": "Add KES 300 for flat iron"
    }'::JSONB,
    NOW(),
    '{
        "quick_service": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440508',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440303',
    'Hair Coloring',
    'hair-coloring',
    'Professional hair coloring using premium ammonia-free dyes. Full color, highlights, balayage, or root touch-up. Includes consultation to find your perfect shade.',
    3500,
    150,
    true,
    ARRAY['color', 'highlights', 'balayage', 'premium'],
    '{
        "pricing_tiers": [
            {"service": "Root touch-up", "price_kes": 2000, "duration_min": 90},
            {"service": "Full color", "price_kes": 3500, "duration_min": 150},
            {"service": "Highlights (partial)", "price_kes": 3000, "duration_min": 120},
            {"service": "Highlights (full)", "price_kes": 4500, "duration_min": 180},
            {"service": "Balayage", "price_kes": 5500, "duration_min": 210}
        ],
        "includes": ["color_consultation", "color_application", "conditioning_treatment"],
        "brands": ["Wella", "Schwarzkopf", "Loreal Professionnel"],
        "consultation_required": true
    }'::JSONB,
    NOW(),
    '{
        "consultation_required": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440509',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440303',
    'Hair Treatment',
    'hair-treatment',
    'Intensive hair treatment for damaged, dry, or breaking hair. Options include protein treatment, hot oil treatment, keratin treatment, and steam hydration. Restores health and shine.',
    1200,
    60,
    true,
    ARRAY['treatment', 'repair', 'restorative', 'healthy_hair'],
    '{
        "treatment_types": [
            {"name": "Protein Treatment", "price_kes": 1000, "duration_min": 45},
            {"name": "Hot Oil Treatment", "price_kes": 800, "duration_min": 45},
            {"name": "Deep Conditioning", "price_kes": 600, "duration_min": 30},
            {"name": "Keratin Treatment", "price_kes": 3500, "duration_min": 120},
            {"name": "Steam Hydration", "price_kes": 1200, "duration_min": 60}
        ],
        "includes": ["scalp_massage", "steam_treatment", "rinse"],
        "recommended": "Monthly for healthy hair"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
-- SPA SERVICES
(
    '550e8400-e29b-41d4-a716-446655440510',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Deep Tissue Massage',
    'deep-tissue-massage',
    'Intensive deep tissue massage targeting chronic muscle tension and knots. Uses firm pressure and slow strokes to reach deeper layers. Perfect for stress relief and muscle recovery.',
    3000,
    60,
    true,
    ARRAY['massage', 'deep_tissue', 'relaxation', 'therapeutic'],
    '{
        "pricing_tiers": [
            {"duration": "30 min (express)", "price_kes": 1800},
            {"duration": "60 min (standard)", "price_kes": 3000},
            {"duration": "90 min (deluxe)", "price_kes": 4200}
        ],
        "includes": ["aromatherapy_oils", "hot_towel_treatment", "herbal_tea_after"],
        "pressure": "Firm to deep",
        "suitable_for": "Chronic tension, athletes, desk workers"
    }'::JSONB,
    NOW(),
    '{
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440511',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Classic Manicure',
    'classic-manicure',
    'Shape, cuticle care, hand massage, and polish application. Choose from over 200 nail polish colors including gel and regular polish.',
    800,
    45,
    true,
    ARRAY['manicure', 'nails', 'hands', 'quick'],
    '{
        "pricing_tiers": [
            {"type": "Regular polish", "price_kes": 800, "duration_min": 45},
            {"type": "Gel polish", "price_kes": 1200, "duration_min": 60},
            {"type": "French manicure", "price_kes": 1000, "duration_min": 50},
            {"type": "Nail art (per nail)", "price_kes": 100, "duration_min": 15}
        ],
        "includes": ["nail_shape", "cuticle_care", "hand_massage", "polish"],
        "gel_last": "2-3 weeks"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440512',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Spa Pedicure',
    'spa-pedicure',
    'Luxury pedicure with foot soak, exfoliation, callus removal, foot massage, and polish. Includes paraffin wax treatment for extra soft feet.',
    1500,
    60,
    true,
    ARRAY['pedicure', 'feet', 'spa', 'luxury'],
    '{
        "pricing_tiers": [
            {"type": "Regular pedicure", "price_kes": 1000, "duration_min": 45},
            {"type": "Spa pedicure", "price_kes": 1500, "duration_min": 60},
            {"type": "Deluxe pedicure (with paraffin)", "price_kes": 2000, "duration_min": 75}
        ],
        "includes": ["foot_soak", "exfoliation", "callus_removal", "foot_massage", "polish", "paraffin_wax"],
        "recommended_every": "3-4 weeks"
    }'::JSONB,
    NOW(),
    '{
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440513',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Hydrating Facial',
    'hydrating-facial',
    'Deep cleansing facial customized to your skin type. Includes steam, extraction, mask, and hydration. Leaves skin glowing and refreshed.',
    2500,
    60,
    true,
    ARRAY['facial', 'skincare', 'glow', 'cleansing'],
    '{
        "facial_types": [
            {"name": "Express Facial (30 min)", "price_kes": 1500},
            {"name": "Classic Facial (60 min)", "price_kes": 2500},
            {"name": "Anti-aging Facial (75 min)", "price_kes": 3500},
            {"name": "Acne Treatment Facial (60 min)", "price_kes": 2800}
        ],
        "includes": ["skin_analysis", "deep_cleanse", "steam", "extraction", "mask", "moisturizer"],
        "products": "Dermalogica, Clinique, or Image Skincare",
        "recommended_every": "Monthly"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440514',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Full Body Waxing',
    'full-body-waxing',
    'Professional waxing services using premium warm wax. All body areas available. Hygienic, disposable materials only. Experienced technicians ensure minimal discomfort.',
    3000,
    90,
    true,
    ARRAY['waxing', 'hair_removal', 'body'],
    '{
        "pricing_per_area": [
            {"area": "Underarms", "price_kes": 400, "duration_min": 15},
            {"area": "Half legs", "price_kes": 800, "duration_min": 30},
            {"area": "Full legs", "price_kes": 1200, "duration_min": 45},
            {"area": "Bikini line", "price_kes": 600, "duration_min": 20},
            {"area": "Brazilian", "price_kes": 1200, "duration_min": 30},
            {"area": "Full arms", "price_kes": 600, "duration_min": 20},
            {"area": "Full body (package)", "price_kes": 3000, "duration_min": 90}
        ],
        "wax_type": "Premium warm wax",
        "lasts": "3-6 weeks",
        "note": "Please do not shave 2 weeks before appointment"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440515',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440304',
    'Cornrows / Straight Backs',
    'cornrows',
    'Clean, neat cornrows (straight backs) in various patterns. Great protective style that lasts 2-3 weeks. Can add extensions for length and volume.',
    800,
    60,
    true,
    ARRAY['cornrows', 'braids', 'protective_style', 'quick'],
    '{
        "pricing_tiers": [
            {"style": "Natural hair only", "price_kes": 600, "duration_min": 45},
            {"style": "With extensions (short)", "price_kes": 800, "duration_min": 60},
            {"style": "With extensions (long)", "price_kes": 1000, "duration_min": 75},
            {"style": "Intricate patterns", "price_kes": 1200, "duration_min": 90}
        ],
        "includes": ["hair_wash", "scalp_oil", "braiding"],
        "lasts": "2-3 weeks",
        "suitable_for": "All ages including children"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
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
    '550e8400-e29b-41d4-a716-446655440604',
    '550e8400-e29b-41d4-a716-446655440002',
    'Faith Achieng',
    '+254722333444',
    'faith.ach@gmail.com',
    'Riverside Drive, Near Junction Mall',
    'Nairobi',
    ARRAY['regular', 'braids_client', 'monthly_visit'],
    NOW(),
    '{
        "visits_count": 8,
        "favorite_services": ["Box Braids", "Wash & Blowdry"],
        "hair_type": "4C natural",
        "preferred_stylist": "Any",
        "last_visit": "2025-01-15",
        "notes": "Prefers knotless braids, medium length"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440605',
    '550e8400-e29b-41d4-a716-446655440002',
    'Kevin Mbugua',
    '+254744555666',
    'kmbugua@gmail.com',
    'Parklands, 4th Avenue',
    'Nairobi',
    ARRAY['new', 'locs', 'referred'],
    NOW(),
    '{
        "visits_count": 1,
        "hair_type": "Starter locs (3 months)",
        "referred_by": "Faith Achieng",
        "preferred_day": "Saturday",
        "notes": "First retwist experience"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440606',
    '550e8400-e29b-41d4-a716-446655440002',
    'Stacy Wanjiru',
    '+254799000111',
    'stacy.w@yahoo.com',
    'Lavington, James Gichuru Road',
    'Nairobi',
    ARRAY['vip', 'spa_regular', 'color_client'],
    NOW(),
    '{
        "visits_count": 15,
        "favorite_services": ["Deep Tissue Massage", "Hair Coloring", "Gel Manicure"],
        "hair_color_history": ["Burgundy", "Honey Blonde"],
        "preferred_stylist": "Patricia",
        "allergies": ["none_known"],
        "notes": "Likes to book Sunday afternoons"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 7. SAMPLE MESSAGES (Booking conversation with Sheng)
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
    '550e8400-e29b-41d4-a716-446655440706',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    'whatsapp',
    'incoming',
    'Niaje Tausi! 👋 Uko na slot ya box braids kesho afternoon? Nataka medium length, knotless style. Mimi huyo Faith, nakuja kila mwezi 😊',
    'customer',
    NOW() - INTERVAL '3 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440707',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    'whatsapp',
    'outgoing',
    'Niaje Faith! Sasa poa? 😄 Karibu sana mama! 

Yes, tunazo slots za kesho afternoon! 🙌 Medium knotless braids ni KES 3,000 (KES 2,500 + KES 500 for knotless style), na inachukua around 4 hours.

Available slots kesho (Saturday):
- 12:00 PM - 4:00 PM
- 1:00 PM - 5:00 PM
- 2:30 PM - 6:30 PM

Which slot works best for you? I can book it right now. Asante kwa kuja tena — wewe ni mteja wetu wa kila mwezi! 🌟',
    'ai_assistant',
    NOW() - INTERVAL '2 hours 50 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440708',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    'whatsapp',
    'incoming',
    'Perfect! Nifanye 1:00 PM. Nitakuja na wash kwanza ama mnawasha huko?',
    'customer',
    NOW() - INTERVAL '2 hours 30 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440709',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    'whatsapp',
    'outgoing',
    'Booked! ✅ 1:00 PM - 5:00 PM, Box Braids Medium Knotless — KES 3,000.

Usijali kuhusu wash — wash na deep condition ziko included kwa hiyo price! Tutawasha hapa, wewe kuja tu na natural hair yako. 

A few reminders:
- Come with your hair down (no ponytails/buns)
- If you have a preferred edge gel, feel free to bring it
- We have free WiFi and coffee while you wait ☕

Cancelation ni free hadi 4 hours before appointment. 

See you tomorrow Faith! Asante sana 🙏✨

Pay via M-Pesa: Buy Goods Till 522522',
    'ai_assistant',
    NOW() - INTERVAL '2 hours 15 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440710',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    'whatsapp',
    'incoming',
    'Asante sana! Nimeconfirm. Na M-Pesa tutalipia after service? Niko sawa na hiyo. See you kesho! 💕',
    'customer',
    NOW() - INTERVAL '2 hours',
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 8. SAMPLE BOOKINGS (3 with different statuses)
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
    '550e8400-e29b-41d4-a716-446655440803',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440604',
    '550e8400-e29b-41d4-a716-446655440505',
    '550e8400-e29b-41d4-a716-446655440203',
    'confirmed',
    NOW() + INTERVAL '1 day 13 hours',
    240,
    'Box braids medium knotless. Faith is a regular — prefers Patricia or Grace. Bring X-pression color 1B.',
    NOW(),
    NOW(),
    '{
        "stylist_assigned": "Grace",
        "hair_color": "1B",
        "price_kes": 3000,
        "deposit_paid": 0,
        "reminder_sent": false
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440804',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440605',
    '550e8400-e29b-41d4-a716-446655440506',
    '550e8400-e29b-41d4-a716-446655440203',
    'pending',
    NOW() + INTERVAL '3 days 10 hours',
    120,
    'Starter locs retwist. First time at Tausi. Referred by Faith. Needs gentle handling — nervous about pain.',
    NOW(),
    NOW(),
    '{
        "stylist_assigned": "Patricia",
        "price_kes": 1200,
        "deposit_paid": 0,
        "reminder_sent": false,
        "first_timer": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440805',
    '550e8400-e29b-41d4-a716-446655440002',
    '550e8400-e29b-41d4-a716-446655440606',
    '550e8400-e29b-41d4-a716-446655440508',
    '550e8400-e29b-41d4-a716-446655440203',
    'completed',
    NOW() - INTERVAL '5 days',
    180,
    'Full highlights — honey blonde on burgundy base. Color consultation done. Used Wella Koleston. Results were stunning!',
    NOW() - INTERVAL '7 days',
    NOW() - INTERVAL '5 days',
    '{
        "stylist_assigned": "Patricia",
        "price_kes": 4500,
        "paid_in_full": true,
        "products_used": ["Wella Koleston", "Olaplex"],
        "next_visit_recommended": "Root touch-up in 6-8 weeks",
        "rating": 5,
        "review": "Patricia never disappoints! The highlights are FIRE 🔥"
    }'::JSONB
);

COMMIT;

-- ============================================================
-- Template loaded successfully!
-- Business: Tausi Salon & Spa
-- Services: 11 | Customers: 3 | Messages: 5 | Bookings: 3
-- ============================================================
