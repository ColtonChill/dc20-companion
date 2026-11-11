# DC20 Companion — Implementation Plan

## Phase 1: Foundation (Week 1)

### 1.1 Scaffold the Project

```bash
# Create SvelteKit project with Bun
bun create svelte@latest dc20-companion
# Choose: Skeleton, TypeScript, no additional options

cd dc20-companion
bun install

# Switch to Node adapter for Incus deployment
bun add @sveltejs/adapter-node
```

Edit `svelte.config.js` to use `@sveltejs/adapter-node`.

### 1.2 Install Dependencies

```bash
bun add bcryptjs uuid
bun add -d @types/bcryptjs @types/uuid
```

Bun's SQLite is built in (`bun:sqlite`) — no install needed.

### 1.3 Create Directory Structure

```
src/lib/server/db/migrations/
src/lib/components/character/
src/lib/components/ui/
src/lib/stores/
src/routes/(auth)/login/
src/routes/(auth)/register/
src/routes/characters/new/
src/routes/characters/[id]/
src/routes/api/v1/characters/
src/routes/api/v1/characters/[id]/
src/routes/api/v1/content/
content/classes/
content/feats/
content/spells/
data/
incus/
```

### 1.4 Environment & Config

Create `.env`, `.env.example`, `.gitignore`, `app.d.ts`, `svelte.config.js`.

### 1.5 Database Layer

- `src/lib/server/db/index.ts` — SQLite connection, WAL mode, foreign keys, migration runner
- `src/lib/server/db/migrations/001_init.sql` — users, sessions, characters, migrations tables

### 1.6 Auth

- `src/lib/server/auth.ts` — bcrypt hashing (cost 12), session create/validate/delete, cookie helpers
- `src/hooks.server.ts` — Run migrations on boot, attach user to `event.locals`
- `src/routes/+layout.server.ts` — Auth guard (redirect to login if not authenticated)

### 1.7 Auth Routes

- `src/routes/(auth)/login/` — Login form + server action
- `src/routes/(auth)/register/` — Register form + server action

### 1.8 Content Loader

- `src/lib/server/content.ts` — Read JSON files from `content/`, cache in memory, hot-reload in dev

### 1.9 API Routes

- `src/routes/api/v1/characters/+server.ts` — GET (list), POST (create)
- `src/routes/api/v1/characters/[id]/+server.ts` — GET, PATCH, DELETE
- `src/routes/api/v1/content/+server.ts` — GET content categories and items

### 1.10 Incus & Deployment

- `incus/setup-container.sh` — Incus launch + config commands
- `incus/dc20-companion.service` — Systemd unit (inside container)
- `.env.example` — Template for production env

### Phase 1 Deliverables

- [ ] App runs locally with `bun run dev`
- [ ] Register, login, logout works
- [ ] SQLite database with users, sessions, characters tables
- [ ] Content loader reads JSON files
- [ ] API endpoints return data
- [ ] Incus container setup documented

---

## Phase 2: Character Creation (Week 2)

### 2.1 Character List Page

- `src/routes/characters/+page.svelte` — List user's characters with links to view/create
- `src/routes/+page.svelte` — Redirect to `/characters`

### 2.2 Character Creation Wizard

Multi-step form:
1. **Step 1: Class** — Pick from content JSON classes
2. **Step 2: Ability Scores** — Point buy or standard array
3. **Step 3: Feats** — Select starting feats from class
4. **Step 4: Name** — Enter character name
5. **Submit** — Write to database, redirect to character sheet

Components:
- `src/lib/components/creation/CreationWizard.svelte`
- `src/lib/components/creation/StepClass.svelte`
- `src/lib/components/creation/StepAbilities.svelte`
- `src/lib/components/creation/StepFeats.svelte`

### 2.3 Character Sheet View

- `src/routes/characters/[id]/+page.svelte` — Display full character sheet
- `src/lib/components/character/CharacterSheet.svelte` — Reusable sheet component
- `src/lib/components/character/AbilityScores.svelte`
- `src/lib/components/character/SkillsPanel.svelte`

### 2.4 Character CRUD

- Create (done in wizard)
- Read (character sheet)
- Update (edit name/notes)
- Delete (confirm then remove from DB)

### Phase 2 Deliverables

- [ ] Player can create a level 1 character through the wizard
- [ ] Player can view their character sheet
- [ ] Player can edit character name
- [ ] Player can delete a character
- [ ] Character list shows all user's characters

---

## Phase 3: Level-Up & Respec (Week 3)

### 3.1 Level-Up Wizard

- Triggered from character sheet when character has enough XP
- Shows valid options for next level (from content JSON)
- Player selects feats/features, confirms level up
- Server validates, updates `data` blob, increments level

Components:
- `src/lib/components/levelup/LevelUpWizard.svelte`
- `src/lib/components/levelup/LevelUpStep.svelte`

### 3.2 Respec Wizard

- Reset all choices and re-make them
- Confirmation dialog (destructive action)
- Preserves character name, level, XP

Components:
- `src/lib/components/respec/RespecWizard.svelte`

### Phase 3 Deliverables

- [ ] Player can level up a character
- [ ] Player can respec a character
- [ ] Level-up validates against content rules
- [ ] Character sheet updates after level/respec

---

## Phase 4: Foundry VTT Integration (Week 4)

### 4.1 API Authentication for Foundry

- Bearer token support on all API routes
- Document how to extract session token from browser cookies
- Foundry module settings: API URL (`http://10.10.10.111:3000/api/v1`) and API token

### 4.2 Character Export

- `GET /api/v1/characters/[id]` returns full character JSON
- Foundry module maps JSON fields to Foundry actor sheet

### 4.3 Foundry Module Spec (Documentation Only)

Document what a Foundry module would need to do:
- Settings tab for API URL and token
- Fetch characters on demand
- Create/update Foundry actors from companion data
- Link Foundry actor to companion character ID (UUID)

### Phase 4 Deliverables

- [ ] API endpoints accept Bearer token auth
- [ ] Character data accessible via API for Foundry
- [ ] Documentation for Foundry module integration

---

## Phase 5: DM Tools (Month 2)

### 5.1 DM Dashboard

- View all characters in the campaign
- Filter by player, class, level
- Quick links to character sheets

### 5.2 Content Admin UI

- Web forms to add/edit classes, feats, spells
- Write directly to `content/` JSON files
- Basic validation before saving
- Sync from Foundry module (pazindorb/dc20rpg/)

### 5.3 Character Approval

- DM can approve/reject player characters
- Optional workflow for organized play

### Phase 5 Deliverables

- [ ] DM can view all player characters
- [ ] DM can add/edit content through web UI
- [ ] Content changes written to JSON files

---

## Phase 6: Extended Features (Month 3+)

### 6.1 Downtime Tracker

- Track downtime days between sessions
- Log downtime activities (crafting, training, etc.)

### 6.2 Followers/Minions Manager

- Create and manage follower characters
- Link followers to a main character

### 6.3 Stronghold/Castle Manager

- Track stronghold improvements, upkeep, garrison
- Resource management

### Phase 6 Deliverables

- [ ] Downtime tracking UI
- [ ] Follower/minion character sheets
- [ ] Stronghold management dashboard

---

## Implementation Notes

### Database Migrations

Each new feature that needs a schema change gets a migration file:
- `002_add_downtime.sql`
- `003_add_followers.sql`
- `004_add_strongholds.sql`

### Content Updates

When DC20 releases new content:
1. Sync from the Foundry game system module (pinned release, e.g., v0.11)
2. Or add new JSON files to `content/` manually
3. Restart the Incus container (or wait for dev hot-reload)
4. No database changes needed

### Testing Strategy

- Manual testing through the browser
- API testing with curl or a REST client
- No unit tests for MVP (small project, single developer)
- Consider adding tests if the project grows beyond MVP

### Rollback Plan

- SQLite database file is on ZFS volume — use ZFS snapshots for rollback
- Content JSON files are in git — can revert to previous commit
- Incus container can be stopped and previous snapshot restored