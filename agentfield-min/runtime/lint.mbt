///|
fn absolute(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn mesh_extents(
  state : EngineState,
  mesh_id : Int32,
) -> (Float, Float, Float) raise {
  let manifest = install_manifest(state)
  let mut extents = (1.0F, 1.0F, 1.0F)
  let meshes = to_js(manifest.meshes)
  for index in 0..<js_array_length(meshes) {
    let mesh = js_array_get(meshes, index)
    if js_int(mesh, "id") != mesh_id {
      continue
    }
    let vertices = js_get(mesh, "vertices")
    let count = js_int(mesh, "vertexCount")
    let stride = if count > 0 { js_array_length(vertices) / count } else { 0 }
    let reach = [0.0F, 0.0F, 0.0F]
    if stride >= 3 {
      for vertex in 0..<count {
        for axis in 0..<3 {
          let value : Float = from_js(
            js_array_get(vertices, vertex * stride + axis),
          )
          let magnitude = if value < 0.0F { -value } else { value }
          if magnitude > reach[axis] {
            reach[axis] = magnitude
          }
        }
      }
    }
    extents = (reach[0], reach[1], reach[2])
  }
  extents
}

///|
fn box_half(state : EngineState, draw : JsValue) -> (Float, Float, Float) raise {
  let shape = js_int(draw, "shape")
  if shape == @core.SHAPE_TORUS {
    (1.0F, 0.25F, 1.0F)
  } else if shape == @core.SHAPE_MESH {
    mesh_extents(state, js_int(draw, "meshId"))
  } else {
    (1.0F, 1.0F, 1.0F)
  }
}

///|
fn lint_finding(
  code : String,
  severity : String,
  message : String,
  ids : Array[Int32],
) -> JsObject {
  let object = js_object_new()
  js_set(object, "code", to_js(code))
  js_set(object, "severity", to_js(severity))
  js_set(object, "message", to_js(message))
  let entities : Array[JsValue] = []
  for id in ids {
    entities.push(to_js(id))
  }
  js_set(object, "entities", to_js(js_array_from(entities)))
  object
}

///|
fn lint_scene(state : EngineState) -> JsValue raise {
  let plan = render_plan(state)
  let camera = plan.camera
  let step_x = camera.target.x - camera.position.x
  let step_y = camera.target.y - camera.position.y
  let step_z = camera.target.z - camera.position.z
  let step = (step_x * step_x + step_y * step_y + step_z * step_z).sqrt()
  let step = if step < 0.000001F { 1.0F } else { step }
  let forward_x = step_x / step
  let forward_y = step_y / step
  let forward_z = step_z / step
  let mut right_x = -forward_z
  let mut right_z = forward_x
  let right_length = (right_x * right_x + right_z * right_z).sqrt()
  if right_length < 0.000001F {
    right_x = 1.0F
    right_z = 0.0F
  } else {
    right_x = right_x / right_length
    right_z = right_z / right_length
  }
  let up_x = -right_z * forward_y
  let up_y = right_z * forward_x - right_x * forward_z
  let up_z = right_x * forward_y
  let aspect = Float::from_int(plan.width) / Float::from_int(plan.height)
  let focal = camera.focal
  let draws = to_js(plan.draws)
  let total = js_array_length(draws)
  let inside : Array[Int32] = []
  let unseen : Array[Int32] = []
  let mut visible = 0
  let mut coverage = 0.0F
  let mut nearest = 1.0e9F
  for index in 0..<total {
    let draw = js_array_get(draws, index)
    let model = js_numbers(js_get(draw, "model"))
    let normal = js_numbers(js_get(draw, "normalMatrix"))
    let id = js_int(draw, "id")
    let (half_x, half_y, half_z) = box_half(state, draw)
    let origin_x = model[12] - camera.position.x
    let origin_y = model[13] - camera.position.y
    let origin_z = model[14] - camera.position.z
    let local_x = normal[0] * origin_x +
      normal[1] * origin_y +
      normal[2] * origin_z
    let local_y = normal[3] * origin_x +
      normal[4] * origin_y +
      normal[5] * origin_z
    let local_z = normal[6] * origin_x +
      normal[7] * origin_y +
      normal[8] * origin_z
    let contains = absolute(local_x) <= half_x &&
      absolute(local_y) <= half_y &&
      absolute(local_z) <= half_z
    let mut in_front = 0
    let mut behind = 0
    let mut seen = false
    let mut low_x = 1.0e9F
    let mut high_x = -1.0e9F
    let mut low_y = 1.0e9F
    let mut high_y = -1.0e9F
    for corner in 0..<8 {
      let cx = if (corner & 1) == 0 { -half_x } else { half_x }
      let cy = if (corner & 2) == 0 { -half_y } else { half_y }
      let cz = if (corner & 4) == 0 { -half_z } else { half_z }
      let wx = model[0] * cx + model[4] * cy + model[8] * cz + model[12]
      let wy = model[1] * cx + model[5] * cy + model[9] * cz + model[13]
      let wz = model[2] * cx + model[6] * cy + model[10] * cz + model[14]
      let rel_x = wx - camera.position.x
      let rel_y = wy - camera.position.y
      let rel_z = wz - camera.position.z
      let distance = (rel_x * rel_x + rel_y * rel_y + rel_z * rel_z).sqrt()
      if distance < nearest {
        nearest = distance
      }
      let depth = rel_x * forward_x + rel_y * forward_y + rel_z * forward_z
      if depth <= 0.05F {
        behind += 1
        continue
      }
      in_front += 1
      let ndc_x = (rel_x * right_x + rel_z * right_z) * focal / (aspect * depth)
      let ndc_y = (rel_x * up_x + rel_y * up_y + rel_z * up_z) * focal / depth
      if ndc_x < low_x {
        low_x = ndc_x
      }
      if ndc_x > high_x {
        high_x = ndc_x
      }
      if ndc_y < low_y {
        low_y = ndc_y
      }
      if ndc_y > high_y {
        high_y = ndc_y
      }
      if absolute(ndc_x) <= 1.0F && absolute(ndc_y) <= 1.0F {
        seen = true
      }
    }
    let depth = origin_x * forward_x +
      origin_y * forward_y +
      origin_z * forward_z
    let in_view = contains ||
      seen ||
      (behind > 0 && in_front > 0 && depth > 0.0F)
    if contains {
      inside.push(id)
    }
    if !in_view {
      unseen.push(id)
      continue
    }
    visible = visible + 1
    if contains || (behind > 0 && in_front > 0) {
      coverage += 1.0F
    } else {
      let span_x = (if high_x > 1.0F { 1.0F } else { high_x }) -
        (if low_x < -1.0F { -1.0F } else { low_x })
      let span_y = (if high_y > 1.0F { 1.0F } else { high_y }) -
        (if low_y < -1.0F { -1.0F } else { low_y })
      let share = span_x * span_y / 4.0F
      coverage += if share < 0.0F { 0.0F } else { share }
    }
  }
  if coverage > 1.0F {
    coverage = 1.0F
  }
  let findings : Array[JsObject] = []
  if total == 0 {
    findings.push(
      lint_finding("AF311", "error", "the scene has nothing to draw", []),
    )
  }
  if inside.length() > 0 {
    findings.push(
      lint_finding(
        "AF312", "warning", "the camera sits inside these entities: move the camera or shrink them",
        inside,
      ),
    )
  }
  if total > 0 && visible == 0 {
    findings.push(
      lint_finding(
        "AF314",
        "error",
        "nothing is in view: point the camera at the entities, or move them in front of it",
        [],
      ),
    )
  } else if unseen.length() > 0 {
    findings.push(
      lint_finding(
        "AF313", "warning", "these entities are outside the camera frustum", unseen,
      ),
    )
  }
  if visible > 0 && coverage < 0.02F {
    findings.push(
      lint_finding(
        "AF315",
        "warning",
        "the scene covers under 2% of the frame: move the camera closer or raise the focal length",
        [],
      ),
    )
  }
  if visible > 0 && nearest < 0.2F && coverage > 0.5F {
    findings.push(
      lint_finding(
        "AF316",
        "warning",
        "the camera is too close: an entity fills more than half of the frame from under 0.2 units away",
        [],
      ),
    )
  }
  let report = js_object_new()
  js_set(report, "findings", to_js(js_array_from(findings)))
  js_set(report, "entities", to_js(total))
  js_set(report, "inView", to_js(visible))
  js_set(report, "coverage", to_js(coverage))
  js_set(report, "nearest", to_js(nearest))
  to_js(report)
}

///|
fn register_authoring(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "apiSchema",
    to_js(fn() -> JsArray {
      let entries : Array[JsObject] = []
      for entry in api_schema() {
        entries.push(schema_object(entry))
      }
      js_array_from(entries)
    }),
  )
  js_set(
    api,
    "diagnosticCodes",
    to_js(fn() -> JsArray { diagnostics_schema() }),
  )
  js_set(
    api,
    "lint",
    to_js(fn() -> JsValue {
      js_result(Ok(lint_scene(state)) catch { error => Err(error) })
    }),
  )
}
