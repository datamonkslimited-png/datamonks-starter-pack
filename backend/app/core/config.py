"""
DataMonks AI Business Assistant — Application Configuration

All settings loaded from environment via Pydantic v2 Settings.
Environment-specific overrides supported via .env.{ENV} files.
"""

from __future__ import annotations

import os
from typing import Optional, List

from pydantic import Field, field_validator
from pydantic_settings import BaseSettings, SettingsConfigDict


class DatabaseSettings(BaseSettings):
    """PostgreSQL + PostGIS + pgvector connection."""

    url: str = Field(
        default="postgresql+asyncpg://datamonks:datamonks@localhost:5432/datamonks",
        alias="DATABASE_URL",
    )
    pool_size: int = Field(default=10, alias="DB_POOL_SIZE")
    max_overflow: int = Field(default=20, alias="DB_MAX_OVERFLOW")
    pool_pre_ping: bool = Field(default=True, alias="DB_POOL_PRE_PING")
    echo: bool = Field(default=False, alias="DB_ECHO")


class RedisSettings(BaseSettings):
    """Redis connection for caching, sessions, and Celery broker."""

    url: str = Field(
        default="redis://localhost:6379/0", alias="REDIS_URL"
    )
    celery_broker_url: str = Field(
        default="redis://localhost:6379/1", alias="CELERY_BROKER_URL"
    )
    celery_result_backend: str = Field(
        default="redis://localhost:6379/2", alias="CELERY_RESULT_BACKEND"
    )
    cache_ttl: int = Field(default=300, alias="REDIS_CACHE_TTL")
    session_ttl: int = Field(default=86400, alias="REDIS_SESSION_TTL")


class JWTSettings(BaseSettings):
    """JWT token configuration."""

    secret_key: str = Field(default="dev-secret-change-me", alias="JWT_SECRET_KEY")
    algorithm: str = Field(default="HS256", alias="JWT_ALGORITHM")
    access_token_expire_minutes: int = Field(
        default=30, alias="JWT_ACCESS_TOKEN_EXPIRE_MINUTES"
    )
    refresh_token_expire_days: int = Field(
        default=7, alias="JWT_REFRESH_TOKEN_EXPIRE_DAYS"
    )


class AnthropicSettings(BaseSettings):
    """Anthropic Claude AI configuration."""

    api_key: str = Field(default="", alias="ANTHROPIC_API_KEY")
    haiku_model: str = Field(
        default="claude-3-haiku-20240307", alias="ANTHROPIC_HAIKU_MODEL"
    )
    sonnet_model: str = Field(
        default="claude-3-sonnet-20240229", alias="ANTHROPIC_SONNET_MODEL"
    )
    haiku_max_tokens: int = Field(default=512, alias="ANTHROPIC_HAIKU_MAX_TOKENS")
    sonnet_max_tokens: int = Field(
        default=2048, alias="ANTHROPIC_SONNET_MAX_TOKENS"
    )
    haiku_temperature: float = Field(default=0.3, alias="ANTHROPIC_HAIKU_TEMP")
    sonnet_temperature: float = Field(default=0.7, alias="ANTHROPIC_SONNET_TEMP")


class MetaSettings(BaseSettings):
    """Meta Cloud API for WhatsApp, Instagram, Messenger."""

    verify_token: str = Field(
        default="datamonks-verify-token", alias="META_VERIFY_TOKEN"
    )
    app_secret: str = Field(default="", alias="META_APP_SECRET")
    api_version: str = Field(default="v18.0", alias="META_API_VERSION")
    base_url: str = Field(
        default="https://graph.facebook.com", alias="META_BASE_URL"
    )

    # WhatsApp Business Account
    waba_id: str = Field(default="", alias="META_WABA_ID")
    whatsapp_phone_id: str = Field(
        default="", alias="META_WHATSAPP_PHONE_ID"
    )
    whatsapp_access_token: str = Field(
        default="", alias="META_WHATSAPP_ACCESS_TOKEN"
    )

    # Instagram
    instagram_access_token: str = Field(
        default="", alias="META_INSTAGRAM_ACCESS_TOKEN"
    )
    instagram_account_id: str = Field(
        default="", alias="META_INSTAGRAM_ACCOUNT_ID"
    )

    # Messenger
    messenger_access_token: str = Field(
        default="", alias="META_MESSENGER_ACCESS_TOKEN"
    )


class MPesaSettings(BaseSettings):
    """M-Pesa Daraja API configuration."""

    consumer_key: str = Field(default="", alias="MPESA_CONSUMER_KEY")
    consumer_secret: str = Field(default="", alias="MPESA_CONSUMER_SECRET")
    shortcode: str = Field(default="", alias="MPESA_SHORTCODE")
    passkey: str = Field(default="", alias="MPESA_PASSKEY")
    environment: str = Field(default="sandbox", alias="MPESA_ENVIRONMENT")
    callback_url: str = Field(
        default="https://api.datamonks.ai/api/v1/payments/callback",
        alias="MPESA_CALLBACK_URL",
    )
    stk_push_url_sandbox: str = Field(
        default="https://sandbox.safaricom.co.ke/mpesa/stkpush/v1/processrequest",
        alias="MPESA_STK_PUSH_URL_SANDBOX",
    )
    stk_push_url_production: str = Field(
        default="https://api.safaricom.co.ke/mpesa/stkpush/v1/processrequest",
        alias="MPESA_STK_PUSH_URL_PRODUCTION",
    )
    oauth_url_sandbox: str = Field(
        default="https://sandbox.safaricom.co.ke/oauth/v1/generate?grant_type=client_credentials",
        alias="MPESA_OAUTH_URL_SANDBOX",
    )
    oauth_url_production: str = Field(
        default="https://api.safaricom.co.ke/oauth/v1/generate?grant_type=client_credentials",
        alias="MPESA_OAUTH_URL_PRODUCTION",
    )


class AWSSettings(BaseSettings):
    """AWS S3 for media storage."""

    access_key_id: str = Field(default="", alias="AWS_ACCESS_KEY_ID")
    secret_access_key: str = Field(
        default="", alias="AWS_SECRET_ACCESS_KEY"
    )
    region: str = Field(default="af-south-1", alias="AWS_REGION")
    s3_bucket: str = Field(
        default="datamonks-media", alias="AWS_S3_BUCKET"
    )
    s3_endpoint: Optional[str] = Field(
        default=None, alias="AWS_S3_ENDPOINT"
    )


class RateLimitSettings(BaseSettings):
    """Rate limiting configuration per channel and tier."""

    webhook_per_second: float = Field(
        default=100.0, alias="RATE_LIMIT_WEBHOOK_RPS"
    )
    ai_requests_per_minute_free: int = Field(
        default=20, alias="RATE_LIMIT_AI_FREE_RPM"
    )
    ai_requests_per_minute_pro: int = Field(
        default=100, alias="RATE_LIMIT_AI_PRO_RPM"
    )
    ai_requests_per_minute_enterprise: int = Field(
        default=500, alias="RATE_LIMIT_AI_ENTERPRISE_RPM"
    )
    meta_outbound_per_second: int = Field(
        default=10, alias="RATE_LIMIT_META_OUTBOUND_RPS"
    )


class SentrySettings(BaseSettings):
    """Sentry error tracking."""

    dsn: Optional[str] = Field(default=None, alias="SENTRY_DSN")
    environment: str = Field(default="development", alias="SENTRY_ENVIRONMENT")
    traces_sample_rate: float = Field(
        default=1.0, alias="SENTRY_TRACES_SAMPLE_RATE"
    )
    profiles_sample_rate: float = Field(
        default=1.0, alias="SENTRY_PROFILES_SAMPLE_RATE"
    )


class Settings(BaseSettings):
    """Root settings class — aggregates all sub-configs."""

    model_config = SettingsConfigDict(
        env_file=f".env.{os.getenv('ENVIRONMENT', 'development')}",
        env_file_encoding="utf-8",
        extra="ignore",
        case_sensitive=False,
    )

    # ── General ──────────────────────────────────────────────────────────────
    app_name: str = Field(default="DataMonks AI Business Assistant")
    environment: str = Field(default="development", alias="ENVIRONMENT")
    debug: bool = Field(default=True, alias="DEBUG")
    version: str = Field(default="1.0.0", alias="APP_VERSION")
    api_prefix: str = Field(default="/api/v1", alias="API_PREFIX")
    allowed_hosts: List[str] = Field(
        default_factory=lambda: ["*"], alias="ALLOWED_HOSTS"
    )

    # ── Sub-configs ──────────────────────────────────────────────────────────
    db: DatabaseSettings = Field(default_factory=DatabaseSettings)
    redis: RedisSettings = Field(default_factory=RedisSettings)
    jwt: JWTSettings = Field(default_factory=JWTSettings)
    anthropic: AnthropicSettings = Field(default_factory=AnthropicSettings)
    meta: MetaSettings = Field(default_factory=MetaSettings)
    mpesa: MPesaSettings = Field(default_factory=MPesaSettings)
    aws: AWSSettings = Field(default_factory=AWSSettings)
    rate_limit: RateLimitSettings = Field(default_factory=RateLimitSettings)
    sentry: SentrySettings = Field(default_factory=SentrySettings)

    # ── AI Defaults ──────────────────────────────────────────────────────────
    default_ai_model: str = Field(default="haiku", alias="DEFAULT_AI_MODEL")
    enable_ai_caching: bool = Field(default=True, alias="ENABLE_AI_CACHING")
    ai_cache_ttl: int = Field(default=3600, alias="AI_CACHE_TTL")
    conversation_context_window: int = Field(
        default=20, alias="CONVERSATION_CONTEXT_WINDOW"
    )
    conversation_summary_threshold: int = Field(
        default=50, alias="CONVERSATION_SUMMARY_THRESHOLD"
    )

    @field_validator("environment", mode="before")
    @classmethod
    def _validate_environment(cls, v: str) -> str:
        allowed = {"development", "staging", "production", "testing"}
        val = str(v).lower()
        if val not in allowed:
            raise ValueError(
                f"Invalid ENVIRONMENT '{val}'. Must be one of: {allowed}"
            )
        return val

    @property
    def is_development(self) -> bool:
        return self.environment == "development"

    @property
    def is_staging(self) -> bool:
        return self.environment == "staging"

    @property
    def is_production(self) -> bool:
        return self.environment == "production"

    @property
    def is_testing(self) -> bool:
        return self.environment == "testing"


# ── Global singleton ─────────────────────────────────────────────────────────
settings = Settings()
