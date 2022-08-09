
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