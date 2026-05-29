-- ============================================================
-- DataMonks AI Business Assistant Platform
-- Template 05: Pharmacy (GoodLife-style)
-- Business: GoodLife Pharmacy Kenya
-- Location: Kilimani, Westlands, CBD Nairobi
-- ============================================================
-- ⚠️ CRITICAL: This template includes medical disclaimers and
-- prescription handling. AI must ALWAYS escalate prescription
-- requests to a licensed pharmacist.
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
    '550e8400-e29b-41d4-a716-446655440005',
    'GoodLife Pharmacy Kenya',
    'goodlife-pharmacy-kenya',
    'pharmacy',
    'Trusted pharmacy chain serving Nairobi since 2008. Licensed by the Pharmacy and Poisons Board of Kenya. We stock prescription medicines, over-the-counter products, wellness supplements, and offer professional pharmaceutical care. Your health is our priority. PPB License: PPBB-000123.',
    '+254726789012',
    'care@goodlifepharmacy.co.ke',
    'https://goodlifepharmacy.co.ke',
    'KES',
    'Africa/Nairobi',
    'Kenya',
    'Nairobi',
    'GoodLife House, Argwings Kodhek Road, Kilimani',
    'https://cdn.datamonks.io/logos/goodlife-pharmacy.png',
    true,
    'premium',
    NOW(),
    NOW(),
    '{
        "social_media": {"facebook": "GoodLifePharmacyKE", "instagram": "@goodlifepharmacy"},
        "tax_pin": "P057890123B",
        "ppb_license": "PPBB-000123",
        "superintendent_pharmacist": "Dr. Grace Wanjiku, BPharm (UoN), MPSK",
        "business_hours": {
            "mon_fri": "07:00-21:00",
            "sat": "08:00-21:00",
            "sun": "09:00-18:00",
            "public_holidays": "09:00-17:00"
        },
        "delivery": {
            "available": true,
            "nairobi_areas": ["Kilimani", "Westlands", "CBD", "Karen", "Lavington", "Hurlingham", "Ngong Road", "South B/C", "Eastleigh"],
            "fee_kes": 200,
            "free_above_kes": 2000,
            "same_day": true,
            "prescription_delivery": true
        },
        "mpesa_paybill": "789789",
        "mpesa_account": "GoodLifeRX",
        "insurance_accepted": ["NHIF", "Jubilee", "APA", "Britam", "Madison", "UAP Old Mutual", "CIC", "KENINDIA"],
        "services": ["prescription_filling", "health_screening", "BP_check", "diabetes_monitoring", "immunization", "family_planning", "health_consultation"],
        "return_policy": "Non-returnable on medicines (regulatory requirement). Defective products exchanged within 7 days.",
        "emergency_hotline": "+254726789013",
        "poison_control": "+2540202717077"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 2. OWNER / SUPERINTENDENT PHARMACIST USER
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
    '550e8400-e29b-41d4-a716-446655440105',
    '550e8400-e29b-41d4-a716-446655440005',
    'Dr. Grace Wanjiku',
    'dr.grace@goodlifepharmacy.co.ke',
    '+254726789012',
    'owner',
    '$2b$12$LQv3c1yqBWVHxkd0LHAkCOYz6TtxMQJqhN8/X4.VTtYA.qGZvKG6G',
    true,
    NOW(),
    NOW(),
    NOW(),
    '{
        "title": "Superintendent Pharmacist",
        "qualifications": ["BPharm (UoN)", "MPSK", "Pharmacy Practice Certificate"],
        "ppb_registration": "PK-12345",
        "whatsapp_business": true,
        "notifications": {"prescriptions": true, "out_of_stock": true, "expiry_alerts": true},
        "handoff_required_for": ["prescription_authorization", "drug_interactions", "adverse_reactions", "pregnancy_medication"]
    }'::JSONB
);

-- ------------------------------------------------------------
-- 3. BRANCHES (3 branches - pharmacy chains have many)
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
    '550e8400-e29b-41d4-a716-446655440207',
    '550e8400-e29b-41d4-a716-446655440005',
    'Kilimani Main Branch',
    'GoodLife House, Argwings Kodhek Road, Kilimani',
    'Nairobi',
    '+254726789014',
    'kilimani@goodlifepharmacy.co.ke',
    ST_SetSRID(ST_MakePoint(36.7872, -1.2923), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_fri": "07:00-21:00", "sat": "08:00-21:00", "sun": "09:00-18:00"},
        "pharmacist_on_duty": "Dr. Grace Wanjiku",
        "services": ["prescription_filling", "health_screening", "BP_check", "diabetes_monitoring", "immunization", "compounding"],
        "facilities": ["consultation_room", "vaccination_room", "private_counseling"],
        "parking": "Street parking available"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440208',
    '550e8400-e29b-41d4-a716-446655440005',
    'Westlands Branch',
    'Sarit Centre, Ground Floor, Shop 67, Westlands',
    'Nairobi',
    '+254726789015',
    'westlands@goodlifepharmacy.co.ke',
    ST_SetSRID(ST_MakePoint(36.8020, -1.2680), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_sat": "08:00-20:00", "sun": "09:00-17:00"},
        "pharmacist_on_duty": "Dr. Peter Njuguna",
        "services": ["prescription_filling", "BP_check", "family_planning", "OTC_consultation"],
        "facilities": ["consultation_counter", "express_pickup"],
        "nearest_landmark": "Sarit Centre Food Court entrance"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440209',
    '550e8400-e29b-41d4-a716-446655440005',
    'CBD Branch',
    'Mama Ngina Street, Jubilee Insurance Building, Ground Floor',
    'Nairobi',
    '+254726789016',
    'cbd@goodlifepharmacy.co.ke',
    ST_SetSRID(ST_MakePoint(36.8233, -1.2858), 4326),
    true,
    NOW(),
    '{
        "hours": {"mon_fri": "07:00-20:00", "sat": "08:00-19:00", "sun": "09:00-16:00"},
        "pharmacist_on_duty": "Dr. Janet Mwangi",
        "services": ["prescription_filling", "BP_check", "first_aid_supplies", "travel_medicines"],
        "facilities": ["express_counter", "corporate_accounts"],
        "nearest_landmark": "Opposite Hilton Hotel"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 4. CATEGORIES (3 pharmacy-specific categories)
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
    '550e8400-e29b-41d4-a716-446655440311',
    '550e8400-e29b-41d4-a716-446655440005',
    'Prescription Medicines',
    'prescription-medicines',
    'Prescription-only medications (POM). Require valid prescription from a licensed medical practitioner. Cannot be sold without prescription.',
    1,
    true,
    NOW(),
    '{
        "warning": "PRESCRIPTION REQUIRED — always verify prescription before dispensing",
        "regulatory_category": "POM (Prescription Only Medicine)"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440312',
    '550e8400-e29b-41d4-a716-446655440005',
    'OTC Products',
    'otc-products',
    'Over-the-counter medicines that can be sold without prescription. Includes pain relievers, cough/cold remedies, antacids, and first aid supplies.',
    2,
    true,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440313',
    '550e8400-e29b-41d4-a716-446655440005',
    'Wellness & Supplements',
    'wellness-supplements',
    'Vitamins, dietary supplements, personal care, and wellness products. No prescription required.',
    3,
    true,
    NOW(),
    '{}'::JSONB
);

-- ------------------------------------------------------------
-- 5. PRODUCTS (15+ pharmacy products with medical metadata)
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
-- OTC PRODUCTS
(
    '550e8400-e29b-41d4-a716-446655440437',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Panadol Extra (Pack of 24 tablets)',
    'panadol-extra-24-tablets',
    'Panadol Extra with Optizorb formulation for fast pain relief. Contains Paracetamol 500mg + Caffeine 65mg. For headache, migraine, backache, toothache, and muscle pain. Suitable for adults and children 12+.',
    180,
    200,
    'pack',
    'OTC-PAN-EXT-24',
    true,
    ARRAY['pain_relief', 'paracetamol', 'headache', 'fever', 'essential'],
    '{
        "generic_name": "Paracetamol + Caffeine",
        "active_ingredients": {"Paracetamol": "500mg", "Caffeine": "65mg"},
        "formulation": "Tablets",
        "dosage_info": "Adults & children 12+: 2 tablets every 4-6 hours as needed. Max 8 tablets in 24 hours.",
        "requires_prescription": false,
        "side_effects": "Rare: allergic reactions (rash, itching). Caffeine may cause mild insomnia if taken late.",
        "contraindications": ["Severe liver disease", "Hypersensitivity to paracetamol"],
        "pregnancy_safe": "Consult pharmacist/doctor",
        "storage": "Below 25°C, keep dry",
        "expiry_alert_months": 3,
        "manufacturer": "GSK"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "essential_medicine": true,
        "max_quantity_per_sale": 4
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440438',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Brufen 400mg (Pack of 30 tablets)',
    'brufen-400mg-30-tablets',
    'Ibuprofen 400mg tablets. Anti-inflammatory pain relief for muscle aches, joint pain, menstrual cramps, and fever. Fast-acting formula.',
    250,
    150,
    'pack',
    'OTC-BRU-400-30',
    true,
    ARRAY['pain_relief', 'ibuprofen', 'anti_inflammatory', 'fever', 'nsaid'],
    '{
        "generic_name": "Ibuprofen",
        "active_ingredients": {"Ibuprofen": "400mg"},
        "formulation": "Tablets",
        "dosage_info": "Adults: 1-2 tablets every 4-6 hours after food. Max 6 tablets in 24 hours. Do not exceed 3 days without doctor advice.",
        "requires_prescription": false,
        "side_effects": "Stomach upset, heartburn, nausea. Take with food to minimize.",
        "contraindications": ["Stomach ulcers", "Kidney disease", "Blood thinners", "Asthma (some types)", "Pregnancy (3rd trimester)"],
        "pregnancy_safe": "Avoid in 3rd trimester. Consult in 1st/2nd.",
        "storage": "Below 30°C",
        "expiry_alert_months": 3,
        "manufacturer": "Reckitt Benckiser"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "max_quantity_per_sale": 3,
        "take_with_food": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440439',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Amoxil 500mg (Pack of 24 capsules)',
    'amoxil-500mg-24-capsules',
    'Amoxicillin 500mg broad-spectrum antibiotic for bacterial infections including respiratory, ear, throat, and urinary tract infections. Complete the full course as prescribed.',
    450,
    80,
    'pack',
    'OTC-AMX-500-24',
    true,
    ARRAY['antibiotic', 'amoxicillin', 'infection', 'bacterial'],
    '{
        "generic_name": "Amoxicillin",
        "active_ingredients": {"Amoxicillin": "500mg"},
        "formulation": "Capsules",
        "dosage_info": "Adults: 1 capsule 3 times daily for 5-7 days OR as prescribed by doctor. ALWAYS complete full course.",
        "requires_prescription": true,
        "side_effects": "Diarrhea, nausea, rash, allergic reaction (rare). Discontinue and seek help if severe rash or breathing difficulty.",
        "contraindications": ["Penicillin allergy", "Mononucleosis"],
        "pregnancy_safe": "Generally considered safe — consult doctor",
        "storage": "Below 25°C, dry place",
        "expiry_alert_months": 6,
        "manufacturer": "GSK",
        "PRESCRIPTION_WARNING": "This item REQUIRES a valid prescription. AI must escalate to pharmacist."
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "requires_prescription": true,
        "prescription_only": true,
        "controlled_sale": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440440',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Benylin Chesty Cough Syrup (100ml)',
    'benylin-chesty-cough-100ml',
    'Relieves chesty coughs by loosening phlegm. Contains guaifenesin and levomenthol. Soothes irritated airways. Non-drowsy formula suitable for daytime use.',
    650,
    60,
    'bottle',
    'OTC-BEN-CC-100',
    true,
    ARRAY['cough', 'cold', 'flu', 'chesty_cough', 'syrup'],
    '{
        "generic_name": "Guaifenesin + Levomenthol",
        "active_ingredients": {"Guaifenesin": "100mg/5ml", "Levomenthol": "0.5mg/5ml"},
        "formulation": "Syrup",
        "dosage_info": "Adults & children 12+: 10ml up to 4 times daily. Children 6-12: 5ml up to 4 times daily.",
        "requires_prescription": false,
        "side_effects": "Mild nausea, stomach upset.",
        "contraindications": ["Sensitivity to any ingredient"],
        "pregnancy_safe": "Consult pharmacist",
        "storage": "Below 25°C",
        "expiry_alert_months": 3,
        "manufacturer": "J&J"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "seasonal": "cold_season"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440441',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Cetirizine 10mg (Pack of 30 tablets)',
    'cetirizine-10mg-30-tablets',
    'Non-drowsy antihistamine for allergy relief: hay fever, dust allergies, pet allergies, skin hives, and allergic rhinitis. 24-hour relief with one daily tablet.',
    200,
    120,
    'pack',
    'OTC-CET-10-30',
    true,
    ARRAY['allergy', 'antihistamine', 'hay_fever', 'non_drowsy'],
    '{
        "generic_name": "Cetirizine Hydrochloride",
        "active_ingredients": {"Cetirizine HCl": "10mg"},
        "formulation": "Tablets",
        "dosage_info": "Adults & children 6+: 1 tablet daily. Max 1 per 24 hours.",
        "requires_prescription": false,
        "side_effects": "Mild drowsiness in some people (less than older antihistamines), dry mouth, headache.",
        "contraindications": ["Severe kidney disease", "Pregnancy (consult first)"],
        "pregnancy_safe": "Consult doctor/pharmacist first",
        "storage": "Below 30°C",
        "expiry_alert_months": 3,
        "manufacturer": "Various"
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440442',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'Eno Fruit Salt (Lemon) 100g',
    'eno-fruit-salt-lemon-100g',
    'Fast-acting antacid for heartburn, acid indigestion, and upset stomach. Provides relief in just 6 seconds. Lemon flavor.',
    120,
    80,
    'bottle',
    'OTC-ENO-100-L',
    true,
    ARRAY['antacid', 'heartburn', 'indigestion', 'stomach'],
    '{
        "generic_name": "Sodium Bicarbonate + Citric Acid",
        "active_ingredients": {"Sodium Bicarbonate": "2.32g", "Citric Acid": "2.14g", " Sodium Carbonate": "0.50g"},
        "formulation": "Effervescent powder",
        "dosage_info": "Adults: 1 level teaspoon in a glass of water. Max 2 doses per day.",
        "requires_prescription": false,
        "side_effects": "Mild burping, gas. Overuse can affect sodium levels.",
        "contraindications": ["Severe kidney disease", "Low sodium diet", "High blood pressure (frequent use)"],
        "pregnancy_safe": "Generally safe for occasional use",
        "storage": "Keep container tightly closed",
        "manufacturer": "GSK"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "essential": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440443',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440312',
    'ORS Sachets (Oral Rehydration Salts) - Pack of 10',
    'ors-sachets-oral-rehydration-salts-10',
    'WHO-recommended oral rehydration salts for treating dehydration from diarrhea and vomiting. Dissolve one sachet in 1 litre of clean water. Essential for every home first aid kit.',
    150,
    200,
    'pack',
    'OTC-ORS-10',
    true,
    ARRAY['rehydration', 'diarrhea', 'essential', 'first_aid', 'children'],
    '{
        "generic_name": "Oral Rehydration Salts (WHO formula)",
        "formulation": "Powder sachets",
        "dosage_info": "Dissolve 1 sachet in 1 litre clean water. Drink as much as wanted. For children under 2: consult doctor immediately if diarrhea persists >24h.",
        "requires_prescription": false,
        "side_effects": "None when used as directed.",
        "contraindications": ["Kidney failure", "Inability to drink"],
        "pregnancy_safe": "Safe",
        "storage": "Dry place",
        "manufacturer": "KEMSA / Various"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "essential_medicine": true,
        "home_must_have": true
    }'::JSONB
),

-- WELLNESS & SUPPLEMENTS
(
    '550e8400-e29b-41d4-a716-446655440444',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'Centrum Advance Multivitamin (100 tablets)',
    'centrum-advance-multivitamin-100',
    'Complete daily multivitamin with 26 essential vitamins and minerals. Supports immunity, energy, and overall health. One tablet daily with food.',
    2800,
    40,
    'bottle',
    'WL-CEN-ADV-100',
    true,
    ARRAY['multivitamin', 'immunity', 'daily', 'wellness'],
    '{
        "generic_name": "Multivitamin + Multimineral",
        "formulation": "Tablets",
        "dosage_info": "Adults: 1 tablet daily with food.",
        "requires_prescription": false,
        "side_effects": "Mild stomach upset if taken on empty stomach. Harmless yellow urine (from B vitamins).",
        "contraindications": ["Iron overload disorders", "Kidney stones history (high vitamin C)"],
        "pregnancy_safe": "Use prenatal-specific version instead",
        "storage": "Below 25°C",
        "expiry_alert_months": 3,
        "manufacturer": "Pfizer"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440445',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'Omega-3 Fish Oil 1000mg (200 softgels)',
    'omega-3-fish-oil-1000mg-200',
    'High-strength Omega-3 fatty acids (EPA 180mg + DHA 120mg per capsule). Supports heart health, brain function, and joint mobility. Molecularly distilled for purity. No fishy aftertaste.',
    2400,
    35,
    'bottle',
    'WL-OMG-1000-200',
    true,
    ARRAY['omega_3', 'fish_oil', 'heart_health', 'brain', 'joints'],
    '{
        "generic_name": "Fish Oil (Omega-3 fatty acids)",
        "active_ingredients": {"EPA": "180mg", "DHA": "120mg"},
        "formulation": "Softgel capsules",
        "dosage_info": "Adults: 1-2 capsules daily with meals.",
        "requires_prescription": false,
        "side_effects": "Mild fishy burp (reduced with enteric coating). May increase bleeding risk at high doses.",
        "contraindications": ["Fish allergy", "Blood thinners (high doses)"],
        "pregnancy_safe": "Safe at standard doses",
        "storage": "Cool, dry place. Refrigerate after opening.",
        "manufacturer": "Nature Made"
    }'::JSONB,
    NOW(),
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440446',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'NIVEA Sun Protect & Moisture SPF 50 (200ml)',
    'nivea-sun-protect-moisture-spf50-200ml',
    'High protection sunscreen with SPF 50. Water-resistant, immediate protection. Moisturizing formula with vitamin E. Suitable for face and body. Essential for Nairobi\'s high-altitude sun.',
    950,
    50,
    'bottle',
    'WL-NIV-SUN50-200',
    true,
    ARRAY['sunscreen', 'spf50', 'skin_protection', 'essential'],
    '{
        "spf": 50,
        "formulation": "Lotion",
        "water_resistant": "Yes, 80 minutes",
        "uva_protection": "High (PPD 20+)",
        "usage": "Apply generously 15 min before sun exposure. Reapply every 2 hours.",
        "requires_prescription": false,
        "storage": "Below 30°C",
        "manufacturer": "Beiersdorf"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "popular": true,
        "nairobi_essential": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440447',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'Dettol Hand Sanitizer (200ml)',
    'dettol-hand-sanitizer-200ml',
    'Kills 99.9% of germs without water. Contains moisturizing agents to prevent dry hands. Original Dettol trusted protection. Flip-top bottle for easy use.',
    350,
    100,
    'bottle',
    'WL-DET-SAN-200',
    true,
    ARRAY['sanitizer', 'hygiene', 'germ_protection', 'essential'],
    '{
        "alcohol_content": "70%",
        "kills": "99.9% of bacteria and viruses",
        "formulation": "Gel",
        "usage": "Apply to palm, rub all over hands until dry. No water needed.",
        "requires_prescription": false,
        "storage": "Below 30°C, flammable",
        "manufacturer": "Reckitt Benckiser"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "essential": true,
        "home_must_have": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440448',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'Home First Aid Kit (45 pieces)',
    'home-first-aid-kit-45-pieces',
    'Comprehensive home first aid kit containing bandages, plasters, antiseptic wipes, gauze, scissors, tweezers, tape, and basic medications. Everything you need for minor injuries at home.',
    1500,
    25,
    'kit',
    'WL-FAK-45',
    true,
    ARRAY['first_aid', 'emergency', 'home', 'safety', 'kit'],
    '{
        "contents": ["20x plasters (assorted)", "5x gauze pads", "2x bandages", "10x antiseptic wipes", "1x scissors", "1x tweezers", "1x tape", "2x gloves", "1x first aid guide"],
        "requires_prescription": false,
        "storage": "Cool, dry place. Check expiry dates every 6 months.",
        "manufacturer": "St John Ambulance / Various"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "home_must_have": true,
        "gift_appropriate": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440449',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440313',
    'Digital Thermometer (Oral/Underarm)',
    'digital-thermometer-oral-underarm',
    'Fast-reading digital thermometer with LCD display. Measures in Celsius and Fahrenheit. Flexible tip for comfort. Beeps when reading is ready. Auto shut-off. Essential for every home.',
    650,
    40,
    'piece',
    'WL-THM-DIG-01',
    true,
    ARRAY['thermometer', 'fever', 'essential', 'home'],
    '{
        "measurement_sites": ["Oral", "Underarm", "Rectal"],
        "reading_time_seconds": 30,
        "accuracy": "±0.1°C",
        "features": ["LCD display", "Beep alert", "Auto shut-off", "Last reading memory"],
        "requires_prescription": false,
        "storage": "Clean, dry place",
        "manufacturer": "Omron"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "home_must_have": true,
        "popular": true
    }'::JSONB
),

-- PRESCRIPTION MEDICINES (FLAGGED)
(
    '550e8400-e29b-41d4-a716-446655440450',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440311',
    'Amoxicillin 500mg (Pack of 21 capsules)',
    'amoxicillin-500mg-21-capsules',
    'PRESCRIPTION REQUIRED. Broad-spectrum penicillin antibiotic for bacterial infections. Complete full course even if symptoms improve. NOT for viral infections like flu or COVID-19.',
    350,
    50,
    'pack',
    'RX-AMX-500-21',
    true,
    ARRAY['antibiotic', 'prescription_only', 'amoxicillin', 'infection'],
    '{
        "generic_name": "Amoxicillin",
        "active_ingredients": {"Amoxicillin": "500mg"},
        "formulation": "Capsules",
        "dosage_info": "As prescribed by doctor. Typical: 1 capsule 3 times daily for 5-7 days. COMPLETE FULL COURSE.",
        "requires_prescription": true,
        "prescription_required": true,
        "side_effects": "Diarrhea, nausea, vomiting, skin rash. STOP and seek immediate help if severe rash, swelling, or breathing difficulty (allergic reaction).",
        "contraindications": ["Penicillin allergy (can be life-threatening)", "Infectious mononucleosis"],
        "drug_interactions": ["May reduce effectiveness of birth control pills", "Probenecid increases levels"],
        "pregnancy_safe": "Generally safe — confirm with doctor",
        "storage": "Below 25°C",
        "manufacturer": "Various",
        "PRESCRIPTION_FLAG": "MANDATORY — NEVER sell without valid prescription"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "requires_prescription": true,
        "prescription_only": true,
        "ai_handoff_trigger": true,
        "escalation_reason": "Prescription-only antibiotic"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440451',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440311',
    'Metformin 500mg (Pack of 84 tablets)',
    'metformin-500mg-84-tablets',
    'PRESCRIPTION REQUIRED. First-line treatment for Type 2 diabetes. Improves insulin sensitivity and reduces blood sugar levels. Regular monitoring required. Lifestyle changes (diet, exercise) essential alongside medication.',
    450,
    40,
    'pack',
    'RX-MET-500-84',
    true,
    ARRAY['diabetes', 'prescription_only', 'metformin', 'blood_sugar'],
    '{
        "generic_name": "Metformin Hydrochloride",
        "active_ingredients": {"Metformin HCl": "500mg"},
        "formulation": "Tablets",
        "dosage_info": "As prescribed by doctor. Typically started at 500mg once daily with meals, gradually increased.",
        "requires_prescription": true,
        "prescription_required": true,
        "side_effects": "Stomach upset, diarrhea, nausea, metallic taste. Take with meals to reduce. Long-term: B12 deficiency possible — monitor annually.",
        "contraindications": ["Severe kidney disease", "Liver disease", "Diabetic ketoacidosis", "Severe infection", "Before surgery (hold 48h)"],
        "drug_interactions": ["Contrast dye (hold 48h)", "Alcohol (risk of lactic acidosis)"],
        "monitoring_required": "Blood sugar, kidney function, B12 annually",
        "pregnancy_safe": "Consult doctor — insulin preferred in pregnancy",
        "storage": "Below 30°C",
        "manufacturer": "Various",
        "PRESCRIPTION_FLAG": "MANDATORY — Diabetes medication requires prescription and monitoring"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "requires_prescription": true,
        "prescription_only": true,
        "ai_handoff_trigger": true,
        "escalation_reason": "Diabetes medication — requires prescription and monitoring",
        "chronic_condition": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440452',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440311',
    'Amlodipine 5mg (Pack of 30 tablets)',
    'amlodipine-5mg-30-tablets',
    'PRESCRIPTION REQUIRED. Calcium channel blocker for hypertension (high blood pressure) and angina. Lowers blood pressure by relaxing blood vessels. Must be taken regularly — do not stop suddenly. Regular BP monitoring required.',
    280,
    35,
    'pack',
    'RX-AML-5-30',
    true,
    ARRAY['hypertension', 'prescription_only', 'blood_pressure', 'heart'],
    '{
        "generic_name": "Amlodipine Besylate",
        "active_ingredients": {"Amlodipine": "5mg"},
        "formulation": "Tablets",
        "dosage_info": "As prescribed. Typically: 1 tablet daily, same time each day. Do NOT skip doses or stop suddenly.",
        "requires_prescription": true,
        "prescription_required": true,
        "side_effects": "Ankle swelling, headache, dizziness, flushing. Report severe dizziness or fainting immediately.",
        "contraindications": ["Severe low blood pressure", "Aortic stenosis", "Liver disease"],
        "drug_interactions": ["Simvastatin (dose limit)", "Grapefruit juice (avoid)"],
        "monitoring_required": "Blood pressure regularly, ankle swelling check",
        "pregnancy_safe": "Not first choice in pregnancy — consult doctor",
        "storage": "Below 30°C",
        "manufacturer": "Various",
        "PRESCRIPTION_FLAG": "MANDATORY — Hypertension medication requires ongoing monitoring",
        "CHRONIC_CONDITION_NOTE": "Patient must understand this is lifelong medication, not a cure"
    }'::JSONB,
    NOW(),
    NOW(),
    '{
        "requires_prescription": true,
        "prescription_only": true,
        "ai_handoff_trigger": true,
        "escalation_reason": "Hypertension medication — requires prescription, monitoring, and counseling",
        "chronic_condition": true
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
    '550e8400-e29b-41d4-a716-446655440615',
    '550e8400-e29b-41d4-a716-446655440005',
    'Josephat Mutua',
    '+254722444555',
    'j.mutua@gmail.com',
    'Kilimani, near Yaya Centre',
    'Nairobi',
    ARRAY['regular', 'chronic_patient', 'diabetes', 'hypertension'],
    NOW(),
    '{
        "medical_conditions": ["Type 2 Diabetes", "Hypertension"],
        "current_medications": ["Metformin 500mg BD", "Amlodipine 5mg OD"],
        "last_bp_reading": "142/88 (Jan 2025)",
        "last_hb1ac": "7.2% (Dec 2024)",
        "doctor": "Dr. Kamau, Aga Khan University Hospital",
        "insurance": "Jubilee",
        "preferred_branch": "Kilimani",
        "pickup_or_delivery": "delivery",
        "emergency_contact": "Wife: +254722444556"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440616',
    '550e8400-e29b-41d4-a716-446655440005',
    'Esther Wambui',
    '+254733111222',
    'esther.wambui@yahoo.com',
    'Westlands, Church Road',
    'Nairobi',
    ARRAY['occasional', 'otc_buyer', 'mom'],
    NOW(),
    '{
        "interests": ["children_medicines", "vitamins", "skincare"],
        "children": [3, 6],
        "last_visit": "2025-01-20",
        "insurance": "None (cash buyer)",
        "preferred_branch": "Westlands"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440617',
    '550e8400-e29b-41d4-a716-446655440005',
    'Dr. Susan Muthoni',
    '+254799222333',
    'dr.susan.m@clinic.co.ke',
    'Hurlingham, Jabavu Road',
    'Nairobi',
    ARRAY['doctor', 'corporate_client', 'prescriber'],
    NOW(),
    '{
        "profession": "General Practitioner",
        "clinic": "Hurlingham Medical Centre",
        "prescriber_status": true,
        "mppu_number": "MPPU-789456",
        "corporate_account": true,
        "typical_orders": ["Common antibiotics", "Chronic disease meds bulk"],
        "preferred_branch": "Kilimani",
        "payment_terms": "Net 30 days"
    }'::JSONB
);

-- ------------------------------------------------------------
-- 7. SAMPLE MESSAGES (Pharmacy interactions - 5 scenarios)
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
-- SCENARIO 1: Simple OTC query
(
    '550e8400-e29b-41d4-a716-446655440721',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'incoming',
    'Hi, do you have Panadol Extra? How much is it? I have a bad headache.',
    'customer',
    NOW() - INTERVAL '5 hours',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440722',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'outgoing',
    'Hello! Yes, we have Panadol Extra in stock. 🏥

**Panadol Extra (24 tablets) — KES 180**
- Fast relief for headaches, migraines, and fever
- Contains Paracetamol 500mg + Caffeine 65mg
- Adults: 2 tablets every 4-6 hours as needed
- Max 8 tablets in 24 hours

For headaches, it usually starts working within 15-30 minutes.

⚠️ **Important:** If this headache is severe, persistent (more than 3 days), or accompanied by fever, neck stiffness, or vision changes, please see a doctor immediately.

We can deliver to Westlands today for KES 200 (free above KES 2,000). Would you like me to arrange delivery or will you pick up?',
    'ai_assistant',
    NOW() - INTERVAL '4 hours 50 minutes',
    '{}'::JSONB
),
-- SCENARIO 2: Prescription refill (HANDOFF TRIGGER)
(
    '550e8400-e29b-41d4-a716-446655440723',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440615',
    'whatsapp',
    'incoming',
    'Hi, I need my diabetes medication refilled. I take Metformin 500mg, I\'m running out. Can you deliver?',
    'customer',
    NOW() - INTERVAL '3 hours',
    '{
        "intent": "prescription_refill",
        "medication": "Metformin 500mg",
        "escalation_required": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440724',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440615',
    'whatsapp',
    'outgoing',
    'Hello Mr. Mutua, thank you for reaching out. I see you\'re due for a Metformin refill. 

**I\'m connecting you with our pharmacist now** — prescription medications require verification by our licensed pharmacist before dispensing. ⏱️ This will take just a moment.

In the meantime, could you please share:
1. Your current prescription (photo is fine)
2. When was your last HbA1c test?
3. Any recent changes in your blood sugar readings?

⚠️ **Medical Reminder:** Metformin is a prescription medication for diabetes management. It should only be taken under medical supervision with regular blood sugar monitoring. Never stop or change your dose without consulting your doctor.

Dr. Grace Wanjiku, our superintendent pharmacist, will assist you shortly. She\'ll also remind you about your monitoring schedule.',
    'ai_assistant',
    NOW() - INTERVAL '2 hours 55 minutes',
    '{
        "handoff_triggered": true,
        "handoff_reason": "Prescription medication refill",
        "escalated_to": "Dr. Grace Wanjiku",
        "medication_class": "Diabetes medication"
    }'::JSONB
),
-- SCENARIO 3: Health recommendation
(
    '550e8400-e29b-41d4-a716-446655440725',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'incoming',
    'I\'ve been getting headaches almost every afternoon lately. Any over-the-counter medicine you\'d recommend?',
    'customer',
    NOW() - INTERVAL '2 hours',
    '{
        "intent": "health_recommendation",
        "symptoms": ["frequent_afternoon_headaches"]
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440726',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'outgoing',
    'Hi Esther, I\'m sorry to hear about your headaches. 😔

For occasional headaches, **Panadol Extra (KES 180)** is our most recommended option — it works fast and is well-tolerated.

**However, because your headaches are frequent (almost daily), I must strongly recommend seeing a doctor.** Daily headaches can have many causes — eye strain, dehydration, high blood pressure, tension, or other conditions that need proper diagnosis.

**Questions to consider:**
- Do you spend long hours on screens? (Could be eye strain)
- Are you drinking enough water? (Dehydration is a common cause)
- Is your blood pressure normal? (High BP can cause headaches)
- Any stress or poor sleep lately?

**What you can try now:**
- Panadol Extra for immediate relief
- Drink more water throughout the day
- Take screen breaks every 20 minutes
- Consider an eye test

**⚠️ SEEK IMMEDIATE MEDICAL ATTENTION if your headache:**
- Is the worst you\'ve ever had
- Comes with fever, stiff neck, or confusion
- Affects your vision or speech
- Follows a head injury

I can book a free blood pressure check at our Kilimani branch if you\'d like. Would that help?',
    'ai_assistant',
    NOW() - INTERVAL '1 hour 50 minutes',
    '{
        "recommendation_type": "OTC_with_caution",
        "red_flags_addressed": true,
        "professional_referral": "Recommended doctor visit"
    }'::JSONB
),
-- SCENARIO 4: Delivery query
(
    '550e8400-e29b-41d4-a716-446655440727',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440615',
    'whatsapp',
    'incoming',
    'Can you deliver my medications to Kilimani today? I usually pick up but I\'m not feeling well enough to come in.',
    'customer',
    NOW() - INTERVAL '1 hour',
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440728',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440615',
    'whatsapp',
    'outgoing',
    'Of course, Mr. Mutua! We absolutely deliver to Kilimani, and we understand when you\'re not feeling well. 💚

**Delivery Details:**
- **Areas covered:** Kilimani, Hurlingham, Lavington, Yaya, Ngong Road
- **Delivery fee:** KES 200 (FREE for orders above KES 2,000)
- **Same-day delivery:** Available if you order before 4 PM
- **Prescription meds:** Our pharmacist will verify your prescription before dispatch
- **Payment:** M-Pesa Paybill 789789, Account: GoodLifeRX

**To arrange delivery, I need:**
1. Your full delivery address (building, estate, landmark)
2. Your current prescription (photo via WhatsApp)
3. List of medications needed

Our pharmacist Dr. Grace will review everything and dispatch via our trusted courier. You\'ll get a tracking link.

Feel better soon, Mr. Mutua! 🙏',
    'ai_assistant',
    NOW() - INTERVAL '50 minutes',
    '{
        "delivery_arranged": true,
        "pharmacist_verification_required": true
    }'::JSONB
),
-- SCENARIO 5: Side effects question
(
    '550e8400-e29b-41d4-a716-446655440729',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'incoming',
    'My daughter was prescribed Amoxicillin for an ear infection. What side effects should I watch for? She\'s 4 years old.',
    'customer',
    NOW() - INTERVAL '30 minutes',
    '{
        "intent": "medication_information",
        "medication": "Amoxicillin",
        "patient_age": 4,
        "concern": "side_effects_pediatric"
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440730',
    '550e8400-e29b-41d4-a716-446655440005',
    '550e8400-e29b-41d4-a716-446655440616',
    'whatsapp',
    'outgoing',
    'Hi Esther, I understand your concern about your little one. 💚

**Common side effects of Amoxicillin in children:**
- Mild diarrhea or loose stools
- Nausea or tummy upset
- Skin rash (mild)
- Yeast infection (diaper area or mouth)

**These are usually not serious** and go away as the body adjusts. Giving the medicine with food can help with stomach upset.

**⚠️ STOP the medicine and seek URGENT medical help if your daughter develops:**
- **Difficulty breathing or wheezing**
- **Swelling of face, lips, or tongue**
- **Severe rash or hives (especially if spreading)**
- **Severe diarrhea with blood or mucus**
- **Extreme drowsiness or unresponsiveness**

These could be signs of a serious allergic reaction.

**Important reminders:**
- Give exactly as the doctor prescribed
- Complete the FULL course even if she seems better
- If she vomits within 30 minutes of a dose, you may repeat once
- Keep medicine refrigerated if instructed

**I\'m connecting you with our pediatric pharmacist** for personalized advice about your daughter\'s specific prescription. Dr. Janet will be with you shortly.

*This information is for educational purposes and does not replace professional medical advice.*',
    'ai_assistant',
    NOW() - INTERVAL '20 minutes',
    '{
        "handoff_triggered": true,
        "handoff_reason": "Pediatric medication counseling",
        "escalated_to": "Dr. Janet Mwangi (CBD Branch)",
        "disclaimer_provided": true
    }'::JSONB
);

-- ------------------------------------------------------------
-- 8. SERVICES (Pharmacy-specific services)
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
    '550e8400-e29b-41d4-a716-446655440518',
    '550e8400-e29b-41d4-a716-446655440005',
    'Blood Pressure Check',
    'blood-pressure-check',
    'Quick, accurate blood pressure measurement using digital sphygmomanometer. Results explained, advice provided. Free for regular customers.',
    0,
    10,
    true,
    ARRAY['bp_check', 'free', 'quick', 'screening'],
    '{
        "equipment": "Digital BP monitor (validated)",
        "interpretation": "Provided by pharmacist",
        "referral": "To doctor if readings are high or abnormal",
        "follow_up": "Recommended monthly if on BP medication"
    }'::JSONB,
    NOW(),
    '{
        "free_service": true,
        "walk_in": true
    }'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440519',
    '550e8400-e29b-41d4-a716-446655440005',
    'Blood Sugar Test',
    'blood-sugar-test',
    'Fasting or random blood glucose test using glucometer. Instant results. Includes counseling on diabetes management and lifestyle advice.',
    200,
    15,
    true,
    ARRAY['blood_sugar', 'diabetes', 'screening', 'glucose'],
    '{
        "test_type": "Fasting or random blood glucose",
        "equipment": "Accu-Chek or OneTouch glucometer",
        "results_time": "Instant",
        "interpretation": "By pharmacist",
        "referral_criteria": "Fasting >126 mg/dL or Random >200 mg/dL — refer to doctor"
    }'::JSONB,
    NOW(),
    '{}'::JSONB
),
(
    '550e8400-e29b-41d4-a716-446655440520',
    '550e8400-e29b-41d4-a716-446655440005',
    'Prescription Review & Counseling',
    'prescription-review-counseling',
    'Comprehensive review of all your medications by our pharmacist. Checks for drug interactions, duplicates, side effects, and optimization. Personalized counseling on how to take medications correctly.',
    0,
    20,
    true,
    ARRAY['prescription', 'counseling', 'medication_review', 'free'],
    '{
        " conducted_by": "Licensed pharmacist",
        "checks": ["Drug interactions", "Correct dosing", "Timing", "Side effects", "Adherence"],
        "bring": "All current medications or a list",
        "frequency": "Recommended every 6 months for chronic patients"
    }'::JSONB,
    NOW(),
    '{
        "free_service": true,
        "essential_for_chronic_patients": true
    }'::JSONB
);

COMMIT;

-- ============================================================
-- Template loaded successfully!
-- Business: GoodLife Pharmacy Kenya
-- Products: 15 | Services: 3 | Customers: 3 | Messages: 10 (5 scenarios)
-- ⚠️ Prescription products flagged with ai_handoff_trigger
-- ============================================================
