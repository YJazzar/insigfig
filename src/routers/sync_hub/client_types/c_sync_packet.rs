use super::{
    c_device_sync_state::ClientDeviceSyncState, AssetDelta, CategoryDelta, MoneyTransactionDelta,
    RecipeDelta,
};
use serde::{Deserialize, Serialize};

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncPacket {
    pub device_sync_state: ClientDeviceSyncState,
    pub recipe_deltas: Vec<RecipeDelta>,
    pub category_deltas: Vec<CategoryDelta>,
    pub asset_deltas: Vec<AssetDelta>,
    pub money_trx_deltas: Vec<MoneyTransactionDelta>,
}
