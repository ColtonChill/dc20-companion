# DC20 Companion

A web-based character management application for the DC20 TTRPG system, designed to replace DnD Beyond's character creator and management tools for Foundry VTT users.

## Overview

This project provides:
- **Character creation wizard** - Step-by-step character building with class selection, ability scores, feats, and naming
- **Character sheet viewer** - View and manage character details, combat stats, feats, spells, and equipment
- **Level up and respec** - Handle character progression and ability score resets
- **Foundry VTT API bridge** - Sync characters to and from your Foundry VTT instance
- **DC20 content management** - JSON-based content files for classes, feats, and spells (easily extendable)

## Tech Stack

- **Frontend**: SvelteKit 5 (Svelte 5 runes)
- **Runtime**: Bun
- **Database**: SQLite (via `bun:sqlite`)
- **Auth**: Session-based with bcrypt password hashing
- **Deployment**: Incus container (Debian 13), Caddy reverse proxy on OPNsense

## Infrastructure

| Component | Details |
|-----------|---------|
| Container | Incus (Debian 13) at 10.10.10.111 |
| App Port | 3000 (internal) |
| Public URL | https://dc20.cchill.org |
| Reverse Proxy | Caddy on OPNsense |
| DNS | Cloudflare (dc20.cchill.org) |
| Foundry VTT | 10.10.10.110:30000 |

## Project Structure

```
dc20-companion/
├── docs/                    # Design documents
├── old-plan-docs/           # Previous planning notes
├── src/
│   ├── lib/
│   │   ├── server/
│   │   │   ├── db/          # SQLite database layer + migrations
│   │   │   ├── auth.ts      # Authentication (sessions, password hashing)
│   │   │   ├── content.ts   # DC20 content loader (JSON files)
│   │   │   └── foundry.ts   # Foundry VTT API bridge
│   │   ├── components/      # Svelte components
│   │   │   ├── character/   # Character-related components
│   │   │   ├── creation/    # Character creation wizard
│   │   │   ├── levelup/     # Level up components
│   │   │   ├── respec/      # Respec components
│   │   │   └── ui/          # Reusable UI components
│   │   └── stores/          # Svelte stores
│   ├── routes/
│   │   ├── +layout.svelte   # Root layout with nav
│   │   ├── +page.svelte     # Dashboard
│   │   ├── (auth)/          # Auth routes (login, register)
│   │   ├── characters/      # Character routes
│   │   └── api/v1/          # REST API endpoints
│   ├── app.html
│   └── app.d.ts
├── content/
│   ├── classes/             # DC20 class definitions (JSON)
│   ├── feats/               # Feat definitions (JSON)
│   └── spells/              # Spell definitions (JSON)
├── data/                    # SQLite database (runtime)
├── incus/                   # Incus deployment scripts & configs
├── static/                  # Static assets
├── svelte.config.js
├── tsconfig.json
└── package.json
```

## Getting Started

### Development

```bash
# Install dependencies
bun install

# Run development server
bun run dev

# Build for production
bun run build

# Preview production build
bun run preview
```

### Production Deployment (Incus Container)

1. Create the Incus container:
   ```bash
   incus launch images:debian/13 dc20-companion
   incus config device set dc20-companion eth0 ipv4.address 10.10.10.111
   incus config device add dc20-companion 3000-proxy proxy listen=tcp:0.0.0.0:3000 connect=tcp:127.0.0.1:3000
   ```

2. Push app files to container:
   ```bash
   incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
   ```

3. Inside the container, run setup:
   ```bash
   bash incus/container-setup.sh
   cd /opt/dc20-companion/app
   bun install
   cp .env.example .env
   # Edit .env with your settings
   bun run build
   ```

4. Set up systemd service and Caddy reverse proxy.

## API Endpoints

### Authentication
- `POST /api/v1/auth/logout` - Logout

### Characters
- `GET /api/v1/characters` - List characters (filtered by owner, or all for DM)
- `POST /api/v1/characters` - Create a character
- `GET /api/v1/characters/:id` - Get a character
- `PATCH /api/v1/characters/:id` - Update a character
- `DELETE /api/v1/characters/:id` - Delete a character

### Content
- `GET /api/v1/content` - List all content IDs
- `GET /api/v1/content/classes/:id` - Get class details
- `GET /api/v1/content/feats/:id` - Get feat details
- `GET /api/v1/content/spells/:id` - Get spell details

## Content Model

DC20 content is stored as JSON files in the `content/` directory:

- `content/classes/*.json` - Class definitions (name, hit die, primary ability, level progression)
- `content/feats/*.json` - Feat definitions (name, description, prerequisites, effects)
- `content/spells/*.json` - Spell definitions (name, level, school, casting time, range, components, duration, damage)

New content can be added by dropping new JSON files into these directories. The content loader reads all JSON files on startup (or on each request in dev mode).

## Auth

- Session-based authentication using HTTP-only cookies
- Passwords hashed with bcrypt (cost 12)
- Sessions expire after 30 days
- DM flag on users allows managing all characters

## License

MIT
