# DC20 Companion — Development Roadmap

## Phase 1: Foundation (Week 1)

- Scaffold SvelteKit + Bun project
- Set up Incus container (Debian 13, static IP 10.10.10.111)
- SQLite database with `users`, `sessions`, `characters` tables
- Auth: register, login, logout, session middleware
- Content loader for JSON files
- Basic character list page
- Caddy on OPNsense: `dc20.cchill.org` → `10.10.10.111:3000`

## Phase 2: Character Creation (Week 2)

- Character creation wizard (class → ability scores → feats → name)
- Character sheet view (read-only display of all data)
- Character CRUD (create, view, delete)
- API endpoints for characters and content

## Phase 3: Character Progression (Week 3)

- Level up wizard (select new feats/features for next level)
- Respec wizard (reset and re-select choices)
- Character revision history (optional)

## Phase 4: Foundry Integration (Week 4)

- API authentication for Foundry (Bearer token)
- Character export JSON for Foundry import
- Document how to build a Foundry module that reads from the API
- Foundry module settings: API URL `http://10.10.10.111:3000/api/v1`

## Phase 5: DM Tools (Month 2)

- DM dashboard (view all characters in campaign)
- Content admin UI (add/edit classes, feats, spells without editing JSON)
- Sync from Foundry game system module (pazindorb/dc20rpg/)
- Character approval workflow

## Phase 6: Extended Features (Month 3+)

- Downtime tracker
- Followers/minions manager
- Stronghold/castle manager
- Campaign log

## Success Criteria (MVP)

- [ ] A player can create a level 1 DC20 character
- [ ] A player can view their character sheet
- [ ] A player can level up their character
- [ ] A player can respec their character
- [ ] Character data is accessible via REST API
- [ ] DC20 content can be synced from the Foundry game system module
- [ ] App runs in an Incus container on your home server
- [ ] Accessible via `https://dc20.cchill.org` (publicly accessible like your other services)

---

## Next Steps

All design documents are complete and updated for your infrastructure (Incus, OPNsense + Caddy, Cloudflare DNS, public access like your other services).

To get started:

1. **Initialize the SvelteKit + Bun project** — `bun create svelte@latest dc20-companion`
2. **Set up the Incus container** — follow `docs/05-deployment-and-docker.md`
3. **Write the first migration and auth code** — `src/lib/server/db/migrations/001_init.sql` and `src/lib/server/auth.ts`
4. **Build the character creation wizard** — Phase 2 components

Would you like to proceed with scaffolding the project, or would you like to adjust anything in these documents first?