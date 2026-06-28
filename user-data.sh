#!/bin/bash
# User-data: поднимаем web на :80 без интернета (python3), затем nginx если dnf доступен.
# Public IP нужен для dnf; без него ALB всё равно получит 200 от python3.

set -eu

HOSTNAME=$(hostname)
WEB_ROOT=/var/www/lab-web
mkdir -p "$WEB_ROOT"
echo "hello from ${HOSTNAME} (booting)" > "$WEB_ROOT/index.html"

# Минимальный HTTP-сервер — есть в AL2023, не требует dnf/интернет
cat > /etc/systemd/system/lab-web.service <<'UNIT'
[Unit]
Description=Lab HTTP server for ALB health check
After=network-online.target
WantedBy=multi-user.target

[Service]
Type=simple
WorkingDirectory=/var/www/lab-web
ExecStart=/usr/bin/python3 -m http.server 80
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable --now lab-web

# IMDSv2 — AZ для демонстрации HA
TOKEN=$(curl -sf -X PUT "http://169.254.169.254/latest/api/token" \
  -H "X-aws-ec2-metadata-token-ttl-seconds: 21600" || true)
AZ="unknown"
if [ -n "${TOKEN:-}" ]; then
  AZ=$(curl -sf -H "X-aws-ec2-metadata-token: $TOKEN" \
    http://169.254.169.254/latest/meta-data/placement/availability-zone || echo "unknown")
fi
echo "hello from ${HOSTNAME} in ${AZ}" > "$WEB_ROOT/index.html"

# nginx — если есть public IP и доступ к репозиториям (map_public_ip_on_launch = true)
if dnf install -y nginx; then
  echo "hello from ${HOSTNAME} in ${AZ}" > /usr/share/nginx/html/index.html
  systemctl enable --now nginx
  systemctl stop lab-web || true
  systemctl disable lab-web || true
fi
