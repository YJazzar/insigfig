# How to deploy 

## Step 1: Run all docker containers: 
Run the following to start all the containers
`docker compose -f ./deploy/dev_mac/docker_dev.yml up --build --force-recreate`

The containers used:
    - A postgres container (has it's data mapped outside of the container to persist)
    - An ory Kratos container (has a migrations container as well)
    - A mailslurper container (currently not configured to do much, but kratos might depend on it)

Note: If postgres is being started up for the first time, kratos and it's migrator might start up too quickly. You might see some scary errors that it can't connect to the database, but that's okay. Just wait until the database finished up initializing and it'll all fix itself. 

## Step 2: Run the database migrations
1. Install flyway CLI somewhere
2. Run flyway migrate with the config file: 
   1. `./flyway -configFiles="D:\InsigfigData\insigfig\deploy\prod\flyway_prod_config.toml" migrate -environment=prod`
   2. Make sure to set the correct environment name
   3. If you want to debug why something isn't working with the migration, add the `-X` flag to the end of the command
3. ez gg


## Step 3: Run the actix server directly on the host
Run `cargo run --release`



# File structure: 
Root directory with all the live data: `D:\InsigfigData`. The subdirectories are: 
    - `insigfig`: The copy of the server code actively running
    - `user_data`: Any data saved by the actix server that lives outside of postgres
    - `pg_data`: data from the postgres server running in docker
    - `flyway`: The CLI tool for SQL migrations (it's just an installation folder)



