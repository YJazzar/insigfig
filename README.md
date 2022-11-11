# What is this branch?
insigfig (formerly known as tnydrm) was too ambitious of a project. It aimed to create a full ecosystem for rust+react dev with automatic codegen for actix_web endpoints using rust syntax parsing and smart type generation. Ofc, that was too big of an idea and I was quickly humbled. So intead, this repo was renamed to "insignificant," because that's all this project will ever be.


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


Access key: 'krxkzRIRo7QqVJPv'
Secret key: 'Zdwxo20XsdiDf01NhCaP9X2QKHStpazl'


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

# Things that fixed my diesel setup 

## For errors relating to installing diesel_cli
- added `C:\Program Files\PostgreSQL\14\lib` and `C:\Program Files\PostgreSQL\14\bin` to my PATH
- (maybe optional) I had to move libpql.dll  and libpql.lib to some file path (i had to look at the stack trace of the error and find the correct path. Somewhere with 'rustup')

## I kept getting exit code 3 from creating the db pools until i followed the solution: 


https://github.com/diesel-rs/diesel/discussions/2947

- Download gettext0.21-iconv1.16-shared-64 from http://mlocati.github.io/articles/gettext-iconv-windows.html
- Extract the ZIP. It will contain, inter alia, libintl-8.dll which is newer than libintl-9.dll
- Rename libintl-8.dll to libintl-9.dll
- Place your new libintl-9.dll in the same directory as your executable (e.g., target\debug) to get the fixed libintl to link correctly. If you just copy it and don't rename it, it will link to the broken libintl-9.dll in the Postgres install directory.
