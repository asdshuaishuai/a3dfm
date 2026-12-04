///|
fn metric_code(name : String) -> Int32 {
  match name {
    "schwarzschild" => @core.METRIC_SCHWARZSCHILD
    _ => -1
  }
}

///|
fn metric_name(code : Int32) -> String {
  if code == @core.METRIC_SCHWARZSCHILD {
    "schwarzschild"
  } else {
    "unknown"
  }
}

///|
fn space_time_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let radius = js_float_or(js_get(to_js(config), "radius"), 1.0F)
  let metric = metric_code(
    js_string_or(js_get(to_js(config), "metric"), "schwarzschild"),
  )
  // without an extent the structure reaches as far as the weak-field shortcut
  // ever did: thirty-two radii, and never more than the world's half width
  let reach = 32.0F * radius
  let extent = js_float_or(
    js_get(to_js(config), "extent"),
    if reach > 32.0F {
      32.0F
    } else {
      reach
    },
  )
  if metric < 0 ||
    radius < 0.0625F ||
    radius > 2.0F ||
    extent < 4.0F * radius ||
    extent > 32.0F {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.SPACE_TIME_BYTES)
  put_u8(command, 0, @core.CMD_SPACE_TIME)
  put_i32(command, 1, cfg_int(config, "target", 0))
  put_i32(command, 5, metric)
  put_i32(command, 9, fixed(radius))
  put_i32(command, 13, fixed(extent))
  Ok(command)
}

///|
fn celestial_kind_code(name : String) -> Int32 {
  match name {
    "accretionDisk" => @core.CELESTIAL_ACCRETION_DISK
    _ => -1
  }
}

///|
fn celestial_kind_name(code : Int32) -> String {
  if code == @core.CELESTIAL_ACCRETION_DISK {
    "accretionDisk"
  } else {
    "unknown"
  }
}

///|
fn celestial_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let kind = celestial_kind_code(
    js_string_or(js_get(to_js(config), "kind"), "accretionDisk"),
  )
  let inner = js_float_or(js_get(to_js(config), "inner"), 3.0F)
  let outer = js_float_or(js_get(to_js(config), "outer"), 9.0F)
  let temperature = cfg_int(config, "temperature", 5500)
  let brightness = js_float_or(js_get(to_js(config), "brightness"), 1.0F)
  let time_scale = js_float_or(js_get(to_js(config), "timeScale"), 1.0F)
  let loop_ticks = cfg_int(config, "loop", 0)
  let turbulence = js_float_or(js_get(to_js(config), "turbulence"), 1.0F)
  if kind < 0 ||
    inner < 1.5F ||
    inner > 8.0F ||
    outer < 2.0F ||
    outer > 16.0F ||
    temperature < 1000 ||
    temperature > 40_000 ||
    brightness < 0.0F ||
    brightness > 16.0F ||
    time_scale < 0.0F ||
    time_scale > 64.0F ||
    loop_ticks < 0 ||
    loop_ticks > @core.MAX_TICK ||
    turbulence < 0.0F ||
    turbulence > 1.0F {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.CELESTIAL_BYTES)
  put_u8(command, 0, @core.CMD_CELESTIAL)
  put_i32(command, 1, cfg_int(config, "target", 0))
  put_i32(command, 5, kind)
  put_i32(command, 9, fixed(inner))
  put_i32(command, 13, fixed(outer))
  put_i32(command, 17, temperature)
  put_i32(command, 21, fixed(brightness))
  put_i32(command, 25, fixed(time_scale))
  put_i32(command, 29, loop_ticks)
  put_i32(command, 33, fixed(turbulence))
  Ok(command)
}

///|
fn register_space_time(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "spaceTime",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "spaceTime", value)
      let observation = match space_time_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearSpaceTime",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearSpaceTime", js_undefined())
      let command = command_buffer(5)
      put_u8(command, 0, @core.CMD_SPACE_TIME_CLEAR)
      put_i32(command, 1, id)
      let observation = execute_command(state, command)
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "celestial",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "celestial", value)
      let observation = match celestial_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearCelestial",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearCelestial", js_undefined())
      let command = command_buffer(5)
      put_u8(command, 0, @core.CMD_CELESTIAL_CLEAR)
      put_i32(command, 1, id)
      let observation = execute_command(state, command)
      sync_last_code(api, state)
      observation
    }),
  )
}
