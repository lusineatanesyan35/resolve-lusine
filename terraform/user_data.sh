#!/usr/bin/env bash
set -euxo pipefail

# --- Install Docker Engine + Compose plugin (Ubuntu) ---
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y ca-certificates curl git

install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" \
  > /etc/apt/sources.list.d/docker.list

apt-get update -y
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker
usermod -aG docker ubuntu || true

# --- Deploy the app ---
# Replace this with your repository URL (or bake in a CI-based deploy).
APP_DIR=/opt/resolve-lusine
REPO_URL="${REPO_URL:-https://github.com/CHANGE-ME/resolve-lusine.git}"

if [ ! -d "$APP_DIR/.git" ]; then
  git clone "$REPO_URL" "$APP_DIR" || mkdir -p "$APP_DIR"
fi

cd "$APP_DIR"
if [ -f docker-compose.yml ]; then
  docker compose up -d --build
fi
