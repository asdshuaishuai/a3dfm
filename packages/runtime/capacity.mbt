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
}
