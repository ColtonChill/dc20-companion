# DC20 Companion — Environment Recipe

A reproducible, step-by-step guide to scaffolding, building, and deploying the
DC20 Companion web app. This document records both the steps taken during the
initial implementation and the issues encountered, so you can execute it
yourself and note any deviations for your environment.

---

## 0. Environment Context

This guide assumes you are deploying to the same infrastructure described in
your design docs:

| Component | Detail |
|-----------|--------|
| Host OS | Arch Linux (your machine) |
| Container manager | Incus (LXC) — no Docker |
| Container OS | Debian 13 |
| Container static IP | `10.10.10.111` |
| App port (internal) | `3000` |
| Public URL | `https://dc20.cchill.org` |
| Reverse proxy | Caddy on OPNsense (TLS termination) |
| DNS | Cloudflare |
| Foundry VTT | `10.10.10.110:30000` (same Incus LAN) |

> **Note on Node.js version:** During the initial scaffold in this sandbox, the
> host only had Node.js v18.19.1 available. Vite 8 (which SvelteKit 3.2.x
> pulls in by default) requires `node:util.styleText`, which does not exist in
> Node 18. The workaround was to pin `vite@5.4.11`. On your Arch host you
> should have a modern Node.js (v20+), so you can use the latest Vite and
> SvelteKit without pinning. If you hit the same `styleText` error, pin Vite to
> `^5.4.0` as described in the Troubleshooting section.

---

## 0. Prerequisites on Host

### 0.1 Install incus
```bash
incus launch images:debian/13 dc20-companion #--storage zfs-incus
incus config set dc20-companion security.privileged=true
```

### 0.2 Set up networking
```bash
incus config device set dc20-companion eth0 ipv4.address 10.10.10.111
incus config device add dc20-companion 3000-proxy proxy \
  listen=tcp:0.0.0.0:3000 \
  connect=tcp:127.0.0.1:3000
```

### 0.3 Share dc20 source code
```bash
incus config device add dc20-companion dc20_src disk \
  path=/root/dc20-companion \
  source=/home/<user>/work/dc20-companion
```

---

## 1. Prep Container 
### 1.1 Install OS utilities
```bash
apt install git openssh-server unzip
```

### 1.2 Install Bun

Bun is the JavaScript runtime and package manager for this project. It includes
a built-in SQLite driver (`bun:sqlite`), which is why we use it instead of
Node + a separate SQLite library.

```bash
curl -fsSL https://bun.sh/install | bash
source ~/.bashrc
bun --version   # should print 1.4.x
```

---

## 2. Scaffold the SvelteKit Project

Create the project directory and initialize a Bun project:

```bash
cd /root/dc20-companion   # or wherever you want the project
bun init -y
```

This creates `package.json`, `index.ts`, `tsconfig.json`, and `bun.lockb`.

### 2.1 Install SvelteKit dependencies

```bash
bun add -d svelte @sveltejs/kit @sveltejs/adapter-node vite
```

### 2.2 Install runtime dependencies

```bash
bun add bcryptjs uuid
```

- `bcryptjs` — pure-JS password hashing (no native bindings needed)
- `uuid` — UUID v4 for primary keys

Bun's SQLite is built in — import it as `bun:sqlite`, no install needed.

---

## 3. Create the Directory Structure

SvelteKit has conventions for where files live. Create the missing directories:

```bash
# Server-only library code (never sent to browser)
mkdir -p src/lib/server/db/migrations

# Svelte UI components
mkdir -p src/lib/components/character
mkdir -p src/lib/components/creation
mkdir -p src/lib/components/levelup
mkdir -p src/lib/components/respec
mkdir -p src/lib/components/ui

# Svelte reactive stores
mkdir -p src/lib/stores

# Route group for pages that don't need auth
# Parentheses in the name tell SvelteKit this is a group, not a URL segment
mkdir -p "src/routes/(auth)/login"
mkdir -p "src/routes/(auth)/register"

# Character routes
mkdir -p src/routes/characters/new
mkdir -p "src/routes/characters/[id]"
mkdir -p "src/routes/characters/[id]/levelup"
mkdir -p "src/routes/characters/[id]/respec"

# REST API routes — versioned from day one
mkdir -p src/routes/api/v1/characters
mkdir -p "src/routes/api/v1/characters/[id]"
mkdir -p src/routes/api/v1/content
mkdir -p "src/routes/api/v1/content/classes"
mkdir -p "src/routes/api/v1/content/classes/[id]"
mkdir -p "src/routes/api/v1/content/feats"
mkdir -p "src/routes/api/v1/content/feats/[id]"
mkdir -p "src/routes/api/v1/content/spells"
mkdir -p "src/routes/api/v1/content/spells/[id]"

# DC20 game content — JSON files, tracked in git, never in the DB
# mkdir -p content/classes content/feats content/spells
mkdir -p content/classes content/spells

# Runtime data — gitignored, lives on the Incus persistent volume in production
mkdir -p data

# Deployment scripts
mkdir -p incus
```

### SvelteKit file naming conventions

| Filename | Purpose |
|----------|---------|
| `+page.svelte` | The UI for a route |
| `+page.server.ts` | Server-side data loading and form actions |
| `+layout.svelte` | Wrapping UI shared across child routes (nav bar, etc.) |
| `+layout.server.ts` | Server-side logic for the layout (auth guard lives here) |
| `+server.ts` | A pure API endpoint (no UI) — GET, POST, PATCH, DELETE handlers |
| `hooks.server.ts` | Global server middleware (runs on every request) |

The `+` prefix is SvelteKit's way of distinguishing framework files from your
own components.

---

## 4. Configuration Files

### 4.1 `svelte.config.js`

```js
import adapter from '@sveltejs/adapter-node';
import { vitePreprocess } from '@sveltejs/vite-plugin-svelte';

/** @type {import('@sveltejs/kit').Config} */
const config = {
  preprocess: vitePreprocess(),

  kit: {
    adapter: adapter(),
    alias: {
      $lib: 'src/lib',
    },
  },
};

export default config;
```

### 4.2 `src/app.html`

```html
<!DOCTYPE html>
<html lang="en">
	<head>
		<meta charset="utf-8" />
		<link rel="icon" href="/favicon.svg" />
		<meta name="viewport" content="width=device-width, initial-scale=1.0" />
		%sveltekit.head%
	</head>
	<body>
		%sveltekit.body%
	</body>
</html>
```

### 4.3 `src/app.d.ts`

```typescript
import type { User } from '$lib/server/auth.js';

declare global {
  namespace App {
    interface Locals {
      user: User | null;
    }
    interface PageData {
      user?: User | null;
    }
  }
}

export {};
```

### 4.4 `tsconfig.json`

Use the Bun-compatible config. If you generate a `.svelte-kit/tsconfig.json`
during build, extend it:

```json
{
  "compilerOptions": {
    "lib": ["ESNext"],
    "target": "ESNext",
    "module": "Preserve",
    "moduleDetection": "force",
    "moduleResolution": "bundler",
    "allowImportingTsExtensions": true,
    "verbatimModuleSyntax": true,
    "noEmit": true,
    "strict": true,
    "skipLibCheck": true,
    "types": ["bun"]
  },
  "include": ["src/**/*.ts", "src/**/*.svelte"],
  "exclude": ["node_modules", ".svelte-kit", "build"]
}
```

### 4.5 `package.json`

```json
{
  "name": "dc20-companion",
  "version": "0.1.0",
  "private": true,
  "scripts": {
    "dev": "vite dev",
    "build": "vite build",
    "preview": "vite preview",
    "check": "bun check"
  },
  "devDependencies": {
    "@sveltejs/adapter-node": "^6.0.2",
    "@sveltejs/kit": "^3.2.0",
    "@types/bun": "latest",
    "svelte": "^5.57.3",
    "vite": "^5.4.0"
  },
  "dependencies": {
    "bcryptjs": "^2.4.3",
    "uuid": "^10.0.0"
  }
}
```

> If you are on Node 18, pin `vite` to `^5.4.0` and
> `@sveltejs/vite-plugin-svelte` to `^4.0.0`. On Node 20+, use the latest.

### 4.6 `.env.example`

```env
DATABASE_PATH=/opt/dc20-companion/data/companion.db
SESSION_SECRET=changeme-64-hex-chars
PORT=3000
NODE_ENV=production
```

Create `.env` from this template in production and fill in a real secret:

```bash
openssl rand -hex 32
```

### 4.7 `.gitignore`

```
.env
node_modules/
build/
.svelte-kit/
dist/

data/*.db
data/*.db-shm
data/*.db-wal

.DS_Store
Thumbs.db
```

---

## 5. Database Layer

### 5.1 `src/lib/server/db/index.ts`

```typescript
import { Database } from 'bun:sqlite';
import { env } from '$env/dynamic/private';
import fs from 'fs';
import path from 'path';

const dbPath = env.DATABASE_PATH ?? './data/companion.db';

export const db = new Database(dbPath, { create: true });
db.run('PRAGMA journal_mode = WAL');
db.run('PRAGMA foreign_keys = ON');

export function runMigrations() {
  const migrationsDir = path.join(process.cwd(), 'src/lib/server/db/migrations');
  const migrationFiles = fs
    .readdirSync(migrationsDir)
    .filter((f) => f.endsWith('.sql'))
    .sort();

  db.run(`
    CREATE TABLE IF NOT EXISTS migrations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      applied_at INTEGER NOT NULL
    )
  `);

  const applied = new Set(
    db.query('SELECT name FROM migrations').all() as Array<{ name: string }>
  ).map((row) => row.name);

  for (const file of migrationFiles) {
    if (applied.has(file)) continue;

    const sql = fs.readFileSync(path.join(migrationsDir, file), 'utf-8');
    db.run(sql);

    db.run(
      'INSERT INTO migrations (name, applied_at) VALUES (?, ?)',
      file,
      Date.now()
    );
  }
}
```

### 5.2 `src/lib/server/db/migrations/001_init.sql`

```sql
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS users (
  id TEXT PRIMARY KEY,
  username TEXT UNIQUE NOT NULL,
  password_hash TEXT NOT NULL,
  is_dm INTEGER NOT NULL DEFAULT 0,
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS sessions (
  token TEXT PRIMARY KEY,
  user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at INTEGER NOT NULL,
  created_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS characters (
  id TEXT PRIMARY KEY,
  owner_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  class_id TEXT,
  level INTEGER NOT NULL DEFAULT 1,
  xp INTEGER NOT NULL DEFAULT 0,
  data TEXT NOT NULL DEFAULT '{}',
  created_at INTEGER NOT NULL,
  updated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS migrations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  applied_at INTEGER NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_characters_owner ON characters(owner_id);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON sessions(expires_at);
```

### 5.3 The `data` JSON blob

The `characters.data` column holds a JSON string with all DC20-specific data
that may change between patches. Example structure:

```json
{
  "ability_scores": {
    "strength": 16,
    "dexterity": 14,
    "constitution": 12,
    "intelligence": 10,
    "wisdom": 8,
    "charisma": 13
  },
  "feats": [
    { "id": "tough", "name": "Tough", "level_taken": 1 }
  ],
  "spells": [
    { "id": "magic_missile", "name": "Magic Missile" }
  ],
  "equipment": [
    { "id": "longsword", "name": "Longsword", "quantity": 1 }
  ],
  "hit_points": { "current": 24, "maximum": 24 },
  "armor_class": 15,
  "initiative_bonus": 2,
  "proficiency_bonus": 2,
  "notes": ""
}
```

---

## 6. Authentication

### 6.1 `src/lib/server/auth.ts`

Handles password hashing, session creation/lookup/deletion, and cookie helpers.

Key design decisions:
- **Server-side sessions** (not JWTs) — instant revocation, no stateless
  complexity
- **bcrypt cost 12** — ~250ms per hash, makes brute-force expensive
- **HTTP-only cookies** — XSS protection
- **SameSite=lax** — CSRF protection
- **30-day session TTL**

```typescript
import { db } from '$lib/server/db/index.js';
import { env } from '$env/dynamic/private';
import { createHash, randomBytes } from 'crypto';

const SESSION_COOKIE_NAME = 'dc20_session';
const SESSION_TTL_MS = 30 * 24 * 60 * 60 * 1000; // 30 days

export interface User {
  id: string;
  username: string;
  is_dm: boolean;
}

export async function hashPassword(password: string): Promise<string> {
  const { hash } = await import('bcryptjs');
  return hash(password, 12);
}

export async function verifyPassword(
  password: string,
  hash: string
): Promise<boolean> {
  const { compare } = await import('bcryptjs');
  return compare(password, hash);
}

export function generateToken(): string {
  return randomBytes(32).toString('hex');
}

export function createSession(userId: string): string {
  const token = generateToken();
  const expiresAt = Date.now() + SESSION_TTL_MS;

  db.run(
    'INSERT INTO sessions (token, user_id, expires_at, created_at) VALUES (?, ?, ?, ?)',
    token,
    userId,
    expiresAt,
    Date.now()
  );

  return token;
}

export function getSessionFromCookie(
  cookieHeader: string | null
): User | null {
  if (!cookieHeader) return null;

  const cookies = Object.fromEntries(
    cookieHeader.split(';').map((c) => {
      const [key, ...valueParts] = c.trim().split('=');
      return [key.trim(), valueParts.join('=')];
    })
  );

  const token = cookies[SESSION_COOKIE_NAME];
  if (!token) return null;

  return getSessionUser(token);
}

export function getSessionUser(token: string): User | null {
  const row = db
    .query(
      `SELECT u.id, u.username, u.is_dm 
       FROM users u 
       JOIN sessions s ON s.user_id = u.id 
       WHERE s.token = ? AND s.expires_at > ?`,
      [token, Date.now()]
    )
    .get() as { id: string; username: string; is_dm: number } | undefined;

  if (!row) return null;

  return {
    id: row.id,
    username: row.username,
    is_dm: Boolean(row.is_dm),
  };
}

export function destroySession(token: string): void {
  db.run('DELETE FROM sessions WHERE token = ?', token);
}

export function getSessionCookieOptions(): Record<string, string | boolean> {
  const isProd = env.NODE_ENV === 'production';
  return {
    httpOnly: 'true',
    sameSite: 'lax',
    path: '/',
    ...(isProd ? { secure: 'true' } : {}),
  };
}

export function setSessionCookie(token: string): string {
  const opts = getSessionCookieOptions();
  const parts = [`${SESSION_COOKIE_NAME}=${token}`];
  for (const [key, value] of Object.entries(opts)) {
    parts.push(`${key}=${value}`);
  }
  return parts.join('; ');
}

export function clearSessionCookie(): string {
  const opts = getSessionCookieOptions();
  const parts = [`${SESSION_COOKIE_NAME}=;`];
  for (const [key, value] of Object.entries(opts)) {
    parts.push(`${key}=${value}`);
  }
  parts.push('Max-Age=0');
  return parts.join('; ');
}
```

### 6.2 `src/hooks.server.ts`

Runs on every request. Runs migrations on startup and attaches the user to
`event.locals`.

```typescript
import { runMigrations } from '$lib/server/db/index.js';
import { setDevMode } from '$lib/server/content.js';
import { env } from '$env/dynamic/private';

await runMigrations();
setDevMode(env.NODE_ENV !== 'production');

import type { Handle } from '@sveltejs/kit';
import { getSessionFromCookie } from '$lib/server/auth.js';

export const handle: Handle = async ({ event, resolve }) => {
  const cookieHeader = event.request.headers.get('cookie');
  event.locals.user = getSessionFromCookie(cookieHeader);
  return resolve(event);
};
```

### 6.3 `src/routes/+layout.server.ts`

Auth guard — redirects unauthenticated users to login (except auth routes).

```typescript
import { redirect } from '@sveltejs/kit';

export const load = async ({ url, locals }) => {
  const isAuthRoute =
    url.pathname.startsWith('/login') ||
    url.pathname.startsWith('/register');
  if (!locals.user && !isAuthRoute) {
    redirect(303, `/login?redirect=${encodeURIComponent(url.pathname)}`);
  }
  return { user: locals.user };
};
```

---

## 7. Auth Routes

### 7.1 Login — `src/routes/(auth)/login/+page.server.ts`

```typescript
import { fail, redirect } from '@sveltejs/kit';
import { verifyPassword, createSession } from '$lib/server/auth.js';
import { db } from '$lib/server/db/index.js';

export const actions = {
  login: async ({ request, cookies }) => {
    const formData = await request.formData();
    const username = formData.get('username') as string;
    const password = formData.get('password') as string;

    if (!username || !password) {
      return fail(400, { error: 'Username and password are required' });
    }

    const user = db
      .query(
        'SELECT id, username, password_hash, is_dm FROM users WHERE username = ?'
      )
      .get(username) as
        | {
            id: string;
            username: string;
            password_hash: string;
            is_dm: number;
          }
        | undefined;

    if (!user) {
      return fail(401, { error: 'Invalid username or password' });
    }

    const valid = await verifyPassword(password, user.password_hash);
    if (!valid) {
      return fail(401, { error: 'Invalid username or password' });
    }

    const token = createSession(user.id);
    cookies.set('dc20_session', token, {
      path: '/',
      httpOnly: true,
      sameSite: 'lax',
      secure: process.env.NODE_ENV === 'production',
    });

    throw redirect(303, '/characters');
  },
};
```

### 7.2 Register — `src/routes/(auth)/register/+page.server.ts`

```typescript
import { fail, redirect } from '@sveltejs/kit';
import { hashPassword, createSession } from '$lib/server/auth.js';
import { db } from '$lib/server/db/index.js';
import { v4 as uuidv4 } from 'uuid';

export const actions = {
  register: async ({ request, cookies }) => {
    const formData = await request.formData();
    const username = formData.get('username') as string;
    const password = formData.get('password') as string;

    if (!username || !password) {
      return fail(400, { error: 'Username and password are required' });
    }

    if (username.length < 3) {
      return fail(400, { error: 'Username must be at least 3 characters' });
    }

    if (password.length < 6) {
      return fail(400, { error: 'Password must be at least 6 characters' });
    }

    const existing = db
      .query('SELECT id FROM users WHERE username = ?')
      .get(username);

    if (existing) {
      return fail(409, { error: 'Username already taken' });
    }

    const passwordHash = await hashPassword(password);
    const userId = uuidv4();
    const now = Date.now();

    db.run(
      'INSERT INTO users (id, username, password_hash, is_dm, created_at, updated_at) VALUES (?, ?, ?, 0, ?, ?)',
      userId,
      username,
      passwordHash,
      now,
      now
    );

    const token = createSession(userId);
    cookies.set('dc20_session', token, {
      path: '/',
      httpOnly: true,
      sameSite: 'lax',
      secure: process.env.NODE_ENV === 'production',
    });

    throw redirect(303, '/characters');
  },
};
```

### 7.3 Logout API — `src/routes/api/v1/auth/+server.ts`

```typescript
import { json } from '@sveltejs/kit';
import { destroySession } from '$lib/server/auth.js';

export const POST = async ({ request, cookies }) => {
  const authHeader = request.headers.get('authorization');
  const token = authHeader?.slice(7);

  if (token) {
    destroySession(token);
  }

  cookies.set('dc20_session', '', {
    path: '/',
    httpOnly: true,
    sameSite: 'lax',
    secure: process.env.NODE_ENV === 'production',
    maxAge: 0,
  });

  return json({ success: true });
};
```

---

## 8. Content Loader

### 8.1 `src/lib/server/content.ts`

Reads DC20 game data from JSON files in `content/`. Caches in memory. In dev
mode, the cache is bypassed so edits hot-reload.

```typescript
import fs from 'fs';
import path from 'path';

const CONTENT_DIR = path.join(process.cwd(), 'content');

interface ContentCache {
  classes: Map<string, any>;
  feats: Map<string, any>;
  spells: Map<string, any>;
}

const cache: ContentCache = {
  classes: new Map(),
  feats: new Map(),
  spells: new Map(),
};

let isDev = false;

export function setDevMode(dev: boolean) {
  isDev = dev;
}

function loadJsonFile(filePath: string): any {
  try {
    const raw = fs.readFileSync(filePath, 'utf-8');
    return JSON.parse(raw);
  } catch (err) {
    console.warn(`Failed to load content file ${filePath}:`, err);
    return null;
  }
}

export function loadContent() {
  if (!isDev && cache.classes.size > 0) return;

  const types: Array<keyof ContentCache> = ['classes', 'feats', 'spells'];

  for (const type of types) {
    const dir = path.join(CONTENT_DIR, type);
    if (!fs.existsSync(dir)) continue;

    const files = fs.readdirSync(dir).filter((f) => f.endsWith('.json'));

    if (isDev) {
      cache[type].clear();
    }

    for (const file of files) {
      const filePath = path.join(dir, file);
      const data = loadJsonFile(filePath);
      if (data && data.id) {
        cache[type].set(data.id, data);
      }
    }
  }
}

export function getClasses() {
  return Array.from(cache.classes.values());
}

export function getFeats() {
  return Array.from(cache.feats.values());
}

export function getSpells() {
  return Array.from(cache.spells.values());
}

export function getContent(type: 'classes' | 'feats' | 'spells', id: string) {
  return cache[type].get(id);
}

export function getContentIds(type: 'classes' | 'feats' | 'spells') {
  return Array.from(cache[type].keys());
}
```

### 8.2 Sample content files

Create these as examples — you'll expand them as DC20 content is published:

`content/classes/warrior.json`:
```json
{
  "id": "warrior",
  "name": "Warrior",
  "description": "A martial combatant skilled in weapons and armor",
  "hit_die": 10,
  "primary_ability": "strength",
  "saving_throws": ["strength", "constitution"],
  "starting_feats": ["tough"],
  "starting_equipment": ["longsword", "shield", "chain_mail"]
}
```

`content/classes/spellcaster.json`:
```json
{
  "id": "spellcaster",
  "name": "Spellcaster",
  "description": "A wielder of arcane or divine magic",
  "hit_die": 6,
  "primary_ability": "intelligence",
  "saving_throws": ["intelligence", "wisdom"],
  "starting_feats": [],
  "starting_equipment": ["quarterstaff", "component_pouch", "scholars_pack"]
}
```

`content/feats/combat.json`:
```json
[
  {
    "id": "tough",
    "name": "Tough",
    "description": "Your hit point maximum increases by 2 per level.",
    "type": "combat",
    "prerequisites": {},
    "effect": { "hit_points_per_level": 2 },
    "can_take_multiple_times": false
  },
  {
    "id": "alert",
    "name": "Alert",
    "description": "You gain a +5 bonus to initiative.",
    "type": "combat",
    "prerequisites": {},
    "effect": { "initiative_bonus": 5 },
    "can_take_multiple_times": false
  }
]
```

`content/spells/arcane.json`:
```json
[
  {
    "id": "magic_missile",
    "name": "Magic Missile",
    "level": 1,
    "school": "evocation",
    "casting_time": "1 action",
    "range": "120 feet",
    "components": ["V", "S"],
    "duration": "Instantaneous",
    "damage": "1d4+1",
    "damage_type": "force"
  }
]
```

---

## 9. REST API for Foundry

### 9.1 Characters list/create — `src/routes/api/v1/characters/+server.ts`

Supports both session-cookie auth (browser) and Bearer token auth (Foundry).

### 9.2 Character detail — `src/routes/api/v1/characters/[id]/+server.ts`

GET, PATCH, DELETE with ownership checks (owner or DM).

### 9.3 Content endpoints

- `GET /api/v1/content` — list all content IDs
- `GET /api/v1/content/classes/[id]` — class details
- `GET /api/v1/content/feats/[id]` — feat details
- `GET /api/v1/content/spells/[id]` — spell details

### 9.4 Foundry API auth

Browser requests use the session cookie automatically. Foundry makes requests
outside the browser, so it needs Bearer token auth:

```typescript
const token = event.request.headers.get('authorization')?.slice(7);
const user = getSessionUser(token);
```

To get a token for Foundry: log in to the companion app, open DevTools →
Application → Cookies, copy the `dc20_session` value. Paste it into your
Foundry module settings as the API token.

---

## 10. Foundry Bridge

### 10.1 `src/lib/server/foundry.ts`

Functions to sync characters to and from Foundry VTT:

```typescript
export async function syncToFoundry(characterId: string): Promise<{
  success: boolean;
  message: string;
}>

export async function pullFromFoundry(
  foundryCharacterId: string
): Promise<{ success: boolean; character?: any; message: string }>
```

Configure the Foundry URL and API key via environment variables:

```env
FOUNDRY_URL=http://10.10.10.110:30000
FOUNDRY_API_KEY=your-foundry-api-key
```

---

## 11. UI Pages

### 11.1 Root layout — `src/routes/+layout.svelte`

Navigation bar with login/logout links and character links.

### 11.2 Dashboard — `src/routes/+page.svelte`

Landing page with links to view/create characters.

### 11.3 Character list — `src/routes/characters/+page.svelte`

Lists the current user's characters (or all characters for DMs).

### 11.4 Character creation — `src/routes/characters/new/+page.svelte`

4-step wizard:
1. Choose class (from content JSON)
2. Set ability scores
3. Choose starting feats
4. Name the character

### 11.5 Character sheet — `src/routes/characters/[id]/+page.svelte`

View ability scores, combat stats, feats, spells, equipment. Includes level up
and respec buttons.

### 11.6 Level up — `src/routes/characters/[id]/levelup/+page.svelte`

Increment level and apply progression options.

### 11.7 Respec — `src/routes/characters/[id]/respec/+page.svelte`

Reset ability scores and feats to defaults while preserving level and class.

---

## 12. Incus Deployment

### 12.1 On the Arch host (create the container)

```bash
# Create ZFS volume for persistent data
incus storage volume create zfs-incus dc20-companion-data

# Launch Debian 13 container
incus launch images:debian/13 dc20-companion --storage zfs-incus

# Set static IP adjacent to Foundry
incus config device override dc20-companion eth0
incus config device set dc20-companion eth0 ipv4.address 10.10.10.111

# Forward port 3000 into the container
incus config device add dc20-companion 3000-proxy proxy \
    listen=tcp:0.0.0.0:3000 \
    connect=tcp:127.0.0.1:3000

# Attach the data volume
incus config device add dc20-companion dc20-companion-data disk \
    pool=zfs-incus \
    source=dc20-companion-data \
    path=/opt/dc20-companion/data

# Autostart on host boot
incus config set dc20-companion boot.autostart=true
incus restart dc20-companion
```

### 12.2 Push app files to the container

```bash
incus file push -r ./dc20-companion/ dc20-companion/opt/dc20-companion/app/
```

### 12.3 Inside the container

```bash
incus exec dc20-companion -- bash

# Install system dependencies
apt-get update
apt-get install -y curl unzip ca-certificates sqlite3

# Create service user
useradd -m -s /bin/bash dc20

# Install Bun (as the dc20 user or root, then symlink)
curl -fsSL https://bun.sh/install | bash
export PATH="$HOME/.bun/bin:$PATH"

# Install app dependencies and build
cd /opt/dc20-companion/app
bun install
cp .env.example .env
# Edit .env with your DATABASE_PATH and SESSION_SECRET
bun run build
```

### 12.4 Systemd service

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

## 13. Caddy Reverse Proxy (on OPNsense)

Add to your Caddy configuration:

```
dc20.cchill.org {
    reverse_proxy 10.10.10.111:3000
}
```

Ensure Cloudflare DNS has `dc20.cchill.org` pointing to your public IP, and
OPNsense allows HTTPS (443) through to the Caddy instance.

---

## 14. Development Workflow

```bash
# Day-to-day dev (auto-reloads on save)
bun run dev

# Type check
bun run check

# Production build
bun run build

# Preview production build locally
bun run preview
```

### Adding DC20 content

1. Edit or add JSON files in `content/classes/`, `content/feats/`,
   `content/spells/`
2. In dev: the server auto-reloads content on next request
3. In production: `systemctl restart dc20-companion`
4. Commit the JSON changes to git

### Adding a database migration

1. Create `src/lib/server/db/migrations/002_your_description.sql`
2. Write `CREATE TABLE` or `ALTER TABLE` statements
3. Restart the server — migrations run automatically on boot
4. In production: `systemctl restart dc20-companion`

---

## 15. Troubleshooting

### Vite / Node.js version mismatch

**Symptom:** `SyntaxError: The requested module 'node:util' does not provide
an export named 'styleText'`

**Cause:** Vite 8 requires Node.js v20+. Your host has Node 18.

**Fix:** Pin Vite to v5:
```bash
bun add -d vite@5.4.11 @sveltejs/vite-plugin-svelte@4.0.0
```

On your Arch host with modern Node, you should be able to use the latest
versions without pinning.

### Build fails: "Could not resolve entry module index.html"

**Cause:** Missing `index.html` at project root (SvelteKit expects it).

**Fix:** Create `index.html` with `%sveltekit.head%` and `%sveltekit.body%`
placeholders (see section 4.2).

### SQLite database locked

**Cause:** WAL mode not enabled or multiple writers.

**Fix:** The `db/index.ts` already sets `PRAGMA journal_mode = WAL`. Ensure
only one process writes to the DB at a time.

### Sessions not persisting

**Cause:** `secure` cookie flag set but accessing over HTTP (not HTTPS).

**Fix:** In development, set `NODE_ENV=development` so `secure` is not set.
In production, Caddy handles TLS termination so the cookie is secure.

---

## 16. Maintenance and Upgrades

### Upgrading Bun

```bash
# On the host
curl -fsSL https://bun.sh/install | bash

# Inside the container
curl -fsSL https://bun.sh/install | bash
```

### Upgrading dependencies

```bash
bun update
bun run build
systemctl restart dc20-companion
```

### Upgrading the container OS

1. Stop the container: `incus stop dc20-companion`
2. Backup the ZFS volume: `incus storage volume copy zfs-incus dc20-companion-data zfs-incus dc20-companion-data-backup-$(date +%F)`
3. Launch a new container with the new OS image
4. Re-attach the data volume (or restore from backup)
5. Re-install Bun, re-push app files, re-build, re-start systemd

### Backing up the database

The SQLite database lives on the ZFS volume at
`/opt/dc20-companion/data/companion.db`. You can back it up by copying the
file, or by using ZFS snapshots of the volume.

---

## 17. What's Next (Post-MVP)

- **DM admin UI** — view and edit all player characters
- **Content sync from Foundry module** — pull from `pazindorb/dc20rpg/`
- **Downtime tracker** — track activities between sessions
- **Followers/minions manager** — manage NPC companions
- **Stronghold/castle manager** — upkeep, improvements, garrison
- **Foundry module** — write character updates back from Foundry to the
  companion app

---

## Your Turn

Execute the steps above on your Arch host. When you encounter deviations
(different paths, different package versions, Incus quirks, etc.), note them
and we can adjust the document and code accordingly. The goal is a
reproducible setup that you can re-run after an OS upgrade or container
rebuild without starting from scratch.
