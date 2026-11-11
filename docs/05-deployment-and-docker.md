# DC20 Companion — Deployment (Incus)

## Deployment Architecture

You already use Incus for all your services (Foundry at 10.10.10.110, Nextcloud, Jellyfin). The DC20 Companion runs as another Incus container on the same host, with its own ZFS volume for persistent data.

```
Host (Arch Linux)
├── Incus (zfs-incus pool)
│   ├── foundry (10.10.10.110:30000) — existing
│   ├── nextcloud — existing
│   ├── jellyfin — existing
│   └── dc20-companion (10.10.10.111:3000) — new
│       ├── App: Bun + SvelteKit
│       ├── ZFS Volume: /opt/dc20-companion/data (SQLite DB)
│       └── Content: /opt/dc20-companion/content (DC20 JSON)
└── OPNsense + Caddy
    └── Routes dc20.cchill.org → 10.10.10.111:3000 (TLS terminated at OPNsense)
```

## Incus Container Setup

Run these commands on your Arch host (the Incus server):

```bash
# Create a ZFS volume for persistent data (survives container rebuilds)
incus storage volume create zfs-incus dc20-companion-data

# Launch container (Debian 13, matching your Foundry setup)
incus launch images:debian/13 dc20-companion --storage zfs-incus

# Static IP on your Incus LAN (adjacent to Foundry at .110)
incus config device override dc20-companion eth0
incus config device set dc20-companion eth0 ipv4.address 10.10.10.111

# Forward port 3000 into the container
incus config device add dc20-companion 3000-proxy proxy \
    listen=tcp:0.0.0.0:3000 \
    connect=tcp:127.0.0.1:3000

# Attach the data volume at a stable path inside the container
incus config device add dc20-companion dc20-companion-data disk \
    pool=zfs-incus \
    source=dc20-companion-data \
    path=/opt/dc20-companion/data

# Autostart on host boot
incus config set dc20-companion boot.autostart=true
incus restart dc20-companion
```

## Inside the Container

```bash
incus exec dc20-companion -- bash

# Install Bun
curl -fsSL https://bun.sh/install | bash
export PATH="$HOME/.bun/bin:$PATH"

# Create service user
useradd -r -s /bin/false dc20

# Create app directory
mkdir -p /opt/dc20-companion/app

# Copy app files (from your host, see below)
# ...

# Install, build
cd /opt/dc20-companion/app
bun install --frozen-lockfile
bun run build

# Set up .env
cp .env.example .env
nano .env   # fill in DATABASE_PATH and SESSION_SECRET
```

## Copying Files into the Container

From your Arch host, push the project directory:

```bash
incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
```

Or for updates, just push the changed files.

## Systemd Service (inside container)

Create `/etc/systemd/system/dc20-companion.service` inside the container:

```ini
[Unit]
Description=DC20 Companion
After=network.target

[Service]
User=dc20
WorkingDirectory=/opt/dc20-companion/app
ExecStart=/root/.bun/bin/bun /opt/dc20-companion/app/build/index.js
Restart=on-failure
RestartSec=5
EnvironmentFile=/opt/dc20-companion/app/.env

[Install]
WantedBy=multi-user.target
```

```bash
systemctl daemon-reload
systemctl enable dc20-companion
systemctl start dc20-companion
systemctl status dc20-companion
```

## .env.example

```env
DATABASE_PATH=/opt/dc20-companion/data/companion.db
SESSION_SECRET=changeme-64-hex-chars
PORT=3000
NODE_ENV=production
```

Generate the secret:
```bash
openssl rand -hex 32
```

## Caddy on OPNsense

Following your existing OPNsense Caddy setup pattern:

1. **Services → Caddy → Reverse Proxy**
   - Add handler for `dc20.cchill.org`
   - Domain: `dc20.cchill.org`
   - Directive: `reverse_proxy`
   - Protocol: `http://`
   - Upstream Domain: `10.10.10.111`
   - Upstream Port: `3000`
   - Description: "DC20 Companion"

2. **DNS:** Cloudflare handles `dc20.cchill.org` → your OPNsense WAN IP
3. **TLS:** Caddy handles ACME via Cloudflare DNS-01 challenge (Full/Strict SSL)
4. **Public access:** Accessible like your other services (vtt.cchill.org, cloud.cchill.org, media.cchill.org) — no VPN required

## Deployment Steps

1. **On your Arch host:**
   ```bash
   # Create the Incus container (see commands above)
   incus launch images:debian/13 dc20-companion --storage zfs-incus
   # ... configure static IP, port proxy, volume, autostart
   
   # Push app files
   incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
   
   # Inside container, install and build
   incus exec dc20-companion -- bash
   cd /opt/dc20-companion/app
   bun install --frozen-lockfile
   bun run build
   ```

2. **Configure .env and systemd service** (see above)

3. **Configure Caddy on OPNsense** for `dc20.cchill.org` → `10.10.10.111:3000`

4. **Register your first user** — this user should be yourself (the DM)

5. **To update the app:**
   ```bash
   # Push updated files
   incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
   
   # Rebuild and restart
   incus exec dc20-companion -- bash -c "cd /opt/dc20-companion/app && bun install --frozen-lockfile && bun run build && systemctl restart dc20-companion"
   ```

6. **To update DC20 content:**
   - Edit JSON files in `content/` on your host
   - Push to container: `incus file push -r ./content/ dc20-companion/opt/dc20-companion/app/content/`
   - Restart: `incus exec dc20-companion -- systemctl restart dc20-companion`

## Backup

The SQLite database is a single file on the ZFS volume. Back it up:

```bash
# From host, copy from container
incus file pull dc20-companion/opt/dc20-companion/data/companion.db ./backups/companion-$(date +%F).db
```

Or use ZFS snapshots:
```bash
zfs snapshot tank/incus@dc20-companion-backup-$(date +%F)
```

## Health Check

Add to the systemd service or use a simple curl check:
```bash
curl -f http://10.10.10.111:3000/api/v1/content || systemctl restart dc20-companion
```