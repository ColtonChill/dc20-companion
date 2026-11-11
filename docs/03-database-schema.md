# DC20 Companion — Database Schema

## Design Philosophy

- **SQLite** for all user data (users, sessions, characters)
- **JSON blob column** on `characters` for DC20-specific data that changes between patches (ability scores, feats, skills, equipment, etc.)
- **Stable columns** for queryable fields (id, owner_id, name, level, class_id, created_at, updated_at)
- **Server-side sessions** (not JWTs) for instant revocation
- **UUIDs** for primary keys (opaque, no sequential ID enumeration)
- Character `id` is shareable with Foundry VTT so the Foundry module can reference it directly

## Tables

### `users`

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | TEXT | PRIMARY KEY | UUID v4 |
| username | TEXT | UNIQUE, NOT NULL | Player's display name |
| password_hash | TEXT | NOT NULL | bcrypt hash |
| is_dm | INTEGER | NOT NULL DEFAULT 0 | 1 = DM, 0 = player |
| created_at | INTEGER | NOT NULL | Unix timestamp (ms) |
| updated_at | INTEGER | NOT NULL | Unix timestamp (ms) |

### `sessions`

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| token | TEXT | PRIMARY KEY | Random session token |
| user_id | TEXT | NOT NULL, FK → users.id | Owning user |
| expires_at | INTEGER | NOT NULL | Unix timestamp (ms) |
| created_at | INTEGER | NOT NULL | Unix timestamp (ms) |

### `characters`

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | TEXT | PRIMARY KEY | UUID v4 — shareable with Foundry VTT |
| owner_id | TEXT | NOT NULL, FK → users.id | Character owner |
| name | TEXT | NOT NULL | Character name |
| class_id | TEXT | NULLABLE | Reference to content/classes/*.json (not enforced at DB level) |
| level | INTEGER | NOT NULL DEFAULT 1 | Current character level |
| xp | INTEGER | NOT NULL DEFAULT 0 | Experience points |
| data | TEXT | NOT NULL | JSON string — all DC20-specific data (ability scores, feats, skills, equipment, spells, etc.) |
| created_at | INTEGER | NOT NULL | Unix timestamp (ms) |
| updated_at | INTEGER | NOT NULL | Unix timestamp (ms) |

### `migrations` (auto-managed)

| Column | Type | Constraints | Description |
|--------|------|-------------|-------------|
| id | INTEGER | PRIMARY KEY AUTOINCREMENT | |
| name | TEXT | NOT NULL | Migration filename |
| applied_at | INTEGER | NOT NULL | Unix timestamp (ms) |

## Migration: 001_init.sql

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

## The `data` JSON Blob

The `data` column holds everything DC20-specific that may change between patches. Example structure:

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
  "ability_score_modifiers": {
    "strength": 3,
    "dexterity": 2,
    "constitution": 1,
    "intelligence": 0,
    "wisdom": -1,
    "charisma": 1
  },
  "skills": {
    "athletics": { "proficient": true, "bonus": 3 },
    "stealth": { "proficient": false, "bonus": 2 }
  },
  "feats": [
    { "id": "tough", "name": "Tough", "level_taken": 1 },
    { "id": "alert", "name": "Alert", "level_taken": 3 }
  ],
  "spells": [
    { "id": "magic_missile", "name": "Magic Missile", "slots_used": 0, "slots_total": 2 }
  ],
  "equipment": [
    { "id": "longsword", "name": "Longsword", "quantity": 1 }
  ],
  "hit_points": { "current": 24, "maximum": 24 },
  "armor_class": 15,
  "initiative_bonus": 2,
  "proficiency_bonus": 2,
  "notes": "Player-written notes",
  "last_respec_at": null
}
```

## Migration Pattern

To add a new table or column in the future:

1. Create `src/lib/server/db/migrations/002_add_downtime.sql`
2. Write `CREATE TABLE` or `ALTER TABLE` statements
3. The migration runner applies it automatically on next server start
4. Track applied migrations in the `migrations` table

## Content JSON (Not in DB)

DC20 game content lives in `content/` as JSON files, not in the database:

```
content/
├── classes/
│   ├── warrior.json
│   └── spellcaster.json
├── feats/
│   ├── combat.json
│   └── utility.json
└── spells/
    ├── arcane.json
    └── divine.json
```

Each file has an `id` field matching its filename. The content loader reads these at runtime and caches them in memory. In dev mode, the cache bypasses so edits hot-reload.

## Content Sync from Foundry Game System Module

The DC20 Foundry game system module (pazindorb/dc20rpg/) is the source of truth for official content. A future feature will allow the companion app to:

1. Pull content JSON from the Foundry module's data files
2. Cache them locally in `content/`
3. Version-tag each pull so you can roll back if a patch breaks things
4. Allow homebrew overrides in a separate `content/homebrew/` directory