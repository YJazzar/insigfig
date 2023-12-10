use super::{
    c_device_sync_state::ClientDeviceSyncState, AssetDelta,
};
use serde::{Deserialize, Serialize};

#[derive(Default, Debug, Clone, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SyncAssetPacket {
    pub device_sync_state: ClientDeviceSyncState,
    pub asset: AssetDelta,
}
