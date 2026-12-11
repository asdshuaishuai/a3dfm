///|
priv struct MotionBox {
  min_x : Float
  min_y : Float
  min_z : Float
  max_x : Float
  max_y : Float
  max_z : Float
}

///|
fn motion_half_height(draw : JsValue) -> Float {
  let shape = js_int(draw, "shape")
  let vertical = if shape == @core.SHAPE_TORUS { 0.25F } else { 1.0F }
  vertical * js_float(js_get(draw, "scale"), "y")
}

///|
fn motion_mesh_boxes(manifest : InstallManifest) -> Map[Int32, MotionBox] {
  let boxes : Map[Int32, MotionBox] = Map([])
  let meshes = to_js(manifest.meshes)
  for index in 0..<js_array_length(meshes) {
    let mesh = js_array_get(meshes, index)
    let count = js_int(mesh, "vertexCount")
    let vertices = js_get(mesh, "vertices")
    let stride = if count > 0 { js_array_length(vertices) / count } else { 0 }
    if count > 0 && stride >= 3 {
      let mut min_x = 1_000_000_000.0F
      let mut min_y = 1_000_000_000.0F
      let mut min_z = 1_000_000_000.0F
      let mut max_x = -1_000_000_000.0F
      let mut max_y = -1_000_000_000.0F
      let mut max_z = -1_000_000_000.0F
      for vertex in 0..<count {
        let x : Float = from_js(js_array_get(vertices, vertex * stride))
        let y : Float = from_js(js_array_get(vertices, vertex * stride + 1))
        let z : Float = from_js(js_array_get(vertices, vertex * stride + 2))
        if x < min_x {
          min_x = x
        }
        if y < min_y {
          min_y = y
        }
        if z < min_z {
          min_z = z
        }
        if x > max_x {
          max_x = x
        }
        if y > max_y {
          max_y = y
        }
        if z > max_z {
          max_z = z
        }
      }
      boxes.set(js_int(mesh, "id"), MotionBox::{
        min_x,
        min_y,
        min_z,
        max_x,
        max_y,
        max_z,
      })
    }
  }
  boxes
}

///|
fn motion_model_bottom(
  value : JsValue,
  box : MotionBox,
  origin_y : Float,
) -> Float {
  let model = js_get(value, "model")
  if js_array_length(model) < 16 {
    return origin_y +
      js_float(js_get(value, "position"), "y") -
      motion_half_height(value)
  }
  let m1 = js_float_or(js_array_get(model, 1), 0.0F)
  let m5 = js_float_or(js_array_get(model, 5), 0.0F)
  let m9 = js_float_or(js_array_get(model, 9), 0.0F)
  let m13 = js_float_or(js_array_get(model, 13), 0.0F)
  let centre_x = (box.min_x + box.max_x) * 0.5F
  let centre_y = (box.min_y + box.max_y) * 0.5F
  let centre_z = (box.min_z + box.max_z) * 0.5F
  let half_x = (box.max_x - box.min_x) * 0.5F
  let half_y = (box.max_y - box.min_y) * 0.5F
  let half_z = (box.max_z - box.min_z) * 0.5F
  let centre = m1 * centre_x + m5 * centre_y + m9 * centre_z + m13
  let half = m1.abs() * half_x + m5.abs() * half_y + m9.abs() * half_z
  origin_y + centre - half
}

///|
fn motion_bottom(
  draw : JsValue,
  origin_y : Float,
  boxes : Map[Int32, MotionBox],
) -> Float {
  if js_int(draw, "shape") == @core.SHAPE_MESH {
    match boxes.get(js_int(draw, "meshId")) {
      Some(box) => motion_model_bottom(draw, box, origin_y)
      None =>
        origin_y +
        js_float(js_get(draw, "position"), "y") -
        motion_half_height(draw)
    }
  } else {
    origin_y +
    js_float(js_get(draw, "position"), "y") -
    motion_half_height(draw)
  }
}

///|
fn motion_bone_ids(state : EngineState) -> Array[Int32] {
  let ids : Array[Int32] = []
  state.skeletons.each(fn(_id : Int32, skeleton : Skeleton) -> Unit {
    for bone in skeleton.bones {
      if !ids.contains(bone.id) {
        ids.push(bone.id)
      }
    }
  })
  ids
}

///|
fn motion_entities(state : EngineState, plan : RenderPlan) -> JsArray {
  let draws = plan_draws(state, plan)
  let bones = motion_bone_ids(state)
  if bones.length() == 0 {
    return draws
  }
  let visible : Array[Int32] = []
  for index in 0..<js_array_length(to_js(draws)) {
    visible.push(js_int(js_array_get(to_js(draws), index), "id"))
  }
  let mut missing = false
  for id in bones {
    if !visible.contains(id) && !missing {
      missing = true
    }
  }
  if !missing {
    return draws
  }
  let entities : Array[JsValue] = []
  for index in 0..<js_array_length(to_js(draws)) {
    entities.push(js_array_get(to_js(draws), index))
  }
  match evaluated_readout(state, plan.tick, plan.snapshotHash) {
    Some(view) => {
      let total = wasm_evaluated_length(state.exports) / 4 / ENTITY_WORDS
      for index in 0..<total {
        let at = index * ENTITY_WORDS
        let id = word(view, at + @core.ENT_ID)
        if bones.contains(id) && !visible.contains(id) {
          entities.push(to_js(read_entity(view, at, world_position=false)))
        }
      }
    }
    None => ()
  }
  js_array_from(entities)
}

///|
fn motion_ground_findings(
  draws : JsArray,
  tick : Int32,
  contact : Float,
  origin_y : Float,
  boxes : Map[Int32, MotionBox],
) -> (JsArray, JsArray) {
  let penetrations = js_array_new()
  let slides = js_array_new()
  for index in 0..<js_array_length(to_js(draws)) {
    let draw = js_array_get(to_js(draws), index)
    let id = js_int(draw, "id")
    let bottom = motion_bottom(draw, origin_y, boxes)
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
  let first = motion_entities(state, before)
  let next = render_at(state, tick + 1) catch {
    error => {
      let result = js_object_new()
      js_set(result, "code", to_js(@core.ERR_INVALID_VALUE))
      js_set(result, "error", to_js(error.to_string()))
      return to_js(result)
    }
  }
  let second = motion_entities(state, next)
  let boxes = match state.manifest {
    Some(manifest) => motion_mesh_boxes(manifest)
    None => Map([])
  }
  let first_origin_y = Float::from_double(before.origin.y)
  let (penetrations, contact) = motion_ground_findings(
    first, tick, 0.03F, first_origin_y, boxes,
  )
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
    let dx = Float::from_double(next.origin.x) -
      Float::from_double(before.origin.x) +
      (js_float(there, "x") - js_float(here, "x"))
    let dz = Float::from_double(next.origin.z) -
      Float::from_double(before.origin.z) +
      (js_float(there, "z") - js_float(here, "z"))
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
