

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