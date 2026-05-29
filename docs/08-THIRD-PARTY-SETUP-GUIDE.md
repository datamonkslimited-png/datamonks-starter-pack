# DataMonks — Third-Party Platform Setup Guide

> Complete step-by-step instructions for setting up Meta (WhatsApp/Instagram/Messenger), M-Pesa, and Anthropic APIs with working code.

---

## Table of Contents

1. [Meta Developer Platform (WhatsApp + Instagram + Messenger)](#1-meta-developer-platform)
2. [M-Pesa Daraja API](#2-mpesa-daraja-api)
3. [Anthropic Claude API](#3-anthropic-claude-api)
4. [Cloudflare (DNS + SSL + CDN)](#4-cloudflare)
5. [AWS (S3 + Optional Hosting)](#5-aws)
6. [Environment Variables Checklist](#6-environment-variables-checklist)

---

## 1. Meta Developer Platform

### Overview
You need a Meta app to send and receive messages on WhatsApp, Instagram DM, and Messenger. This is the most complex third-party setup. Budget **2-3 hours** for your first time.

### Prerequisites
- A Facebook account (personal is fine to start)
- A phone number that can receive SMS (for verification)
- A business phone number for WhatsApp (different from personal)

---

### Step 1: Create a Meta Business Account

1. Go to https://business.facebook.com
2. Click "Create Account"
3. Enter your business name: **DataMonks AI** (or your preferred name)
4. Enter your name and business email
5. Verify your email

**Result:** You now have a Meta Business Account.

---

### Step 2: Create a Meta Developer App

1. Go to https://developers.facebook.com
2. Log in with your Facebook account
3. Click "My Apps" in the top right
4. Click "Create App"
5. Select app type: **Business**
6. App name: `datamonks-ai-prod` (or `datamonks-ai-dev` for testing)
7. App contact email: your email
8. Select **DataMonks AI** business account (from Step 1)
9. Click "Create App"

**Result:** You're on your app's dashboard. You'll see an **App ID** at the top.

---

### Step 3: Add WhatsApp Product

1. On your app's dashboard, click **"Add Product"**
2. Find **WhatsApp** and click "Set Up"
3. You'll be taken to the WhatsApp "Getting Started" page
4. Note down:
   - **Phone Number ID** (under the test phone number section)
   - **WhatsApp Business Account ID** (also on that page)
5. To add your own business phone number:
   - Click "Add phone number" in the left sidebar
   - Enter your business phone number
   - Choose how to verify (SMS or voice call)
   - Enter the verification code
   - Complete the business verification steps

**Important:** Start with the **test phone number** (pre-configured) for development. Switch to your real business number only after everything works.

---

### Step 4: Generate a Permanent Access Token

Meta tokens expire every 60 days. You need a permanent (never-expiring) token for production.

**Option A: System User Token (Recommended for Production)**

1. Go to https://business.facebook.com/settings/system-users
2. Click "Add" to create a new system user
3. Name: `datamonks-api-access`
4. Role: **Admin**
5. Click "Create System User"
6. Click on the new user, then "Generate Token"
7. Select your **DataMonks AI** app
8. Enable these permissions:
   - `whatsapp_business_management`
   - `whatsapp_business_messaging`
   - `instagram_basic`
   - `instagram_manage_messages`
   - `pages_messaging`
   - `business_management`
9. Click "Generate Token"
10. **Copy and save this token immediately** — you can't see it again

**Option B: Temporary Token (Quick Start for Testing)**

1. On your Meta app dashboard, click the tool icon (left sidebar)
2. Under "Access Tokens", generate a temporary token
3. This expires in 60 days — only use for initial testing

---

### Step 5: Configure Webhooks

Your backend needs a public URL for Meta to send messages to. For local development, use **ngrok**.

#### 5A: Install and Run ngrok

```bash
# Install ngrok (on WSL/Ubuntu)
curl -s https://ngrok-agent.s3.amazonaws.com/ngrok.asc | sudo tee /etc/apt/trusted.gpg.d/ngrok.asc >/dev/null
echo "deb https://ngrok-agent.s3.amazonaws.com buster main" | sudo tee /etc/apt/sources.list.d/ngrok.list
sudo apt update && sudo apt install ngrok

# Sign up at https://dashboard.ngrok.com/signup
# Get your authtoken from https://dashboard.ngrok.com/get-started/your-authtoken
ngrok config add-authtoken YOUR_NGROK_AUTHTOKEN

# Expose your local FastAPI backend (port 8000)
ngrok http 8000
```

**Copy the HTTPS URL** ngrok gives you (e.g., `https://abc123.ngrok.io`)

#### 5B: Configure Webhook in Meta App

1. In your Meta app dashboard, go to **WhatsApp > Configuration**
2. Under "Webhooks", click **"Edit"**
3. Callback URL: `https://YOUR_NGROK_URL/webhook`
   - Example: `https://abc123.ngrok.io/webhook`
4. Verify Token: Create any secret string (e.g., `datamonks_webhook_2024_secure`)
5. Click **"Verify and Save"**
6. Under "Webhook Fields", click **"Manage"**
7. Subscribe to these fields:
   - `messages`
   - `message_deliveries`
   - `message_reads`
   - `messaging_postbacks`

#### 5C: Set Verify Token in Your .env

```bash
# In your .env file
META_VERIFY_TOKEN=datamonks_webhook_2024_secure
META_APP_SECRET=YOUR_APP_SECRET_FROM_META_DASHBOARD
META_ACCESS_TOKEN=YOUR_PERMANENT_ACCESS_TOKEN
WHATSAPP_PHONE_NUMBER_ID=YOUR_PHONE_NUMBER_ID
```

**Get your App Secret:** On the Meta app dashboard, go to Settings > Basic. Click "Show" next to App Secret.

---

### Step 6: Webhook Verification Code

Your FastAPI backend already has this in `app/routers/webhooks.py`. Here's the key logic:

```python
# GET /webhook — Meta sends this to verify your endpoint
@app.get("/webhook")
async def verify_webhook(
    hub_mode: str = "",
    hub_challenge: str = "",
    hub_verify_token: str = ""
):
    if hub_mode == "subscribe" and hub_verify_token == settings.meta_verify_token:
        # MUST return the challenge as plain text (int)
        return int(hub_challenge)
    raise HTTPException(status_code=403, detail="Invalid verification token")

# POST /webhook — Meta sends messages here
@app.post("/webhook")
async def handle_webhook(request: Request):
    # 1. Verify signature (prevents fake requests)
    signature = request.headers.get("x-hub-signature-256", "")
    payload = await request.body()
    expected_sig = f"sha256={hmac.new(
        settings.meta_app_secret.encode(),
        payload,
        hashlib.sha256
    ).hexdigest()}"

    if signature != expected_sig:
        raise HTTPException(status_code=403, detail="Invalid signature")

    # 2. Process the message
    body = await request.json()
    for entry in body.get("entry", []):
        for change in entry.get("changes", []):
            if change.get("field") == "messages":
                value = change.get("value", {})
                messages = value.get("messages", [])
                for message in messages:
                    # Route to AI router
                    await process_incoming_message(message, value)

    # 3. Return 200 OK quickly (Meta retries if slow)
    return {"status": "ok"}
```

---

### Step 7: Test Your Webhook

```bash
# 1. Start your backend
cd backend
source venv/bin/activate
uvicorn app.main:app --reload --port 8000

# 2. In another terminal, start ngrok
ngrok http 8000

# 3. Copy the ngrok HTTPS URL

# 4. In Meta app dashboard, click "Verify and Save" on webhook config

# 5. Meta will send a GET request to your /webhook endpoint
# If successful, you'll see a green checkmark

# 6. Send a test message from Meta's test interface
# In your Meta app: WhatsApp > API Setup > "Send Message"
# Enter your test phone number and send a text message

# 7. Check your backend logs — you should see the incoming message
```

---

### Step 8: Add Instagram Messaging

#### 8A: Requirements
- An Instagram **Business** or **Creator** account (personal won't work)
- This account must be linked to your Meta Business Account

#### 8B: Connect Instagram

1. Go to https://business.facebook.com/settings/instagram_accounts
2. Click "Add Instagram Account"
3. Log in with your Instagram Business account credentials
4. Your Instagram account is now connected to your Meta Business

#### 8C: Enable Instagram in Your App

1. In your Meta app dashboard, click "Add Product"
2. Find **Instagram** and click "Set Up"
3. Under Instagram > Basic Display, add your Instagram Business account
4. Go to **Instagram > Webhooks**
5. Set the same webhook URL as WhatsApp: `https://YOUR_NGROK_URL/webhook`
6. Subscribe to: `mentions`, `messages`

#### 8D: Request Advanced Access (Required for DMs)

1. In your Meta app: App Review > Permissions and Features
2. Find `instagram_manage_messages`
3. Click "Request Advanced Access"
4. Complete the business verification process (Meta may review your app)

**Note:** Instagram DM access requires Meta approval. Start with WhatsApp (no approval needed) and add Instagram later.

---

### Step 9: Add Messenger

#### 9A: Requirements
- A Facebook **Page** for your business

#### 9B: Connect Messenger

1. In your Meta app dashboard, click "Add Product"
2. Find **Messenger** and click "Set Up"
3. Under "Token Generation", select your Facebook Page
4. Copy the **Page Access Token**
5. Go to **Messenger > Settings**
6. Under "Webhooks", click "Edit Events"
7. Callback URL: `https://YOUR_NGROK_URL/webhook`
8. Verify Token: same as WhatsApp
9. Subscribe to: `messages`, `messaging_postbacks`

---

### Step 10: Send Outbound Messages

Here's the code to send messages back to customers:

```python
# app/services/meta_messaging.py
import httpx
from app.core.config import settings

META_API_BASE = "https://graph.facebook.com/v18.0"

async def send_whatsapp_message(phone_number: str, message: str) -> dict:
    """Send a text message via WhatsApp Business API."""
    url = f"{META_API_BASE}/{settings.whatsapp_phone_number_id}/messages"
    headers = {
        "Authorization": f"Bearer {settings.meta_access_token}",
        "Content-Type": "application/json",
    }
    payload = {
        "messaging_product": "whatsapp",
        "recipient_type": "individual",
        "to": phone_number,
        "type": "text",
        "text": {"body": message},
    }

    async with httpx.AsyncClient() as client:
        response = await client.post(url, json=payload, headers=headers)
        response.raise_for_status()
        return response.json()


async def send_whatsapp_template(
    phone_number: str,
    template_name: str,
    language_code: str = "en",
    components: list = None,
) -> dict:
    """Send a pre-approved WhatsApp template message.

    Templates MUST be pre-approved by Meta before use.
    """
    url = f"{META_API_BASE}/{settings.whatsapp_phone_number_id}/messages"
    headers = {
        "Authorization": f"Bearer {settings.meta_access_token}",
        "Content-Type": "application/json",
    }
    payload = {
        "messaging_product": "whatsapp",
        "to": phone_number,
        "type": "template",
        "template": {
            "name": template_name,
            "language": {"code": language_code},
        },
    }
    if components:
        payload["template"]["components"] = components

    async with httpx.AsyncClient() as client:
        response = await client.post(url, json=payload, headers=headers)
        response.raise_for_status()
        return response.json()


async def send_interactive_buttons(
    phone_number: str,
    message: str,
    buttons: list,  # [{"id": "btn_1", "title": "Yes"}, ...]
) -> dict:
    """Send a message with interactive buttons (max 3 buttons)."""
    url = f"{META_API_BASE}/{settings.whatsapp_phone_number_id}/messages"
    headers = {
        "Authorization": f"Bearer {settings.meta_access_token}",
        "Content-Type": "application/json",
    }
    payload = {
        "messaging_product": "whatsapp",
        "recipient_type": "individual",
        "to": phone_number,
        "type": "interactive",
        "interactive": {
            "type": "button",
            "body": {"text": message},
            "action": {
                "buttons": [
                    {"type": "reply", "reply": {"id": b["id"], "title": b["title"]}}
                    for b in buttons[:3]  # Max 3 buttons
                ]
            },
        },
    }

    async with httpx.AsyncClient() as client:
        response = await client.post(url, json=payload, headers=headers)
        response.raise_for_status()
        return response.json()


async def send_instagram_dm(instagram_user_id: str, message: str) -> dict:
    """Send a DM via Instagram/Messenger API."""
    url = f"{META_API_BASE}/me/messages"
    headers = {
        "Authorization": f"Bearer {settings.meta_access_token}",
        "Content-Type": "application/json",
    }
    payload = {
        "recipient": {"id": instagram_user_id},
        "message": {"text": message},
    }

    async with httpx.AsyncClient() as client:
        response = await client.post(url, json=payload, headers=headers)
        response.raise_for_status()
        return response.json()
```

---

### Step 11: Create WhatsApp Message Templates

Templates must be **pre-approved by Meta** before sending to customers.

1. In your Meta app: WhatsApp > Message Templates
2. Click "Create Template"
3. Common templates for DataMonks:

**Template: `welcome_message`**
```
Category: UTILITY
Language: English

Hello {{1}}! Welcome to {{2}}.
I'm your AI assistant. I can help you with:
- Browse products and place orders
- Book appointments
- Answer questions
- Track your deliveries

How can I help you today?
```

**Template: `order_confirmation`**
```
Category: UTILITY
Language: English

Hi {{1}}! Your order {{2}} has been confirmed.
Total: KES {{3}}
Status: {{4}}

You can track your order here: {{5}}
```

**Template: `appointment_reminder`**
```
Category: APPOINTMENT_UPDATE
Language: English

Hi {{1}}! This is a reminder about your appointment:
Service: {{2}}
Date: {{3}}
Time: {{4}}
Branch: {{5}}

Reply CONFIRM to confirm or CANCEL to cancel.
```

---

### Common Meta Issues & Fixes

| Problem | Cause | Fix |
|---------|-------|-----|
| "Invalid verification token" | Token mismatch | Ensure `.env` META_VERIFY_TOKEN matches what you entered in Meta dashboard |
| "Invalid signature" | Wrong app secret | Copy the correct App Secret from Meta dashboard Settings > Basic |
| "Message not delivered" | Phone not registered | Register recipient number in Meta "To" field for testing |
| "Template not found" | Template not approved | Wait for Meta approval (usually 24 hours) or use test numbers |
| ngrok URL expired | Free ngrok URLs expire | Restart ngrok and update webhook URL in Meta dashboard |
| "Permission denied" | Token lacks scopes | Regenerate token with `whatsapp_business_messaging` permission |
| Instagram DMs not working | Need advanced access | Submit app for review in Meta App Review section |

---

## 2. M-Pesa Daraja API

### Overview
M-Pesa integration lets your AI assistant request payments via STK Push (customer enters PIN on their phone).

### Prerequisites
- Safaricom Developer Account
- A registered M-Pesa Shortcode (Paybill or Till Number)
- For testing: M-Pesa Sandbox credentials

---

### Step 1: Create Safaricom Developer Account

1. Go to https://developer.safaricom.co.ke
2. Click "Sign Up" and create an account
3. Verify your email
4. Log in to the portal

---

### Step 2: Create an App in Daraja

1. In the Safaricom portal, go to **My Apps**
2. Click **"Add a New App"**
3. App Name: `datamonks-payments`
4. Select API product: **Mpesa Sandbox**
5. Click "Create App"
6. You'll receive:
   - **Consumer Key**
   - **Consumer Secret**

**Save these immediately** — the secret is only shown once.

---

### Step 3: Configure Sandbox

1. Go to **API Simulator > M-Pesa Sandbox**
2. Note your:
   - **Shortcode** (e.g., 174379 — the test paybill)
   - **Passkey** (provided in the sandbox docs)
   - **Test MSISDN** (e.g., 254708374149 — test phone number)
3. For callback URL, use: `https://YOUR_NGROK_URL/webhook/mpesa/callback`

---

### Step 4: M-Pesa Integration Code

```python
# app/services/mpesa_service.py
import base64
import json
from datetime import datetime

import httpx
from app.core.config import settings

# ── Configuration ────────────────────────────────────────────────────────────

SANDBOX_BASE_URL = "https://sandbox.safaricom.co.ke"
PRODUCTION_BASE_URL = "https://api.safaricom.co.ke"

# Use sandbox for testing, production for live
BASE_URL = SANDBOX_BASE_URL if settings.mpesa_sandbox else PRODUCTION_BASE_URL

# Test credentials (sandbox)
DEFAULT_SHORTCODE = "174379"
DEFAULT_PASSKEY = "bfb279f9aa9bdbcf158e97dd71a467cd2e0c893059b10f78e6b72ada1ed2c919"


class MPesaService:
    """M-Pesa Daraja API integration for STK Push payments."""

    def __init__(self):
        self.consumer_key = settings.mpesa_consumer_key
        self.consumer_secret = settings.mpesa_consumer_secret
        self.shortcode = settings.mpesa_shortcode or DEFAULT_SHORTCODE
        self.passkey = settings.mpesa_passkey or DEFAULT_PASSKEY
        self.base_url = BASE_URL
        self._access_token: str | None = None

    # ── OAuth: Get Access Token ─────────────────────────────────────────────

    async def _get_access_token(self) -> str:
        """Get OAuth access token for M-Pesa API."""
        if self._access_token:
            return self._access_token

        url = f"{self.base_url}/oauth/v1/generate?grant_type=client_credentials"
        credentials = base64.b64encode(
            f"{self.consumer_key}:{self.consumer_secret}".encode()
        ).decode()

        async with httpx.AsyncClient() as client:
            response = await client.get(
                url,
                headers={"Authorization": f"Basic {credentials}"},
            )
            response.raise_for_status()
            data = response.json()
            self._access_token = data["access_token"]
            return self._access_token

    # ── STK Push: Request Payment ───────────────────────────────────────────

    async def initiate_stk_push(
        self,
        phone_number: str,
        amount: int,
        account_reference: str = "DataMonks",
        transaction_desc: str = "Payment for order",
        callback_url: str | None = None,
    ) -> dict:
        """Send STK Push request to customer's phone.

        The customer receives a popup on their phone to enter their M-Pesa PIN.

        Args:
            phone_number: Customer phone in format 2547XXXXXXXX
            amount: Amount in KES (integer)
            account_reference: Shows on customer's M-Pesa statement
            transaction_desc: Description of the transaction
            callback_url: Your webhook URL for payment confirmation

        Returns:
            dict with MerchantRequestID, CheckoutRequestID, etc.
        """
        access_token = await self._get_access_token()

        # Generate timestamp in format YYYYMMDDHHMMSS
        timestamp = datetime.now().strftime("%Y%m%d%H%M%S")

        # Generate password: base64(shortcode + passkey + timestamp)
        password = base64.b64encode(
            f"{self.shortcode}{self.passkey}{timestamp}".encode()
        ).decode()

        # Format phone number
        formatted_phone = self._format_phone(phone_number)

        payload = {
            "BusinessShortCode": self.shortcode,
            "Password": password,
            "Timestamp": timestamp,
            "TransactionType": "CustomerPayBillOnline",
            "Amount": amount,
            "PartyA": formatted_phone,
            "PartyB": self.shortcode,
            "PhoneNumber": formatted_phone,
            "CallBackURL": callback_url or f"{settings.api_base_url}/webhook/mpesa/callback",
            "AccountReference": account_reference,
            "TransactionDesc": transaction_desc,
        }

        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{self.base_url}/mpesa/stkpush/v1/processrequest",
                json=payload,
                headers={"Authorization": f"Bearer {access_token}"},
            )
            response.raise_for_status()
            return response.json()

    # ── Query Payment Status ────────────────────────────────────────────────

    async def query_stk_status(self, checkout_request_id: str) -> dict:
        """Check the status of an STK Push request."""
        access_token = await self._get_access_token()
        timestamp = datetime.now().strftime("%Y%m%d%H%M%S")
        password = base64.b64encode(
            f"{self.shortcode}{self.passkey}{timestamp}".encode()
        ).decode()

        payload = {
            "BusinessShortCode": self.shortcode,
            "Password": password,
            "Timestamp": timestamp,
            "CheckoutRequestID": checkout_request_id,
        }

        async with httpx.AsyncClient() as client:
            response = await client.post(
                f"{self.base_url}/mpesa/stkpushquery/v1/query",
                json=payload,
                headers={"Authorization": f"Bearer {access_token}"},
            )
            response.raise_for_status()
            return response.json()

    # ── Handle Callback ─────────────────────────────────────────────────────

    @staticmethod
    def process_callback(callback_body: dict) -> dict:
        """Process M-Pesa callback webhook.

        This is called when M-Pesa sends the payment result to your webhook.

        Returns parsed payment result with status, receipt number, etc.
        """
        stk_callback = callback_body.get("Body", {}).get("stkCallback", {})

        result_code = stk_callback.get("ResultCode")
        result_desc = stk_callback.get("ResultDesc")
        checkout_request_id = stk_callback.get("CheckoutRequestID")
        merchant_request_id = stk_callback.get("MerchantRequestID")

        # ResultCode 0 = success
        is_success = result_code == 0

        payment_info = {
            "success": is_success,
            "result_code": result_code,
            "result_description": result_desc,
            "checkout_request_id": checkout_request_id,
            "merchant_request_id": merchant_request_id,
            "mpesa_receipt": None,
            "transaction_date": None,
            "phone_number": None,
            "amount": None,
        }

        if is_success:
            # Extract payment details from callback metadata
            callback_metadata = stk_callback.get("CallbackMetadata", {}).get("Item", [])
            for item in callback_metadata:
                name = item.get("Name")
                value = item.get("Value")
                if name == "MpesaReceiptNumber":
                    payment_info["mpesa_receipt"] = value
                elif name == "TransactionDate":
                    payment_info["transaction_date"] = str(value)
                elif name == "PhoneNumber":
                    payment_info["phone_number"] = str(value)
                elif name == "Amount":
                    payment_info["amount"] = value

        return payment_info

    # ── Helpers ─────────────────────────────────────────────────────────────

    @staticmethod
    def _format_phone(phone: str) -> str:
        """Format phone number to 2547XXXXXXXX format.

        Handles:
        - 07XXXXXXXX -> 2547XXXXXXXX
        - 011XXXXXXX -> 25411XXXXXXX
        - +2547XXXXXXXX -> 2547XXXXXXXX
        - 2547XXXXXXXX -> 2547XXXXXXXX (unchanged)
        """
        phone = phone.strip().replace(" ", "").replace("-", "")
        if phone.startswith("+"):
            phone = phone[1:]
        if phone.startswith("0"):
            phone = "254" + phone[1:]
        return phone


# ── Singleton ────────────────────────────────────────────────────────────────

mpesa_service = MPesaService()
```

---

### Step 5: M-Pesa Callback Webhook

Add this to your webhooks router:

```python
# Add to app/routers/webhooks.py

@router.post("/webhook/mpesa/callback")
async def mpesa_callback(request: Request):
    """Receive M-Pesa STK Push payment confirmation."""
    body = await request.json()

    # Process the callback
    result = MPesaService.process_callback(body)

    if result["success"]:
        # Payment successful — update order, notify customer
        logger.info(
            "M-Pesa payment successful: Receipt=%s, Amount=%s",
            result["mpesa_receipt"],
            result["amount"],
        )

        # TODO: Update order status to "paid"
        # TODO: Send confirmation message to customer via WhatsApp
        # TODO: Emit Socket.IO event for dashboard

    else:
        # Payment failed
        logger.warning(
            "M-Pesa payment failed: Code=%s, Desc=%s",
            result["result_code"],
            result["result_description"],
        )

    # Always return 200 OK to M-Pesa
    return {"status": "ok"}
```

---

### Step 6: Test M-Pesa Integration

```python
# Test script: test_mpesa.py
import asyncio
from app.services.mpesa_service import mpesa_service

async def test_stk_push():
    """Test STK Push with sandbox credentials."""
    result = await mpesa_service.initiate_stk_push(
        phone_number="254708374149",  # Sandbox test number
        amount=10,  # Test with small amount
        account_reference="TEST-ORDER-001",
        transaction_desc="Test payment",
    )
    print(f"STK Push Result: {result}")
    return result

# Run test
# result = asyncio.run(test_stk_push())
```

---

### M-Pesa Sandbox Test Credentials

| Credential | Value |
|------------|-------|
| **Shortcode** | 174379 |
| **Passkey** | bfb279f9aa9bdbcf158e97dd71a467cd2e0c893059b10f78e6b72ada1ed2c919 |
| **Test Phone** | 254708374149 |
| **Test PIN** | Any 4 digits (sandbox doesn't validate) |

---

## 3. Anthropic Claude API

### Overview
Claude powers your AI assistant. You'll use two models:
- **Claude 3 Haiku** — Fast, cheap for simple tasks (greetings, FAQs)
- **Claude 3.5 Sonnet** — Powerful for complex reasoning (recommendations, multilingual)

### Step 1: Get API Key

1. Go to https://console.anthropic.com
2. Sign up with your email
3. Verify your email
4. Go to **Settings > API Keys**
5. Click "Create Key"
6. Name: `datamonks-prod`
7. **Copy the key immediately** — you can't see it again
8. Note: You get $5 free credits to start

### Step 2: Set Environment Variable

```bash
# In your .env file
ANTHROPIC_API_KEY=sk-ant-api03-your-key-here
```

### Step 3: Test the API

```python
# Quick test script
import asyncio
from anthropic import AsyncAnthropic

client = AsyncAnthropic(api_key="your-key")

async def test():
    message = await client.messages.create(
        model="claude-3-haiku-20240307",
        max_tokens=150,
        messages=[{
            "role": "user",
            "content": "Say 'DataMonks AI is ready!' in Swahili"
        }]
    )
    print(message.content[0].text)

asyncio.run(test())
```

### Expected Response
```
"DataMonks AI iko tayari!"
```

---

## 4. Cloudflare

### Overview
Cloudflare provides DNS, SSL, CDN, and DDoS protection for your domain.

### Step 1: Register/Transfer Domain

1. Go to https://dash.cloudflare.com/sign-up
2. Add your domain (e.g., `datamonks.ai` or `datamonks.co.ke`)
3. Cloudflare will scan existing DNS records
4. Update nameservers at your domain registrar to Cloudflare's

### Step 2: DNS Configuration

Add these DNS records in Cloudflare:

| Type | Name | Content | Proxy Status |
|------|------|---------|--------------|
| A | `@` | Your server IP | Proxied |
| A | `www` | Your server IP | Proxied |
| A | `api` | Your server IP | Proxied |
| CNAME | `ws` | Your server domain | DNS Only |

### Step 3: SSL/TLS

1. In Cloudflare: SSL/TLS > Overview
2. Set to **Full (strict)**
3. Enable "Always Use HTTPS"

### Step 4: Page Rules (Optional)

Create rules for:
- API caching bypass: `api.yourdomain.com/*` → Cache Level: Bypass
- WebSocket support: `ws.yourdomain.com/*` → Disable Performance

---

## 5. AWS (S3 + Optional Hosting)

### Overview
AWS S3 stores product images, receipts, and media files.

### Step 1: Create AWS Account

1. Go to https://aws.amazon.com
2. Click "Create an AWS Account"
3. Follow signup process
4. Complete identity verification

### Step 2: Create S3 Bucket

1. Go to **S3 > Create Bucket**
2. Bucket name: `datamonks-media-prod`
3. Region: `af-south-1` (South Africa) or `eu-west-1` (Ireland)
4. Block ALL public access (we'll use signed URLs)
5. Enable versioning
6. Create bucket

### Step 3: Create IAM User

1. Go to **IAM > Users > Create User**
2. User name: `datamonks-app`
3. Attach policy: `AmazonS3FullAccess` (or create a custom policy)
4. Create access key
5. **Save Access Key ID and Secret Access Key**

### Step 4: S3 Upload Code

```python
# app/services/storage.py
import uuid
from datetime import timedelta

import boto3
from botocore.config import Config
from app.core.config import settings

s3_client = boto3.client(
    "s3",
    aws_access_key_id=settings.aws_access_key_id,
    aws_secret_access_key=settings.aws_secret_access_key,
    region_name=settings.aws_region,
    config=Config(signature_version="s3v4"),
)

BUCKET_NAME = settings.aws_s3_bucket


async def upload_file(file_content: bytes, filename: str, tenant_id: str) -> str:
    """Upload a file to S3. Returns the S3 key."""
    # Organize by tenant for isolation
    key = f"tenants/{tenant_id}/{uuid.uuid4()}-{filename}"

    s3_client.put_object(
        Bucket=BUCKET_NAME,
        Key=key,
        Body=file_content,
        ContentType=_guess_content_type(filename),
    )
    return key


async def get_signed_url(s3_key: str, expiration_hours: int = 1) -> str:
    """Generate a presigned URL for temporary access."""
    url = s3_client.generate_presigned_url(
        "get_object",
        Params={"Bucket": BUCKET_NAME, "Key": s3_key},
        ExpiresIn=int(timedelta(hours=expiration_hours).total_seconds()),
    )
    return url


def _guess_content_type(filename: str) -> str:
    """Guess MIME type from filename extension."""
    ext = filename.split(".")[-1].lower() if "." in filename else ""
    types = {
        "jpg": "image/jpeg",
        "jpeg": "image/jpeg",
        "png": "image/png",
        "gif": "image/gif",
        "pdf": "application/pdf",
        "mp4": "video/mp4",
    }
    return types.get(ext, "application/octet-stream")
```

---

## 6. Environment Variables Checklist

Once you've completed all setups, your `.env` file should look like this:

```bash
# ══════════════════════════════════════════════════════════════
# DataMonks — Environment Configuration
# ══════════════════════════════════════════════════════════════

# ── Application ──────────────────────────────────────────────
APP_ENV=development
DEBUG=true
LOG_LEVEL=info
API_BASE_URL=https://your-ngrok-or-domain.com
FRONTEND_URL=https://your-frontend-domain.com

# ── Database (PostgreSQL + PostGIS) ──────────────────────────
POSTGRES_USER=datamonks
POSTGRES_PASSWORD=your-secure-password-here
POSTGRES_DB=datamonks
DATABASE_URL=postgresql+asyncpg://datamonks:your-password@localhost:5432/datamonks

# ── Redis ────────────────────────────────────────────────────
REDIS_URL=redis://localhost:6379/0
REDIS_PASSWORD=your-redis-password

# ── JWT Authentication ───────────────────────────────────────
JWT_SECRET=your-super-secret-jwt-key-change-this
JWT_ALGORITHM=HS256
JWT_EXPIRATION_HOURS=24

# ── Meta / WhatsApp ──────────────────────────────────────────
META_APP_SECRET=your-meta-app-secret
META_VERIFY_TOKEN=datamonks_webhook_2024_secure
META_ACCESS_TOKEN=your-permanent-access-token
WHATSAPP_PHONE_NUMBER_ID=your-phone-number-id

# ── AI / Anthropic ───────────────────────────────────────────
ANTHROPIC_API_KEY=sk-ant-api03-your-key
AI_ROUTER_DEFAULT_MODEL=claude-3-haiku-20240307

# ── M-Pesa ───────────────────────────────────────────────────
MPESA_SANDBOX=true
MPESA_CONSUMER_KEY=your-consumer-key
MPESA_CONSUMER_SECRET=your-consumer-secret
MPESA_PASSKEY=your-passkey
MPESA_SHORTCODE=174379

# ── AWS S3 ───────────────────────────────────────────────────
AWS_ACCESS_KEY_ID=your-access-key
AWS_SECRET_ACCESS_KEY=your-secret-key
AWS_S3_BUCKET=datamonks-media-prod
AWS_REGION=af-south-1

# ── Rate Limiting ────────────────────────────────────────────
RATE_LIMIT_RPM=60
RATE_LIMIT_AI_TOKENS_PER_TENANT=10000

# ── Sentry (Error Tracking) ──────────────────────────────────
SENTRY_DSN=your-sentry-dsn (optional)
```

---

## Quick Verification Checklist

After completing each setup, verify it works:

- [ ] Meta app created at developers.facebook.com
- [ ] WhatsApp test message sent and received
- [ ] Webhook verification successful (green checkmark)
- [ ] M-Pesa sandbox account created
- [ ] STK Push test sent and confirmed
- [ ] Anthropic API key generated and tested
- [ ] S3 bucket created and file upload tested
- [ ] All credentials filled in `.env`
- [ ] Backend starts without errors (`make up`)
- [ ] Frontend loads (`http://localhost:3000`)

---

## Support Resources

| Platform | Documentation | Support |
|----------|--------------|---------|
| Meta/WhatsApp | https://developers.facebook.com/docs/whatsapp | https://developers.facebook.com/support |
| M-Pesa Daraja | https://developer.safaricom.co.ke/docs | developer@safaricom.co.ke |
| Anthropic | https://docs.anthropic.com | support@anthropic.com |
| Cloudflare | https://developers.cloudflare.com | https://support.cloudflare.com |
| AWS | https://docs.aws.amazon.com | AWS Console Support |
