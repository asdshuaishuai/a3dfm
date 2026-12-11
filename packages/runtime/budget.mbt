///|
// The active world's declared asset budget, read once at the JS boundary and
// turned into the limits the wrappers pre-validate against. The core holds the
// physical (hero) limits; these keep a default-tier scene inside the numbers
// its author declared.
fn asset_tier(state : EngineState) -> Int32 {
  wasm_asset_budget(state.exports)
}

///|
fn asset_mesh_vertices(state : EngineState) -> Int32 {
  @core.budget_mesh_vertices(asset_tier(state))
}

///|
fn asset_mesh_indices(state : EngineState) -> Int32 {
  @core.budget_mesh_indices(asset_tier(state))
}

///|
fn asset_texture_dimension(state : EngineState) -> Int32 {
  @core.budget_texture_dimension(asset_tier(state))
}

///|
fn asset_texture_bytes(state : EngineState) -> Int32 {
  @core.budget_texture_bytes(asset_tier(state))
}

///|
fn asset_texture_total_bytes(state : EngineState) -> Int32 {
  @core.budget_texture_total_bytes(asset_tier(state))
}

///|
fn asset_skin_bones(state : EngineState) -> Int32 {
  @core.budget_skin_bones(asset_tier(state))
}

///|
fn asset_tracks(state : EngineState) -> Int32 {
  @core.budget_tracks(asset_tier(state))
}
