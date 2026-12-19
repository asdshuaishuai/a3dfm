///|
// every word of a track's keys is eight bytes on the command: a place is a
// world place, the rest are 32-bit words with a zero above them
fn track_command(
  id : Int32,
  target : Int32,
  property : Int32,
  kind : Int32,
  mode : Int32,
  interp : Int32,
  start : Int32,
  length : Int32,
  offset : Int32,
  relative : Bool,
  keys : Array[Int64],
  angles : Bool,
  wrap_x : Int32,
  wrap_y : Int32,
  wrap_z : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(
    @core.TRACK_COMMAND_HEADER_BYTES + keys.length() * 8,
  )
  put_u8(command, 0, @core.CMD_TRACK)
  put_u8(command, 1, kind)
  put_u8(command, 2, property)
  put_u8(command, 3, mode)
  put_u8(command, 4, interp)
  put_i32(command, 5, id)
  put_i32(command, 9, target)
  put_i32(command, 13, start)
  put_i32(command, 17, length)
  put_i32(command, 21, offset)
  put_i32(command, 25, if relative { 1 } else { 0 })
  put_i32(command, 29, keys.length() / 4)
  put_i32(command, 33, if angles { 1 } else { 0 })
  put_i32(command, 37, wrap_x)
  put_i32(command, 41, wrap_y)
  put_i32(command, 45, wrap_z)
  for index in 0..<keys.length() {
    put_i64(command, @core.TRACK_COMMAND_HEADER_BYTES + index * 8, keys[index])
  }
  command
}

///|
fn track_clear_command(id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(5)
  put_u8(command, 0, @core.CMD_TRACK_CLEAR)
  put_i32(command, 1, id)
  command
}

///|
fn track_property(name : String) -> Int32 {
  match name {
    "position" => @core.TRACK_POSITION
    "scale" => @core.TRACK_SCALE
    "rotation" => @core.TRACK_ROTATION
    "opacity" => @core.TRACK_OPACITY
    "emissive" => @core.TRACK_EMISSIVE
    "uvOffset" => @core.TRACK_UV_OFFSET
    "roughness" => @core.TRACK_ROUGHNESS
    "metallic" => @core.TRACK_METALLIC
    "transmission" => @core.TRACK_TRANSMISSION
    "clearcoat" => @core.TRACK_CLEARCOAT
    "color" => @core.TRACK_COLOR
    "lampIntensity" => @core.TRACK_LAMP_INTENSITY
    "scatterIterations" => @core.TRACK_SCATTER_ITERATIONS
    "scatterDiffusivity" => @core.TRACK_SCATTER_DIFFUSIVITY
    "cameraPosition" => @core.TRACK_CAMERA_POSITION
    "cameraTarget" => @core.TRACK_CAMERA_TARGET
    "lightPosition" => @core.TRACK_LIGHT_POSITION
    "lightColor" => @core.TRACK_LIGHT_COLOR
    "ambientColor" => @core.TRACK_AMBIENT_COLOR
    _ => -1
  }
}

///|
fn track_property_name(property : Int32) -> String {
  match property {
    @core.TRACK_POSITION => "position"
    @core.TRACK_SCALE => "scale"
    @core.TRACK_ROTATION => "rotation"
    @core.TRACK_OPACITY => "opacity"
    @core.TRACK_EMISSIVE => "emissive"
    @core.TRACK_UV_OFFSET => "uvOffset"
    @core.TRACK_ROUGHNESS => "roughness"
    @core.TRACK_METALLIC => "metallic"
    @core.TRACK_TRANSMISSION => "transmission"
    @core.TRACK_CLEARCOAT => "clearcoat"
    @core.TRACK_COLOR => "color"
    @core.TRACK_LAMP_INTENSITY => "lampIntensity"
    @core.TRACK_SCATTER_ITERATIONS => "scatterIterations"
    @core.TRACK_SCATTER_DIFFUSIVITY => "scatterDiffusivity"
    @core.TRACK_CAMERA_POSITION => "cameraPosition"
    @core.TRACK_CAMERA_TARGET => "cameraTarget"
    @core.TRACK_LIGHT_COLOR => "lightColor"
    @core.TRACK_AMBIENT_COLOR => "ambientColor"
    _ => "lightPosition"
  }
}

///|
// the properties whose value is a place: a world place on an absolute track,
// an offset on a relative one
fn track_place_property(property : Int32) -> Bool {
  property == @core.TRACK_POSITION ||
  property == @core.TRACK_CAMERA_POSITION ||
  property == @core.TRACK_CAMERA_TARGET ||
  property == @core.TRACK_LIGHT_POSITION
}

///|
// a place word: read as a double and rounded to the step, so a far scene is
// authored to the step it asks for. What is not a finite number within 2^53
// steps is encoded outside every range and refused by the core
fn track_place_word(value : Double) -> Int64 {
  fixed64(value)
}

///|
fn track_keys(
  config : JsObject,
  property : Int32,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let list = js_get(to_js(config), "keys")
  if !js_is_array(list) ||
    js_array_length(list) < 1 ||
    js_array_length(list) > @core.MAX_TRACK_KEYS {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let place = track_place_property(property) && !relative
  let keys : Array[Int64] = []
  for index in 0..<js_array_length(list) {
    let entry = js_array_get(list, index)
    if !js_is_array(entry) || js_array_length(entry) != 4 {
      return Err(@core.ERR_INVALID_VALUE)
    }
    keys.push(js_whole(js_array_get(entry, 0)).to_int64())
    for component in 1..<4 {
      let value = js_array_get(entry, component)
      keys.push(
        if place {
          track_place_word(js_double_or_nan(value))
        } else {
          fixed(js_float_or(value, 0.0F)).to_int64()
        },
      )
    }
  }
  Ok(keys)
}

///|
// the centre of an orbit, the ends of a spring or the base of a noise track
fn track_base(
  config : JsObject,
  key : String,
  relative : Bool,
) -> (Int64, Int64, Int64) {
  let base = js_place(js_get(to_js(config), key))
  let word = fn(axis : Double) -> Int64 {
    if relative {
      fixed(Float::from_double(axis)).to_int64()
    } else {
      track_place_word(axis)
    }
  }
  (word(base.x), word(base.y), word(base.z))
}

///|
fn track_orbit_keys(
  config : JsObject,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let (x, y, z) = track_base(config, "centre", relative)
  let radii = js_vec2(js_get(to_js(config), "radii"))
  let period = cfg_int(config, "period", 0)
  let phase = cfg_int(config, "phase", 0)
  // a fraction in either is a word outside every range, and one above zero
  // would pass for the longest period there is
  if period <= 0 ||
    period == outside_every_range ||
    phase == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  Ok([
    x,
    y,
    z,
    fixed(radii.x).to_int64(),
    fixed(radii.y).to_int64(),
    period.to_int64(),
    phase.to_int64(),
    cfg_fixed(config, "yaw", 0.0F).to_int64(),
  ])
}

///|
fn track_spring_keys(
  config : JsObject,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let from = track_base(config, "from", relative)
  let to = track_base(config, "to", relative)
  let omega = cfg_fixed(config, "omega", 0.0F)
  let damping = cfg_fixed(config, "damping", -1.0F)
  if omega < 0 || omega > 64 * 65536 || damping < 0 || damping > 4 * 65536 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  Ok([
    from.0,
    from.1,
    from.2,
    to.0,
    to.1,
    to.2,
    omega.to_int64(),
    damping.to_int64(),
  ])
}

///|

///|
fn track_noise_keys(
  config : JsObject,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let base = track_base(config, "base", relative)
  let amplitude = js_vec3(js_get(to_js(config), "amplitude"))
  let frequency = cfg_fixed(config, "frequency", 0.0F)
  let octaves = cfg_int(config, "octaves", 0)
  let seed = cfg_int(config, "seed", 1)
  if seed == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  if frequency <= 0 ||
    frequency > 64 * 65536 ||
    octaves < 1 ||
    octaves > 4 ||
    amplitude.x < 0.0F ||
    amplitude.y < 0.0F ||
    amplitude.z < 0.0F {
    return Err(@core.ERR_INVALID_VALUE)
  }
  Ok([
    base.0,
    base.1,
    base.2,
    fixed(amplitude.x).to_int64(),
    fixed(amplitude.y).to_int64(),
    fixed(amplitude.z).to_int64(),
    frequency.to_int64(),
    octaves.to_int64(),
    seed.to_int64(),
    0L,
    0L,
    0L,
  ])
}

///|
fn track_oscillate_keys(
  config : JsObject,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let base = track_base(config, "base", relative)
  let amplitude = js_vec3(js_get(to_js(config), "amplitude"))
  let frequency = cfg_fixed(config, "frequency", 0.0F)
  let phase = cfg_fixed(config, "phase", 0.0F)
  if frequency <= 0 ||
    frequency > 64 * 65536 ||
    amplitude.x < 0.0F ||
    amplitude.y < 0.0F ||
    amplitude.z < 0.0F ||
    phase < -411_775 ||
    phase > 411_775 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  Ok([
    base.0,
    base.1,
    base.2,
    fixed(amplitude.x).to_int64(),
    fixed(amplitude.y).to_int64(),
    fixed(amplitude.z).to_int64(),
    frequency.to_int64(),
    phase.to_int64(),
  ])
}

///|
fn track_rate_keys(
  config : JsObject,
  relative : Bool,
) -> Result[Array[Int64], Int32] {
  let from = track_base(config, "from", relative)
  let list = js_get(to_js(config), "keys")
  if !js_is_array(list) ||
    js_array_length(list) < 1 ||
    js_array_length(list) > @core.MAX_TRACK_KEYS - 1 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let keys : Array[Int64] = [0L, from.0, from.1, from.2]
  for index in 0..<js_array_length(list) {
    let entry = js_array_get(list, index)
    if !js_is_array(entry) || js_array_length(entry) != 4 {
      return Err(@core.ERR_INVALID_VALUE)
    }
    keys.push(js_whole(js_array_get(entry, 0)).to_int64())
    for component in 1..<4 {
      keys.push(
        fixed(js_float_or(js_array_get(entry, component), 0.0F)).to_int64(),
      )
    }
  }
  Ok(keys)
}

///|
fn track_command_for(
  state : EngineState,
  value : JsValue,
) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let id = cfg_int(config, "id", 0)
  if id < 1 || id > asset_tracks(state) {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let property = track_property(
    js_string_or(js_get(to_js(config), "property"), ""),
  )
  if property < 0 {
    return Err(@core.ERR_UNKNOWN_COMMAND)
  }
  let kind = match js_string_or(js_get(to_js(config), "kind"), "keys") {
    "keys" => @core.TRACK_KEYS
    "orbit" => @core.TRACK_ORBIT
    "spring" => @core.TRACK_SPRING
    "noise" => @core.TRACK_NOISE
    "oscillate" => @core.TRACK_OSCILLATE
    "rate" => @core.TRACK_RATE
    "pattern" => @core.TRACK_PATTERN
    "periodicNoise" => @core.TRACK_PERIODIC_NOISE
    _ => return Err(@core.ERR_UNKNOWN_COMMAND)
  }
  let mode = match
    js_string_or(
      js_get(to_js(config), "mode"),
      if kind == @core.TRACK_PATTERN {
        "loop"
      } else {
        "clamp"
      },
    ) {
    "clamp" => @core.TRACK_CLAMP
    "loop" => @core.TRACK_LOOP
    "pingpong" => @core.TRACK_PINGPONG
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  let interp = match js_string_or(js_get(to_js(config), "interp"), "linear") {
    "linear" => @core.TRACK_LINEAR
    "smooth" => @core.TRACK_SMOOTH
    "shortest" => @core.TRACK_SHORTEST
    "slerp" => @core.TRACK_SLERP
    "hold" => @core.TRACK_HOLD
    "ease" => @core.TRACK_EASE
    "spline" => @core.TRACK_SPLINE
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  let relative = js_bool(to_js(config), "relative")
  let key_source = if kind == @core.TRACK_ORBIT {
    track_orbit_keys(config, relative)
  } else if kind == @core.TRACK_SPRING {
    track_spring_keys(config, relative)
  } else if kind == @core.TRACK_NOISE || kind == @core.TRACK_PERIODIC_NOISE {
    track_noise_keys(config, relative)
  } else if kind == @core.TRACK_OSCILLATE {
    track_oscillate_keys(config, relative)
  } else if kind == @core.TRACK_RATE {
    track_rate_keys(config, relative)
  } else if kind == @core.TRACK_PATTERN {
    track_keys(config, property, relative)
  } else {
    track_keys(config, property, relative)
  }
  let keys = match key_source {
    Ok(values) => values
    Err(code) => return Err(code)
  }
  Ok(
    track_command(
      id,
      cfg_int(config, "target", 0),
      property,
      kind,
      mode,
      interp,
      cfg_int(config, "start", 0),
      cfg_int(config, "length", 0),
      cfg_int(config, "offset", 0),
      relative,
      keys,
      js_bool(to_js(config), "angles"),
      track_wrap(config, 0),
      track_wrap(config, 1),
      track_wrap(config, 2),
    ),
  )
}

///|
fn track_wrap(config : JsObject, axis : Int32) -> Int32 {
  let wrap = js_get(to_js(config), "wrap")
  if !js_is_array(wrap) || js_array_length(wrap) != 3 {
    return 0
  }
  fixed(js_float_or(js_array_get(wrap, axis), 0.0F))
}

///|
fn track_vector(view : JsDataView, base : Int32) -> JsObject {
  let object = js_object_new()
  js_set(object, "x", to_js(fixed_point(word(view, base))))
  js_set(object, "y", to_js(fixed_point(word(view, base + 1))))
  js_set(object, "z", to_js(fixed_point(word(view, base + 2))))
  object
}

///|
// the value of a track of 32-bit words: each axis is a low word with its zero
// or its minus one above it, so the axes stand two words apart
fn track_scalar_value(view : JsDataView, base : Int32) -> JsObject {
  let object = js_object_new()
  js_set(object, "x", to_js(fixed_point(word(view, base))))
  js_set(object, "y", to_js(fixed_point(word(view, base + 2))))
  js_set(object, "z", to_js(fixed_point(word(view, base + 4))))
  object
}

///|
// the value of a track of places: each axis its two words, read back as it
// stands in the world
fn track_place_value(view : JsDataView, base : Int32) -> Vec3D {
  Vec3D::{
    x: wide_point(word(view, base), word(view, base + 1)),
    y: wide_point(word(view, base + 2), word(view, base + 3)),
    z: wide_point(word(view, base + 4), word(view, base + 5)),
  }
}

///|
fn track_sample_state(state : EngineState, tick : Int32) -> JsArray {
  let length = wasm_track_samples(state.exports, tick)
  if length <= 0 {
    return js_array_new()
  }
  let view = memory_data_view(
    state.memory,
    wasm_time_address(state.exports),
    length,
  )
  let samples : Array[JsObject] = []
  for index in 0..<word(view, 3) {
    let base = 4 + index * @core.TRACK_SAMPLE_WORDS
    let property = word(view, base + 2)
    let object = js_object_new()
    js_set(object, "id", to_js(word(view, base)))
    js_set(object, "target", to_js(word(view, base + 1)))
    js_set(object, "property", to_js(track_property_name(property)))
    js_set(object, "propertyCode", to_js(property))
    js_set(
      object,
      "kind",
      to_js(
        if word(view, base + 3) == @core.TRACK_ORBIT {
          "orbit"
        } else if word(view, base + 3) == @core.TRACK_SPRING {
          "spring"
        } else if word(view, base + 3) == @core.TRACK_NOISE {
          "noise"
        } else if word(view, base + 3) == @core.TRACK_OSCILLATE {
          "oscillate"
        } else if word(view, base + 3) == @core.TRACK_PERIODIC_NOISE {
          "periodicNoise"
        } else if word(view, base + 3) == @core.TRACK_RATE {
          "rate"
        } else {
          "keys"
        },
      ),
    )
    // a track of places reports its value as the Int64 it is, exact however
    // far it stands; every other track as the 32-bit word it always was
    if track_place_property(property) {
      js_set(object, "value", to_js(track_place_value(view, base + 4)))
    } else {
      js_set(object, "value", to_js(track_scalar_value(view, base + 4)))
    }
    js_set(object, "velocity", to_js(track_vector(view, base + 10)))
    js_set(object, "local", to_js(word(view, base + 13)))
    js_set(object, "loop", to_js(word(view, base + 14)))
    js_set(object, "relative", to_js(word(view, base + 15) == 1))
    samples.push(object)
  }
  js_array_from(samples)
}

///|
fn emitter_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let count = cfg_int(config, "count", 0)
  if count < 1 || count > @core.MAX_PARTICLES {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let seed = cfg_int(config, "seed", 1)
  if seed == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.EMITTER_BYTES)
  put_u8(command, 0, @core.CMD_EMITTER)
  put_i32(command, 1, cfg_int(config, "target", 0))
  put_i32(command, 5, count)
  put_i32(command, 9, cfg_fixed(config, "speed", 0.0F))
  put_i32(command, 13, cfg_fixed(config, "spread", 0.0F))
  put_i32(command, 17, cfg_fixed(config, "tilt", 0.0F))
  put_i32(command, 21, cfg_fixed(config, "gravity", 0.0F))
  put_i32(command, 25, cfg_int(config, "life", 60))
  put_i32(command, 29, cfg_int(config, "period", 60))
  put_i32(command, 33, seed)
  put_i32(command, 37, cfg_fixed(config, "floor", -16.0F))
  put_i32(command, 41, cfg_int(config, "trail", 0))
  put_i32(command, 45, cfg_int(config, "burst", 0))
  put_i32(command, 49, cfg_fixed(config, "stretch", 0.0F))
  put_i32(command, 53, cfg_int(config, "phase", 0))
  let collide_raw = js_get(to_js(config), "collide")
  let collide = if js_is_undefined(collide_raw) || js_is_null(collide_raw) {
    0
  } else if js_bool(to_js(config), "collide") {
    1
  } else {
    0
  }
  put_i32(command, 57, collide)
  put_i32(command, 61, cfg_fixed(config, "restitution", 0.25F))
  put_i32(command, 65, cfg_fixed(config, "friction", 0.25F))
  put_i32(command, 69, cfg_fixed(config, "drag", 0.0F))
  put_i32(command, 73, cfg_fixed(config, "settleSpeed", 0.0625F))
  Ok(command)
}

///|
fn collider_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let kind = match js_string_or(js_get(to_js(config), "kind"), "box") {
    "none" => @core.COLLIDER_NONE
    "box" => @core.COLLIDER_BOX
    "sphere" => @core.COLLIDER_SPHERE
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  let flags = if js_is_undefined(js_get(to_js(config), "isStatic")) ||
    js_is_null(js_get(to_js(config), "isStatic")) {
    0
  } else {
    cfg_int(config, "isStatic", 0)
  }
  if flags < 0 || flags > 1 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.COLLIDER_BYTES)
  put_u8(command, 0, @core.CMD_COLLIDER)
  put_u8(command, 1, kind)
  put_u8(command, 2, flags)
  put_i32(command, 4, cfg_int(config, "target", 0))
  Ok(command)
}

///|
fn physics_rule_name(rule : Int32) -> String {
  match rule {
    @core.PHYS_OVERLAP => "overlap"
    @core.PHYS_FLOATING => "floating"
    @core.PHYS_EMITTER_INSIDE => "emitterInside"
    @core.PHYS_TELEPORT => "teleport"
    _ => "outOfBounds"
  }
}

///|
fn physics_state(state : EngineState) -> JsValue {
  let length = wasm_physics_report(state.exports, -1)
  if length <= 0 {
    return to_js(js_array_new())
  }
  let view = memory_data_view(
    state.memory,
    wasm_physics_address(state.exports),
    length,
  )
  if word(view, 0) != @core.PHYSICS_MAGIC || word(view, 1) != 1 {
    return to_js(js_array_new())
  }
  let findings : Array[JsObject] = []
  for index in 0..<word(view, 2) {
    let base = 3 + index * @core.PHYS_WORDS
    let rule = word(view, base)
    let finding = js_object_new()
    js_set(finding, "rule", to_js(physics_rule_name(rule)))
    js_set(finding, "ruleCode", to_js(rule))
    js_set(finding, "a", to_js(word(view, base + 1)))
    js_set(finding, "b", to_js(word(view, base + 2)))
    js_set(finding, "depth", to_js(fixed_point(word(view, base + 3))))
    js_set(finding, "value", to_js(fixed_point(word(view, base + 4))))
    findings.push(finding)
  }
  to_js(js_array_from(findings))
}

///|
fn register_time(api : JsObject, state : EngineState) -> Unit {
  js_set(api, "checkPhysics", to_js(fn() -> JsValue { physics_state(state) }))
  js_set(
    api,
    "collider",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "collider", value)
      let observation = match collider_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "emitter",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "emitter", value)
      let observation = match emitter_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearEmitter",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearEmitter", js_undefined())
      let command = command_buffer(5)
      put_u8(command, 0, @core.CMD_EMITTER_CLEAR)
      put_i32(command, 1, id)
      let observation = execute_command(state, command)
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "anchor",
    to_js(fn(position : JsValue) -> Observation {
      note_config(state, "anchor", js_undefined())
      let observation = execute_command(
        state,
        anchor_command(js_place(position)),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "track",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "track", value)
      let observation = match track_command_for(state, value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearTrack",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearTrack", js_undefined())
      let observation = execute_command(state, track_clear_command(id))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "renderAt",
    to_js(fn(tick_raw : JsValue) -> JsValue {
      let tick = js_whole(tick_raw)
      let served = Ok(plan_value(state, render_at(state, tick))) catch {
        error => Err(error)
      }
      mark_served(state)
      js_result(served)
    }),
  )
  js_set(
    api,
    "warmSimulation",
    to_js(fn(target_tick_raw : JsValue, budget_value : JsValue) -> JsObject {
      let target_tick = js_whole(target_tick_raw)
      note_config(state, "warmSimulation", js_undefined())
      let budget = js_int_or(budget_value, @core.MAX_SIM_STEPS_PER_CALL)
      let started = performance_now()
      // a budget that is not a whole number is a word outside every range,
      // which the engine would otherwise take for the largest budget there is
      let reached = if budget == outside_every_range {
        @core.ERR_INVALID_VALUE
      } else {
        wasm_warm_simulation(state.exports, target_tick, budget)
      }
      let ms = performance_now() - started
      let result = js_object_new()
      if reached < 0 {
        state.last_code = reached
        sync_last_code(api, state)
        js_set(result, "code", to_js(reached))
        js_set(result, "reachedTick", to_js(0))
        js_set(result, "targetTick", to_js(target_tick))
        js_set(result, "done", to_js(false))
        js_set(result, "steps", to_js(0))
        js_set(
          result,
          "checkpoints",
          to_js(wasm_sim_checkpoints(state.exports)),
        )
        js_set(result, "digestHex", to_js("0000000000000000"))
        js_set(result, "ms", to_js(ms))
        js_set(result, "diagnostics", to_js(diagnostics_for(state, reached)))
        return result
      }
      state.last_code = 0
      sync_last_code(api, state)
      js_set(result, "code", to_js(0))
      js_set(result, "reachedTick", to_js(reached))
      js_set(result, "targetTick", to_js(target_tick))
      js_set(result, "done", to_js(reached >= target_tick))
      js_set(result, "steps", to_js(wasm_sim_last_steps(state.exports)))
      js_set(result, "checkpoints", to_js(wasm_sim_checkpoints(state.exports)))
      js_set(
        result,
        "digestHex",
        to_js(
          hash_hex(
            hash_u64(
              wasm_sim_digest_lo(state.exports),
              wasm_sim_digest_hi(state.exports),
            ),
          ),
        ),
      )
      js_set(result, "ms", to_js(ms))
      js_set(result, "diagnostics", to_js(diagnostics_for(state, 0)))
      result
    }),
  )
  js_set(api, "tick", to_js(fn() -> Int32 { wasm_tick(state.exports) }))
  js_set(
    api,
    "tickRate",
    to_js(fn() -> Int32 { wasm_tick_rate(state.exports) }),
  )
  js_set(
    api,
    "sampleTracks",
    to_js(fn(tick_raw : JsValue) -> JsValue {
      let tick = js_whole(tick_raw)
      to_js(track_sample_state(state, tick))
    }),
  )
}

///|
fn render_at(state : EngineState, tick : Int32) -> RenderPlan raise {
  let manifest = install_manifest(state)
  // the same tick of the same revision evaluates to the same plan: the
  // scatter fields and the particles are not evaluated a second time
  let installation = ensure_installation(state, manifest)
  if state.plan_valid &&
    state.plan_tick == tick &&
    state.plan_revision == state.manifest_revision &&
    state.plan_cache is Some(plan) {
    return plan
  }
  let code = wasm_render_at(state.exports, tick)
  if code == @core.ERR_SIM_BUDGET {
    raise bridge_error(
      "AF206: simulation jump to tick \{tick} exceeds the single-call step budget (\{@core.MAX_SIM_STEPS_PER_CALL}); call warmSimulation first",
    )
  }
  if code < 0 {
    raise bridge_error("Invalid tick: \{tick}")
  }
  let plan = read_plan(state, manifest, installation)
  state.plan_valid = true
  state.plan_tick = tick
  state.plan_revision = state.manifest_revision
  state.plan_cache = Some(plan)
  plan
}
