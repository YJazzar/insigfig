use crate::configuration::DatabaseSettings;
use diesel::r2d2::ConnectionManager;
use diesel::r2d2::Pool;
use diesel::{r2d2, PgConnection};

pub type DbPoolConnections = Pool<ConnectionManager<PgConnection>>;
pub type DbError = Box<dyn std::error::Error + Send + Sync>;

pub mod s3_setup;

pub fn get_connection_pool(db_config: &DatabaseSettings) -> DbPoolConnections {
    let manager = ConnectionManager::<PgConnection>::new(db_config.connection_string(false));

    // https://github.com/diesel-rs/diesel/discussions/2947 to track why max_size is small
    let pool = r2d2::Pool::builder()
        .max_size(db_config.pool_size)
        .build(manager)
        .expect("Failed to create pool.");
    tracing::info!("Created database connection pool");

    run_migrations(&pool.get().unwrap());

    pool
}

pub fn run_migrations(connection: &PgConnection) {
    tracing::info!("Running database migrations");
    embed_migrations!();
    embedded_migrations::run_with_output(connection, &mut std::io::stdout()).expect("Failed to run migrations");
    tracing::info!("Finished running database migrations");
}
