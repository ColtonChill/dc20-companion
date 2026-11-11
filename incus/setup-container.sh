#!/bin/bash
# DC20 Companion Incus Container Setup
# Run these commands on your Arch host (the Incus server)

set -e

echo "Creating ZFS volume for persistent data..."
incus storage volume create zfs-incus dc20-companion-data

echo "Launching Debian 13 container..."
incus launch images:debian/13 dc20-companion --storage zfs-incus

echo "Setting static IP (10.10.10.111)..."
incus config device override dc20-companion eth0
incus config device set dc20-companion eth0 ipv4.address 10.10.10.111

echo "Forwarding port 3000..."
incus config device add dc20-companion 3000-proxy proxy \
    listen=tcp:0.0.0.0:3000 \
    connect=tcp:127.0.0.1:3000

echo "Attaching data volume..."
incus config device add dc20-companion dc20-companion-data disk \
    pool=zfs-incus \
    source=dc20-companion-data \
    path=/opt/dc20-companion/data

echo "Setting autostart..."
incus config set dc20-companion boot.autostart=true

echo "Restarting container..."
incus restart dc20-companion

echo ""
echo "Container created at 10.10.10.111:3000"
echo "Next steps:"
echo "  1. Push app files: incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/"
echo "  2. Inside container: install Bun, build, configure .env, set up systemd"
echo "  3. Configure Caddy on OPNsense: dc20.cchill.org -> 10.10.10.111:3000"