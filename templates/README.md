# DataMonks AI Business Assistant Platform — Starter Pack

## Complete Business Templates for African SMEs

This starter pack contains **5 production-ready business templates** for the DataMonks AI Business Assistant Platform, a multi-tenant SaaS designed for African small and medium enterprises (SMEs).

---

## What's Included

| Template | Business Type | File | Records |
|----------|--------------|------|---------|
| **01 Bakery** | Cake Shop / Bakery | `01_bakery_template.sql` | 11 products, 4 services, 3 customers, 5 messages, 2 bookings |
| **02 Salon** | Hair Salon / Spa | `02_salon_template.sql` | 11 services, 3 customers, 5 messages, 3 bookings |
| **03 Safari** | Travel / Safari Company | `03_safari_template.sql` | 10 packages, 2 add-ons, 5 customers, 5 messages, 2 bookings |
| **04 Retail** | Electronics / General Retail | `04_retail_template.sql` | 14 products, 4 categories, 3 customers, 5 messages |
| **05 Pharmacy** | Pharmacy Chain | `05_pharmacy_template.sql` | 15 products, 3 services, 3 customers, 10 messages (5 scenarios) |
| **AI Prompts** | System prompts for all 5 | `ai_prompts.py` | 5 complete prompts (200+ lines each) |

---

## Quick Start

### 1. Choose a Template

Select the template that matches your business type:

```bash
# Bakery / Cake Shop
01_bakery_template.sql

# Salon / Spa
02_salon_template.sql

# Safari / Travel
03_safari_template.sql

# Electronics / Retail
04_retail_template.sql

# Pharmacy
05_pharmacy_template.sql
```

### 2. Load the SQL

Run the SQL file against your PostgreSQL database (with PostGIS extension):

```bash
# Load bakery template
psql -U your_user -d datamonks -f 01_bakery_template.sql

# Or inside psql
\i /path/to/01_bakery_template.sql
```

**Prerequisites:**
- PostgreSQL 14+ with PostGIS extension
- Required tables must exist: `tenants`, `users`, `branches`, `categories`, `products`, `services`, `customers`, `messages`, `bookings`
- All SQL uses `"metadata"` (quoted) to avoid SQLAlchemy reserved word conflicts

### 3. Configure the AI Prompt

Load the corresponding system prompt in Python:

```python
from ai_prompts import get_prompt_for_claude, get_welcome_message, get_template_config

# Get the AI system prompt for bakery
system_prompt = get_prompt_for_claude("bakery")

# Get the welcome message (first message to customers)
welcome = get_welcome_message("bakery")

# Get feature configuration
config = get_template_config("bakery")
# Returns: features_enabled, tone_profile, tool_priorities, etc.
```

### 4. Initialize the AI Assistant

```python
import anthropic
from ai_prompts import get_prompt_for_claude, get_welcome_message

# Initialize Claude with the template prompt
client = anthropic.Anthropic(api_key="your_api_key")

def create_conversation(template_name: str):
    system_prompt = get_prompt_for_claude(template_name)
    welcome_msg = get_welcome_message(template_name)
    
    return {
        "system": system_prompt,
        "welcome_message": welcome_msg
    }

# Start a bakery conversation
conv = create_conversation("bakery")

# Send welcome message
response = client.messages.create(
    model="claude-3-5-sonnet-20241022",
    system=conv["system"],
    messages=[
        {"role": "assistant", "content": conv["welcome_message"]}
    ]
)
```

---

## Template Structure

Each SQL template creates the following records:

### 1. Tenant
- Business name, contact info, location, branding
- Business hours, delivery settings, M-Pesa details
- Social media links, specialties

### 2. Owner User
- Admin account with hashed password
- Role-based access (owner)
- WhatsApp Business and notification preferences

### 3. Branches (with PostGIS coordinates)
- Real Kenyan locations with exact lat/lng
- ST_Point geometry for location-based features
- Branch-specific hours, facilities, managers

### 4. Categories
- Product/service categories
- Sort order, descriptions
- Category-specific metadata

### 5. Products or Services
- Complete catalog with names, descriptions, prices (KES)
- SKU codes, stock quantities, units
- Tags and rich JSONB attributes
- Variants (sizes, tiers) stored in metadata
- For pharmacy: prescription flags, dosage info, side effects

### 6. Customers
- Sample customers with realistic Kenyan details
- Tags for segmentation
- Rich metadata: preferences, order history, notes

### 7. Messages
- Realistic conversation samples
- English + Swahili/Sheng mixed language
- Direction (incoming/outgoing), channel (whatsapp)
- Conversation context in metadata

### 8. Bookings
- Service appointments with status
- Date/time, duration, notes
- Rich metadata with service details

---

## Template Details

### Bakery Template (01)
**Business:** Taste of Africa Bakery, Nairobi
**Products:** Birthday cakes, wedding cakes, cupcakes, croissants, sourdough, mandazi, cookies, custom cakes
**Services:** Cake consultation, tasting session, delivery, same-day rush
**Highlights:**
- Cake variants (1kg/2kg/3kg, 3-tier/4-tier/5-tier)
- Custom cake with consultation requirement
- Swahili/English conversation examples
- Real Nairobi locations (CBD Kimathi St, Westlands Sarit)

### Salon Template (02)
**Business:** Tausi Salon & Spa, Westlands
**Services:** Box braids, locs retwist, wash & blowdry, coloring, treatments, massage, manicure, pedicure, facial, waxing, cornrows
**Highlights:**
- Tiered pricing (short/medium/long hair)
- Treatment type options
- Sheng-heavy conversation ("Niaje, uko na slot ya retwist kesho?")
- Booking with cancellation policy

### Safari Template (03)
**Business:** Hemingways African Safaris, Karen
**Packages:** Maasai Mara, Amboseli, Diani, Tsavo, Mount Kenya, Samburu, Nakuru, Flying Safari, Family, Honeymoon
**Highlights:**
- Detailed package attributes (duration, group size, includes)
- Lead qualification conversations
- Professional consultative tone
- International customer mix
- Luxury positioning

### Retail Template (04)
**Business:** Nairobi Electronics Hub, CBD & Westlands
**Products:** Smartphones, headphones, power banks, chargers, cases, screen protectors, TV, fan, extension cables, smart band, speaker, earbuds, TV mount
**Highlights:**
- Realistic tech pricing
- Bundle recommendations
- Product specs as JSONB attributes
- Same-day delivery workflow

### Pharmacy Template (05)
**Business:** GoodLife Pharmacy Kenya (3 branches)
**Products:** Panadol, Brufen, Amoxil, cough syrup, antihistamines, antacids, ORS, vitamins, omega-3, sunscreen, sanitizer, first aid, thermometer
**Prescription meds:** Amoxicillin, Metformin, Amlodipine (flagged)
**Highlights:**
- Medical disclaimers in every message
- Prescription handoff triggers
- Side effects and contraindications in attributes
- Pediatric medication counseling example
- Emergency protocol
- PPB license references

---

## Customizing a Template

### Change Business Information

Edit the tenant INSERT at the top of the SQL file:

```sql
-- Change these values
name,                    -- 'Your Business Name'
slug,                    -- 'your-business-slug'
description,             -- 'Your business description'
phone,                   -- 'Your phone number'
email,                   -- 'Your email'
address,                 -- 'Your address'
"metadata"->>'mpesa_till' -- 'Your M-Pesa till'
```

### Change Products/Services

Find the products INSERT section and modify:

```sql
-- Add, remove, or edit products
name,        -- Product name
price_kes,   -- Price in Kenyan Shillings
quantity,    -- Stock level
tags,        -- Search tags
attributes,  -- JSONB with specs, variants, etc.
"metadata"   -- JSONB with images, popularity, etc.
```

### Change AI Personality

Edit the Python file `ai_prompts.py`:

```python
# Find the template's SYSTEM_PROMPT
BAKERY_SYSTEM_PROMPT = """
  # Edit personality, tone, Swahili usage
  # Add/remove products from catalog awareness
  # Change handoff triggers
  # Modify conversation examples
"""

# Edit tone configuration
BAKERY_TONE_PROFILE = {
    "formality": "friendly_casual",  # Change as needed
    "swahili_frequency": "light",     # none/light/medium/heavy
    # ...
}
```

### Change Welcome Message

```python
BAKERY_WELCOME_MESSAGE = """
Your custom welcome message here...
"""
```

### Enable/Disable Features

```python
BAKERY_FEATURES_ENABLED = {
    "online_catalog": True,      # Toggle features
    "delivery": True,
    "loyalty_program": False,    # Enable when ready
    # ...
}
```

---

## Switching Between Templates

To switch a tenant from one template to another:

```python
from ai_prompts import get_prompt_for_claude, get_template_config

# Current: bakery
# Switch to: retail

def switch_template(tenant_id: str, new_template: str):
    # 1. Load new system prompt
    new_prompt = get_prompt_for_claude(new_template)
    
    # 2. Load new configuration
    config = get_template_config(new_template)
    
    # 3. Update tenant in database
    db.execute("""
        UPDATE tenants 
        SET business_type = %s,
            "metadata" = "metadata" || %s
        WHERE id = %s
    """, [new_template, json.dumps(config), tenant_id])
    
    # 4. Update AI assistant configuration
    ai.update_system_prompt(tenant_id, new_prompt)
    
    # 5. Optionally load new seed data
    # db.load_sql(f"{new_template}_template.sql")

# Switch tenant to retail
switch_template("tenant-uuid-here", "retail")
```

---

## Creating a Custom Template

### Step 1: Create the SQL File

Copy an existing template as a starting point:

```bash
cp 01_bakery_template.sql 06_my_custom_template.sql
```

Modify:
- Tenant information
- Products/services catalog
- Customers and sample data
- Messages and conversations

### Step 2: Create the AI Prompt

Add to `ai_prompts.py`:

```python
# New template prompt
CUSTOM_SYSTEM_PROMPT = """
Your complete system prompt here...
Must include: identity, tone, catalog, pricing, tools, handoff rules, examples
"""

CUSTOM_WELCOME_MESSAGE = """Your welcome message"""

CUSTOM_TOOL_PRIORITIES = ["tool1", "tool2", ...]
CUSTOM_FEATURES_ENABLED = {"feature": True, ...}
CUSTOM_TONE_PROFILE = {"formality": "...", ...}
CUSTOM_RESTRICTED_TOPICS = ["topic1", ...]
CUSTOM_HANDOFF_TRIGGERS = ["trigger1", ...]
```

### Step 3: Register the Template

Add to the `TEMPLATES` dictionary:

```python
TEMPLATES = {
    # ... existing templates ...
    "custom": {
        "system_prompt": CUSTOM_SYSTEM_PROMPT,
        "welcome_message": CUSTOM_WELCOME_MESSAGE,
        "tool_priorities": CUSTOM_TOOL_PRIORITIES,
        "features_enabled": CUSTOM_FEATURES_ENABLED,
        "tone_profile": CUSTOM_TONE_PROFILE,
        "restricted_topics": CUSTOM_RESTRICTED_TOPICS,
        "handoff_triggers": CUSTOM_HANDOFF_TRIGGERS,
    },
}
```

### Step 4: Test

```python
from ai_prompts import get_template

template = get_template("custom")
print(f"Prompt length: {len(template['system_prompt'])}")
print(f"Features: {template['features_enabled']}")
```

---

## File Reference

```
datamonks-starter-pack/
└── templates/
    ├── 01_bakery_template.sql      # Bakery / Cake Shop
    ├── 02_salon_template.sql       # Salon / Spa
    ├── 03_safari_template.sql      # Safari / Travel
    ├── 04_retail_template.sql      # Electronics / Retail
    ├── 05_pharmacy_template.sql    # Pharmacy
    ├── ai_prompts.py               # AI system prompts (all 5)
    └── README.md                   # This file
```

---

## Key Design Decisions

### Quoted `metadata` Column

All SQL files use `"metadata"` (with double quotes) for the JSONB metadata column. This avoids conflicts with SQLAlchemy's reserved `metadata` attribute.

```sql
-- Correct (quoted)
"metadata" JSONB DEFAULT '{}'

-- This would cause SQLAlchemy issues
metadata JSONB DEFAULT '{}'  -- DON'T DO THIS
```

### Kenyan Localization

- **Currency:** All prices in KES (Kenyan Shillings)
- **Phone numbers:** +2547XXXXXXXX format
- **Locations:** Real Nairobi coordinates (PostGIS points)
- **Languages:** Swahili/Sheng mixed with English
- **Payment:** M-Pesa (Lipa na M-Pesa / Buy Goods)
- **Delivery:** Nairobi-focused with realistic fees

### Tenant Isolation

All records use UUIDs prefixed with the tenant ID pattern:
```
550e8400-e29b-41d4-a716-446655440001  # Bakery tenant
550e8400-e29b-41d4-a716-446655440002  # Salon tenant
...
```

This ensures clean multi-tenant isolation when multiple templates are loaded.

---

## Testing

### SQL Validation

```bash
# Check SQL syntax (without executing)
psql -U your_user -d datamonks --single-transaction \
  -f 01_bakery_template.sql 2>&1 | head -20

# Dry run (rollback after)
psql -U your_user -d datamonks -c "BEGIN; \i 01_bakery_template.sql; ROLLBACK;"
```

### Python Prompt Validation

```bash
# Check all prompts load correctly
cd /path/to/templates
python ai_prompts.py
```

Expected output:
```
DataMonks AI Business Assistant — Available Templates:
==================================================

📋 BAKERY
   System Prompt: 8,245 chars
   Welcome Message: 892 chars
   Features: 10
   Handoff Triggers: 8

📋 SALON
   ...
```

### Integration Test

```python
from ai_prompts import get_prompt_for_claude, list_templates

for template in list_templates():
    prompt = get_prompt_for_claude(template)
    assert len(prompt) > 2000, f"{template} prompt too short"
    assert "TENANT" not in prompt.upper(), f"{template} has placeholder text"
    print(f"✅ {template}: {len(prompt):,} chars")

print("\nAll templates validated!")
```

---

## Troubleshooting

### PostGIS Error

If you get `function st_setsrid does not exist`:

```sql
-- Enable PostGIS extension
CREATE EXTENSION IF NOT EXISTS postgis;
```

### Metadata Column Error

If SQLAlchemy complains about `metadata`:

```python
# In your SQLAlchemy model, use mapped_column with quotes
from sqlalchemy import Column, text
from sqlalchemy.dialects.postgresql import JSONB

metadata = Column("metadata", JSONB, server_default=text("'{}'"))
```

### Foreign Key Errors

If inserting records fails with FK violations, ensure your base tables exist:

```sql
-- Required tables must be created first
tenants, users, branches, categories, products, services, customers, messages, bookings
```

---

## License & Usage

These templates are provided as part of the DataMonks AI Business Assistant Platform. They are designed to be immediately usable for Kenyan and African SMEs, with full support for:

- M-Pesa mobile payments
- WhatsApp Business integration
- Swahili/Sheng multilingual conversations
- Local business practices and customs
- Mobile-first customer interactions

---

## Support

For questions or issues:
- Platform docs: https://docs.datamonks.io
- Support email: support@datamonks.io
- Kenya office: +254712345678

---

*Built with 💚 for African SMEs — DataMonks AI Business Assistant Platform*
