# ============================================================================
# DataMonks Platform - Terraform Outputs
# ============================================================================
# These values are displayed after terraform apply and can be used by
# other Terraform modules or CI/CD pipelines.
#
# Usage:
#   terraform output -json                    # All outputs as JSON
#   terraform output load_balancer_dns        # Single output value
#   terraform output -raw database_password   # Sensitive value
# ============================================================================

# ---------------------------------------------------------------------------
# Load Balancer
# ---------------------------------------------------------------------------
output "load_balancer_dns" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.main.dns_name
}

output "load_balancer_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.main.arn
}

output "load_balancer_zone_id" {
  description = "Route53 zone ID of the ALB (for DNS alias records)"
  value       = aws_lb.main.zone_id
}

output "api_url" {
  description = "Full HTTPS URL for the API endpoint"
  value       = "https://${var.api_subdomain}"
  depends_on  = [aws_lb.main]
}

output "app_url" {
  description = "Full HTTPS URL for the web application"
  value       = "https://${var.domain_name}"
  depends_on  = [aws_lb.main]
}

# ---------------------------------------------------------------------------
# Database
# ---------------------------------------------------------------------------
output "database_endpoint" {
  description = "RDS PostgreSQL endpoint (hostname:port)"
  value       = aws_db_instance.main.endpoint
}

output "database_address" {
  description = "RDS PostgreSQL hostname only"
  value       = aws_db_instance.main.address
}

output "database_port" {
  description = "RDS PostgreSQL port"
  value       = aws_db_instance.main.port
}

output "database_name" {
  description = "Application database name"
  value       = aws_db_instance.main.db_name
}

output "database_username" {
  description = "Master database username"
  value       = aws_db_instance.main.username
  sensitive   = true
}

output "database_connection_string" {
  description = "Full PostgreSQL connection string (without password)"
  value       = "postgresql://${aws_db_instance.main.username}@${aws_db_instance.main.endpoint}/${aws_db_instance.main.db_name}"
  sensitive   = true
}

output "database_arn" {
  description = "ARN of the RDS instance"
  value       = aws_db_instance.main.arn
}

output "database_instance_id" {
  description = "RDS instance identifier"
  value       = aws_db_instance.main.identifier
}

# ---------------------------------------------------------------------------
# Redis
# ---------------------------------------------------------------------------
output "redis_endpoint" {
  description = "ElastiCache Redis endpoint (hostname:port)"
  value       = aws_elasticache_cluster.main.cache_nodes[0].address
}

output "redis_port" {
  description = "ElastiCache Redis port"
  value       = aws_elasticache_cluster.main.port
}

output "redis_url" {
  description = "Redis connection URL"
  value       = "rediss://${aws_elasticache_cluster.main.cache_nodes[0].address}:${aws_elasticache_cluster.main.port}"
  sensitive   = true
}

output "redis_arn" {
  description = "ARN of the ElastiCache cluster"
  value       = aws_elasticache_cluster.main.arn
}

# ---------------------------------------------------------------------------
# S3 Buckets
# ---------------------------------------------------------------------------
output "media_bucket_name" {
  description = "Name of the S3 media storage bucket"
  value       = aws_s3_bucket.media.id
}

output "media_bucket_arn" {
  description = "ARN of the S3 media storage bucket"
  value       = aws_s3_bucket.media.arn
}

output "media_bucket_region" {
  description = "Region of the S3 media storage bucket"
  value       = aws_s3_bucket.media.region
}

output "media_bucket_domain_name" {
  description = "Domain name of the S3 media bucket"
  value       = aws_s3_bucket.media.bucket_regional_domain_name
}

output "logs_bucket_name" {
  description = "Name of the S3 logs bucket"
  value       = aws_s3_bucket.logs.id
}

output "backup_bucket_name" {
  description = "Name of the S3 backup bucket"
  value       = aws_s3_bucket.backups.id
}

# ---------------------------------------------------------------------------
# ECS Cluster
# ---------------------------------------------------------------------------
output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.main.name
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = aws_ecs_cluster.main.arn
}

output "ecs_cluster_id" {
  description = "ID of the ECS cluster"
  value       = aws_ecs_cluster.main.id
}

# ---------------------------------------------------------------------------
# ECR Repositories
# ---------------------------------------------------------------------------
output "ecr_backend_repository_url" {
  description = "URL of the backend ECR repository"
  value       = aws_ecr_repository.backend.repository_url
}

output "ecr_celery_repository_url" {
  description = "URL of the Celery worker ECR repository"
  value       = aws_ecr_repository.celery.repository_url
}

output "ecr_frontend_repository_url" {
  description = "URL of the frontend ECR repository"
  value       = aws_ecr_repository.frontend.repository_url
}

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private[*].id
}

output "database_subnet_ids" {
  description = "IDs of the database subnets"
  value       = aws_subnet.database[*].id
}

output "security_group_alb" {
  description = "ID of the ALB security group"
  value       = aws_security_group.alb.id
}

output "security_group_ecs" {
  description = "ID of the ECS tasks security group"
  value       = aws_security_group.ecs.id
}

output "security_group_rds" {
  description = "ID of the RDS security group"
  value       = aws_security_group.rds.id
}

output "security_group_redis" {
  description = "ID of the ElastiCache security group"
  value       = aws_security_group.redis.id
}

# ---------------------------------------------------------------------------
# IAM
# ---------------------------------------------------------------------------
output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution role"
  value       = aws_iam_role.ecs_task_execution.arn
}

output "ecs_task_role_arn" {
  description = "ARN of the ECS task role"
  value       = aws_iam_role.ecs_task.arn
}

# ---------------------------------------------------------------------------
# CloudWatch
# ---------------------------------------------------------------------------
output "cloudwatch_log_group_backend" {
  description = "Name of the backend CloudWatch log group"
  value       = aws_cloudwatch_log_group.backend.name
}

output "cloudwatch_log_group_celery" {
  description = "Name of the Celery worker CloudWatch log group"
  value       = aws_cloudwatch_log_group.celery.name
}

output "cloudwatch_log_group_frontend" {
  description = "Name of the frontend CloudWatch log group"
  value       = aws_cloudwatch_log_group.frontend.name
}

# ---------------------------------------------------------------------------
# Secrets Manager
# ---------------------------------------------------------------------------
output "secrets_manager_arn" {
  description = "ARN of the Secrets Manager secret for app credentials"
  value       = aws_secretsmanager_secret.app.arn
}

# ---------------------------------------------------------------------------
# Cost Estimates ( informational only )
# ---------------------------------------------------------------------------
output "estimated_monthly_cost_usd" {
  description = "Estimated monthly cost for MVP deployment (USD)"
  value       = <<-EOF
    Estimated AWS Monthly Costs (af-south-1, MVP):
    - ECS Fargate (backend 0.5vCPU/1GB):  ~$18
    - ECS Fargate (celery 0.5vCPU/1GB):   ~$18
    - ECS Fargate (frontend 0.25vCPU/0.5GB): ~$9
    - RDS PostgreSQL (db.t3.medium):       ~$65
    - ElastiCache Redis (t3.micro):        ~$15
    - ALB (Load Balancer):                 ~$22
    - S3 (media storage, ~10GB):           ~$0.25
    - CloudWatch Logs:                     ~$5
    - NAT Gateway (if needed):             ~$35
    - Data Transfer:                       ~$10
    ----------------------------------------
    TOTAL ESTIMATED:                       ~$197/month
    NOTE: Costs vary by usage. Use AWS Cost Explorer for actual costs.
    Savings: Reserved Instances can reduce RDS/ElastiCache by 30-60%.
    EOF
}

# ---------------------------------------------------------------------------
# Deployment Commands (informational)
# ---------------------------------------------------------------------------
output "next_steps" {
  description = "Commands to complete the deployment"
  value       = <<-EOF
    Deployment Complete! Next Steps:
    1. Build and push Docker images:
       aws ecr get-login-password | docker login --username AWS --password-stdin ${aws_ecr_repository.backend.registry_id}.dkr.ecr.${var.aws_region}.amazonaws.com
       docker build -t datamonks-backend:${var.backend_image_tag} ./backend
       docker tag datamonks-backend:${var.backend_image_tag} ${aws_ecr_repository.backend.repository_url}:${var.backend_image_tag}
       docker push ${aws_ecr_repository.backend.repository_url}:${var.backend_image_tag}
       docker build -f deployment/Dockerfile.celery -t datamonks-celery:${var.celery_image_tag} .
       docker tag datamonks-celery:${var.celery_image_tag} ${aws_ecr_repository.celery.repository_url}:${var.celery_image_tag}
       docker push ${aws_ecr_repository.celery.repository_url}:${var.celery_image_tag}
       docker build -t datamonks-frontend:${var.frontend_image_tag} ./frontend
       docker tag datamonks-frontend:${var.frontend_image_tag} ${aws_ecr_repository.frontend.repository_url}:${var.frontend_image_tag}
       docker push ${aws_ecr_repository.frontend.repository_url}:${var.frontend_image_tag}
    2. Run database migrations:
       aws ecs run-task --cluster ${aws_ecs_cluster.main.name} --launch-type FARGATE --task-definition datamonks-migrate --network-configuration "awsvpcConfiguration={subnets=[${join(",", aws_subnet.private[*].id)}],securityGroups=[${aws_security_group.ecs.id}]}"
    3. Configure DNS: Point ${var.domain_name} and ${var.api_subdomain} to ${aws_lb.main.dns_name}
    4. Set up SSL certificate in ACM if not already done
    5. Configure webhooks: Set callback URLs to https://${var.api_subdomain}/webhooks/{service}
    EOF
}
