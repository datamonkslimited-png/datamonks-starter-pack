# ============================================================================
# DataMonks Platform - Terraform Variables
# ============================================================================
# All configurable parameters for the DataMonks AWS infrastructure.
# Copy terraform.tfvars.example to terraform.tfvars and customize values.
# Sensitive values should be set via environment variables or Terraform Cloud.
# ============================================================================

# ---------------------------------------------------------------------------
# Project & Environment
# ---------------------------------------------------------------------------
variable "project_name" {
  description = "Project name used for resource naming and tagging"
  type        = string
  default     = "datamonks"
}

variable "environment" {
  description = "Deployment environment (production, staging, development)"
  type        = string
  default     = "production"

  validation {
    condition     = contains(["production", "staging", "development"], var.environment)
    error_message = "Environment must be one of: production, staging, development."
  }
}

variable "aws_region" {
  description = "Primary AWS region for all resources"
  type        = string
  default     = "af-south-1"  # Cape Town - closest for African SMEs
}

variable "aws_secondary_region" {
  description = "Secondary AWS region for disaster recovery / failover"
  type        = string
  default     = "eu-west-1"   # Ireland
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------
variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "List of AZs to deploy resources across"
  type        = list(string)
  default     = ["af-south-1a", "af-south-1b"]
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "CIDR blocks for private subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.3.0/24", "10.0.4.0/24"]
}

variable "database_subnet_cidrs" {
  description = "CIDR blocks for database subnets (one per AZ)"
  type        = list(string)
  default     = ["10.0.5.0/24", "10.0.6.0/24"]
}

# ---------------------------------------------------------------------------
# Domain & SSL
# ---------------------------------------------------------------------------
variable "domain_name" {
  description = "Primary domain name for the application"
  type        = string
  default     = "app.datamonks.africa"
}

variable "api_subdomain" {
  description = "Subdomain for the API service"
  type        = string
  default     = "api.datamonks.africa"
}

variable "route53_zone_id" {
  description = "Route53 hosted zone ID for the domain (empty to skip DNS)"
  type        = string
  default     = ""
}

variable "acm_certificate_arn" {
  description = "ARN of ACM certificate for HTTPS (empty to create new)"
  type        = string
  default     = ""
}

variable "enable_custom_domain" {
  description = "Whether to configure custom domain and SSL"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# ECS / Container Settings
# ---------------------------------------------------------------------------
variable "ecs_cluster_name" {
  description = "Name of the ECS Fargate cluster"
  type        = string
  default     = "datamonks-cluster"
}

variable "backend_container_port" {
  description = "Port exposed by the backend container"
  type        = number
  default     = 8000
}

variable "backend_task_cpu" {
  description = "CPU units for backend task (256 = 0.25 vCPU)"
  type        = number
  default     = 512   # 0.5 vCPU - MVP tier
}

variable "backend_task_memory" {
  description = "Memory (MiB) for backend task"
  type        = number
  default     = 1024  # 1 GB - MVP tier
}

variable "backend_desired_count" {
  description = "Initial number of backend task instances"
  type        = number
  default     = 1
}

variable "backend_max_count" {
  description = "Maximum number of backend task instances (auto-scaling)"
  type        = number
  default     = 4
}

variable "backend_min_count" {
  description = "Minimum number of backend task instances (auto-scaling)"
  type        = number
  default     = 1
}

variable "celery_worker_cpu" {
  description = "CPU units for Celery worker task"
  type        = number
  default     = 512
}

variable "celery_worker_memory" {
  description = "Memory (MiB) for Celery worker task"
  type        = number
  default     = 1024
}

variable "celery_worker_desired_count" {
  description = "Number of Celery worker instances"
  type        = number
  default     = 1
}

variable "celery_beat_cpu" {
  description = "CPU units for Celery beat scheduler task"
  type        = number
  default     = 256
}

variable "celery_beat_memory" {
  description = "Memory (MiB) for Celery beat scheduler task"
  type        = number
  default     = 512
}

variable "frontend_container_port" {
  description = "Port exposed by the frontend container (if SSR)"
  type        = number
  default     = 3000
}

variable "frontend_task_cpu" {
  description = "CPU units for frontend task"
  type        = number
  default     = 256
}

variable "frontend_task_memory" {
  description = "Memory (MiB) for frontend task"
  type        = number
  default     = 512
}

# ---------------------------------------------------------------------------
# Auto-scaling Settings
# ---------------------------------------------------------------------------
variable "autoscaling_cpu_target" {
  description = "Target CPU utilization percentage for auto-scaling"
  type        = number
  default     = 70
}

variable "autoscaling_memory_target" {
  description = "Target memory utilization percentage for auto-scaling"
  type        = number
  default     = 75
}

variable "autoscaling_request_count_target" {
  description = "Target requests per task for ALB request count scaling"
  type        = number
  default     = 1000
}

variable "autoscaling_scale_in_cooldown" {
  description = "Cooldown period (seconds) before scaling in"
  type        = number
  default     = 300
}

variable "autoscaling_scale_out_cooldown" {
  description = "Cooldown period (seconds) before scaling out"
  type        = number
  default     = 60
}

# ---------------------------------------------------------------------------
# RDS PostgreSQL Database
# ---------------------------------------------------------------------------
variable "db_instance_class" {
  description = "RDS instance class (MVP: db.t3.medium, Production: db.r6g.large+)"
  type        = string
  default     = "db.t3.medium"
}

variable "db_engine_version" {
  description = "PostgreSQL engine version"
  type        = string
  default     = "16.2"
}

variable "db_allocated_storage" {
  description = "Initial storage allocation in GB"
  type        = number
  default     = 20
}

variable "db_max_allocated_storage" {
  description = "Maximum storage for autoscaling in GB"
  type        = number
  default     = 100
}

variable "db_storage_type" {
  description = "Storage type (gp3 recommended for performance)"
  type        = string
  default     = "gp3"
}

variable "db_multi_az" {
  description = "Enable Multi-AZ deployment for high availability"
  type        = bool
  default     = false  # Set to true for production
}

variable "db_backup_retention_period" {
  description = "Number of days to retain automated backups"
  type        = number
  default     = 7
}

variable "db_backup_window" {
  description = "Preferred backup window (UTC)"
  type        = string
  default     = "02:00-03:00"
}

variable "db_maintenance_window" {
  description = "Preferred maintenance window (UTC)"
  type        = string
  default     = "Mon:03:00-Mon:04:00"
}

variable "db_deletion_protection" {
  description = "Enable deletion protection for the database"
  type        = bool
  default     = false  # Set to true for production
}

variable "db_skip_final_snapshot" {
  description = "Skip final snapshot when destroying (false for production safety)"
  type        = bool
  default     = true
}

variable "db_performance_insights_enabled" {
  description = "Enable Performance Insights for monitoring"
  type        = bool
  default     = true
}

variable "db_monitoring_interval" {
  description = "Enhanced monitoring interval in seconds (0 to disable)"
  type        = number
  default     = 60
}

variable "db_username" {
  description = "Master database username"
  type        = string
  default     = "datamonks_admin"
}

variable "db_password" {
  description = "Master database password (must be set via env var or tfvars)"
  type        = string
  sensitive   = true
  default     = null
}

variable "db_name" {
  description = "Name of the application database"
  type        = string
  default     = "datamonks"
}

variable "db_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "db_parameter_group_family" {
  description = "DB parameter group family"
  type        = string
  default     = "postgres16"
}

variable "db_enable_insights" {
  description = "Enable RDS Performance Insights retention period in days"
  type        = number
  default     = 7
}

# ---------------------------------------------------------------------------
# ElastiCache Redis
# ---------------------------------------------------------------------------
variable "redis_node_type" {
  description = "ElastiCache Redis node type (MVP: cache.t3.micro)"
  type        = string
  default     = "cache.t3.micro"
}

variable "redis_engine_version" {
  description = "Redis engine version"
  type        = string
  default     = "7.1"
}

variable "redis_port" {
  description = "Redis port"
  type        = number
  default     = 6379
}

variable "redis_parameter_group_family" {
  description = "Redis parameter group family"
  type        = string
  default     = "redis7"
}

variable "redis_num_cache_nodes" {
  description = "Number of cache nodes (1 for single-node, 2+ for cluster)"
  type        = number
  default     = 1
}

variable "redis_snapshot_retention_limit" {
  description = "Number of days to retain Redis snapshots"
  type        = number
  default     = 7
}

variable "redis_snapshot_window" {
  description = "Preferred snapshot window (UTC)"
  type        = string
  default     = "04:00-05:00"
}

variable "redis_maintenance_window" {
  description = "Preferred maintenance window (UTC)"
  type        = string
  default     = "tue:05:00-tue:06:00"
}

variable "redis_at_rest_encryption_enabled" {
  description = "Enable encryption at rest"
  type        = bool
  default     = true
}

variable "redis_transit_encryption_enabled" {
  description = "Enable encryption in transit (TLS)"
  type        = bool
  default     = true
}

variable "redis_auto_minor_version_upgrade" {
  description = "Automatically apply minor version upgrades"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# S3 Storage
# ---------------------------------------------------------------------------
variable "s3_media_bucket_name" {
  description = "Name of the S3 bucket for media/attachment storage"
  type        = string
  default     = "datamonks-media"
}

variable "s3_logs_bucket_name" {
  description = "Name of the S3 bucket for ALB access logs"
  type        = string
  default     = "datamonks-logs"
}

variable "s3_backup_bucket_name" {
  description = "Name of the S3 bucket for database backups"
  type        = string
  default     = "datamonks-backups"
}

variable "s3_versioning_enabled" {
  description = "Enable S3 versioning for media bucket"
  type        = bool
  default     = true
}

variable "s3_lifecycle_transition_days" {
  description = "Days before transitioning objects to cheaper storage"
  type        = number
  default     = 90
}

variable "s3_lifecycle_storage_class" {
  description = "Storage class for lifecycle transition"
  type        = string
  default     = "STANDARD_IA"
}

# ---------------------------------------------------------------------------
# Container Images
# ---------------------------------------------------------------------------
variable "backend_image_tag" {
  description = "Docker image tag for backend service"
  type        = string
  default     = "latest"
}

variable "backend_image_repository" {
  description = "ECR repository URI for backend image"
  type        = string
  default     = ""
}

variable "celery_image_tag" {
  description = "Docker image tag for Celery worker"
  type        = string
  default     = "latest"
}

variable "frontend_image_tag" {
  description = "Docker image tag for frontend service"
  type        = string
  default     = "latest"
}

variable "frontend_image_repository" {
  description = "ECR repository URI for frontend image"
  type        = string
  default     = ""
}

# ---------------------------------------------------------------------------
# Application Secrets (set via environment variables or secrets manager)
# ---------------------------------------------------------------------------
variable "app_secret_key" {
  description = "Secret key for JWT/session encryption"
  type        = string
  sensitive   = true
  default     = null
}

variable "encryption_key" {
  description = "Database encryption key"
  type        = string
  sensitive   = true
  default     = null
}

variable "openai_api_key" {
  description = "OpenAI API key for AI features"
  type        = string
  sensitive   = true
  default     = ""
}

variable "anthropic_api_key" {
  description = "Anthropic API key for Claude models"
  type        = string
  sensitive   = true
  default     = ""
}

variable "whatsapp_api_token" {
  description = "WhatsApp Business API token"
  type        = string
  sensitive   = true
  default     = ""
}

variable "whatsapp_phone_number_id" {
  description = "WhatsApp phone number ID"
  type        = string
  default     = ""
}

variable "whatsapp_webhook_verify_token" {
  description = "Webhook verification token for WhatsApp"
  type        = string
  sensitive   = true
  default     = null
}

variable "paystack_secret_key" {
  description = "Paystack secret key for payments"
  type        = string
  sensitive   = true
  default     = ""
}

variable "sentry_dsn" {
  description = "Sentry DSN for error tracking"
  type        = string
  sensitive   = true
  default     = ""
}

# ---------------------------------------------------------------------------
# Monitoring & Logging
# ---------------------------------------------------------------------------
variable "enable_container_insights" {
  description = "Enable CloudWatch Container Insights for ECS"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "enable_alarms" {
  description = "Enable CloudWatch alarms for critical metrics"
  type        = bool
  default     = true
}

variable "alarm_cpu_threshold" {
  description = "CPU utilization alarm threshold (%)"
  type        = number
  default     = 80
}

variable "alarm_memory_threshold" {
  description = "Memory utilization alarm threshold (%)"
  type        = number
  default     = 85
}

variable "alarm_db_cpu_threshold" {
  description = "Database CPU utilization alarm threshold (%)"
  type        = number
  default     = 80
}

variable "alarm_db_storage_threshold" {
  description = "Database free storage alarm threshold (GB)"
  type        = number
  default     = 5
}

# ---------------------------------------------------------------------------
# Security
# ---------------------------------------------------------------------------
variable "enable_waf" {
  description = "Enable AWS WAF for additional security (production recommended)"
  type        = bool
  default     = false
}

variable "enable_guardduty" {
  description = "Enable GuardDuty for threat detection"
  type        = bool
  default     = false
}

variable "enable_shield_advanced" {
  description = "Enable Shield Advanced for DDoS protection"
  type        = bool
  default     = false
}

variable "allowed_cidr_blocks" {
  description = "Additional CIDR blocks allowed to access resources"
  type        = list(string)
  default     = []
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs for network monitoring"
  type        = bool
  default     = true
}

# ---------------------------------------------------------------------------
# Feature Flags
# ---------------------------------------------------------------------------
variable "enable_analytics" {
  description = "Enable analytics collection"
  type        = bool
  default     = true
}

variable "enable_websocket" {
  description = "Enable WebSocket support"
  type        = bool
  default     = true
}

variable "rate_limit_per_minute" {
  description = "API rate limit per minute per client"
  type        = number
  default     = 100
}
