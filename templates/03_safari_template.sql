-- ============================================================
-- DataMonks AI Business Assistant Platform
-- Template 03: Safari / Travel Company
-- Business: Hemingways African Safaris
-- Location: Karen, Nairobi, Kenya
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
    '550e8400-e29b-41d4-a716-446655440003',
    'Hemingways African Safaris',
    'hemingways-african-safaris',
    'travel',
    'Luxury safari and travel company curating unforgettable African experiences. From the Maasai Mara wildebeest migration to Diani beach escapes, we craft bespoke journeys that connect travelers with the soul of Africa. ATTA member, KATO bonded.',
    '+254720987654',
    'safaris@hemingwaysafrica.co.ke',
    'https://hemingwaysafrican-safaris.co.ke',
    'KES',
    'Africa/Nairobi',
    'Kenya',
    'Nairobi',
    'Hemingways House, Marula Lane, Karen, Nairobi',
    'https://cdn.datamonks.io/logos/hemingways-safaris.png',
    true,
    'premium',
    NOW(),
    NOW(),
    '{
        "social_media": {"instagram": "@hemingwaysafaris", "facebook": "HemingwaysAfricanSafaris", "tripadvisor": "Hemingways-Safaris"},
        "tax_pin": "P059876543Z",
        "business_hours": {"mon_fri": "08:00-18:00", "sat": "09:00-14:00", "sun": "closed"},
        "memberships": ["ATTA", "KATO", "ATA"],
        "bonded": true,
        "license": "KATO-B0123",
        "specialties": ["luxury_safaris", "family_safaris", "honeymoon", "photography_safaris", "conservation_experiences"],
        "coverage": ["Kenya", "Tanzania", "Uganda", "Rwanda"],
        "insurance": "Full travel insurance included",
        "cancellation_policy": "Full refund up to 30 days before departure",
        "languages": ["English", "Swahili", "French", "German"],
        "guides": "Professional KPSGA-certified guides"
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
    '550e8400-e29b-41d4-a716-446655440103',
    '550e8400-e29b-41d4-a716-446655440003',
    'Richard Hemingway',
    'richard@hemingwaysafrica.co.ke',
    '+254720987654',
    'owner',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6G',
    true,
    NOW(),
    NOW(),
    NOW(),
    '{
        "whatsapp_business": true,
        "title": "Founder & Lead Safari Designer",
        "experience_years": 22,
        "specialties": ["big_cat_tracking", "luxury_camps", "conservation"]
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
    '550e8400-e29b-41d4-a716-446655440204',
    '550e8400-e29b-41d4-a716-446655440003',
    'Karen Headquarters',
    'Hemingways House, Marula Lane, Karen',
    'Nairobi',
    '+254720987655',
    'info@hemingwaysafrica.co.ke',
    ST_SetSRID(ST_MakePoint(36.7148, -1.3350), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_fri": "08:00-18:00", "sat": "09:00-14:00"},
        "facilities": ["consultation_lounge", " safari_planning_suite", "gift_shop"],
        "manager": "Richard Hemingway",
        "nearest_landmark": "Karen Blixen Museum",
        "airport_transfer": "Complimentary from Jomo Kenyatta or Wilson Airport"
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
    '550e8400-e29b-41d4-a716-446655440305',
    '550e8400-e29b-41d4-a716-446655440003',
    'Safari Packages',
    'safari-packages',
    'Curated safari experiences from day trips to multi-week expeditions across East Africa',
    1,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440306',
    '550e8400-e29b-41d4-a716-446655440003',
    'Add-on Services',
    'add-on-services',
    'Enhance your safari with hot air balloon rides, bush dinners, cultural visits, and photography services',
    2,
    true,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 5. PRODUCTS (Safari packages with detailed attributes)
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
(
    '550e8400-e29b-41d4-a716-446655440412',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Maasai Mara 3-Day Classic',
    'maasai-mara-3-day-classic',
    'The ultimate Kenyan safari experience. 3 days / 2 nights in the world-famous Maasai Mara. Witness the Big Five, endless savannahs, and spectacular sunsets. Includes 4x4 game drives with expert guides, full-board accommodation at a luxury tented camp, and park fees.',
    85000,
    20,
    'package',
    'SF-MARA-3D-001',
    true,
    ARRAY['maasai_mara', 'big_five', 'classic', 'migration', 'luxury_camping'],
    '{
        "duration_days": 3,
        "nights": 2,
        "group_size": "2-6 people per vehicle",
        "includes": [
            "Return flights NBO-Mara (or road transfer)",
            "Full-board luxury tented camp",
            "4x4 Land Cruiser with pop-up roof",
            "Expert KPSGA-certified guide",
            "Park entrance fees",
            "2 game drives per day",
            "Sundowner experience",
            "Airport transfers in Nairobi"
        ],
        "accommodation": "Mara Serena or similar luxury tented camp",
        "best_time": "July-October (migration season)",
        "difficulty": "Easy - suitable for all ages",
        "starting_point": "Nairobi (Wilson Airport or hotel)",
        "child_policy": "Children 3-12 pay 75%, under 3 free",
        "solo_traveler_supplement": "KES 15,000"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 85000,
        "min_people": 1,
        "popular": true,
        "image_gallery": ["mara_sunrise.jpg", "lion_pride.jpg", "luxury_camp.jpg"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440413',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Amboseli 2-Day Elephant Expedition',
    'amboseli-2-day-elephant-expedition',
    'Get up close with giant elephant herds against the stunning backdrop of Mount Kilimanjaro. 2 days / 1 night in Amboseli National Park, home to over 1,500 elephants. Includes game drives, visit to Observation Hill, and Maasai village cultural experience.',
    52000,
    15,
    'package',
    'SF-AMBO-2D-001',
    true,
    ARRAY['amboseli', 'elephants', 'kilimanjaro', 'photography', 'cultural'],
    '{
        "duration_days": 2,
        "nights": 1,
        "group_size": "2-6 people per vehicle",
        "includes": [
            "Road transfer from Nairobi (4 hours)",
            "Full-board lodge accommodation",
            "4x4 Land Cruiser game drives",
            "Expert guide",
            "Park entrance fees",
            "Observation Hill visit",
            "Maasai village visit",
            "Bush breakfast"
        ],
        "accommodation": "Ol Tukai Lodge or Amboseli Serena",
        "best_time": "Year-round, best Jan-March & June-October",
        "highlight": "Elephant herds with Kilimanjaro backdrop",
        "photography": "Excellent for photographers - bring telephoto lens",
        "starting_point": "Nairobi hotel/airport",
        "child_policy": "Children 3-12 pay 75%"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 52000,
        "popular": true,
        "photography_focused": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440414',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Diani Beach 4-Day Coastal Escape',
    'diani-beach-4-day-coastal-escape',
    'Pure relaxation on Kenya\'s most beautiful beach. 4 days / 3 nights at a luxury beachfront resort in Diani. White sand, turquoise water, and Swahili culture. Includes snorkeling trip to Kisite Marine Park, visit to Shimba Hills, and a sunset dhow cruise.',
    68000,
    12,
    'package',
    'SF-DIANI-4D-001',
    true,
    ARRAY['diani', 'beach', 'coastal', 'relaxation', 'snorkeling', 'honeymoon'],
    '{
        "duration_days": 4,
        "nights": 3,
        "group_size": "Flexible",
        "includes": [
            "Return flights NBO-Ukunda",
            "Luxury beachfront resort (half-board)",
            "Snorkeling trip to Kisite Marine Park",
            "Shimba Hills National Reserve visit",
            "Sunset dhow cruise",
            "Airport transfers",
            "Beach activities (kayak, paddleboard)"
        ],
        "accommodation": "The Sands at Nomad or similar",
        "best_time": "November-March (warmest, clearest water)",
        "activities": ["Snorkeling", "Dhow cruise", "Shimba Hills", "Colobus Trust visit"],
        "starting_point": "Nairobi",
        "child_policy": "Family-friendly, kids club available"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 68000,
        "popular_for_honeymoon": true,
        "beach_focused": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440415',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Tsavo East & West Combo 4-Day',
    'tsavo-east-west-combo-4-day',
    'Explore Kenya\'s largest national park across both sections. 4 days / 3 nights covering Tsavo East (famous for red elephants) and Tsavo West (Mzima Springs, rhino sanctuary). Diverse landscapes from savannah to volcanic cones.',
    72000,
    10,
    'package',
    'SF-TSAVO-4D-001',
    true,
    ARRAY['tsavo', 'red_elephants', 'rhino', 'combo', 'adventure'],
    '{
        "duration_days": 4,
        "nights": 3,
        "group_size": "2-6 per vehicle",
        "includes": [
            "Road transfer from Nairobi",
            "2 nights Tsavo East lodge + 1 night Tsavo West",
            "Full-board throughout",
            "4x4 game drives in both parks",
            "Mzima Springs underwater hippo viewing",
            "Ngulia Rhino Sanctuary visit",
            "Park fees for both parks",
            "Expert guide"
        ],
        "accommodation": "Voi Safari Lodge (East) + Kilaguni Serena (West)",
        "best_time": "June-October",
        "highlight": "Red dust elephants, Mzima Springs, diverse landscapes",
        "starting_point": "Nairobi"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 72000,
        "adventure_level": "Moderate"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440416',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Mount Kenya Trek 5-Day Adventure',
    'mount-kenya-trek-5-day',
    'Summit Africa\'s second-highest peak via the scenic Sirimon route. 5 days / 4 nights trekking through diverse ecosystems — bamboo forests, moorlands, and alpine zones. Reach Point Lenana (4,985m) for a spectacular sunrise.',
    65000,
    8,
    'package',
    'SF-MK-5D-001',
    true,
    ARRAY['mount_kenya', 'trekking', 'adventure', 'hiking', 'summit'],
    '{
        "duration_days": 5,
        "nights": 4,
        "group_size": "4-12 trekkers",
        "max_altitude_m": 4985,
        "includes": [
            "Return transfer from Nairobi",
            "Mountain hut accommodation",
            "All meals during trek",
            "Professional mountain guide",
            "Porters (2 per person)",
            "Cook",
            "Park entrance fees",
            "Rescue insurance",
            "Trekking poles (provided)"
        ],
        "difficulty": "Moderate to challenging",
        "fitness_level": "Good fitness required",
        "best_time": "January-March, July-October",
        "accommodation": "Mountain huts (Old Moses, Shiptons)",
        "gear_needed": ["Warm layers", "Hiking boots", "Sleeping bag", "Waterproof jacket"],
        "starting_point": "Nanyuki (transfer from Nairobi)"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 65000,
        "adventure_focused": true,
        "fitness_required": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440417',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Samburu Luxury 3-Day',
    'samburu-luxury-3-day',
    'Discover the wild north in luxury. 3 days / 2 nights in Samburu National Reserve, home to the Special Five: Grevy\'s zebra, reticulated giraffe, Somali ostrich, gerenuk, and Beisa oryx. Stay at an ultra-luxury lodge on the Ewaso Nyiro River.',
    120000,
    6,
    'package',
    'SF-SAMB-3D-001',
    true,
    ARRAY['samburu', 'luxury', 'special_five', 'exclusive', 'river_lodge'],
    '{
        "duration_days": 3,
        "nights": 2,
        "group_size": "Max 6 per vehicle",
        "includes": [
            "Return flights NBO-Samburu",
            "Ultra-luxury lodge (all-inclusive)",
            "Private 4x4 vehicle",
            "Expert Samburu guide",
            "Park fees",
            "Bush walks",
            "Sundowner",
            "Visit to Samburu village",
            "Spa credit: KES 5,000"
        ],
        "accommodation": "Elephant Bedroom Camp or Sasaab",
        "best_time": "June-October, December-March",
        "special_five": ["Grevy zebra", "Reticulated giraffe", "Somali ostrich", "Gerenuk", "Beisa oryx"],
        "luxury_level": "Ultra-luxury",
        "starting_point": "Nairobi"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 120000,
        "luxury": true,
        "exclusive": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440418',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Lake Nakuru Day Trip',
    'lake-nakuru-day-trip',
    'Full-day excursion to Lake Nakuru National Park, famous for flamingos, rhinos, and tree-climbing lions. Perfect for those short on time. Depart Nairobi at 6 AM, return by 7 PM. Packed lunch by the lake.',
    18500,
    30,
    'package',
    'SF-NKRU-1D-001',
    true,
    ARRAY['lake_nakuru', 'day_trip', 'flamingos', 'rhinos', 'budget_friendly'],
    '{
        "duration_days": 1,
        "group_size": "6-7 per van",
        "includes": [
            "Return road transfer from Nairobi",
            "Park entrance fees",
            "Packed lunch",
            "Bottled water",
            "Expert guide",
            "Game drives"
        ],
        "highlight": "Flamingo flocks, white & black rhinos, tree-climbing lions",
        "best_time": "Year-round",
        "distance_from_nairobi": "160km (2.5 hours)",
        "departure_time": "06:00 AM from Nairobi hotel",
        "return_time": "19:00 PM"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 18500,
        "budget_friendly": true,
        "popular_for_locals": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440419',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Flying Safari 7-Day Grand Tour',
    'flying-safari-7-day-grand-tour',
    'The ultimate flying safari covering Kenya\'s best parks without long drives. 7 days / 6 nights visiting Amboseli, Samburu, and Maasai Mara by light aircraft. Stay at luxury lodges throughout. Includes guided walks, night drives, and cultural visits.',
    285000,
    5,
    'package',
    'SF-FLY-7D-001',
    true,
    ARRAY['flying_safari', 'grand_tour', 'multi_park', 'luxury', 'light_aircraft'],
    '{
        "duration_days": 7,
        "nights": 6,
        "group_size": "Max 6",
        "includes": [
            "All domestic flights (light aircraft)",
            "Ultra-luxury lodges throughout",
            "All meals and drinks",
            "Private 4x4 vehicle at each park",
            "Expert guides at each location",
            "All park fees",
            "Guided bush walks",
            "Night drives (where permitted)",
            "Airport transfers",
            "Travel insurance"
        ],
        "accommodation": "Premium lodges: Tortilis (Amboseli), Sasaab (Samburu), Angama (Mara)",
        "best_time": "July-October",
        "route": "Nairobi → Amboseli (2 nights) → Samburu (2 nights) → Maasai Mara (2 nights) → Nairobi",
        "luxury_level": "Ultra-luxury",
        "starting_point": "Nairobi"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person": 285000,
        "flagship_package": true,
        "luxury": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440420',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Family Safari Adventure 5-Day',
    'family-safari-adventure-5-day',
    'Designed for families with children. 5 days / 4 nights combining the Maasai Mara with fun, educational activities for kids. Child-friendly lodges with pools, kids safari programs, and Maasai warrior training. Creates memories that last a lifetime.',
    145000,
    8,
    'package',
    'SF-FAM-5D-001',
    true,
    ARRAY['family', 'kids', 'educational', 'maasai_mara', 'child_friendly'],
    '{
        "duration_days": 5,
        "nights": 4,
        "group_size": "Families of 3-6",
        "children_age": "Recommended 4-16 years",
        "includes": [
            "Return flights or road transfer",
            "Family-friendly luxury camp",
            "4x4 Land Cruiser",
            "Expert family guide",
            "Park fees",
            "Kids safari program",
            "Maasai warrior training for kids",
            "Bush treasure hunt",
            "Evening storytelling at campfire",
            "Babysitting service (2 hours/day)"
        ],
        "accommodation": "Mara Bush Houses or Kicheche Mara Camp",
        "best_time": "School holidays (April, August, December)",
        "family_discount": "Children under 12: 50% off",
        "activities_for_kids": ["Junior ranger program", "Animal tracking", "Beading workshop", "Camping basics"]
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_person_adult": 145000,
        "family_focused": true,
        "educational": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440421',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440305',
    'Honeymoon Safari 6-Day Romantic Escape',
    'honeymoon-safari-6-day',
    'The perfect beginning to your forever. 6 days / 5 nights of romance and wildlife. Private vehicle, luxury lodges with honeymoon suites, candlelit bush dinners, couples spa treatments, and a hot air balloon ride over the Mara at sunrise.',
    245000,
    4,
    'package',
    'SF-HM-6D-001',
    true,
    ARRAY['honeymoon', 'romantic', 'luxury', 'private', 'couples', 'mara'],
    '{
        "duration_days": 6,
        "nights": 5,
        "group_size": "Couple (private everything)",
        "includes": [
            "Return flights NBO-Mara",
            "Honeymoon suite at luxury lodge",
            "Private 4x4 vehicle",
            "Dedicated guide",
            "Hot air balloon safari (KES 55,000 value)",
            "Candlelit bush dinner",
            "Couples massage (60 min)",
            "Champagne sundowner",
            "Private breakfast in the bush",
            "All park fees",
            "Airport transfers"
        ],
        "accommodation": "Angama Mara or Mara Plains Camp (honeymoon tent)",
        "best_time": "Year-round (book 3+ months ahead)",
        "romantic_extras": ["Flower petal turndown", "Champagne on arrival", "Private deck dining"],
        "special_offer": "Complimentary night at Hemingways Nairobi on return"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "price_per_couple": 245000,
        "honeymoon": true,
        "most_romantic": true
    }'::JSONB
);

-- ------------------------------------------------------------
-- 6. ADD-ON SERVICES (Linked to add-on category)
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
(
    '550e8400-e29b-41d4-a716-446655440516',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440306',
    'Hot Air Balloon Safari',
    'hot-air-balloon-safari',
    'Soar over the Maasai Mara at sunrise in a hot air balloon. Drift silently over herds of wildebeest, elephants, and giraffes. Champagne breakfast in the bush upon landing. The most magical safari experience.',
    55000,
    180,
    true,
    ARRAY['balloon', 'mara', 'sunrise', 'luxury', 'bucket_list'],
    '{
        "location": "Maasai Mara only",
        "includes": ["Balloon flight (1 hour)", "Champagne bush breakfast", "Flight certificate"],
        "best_time": "Year-round, weather dependent",
        "pickup": "05:00 AM from camp",
        "capacity": "16 passengers per balloon",
        "notes": "Must be booked in advance, often sells out"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440517',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440306',
    'Professional Safari Photography Guide',
    'professional-photography-guide',
    'Dedicated photography guide with specialized vehicle (lowered sides, bean bags, charging ports). Perfect for serious photographers. Guide has wildlife photography awards and knows the best angles and lighting.',
    35000,
    480,
    true,
    ARRAY['photography', 'professional', 'wildlife', 'specialist_guide'],
    '{
        "includes": ["Specialized photography vehicle", "Professional photographer guide", "Memory card (64GB)", "Lens cleaning kit"],
        "vehicle_features": ["Lowered sides", "Bean bags", "Charging ports", "Storage for extra gear"],
        "suitable_for": "DSLR and mirrorless users",
        "booking": "Must book at least 2 weeks ahead"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 7. SAMPLE CUSTOMERS (Mix of leads and booked)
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
    '550e8400-e29b-41d4-a716-446655440607',
    '550e8400-e29b-41d4-a716-446655440003',
    'James & Sarah Thompson',
    '+254722333999',
    'thompson.safari@email.com',
    'Will confirm after booking — traveling from UK',
    'London',
    ARRAY['honeymoon_couple', 'lead', 'international', 'july_travel'],
    NOW(),
    '{
        "nationality": "British",
        "travel_dates": "2025-07-15 to 2025-07-25",
        "interested_in": ["Honeymoon Safari 6-Day"],
        "budget_range": "GBP 2,000-3,000",
        "source": "Instagram",
        "status": "Lead — consultation booked",
        "special_requests": ["Private vehicle", "Dietary: vegetarian"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440608',
    '550e8400-e29b-41d4-a716-446655440003',
    'Dr. Amina Diallo',
    '+254733444000',
    'a.diallo@yahoo.fr',
    'To be confirmed — traveling from Senegal',
    'Dakar',
    ARRAY['solo_traveler', 'booked', 'photographer', 'french_speaker'],
    NOW(),
    '{
        "nationality": "Senegalese",
        "travel_dates": "2025-08-10 to 2025-08-20",
        "booked_package": "Maasai Mara 3-Day Classic",
        "paid_deposit": true,
        "deposit_kes": 42500,
        "source": "Referral from past client",
        "special_requests": ["French-speaking guide", "Photography-focused vehicle"],
        "status": "Confirmed — awaiting final payment"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440609',
    '550e8400-e29b-41d4-a716-446655440003',
    'The Ochieng Family',
    '+254711555222',
    'ochieng.family@gmail.com',
    'Lavington, Nairobi',
    'Nairobi',
    ARRAY['local_family', 'lead', 'august_holiday', '4_children'],
    NOW(),
    '{
        "nationality": "Kenyan",
        "family_size": 6,
        "children": [8, 10, 12, 15],
        "travel_dates": "2025-08-01 to 2025-08-07",
        "interested_in": ["Family Safari Adventure 5-Day"],
        "budget_range": "KES 400,000-500,000 for family",
        "source": "Google Search",
        "status": "Lead — requesting custom quote",
        "questions": ["Do you have child discounts?", "Is the trek suitable for 8-year-old?"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440610',
    '550e8400-e29b-41d4-a716-446655440003',
    'Markus Weber',
    '+254799111444',
    'm.weber@web.de',
    'Berlin, Germany',
    'Berlin',
    ARRAY['international', 'booked', 'mountain_trekker', 'german'],
    NOW(),
    '{
        "nationality": "German",
        "travel_dates": "2025-09-05 to 2025-09-15",
        "booked_package": "Mount Kenya Trek 5-Day Adventure",
        "paid_deposit": true,
        "deposit_kes": 32500,
        "source": "TripAdvisor",
        "fitness_level": "Experienced hiker",
        "special_requests": ["German-speaking guide if possible", "Extra porter for camera gear"],
        "status": "Confirmed — gear checklist sent"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440611',
    '550e8400-e29b-41d4-a716-446655440003',
    'Priya & Rahul Sharma',
    '+254722666333',
    'sharma.couple@outlook.com',
    'Mumbai, India',
    'Mumbai',
    ARRAY['couple', 'lead', 'beach_honeymoon', 'indian'],
    NOW(),
    '{
        "nationality": "Indian",
        "travel_dates": "2025-12-20 to 2025-12-30",
        "interested_in": ["Diani Beach 4-Day", "Lake Nakuru Day Trip"],
        "budget_range": "USD 3,000-4,000",
        "source": "Facebook Ad",
        "status": "Lead — comparing options",
        "special_requests": ["Vegetarian meals", "Beachfront resort", "Photography package"],
        "wedding_date": "2025-12-15 (just married)"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 8. SAMPLE MESSAGES (Lead qualification + package recommendation)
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
    '550e8400-e29b-41d4-a716-446655440711',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    'whatsapp',
    'incoming',
    'Hello! We\'re planning our honeymoon for July 2025 and found your company online. We\'re coming from the UK and would love a safari honeymoon. Could you recommend something romantic with a mix of adventure and luxury? We have about 10 days in Kenya. Budget around GBP 2,500.',
    'customer',
    NOW() - INTERVAL '6 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440712',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    'whatsapp',
    'outgoing',
    'Hello James and Sarah! First, congratulations on your upcoming wedding! 🎉💍 We would be absolutely honoured to craft your honeymoon safari.

For a 10-day romantic safari combining luxury and adventure, I\'d love to recommend our signature **Honeymoon Safari 6-Day Romantic Escape** (KES 245,000 per couple) which includes:

🦁 6 days / 5 nights in the Maasai Mara
🎈 Hot air balloon safari at sunrise
🥂 Private candlelit bush dinner
💆 Couples massage
🏡 Honeymoon suite at a luxury lodge
🚗 Private vehicle throughout

Since you have 10 days, we could extend with:
- Add **Diani Beach 4-Day Coastal Escape** (KES 68,000 pp) for a perfect bush-to-beach honeymoon
- Total: ~KES 381,000 (~GBP 2,200 at current rates) — well within budget!

A few questions to tailor this perfectly:
1. Are you both vegetarian or have any dietary requirements?
2. Would you prefer flights or road transfers between destinations?
3. Any specific lodge style — tented camp or permanent lodge?

I\'d love to schedule a complimentary 30-minute consultation call to discuss all the details. Would Tuesday or Wednesday work for you?',
    'ai_assistant',
    NOW() - INTERVAL '5 hours 45 minutes',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440713',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    'whatsapp',
    'incoming',
    'That sounds absolutely perfect! We love the bush-to-beach idea. Sarah is vegetarian, I eat everything. Flights between destinations would be great to save time. Tented camps sound more romantic! 

Can we do the consultation on Wednesday at 3 PM Kenya time?',
    'customer',
    NOW() - INTERVAL '5 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440714',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    'whatsapp',
    'outgoing',
    'Wonderful choices! Tented camps are indeed incredibly romantic — falling asleep to the sounds of the African bush is pure magic. 🌙✨

Noted:
✅ Sarah: vegetarian (our lodges are excellent with this)
✅ You: no restrictions
✅ Light aircraft flights between all destinations
✅ Luxury tented camps throughout

I\'ve booked your **complimentary consultation call for Wednesday at 3:00 PM EAT** (1:00 PM London time). Richard Hemingway, our founder, will personally join to design your dream honeymoon.

Before the call, I\'ll send you:
- Detailed itinerary PDF
- Lodge photos and descriptions
- Packing checklist
- Visa requirements (British citizens get e-visa online)

To confirm the consultation, please reply with:
1. Your WhatsApp number for the video call
2. Preferred video platform (WhatsApp video / Zoom / Google Meet)

Welcome to the Hemingways family — this is going to be the trip of a lifetime! 🦁🐘🦒',
    'ai_assistant',
    NOW() - INTERVAL '4 hours 45 minutes',
    '{
        "lead_status": "consultation_booked",
        "consultation_date": "2025-02-12T15:00:00+03:00",
        "interested_packages": ["Honeymoon Safari 6-Day", "Diani Beach 4-Day"],
        "estimated_budget_gbp": 2500
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440715',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    'whatsapp',
    'incoming',
    'Perfect! We\'ll use WhatsApp video — this number works. So excited! We\'ll be ready on Wednesday. Thank you for the warm welcome! 🥰',
    'customer',
    NOW() - INTERVAL '4 hours',
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 9. SAMPLE BOOKINGS (2 consultation calls)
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
    '550e8400-e29b-41d4-a716-446655440806',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440607',
    '550e8400-e29b-41d4-a716-446655440516',
    '550e8400-e29b-41d4-a716-446655440204',
    'confirmed',
    '2025-02-12 15:00:00+03',
    30,
    'Honeymoon consultation — James & Sarah Thompson (UK). Interested in 6-day Mara honeymoon + 4-day Diani beach. Budget GBP 2,500. July travel. Richard to lead consultation.',
    NOW(),
    NOW(),
    '{
        "lead_type": "honeymoon",
        "nationality": "British",
        "consultant": "Richard Hemingway",
        "platform": "WhatsApp video",
        "follow_up_actions": ["Send itinerary PDF", "Send lodge photos", "Send packing list"],
        "conversion_probability": "High",
        "reminder_sent": false
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440807',
    '550e8400-e29b-41d4-a716-446655440003',
    '550e8400-e29b-41d4-a716-446655440609',
    '550e8400-e29b-41d4-a716-446655440516',
    '550e8400-e29b-41d4-a716-446655440204',
    'pending',
    '2025-02-14 10:00:00+03',
    45,
    'Family safari consultation — Ochieng Family (6 people, 4 children). August school holiday. Interested in Family Safari 5-Day. Budget KES 400,000-500,000. Need to discuss child-friendly activities and discounts.',
    NOW(),
    NOW(),
    '{
        "lead_type": "family",
        "family_size": 6,
        "children_ages": [8, 10, 12, 15],
        "consultant": "Richard Hemingway",
        "platform": "WhatsApp video",
        "special_considerations": ["Child discounts", "Age-appropriate activities", "Family room configurations"],
        "reminder_sent": false
    }'::JSONB
);

COMMIT;

-- ============================================================
-- Template loaded successfully!
-- Business: Hemingways African Safaris
-- Packages: 10 | Add-ons: 2 | Customers: 5 | Messages: 5 | Bookings: 2
-- ============================================================
