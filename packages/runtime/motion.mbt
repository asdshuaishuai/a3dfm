///|
fn motion_half_height(draw : JsValue) -> Float {
  let shape = js_int(draw, "shape")
  let vertical = if shape == @core.SHAPE_TORUS { 0.25F } else { 1.0F }
  vertical * js_float(js_get(draw, "scale"), "y")
}

///|
fn motion_ground_findings(
  draws : JsArray,
  tick : Int32,
  contact : Float,
) -> (JsArray, JsArray) {
  let penetrations = js_array_new()
  let slides = js_array_new()
  for index in 0..<js_array_length(to_js(draws)) {
    let draw = js_array_get(to_js(draws), index)
    let id = js_int(draw, "id")
    let position = js_get(draw, "position")
    let bottom = js_float(position, "y") - motion_half_height(draw)
    if bottom < -0.01F {
      let item = js_object_new()
      js_set(item, "id", to_js(id))
      js_set(item, "tick", to_js(tick))
      js_set(item, "depth", to_js(-bottom))
      js_array_push(penetrations, to_js(item))
    }
    if bottom.abs() <= contact {
      let item = js_object_new()
      js_set(item, "id", to_js(id))
      js_set(item, "tick", to_js(tick))
      js_set(item, "contact", to_js(bottom))
      js_array_push(slides, to_js(item))
    }
  }
  (penetrations, slides)
}

///|
fn motion_report_state(state : EngineState, value : JsValue) -> JsValue {
  let config = if js_is_undefined(value) || js_is_null(value) {
    js_object_new()
  } else {
    from_js(value)
  }
  let current = observe_state(state, true).tick
  let tick = js_int_or(js_get(to_js(config), "tick"), current)
  if tick < 0 || tick >= @core.MAX_TICK {
    let result = js_object_new()
    js_set(result, "code", to_js(@core.ERR_INVALID_VALUE))
    return to_js(result)
  }
  let before = render_at(state, tick) catch {
    error => {
      let result = js_object_new()
      js_set(result, "code", to_js(@core.ERR_INVALID_VALUE))
      js_set(result, "error", to_js(error.to_string()))
      return to_js(result)
    }
  }
  let next = render_at(state, tick + 1) catch {
    error => {
      let result = js_object_new()
      js_set(result, "code", to_js(@core.ERR_INVALID_VALUE))
      js_set(result, "error", to_js(error.to_string()))
      return to_js(result)
    }
  }
  let first = plan_draws(state, before)
  let second = plan_draws(state, next)
  let (penetrations, contact) = motion_ground_findings(first, tick, 0.03F)
  let slides = js_array_new()
  let by_id : Array[Int32] = []
  for index in 0..<js_array_length(to_js(contact)) {
    by_id.push(js_int(js_array_get(to_js(contact), index), "id"))
  }
  for index in 0..<js_array_length(to_js(second)) {
    let draw = js_array_get(to_js(second), index)
    let id = js_int(draw, "id")
    if !by_id.contains(id) {
      continue
    }
    let mut previous = js_null()
    for first_index in 0..<js_array_length(to_js(first)) {
      let candidate = js_array_get(to_js(first), first_index)
      if js_int(candidate, "id") == id {
        previous = candidate
      }
    }
    if js_is_null(previous) {
      continue
    }
    let here = js_get(previous, "position")
    let there = js_get(draw, "position")
    let dx = js_float(there, "x") - js_float(here, "x")
    let dz = js_float(there, "z") - js_float(here, "z")
    let slide = (dx * dx + dz * dz).sqrt()
    if slide > 0.005F {
      let item = js_object_new()
      js_set(item, "id", to_js(id))
      js_set(item, "tick", to_js(tick))
      js_set(item, "slide", to_js(slide))
      js_array_push(slides, to_js(item))
    }
  }
  // leave the engine on the tick it was on before the report
  ignore(
    render_at(state, current) catch {
      _error => {
        state.plan_valid = false
        before
      }
    },
  )
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "tick", to_js(tick))
  js_set(result, "penetrations", to_js(penetrations))
  js_set(result, "slides", to_js(slides))
  js_set(result, "contact", to_js(contact))
  to_js(result)
}
