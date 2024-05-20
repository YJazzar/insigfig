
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
