# DC20 Companion — API Design

## Overview

Two consumer types use the API:

1. **Browser (SvelteKit frontend)** — Uses session cookies automatically (via Caddy/OPNsense HTTPS)
2. **Foundry VTT module** — Uses Bearer token in `Authorization` header (direct HTTP to Incus container)

All API routes are under `/api/v1/`. Responses are JSON. Errors return appropriate HTTP status codes with a JSON body.

## Authentication

### Browser Requests
Session cookie (`dc20_session`) is sent automatically by the browser via HTTPS through Caddy on OPNsense. Server validates against the `sessions` table.

### Foundry Requests
Foundry runs on the same Incus LAN (`10.10.10.110:30000`) and makes direct HTTP requests to the companion container (`10.10.10.111:3000`). Foundry cannot use browser cookies. Instead:

1. User logs into the companion app in a browser (via `dc20.cchill.org`)
2. Opens DevTools → Application → Cookies, copies the `dc20_session` value
3. Pastes it into the Foundry module settings as the API token
4. Foundry sends: `Authorization: Bearer <session_token>` to `http://10.10.10.111:3000/api/v1/...`

Server checks the `Authorization` header first, then falls back to the session cookie.

## Endpoints

### Characters

#### `GET /api/v1/characters`
List all characters for the authenticated user (or all characters if DM).

**Query params:**
- `owner_id` (DM only) — filter by owner
- `class_id` — filter by class

**Response:**
```json
[
  {
    "id": "uuid",
    "name": "Gandalf",
    "class_id": "spellcaster",
    "level": 5,
    "xp": 1200,
    "owner_id": "uuid",
    "created_at": 1700000000000,
    "updated_at": 1700000000000
  }
]
```

#### `GET /api/v1/characters/[id]`
Get a single character with full data blob.

**Response:**
```json
{
  "id": "uuid",
  "name": "Gandalf",
  "class_id": "spellcaster",
  "level": 5,
  "xp": 1200,
  "owner_id": "uuid",
  "data": {
    "ability_scores": { "strength": 10, ... },
    "feats": [...],
    "spells": [...],
    "hit_points": { "current": 24, "maximum": 24 },
    ...
  },
  "created_at": 1700000000000,
  "updated_at": 1700000000000
}
```

**Permissions:** Owner or DM can view.

#### `POST /api/v1/characters`
Create a new character.

**Request body:**
```json
{
  "name": "Gandalf",
  "class_id": "spellcaster",
  "data": { ... }
}
```

**Response:** 201 Created with the full character object.

#### `PATCH /api/v1/characters/[id]`
Update a character (name, data, level, xp).

**Request body:** Partial updates allowed.
```json
{
  "name": "Gandalf the Grey",
  "data": { ... }
}
```

**Response:** Updated character object.

**Permissions:** Owner or DM.

#### `DELETE /api/v1/characters/[id]`
Delete a character.

**Response:** 204 No Content.

**Permissions:** Owner or DM.

### Content

#### `GET /api/v1/content`
List all available content categories.

**Response:**
```json
{
  "classes": ["warrior", "spellcaster"],
  "feats": ["tough", "alert", "power_attack"],
  "spells": ["magic_missile", "fireball"]
}
```

#### `GET /api/v1/content/:type`
Get all items of a content type (classes, feats, or spells).

**Response:**
```json
[
  {
    "id": "warrior",
    "name": "Warrior",
    "description": "...",
    "hit_die": 10,
    "primary_ability": "strength",
    "starting_feats": ["tough"],
    "level_progression": {
      "1": { "feats": [], "features": ["second_wind"] },
      "2": { "feats": [], "features": ["action_surge"] }
    }
  }
]
```

#### `GET /api/v1/content/:type/:id`
Get a single content item by ID.

### Auth (for Foundry token management)

#### `POST /api/v1/auth/session`
Create a session (used internally by login form). Returns session token.

#### `POST /api/v1/auth/logout`
Invalidate the current session.

## Error Responses

All errors return JSON:
```json
{
  "error": "Human readable error message",
  "code": "ERROR_CODE"
}
```

| Status | Meaning |
|--------|---------|
| 400 | Bad request (validation failed) |
| 401 | Unauthorized (no/invalid session) |
| 403 | Forbidden (not owner, not DM) |
| 404 | Not found |
| 409 | Conflict (e.g., duplicate username) |
| 500 | Server error |

## Rate Limiting

Recommended: 100 requests/minute per IP for API endpoints. Can be implemented at the Caddy level on OPNsense or in SvelteKit middleware.

## CORS

- Browser: Same-origin via `dc20.cchill.org` (no CORS needed)
- Foundry: Direct HTTP to `10.10.10.111:3000` on the Incus LAN. Since Foundry and the companion are on the same LAN, CORS is typically not an issue. If Foundry runs in a browser tab and makes fetch requests, configure CORS to allow `http://10.10.10.110:30000`.

## Foundry Integration Notes

- Foundry container IP: `10.10.10.110:30000`
- Companion container IP: `10.10.10.111:3000`
- Both on the same Incus LAN (`10.10.10.0/24`)
- Foundry module settings should include:
  - API URL: `http://10.10.10.111:3000/api/v1`
  - API Token: (session cookie value from browser)
- Character `id` (UUID) is stored in both systems so Foundry can reference companion characters directly