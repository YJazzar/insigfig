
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
