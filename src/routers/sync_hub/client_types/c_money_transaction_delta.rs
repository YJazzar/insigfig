use super::{ClientSyncToken, SyncTokenRef};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use sqlx::types::Decimal;

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct MoneyTransactionDelta {
    pub title: Option<String>,
    pub category_ref: SyncTokenRef,
    pub seller_ref: SyncTokenRef,
    pub date: DateTime<Utc>,
     #[serde(with = "rust_decimal::serde::arbitrary_precision")]
    pub amount_change: Decimal,
    pub notes: Option<String>,
    pub sync_token: ClientSyncToken,
}
impl MoneyTransactionDelta {}
