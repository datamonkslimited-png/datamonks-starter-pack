# DataMonks AI — Meta Developer Platform Complete Setup Guide

> **Document Version:** 1.0  
> **Last Updated:** January 2025  
> **Applies To:** DataMonks AI Business Assistant Platform v1.0  
> **Target Audience:** Backend engineers, DevOps, Technical founders  
> **Estimated Setup Time:** 3–4 hours (first time) | 45 minutes (repeat)

---

## Table of Contents

1. [Prerequisites](#1-prerequisites)
2. [Step 1: Create Your Meta App](#2-step-1-create-your-meta-app-at-developersfacebookcom)
3. [Step 2: Add the WhatsApp Product](#3-step-2-add-the-whatsapp-product)
4. [Step 3: Add the Instagram Product](#4-step-3-add-the-instagram-product)
5. [Step 4: Add the Messenger Product](#5-step-4-add-the-messenger-product)
6. [Step 5: Generate a Permanent Access Token](#6-step-5-generate-a-permanent-access-token)
7. [Step 6: Configure Webhooks](#7-step-6-configure-webhooks)
8. [Step 7: Subscribe to Webhook Fields](#8-step-7-subscribe-to-webhook-fields)
9. [Step 8: Configure WhatsApp Business Phone Number](#9-step-8-configure-whatsapp-business-phone-number)
10. [Step 9: Message Templates Setup](#10-step-9-message-templates-setup)
11. [Step 10: Instagram-Specific Setup](#11-step-10-instagram-specific-setup)
12. [Webhook Code Reference](#12-webhook-code-reference)
13. [Outbound Messaging Code](#13-outbound-messaging-code-reference)
14. [Testing with cURL](#14-testing-with-curl)
15. [Moving from Sandbox to Production](#15-moving-from-sandbox-to-production)
16. [Kenya-Specific Notes](#16-kenya-specific-notes)
17. [Troubleshooting](#17-troubleshooting)
18. [Quick Reference Checklist](#18-quick-reference-checklist)

---

## 1. Prerequisites

Before you begin, ensure you have the following ready. Without these, your app will not be approved for production use.

| Requirement | Why It's Needed | How to Prepare |
|-------------|-----------------|----------------|
| **Meta Business Account** | Every app must be associated with a verified business | Create at [business.facebook.com](https://business.facebook.com). Use your **registered business name** exactly as it appears on your certificate of incorporation. |
| **Verified Business Domain** | Required for production webhooks and oAuth | Add and verify your domain in Business Manager (BM → Brand Safety → Domains). Upload the HTML verification file or add DNS TXT record. |
| **Privacy Policy URL** | Mandatory for app review | Host a privacy policy page on your verified domain. Must comply with **Kenya Data Protection Act 2019**. See template below. |
| **Terms of Service URL** | Mandatory for app review | Host a ToS page on your verified domain. |
| **Data Deletion Callback URL** | GDPR/compliance requirement | An endpoint that handles user data deletion requests. |
| **Business Logo (1024x1024)** | App review requirement | PNG with transparent background. |
| **Facebook Page** | Required for Messenger and Instagram | A published, active Facebook Page representing your business. |
| **Instagram Business Account** | Required for Instagram messaging | Convert a personal IG account to Business/Creator. Connect it to your Facebook Page. |
| **WhatsApp Business Account (WABA)** | Required for WhatsApp messaging | Created automatically when you add the WhatsApp product. You will need a phone number that can receive SMS/calls for verification. |
| **Backend Server (FastAPI)** | Must be publicly accessible | Your FastAPI backend must be deployed with a public HTTPS URL (e.g., `https://api.datamonks.ai`). Local development requires a tunnel (ngrok/Cloudflare Tunnel). |
| **SSL Certificate (valid)** | Meta requires HTTPS | Use Let's Encrypt (free) or Cloudflare (recommended). |

### Kenya-Specific Compliance Note

Your **Privacy Policy** must explicitly reference:
- The **Data Protection Act 2019** (Kenya)
- **Office of the Data Protection Commissioner (ODPC)**
- User rights: access, rectification, erasure, portability
- Contact details for your Data Protection Officer
- Explicit consent collection for AI-powered processing

---

## 2. Step 1: Create Your Meta App at developers.facebook.com

### 2.1 Navigate and Create

1. Go to **[developers.facebook.com/apps](https://developers.facebook.com/apps)**
2. Click **"Create App"** (top-right corner)
3. In the modal, select app type: **"Business"**
4. Fill in the app details:

| Field | Recommended Value | Notes |
|-------|------------------|-------|
| **App Name** | `DataMonks AI` | Use your product name. No "WhatsApp" or "Instagram" in the name. |
| **App Contact Email** | `dev@datamonks.ai` | Must be a business domain email. |
| **Business Account** | Select your verified Meta Business Account | If not shown, you need Business Manager verification first. |
| **Purpose** | "I don't want to connect a business portfolio yet" (select during setup) | You can connect later. |

5. Click **"Create App"**
6. You will be redirected to the **App Dashboard**

### 2.2 Initial Dashboard View

After creation, you see:

```
┌──────────────────────────────────────────────────────┐
│  App Dashboard - DataMonks AI                         │
│                                                      │
│  ┌─────────────┐  ┌─────────────┐  ┌───────────────┐ │
│  │ WhatsApp    │  │ Instagram   │  │ Messenger     │ │
│  │ [+ Add]     │  │ [+ Add]     │  │ [+ Add]       │ │
│  └─────────────┘  └─────────────┘  └───────────────┘ │
│                                                      │
│  App ID:     123456789012345                         │
│  App Secret: [Click Show] ← HIDE THIS!               │
└──────────────────────────────────────────────────────┘
```

**⚠️ CRITICAL:** Copy the **App ID** and **App Secret** immediately. Store them in your password manager (1Password, Bitwarden) — NOT in code.

### 2.3 Configure Basic Settings

1. In the left sidebar, click **Settings → Basic**
2. Fill in:
   - **App Icon**: Upload your 1024x1024 logo
   - **App Domains**: Add your verified domain (`api.datamonks.ai`)
   - **Privacy Policy URL**: `https://datamonks.ai/privacy`
   - **Terms of Service URL**: `https://datamonks.ai/terms`
   - **User Data Deletion**: `https://api.datamonks.ai/webhooks/data-deletion`
   - **Category**: `Business and Pages`
   - **Business Use**: Select all applicable
3. Click **Save Changes**

---

## 3. Step 2: Add the WhatsApp Product

### 3.1 Add Product

1. On the App Dashboard, click **"+ Add Product"** next to **WhatsApp**
2. Meta automatically creates a **WhatsApp Business Account (WABA)**
3. You are redirected to the **Getting Started** page

### 3.2 WhatsApp Setup Page Overview

```
┌──────────────────────────────────────────────────────┐
│  WhatsApp → Getting Started                           │
│                                                      │
│  Step 1: Select a Phone Number                        │
│  ┌─────────────────────────────────────────────┐     │
│  │  Phone Number: +1 555 123 4567 (test)       │     │
│  │  [Change Number]                            │     │
│  └─────────────────────────────────────────────┘     │
│                                                      │
│  Step 2: Send a Test Message                          │
│  ┌─────────────────────────────────────────────┐     │
│  │  curl command to send test message...       │     │
│  └─────────────────────────────────────────────┘     │
│                                                      │
│  Step 3: Configure Webhooks                           │
│  [Continue →]                                        │
│                                                      │
│  Permanent Access Token:                               │
│  [Generate Token] ← We'll do this properly in Step 5 │
└──────────────────────────────────────────────────────┘
```

### 3.3 Understanding Your Test Number

Meta provides a **test phone number** (usually a US number). This is free for development but has limitations:

| Aspect | Test Number | Production Number |
|--------|------------|-------------------|
| Cost | Free | ~$0.005–0.08/message (varies by country) |
| Recipients | **Only 5 registered numbers** | Unlimited |
| Template messages | Not required | **Required** for outbound |
| 24-hour window | Enforced | Enforced |
| Branding | Shows "Test" | Your business name |
| Rate limits | Lower | Higher |

### 3.4 Register Your 5 Test Recipients

1. In the **Getting Started** page, scroll to "To"
2. Add **up to 5 phone numbers** (include country code, e.g., `+254712345678`)
3. These numbers can receive messages from the test number without being registered themselves
4. Click **Add Phone Number** for each

**Note for Kenya:** Add Safaricom, Airtel, and Telkom numbers to test across networks. M-Pesa integration testing works best with real Safaricom numbers.

### 3.5 Webhook Configuration for WhatsApp

1. In the left sidebar, navigate to **WhatsApp → Configuration**
2. You see:

```
┌─────────────────────────────────────────────┐
│  Webhook Configuration                       │
│                                              │
│  Callback URL: [________________________]   │
│  Verify Token: [________________________]   │
│                                              │
│  [Verify and Save]                           │
└─────────────────────────────────────────────┘
```

3. Enter:
   - **Callback URL**: `https://api.datamonks.ai/webhooks/meta`
   - **Verify Token**: A random string you generate (e.g., `dm_verify_2024_Xk9mPq`)
4. Click **Verify and Save** — this sends a verification request to your endpoint
5. Your endpoint MUST respond correctly (see webhook code below)

### 3.6 Copy API Keys

From the WhatsApp → Getting Started page, copy:

| Value | Storage Key | Notes |
|-------|-------------|-------|
| **Phone Number ID** | `META_WHATSAPP_PHONE_ID` | Looks like `123456789012345` |
| **WhatsApp Business Account ID** | `META_WABA_ID` | Looks like `123456789012346` |
| **Temporary Access Token** | (use only for testing) | Expires in 1 hour. Replace with permanent token. |

---

## 4. Step 3: Add the Instagram Product

### 4.1 Prerequisites Check

Before adding Instagram, confirm:

- [ ] You have a **Facebook Page** for your business (published, not unpublished)
- [ ] You have an **Instagram Business Account** (or Creator Account)
- [ ] The IG account is **connected to your Facebook Page**:
  - Facebook Page → Settings → Linked Accounts → Instagram → Connect

### 4.2 Add the Product

1. On the App Dashboard, click **"+ Add Product"** next to **Instagram**
2. You are redirected to the **Instagram Basic Display** and **Instagram Graph API** setup

### 4.3 Configure Instagram Graph API

1. Navigate to **Instagram → API Setup** in the left sidebar
2. Click **Add or Remove Instagram Testers**
3. Add your Instagram Business account as a tester:
   - Enter the Instagram username
   - The account owner must accept the invitation (check Instagram app → Settings → Apps and Websites → Tester Invites)

### 4.4 Instagram Account Connection

Your connection chain must look like this:

```
┌──────────────────┐     ┌──────────────────┐     ┌──────────────────┐
│  Meta App        │────▶│  Facebook Page   │────▶│  IG Business Acct│
│  (DataMonks AI)  │     │  (Your Business) │     │  (@yourbusiness) │
└──────────────────┘     └──────────────────┘     └──────────────────┘
```

### 4.5 Required Permissions

For Instagram messaging, you need these permissions:

| Permission | Purpose | Review Required? |
|------------|---------|-----------------|
| `instagram_basic` | Read IG profile info | Yes |
| `instagram_manage_messages` | Send/receive messages | Yes |
| `instagram_manage_comments` | Reply to comments | Yes (optional) |
| `pages_messaging` | Messenger messaging | Yes |
| `pages_read_engagement` | Read page engagement | Yes |

---

## 5. Step 4: Add the Messenger Product

### 5.1 Add Product

1. On the App Dashboard, click **"+ Add Product"** next to **Messenger**
2. You are redirected to **Messenger → Settings**

### 5.2 Configure Page Access

1. In the **Access Tokens** section, click **Add or Remove Pages**
2. Select your Facebook Page from the list
3. Grant all requested permissions
4. Copy the **Page Access Token** (temporary — we'll replace with permanent)

### 5.3 Messenger Webhook Setup

1. Scroll to **Webhooks** section
2. Click **Configure Webhooks**
3. In the popup, enter:
   - **Callback URL**: `https://api.datamonks.ai/webhooks/meta` (same endpoint as WhatsApp/Instagram)
   - **Verify Token**: Same as WhatsApp verification token
4. Click **Verify and Save**

### 5.4 Subscribe Page to Webhooks

After verification:

1. In the Webhooks section, select your page from the dropdown
2. Click **Subscribe** next to your page name
3. This authorizes Meta to send events for this page to your webhook

---

## 6. Step 5: Generate a Permanent Access Token

**⚠️ WHY THIS MATTERS:** The temporary token from the dashboard expires in 1 hour. A permanent token from a System User never expires and is essential for production.

### 6.1 Step-by-Step: Create System User

#### Step 6.1.1: Navigate to Business Settings

1. Go to **[business.facebook.com/settings](https://business.facebook.com/settings)**
2. In the left sidebar, click **System Users**
   - Path: Business Settings → Users → System Users

#### Step 6.1.2: Create a New System User

1. Click **Add** (blue button)
2. Fill in:
   - **Name**: `datamonks-api-server`
   - **Role**: **Admin** (required for full access)
3. Click **Create System User**

```
┌─────────────────────────────────────────────┐
│  Add System User                             │
│                                              │
│  Name: [datamonks-api-server      ]         │
│  Role: ● Admin  ○ Employee                  │
│                                              │
│           [Cancel]  [Create]                │
└─────────────────────────────────────────────┘
```

#### Step 6.1.3: Generate Access Token

1. Click on the newly created System User (`datamonks-api-server`)
2. Click **Generate New Token**
3. In the modal:
   - **Select App**: Choose `DataMonks AI`
   - **Token Expiration**: Select **Never** (permanent token)
4. Click **Generate**
5. **Copy the token immediately** — it is shown only once

```
┌─────────────────────────────────────────────┐
│  Generate Token                              │
│                                              │
│  App: [DataMonks AI          ▼]             │
│  Expiration: [Never          ▼]             │
│                                              │
│  Token: EAAxxxxxxxx... (only shown once)    │
│                                              │
│  ⚠️ Copy this token NOW. You cannot         │
│     view it again.                           │
└─────────────────────────────────────────────┘
```

### 6.2 Assign Assets to System User

The System User needs access to your WhatsApp Business Account, Facebook Page, and Instagram account.

#### Step 6.2.1: Assign WhatsApp Business Account

1. In the System User details page, click **Add Assets**
2. Select **WhatsApp Business Accounts** tab
3. Select your WABA from the list
4. Toggle **Full Control**
5. Click **Save Changes**

#### Step 6.2.2: Assign Facebook Page

1. Click **Add Assets** again
2. Select **Pages** tab
3. Select your Facebook Page
4. Toggle **Manage Page** (required for messaging)
5. Click **Save Changes**

#### Step 6.2.3: Assign Instagram Account

1. Click **Add Assets**
2. Select **Instagram Accounts** tab
3. Select your Instagram Business account
4. Toggle **Full Control**
5. Click **Save Changes**

### 6.3 Store Your Token Securely

```bash
# .env file — NEVER commit this
META_ACCESS_TOKEN=EAAxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx

# Or use a secrets manager:
# AWS Secrets Manager, HashiCorp Vault, or Doppler
```

### 6.4 Validate Your Token

```bash
# Test the token
curl -X GET "https://graph.facebook.com/v18.0/me?access_token=EAAxxxxxxxx..."

# Expected response:
# {"name":"datamonks-api-server","id":"123456789012345"}
```

---

## 7. Step 6: Configure Webhooks

### 7.1 Understanding Meta Webhooks

Meta uses **one webhook endpoint** for all products (WhatsApp, Instagram, Messenger). The payload structure differs by channel, identified by the `object` field:

| `object` field | Channel |
|---------------|---------|
| `"whatsapp_business_account"` | WhatsApp |
| `"instagram"` | Instagram |
| `"page"` | Messenger |

### 7.2 Webhook Flow Diagram

```
┌──────────┐   Message    ┌─────────────┐   HTTPS POST   ┌─────────────────┐
│  User    │─────────────▶│  Meta Cloud  │───────────────▶│  Your FastAPI    │
│          │              │  API         │                │  /webhooks/meta  │
└──────────┘              └─────────────┘                └─────────────────┘
                                                              │
                                                              ▼
                                                    ┌─────────────────┐
                                                    │  1. Verify sig  │
                                                    │  2. Parse msg   │
                                                    │  3. Route to AI  │
                                                    │  4. Queue resp  │
                                                    └─────────────────┘
```

### 7.3 Webhook Verification Handler (FastAPI)

This endpoint handles the initial verification request from Meta:

```python
# app/api/webhooks.py
"""
Meta Webhook Handler for DataMonks AI
Handles verification, incoming messages, and events from:
- WhatsApp Business API
- Instagram Graph API
- Messenger Platform
"""

import hmac
import hashlib
import json
import logging
from fastapi import APIRouter, Request, HTTPException, Header, BackgroundTasks
from fastapi.responses import PlainTextResponse, JSONResponse
from typing import Optional, Dict, Any
import os

from app.services.messaging.router import MessageRouter
from app.services.ai.router import AIRouter
from app.core.config import settings

logger = logging.getLogger(__name__)
router = APIRouter(prefix="/webhooks", tags=["webhooks"])

# ─────────────────────────────────────────────────────────────
# CONFIGURATION
# ─────────────────────────────────────────────────────────────

META_APP_SECRET = settings.META_APP_SECRET
WEBHOOK_VERIFY_TOKEN = settings.WEBHOOK_VERIFY_TOKEN

# ─────────────────────────────────────────────────────────────
# VERIFICATION ENDPOINT
# ─────────────────────────────────────────────────────────────

@router.get("/meta")
async def verify_webhook(
    hub_mode: str,
    hub_verify_token: str,
    hub_challenge: str
):
    """
    Handles Meta webhook verification.
    
    Meta sends:
    GET /webhooks/meta?hub.mode=subscribe&hub.verify_token=XXX&hub.challenge=YYY
    
    We must respond with hub_challenge if verify_token matches.
    """
    logger.info(f"Webhook verification request: mode={hub_mode}")
    
    if hub_mode != "subscribe":
        logger.warning(f"Invalid hub.mode: {hub_mode}")
        raise HTTPException(status_code=400, detail="Invalid mode")
    
    if hub_verify_token != WEBHOOK_VERIFY_TOKEN:
        logger.warning("Invalid verify token received")
        raise HTTPException(status_code=403, detail="Verification failed")
    
    logger.info("Webhook verified successfully")
    return PlainTextResponse(content=hub_challenge)


# ─────────────────────────────────────────────────────────────
# INCOMING MESSAGE RECEIVER
# ─────────────────────────────────────────────────────────────

@router.post("/meta")
async def receive_webhook(
    request: Request,
    background_tasks: BackgroundTasks,
    x_hub_signature_256: Optional[str] = Header(None)
):
    """
    Receives incoming webhooks from Meta (WhatsApp, Instagram, Messenger).
    
    Security:
    - Verifies payload signature using APP_SECRET
    - Processes messages asynchronously via background tasks
    - Returns 200 immediately to prevent Meta retries
    """
    
    # ── 1. Read raw payload ──────────────────────────────────
    body = await request.body()
    
    # ── 2. Verify signature ──────────────────────────────────
    if META_APP_SECRET and x_hub_signature_256:
        expected_signature = hmac.new(
            META_APP_SECRET.encode("utf-8"),
            body,
            hashlib.sha256
        ).hexdigest()
        
        if not hmac.compare_digest(f"sha256={expected_signature}", x_hub_signature_256):
            logger.warning("Invalid webhook signature — possible spoofing attempt")
            raise HTTPException(status_code=403, detail="Invalid signature")
        
        logger.debug("Webhook signature verified")
    else:
        logger.warning("Webhook signature verification skipped — APP_SECRET not configured")
    
    # ── 3. Parse payload ─────────────────────────────────────
    try:
        payload: Dict[str, Any] = json.loads(body)
    except json.JSONDecodeError:
        logger.error("Invalid JSON in webhook payload")
        raise HTTPException(status_code=400, detail="Invalid JSON")
    
    # ── 4. Route by channel (object type) ────────────────────
    meta_object = payload.get("object")
    
    if meta_object == "whatsapp_business_account":
        background_tasks.add_task(_process_whatsapp_payload, payload)
    
    elif meta_object == "instagram":
        background_tasks.add_task(_process_instagram_payload, payload)
    
    elif meta_object == "page":
        background_tasks.add_task(_process_messenger_payload, payload)
    
    else:
        logger.warning(f"Unknown webhook object type: {meta_object}")
    
    # ── 5. Return 200 immediately ────────────────────────────
    # Meta expects a 200 response within 20 seconds.
    # Background tasks handle processing asynchronously.
    return JSONResponse(content={"status": "received"})


# ─────────────────────────────────────────────────────────────
# PAYLOAD PROCESSORS (background tasks)
# ─────────────────────────────────────────────────────────────

async def _process_whatsapp_payload(payload: Dict[str, Any]):
    """Process WhatsApp webhook payload."""
    try:
        for entry in payload.get("entry", []):
            for change in entry.get("changes", []):
                value = change.get("value", {})
                
                # Handle messages
                for message in value.get("messages", []):
                    await _handle_whatsapp_message(message, value)
                
                # Handle message statuses (delivered, read, failed)
                for status in value.get("statuses", []):
                    await _handle_whatsapp_status(status)
                    
    except Exception as e:
        logger.exception(f"Error processing WhatsApp payload: {e}")


async def _handle_whatsapp_message(message: Dict, value: Dict):
    """Handle an individual WhatsApp message."""
    from app.services.messaging.schema import IncomingMessage
    
    message_id = message.get("id")
    from_number = message.get("from")  # Sender's phone number
    timestamp = message.get("timestamp")
    msg_type = message.get("type")
    
    # Extract content based on message type
    content = ""
    media_url = None
    
    if msg_type == "text":
        content = message.get("text", {}).get("body", "")
    
    elif msg_type == "image":
        content = message.get("image", {}).get("caption", "[Image]")
        media_id = message.get("image", {}).get("id")
        media_url = await _download_media(media_id, "whatsapp") if media_id else None
    
    elif msg_type == "audio":
        content = "[Audio Message]"
        # Optional: transcribe with Whisper
    
    elif msg_type == "document":
        content = f"[Document: {message.get('document', {}).get('filename', 'unnamed')}]"
    
    elif msg_type == "location":
        loc = message.get("location", {})
        content = f"[Location: {loc.get('latitude')}, {loc.get('longitude')}]"
    
    elif msg_type == "interactive":
        # Button reply or list reply
        interactive = message.get("interactive", {})
        if "button_reply" in interactive:
            content = interactive["button_reply"].get("title", "")
        elif "list_reply" in interactive:
            content = interactive["list_reply"].get("title", "")
    
    elif msg_type == "order":
        # WhatsApp Commerce order
        order = message.get("order", {})
        content = f"[Order: {order.get('catalog_id', '')}]"
    
    # Create standardized incoming message
    incoming = IncomingMessage(
        platform="whatsapp",
        message_id=message_id,
        sender_id=from_number,
        recipient_id=value.get("metadata", {}).get("phone_number_id"),
        content=content,
        message_type=msg_type,
        media_url=media_url,
        raw_payload=message,
        timestamp=timestamp
    )
    
    # Route to AI for processing
    router = MessageRouter()
    await router.route_incoming_message(incoming)
    
    logger.info(f"Processed WhatsApp message from {from_number}: {content[:50]}...")


async def _handle_whatsapp_status(status: Dict):
    """Handle WhatsApp message status updates."""
    message_id = status.get("id")
    status_value = status.get("status")  # sent, delivered, read, failed
    
    # Update message status in database
    from app.db.repositories.messages import MessageRepository
    await MessageRepository.update_status(
        platform_message_id=message_id,
        status=status_value,
        error=status.get("errors", [{}])[0].get("title") if status_value == "failed" else None
    )


async def _process_instagram_payload(payload: Dict[str, Any]):
    """Process Instagram webhook payload."""
    try:
        for entry in payload.get("entry", []):
            for messaging_event in entry.get("messaging", []):
                sender_id = messaging_event.get("sender", {}).get("id")
                recipient_id = messaging_event.get("recipient", {}).get("id")
                
                # Handle message
                if "message" in messaging_event:
                    message = messaging_event["message"]
                    await _handle_instagram_message(
                        message=message,
                        sender_id=sender_id,
                        recipient_id=recipient_id
                    )
                
                # Handle postback (button clicks)
                elif "postback" in messaging_event:
                    postback = messaging_event["postback"]
                    await _handle_instagram_postback(
                        postback=postback,
                        sender_id=sender_id
                    )
                    
    except Exception as e:
        logger.exception(f"Error processing Instagram payload: {e}")


async def _handle_instagram_message(
    message: Dict,
    sender_id: str,
    recipient_id: str
):
    """Handle an individual Instagram message."""
    from app.services.messaging.schema import IncomingMessage
    
    message_id = message.get("mid")
    content = message.get("text", "")
    
    # Handle attachments
    attachments = message.get("attachments", {}).get("data", [])
    media_url = None
    
    if attachments:
        attachment = attachments[0]
        if attachment.get("type") in ["image", "video", "audio", "file"]:
            content = content or f"[{attachment['type'].capitalize()}]"
            media_url = attachment.get("payload", {}).get("url")
    
    incoming = IncomingMessage(
        platform="instagram",
        message_id=message_id,
        sender_id=sender_id,
        recipient_id=recipient_id,
        content=content,
        message_type="text" if not attachments else attachments[0].get("type", "text"),
        media_url=media_url,
        raw_payload=message
    )
    
    router = MessageRouter()
    await router.route_incoming_message(incoming)


async def _handle_instagram_postback(postback: Dict, sender_id: str):
    """Handle Instagram postback (button click)."""
    payload = postback.get("payload", "")
    title = postback.get("title", "")
    
    # Route to AI with postback context
    from app.services.messaging.schema import IncomingMessage
    
    incoming = IncomingMessage(
        platform="instagram",
        message_id=f"postback_{sender_id}_{payload}",
        sender_id=sender_id,
        recipient_id="",
        content=f"[BUTTON: {title}]",
        message_type="postback",
        raw_payload=postback
    )
    
    router = MessageRouter()
    await router.route_incoming_message(incoming)


async def _process_messenger_payload(payload: Dict[str, Any]):
    """Process Messenger webhook payload."""
    # Messenger and Instagram share the same payload structure for messaging
    await _process_instagram_payload(payload)


async def _download_media(media_id: str, platform: str) -> Optional[str]:
    """Download media from Meta CDN and upload to S3. Returns S3 URL."""
    # Implementation: Download from Meta → Upload to S3 → Return S3 URL
    # See outbound messaging code below for API pattern
    pass
```

---

## 8. Step 7: Subscribe to Webhook Fields

### 8.1 Subscribe WhatsApp Fields

1. Go to **WhatsApp → Configuration** in the app dashboard
2. Under **Webhook Fields**, click **Manage**
3. Subscribe to:

| Field | Purpose |
|-------|---------|
| `messages` | Incoming text/media/location messages |
| `message_deliveries` | Delivery confirmations |
| `message_reads` | Read receipts |
| `message_echoes` | Messages sent by your business (for conversation history) |
| `messaging_hsts` | Health status (optional) |

### 8.2 Subscribe Messenger Fields

1. Go to **Messenger → Settings**
2. Under **Webhooks → Fields**, click **Add Subscriptions**
3. Subscribe to:

| Field | Purpose |
|-------|---------|
| `messages` | Incoming messages |
| `messaging_deliveries` | Delivery receipts |
| `messaging_reads` | Read receipts |
| `messaging_postbacks` | Button clicks, menu selections |
| `messaging_optins` | User opt-in (Get Started button) |
| `messaging_referrals` | Entry point tracking |

### 8.3 Subscribe Instagram Fields

Instagram messaging webhooks are managed through the Messenger webhook configuration (same endpoint). The `messages` and `messaging_postbacks` fields cover Instagram DM events.

---

## 9. Step 8: Configure WhatsApp Business Phone Number

### 9.1 Add a Production Phone Number

The test number has limitations. For production:

1. In **WhatsApp → Getting Started**, click **Change Number**
2. Select **Add New Number**
3. Choose how to add:
   - **Create a new WABA** (recommended for clean separation)
   - **Add to existing WABA**

### 9.2 Phone Number Requirements

| Requirement | Details |
|-------------|---------|
| **Number type** | Mobile or landline. Must receive SMS or voice calls. |
| **Not registered** | The number must NOT already have a WhatsApp account. If it does, delete the existing account first (Settings → Account → Delete My Account). |
| **Country** | Any country supported by WhatsApp Business API |
| **Kenya numbers** | Safaricom (+254 7xx), Airtel (+254 73x), Telkom (+254 77x) all work. Safaricom recommended for M-Pesa integration. |

### 9.3 Verification Process

1. Enter your phone number with country code (e.g., `+254712345678`)
2. Meta sends a **6-digit verification code** via SMS or voice call
3. Enter the code to verify
4. Your number is now registered with the WhatsApp Business API

### 9.4 Display Name

1. After verification, set your **Display Name**
2. This is what customers see. Use your business name exactly.
3. Examples:
   - ✅ `DataMonks AI` — matches business name
   - ✅ `Kilimanjaro Coffee Roasters` — matches business name
   - ❌ `Best Deals!!` — promotional, not allowed
   - ❌ `John's Phone` — personal, not allowed

4. Display name requires **Meta review** (takes 1–2 business days)

---

## 10. Step 9: Message Templates Setup

### 10.1 What Are Message Templates?

Message Templates are pre-approved message formats that businesses must use when initiating conversations with customers outside the **24-hour messaging window**.

**The 24-Hour Rule:**
- If a customer messages you first, you can reply freely for 24 hours
- After 24 hours of inactivity, you MUST use an approved template
- Templates have variables (`{{1}}`, `{{2}}`) that you fill dynamically

### 10.2 Template Categories

| Category | Use Case | Examples |
|----------|----------|----------|
| **UTILITY** | Transactional, functional | Order confirmations, appointment reminders, OTP |
| **MARKETING** | Promotional content | New products, offers, newsletters |
| **AUTHENTICATION** | Security | Login codes, verification |

### 10.3 Create Templates via API

```python
# app/services/messaging/template_manager.py
"""
WhatsApp Message Template Manager
Handles creation, submission, and retrieval of message templates.
"""

import requests
import logging
from typing import Dict, List, Optional
from app.core.config import settings

logger = logging.getLogger(__name__)

WHATSAPP_API_BASE = "https://graph.facebook.com/v18.0"
ACCESS_TOKEN = settings.META_ACCESS_TOKEN
WABA_ID = settings.META_WABA_ID


class TemplateManager:
    """Manage WhatsApp message templates."""
    
    def __init__(self):
        self.headers = {
            "Authorization": f"Bearer {ACCESS_TOKEN}",
            "Content-Type": "application/json"
        }
    
    def create_template(
        self,
        name: str,
        category: str,  # UTILITY, MARKETING, AUTHENTICATION
        language: str,  # e.g., "en", "en_US", "sw"
        components: List[Dict]
    ) -> Dict:
        """
        Create a new message template.
        
        Args:
            name: Template name (lowercase, underscores only)
            category: UTILITY, MARKETING, or AUTHENTICATION
            language: Language code
            components: List of component dicts (HEADER, BODY, FOOTER, BUTTONS)
        
        Returns:
            API response with template ID and status
        """
        url = f"{WHATSAPP_API_BASE}/{WABA_ID}/message_templates"
        
        payload = {
            "name": name,
            "category": category,
            "language": language,
            "components": components
        }
        
        response = requests.post(url, json=payload, headers=self.headers)
        response.raise_for_status()
        
        result = response.json()
        logger.info(f"Template '{name}' created: {result.get('id')}")
        return result
    
    def list_templates(self) -> List[Dict]:
        """List all templates for the WABA."""
        url = f"{WHATSAPP_API_BASE}/{WABA_ID}/message_templates"
        
        response = requests.get(url, headers=self.headers)
        response.raise_for_status()
        
        return response.json().get("data", [])
    
    def delete_template(self, name: str) -> bool:
        """Delete a template by name."""
        url = f"{WHATSAPP_API_BASE}/{WABA_ID}/message_templates"
        
        params = {"name": name}
        response = requests.delete(url, params=params, headers=self.headers)
        
        return response.status_code == 200


# ─────────────────────────────────────────────────────────────
# TEMPLATE DEFINITIONS
# ─────────────────────────────────────────────────────────────

TEMPLATE_DEFINITIONS = {
    # ── 1. WELCOME MESSAGE ───────────────────────────────────
    "welcome_message": {
        "name": "welcome_message",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Welcome to {{1}}!"
            },
            {
                "type": "BODY",
                "text": (
                    "Hello {{1}}, and welcome to {{2}}! \ud83d\ude80\n\n"
                    "I'm your AI assistant. I can help you with:\n"
                    "\u2022 Browsing our products and placing orders\n"
                    "\u2022 Booking appointments and services\n"
                    "\u2022 Checking your order status\n"
                    "\u2022 Answering your questions\n\n"
                    "How can I assist you today?"
                ),
                "example": {
                    "body_text": [
                        ["John", "DataMonks Cafe"]
                    ]
                }
            },
            {
                "type": "FOOTER",
                "text": "Reply STOP to opt out of messages"
            },
            {
                "type": "BUTTONS",
                "buttons": [
                    {
                        "type": "QUICK_REPLY",
                        "text": "View Products"
                    },
                    {
                        "type": "QUICK_REPLY",
                        "text": "Book Appointment"
                    },
                    {
                        "type": "QUICK_REPLY",
                        "text": "My Orders"
                    }
                ]
            }
        ]
    },
    
    # ── 2. ORDER CONFIRMATION ────────────────────────────────
    "order_confirmation": {
        "name": "order_confirmation",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Order Confirmed \u2705"
            },
            {
                "type": "BODY",
                "text": (
                    "Hi {{1}}, your order has been confirmed!\n\n"
                    "*Order #:* {{2}}\n"
                    "*Items:* {{3}}\n"
                    "*Total:* KES {{4}}\n"
                    "*Payment:* {{5}}\n"
                    "*Delivery:* {{6}}\n\n"
                    "We'll notify you when your order is ready. "
                    "You can track your order anytime by replying 'track {{2}}'."
                ),
                "example": {
                    "body_text": [
                        ["John", "DM-12345", "2x Latte, 1x Croissant", "850", "M-Pesa", "Delivery to Westlands"]
                    ]
                }
            },
            {
                "type": "BUTTONS",
                "buttons": [
                    {
                        "type": "QUICK_REPLY",
                        "text": "Track Order"
                    },
                    {
                        "type": "QUICK_REPLY",
                        "text": "Contact Support"
                    }
                ]
            }
        ]
    },
    
    # ── 3. APPOINTMENT REMINDER ──────────────────────────────
    "appointment_reminder": {
        "name": "appointment_reminder",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Appointment Reminder \ud83d\udcc5"
            },
            {
                "type": "BODY",
                "text": (
                    "Hi {{1}}, this is a reminder for your upcoming appointment.\n\n"
                    "*Service:* {{2}}\n"
                    "*Date:* {{3}}\n"
                    "*Time:* {{4}}\n"
                    "*Location:* {{5}}\n\n"
                    "Need to reschedule? Reply 'reschedule' or call us."
                ),
                "example": {
                    "body_text": [
                        ["Jane", "Hair Styling", "Monday, Jan 15", "2:00 PM", "DataMonks Salon, Westlands"]
                    ]
                }
            },
            {
                "type": "BUTTONS",
                "buttons": [
                    {
                        "type": "QUICK_REPLY",
                        "text": "Confirm"
                    },
                    {
                        "type": "QUICK_REPLY",
                        "text": "Reschedule"
                    },
                    {
                        "type": "QUICK_REPLY",
                        "text": "Cancel"
                    }
                ]
            }
        ]
    },
    
    # ── 4. PAYMENT REQUEST (M-Pesa STK Push) ─────────────────
    "payment_request": {
        "name": "payment_request",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Payment Request"
            },
            {
                "type": "BODY",
                "text": (
                    "Hi {{1}},\n\n"
                    "Please complete your payment of *KES {{2}}* for order *{{3}}*.\n\n"
                    "An M-Pesa payment prompt has been sent to your phone ({{4}}). "
                    "Please enter your M-Pesa PIN to complete the transaction.\n\n"
                    "If you didn't receive the prompt, reply 'resend payment'."
                ),
                "example": {
                    "body_text": [
                        ["John", "850", "DM-12345", "+254712345678"]
                    ]
                }
            },
            {
                "type": "FOOTER",
                "text": "Secure payment powered by M-Pesa"
            }
        ]
    },
    
    # ── 5. ORDER READY FOR PICKUP ────────────────────────────
    "order_ready": {
        "name": "order_ready",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Your Order is Ready! \ud83c\udf89"
            },
            {
                "type": "BODY",
                "text": (
                    "Hi {{1}}, your order *{{2}}* is ready for pickup!\n\n"
                    "*Pickup location:* {{3}}\n"
                    "*Items:* {{4}}\n\n"
                    "Please collect your order within the next 2 hours. "
                    "Show this message at the counter."
                ),
                "example": {
                    "body_text": [
                        ["John", "DM-12345", "DataMonks Cafe, Westlands", "2x Latte, 1x Croissant"]
                    ]
                }
            }
        ]
    },
    
    # ── 6. DELIVERY DISPATCHED ───────────────────────────────
    "delivery_dispatched": {
        "name": "delivery_dispatched",
        "category": "UTILITY",
        "language": "en",
        "components": [
            {
                "type": "HEADER",
                "format": "TEXT",
                "text": "Out for Delivery \ud83d\ude97"
            },
            {
                "type": "BODY",
                "text": (
                    "Hi {{1}}, your order *{{2}}* is on its way!\n\n"
                    "*Rider:* {{3}}\n"
                    "*Phone:* {{4}}\n"
                    "*ETA:* {{5}} minutes\n\n"
                    "Track your delivery: {{6}}"
                ),
                "example": {
                    "body_text": [
                        ["John", "DM-12345", "James K.", "+254712345678", "25", "https://track.datamonks.ai/dm-12345"]
                    ]
                }
            }
        ]
    }
}


# ── USAGE: Create all templates ──────────────────────────────

def create_all_templates():
    """Create all required templates. Run once during setup."""
    manager = TemplateManager()
    
    for key, definition in TEMPLATE_DEFINITIONS.items():
        try:
            result = manager.create_template(
                name=definition["name"],
                category=definition["category"],
                language=definition["language"],
                components=definition["components"]
            )
            print(f"\u2705 Created: {key} -> {result.get('id', 'pending review')}")
        except requests.exceptions.HTTPError as e:
            if "already exists" in str(e):
                print(f"\u26a0\ufe0f  Skipped (exists): {key}")
            else:
                print(f"\u274c Failed: {key} -> {e.response.text}")


if __name__ == "__main__":
    create_all_templates()
```

### 10.4 Kiswahili Templates (Kenya-Specific)

```python
# Add Kiswahili templates for local market
SWAHILI_TEMPLATES = {
    "karibu": {  # Welcome
        "name": "karibu",
        "category": "UTILITY",
        "language": "sw",
        "components": [
            {
                "type": "BODY",
                "text": (
                    "Habari {{1}}! Karibu {{2}}! \ud83d\ude80\n\n"
                    "Naweza kukusaidia na:\n"
                    "\u2022 Kuchagua bidhaa na kuweka maagizo\n"
                    "\u2022 Kuhifadhi miadi\n"
                    "\u2022 Kuangalia hali ya maagizo yako\n\n"
                    "Nikusaidie vipi leo?"
                )
            }
        ]
    },
    
    "thibitisha_order": {  # Order confirmation
        "name": "thibitisha_order",
        "category": "UTILITY",
        "language": "sw",
        "components": [
            {
                "type": "BODY",
                "text": (
                    "Habari {{1}}, order yako imethibitishwa!\n\n"
                    "*Order #:* {{2}}\n"
                    "*Bidhaa:* {{3}}\n"
                    "*Jumla:* KES {{4}}\n\n"
                    "Asante kwa kufanya nami!"
                )
            }
        ]
    }
}
```

### 10.5 Template Review Timeline

- **Utility templates**: Usually approved within minutes to hours
- **Marketing templates**: May take 1–24 hours
- **Rejection reasons**: Promotional language in utility, wrong category, missing examples

---

## 11. Step 10: Instagram-Specific Setup

### 11.1 Required App Review Permissions

For production Instagram messaging, you must submit for **App Review**:

1. Go to **App Dashboard → App Review → Permissions and Features**
2. Request these permissions:

| Permission | Use Case | Review Requirements |
|------------|----------|-------------------|
| `instagram_basic` | Read IG account info | Business verification |
| `instagram_manage_messages` | Send/receive DMs | Screen recording showing use case |
| `instagram_manage_comments` | Reply to comments | Screen recording |
| `pages_messaging` | Messenger integration | Demo video |

### 11.2 Preparing App Review Submission

**Required for each permission:**

1. **Detailed step-by-step instructions**:
   ```
   Step 1: User opens Instagram and navigates to @yourbusiness
   Step 2: User taps "Message" button
   Step 3: User sends a message (e.g., "What products do you have?")
   Step 4: AI assistant responds with product catalog
   Step 5: User selects a product and places an order
   Step 6: AI confirms the order and sends payment request
   ```

2. **Screen recording/video** (mandatory):
   - Record a walkthrough of your bot in action
   - Show the full conversation flow
   - Upload to a video host (YouTube unlisted works)

3. **Business verification**:
   - Business registration certificate
   - Domain verification (already done)
   - Business address verification

### 11.3 Instagram-Specific Webhook Events

```python
# Instagram-specific event types
INSTAGRAM_EVENT_TYPES = {
    "message": {
        "text": "Text message received",
        "attachments": "Image/video/file received",
        "quick_reply": "Quick reply button clicked",
        "echo": "Message echo (sent by business)"
    },
    "messaging_postbacks": {
        "get_started": "User tapped Get Started",
        "persistent_menu": "User tapped menu item",
        "button_click": "User tapped message button"
    },
    "messaging_optins": {
        "opt_in": "User opted in to messaging"
    },
    "message_reads": {
        "read": "User read the message"
    }
}
```

### 11.4 Instagram Icebreakers (Conversation Starters)

Configure icebreakers so users see suggested conversation starters:

```python
# Set icebreakers for Instagram
async def set_icebreakers():
    """Set conversation starters shown to users."""
    url = f"{WHATSAPP_API_BASE}/me/messenger_profile"
    
    payload = {
        "icebreakers": [
            {"question": "View our products", "payload": "VIEW_PRODUCTS"},
            {"question": "Book an appointment", "payload": "BOOK_APPOINTMENT"},
            {"question": "Check my order status", "payload": "CHECK_ORDERS"},
            {"question": "Talk to a human", "payload": "HUMAN_HANDOFF"}
        ]
    }
    
    response = requests.post(url, json=payload, headers={
        "Authorization": f"Bearer {ACCESS_TOKEN}",
        "Content-Type": "application/json"
    })
    
    return response.json()
```

---

## 12. Webhook Code Reference

### 12.1 Complete Webhook Verification + Receiver

See Section 7.3 above for the full FastAPI webhook handler.

### 12.2 Message Router

```python
# app/services/messaging/router.py
"""
Message Router — routes incoming messages to AI or automation.
"""

import logging
from typing import Optional
from app.services.messaging.schema import IncomingMessage
from app.services.ai.router import AIRouter
from app.services.workflow.engine import WorkflowEngine
from app.db.repositories.tenants import TenantRepository

logger = logging.getLogger(__name__)


class MessageRouter:
    """Routes incoming messages to the appropriate handler."""
    
    def __init__(self):
        self.ai_router = AIRouter()
        self.workflow = WorkflowEngine()
    
    async def route_incoming_message(self, message: IncomingMessage):
        """
        Route an incoming message through the processing pipeline:
        1. Identify tenant (by phone number / sender mapping)
        2. Check for active workflow (order, booking)
        3. If workflow active → continue workflow
        4. If no workflow → route to AI
        5. Send response
        """
        
        # ── 1. Resolve tenant ─────────────────────────────────
        tenant = await TenantRepository.get_by_channel(
            platform=message.platform,
            channel_id=message.recipient_id
        )
        
        if not tenant:
            logger.warning(f"No tenant found for {message.platform}: {message.recipient_id}")
            return
        
        message.tenant_id = tenant.id
        
        # ── 2. Check tenant subscription ──────────────────────
        if not tenant.is_active or tenant.is_suspended:
            logger.warning(f"Tenant {tenant.id} is not active")
            await self._send_inactive_notice(message)
            return
        
        # ── 3. Check for active conversation workflow ─────────
        active_workflow = await self.workflow.get_active(
            tenant_id=tenant.id,
            customer_id=message.sender_id
        )
        
        if active_workflow:
            # Continue existing workflow (order, booking, etc.)
            response = await self.workflow.continue_workflow(
                workflow=active_workflow,
                message=message
            )
        else:
            # Route to AI for new intent
            response = await self.ai_router.process_message(
                message=message,
                tenant=tenant
            )
        
        # ── 4. Send response ──────────────────────────────────
        if response:
            await self._send_response(message, response, tenant)
    
    async def _send_response(
        self,
        incoming: IncomingMessage,
        response: dict,
        tenant: dict
    ):
        """Send response back to the user."""
        from app.services.messaging.sender import MessageSender
        
        sender = MessageSender()
        await sender.send_message(
            platform=incoming.platform,
            recipient_id=incoming.sender_id,
            content=response.get("content"),
            message_type=response.get("type", "text"),
            buttons=response.get("buttons"),
            template_name=response.get("template"),
            template_params=response.get("template_params"),
            tenant=tenant
        )
    
    async def _send_inactive_notice(self, message: IncomingMessage):
        """Send notice when tenant is inactive."""
        # Silently drop or send generic "service unavailable"
        pass
```

---

## 13. Outbound Messaging Code Reference

### 13.1 Unified Message Sender

```python
# app/services/messaging/sender.py
"""
Unified Message Sender for WhatsApp, Instagram, and Messenger.
All outbound messages go through this module.
"""

import requests
import logging
from typing import Optional, List, Dict
from app.core.config import settings

logger = logging.getLogger(__name__)

META_API_BASE = "https://graph.facebook.com/v18.0"


class MessageSender:
    """Send messages across all Meta platforms."""
    
    def __init__(self):
        self.access_token = settings.META_ACCESS_TOKEN
        self.headers = {
            "Authorization": f"Bearer {self.access_token}",
            "Content-Type": "application/json"
        }
    
    # ──────────────────────────────────────────────────────────
    # UNIFIED SEND
    # ──────────────────────────────────────────────────────────
    
    async def send_message(
        self,
        platform: str,           # "whatsapp" | "instagram" | "messenger"
        recipient_id: str,        # Phone number or PSID
        content: str,
        message_type: str = "text",
        buttons: Optional[List[Dict]] = None,
        template_name: Optional[str] = None,
        template_params: Optional[List[str]] = None,
        tenant: Optional[Dict] = None
    ) -> Dict:
        """
        Send a message to any platform.
        
        Args:
            platform: Target platform
            recipient_id: User's phone number (WA) or PSID (IG/FB)
            content: Message text content
            message_type: "text", "image", "template", "interactive"
            buttons: List of button dicts for interactive messages
            template_name: WhatsApp template name (for template messages)
            template_params: Template variable values
            tenant: Tenant configuration
        
        Returns:
            API response with message_id
        """
        
        if platform == "whatsapp":
            return await self._send_whatsapp(
                to=recipient_id,
                content=content,
                message_type=message_type,
                buttons=buttons,
                template_name=template_name,
                template_params=template_params
            )
        
        elif platform in ("instagram", "messenger"):
            return await self._send_messenger_platform(
                platform=platform,
                recipient_id=recipient_id,
                content=content,
                buttons=buttons
            )
        
        else:
            raise ValueError(f"Unsupported platform: {platform}")
    
    # ──────────────────────────────────────────────────────────
    # WHATSAPP-SPECIFIC
    # ──────────────────────────────────────────────────────────
    
    async def _send_whatsapp(
        self,
        to: str,
        content: str,
        message_type: str,
        buttons: Optional[List[Dict]],
        template_name: Optional[str],
        template_params: Optional[List[str]]
    ) -> Dict:
        """Send a WhatsApp message via Cloud API."""
        
        phone_id = settings.META_WHATSAPP_PHONE_ID
        url = f"{META_API_BASE}/{phone_id}/messages"
        
        # Use template if outside 24h window
        if template_name:
            payload = self._build_template_payload(
                to=to,
                template_name=template_name,
                template_params=template_params or []
            )
        
        # Interactive message with buttons
        elif buttons:
            payload = self._build_interactive_payload(
                to=to,
                content=content,
                buttons=buttons
            )
        
        # Simple text message
        else:
            payload = {
                "messaging_product": "whatsapp",
                "recipient_type": "individual",
                "to": to,
                "type": "text",
                "text": {"body": content}
            }
        
        response = requests.post(url, json=payload, headers=self.headers)
        response.raise_for_status()
        
        result = response.json()
        logger.info(f"WhatsApp message sent: {result.get('messages', [{}])[0].get('id')}")
        return result
    
    def _build_template_payload(
        self,
        to: str,
        template_name: str,
        template_params: List[str]
    ) -> Dict:
        """Build a WhatsApp template message payload."""
        
        # Build parameter objects
        parameters = [
            {"type": "text", "text": param}
            for param in template_params
        ]
        
        return {
            "messaging_product": "whatsapp",
            "to": to,
            "type": "template",
            "template": {
                "name": template_name,
                "language": {"code": "en"},
                "components": [
                    {
                        "type": "body",
                        "parameters": parameters
                    }
                ]
            }
        }
    
    def _build_interactive_payload(
        self,
        to: str,
        content: str,
        buttons: List[Dict]
    ) -> Dict:
        """Build an interactive WhatsApp message with buttons."""
        
        # Convert buttons to WhatsApp quick reply format
        quick_replies = [
            {
                "type": "reply",
                "reply": {
                    "id": btn.get("id", f"btn_{i}"),
                    "title": btn["text"][:20]  # WhatsApp limit: 20 chars
                }
            }
            for i, btn in enumerate(buttons[:3])  # Max 3 buttons
        ]
        
        return {
            "messaging_product": "whatsapp",
            "recipient_type": "individual",
            "to": to,
            "type": "interactive",
            "interactive": {
                "type": "button",
                "body": {"text": content[:1024]},  # WhatsApp limit
                "action": {
                    "buttons": quick_replies
                }
            }
        }
    
    # ──────────────────────────────────────────────────────────
    # INSTAGRAM / MESSENGER (Shared API)
    # ──────────────────────────────────────────────────────────
    
    async def _send_messenger_platform(
        self,
        platform: str,
        recipient_id: str,
        content: str,
        buttons: Optional[List[Dict]]
    ) -> Dict:
        """
        Send message via Messenger Send API (used by both IG and Messenger).
        
        Instagram and Messenger share the same Graph API endpoint
        for sending messages, but use different Page/Recipient IDs.
        """
        
        page_id = (
            settings.META_INSTAGRAM_PAGE_ID if platform == "instagram"
            else settings.META_MESSENGER_PAGE_ID
        )
        
        url = f"{META_API_BASE}/{page_id}/messages"
        
        message = {"text": content}
        
        # Add buttons if provided
        if buttons:
            message = {
                "attachment": {
                    "type": "template",
                    "payload": {
                        "template_type": "button",
                        "text": content[:640],  # Messenger limit
                        "buttons": [
                            {
                                "type": "postback",
                                "title": btn["text"][:20],
                                "payload": btn.get("id", f"btn_{i}")
                            }
                            for i, btn in enumerate(buttons[:3])
                        ]
                    }
                }
            }
        
        payload = {
            "recipient": {"id": recipient_id},
            "message": message,
            "messaging_type": "RESPONSE"  # Required for IG
        }
        
        response = requests.post(url, json=payload, headers=self.headers)
        response.raise_for_status()
        
        result = response.json()
        logger.info(f"{platform.capitalize()} message sent: {result.get('message_id')}")
        return result
    
    # ──────────────────────────────────────────────────────────
    # UTILITY METHODS
    # ──────────────────────────────────────────────────────────
    
    async def send_typing_indicator(self, platform: str, recipient_id: str):
        """Send typing indicator (shows '...' to user)."""
        
        if platform == "whatsapp":
            # WhatsApp uses "read" receipts for seen status
            pass  # Typing indicator not supported in Cloud API
        
        elif platform in ("instagram", "messenger"):
            page_id = (
                settings.META_INSTAGRAM_PAGE_ID if platform == "instagram"
                else settings.META_MESSENGER_PAGE_ID
            )
            
            url = f"{META_API_BASE}/{page_id}/messages"
            payload = {
                "recipient": {"id": recipient_id},
                "sender_action": "typing_on"
            }
            
            requests.post(url, json=payload, headers=self.headers)
    
    async def mark_as_read(self, platform: str, message_id: str):
        """Mark a message as read."""
        
        if platform == "whatsapp":
            # Send read receipt via Cloud API
            phone_id = settings.META_WHATSAPP_PHONE_ID
            url = f"{META_API_BASE}/{phone_id}/messages"
            
            payload = {
                "messaging_product": "whatsapp",
                "status": "read",
                "message_id": message_id
            }
            
            requests.post(url, json=payload, headers=self.headers)
```

---

## 14. Testing with cURL

### 14.1 Test Webhook Verification

```bash
# Simulate Meta's verification request
curl -X GET "https://api.datamonks.ai/webhooks/meta?\
hub.mode=subscribe&\
hub.verify_token=dm_verify_2024_Xk9mPq&\
hub.challenge=challenge_token_123"

# Expected response:
# challenge_token_123
```

### 14.2 Test Incoming WhatsApp Message (Simulate Webhook)

```bash
# Simulate an incoming WhatsApp message
curl -X POST "https://api.datamonks.ai/webhooks/meta" \
  -H "Content-Type: application/json" \
  -H "X-Hub-Signature-256: sha256=<generate_signature>" \
  -d '{
    "object": "whatsapp_business_account",
    "entry": [{
      "id": "123456789",
      "changes": [{
        "value": {
          "messaging_product": "whatsapp",
          "metadata": {
            "display_phone_number": "254712345678",
            "phone_number_id": "123456789012345"
          },
          "contacts": [{
            "profile": {"name": "Test User"},
            "wa_id": "254712345678"
          }],
          "messages": [{
            "from": "254712345678",
            "id": "wamid.test123",
            "timestamp": "1704067200",
            "text": {"body": "Hello, do you have coffee?"},
            "type": "text"
          }]
        },
        "field": "messages"
      }]
    }]
  }'

# Expected response:
# {"status":"received"}
```

### 14.3 Generate Signature for Testing

```python
import hmac
import hashlib
import json

APP_SECRET = "your_app_secret"
payload = json.dumps({...})  # Your webhook payload

signature = hmac.new(
    APP_SECRET.encode(),
    payload.encode(),
    hashlib.sha256
).hexdigest()

print(f"sha256={signature}")
```

### 14.4 Test Outbound WhatsApp Message

```bash
# Send a text message
curl -X POST "https://graph.facebook.com/v18.0/<PHONE_NUMBER_ID>/messages" \
  -H "Authorization: Bearer EAAxxxxxxxx..." \
  -H "Content-Type: application/json" \
  -d '{
    "messaging_product": "whatsapp",
    "recipient_type": "individual",
    "to": "254712345678",
    "type": "text",
    "text": {"body": "Hello from DataMonks AI! \ud83d\ude80"}
  }'

# Send with quick reply buttons
curl -X POST "https://graph.facebook.com/v18.0/<PHONE_NUMBER_ID>/messages" \
  -H "Authorization: Bearer EAAxxxxxxxx..." \
  -H "Content-Type: application/json" \
  -d '{
    "messaging_product": "whatsapp",
    "to": "254712345678",
    "type": "interactive",
    "interactive": {
      "type": "button",
      "body": {"text": "What would you like to do?"},
      "action": {
        "buttons": [
          {"type": "reply", "reply": {"id": "view_products", "title": "View Products"}},
          {"type": "reply", "reply": {"id": "book_apt", "title": "Book Appt"}},
          {"type": "reply", "reply": {"id": "my_orders", "title": "My Orders"}}
        ]
      }
    }
  }'

# Send a template message
curl -X POST "https://graph.facebook.com/v18.0/<PHONE_NUMBER_ID>/messages" \
  -H "Authorization: Bearer EAAxxxxxxxx..." \
  -H "Content-Type: application/json" \
  -d '{
    "messaging_product": "whatsapp",
    "to": "254712345678",
    "type": "template",
    "template": {
      "name": "welcome_message",
      "language": {"code": "en"},
      "components": [{
        "type": "body",
        "parameters": [
          {"type": "text", "text": "John"},
          {"type": "text", "text": "DataMonks Cafe"}
        ]
      }]
    }
  }'
```

### 14.5 Test Outbound Instagram/Messenger Message

```bash
# Send Instagram DM
curl -X POST "https://graph.facebook.com/v18.0/<PAGE_ID>/messages" \
  -H "Authorization: Bearer EAAxxxxxxxx..." \
  -H "Content-Type: application/json" \
  -d '{
    "recipient": {"id": "<INSTAGRAM_USER_PSID>"},
    "message": {"text": "Hello! How can I help you today?"},
    "messaging_type": "RESPONSE"
  }'

# Send with buttons
curl -X POST "https://graph.facebook.com/v18.0/<PAGE_ID>/messages" \
  -H "Authorization: Bearer EAAxxxxxxxx..." \
  -H "Content-Type: application/json" \
  -d '{
    "recipient": {"id": "<INSTAGRAM_USER_PSID>"},
    "message": {
      "attachment": {
        "type": "template",
        "payload": {
          "template_type": "button",
          "text": "What would you like to do?",
          "buttons": [
            {"type": "postback", "title": "View Products", "payload": "VIEW_PRODUCTS"},
            {"type": "postback", "title": "Book Appt", "payload": "BOOK_APPOINTMENT"}
          ]
        }
      }
    },
    "messaging_type": "RESPONSE"
  }'
```

---

## 15. Moving from Sandbox to Production

### 15.1 Pre-Production Checklist

```
□ Switch from test phone number to production number
□ Generate and configure permanent System User token
□ All message templates submitted and approved
□ Privacy Policy and Terms hosted on verified domain
□ App Review submitted and approved (for Instagram/Messenger)
□ Business verification completed
□ Webhook endpoint uses HTTPS with valid SSL
□ App Secret configured and signature verification enabled
□ Rate limiting implemented per tenant
□ Error handling and retry logic in place
□ Logging configured for production
□ Monitoring and alerting set up
□ Database backups configured
□ M-Pesa integration tested in sandbox
□ End-to-end conversation flows tested
```

### 15.2 App Review Submission

1. **App Dashboard → App Review → Start a Submission**
2. Select your use case:
   - **WhatsApp**: Select "Business Messaging"
   - **Instagram**: Select "Instagram Messaging"
   - **Messenger**: Select "Pages Messaging"
3. Upload:
   - Screen recording (2–5 minutes)
   - Business registration documents
   - Data handling disclosure
4. Submit and wait (typically 3–5 business days)

### 15.3 Production Rate Limits

| Product | Rate Limit | Notes |
|---------|-----------|-------|
| **WhatsApp** | 80 msg/sec per app | Can request increase |
| **Instagram** | Depends on Page | Generally 100+ msg/min |
| **Messenger** | Depends on Page | Generally 100+ msg/min |

---

## 16. Kenya-Specific Notes

### 16.1 M-Pesa + WhatsApp Integration

In Kenya, M-Pesa is the dominant payment method. The integration flow:

```
┌──────────┐    ┌──────────┐    ┌──────────┐    ┌──────────┐
│ Customer │───▶│ WhatsApp │───▶│ DataMonks│───▶│  M-Pesa  │
│          │    │          │    │  AI      │    │  API     │
└──────────┘    └──────────┘    └──────────┘    └──────────┘
     │                                   │              │
     │ 1. "I'd like to order coffee"     │              │
     │──────────────────────────────────▶│              │
     │                                   │ 2. STK Push  │
     │                                   │─────────────▶│
     │                                   │              │
     │ 3. M-Pesa prompt on phone         │              │
     │◀──────────────────────────────────│◀─────────────│
     │                                   │              │
     │ 4. Enter PIN                      │              │
     │──────────────────────────────────▶│              │
     │                                   │ 5. Callback  │
     │                                   │◀─────────────│
     │                                   │              │
     │ 6. "Payment confirmed!"           │              │
     │◀──────────────────────────────────│              │
```

### 16.2 Safaricom M-Pesa Daraja API

```python
# Kenya M-Pesa STK Push integration
# app/services/payments/mpesa.py

import requests
import base64
import datetime
from typing import Dict
from app.core.config import settings

class MpesaClient:
    """
    M-Pesa Daraja API Client for Kenya.
    Handles STK Push (Lipa Na M-Pesa Online) and C2B transactions.
    """
    
    SANDBOX_BASE = "https://sandbox.safaricom.co.ke"
    PRODUCTION_BASE = "https://api.safaricom.co.ke"
    
    def __init__(self):
        self.consumer_key = settings.MPESA_CONSUMER_KEY
        self.consumer_secret = settings.MPESA_CONSUMER_SECRET
        self.passkey = settings.MPESA_PASSKEY
        self.shortcode = settings.MPESA_SHORTCODE  # Business shortcode
        self.base_url = (
            self.PRODUCTION_BASE if settings.ENV == "production"
            else self.SANDBOX_BASE
        )
    
    def _get_access_token(self) -> str:
        """Get OAuth access token from Safaricom."""
        credentials = base64.b64encode(
            f"{self.consumer_key}:{self.consumer_secret}".encode()
        ).decode()
        
        response = requests.get(
            f"{self.base_url}/oauth/v1/generate?grant_type=client_credentials",
            headers={"Authorization": f"Basic {credentials}"}
        )
        response.raise_for_status()
        
        return response.json()["access_token"]
    
    async def initiate_stk_push(
        self,
        phone_number: str,      # Format: 254712345678
        amount: int,            # Amount in KES
        account_reference: str, # Order ID or reference
        transaction_desc: str = "DataMonks Payment"
    ) -> Dict:
        """
        Initiate STK Push (Lipa Na M-Pesa Online).
        
        The customer receives a USSD prompt on their phone
        to enter their M-Pesa PIN.
        
        Args:
            phone_number: Customer phone (254XXXXXXXXX format)
            amount: Amount in Kenyan Shillings
            account_reference: Your internal reference (e.g., order ID)
            transaction_desc: Description shown to customer
        
        Returns:
            Dict with MerchantRequestID, CheckoutRequestID, and ResponseCode
        """
        
        access_token = self._get_access_token()
        
        # Generate timestamp and password
        timestamp = datetime.datetime.now().strftime("%Y%m%d%H%M%S")
        password = base64.b64encode(
            f"{self.shortcode}{self.passkey}{timestamp}".encode()
        ).decode()
        
        # Format phone number
        if phone_number.startswith("0"):
            phone_number = "254" + phone_number[1:]
        elif phone_number.startswith("+"):
            phone_number = phone_number[1:]
        
        payload = {
            "BusinessShortCode": self.shortcode,
            "Password": password,
            "Timestamp": timestamp,
            "TransactionType": "CustomerPayBillOnline",
            "Amount": amount,
            "PartyA": phone_number,
            "PartyB": self.shortcode,
            "PhoneNumber": phone_number,
            "CallBackURL": f"{settings.API_BASE_URL}/webhooks/mpesa/callback",
            "AccountReference": account_reference,
            "TransactionDesc": transaction_desc
        }
        
        response = requests.post(
            f"{self.base_url}/mpesa/stkpush/v1/processrequest",
            json=payload,
            headers={"Authorization": f"Bearer {access_token}"}
        )
        response.raise_for_status()
        
        result = response.json()
        
        if result.get("ResponseCode") == "0":
            # Store CheckoutRequestID for callback matching
            await self._store_pending_transaction(
                merchant_request_id=result["MerchantRequestID"],
                checkout_request_id=result["CheckoutRequestID"],
                account_reference=account_reference,
                phone_number=phone_number,
                amount=amount
            )
        
        return result
    
    async def handle_callback(self, callback_data: Dict) -> Dict:
        """
        Handle M-Pesa STK Push callback.
        
        This endpoint receives the payment result from Safaricom
        after the customer completes the STK Push.
        
        Args:
            callback_data: The JSON payload from Safaricom
        
        Returns:
            Dict with payment status and order update result
        """
        
        body = callback_data.get("Body", {}).get("stkCallback", {})
        
        checkout_request_id = body.get("CheckoutRequestID")
        result_code = body.get("ResultCode")
        result_desc = body.get("ResultDesc")
        
        # Find pending transaction
        transaction = await self._get_pending_transaction(checkout_request_id)
        
        if result_code == 0:
            # Payment successful
            callback_items = body.get("CallbackMetadata", {}).get("Item", [])
            
            # Extract payment details
            mpesa_receipt_number = next(
                (item["Value"] for item in callback_items if item["Name"] == "MpesaReceiptNumber"),
                None
            )
            transaction_date = next(
                (item["Value"] for item in callback_items if item["Name"] == "TransactionDate"),
                None
            )
            phone_number = next(
                (item["Value"] for item in callback_items if item["Name"] == "PhoneNumber"),
                None
            )
            amount = next(
                (item["Value"] for item in callback_items if item["Name"] == "Amount"),
                None
            )
            
            # Update order as paid
            await self._confirm_payment(
                account_reference=transaction["account_reference"],
                mpesa_receipt=mpesa_receipt_number,
                amount=amount,
                phone=phone_number
            )
            
            # Send confirmation via WhatsApp
            await self._send_payment_confirmation(
                phone=transaction["phone_number"],
                order_id=transaction["account_reference"],
                amount=amount,
                receipt=mpesa_receipt_number
            )
            
            return {
                "status": "success",
                "receipt": mpesa_receipt_number,
                "order_id": transaction["account_reference"]
            }
        
        else:
            # Payment failed
            await self._handle_failed_payment(
                account_reference=transaction["account_reference"],
                reason=result_desc
            )
            
            return {
                "status": "failed",
                "reason": result_desc,
                "order_id": transaction["account_reference"]
            }
```

### 16.3 Kenyan Regulatory Compliance

```python
# Compliance checks for Kenya market
KENYA_COMPLIANCE = {
    "data_protection": {
        "law": "Data Protection Act 2019",
        "regulator": "Office of the Data Protection Commissioner (ODPC)",
        "requirements": [
            "Explicit consent before collecting personal data",
            "Data minimization — collect only what's needed",
            "Purpose limitation — use data only for stated purpose",
            "Right to access, rectification, erasure",
            "Data breach notification within 72 hours",
            "Cross-border transfer safeguards"
        ],
        "dpo_required": True,  # Data Protection Officer
        "registration_url": "https://www.odpc.go.ke"
    },
    
    "communications": {
        "law": "Kenya Information and Communications Act",
        "regulator": "Communications Authority of Kenya (CA)",
        "requirements": [
            "No unsolicited marketing messages without opt-in",
            "Clear opt-out mechanism (reply STOP)",
            "Business identification in all messages",
            "Operating hours: 8 AM – 6 PM for promotional messages"
        ]
    },
    
    "financial": {
        "law": "National Payment System Act",
        "regulator": "Central Bank of Kenya",
        "mpesa_requirements": [
            "M-Pesa Business account required",
            "Transaction limits apply per KYC tier",
            "Keep transaction records for 7 years",
            "Report suspicious transactions"
        ]
    }
}
```

### 16.4 Localized Message Templates

| Scenario | English | Kiswahili | Sheng |
|----------|---------|-----------|-------|
| Welcome | "Welcome! How can I help?" | "Karibu! Nikusaidie vipi?" | "Niaje! Naweza nini?" |
| Order confirmed | "Your order is confirmed!" | "Order yako imethibitishwa!" | "Order yako imeland!" |
| Payment prompt | "M-Pesa prompt sent!" | "M-Pesa prompt imetumwa!" | "STK imeenda!" |
| Thank you | "Thank you for your order!" | "Asante kwa order yako!" | "Big up!" |

---

## 17. Troubleshooting

### 17.1 Common Errors and Fixes

| Error | Cause | Solution |
|-------|-------|----------|
| `Webhook verification failed` | Wrong verify token | Double-check `WEBHOOK_VERIFY_TOKEN` matches what you entered in Meta dashboard |
| `Invalid signature` | App Secret mismatch | Verify `META_APP_SECRET` matches the one in App Dashboard → Settings → Basic |
| `Access token expired` | Using temporary token | Generate permanent System User token (Step 5) |
| `Phone number not registered` | Number has existing WA account | Delete existing WA account from that number first |
| `Message template not found` | Template not approved or wrong name | Check template status in dashboard; names are case-sensitive |
| `24-hour window expired` | Sent freeform message outside window | Always use approved templates for first message |
| `Rate limit exceeded` | Too many messages too fast | Implement rate limiting; check Meta rate limit headers |
| `Recipient not in test list` | Test number restriction | Add recipient to test list, or switch to production number |
| `Instagram permission denied` | App review not approved | Submit for App Review with screen recording |
| `Page not subscribed` | Page not linked to webhook | Go to Messenger → Settings → Webhooks → Subscribe Page |
| `WABA not found` | Wrong WABA ID | Copy correct WABA ID from WhatsApp → Getting Started |

### 17.2 Webhook Not Receiving Messages

```bash
# 1. Check if endpoint is publicly accessible
curl -X GET "https://api.datamonks.ai/webhooks/meta?hub.mode=subscribe&hub.verify_token=TEST&hub.challenge=123"

# 2. Verify SSL certificate
curl -v "https://api.datamonks.ai/health"
# Look for: SSL certificate verify ok

# 3. Check server logs
docker logs datamonks-api | grep webhook

# 4. Verify callback URL in Meta dashboard
# Must be HTTPS, no localhost, no self-signed certs in production

# 5. Check firewall/security groups
# Port 443 must be open
# Cloudflare/WAF may block Meta IPs — whitelist them
```

### 17.3 Debugging Webhook Payloads

```python
# Add this to your webhook handler for debugging
@app.post("/webhooks/meta/debug")
async def debug_webhook(request: Request):
    """Debug endpoint — logs full payload without processing."""
    body = await request.body()
    headers = dict(request.headers)
    
    logger.info(f"=== WEBHOOK DEBUG ===")
    logger.info(f"Headers: {json.dumps(headers, indent=2)}")
    logger.info(f"Body: {body.decode()}")
    
    return {"received": True}
```

---

## 18. Quick Reference Checklist

### Setup Checklist (Follow in Order)

```
□ 1. Meta Business Account created and verified
□ 2. Business domain verified
□ 3. Privacy Policy hosted on verified domain
□ 4. App created at developers.facebook.com
□ 5. App ID and App Secret copied to .env
□ 6. WhatsApp product added
□ 7. WhatsApp test number configured
□ 8. WhatsApp production number added and verified
□ 9. WABA ID and Phone Number ID copied to .env
□ 10. Instagram product added
□ 11. Instagram Business account connected to Facebook Page
□ 12. Messenger product added
□ 13. Facebook Page linked
□ 14. System User created
□ 15. Assets assigned to System User (WABA, Page, IG)
□ 16. Permanent access token generated and stored
□ 17. Webhook endpoint deployed and publicly accessible
□ 18. Verify token configured in code and dashboard
□ 19. Webhook verification successful
□ 20. Webhook fields subscribed (messages, deliveries, reads, postbacks)
□ 21. Message templates created via API
□ 22. Templates approved by Meta
□ 23. M-Pesa Daraja API credentials obtained
□ 24. M-Pesa callback URL configured
□ 25. End-to-end test: Send → Receive → Reply
□ 26. App Review submitted (for Instagram/Messenger production)
□ 27. Rate limiting configured
□ 28. Error handling and logging configured
□ 29. Production deployment ready
```

### Environment Variables

```bash
# Meta Platform
META_APP_ID=your_app_id
META_APP_SECRET=your_app_secret
META_ACCESS_TOKEN=EAAxxxxx_your_permanent_token
META_VERIFY_TOKEN=your_webhook_verify_token
META_WABA_ID=your_waba_id
META_WHATSAPP_PHONE_ID=your_phone_number_id
META_INSTAGRAM_PAGE_ID=your_instagram_page_id
META_MESSENGER_PAGE_ID=your_messenger_page_id

# M-Pesa (Kenya)
MPESA_CONSUMER_KEY=your_consumer_key
MPESA_CONSUMER_SECRET=your_consumer_secret
MPESA_PASSKEY=your_passkey
MPESA_SHORTCODE=174379
MPESA_ENVIRONMENT=sandbox  # or "production"

# Application
API_BASE_URL=https://api.datamonks.ai
ENVIRONMENT=production
```

---

> **Next Document:** [02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md](02-TECHNICAL-ARCHITECTURE-BLUEPRINT.md) — Complete system architecture, multi-tenancy, AI pipeline, and scaling strategy.
