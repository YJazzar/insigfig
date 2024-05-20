CREATE TABLE insigfig."MoneyTransactionRecord"
(
    -- IDs 
    id            serial       NOT NULL,
    sync_token_id INT          NOT NULL,
    user_id       varchar(255) NOT NULL,

    -- Data
    title           varchar(350),
    notes           varchar,
    category_ref    INT NOT NULL,
    seller_ref      INT NOT NULL,
    date            timestamptz NOT NULL, 
    amount_change   numeric NOT NULL, -- numeric is the same as decimal

    -- All the different constraints
    PRIMARY KEY (id),
    CONSTRAINT fk_sync_token FOREIGN KEY (sync_token_id) REFERENCES insigfig."SyncToken" ON DELETE set null,
    CONSTRAINT fk_category_ref FOREIGN KEY (category_ref) REFERENCES insigfig."CategoryRecord" ON DELETE set null,
    CONSTRAINT fk_seller_ref FOREIGN KEY (seller_ref) REFERENCES insigfig."CategoryRecord" ON DELETE set null
);

