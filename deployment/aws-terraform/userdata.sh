#!/bin/bash
# ============================================================================
# DataMonks Platform - EC2 User Data Bootstrap Script
# ============================================================================
# This script bootstraps an EC2 instance for running DataMonks containers.
# It is used when deploying on EC2 (instead of Fargate) or for bastion hosts.
#
# USAGE:
#   Set as user data when launching EC2 instances, or run manually:
#   curl -fsSL https://raw.githubusercontent.com/datamonks/platform/main/deployment/aws-terraform/userdata.sh | bash
#
# WHAT IT DOES:
#   1. Updates system packages
#   2. Installs Docker and Docker Compose
#   3. Installs AWS CLI and CloudWatch agent
#   4. Configures log rotation
#   5. Pulls and starts DataMonks containers
#   6. Configures auto-updates
# ============================================================================

set -euo pipefail

# --- Configuration (override via EC2 user data or tags) ---------------------------------
APP_NAME="${APP_NAME:-datamonks}"
ENVIRONMENT="${ENVIRONMENT:-production}"
AWS_REGION="${AWS_REGION:-af-south-1}"
ECR_REGISTRY="${ECR_REGISTRY:-}"  # e.g., 123456789012.dkr.ecr.af-south-1.amazonaws.com
BACKEND_IMAGE_TAG="${BACKEND_IMAGE_TAG:-latest}"
CELERY_IMAGE_TAG="${CELERY_IMAGE_TAG:-latest}"
LOG_LEVEL="${LOG_LEVEL:-INFO}"

# --- Logging ---------------------------------------------------------------------------
exec 1> >(tee -a /var/log/datamonks-bootstrap.log) 2>&1
echo "[$(date -Iseconds)] Starting DataMonks bootstrap..."

# --- System Update ---------------------------------------------------------------------
echo "[$(date -Iseconds)] Updating system packages..."
apt-get update -y
apt-get upgrade -y
apt-get install -y \
    apt-transport-https \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    software-properties-common \
    jq \
    unzip \
    htop \
    iotop \
    ncdu \
    tmux \
    fail2ban \
    awscli \
    amazon-cloudwatch-agent \
    certbot \
    python3-certbot-nginx \
    nginx \
    postgresql-client \
    redis-tools

# --- Docker Installation ---------------------------------------------------------------
echo "[$(date -Iseconds)] Installing Docker..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" > /etc/apt/sources.list.d/docker.list
apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Add ubuntu user to docker group
usermod -aG docker ubuntu || true

# Start Docker
systemctl enable docker
systemctl start docker

# --- AWS CLI Configuration -------------------------------------------------------------
echo "[$(date -Iseconds)] Configuring AWS CLI..."
# The instance should have an IAM role attached. Verify:
aws sts get-caller-identity || echo "WARNING: No IAM role attached!"

# --- CloudWatch Agent ------------------------------------------------------------------
echo "[$(date -Iseconds)] Configuring CloudWatch Agent..."
cat > /opt/aws/amazon-cloudwatch-agent/etc/amazon-cloudwatch-agent.json << 'CWEOF'
{
  "metrics": {
    "namespace": "DataMonks/EC2",
    "metrics_collected": {
      "cpu": {
        "measurement": ["cpu_usage_idle", "cpu_usage_iowait", "cpu_usage_user", "cpu_usage_system"],
        "metrics_collection_interval": 60
      },
      "disk": {
        "measurement": ["used_percent"],
        "metrics_collection_interval": 60,
        "resources": ["*"]
      },
      "diskio": {
        "measurement": ["io_time", "write_bytes", "read_bytes", "writes", "reads"],
        "metrics_collection_interval": 60,
        "resources": ["nvme0n1"]
      },
      "mem": {
        "measurement": ["mem_used_percent", "mem_available_percent"],
        "metrics_collection_interval": 60
      },
      "swap": {
        "measurement": ["swap_used_percent"],
        "metrics_collection_interval": 60
      },
      "netstat": {
        "measurement": ["tcp_established", "tcp_time_wait"],
        "metrics_collection_interval": 60
      }
    }
  },
  "logs": {
    "logs_collected": {
      "files": {
        "collect_list": [
          {
            "file_path": "/var/log/datamonks-bootstrap.log",
            "log_group_name": "/datamonks/ec2/bootstrap",
            "log_stream_name": "{instance_id}"
          },
          {
            "file_path": "/var/log/datamonks/*.log",
            "log_group_name": "/datamonks/ec2/application",
            "log_stream_name": "{instance_id}"
          },
          {
            "file_path": "/var/log/nginx/*.log",
            "log_group_name": "/datamonks/ec2/nginx",
            "log_stream_name": "{instance_id}"
          },
          {
            "file_path": "/var/log/docker.log",
            "log_group_name": "/datamonks/ec2/docker",
            "log_stream_name": "{instance_id}"
          }
        ]
      }
    }
  }
}
CWEOF

systemctl enable amazon-cloudwatch-agent
systemctl start amazon-cloudwatch-agent

# --- Log Rotation ----------------------------------------------------------------------
echo "[$(date -Iseconds)] Configuring log rotation..."
cat > /etc/logrotate.d/datamonks << 'LREOF'
/var/log/datamonks/*.log {
    daily
    rotate 14
    compress
    delaycompress
    missingok
    notifempty
    create 0644 ubuntu ubuntu
    postrotate
        /usr/bin/docker kill --signal="USR1" datamonks-backend 2>/dev/null || true
        /usr/bin/docker kill --signal="USR1" datamonks-celery 2>/dev/null || true
    endscript
}
LREOF

mkdir -p /var/log/datamonks

# --- Fail2Ban Configuration ------------------------------------------------------------
echo "[$(date -Iseconds)] Configuring fail2ban..."
cat > /etc/fail2ban/jail.local << 'F2BEOF'
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5
backend = systemd

[sshd]
enabled = true
port = ssh
filter = sshd
logpath = /var/log/auth.log

[nginx-http-auth]
enabled = true
filter = nginx-http-auth
port = http,https
logpath = /var/log/nginx/error.log

[nginx-limit-req]
enabled = true
filter = nginx-limit-req
port = http,https
logpath = /var/log/nginx/error.log
F2BEOF

systemctl enable fail2ban
systemctl restart fail2ban

# --- Kernel Tuning ----------------------------------------------------------------------
echo "[$(date -Iseconds)] Applying kernel tuning..."
cat >> /etc/sysctl.conf << 'SYSEOF'
# DataMonks Performance Tuning
net.core.somaxconn = 65535
net.ipv4.tcp_max_syn_backlog = 65535
net.ipv4.ip_local_port_range = 1024 65535
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 15
net.core.netdev_max_backlog = 65535
vm.swappiness = 10
vm.dirty_ratio = 15
vm.dirty_background_ratio = 5
fs.file-max = 2097152
fs.nr_open = 2097152
SYSEOF

sysctl -p

# Increase file descriptor limits
cat >> /etc/security/limits.conf << 'LIMEOF'
*    soft    nofile    1048576
*    hard    nofile    1048576
root soft    nofile    1048576
root hard    nofile    1048576
LIMEOF

# --- Docker Daemon Configuration -------------------------------------------------------
echo "[$(date -Iseconds)] Configuring Docker daemon..."
mkdir -p /etc/docker
cat > /etc/docker/daemon.json << 'DOCKEREOF'
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "100m",
    "max-file": "3",
    "labels": "app,environment",
    "env": "OS_VERSION"
  },
  "storage-driver": "overlay2",
  "live-restore": true,
  "max-concurrent-downloads": 10,
  "max-concurrent-uploads": 10,
  "default-ulimits": {
    "nofile": {
      "Name": "nofile",
      "Hard": 1048576,
      "Soft": 1048576
    }
  }
}
DOCKEREOF

systemctl restart docker

# --- Create Application Directory ------------------------------------------------------
echo "[$(date -Iseconds)] Setting up application directory..."
mkdir -p /opt/datamonks/{config,scripts,ssl}
chown -R ubuntu:ubuntu /opt/datamonks

# --- Pull and Start Containers (if ECR registry is configured) -------------------------
if [[ -n "$ECR_REGISTRY" ]]; then
    echo "[$(date -Iseconds)] Authenticating with ECR and pulling images..."
    aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
    
    docker pull "${ECR_REGISTRY}/datamonks-backend:${BACKEND_IMAGE_TAG}"
    docker pull "${ECR_REGISTRY}/datamonks-celery:${CELERY_IMAGE_TAG}"
    
    echo "[$(date -Iseconds)] Starting containers..."
    # Create docker-compose override
    cat > /opt/datamonks/docker-compose.ec2.yml << DOCKEREOF
version: '3.8'
services:
  backend:
    image: ${ECR_REGISTRY}/datamonks-backend:${BACKEND_IMAGE_TAG}
    container_name: datamonks-backend
    restart: unless-stopped
    ports:
      - "8000:8000"
    environment:
      - APP_ENV=${ENVIRONMENT}
      - LOG_LEVEL=${LOG_LEVEL}
    volumes:
      - /opt/datamonks/logs:/app/logs
    logging:
      driver: json-file
      options:
        max-size: "100m"
        max-file: "3"
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8000/api/v1/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  celery:
    image: ${ECR_REGISTRY}/datamonks-celery:${CELERY_IMAGE_TAG}
    container_name: datamonks-celery
    restart: unless-stopped
    environment:
      - APP_ENV=${ENVIRONMENT}
      - LOG_LEVEL=${LOG_LEVEL}
    volumes:
      - /opt/datamonks/logs:/app/logs
    logging:
      driver: json-file
      options:
        max-size: "100m"
        max-file: "3"
    healthcheck:
      test: ["CMD", "celery", "-A", "app.celery_app", "inspect", "ping"]
      interval: 60s
      timeout: 10s
      retries: 3
      start_period: 30s
DOCKEREOF
    
    cd /opt/datamonks && docker compose -f docker-compose.ec2.yml up -d
    echo "[$(date -Iseconds)] Containers started successfully!"
else
    echo "[$(date -Iseconds)] No ECR_REGISTRY set. Skipping container deployment."
    echo "Set ECR_REGISTRY and re-run, or manually deploy containers."
fi

# --- Nginx Reverse Proxy (if SSL certificate is available) ----------------------------
if [[ -d "/etc/letsencrypt/live" ]]; then
    echo "[$(date -Iseconds)] Configuring Nginx..."
    cat > /etc/nginx/sites-available/datamonks << 'NGINXEOF'
upstream backend {
    server 127.0.0.1:8000;
    keepalive 32;
}

server {
    listen 80;
    server_name _;
    return 301 https://$host$request_uri;
}

server {
    listen 443 ssl http2;
    server_name _;

    ssl_certificate /etc/letsencrypt/live/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_prefer_server_ciphers on;

    location / {
        proxy_pass http://backend;
        proxy_http_version 1.1;
        proxy_set_header Connection "";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_buffering on;
        proxy_buffer_size 4k;
        proxy_buffers 8 4k;
        proxy_read_timeout 60s;
        proxy_connect_timeout 60s;
        proxy_send_timeout 60s;
    }

    location /ws/ {
        proxy_pass http://backend;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_read_timeout 86400;
    }
}
NGINXEOF
    ln -sf /etc/nginx/sites-available/datamonks /etc/nginx/sites-enabled/default
    nginx -t && systemctl restart nginx
fi

# --- Auto-Update Script ----------------------------------------------------------------
echo "[$(date -Iseconds)] Setting up auto-update..."
cat > /opt/datamonks/scripts/update.sh << 'UPDATEEOF'
#!/bin/bash
set -e
source /opt/datamonks/.env 2>/dev/null || true

if [[ -z "$ECR_REGISTRY" ]]; then
    echo "ECR_REGISTRY not set. Skipping update."
    exit 0
fi

echo "[$(date -Iseconds)] Checking for image updates..."
aws ecr get-login-password --region "${AWS_REGION:-af-south-1}" | docker login --username AWS --password-stdin "$ECR_REGISTRY"

cd /opt/datamonks
docker compose -f docker-compose.ec2.yml pull
docker compose -f docker-compose.ec2.yml up -d --remove-orphans
docker image prune -f

echo "[$(date -Iseconds)] Update complete!"
UPDATEEOF
chmod +x /opt/datamonks/scripts/update.sh

# --- Setup Complete --------------------------------------------------------------------
echo "[$(date -Iseconds)] Bootstrap complete!"
echo ""
echo "=== DataMonks EC2 Bootstrap Summary ==="
echo "Instance ID: $(curl -s http://169.254.169.254/latest/meta-data/instance-id)"
echo "Private IP:  $(curl -s http://169.254.169.254/latest/meta-data/local-ipv4)"
echo "Public IP:   $(curl -s http://169.254.169.254/latest/meta-data/public-ipv4)"
echo "Region:      ${AWS_REGION}"
echo ""
echo "Services Status:"
systemctl is-active docker && echo "  - Docker: running" || echo "  - Docker: NOT running"
systemctl is-active nginx 2>/dev/null && echo "  - Nginx: running" || echo "  - Nginx: not configured"
systemctl is-active fail2ban && echo "  - Fail2Ban: running" || echo "  - Fail2Ban: NOT running"
systemctl is-active amazon-cloudwatch-agent && echo "  - CloudWatch: running" || echo "  - CloudWatch: NOT running"
echo ""
echo "To update containers: /opt/datamonks/scripts/update.sh"
echo "Logs: tail -f /var/log/datamonks-bootstrap.log"
echo "======================================"
