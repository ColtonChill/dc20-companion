# DC20 Companion — Product Vision & User Stories

## Product Vision

A standalone web application that gives a DnD5e play group transitioning to DC20 the "hand-holding" character management experience they're used to from DnD Beyond — character creation, level-ups, and respecs — but purpose-built for the DC20 system and integrated with Foundry VTT.

The app runs on your home server alongside Foundry, Nextcloud, and Jellyfin in Incus containers. It is flexible and extendable so it can grow with DC20's alpha content and support future features (downtime tracker, followers/minions, stronghold manager).

Access is via `dc20.cchill.org` through Caddy on OPNsense (TLS terminated there), publicly accessible like your other services (vtt.cchill.org, cloud.cchill.org, media.cchill.org).

## Primary Users

| User | Role | Needs |
|------|------|-------|
| Player | Creates and manages their own character(s) | Guided character creation, level-up wizard, respec, character sheet view |
| DM | Oversees the campaign, approves characters | View all player characters, manage campaign content, content admin |
| Foundry VTT | Virtual tabletop | Read/write character data via API to populate Foundry sheets |

## User Stories

### Epic 1: Authentication & Access

**US-1.1** As a player, I want to create an account and log in so that my characters are private to me (and the DM).
**US-1.2** As a player, I want to log out so that no one else can access my characters on a shared device.
**US-1.3** As a DM, I want to flag certain users as DMs so they can access DM-only features.
**US-1.4** As a user, I want my session to persist across browser restarts so I don't have to log in every time.
**US-1.5** As a user, I want to access the app from outside my home network via `https://dc20.cchill.org` (publicly accessible like your other services).

### Epic 2: Character Creation

**US-2.1** As a player, I want to create a new character through a step-by-step wizard so I don't need to know all DC20 rules upfront.
**US-2.2** As a player, I want to choose a class from the available DC20 classes during character creation.
**US-2.3** As a player, I want to set my ability scores during character creation.
**US-2.4** As a player, I want to choose starting feats/options during character creation.
**US-2.5** As a player, I want to name my character and save it.
**US-2.6** As a player, I want to see a list of all my characters so I can pick one to work on.

### Epic 3: Character Sheet & Management

**US-3.1** As a player, I want to view my character's full sheet (stats, skills, feats, equipment) so I can reference it during play.
**US-3.2** As a player, I want to edit my character's details (name, notes, etc.) after creation.
**US-3.3** As a player, I want to delete a character I no longer use.
**US-3.4** As a player, I want my character data to be readable by Foundry VTT so I don't have to re-enter it.

### Epic 4: Level-Up & Progression

**US-4.1** As a player, I want to level up my character when I gain enough XP.
**US-4.2** As a player, I want to be guided through level-up choices (new feats, ability score improvements, class features).
**US-4.3** As a player, I want to see what changes when I level up before I confirm.

### Epic 5: Respec

**US-5.1** As a player, I want to respec my character (reset choices and re-make them) if I made mistakes or want to try a different build.
**US-5.2** As a player, I want to confirm a respec before it is applied (destructive action).

### Epic 6: Foundry VTT Integration

**US-6.1** As a Foundry user, I want to fetch my characters from the companion app via API so I don't have to re-enter data in Foundry.
**US-6.2** As a Foundry user, I want to authenticate API requests with a bearer token so my data is secure.
**US-6.3** As a DM, I want to see all players' characters in one place so I can help with level-ups and planning.
**US-6.4** As a Foundry user, I want Foundry to be able to write character updates back to the companion app (future phase).

### Epic 7: Content Management (DC20 Game Data)

**US-7.1** As a DM, I want to add or update DC20 classes, feats, and spells without editing JSON files by hand.
**US-7.2** As a user, I want content updates to not break existing characters (backward compatible).
**US-7.3** As a developer, I want DC20 content to be pullable from the official DC20 Foundry game system module (pazindorb/dc20rpg/) so updates are tested and stable.
**US-7.4** As a user, I want to be able to override or supplement official content with homebrew entries.

### Epic 8: Future Features (Post-MVP)

**US-8.1** As a player, I want to track downtime activities between sessions.
**US-8.2** As a player, I want to manage followers, minions, or pets.
**US-8.3** As a player, I want to manage a stronghold or castle (upkeep, improvements, garrison).

## Non-Goals (for MVP)

- Real-time multiplayer collaboration on a single character
- Built-in dice roller (Foundry handles this)
- Combat tracker or initiative manager
- Public character sharing or marketplace
- Mobile app (web-responsive is sufficient)
- Foundry VTT module development (API only for MVP; module is Phase 4+)

## Success Metrics (MVP)

- A player can create a level 1 DC20 character in under 10 minutes
- A player can level up a character without consulting the rulebook
- Character data is accessible via REST API for Foundry integration
- DC20 content can be updated from the official Foundry game system module
- App runs in an Incus container on your home server, accessible via `dc20.cchill.org`
