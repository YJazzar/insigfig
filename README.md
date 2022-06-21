
## To run the docker image
```
docker run --name tnydrm-postgres -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=password -p 5432:5432 -v /_dbData:/var/lib/postgresql/data -d postgres
```


## TODO: 
- Code coverage using tarpaulin
- page 67