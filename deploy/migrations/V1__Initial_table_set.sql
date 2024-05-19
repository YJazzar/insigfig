-- DROP SCHEMA insigfig CASCADE;
-- The commend NEW_QUERY_START is used by our unit tests because it needs to separate out each NEW_QUERY_START
-- For some reason I can't figure out how to make sqlx run this file as an unprepared query
--NEW_QUERY_START
CREATE SCHEMA IF NOT EXISTS insigfig;

--NEW_QUERY_START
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

--NEW_QUERY_START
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

--NEW_QUERY_START
CREATE TABLE insigfig."AssetRecord"
(
    -- IDs
    id                      serial       not null,
    sync_token_id           INT          not null,
    user_id                 varchar(255) not null,

    -- Data
    caption                 varchar(255) NULL,
    client_file_name        varchar(255) NOT NULL,
    client_identifier       varchar(255) NOT NULL,
    video_duration          double precision,
    asset_creation_date     timestamptz, 
    asset_modification_date timestamptz,
    asset_type              varchar(255) NOT NULL,
    asset_descriptor        varchar(255) NOT NULL,
    src_device_id           INT          NOT NULL,
    file_size               bigint       NOT NULL,
    server_file_path        varchar(255) NOT NULL,
    tags                    text[]       NOT NULL DEFAULT ARRAY [] :: text[],

    -- Timestamps
    time_created            timestamptz  NOT NULL DEFAULT now(),

    -- Constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_sync_token FOREIGN KEY (sync_token_id) REFERENCES insigfig."SyncToken" ON DELETE RESTRICT,
    CONSTRAINT fk_src_device_id FOREIGN KEY (src_device_id) REFERENCES insigfig."DeviceSyncState" ON DELETE SET NULL
);

--NEW_QUERY_START
CREATE TABLE insigfig."CategoryRecord"
(
    -- IDs
    id            serial       not null,
    sync_token_id INT          not null,
    user_id       varchar(255) not null,

    -- Data
    name          varchar(255) not null,
    descriptor    varchar(255) not null,

    -- Constraints 
    PRIMARY KEY (id),
    CONSTRAINT fk_sync_token FOREIGN KEY (sync_token_id) REFERENCES insigfig."SyncToken" ON DELETE SET NULL
);

--NEW_QUERY_START
CREATE TABLE insigfig."RecipeRecord"
(
    -- IDs 
    id            serial       not null,
    sync_token_id INT          not null,
    user_id       varchar(255) NOT NULL,

    -- Data
    title         varchar(255),
    category_ref  INT,
    thumbnail_ref INT,

    -- All the different constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_sync_token FOREIGN KEY (sync_token_id) REFERENCES insigfig."SyncToken" ON DELETE set null,
    CONSTRAINT fk_category_ref FOREIGN KEY (category_ref) REFERENCES insigfig."CategoryRecord" ON DELETE set null,
    CONSTRAINT fk_thumbnail_ref FOREIGN KEY (thumbnail_ref) REFERENCES insigfig."AssetRecord" ON DELETE set null
);

--NEW_QUERY_START
-- Links any assets that are attached to a given recipe
CREATE TABLE insigfig."RecipeAssetLink"
(
    -- IDs
    id        serial not null,
    recipe_id INT    not null,
    asset_id  INT    not null,

    -- Constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_recipe_id FOREIGN KEY (recipe_id) REFERENCES insigfig."RecipeRecord" ON DELETE CASCADE,
    CONSTRAINT fk_asset_id FOREIGN KEY (asset_id) REFERENCES insigfig."AssetRecord" ON DELETE CASCADE
);

--NEW_QUERY_START
CREATE TABLE insigfig."RecipeIngredient"
(
    -- IDs 
    id           serial       not null,
    recipe_id    INT          not null,
    user_id      varchar(255) not null,

    -- Data
    index        INT          not null,
    amount       varchar(255),
    category_ref INT,

    -- All the different constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_recipe_id FOREIGN KEY (recipe_id) REFERENCES insigfig."RecipeRecord" ON DELETE CASCADE,
    CONSTRAINT fk_category_ref FOREIGN KEY (category_ref) REFERENCES insigfig."CategoryRecord" ON DELETE RESTRICT
);

--NEW_QUERY_START
CREATE TABLE insigfig."RecipeSection"
(
    -- IDs 
    id        serial not null,
    recipe_id INT    not null,

    -- Data
    index     INT    not null,
    title     varchar(255),

    -- All the different constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_recipe_id FOREIGN KEY (recipe_id) REFERENCES insigfig."RecipeRecord" ON DELETE CASCADE
);

--NEW_QUERY_START
CREATE TABLE insigfig."RecipeStep"
(
    -- IDs 
    id                serial not null,
    recipe_id         INT    not null,
    recipe_section_id INT    not null,

    -- Data
    index             INT    not null,
    instruction       varchar(255),

    -- All the different constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_recipe_id FOREIGN KEY (recipe_id) REFERENCES insigfig."RecipeRecord" ON DELETE CASCADE,
    CONSTRAINT fk_recipe_section_id FOREIGN KEY (recipe_section_id) REFERENCES insigfig."RecipeSection" ON DELETE CASCADE
);
