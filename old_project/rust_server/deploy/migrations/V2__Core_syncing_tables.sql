CREATE SCHEMA IF NOT EXISTS insigfig;

CREATE TABLE insigfig."DeviceSyncState"
(
    -- All the different IDs
    id               serial       not null,
    user_id          varchar(255) not null,
    server_device_id uuid unique  not null,
    client_device_id uuid unique  not null,

    -- All the different time stamps we care about
    last_synced_at   timestamptz  not null,
    created_at       timestamptz  not null default (now() AT TIME ZONE 'UTC'),
    PRIMARY KEY (id)
);

CREATE TABLE insigfig."SyncToken"
(
    -- All the different IDs
    id                  serial       not null,
    user_id             varchar(255) not null,
    token_id            uuid unique  not null,

    -- The server ID of the device that last synced this token 
    synced_by_device_id INT,

    -- The Sync status
    sync_status         varchar(100) not null,

    -- All the different time stamps we care about
    last_synced_at      timestamptz  not null default (now() AT TIME ZONE 'UTC'),
    last_updated_at     timestamptz  not null default (now() AT TIME ZONE 'UTC'),
    created_at          timestamptz  not null default (now() AT TIME ZONE 'UTC'),
    soft_deleted_at     timestamptz,
    hard_deleted_at     timestamptz,
    -- All the constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_last_synced_by_device FOREIGN KEY (synced_by_device_id) REFERENCES insigfig."DeviceSyncState" ON DELETE RESTRICT
);
