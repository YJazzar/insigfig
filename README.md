
## To run the docker image
```
docker run --name tnydrm-postgres -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=password -p 5432:5432 -v /_dbData:/var/lib/postgresql/data -d postgres
```


## TODO: 
- Code coverage using tarpaulin
- page 67

`cargo watch -x 'run --bin app'`

`cargo run --bin gen`: Generate ts types

Generate the schema: 
`diesel migration run --database-url="postgresql://postgres:postgres@127.0.0.1:5432/postgres"`



Maybe change migrations to only run on build: 
```rust
extern crate diesel;
extern crate diesel_migrations;
extern crate dotenv;

use diesel::prelude::*;
use diesel::pg::PgConnection;

use dotenv::dotenv;

use std::env;

fn main() {
    dotenv().ok();

    let database_url = env::var("DATABASE_URL").expect("DATABASE_URL must be set");
    let connection = PgConnection::establish(&database_url)
        .expect(&format!("Error connecting to {}", database_url));

    diesel_migrations::run_pending_migrations(&connection)
        .expect("oh no migrations couldn't be run");
}
```