///|
fn world_budget_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let count = cfg_int(config, "entities", 0)
  if count < 1 || count > @core.MAX_ENTITIES {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.WORLD_BUDGET_BYTES)
  put_u8(command, 0, @core.CMD_WORLD_BUDGET)
  put_i32(command, 1, count)
  Ok(command)
}

///|
fn asset_budget_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let tier = match js_string_or(js_get(to_js(config), "tier"), "default") {
    "default" => @core.BUDGET_DEFAULT
    "hero" => @core.BUDGET_HERO
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.ASSET_BUDGET_BYTES)
  put_u8(command, 0, @core.CMD_ASSET_BUDGET)
  put_i32(command, 1, tier)
  Ok(command)
}

///|
fn register_capacity(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "worldBudget",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "worldBudget", value)
      let observation = match world_budget_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "assetBudget",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "assetBudget", value)
      let observation = match asset_budget_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "assetBudgetTier",
    to_js(fn() -> JsValue {
      to_js(@core.budget_name(wasm_asset_budget(state.exports)))
    }),
  )
}
