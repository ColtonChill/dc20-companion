-- 001_init.sql

CREATE TABLE users (
    id          TEXT PRIMARY KEY,  -- UUID
    username    TEXT UNIQUE NOT NULL,
    password    TEXT NOT NULL,     -- bcrypt hash
    created_at  INTEGER NOT NULL
);

CREATE TABLE characters (
    id          TEXT PRIMARY KEY,  -- UUID, shareable with Foundry
    user_id     TEXT NOT NULL REFERENCES users(id),
    name        TEXT NOT NULL,
    class       TEXT NOT NULL,
    level       INTEGER NOT NULL DEFAULT 1,
    data        TEXT NOT NULL DEFAULT '{}',  -- JSON blob for everything else
    updated_at  INTEGER NOT NULL,
    created_at  INTEGER NOT NULL
);

CREATE TABLE sessions (
    token       TEXT PRIMARY KEY,
    user_id     TEXT NOT NULL REFERENCES users(id),
    expires_at  INTEGER NOT NULL
);
