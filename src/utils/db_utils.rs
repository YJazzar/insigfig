use actix_web::web::Data;
use sqlx::{PgPool, Postgres, Transaction};

use super::insigerror::InSigError;

/// Starts a new database transaction and returns the transaction connection
pub async fn start_new_transaction(
    db: &Data<PgPool>,
) -> Result<Transaction<'static, Postgres>, InSigError> {
    let transaction = db.begin().await.map_err(InSigError::map_db_err(
        "Couldn't start a database transaction",
        None,
    ));
    tracing::debug!("Starting a database transaction");

    transaction
}

/// When called, rolls back all changes made during the transaction
pub async fn rollback_transaction(trx: Transaction<'static, Postgres>) -> Result<(), InSigError> {
    trx.rollback().await.map_err(InSigError::map_db_err(
        "Couldn't rollback a database transaction",
        None,
    ))?;

    tracing::debug!("Rolled back the database transaction");

    Ok(())
}

/// When called, commits all changes made during the transaction
pub async fn commit_transaction(trx: Transaction<'static, Postgres>) -> Result<(), InSigError> {
    trx.commit().await.map_err(InSigError::map_db_err(
        "Couldn't commit a database transaction",
        None,
    ))?;
    tracing::debug!("Committed the database transaction");
    Ok(())
}
