

-- Your SQL goes here
CREATE TABLE users (
    uid VARCHAR NOT NULL PRIMARY KEY,
    username VARCHAR NOT NULL UNIQUE,
    password_hash VARCHAR NOT NULL,
    email VARCHAR NOT NULL,
    display_name VARCHAR,
    phone_number VARCHAR
);