# DC20 Companion — Content Model

## Overview

DC20 is still in alpha, so content (classes, feats, spells, etc.) changes frequently. The content model is designed to be:

1. **Git-versioned** — Every content change is tracked in git
2. **Migration-free** — Adding a new feat doesn't require a database migration
3. **Hot-reloadable** — In dev mode, content changes are picked up without restart
4. **Extendable** — New content types can be added without schema changes
5. **Syncable with the official Foundry game system module** — pazindorb/dc20rpg/ is the source of truth for official content

## Content Storage

Content lives as JSON files in `content/`, organized by type:

```
content/
├── classes/
├── feats/
├── spells/
├── homebrew/           # DM-created content overrides
├── backgrounds/        # Future
├── equipment/          # Future
└── conditions/         # Future
```

Each JSON file contains an array of objects (or a single object for classes). Each object must have an `id` field matching its filename (convention, not enforced at runtime).

## Content Loader (`src/lib/server/content.ts`)

The content loader:

1. Reads all JSON files from `content/` at startup
2. Caches them in memory (Map keyed by type + id)
3. In dev mode (`NODE_ENV=development`), bypasses cache on each request for hot-reload
4. Provides typed accessors: `getClasses()`, `getFeats()`, `getSpells()`, `getContent(type, id)`
5. Supports a "sync from Foundry module" mode that pulls from the official DC20 Foundry game system module

## Content Types

### Classes

File: `content/classes/{class-id}.json`

```json
{
  "id": "warrior",
  "name": "Warrior",
  "description": "A martial combatant skilled in weapons and armor",
  "hit_die": 10,
  "primary_ability": "strength",
  "saving_throws": ["strength", "constitution"],
  "starting_feats": ["tough"],
  "starting_equipment": ["longsword", "shield", "chain_mail"],
  "level_progression": {
    "1": {
      "features": ["second_wind", "fighting_style"],
      "feats": [],
      "ability_score_improvement": false
    },
    "2": {
      "features": ["action_surge"],
      "feats": [],
      "ability_score_improvement": false
    },
    "3": {
      "features": ["martial_archetype"],
      "feats": ["choose_one"],
      "ability_score_improvement": false
    },
    "4": {
      "features": [],
      "feats": [],
      "ability_score_improvement": true
    }
  }
}
```

### Feats

File: `content/feats/{category}.json` (array of feat objects)

```json
[
  {
    "id": "tough",
    "name": "Tough",
    "description": "Your hit point maximum increases by 2 per level.",
    "type": "combat",
    "prerequisites": {},
    "effect": {
      "hit_points_per_level": 2
    },
    "can_take_multiple_times": false
  },
  {
    "id": "alert",
    "name": "Alert",
    "description": "You gain a +5 bonus to initiative.",
    "type": "combat",
    "prerequisites": {},
    "effect": {
      "initiative_bonus": 5
    },
    "can_take_multiple_times": false
  }
]
```

### Spells

File: `content/spells/{category}.json` (array of spell objects)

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
    "description": "Create three darts of force. Each dart deals 1d4 + 1 force damage.",
    "damage": "1d4+1",
    "damage_type": "force"
  }
]
```

## Content Versioning Strategy

Since DC20 is in alpha, expect breaking changes. The strategy:

1. **Content files are committed to git** — You can see exactly what changed between patches
2. **Characters store a `data` JSON blob** — Existing characters keep their data even if content changes
3. **Content version field** — Each content file can include a `version` field to track which DC20 patch it came from
4. **Graceful degradation** — If a feat referenced in a character's `data` no longer exists in content, display it with a warning rather than crashing
5. **Pinned releases** — The companion app can be configured to pull from a specific tested release of the DC20 Foundry module (e.g., v0.11), with manual opt-in to newer versions

## Content Sync from Foundry Game System Module

The DC20 Foundry game system module (https://github.com/pazindorb/dc20rpg/) is the source of truth for official content. The companion app should support:

1. **Manual sync** — DM triggers a pull of content JSON from the Foundry module's data files
2. **Version pinning** — Specify which module release to sync from (e.g., v0.11)
3. **Local overrides** — Homebrew content in `content/homebrew/` takes precedence over official content
4. **Change detection** — Log what changed between syncs so you can review before applying

## Content Admin UI (Post-MVP)

Instead of editing JSON files by hand, a future feature would be a DM-facing admin UI:

- Add/edit classes, feats, spells through web forms
- Validate content against a JSON schema before saving
- Write changes directly to `content/` JSON files
- Sync from Foundry module with one click
- Git commit option for version tracking

## Content Validation

A simple validation function checks that:
- Each content item has a required `id` field
- `id` matches the filename (warning if not)
- Referenced IDs (e.g., feat prerequisites) exist in the content

This runs at startup and logs warnings, but doesn't prevent the server from starting.