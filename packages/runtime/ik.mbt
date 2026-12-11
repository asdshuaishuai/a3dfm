///|
fn ik_normalise(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let length = (x * x + y * y + z * z).sqrt()
  if length < 0.0000001F {
    (0.0F, 0.0F, 0.0F)
  } else {
    (x / length, y / length, z / length)
  }
}

///|
fn ik_apply_pole(
  px : Array[Float],
  py : Array[Float],
  pz : Array[Float],
  count : Int32,
  target : Vec3F,
  pole : Vec3F,
) -> Unit {
  if count < 3 {
    return
  }
  let root_x = px[0]
  let root_y = py[0]
  let root_z = pz[0]
  let (ax, ay, az) = ik_normalise(
    target.x - root_x,
    target.y - root_y,
    target.z - root_z,
  )
  if ax == 0.0F && ay == 0.0F && az == 0.0F {
    return
  }
  // the pole's part across the root-to-target line: the plane the chain should
  // bend in
  let pvx = pole.x - root_x
  let pvy = pole.y - root_y
  let pvz = pole.z - root_z
  let along = pvx * ax + pvy * ay + pvz * az
  let (rx, ry, rz) = ik_normalise(
    pvx - ax * along,
    pvy - ay * along,
    pvz - az * along,
  )
  if rx == 0.0F && ry == 0.0F && rz == 0.0F {
    return
  }
  for index in 1..<(count - 1) {
    let vx = px[index] - root_x
    let vy = py[index] - root_y
    let vz = pz[index] - root_z
    let axial = vx * ax + vy * ay + vz * az
    let ox = vx - ax * axial
    let oy = vy - ay * axial
    let oz = vz - az * axial
    let radius = (ox * ox + oy * oy + oz * oz).sqrt()
    px[index] = root_x + ax * axial + rx * radius
    py[index] = root_y + ay * axial + ry * radius
    pz[index] = root_z + az * axial + rz * radius
  }
}

///|
fn ik_state(state : EngineState, value : JsValue) -> JsValue {
  let config = config_object(value)
  let bones = js_get(to_js(config), "bones")
  if !js_is_array(bones) ||
    js_array_length(bones) < 2 ||
    js_array_length(bones) > 32 {
    state.last_code = @core.ERR_INVALID_VALUE
    return ik_failure(state, @core.ERR_INVALID_VALUE)
  }
  let target = config_vec3(config, "target", Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.0F,
  })
  let pole_value = js_get(to_js(config), "pole")
  let has_pole = !(js_is_undefined(pole_value) || js_is_null(pole_value))
  let pole = if has_pole {
    js_vec3(pole_value)
  } else {
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  }
  let iterations = cfg_int(config, "iterations", 16)
  if iterations < 1 ||
    iterations > 64 ||
    !target.x.is_finite() ||
    !target.y.is_finite() ||
    !target.z.is_finite() ||
    (
      has_pole &&
      (!pole.x.is_finite() || !pole.y.is_finite() || !pole.z.is_finite())
    ) {
    state.last_code = @core.ERR_INVALID_VALUE
    return ik_failure(state, @core.ERR_INVALID_VALUE)
  }
  let observation = observe_state(state, true)
  let entities = observation.entities
  let count = js_array_length(bones)
  let px : Array[Float] = []
  let py : Array[Float] = []
  let pz : Array[Float] = []
  for index in 0..<count {
    let id = js_whole(js_array_get(bones, index))
    let mut found = false
    for entity_index in 0..<js_array_length(to_js(entities)) {
      let entity = js_array_get(to_js(entities), entity_index)
      if js_int(entity, "id") == id {
        let position = js_get(entity, "position")
        px.push(js_float(position, "x"))
        py.push(js_float(position, "y"))
        pz.push(js_float(position, "z"))
        found = true
        break
      }
    }
    if !found {
      state.last_code = @core.ERR_NOT_FOUND
      return ik_failure(state, @core.ERR_NOT_FOUND)
    }
  }
  let lengths : Array[Float] = []
  let mut total = 0.0F
  for index in 1..<count {
    let dx = px[index] - px[index - 1]
    let dy = py[index] - py[index - 1]
    let dz = pz[index] - pz[index - 1]
    let length = (dx * dx + dy * dy + dz * dz).sqrt()
    if length < 0.00001F {
      state.last_code = @core.ERR_INVALID_VALUE
      return ik_failure(state, @core.ERR_INVALID_VALUE)
    }
    lengths.push(length)
    total += length
  }
  let root_x = px[0]
  let root_y = py[0]
  let root_z = pz[0]
  if has_pole && pole.x.is_finite() && pole.y.is_finite() && pole.z.is_finite() {
    ik_apply_pole(px, py, pz, count, target, pole)
  }
  let reach_x = target.x - root_x
  let reach_y = target.y - root_y
  let reach_z = target.z - root_z
  let reach = (reach_x * reach_x + reach_y * reach_y + reach_z * reach_z).sqrt()
  let mut reachable = true
  let mut residual = 0.0F
  if reach > total {
    reachable = false
    residual = reach - total
    let (ux, uy, uz) = ik_normalise(reach_x, reach_y, reach_z)
    px[0] = root_x
    py[0] = root_y
    pz[0] = root_z
    for index in 1..<count {
      px[index] = px[index - 1] + ux * lengths[index - 1]
      py[index] = py[index - 1] + uy * lengths[index - 1]
      pz[index] = pz[index - 1] + uz * lengths[index - 1]
    }
  } else {
    for _ in 0..<iterations {
      // backward: the tip goes to the target, then every parent keeps its length
      px[count - 1] = target.x
      py[count - 1] = target.y
      pz[count - 1] = target.z
      let mut index = count - 2
      while index >= 0 {
        let dx = px[index] - px[index + 1]
        let dy = py[index] - py[index + 1]
        let dz = pz[index] - pz[index + 1]
        let (ux, uy, uz) = ik_normalise(dx, dy, dz)
        px[index] = px[index + 1] + ux * lengths[index]
        py[index] = py[index + 1] + uy * lengths[index]
        pz[index] = pz[index + 1] + uz * lengths[index]
        index -= 1
      }
      // forward: the root goes back to where it was
      px[0] = root_x
      py[0] = root_y
      pz[0] = root_z
      for index in 1..<count {
        let dx = px[index] - px[index - 1]
        let dy = py[index] - py[index - 1]
        let dz = pz[index] - pz[index - 1]
        let (ux, uy, uz) = ik_normalise(dx, dy, dz)
        px[index] = px[index - 1] + ux * lengths[index - 1]
        py[index] = py[index - 1] + uy * lengths[index - 1]
        pz[index] = pz[index - 1] + uz * lengths[index - 1]
      }
      let dx = px[count - 1] - target.x
      let dy = py[count - 1] - target.y
      let dz = pz[count - 1] - target.z
      residual = (dx * dx + dy * dy + dz * dz).sqrt()
      if residual < 0.0005F {
        break
      }
    }
  }
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "reachable", to_js(reachable))
  js_set(result, "residual", to_js(residual))
  js_set(result, "iterations", to_js(iterations))
  let positions : Array[JsValue] = []
  for index in 0..<count {
    positions.push(
      to_js(
        js_array_from([to_js(px[index]), to_js(py[index]), to_js(pz[index])]),
      ),
    )
  }
  js_set(result, "positions", to_js(js_array_from(positions)))
  to_js(result)
}

///|
fn ik_failure(state : EngineState, code : Int32) -> JsValue {
  let result = js_object_new()
  js_set(result, "code", to_js(code))
  js_set(result, "reachable", to_js(false))
  js_set(result, "residual", to_js(0.0F))
  js_set(result, "iterations", to_js(0))
  js_set(result, "positions", to_js(js_array_new()))
  js_set(result, "diagnostics", to_js(diagnostics_for(state, code)))
  to_js(result)
}

///|
fn register_ik(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "solveIK",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "solveIK", value)
      let result = ik_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "bakeIK",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "bakeIK", value)
      let result = bake_ik_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}

///|
fn bake_ik_state(state : EngineState, value : JsValue) -> JsValue {
  let config = config_object(value)
  let bones = js_get(to_js(config), "bones")
  if !js_is_array(bones) ||
    js_array_length(bones) < 2 ||
    js_array_length(bones) > 32 {
    state.last_code = @core.ERR_INVALID_VALUE
    return ik_failure(state, @core.ERR_INVALID_VALUE)
  }
  let windows = js_get(to_js(config), "windows")
  if !js_is_array(windows) ||
    js_array_length(windows) < 1 ||
    js_array_length(windows) > 64 {
    state.last_code = @core.ERR_INVALID_VALUE
    return ik_failure(state, @core.ERR_INVALID_VALUE)
  }
  let step = cfg_int(config, "step", 1)
  let iterations = cfg_int(config, "iterations", 16)
  let pole_value = js_get(to_js(config), "pole")
  let has_pole = !(js_is_undefined(pole_value) || js_is_null(pole_value))
  let pole = if has_pole {
    js_vec3(pole_value)
  } else {
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  }
  if step < 1 ||
    step > 60 ||
    iterations < 1 ||
    iterations > 64 ||
    (
      has_pole &&
      (!pole.x.is_finite() || !pole.y.is_finite() || !pole.z.is_finite())
    ) {
    state.last_code = @core.ERR_INVALID_VALUE
    return ik_failure(state, @core.ERR_INVALID_VALUE)
  }
  let bone_count = js_array_length(bones)
  let starts : Array[Int32] = []
  let lengths : Array[Int32] = []
  let targets : Array[Vec3F] = []
  for index in 0..<js_array_length(windows) {
    let window = js_array_get(windows, index)
    let start = js_int(window, "start")
    let length = js_int(window, "length")
    if start == outside_every_range ||
      length == outside_every_range ||
      start < 0 ||
      length < 1 ||
      start > @core.MAX_TICK - length {
      state.last_code = @core.ERR_INVALID_VALUE
      return ik_failure(state, @core.ERR_INVALID_VALUE)
    }
    let target = js_vec3(js_get(window, "target"))
    for other in 0..<starts.length() {
      if start <= starts[other] + lengths[other] &&
        starts[other] <= start + length {
        state.last_code = @core.ERR_INVALID_VALUE
        return ik_failure(state, @core.ERR_INVALID_VALUE)
      }
    }
    starts.push(start)
    lengths.push(length)
    let checked = if target.x.is_finite() &&
      target.y.is_finite() &&
      target.z.is_finite() {
      target
    } else {
      Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
    }
    targets.push(checked)
  }
  let samples : Array[JsValue] = []
  let key_values : Array[Array[Float]] = []
  for _ in 0..<bone_count {
    key_values.push([])
  }
  let mut max_tick = 0
  let mut residual_max = 0.0F
  for window in 0..<starts.length() {
    let count = lengths[window]
    let mut offset = 0
    while offset <= count {
      let tick = starts[window] + offset
      let sample_config = js_object_new()
      js_set(sample_config, "bones", bones)
      js_set(
        sample_config,
        "target",
        to_js(
          js_array_from([
            to_js(targets[window].x),
            to_js(targets[window].y),
            to_js(targets[window].z),
          ]),
        ),
      )
      js_set(sample_config, "iterations", to_js(iterations))
      if has_pole {
        js_set(sample_config, "pole", pole_value)
      }
      let solved = ik_state(state, to_js(sample_config))
      if js_int(solved, "code") < 0 {
        return solved
      }
      let positions = js_get(solved, "positions")
      let item = js_object_new()
      js_set(item, "tick", to_js(tick))
      js_set(item, "positions", positions)
      js_set(item, "reachable", to_js(js_bool(solved, "reachable")))
      let residual = js_float(solved, "residual")
      js_set(item, "residual", to_js(residual))
      if residual > residual_max {
        residual_max = residual
      }
      samples.push(to_js(item))
      for bone in 0..<bone_count {
        let point = js_array_get(positions, bone)
        key_values[bone].push(Float::from_int(tick))
        key_values[bone].push(js_float_or(js_array_get(point, 0), 0.0F))
        key_values[bone].push(js_float_or(js_array_get(point, 1), 0.0F))
        key_values[bone].push(js_float_or(js_array_get(point, 2), 0.0F))
      }
      if tick > max_tick {
        max_tick = tick
      }
      offset += step
    }
    // a window whose length is not a multiple of step still ends on its last tick
    if count % step != 0 {
      let tick = starts[window] + count
      let sample_config = js_object_new()
      js_set(sample_config, "bones", bones)
      js_set(
        sample_config,
        "target",
        to_js(
          js_array_from([
            to_js(targets[window].x),
            to_js(targets[window].y),
            to_js(targets[window].z),
          ]),
        ),
      )
      js_set(sample_config, "iterations", to_js(iterations))
      if has_pole {
        js_set(sample_config, "pole", pole_value)
      }
      let solved = ik_state(state, to_js(sample_config))
      let positions = js_get(solved, "positions")
      let item = js_object_new()
      js_set(item, "tick", to_js(tick))
      js_set(item, "positions", positions)
      js_set(item, "reachable", to_js(js_bool(solved, "reachable")))
      let residual = js_float(solved, "residual")
      js_set(item, "residual", to_js(residual))
      if residual > residual_max {
        residual_max = residual
      }
      samples.push(to_js(item))
      for bone in 0..<bone_count {
        let point = js_array_get(positions, bone)
        key_values[bone].push(Float::from_int(tick))
        key_values[bone].push(js_float_or(js_array_get(point, 0), 0.0F))
        key_values[bone].push(js_float_or(js_array_get(point, 1), 0.0F))
        key_values[bone].push(js_float_or(js_array_get(point, 2), 0.0F))
      }
      if tick > max_tick {
        max_tick = tick
      }
    }
  }
  let track_length = if max_tick > 0 { max_tick } else { 1 }
  let tracks = js_array_new()
  for bone in 0..<bone_count {
    let track = js_object_new()
    js_set(track, "target", js_array_get(bones, bone))
    js_set(track, "property", to_js("position"))
    js_set(track, "kind", to_js("keys"))
    js_set(track, "interp", to_js("linear"))
    js_set(track, "mode", to_js("clamp"))
    js_set(track, "length", to_js(track_length))
    let keys = js_array_new()
    let values = key_values[bone]
    for key in 0..<(values.length() / 4) {
      js_array_push(
        keys,
        to_js(
          js_array_from([
            to_js(values[key * 4].to_int()),
            to_js(values[key * 4 + 1]),
            to_js(values[key * 4 + 2]),
            to_js(values[key * 4 + 3]),
          ]),
        ),
      )
    }
    js_set(track, "keys", to_js(keys))
    js_array_push(tracks, to_js(track))
  }
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "samples", to_js(js_array_from(samples)))
  js_set(result, "tracks", to_js(tracks))
  js_set(result, "residualMax", to_js(residual_max))
  to_js(result)
}
