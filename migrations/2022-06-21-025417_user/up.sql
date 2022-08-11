

-- Your SQL goes here
CREATE TABLE users (
    uid VARCHAR NOT NULL PRIMARY KEY,
    email VARCHAR NOT NULL,
    email_verified BOOL,
    display_name VARCHAR,
    phone_number VARCHAR
);