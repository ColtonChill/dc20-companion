# DC20 Companion — Project Structure

```
dc20-companion/
├── docs/                         # Design and planning documents
│   ├── 01-product-vision-and-user-stories.md
│   ├── 02-tech-stack-and-architecture.md
│   ├── 03-database-schema.md
│   ├── 04-api-design.md
│   ├── 05-deployment-and-docker.md
│   ├── 06-project-structure.md
│   ├── 07-content-model.md
│   ├── 08-implementation-plan.md
│   └── 09-development-roadmap.md
├── src/
│   ├── app.html                  # SvelteKit app shell
│   ├── app.d.ts                  # Global type declarations
│   ├── lib/
│   │   ├── server/
│   │   │   ├── db/
│   │   │   │   ├── index.ts      # SQLite connection + migration runner
│   │   │   │   └── migrations/
│   │   │   │       ├── 001_init.sql
│   │   │   │       └── 002_*.sql
│   │   │   ├── auth.ts           # Password hashing, sessions, cookies
│   │   │   └── content.ts        # JSON content loader + cache
│   │   ├── components/
│   │   │   ├── character/
│   │   │   │   ├── CharacterSheet.svelte
│   │   │   │   ├── CharacterList.svelte
│   │   │   │   ├── AbilityScores.svelte
│   │   │   │   ├── ClassPicker.svelte
│   │   │   │   ├── FeatPicker.svelte
│   │   │   │   └── SkillsPanel.svelte
│   │   │   ├── creation/
│   │   │   │   ├── CreationWizard.svelte
│   │   │   │   ├── StepClass.svelte
│   │   │   │   ├── StepAbilities.svelte
│   │   │   │   └── StepFeats.svelte
│   │   │   ├── levelup/
│   │   │   │   ├── LevelUpWizard.svelte
│   │   │   │   └── LevelUpStep.svelte
│   │   │   ├── respec/
│   │   │   │   └── RespecWizard.svelte
│   │   │   └── ui/
│   │   │       ├── Button.svelte
│   │   │       ├── Modal.svelte
│   │   │       ├── Input.svelte
│   │   │       ├── Select.svelte
│   │   │       └── Card.svelte
│   │   └── stores/
│   │       ├── character.ts      # Reactive character state
│   │       └── auth.ts           # Auth state
│   ├── routes/
│   │   ├── +layout.svelte        # Root layout (nav bar)
│   │   ├── +layout.server.ts     # Auth guard (runs on every request)
│   │   ├── +page.svelte          # Dashboard / character list
│   │   ├── (auth)/               # Route group — no auth required
│   │   │   ├── +layout.svelte    # Auth layout (no nav)
│   │   │   ├── login/
│   │   │   │   ├── +page.svelte
│   │   │   │   └── +page.server.ts
│   │   │   └── register/
│   │   │       ├── +page.svelte
│   │   │       └── +page.server.ts
│   │   ├── characters/
│   │   │   ├── +page.svelte      # Character list (redirect from /)
│   │   │   ├── new/
│   │   │   │   └── +page.svelte  # Character creation wizard
│   │   │   └── [id]/
│   │   │       ├── +page.svelte  # Character sheet view
│   │   │       └── +page.server.ts # Load character by ID
│   │   └── api/v1/
│   │       ├── characters/
│   │       │   ├── +server.ts    # GET, POST
│   │       │   └── [id]/
│   │       │       └── +server.ts # GET, PATCH, DELETE
│   │       ├── content/
│   │       │   └── +server.ts    # GET content categories/items
│   │       └── auth/
│   │           └── +server.ts    # Session management
│   ├── hooks.server.ts           # Server startup (migrations) + request middleware
│   └── hooks.client.ts           # Client-side hooks (if needed)
├── content/                      # DC20 game data (JSON, git-tracked)
│   ├── classes/
│   │   ├── warrior.json
│   │   └── spellcaster.json
│   ├── feats/
│   │   ├── combat.json
│   │   └── utility.json
│   └── spells/
│       ├── arcane.json
│       └── divine.json
├── data/                         # Runtime data (gitignored)
│   └── companion.db              # SQLite database
├── static/                       # Static assets (favicon, robots.txt)
├── incus/
│   ├── setup-container.sh        # Incus launch + config commands
│   └── dc20-companion.service    # Systemd unit (inside container)
├── .env.example
├── .gitignore
├── package.json
├── bun.lockb
├── tsconfig.json
└── svelte.config.js
```

## Key Conventions

- `+page.svelte` — UI for a route
- `+page.server.ts` — Server-side data loading and form actions
- `+layout.svelte` — Shared UI wrapper
- `+layout.server.ts` — Server-side layout logic (auth guards)
- `+server.ts` — Pure API endpoint (GET, POST, PATCH, DELETE)
- `+` prefix distinguishes framework files from your own components
- `$lib` path alias resolves to `src/lib/`
- Route groups in parentheses `(auth)` don't affect URL paths

## Content JSON Schema Examples

### `content/classes/warrior.json`
```json
{
  "id": "warrior",
  "name": "Warrior",
  "description": "A martial combatant",
  "hit_die": 10,
  "primary_ability": "strength",
  "saving_throws": ["strength", "constitution"],
  "starting_feats": ["tough"],
  "level_progression": {
    "1": { "features": ["second_wind"], "feats": [] },
    "2": { "features": ["action_surge"], "feats": [] },
    "3": { "features": [], "feats": ["choose_one"] }
  }
}
```

### `content/feats/combat.json`
```json
[
  {
    "id": "tough",
    "name": "Tough",
    "description": "Increase your hit point maximum",
    "prerequisites": {},
    "effect": { "hit_points_bonus": 2 }
  },
  {
    "id": "alert",
    "name": "Alert",
    "description": "Bonus to initiative",
    "prerequisites": {},
    "effect": { "initiative_bonus": 5 }
  }
]
```

### `content/spells/arcane.json`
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
    "description": "Create darts of force"
  }
]
```

## Incus Deployment Files

### `incus/setup-container.sh`
Commands to run on your Arch host to create and configure the Incus container (see `docs/05-deployment-and-docker.md` for full commands).

### `incus/dc20-companion.service`
Systemd unit file to run inside the container (see `docs/05-deployment-and-docker.md` for full contents).