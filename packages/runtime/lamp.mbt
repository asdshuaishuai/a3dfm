///|
fn lamp_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let color = js_int_or(js_get(to_js(config), "color"), 0xFFFFFF)
  let intensity = cfg_fixed(config, "intensity", 1.0F)
  if intensity < 0 || intensity > 8 * 65536 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.LAMP_BYTES)
  put_u8(command, 0, @core.CMD_LAMP)
  put_i32(command, 1, cfg_int(config, "target", 0))
  put_i32(command, 5, color)
  put_i32(command, 9, intensity)
  Ok(command)
}

///|
fn register_lamp(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "lamp",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "lamp", value)
      let observation = match lamp_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearLamp",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearLamp", js_undefined())
      let command = command_buffer(5)
      put_u8(command, 0, @core.CMD_LAMP_CLEAR)
      put_i32(command, 1, id)
      let observation = execute_command(state, command)
      sync_last_code(api, state)
      observation
    }),
  )
}
