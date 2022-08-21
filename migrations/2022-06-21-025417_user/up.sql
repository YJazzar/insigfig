

-- Your SQL goes here
CREATE TABLE users (
    uid VARCHAR NOT NULL PRIMARY KEY,
    username VARCHAR NOT NULL UNIQUE,
    password VARCHAR NOT NULL,
    email VARCHAR NOT NULL,
    email_verified BOOL,
    display_name VARCHAR,
    phone_number VARCHAR
);