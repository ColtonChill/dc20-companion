# DC20 Companion — Build From Scratch

Personal notes for setting up the DC20 Companion web app from scratch.
Companion to the scaffolded project; read this alongside the generated files to understand *why* each piece exists.

---

## 1. Incus deployment

### One-time container setup (on Arch host)

```bash
# Create a ZFS volume for persistent data (survives container rebuilds)
incus storage volume create zfs-incus dc20-companion-data

# Launch container
incus launch images:debian/13 dc20-companion --storage zfs-incus

# Static IP on your LAN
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

### Inside the container

```bash
incus exec dc20-companion -- bash

# Install Bun
curl -fsSL https://bun.sh/install | bash
export PATH="$HOME/.bun/bin:$PATH"

# Create service user
useradd -r -s /bin/false dc20

# Create app directory
mkdir -p /opt/dc20-companion/app

# (Copy app files here — see below)

# Install, build
cd /opt/dc20-companion/app
bun install --frozen-lockfile
bun run build

# Set up .env
cp .env.example .env
nano .env   # fill in DATABASE_PATH and SESSION_SECRET
```
## Prerequisites (on your Arch host)

Install Bun — the JavaScript runtime and package manager we're using instead of Node/npm:

```bash
apt install unzip
curl -fsSL https://bun.sh/install | bash
# Then reload your shell, or:
source ~/.bashrc
bun --version   # should print 1.4.4
```

---

## 2. Scaffold the SvelteKit project

Bun has a built-in project scaffolder. Run it and pick the options below:

```bash
bunx sv create dc20-companion
```

Interactive prompts — choose:
- **Which Svelte app template?** → minimal 
- **Add type checking with TypeScript?** → Yes, using TypeScript syntax
- **Select additional options** → (none required, skip with Enter)
- **Detected package manager** → (bun)

Then enter the project and install dependencies:

```bash
cd dc20-companion
bun run dev --open
# bun install
```

At this point `bun run dev` gives you a blank SvelteKit app at http://localhost:5173.

### Switch to the Node adapter

SvelteKit ships with an "auto" adapter that tries to detect your deployment target.
For a self-hosted Linux container we want the explicit Node adapter — it produces
a plain `build/index.js` that Bun runs directly.

```bash
bun add @sveltejs/adapter-node
```

Edit `svelte.config.js` — replace the auto import:

```diff
-import adapter from '@sveltejs/adapter-auto';
+import adapter from '@sveltejs/adapter-node';
```

---

## 2. Install dependencies

Everything the app needs:

```bash
# Runtime dependencies
bun add bcryptjs uuid

# TypeScript types for the above (dev only — not included in build)
bun add -d @types/bcryptjs @types/uuid
```

**bcryptjs** — password hashing. Pure JS implementation, no native bindings needed.
**uuid** — generates UUID v4 strings for primary keys.

Bun's SQLite is built in — no install needed. You'll import it as `bun:sqlite`.

---

## 3. Create the directory structure

SvelteKit has conventions for where things live. Create the missing directories:

```bash
# Server-only library code (never sent to browser)
mkdir -p src/lib/server/db/migrations

# Svelte UI components (reusable pieces)
mkdir -p src/lib/components/character
mkdir -p src/lib/components/ui

# Svelte reactive stores
mkdir -p src/lib/stores

# Route group for pages that don't need auth
# Parentheses in the name tell SvelteKit this is a group, not a URL segment
# /login stays at /login, not /(auth)/login
mkdir -p "src/routes/(auth)/login"

# Character routes
mkdir -p src/routes/characters/new
mkdir -p "src/routes/characters/[id]"   # [id] = dynamic segment, like :id in Express

# REST API routes — versioned from day one
mkdir -p src/routes/api/v1/characters
mkdir -p "src/routes/api/v1/characters/[id]"
mkdir -p src/routes/api/v1/content

# DC20 game content — JSON files, tracked in git, never in the DB
mkdir -p content/classes content/feats content/spells

# Runtime data — gitignored, lives on the Incus persistent volume in production
mkdir -p data

# Deployment scripts
mkdir -p deploy
```

### SvelteKit file naming conventions

| Filename | What it does |
|---|---|
| `+page.svelte` | The UI for a route |
| `+page.server.ts` | Server-side data loading and form actions for that route |
| `+layout.svelte` | Wrapping UI shared across child routes (nav bar, etc.) |
| `+layout.server.ts` | Server-side logic for the layout (auth guard lives here) |
| `+server.ts` | A pure API endpoint (no UI) — GET, POST, PATCH handlers |

The `+` prefix is SvelteKit's way of distinguishing framework files from your own components.

---

## 4. Environment and config files

### `.env`

Create this file — it is gitignored and holds secrets:

```bash
# .env
DATABASE_PATH=./data/companion.db
SESSION_SECRET=   # fill with: openssl rand -hex 32
PORT=3000
NODE_ENV=development
```

Also create `.env.example` with the same keys but no values — this one IS committed to git
so teammates know what to fill in.

### `.gitignore`

```
.env
node_modules/
build/
.svelte-kit/

# SQLite runtime files — never in git
data/*.db
data/*.db-shm
data/*.db-wal
```

The `.svelte-kit/` directory is auto-generated by the build tools, similar to a CMake build directory.

---

## 5. TypeScript app type declarations

SvelteKit uses a global namespace for types that flow through the request lifecycle.
Create `src/app.d.ts`:

```typescript
import type { User } from '$lib/server/auth.js';

declare global {
  namespace App {
    interface Locals {
      // Injected by hooks.server.ts on every request
      user: User | null;
    }
    interface PageData {
      user?: User | null;
    }
  }
}

export {};
```

`$lib` is a path alias SvelteKit sets up automatically — it resolves to `src/lib/`.
You'll use it everywhere instead of relative `../../` paths.

---

## 6. The database layer

### `src/lib/server/db/index.ts`

This file does two things:
1. Opens (or creates) the SQLite database file
2. Exports a `runMigrations()` function that applies any pending `.sql` files

Key things to know about Bun's SQLite:
- It's synchronous — no `await` needed for queries
- WAL (Write-Ahead Log) mode improves concurrent read performance
- `PRAGMA foreign_keys = ON` must be set per-connection — SQLite doesn't enforce them by default

```typescript
import { Database } from 'bun:sqlite';
import { env } from '$env/dynamic/private';

const dbPath = env.DATABASE_PATH ?? './data/companion.db';

export const db = new Database(dbPath, { create: true });
db.run('PRAGMA journal_mode = WAL');
db.run('PRAGMA foreign_keys = ON');
```

The migration runner reads `.sql` files from `src/lib/server/db/migrations/` in
alphabetical order and tracks which have been applied in a `migrations` table.
Naming convention: `001_init.sql`, `002_add_downtime.sql`, etc.

### `src/lib/server/db/migrations/001_init.sql`

Write raw SQL. Three tables to start:

- **users** — `id` (UUID), `username`, `password` (bcrypt hash), `is_dm` flag
- **sessions** — `token`, `user_id`, `expires_at` — server-side sessions, not JWTs
- **characters** — stable columns for queryable fields, plus a `data TEXT` column for
  everything DC20-specific that changes between patches

The `data` column holds a JSON string. In TypeScript you `JSON.parse()` it on read
and `JSON.stringify()` on write. This is the escape hatch that means you don't need
a migration every time DC20 adds a feat or changes a class feature.

---

## 7. Auth

### `src/lib/server/auth.ts`

Handles: password hashing, session creation/lookup/deletion, cookie helpers.

**Why server-side sessions instead of JWTs?**

JWTs are stateless — once issued they're valid until expiry. You can't revoke them
without extra infrastructure. For a private gaming tool with a handful of users,
a sessions table in SQLite lets you invalidate any session instantly (e.g. if a
player leaves your group).

**bcrypt cost factor:** set to 12. This means hashing one password takes ~250ms
on modern hardware. That's intentional — it makes brute-force attacks expensive.

**Cookie flags:**
- `httpOnly: true` — JavaScript in the browser cannot read this cookie (XSS protection)
- `sameSite: 'lax'` — cookie is not sent on cross-origin POST requests (CSRF protection)
- `secure: false` for now — set to `true` if you add TLS termination (Caddy, nginx)

---

## 8. Hooks — the server entry point

`src/hooks.server.ts` is SvelteKit's equivalent of server startup code + global middleware.
It exports a `handle` function that wraps every incoming request.

```typescript
import { runMigrations } from '$lib/server/db/index.js';
import { getSessionFromCookie } from '$lib/server/auth.js';

// Top-level await — runs once when the server starts
await runMigrations();

export const handle = async ({ event, resolve }) => {
  // Attach user to every request — route handlers read event.locals.user
  event.locals.user = getSessionFromCookie(event);
  return resolve(event);
};
```

The top-level `await` is valid here because SvelteKit handles the module lifecycle.
This is where migrations run on every boot — idempotent because the runner tracks
what's already been applied.

---

## 9. Routing and auth guard

### `src/routes/+layout.server.ts`

The root layout server file runs for every route in the app. This is where the
auth guard lives:

```typescript
import { redirect } from '@sveltejs/kit';

export const load = async ({ url, locals }) => {
  const isAuthRoute = url.pathname.startsWith('/login');
  if (!locals.user && !isAuthRoute) {
    redirect(303, `/login?redirect=${url.pathname}`);
  }
  return { user: locals.user };
};
```

SvelteKit `load` functions return data that flows into the page via `$page.data`.
Returning `{ user }` here makes `data.user` available in every layout and page
without re-fetching.

### The `(auth)` route group

The directory name `(auth)` with parentheses is a SvelteKit route group — it
organises files without affecting the URL. The login page lives at
`src/routes/(auth)/login/+page.svelte` but is served at `/login`, not `/(auth)/login`.

This lets you apply a different layout to auth routes in the future (e.g. no nav bar)
without duplicating the URL structure.

---

## 10. Form actions (how login/register work)

SvelteKit's `+page.server.ts` files can export `actions` — named handlers for
HTML form POSTs. No JavaScript required on the client; this works with plain HTML forms.

```typescript
export const actions = {
  login: async (event) => {
    const data = await event.request.formData();
    const username = data.get('username');
    // ... validate, check DB, set cookie
    redirect(303, '/characters');
  },
  register: async (event) => { /* ... */ }
};
```

In the Svelte template, `<form method="POST" action="?/login">` targets the `login` action.
The `?/` prefix is SvelteKit's syntax for named actions on the current page.

If validation fails, return `fail(400, { error: 'message' })` — the form re-renders
with `form.error` available in the template.

---

## 11. Content loader

### `src/lib/server/content.ts`

DC20 game data (classes, feats, spells) lives as JSON files in `content/`.
The loader reads these at runtime and caches them in memory.

Why JSON files instead of the database?
- Content is reference data that changes with game patches, not user data
- Editing a JSON file and restarting is much simpler than a DB migration
- Files are versioned in git — you can see exactly what changed between DC20 patches
- In dev mode (`dev === true`), the cache is bypassed so edits hot-reload

Each JSON file must have an `id` field that matches the filename (convention, not enforced).

---

## 12. REST API for Foundry

API routes live at `src/routes/api/v1/` and are pure `+server.ts` files (no Svelte UI).

```typescript
// src/routes/api/v1/characters/+server.ts
import { json } from '@sveltejs/kit';

export const GET = async (event) => {
  // ...
  return json(data);
};
```

**Auth for API routes:** browser requests use the session cookie automatically.
Foundry needs Bearer token auth since it makes requests outside the browser:

```typescript
// Check cookie first (browser), then Authorization header (Foundry)
const token = event.request.headers.get('authorization')?.slice(7); // strip "Bearer "
const user = getSessionUser(token);
```

To get a session token for Foundry: log in to the companion app, open DevTools,
go to Application → Cookies, copy the `dc20_session` value. Paste it into your
Foundry module's settings as the API token.

---


### Copying files into the container

```bash
# From your Arch host, push the project directory:
incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
```

Or for updates, just push the changed files.

### Systemd service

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

---

## 14. Development workflow

```bash
# Day-to-day dev (auto-reloads on save)
bun run dev

# Type check (like running the compiler without building)
bun run check

# Production build
bun run build

# Run the production build locally (to test before deploying)
bun run preview
```

### Adding a DC20 content patch

1. Edit or add files in `content/classes/`, `content/feats/`, `content/spells/`
2. In dev: the server auto-reloads content on next request
3. In production: `incus exec dc20-companion -- systemctl restart dc20-companion`
4. Commit the JSON changes to git

### Adding a DB migration

1. Create `src/lib/server/db/migrations/002_your_description.sql`
2. Write the SQL (CREATE TABLE, ALTER TABLE, etc.)
3. Restart the dev server — migrations run automatically on boot
4. In production: restart the container service

---

## What to build next

- `src/routes/characters/new/+page.svelte` — character creation wizard
  - Step 1: pick class (load from content JSON)
  - Step 2: set ability scores
  - Step 3: pick starting feats
  - Writes a new row to `characters` table on submit
- `src/routes/characters/[id]/+page.svelte` — character sheet view and edit
- More content JSON as DC20 content is published
