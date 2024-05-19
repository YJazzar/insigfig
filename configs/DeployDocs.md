# How to deploy 


## Step 1: Run all docker containers: 
Run the following to start the kratos and postgres containers:
- `docker compose -f ./configs/docker_production.yml up --build --force-recreate`

## Step 2: Run the actix server
Run `cargo run --release`


## File structure: 




