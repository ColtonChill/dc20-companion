```
dc20-companion/
│
├── src/
│   ├── lib/
│   │   ├── server/
│   │   │   ├── db/
│   │   │   │   ├── index.ts          # DB connection singleton
│   │   │   │   ├── schema.sql        # Source-of-truth schema
│   │   │   │   └── migrations/       # Numbered migration files
│   │   │   │       └── 001_init.sql
│   │   │   ├── auth.ts               # Session handling
│   │   │   └── content.ts            # Content JSON loader
│   │   │
│   │   ├── components/
│   │   │   ├── character/
│   │   │   │   ├── AbilityScores.svelte
│   │   │   │   ├── ClassPicker.svelte
│   │   │   │   └── SkillsPanel.svelte
│   │   │   └── ui/
│   │   │       ├── Button.svelte
│   │   │       └── Modal.svelte
│   │   │
│   │   └── stores/
│   │       └── character.ts          # Reactive character state
│   │
│   ├── routes/
│   │   ├── +layout.svelte            # App shell, nav
│   │   ├── +layout.server.ts         # Auth guard (runs server-side)
│   │   │
│   │   ├── (auth)/                   # Route group, no auth required
│   │   │   └── login/
│   │   │       ├── +page.svelte
│   │   │       └── +page.server.ts
│   │   │
│   │   ├── characters/
│   │   │   ├── +page.svelte          # Character list
│   │   │   ├── new/
│   │   │   │   └── +page.svelte      # Character creation wizard
│   │   │   └── [id]/
│   │   │       ├── +page.svelte      # Character sheet
│   │   │       └── +page.server.ts   # Load character by ID
│   │   │
│   │   └── api/                      # REST API for Foundry
│   │       └── v1/
│   │           ├── characters/
│   │           │   ├── +server.ts    # GET /api/v1/characters
│   │           │   └── [id]/
│   │           │       └── +server.ts # GET|PATCH /api/v1/characters/:id
│   │           └── content/
│   │               └── +server.ts    # GET /api/v1/content (classes, feats)
│   │
├── content/                          # DC20 game data — git versioned
│   ├── classes/
│   │   ├── warrior.json
│   │   └── spellcaster.json
│   ├── feats/
│   │   └── combat.json
│   └── spells/
│       └── arcane.json
│
├── static/                           # Static assets
│
├── data/                             # Runtime data, not in git
│   └── companion.db                  # SQLite file
│
├── deploy/
│   ├── setup-container.sh            # The incus commands above
│   ├── dc20-companion.service        # Systemd unit, same pattern as your Foundry one
│   └── install.sh                    # Bun install, build, place files
│
├── svelte.config.js
├── package.json
└── .env                              # DB path, session secret
```
