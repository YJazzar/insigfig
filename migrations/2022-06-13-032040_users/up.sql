-- Your SQL goes here

CREATE TABLE users
(
    id   VARCHAR NOT NULL PRIMARY KEY,
    name VARCHAR NOT NULL
)

-- CREATE TABLE users
-- (
--     id         uuid        NOT NULL PRIMARY KEY,
--     username   TEXT        NOT NULL UNIQUE,
--     name       TEXT        NOT NULL,
--     password   TEXT        NOT NULL,
--     created_at timestamptz NOT NULL,
--     updated_at timestamptz NOT NULL
-- )