#!/bin/bash
# Run this script INSIDE the Incus container (Debian 13)
# This installs Bun, builds the app, and sets up systemd

set -e

echo "=== DC20 Companion Container Setup ==="

# Install dependencies
apt-get update
apt-get install -y curl unzip ca-certificates sqlite3

# Create app user
useradd -m -s /bin/bash dc20 2>/dev/null || true

# Install Bun
if ! command -v bun &> /dev/null; then
    echo "Installing Bun..."
    curl -fsSL https://bun.sh/install | bash -s "bun-v1.4.4"
    echo 'export PATH="$HOME/.bun/bin:$PATH"' >> /home/dc20/.bashrc
    echo 'export PATH="$HOME/.bun/bin:$PATH"' >> /root/.bashrc
fi

export PATH="$HOME/.bun/bin:$PATH"

# Create directories
mkdir -p /opt/dc20-companion/app
mkdir -p /opt/dc20-companion/data

# Copy app files (this would be done via incus file push)
# incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/

echo ""
echo "=== Setup Complete ==="
echo "Next steps inside container:"
echo "  1. cd /opt/dc20-companion/app"
echo "  2. bun install"
echo "  3. cp .env.example .env  # then edit .env"
echo "  4. bun run build"
echo "  5. Copy systemd service: cp incus/dc20-companion.service /etc/systemd/system/"
echo "  6. systemctl enable --now dc20-companion"
echo ""
echo "Then configure Caddy on OPNsense to proxy dc20.cchill.org -> 10.10.10.111:3000"