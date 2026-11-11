# DC20 Companion — Tech Stack & Architecture

## Recommended Tech Stack

| Layer | Technology | Rationale |
|-------|-----------|-----------|
| Runtime | **Bun** | Fast, built-in SQLite (`bun:sqlite`), TypeScript-native, single binary to deploy |
| Web Framework | **SvelteKit** | Productive, file-based routing, server-side rendering, form actions without client JS |
| Language | **TypeScript** | Type safety for character data models and API contracts |
| Database | **SQLite** (via Bun) | Zero-config, single file, perfect for self-hosted small-group tool, WAL mode for concurrency |
| Content Storage | **JSON files** (in `content/`) | Git-versioned, no migrations needed when DC20 patches add feats/classes/spells |
| Container | **Incus** (LXC) | You already use Incus for all services (Foundry, Nextcloud, Jellyfin) — no Docker to avoid iptables issues |
| Reverse Proxy | **Caddy on OPNsense** | TLS termination at OPNsense, Cloudflare DNS, `dc20.cchill.org` |
| Auth | **Server-side sessions** (SQLite) + bcrypt | Instant revocation, no JWT complexity, httpOnly cookies |
| API Auth (Foundry) | **Bearer token** | Foundry makes server-side requests; browser cookie won't work |

## Why Incus (Not Docker)

You've explicitly avoided Docker because it modifies iptables and disrupts your existing networking. Incus is the right choice:

- Consistent with your existing Foundry (10.10.10.110), Nextcloud, and Jellyfin containers
- ZFS storage volumes for persistent data (SQLite DB, content JSON)
- Static IP on your `10.10.10.0/24` Incus LAN (adjacent to Foundry at .110)
- No iptables manipulation — Incus uses its own bridge networking
- Systemd service inside the container, matching your Foundry pattern

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────┐
│                    Client (Browser / Foundry)               │
│              (via public internet or local LAN)             │
└─────────────────────────────────────────────────────────────┘
                              │ HTTPS (Caddy on OPNsense)
                              ▼
┌─────────────────────────────────────────────────────────────┐
│                  OPNsense + Caddy                           │
│              (TLS termination, Cloudflare DNS)              │
│              dc20.cchill.org → 10.10.10.111:3000            │
└─────────────────────────────────────────────────────────────┘
                              │ HTTP
                              ▼
┌─────────────────────────────────────────────────────────────┐
│              Incus Container: dc20-companion                │
│              IP: 10.10.10.111 (static, adjacent to Foundry) │
│                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐       │
│  │  SvelteKit   │  │   Bun SQLite │  │ Content JSON │       │
│  │  (SSR + API) │  │   (users,    │  │  (classes,   │       │
│  │              │  │   sessions,  │  │   feats,     │       │
│  │              │  │   characters)│  │   spells)    │       │
│  └──────────────┘  └──────────────┘  └──────────────┘       │
│                                                             │
│  ZFS volume: /opt/dc20-companion/data/companion.db          │
│  Content:    /opt/dc20-companion/content/                   │
└─────────────────────────────────────────────────────────────┘
                              │
                    Same Incis LAN: Foundry (10.10.10.110:30000)
```

## Directory Structure

```
dc20-companion/
├── docs/                         # This documentation
├── src/
│   ├── lib/
│   │   ├── server/
│   │   │   ├── db/
│   │   │   │   ├── index.ts      # DB connection + migrations
│   │   │   │   └── migrations/   # 001_init.sql, 002_*.sql, ...
│   │   │   ├── auth.ts           # Session + password handling
│   │   │   └── content.ts        # JSON content loader
│   │   ├── components/
│   │   │   ├── character/        # Character-specific UI
│   │   │   └── ui/               # Reusable UI primitives
│   │   └── stores/               # Svelte reactive stores
│   ├── routes/
│   │   ├── +layout.svelte        # App shell
│   │   ├── +layout.server.ts     # Auth guard
│   │   ├── +page.svelte          # Dashboard / character list
│   │   ├── (auth)/               # Login, register (no auth required)
│   │   ├── characters/           # Character pages
│   │   └── api/v1/               # REST API for Foundry
│   ├── app.html
│   └── app.d.ts
├── content/                      # DC20 game data (JSON, git-tracked)
│   ├── classes/
│   ├── feats/
│   └── spells/
├── data/                         # Runtime data (gitignored)
│   └── companion.db
├── static/                       # Static assets (favicon, etc.)
├── incus/
│   ├── setup-container.sh        # Incus launch + config commands
│   └── dc20-companion.service    # Systemd unit (inside container)
├── .env.example
├── .gitignore
├── package.json
├── tsconfig.json
└── svelte.config.js
```

## Data Flow

### Character Creation (Web UI)
1. Player submits character creation form (browser → Caddy → Incus container)
2. SvelteKit server action validates input against content JSON
3. Server writes to `characters` table (stable columns + `data` JSON blob)
4. Redirect to character sheet page

### Level-Up
1. Player selects "Level Up" on character sheet
2. Wizard presents valid options for next level (from content JSON)
3. Server validates choices, updates `data` JSON blob, increments level
4. Character sheet reflects new stats

### Foundry API Read
1. Foundry module sends GET to `http://10.10.10.111:3000/api/v1/characters/[id]` with `Authorization: Bearer <token>`
2. Server validates token against `sessions` table
3. Returns character JSON (including the `data` blob)
4. Foundry module maps JSON fields to Foundry actor sheet

## Security Considerations

- **Session cookies:** `httpOnly`, `sameSite=lax`, `secure` (HTTPS via Caddy on OPNsense)
- **Password hashing:** bcrypt with cost factor 12
- **API tokens:** Derived from session cookie value; Foundry users copy it from browser DevTools
- **Input validation:** All form data validated server-side before writing to DB
- **SQL injection:** Parameterized queries only (Bun SQLite supports bound parameters)
- **Network:** Incus container on `10.10.10.0/24` LAN, not exposed directly to WAN
- **TLS:** Terminated at OPNsense Caddy; internal traffic is HTTP

## Deployment (Incus)

- Incus container (Debian 13) with static IP `10.10.10.111`
- ZFS volume `dc20-companion-data` mounted at `/opt/dc20-companion/data`
- Port proxy: host `3000` → container `127.0.0.1:3000`
- Systemd service inside container running `bun run preview`
- Caddy on OPNsense routes `dc20.cchill.org` → `10.10.10.111:3000`
- Publicly accessible via Cloudflare DNS (like vtt.cchill.org, cloud.cchill.org, media.cchill.org)
