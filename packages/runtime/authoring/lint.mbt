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
  manifest : InstallManifest,
  mesh_id : Int32,
) -> (Float, Float, Float) {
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
pub fn entity_box_half(
  manifest : InstallManifest,
  draw : JsValue,
) -> (Float, Float, Float) {
  let shape = js_int(draw, "shape")
  if shape == @core.SHAPE_TORUS {
    (1.0F, 0.25F, 1.0F)
  } else if shape == @core.SHAPE_MESH {
    mesh_extents(manifest, js_int(draw, "meshId"))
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
pub fn lint_scene(
  manifest : InstallManifest,
  plan : RenderPlan,
  draws : JsArray,
  culled : JsArray,
  asset_budget : Int32,
  readiness : JsArray,
  readiness_requested : Bool,
) -> JsValue {
  let camera = plan.camera
  // the plan's arithmetic is in Float: the camera comes back to it once
  let camera_x = Float::from_double(plan.camera.position.x)
  let camera_y = Float::from_double(plan.camera.position.y)
  let camera_z = Float::from_double(plan.camera.position.z)
  let step_x = Float::from_double(plan.camera.target.x) - camera_x
  let step_y = Float::from_double(plan.camera.target.y) - camera_y
  let step_z = Float::from_double(plan.camera.target.z) - camera_z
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
  // the plan says the same of every entity, whether the frame draws it or
  // leaves it out: lint reads both spans and judges the frame by one rule
  let both : Array[JsValue] = []
  for span in [to_js(draws), to_js(culled)] {
    for index in 0..<js_array_length(span) {
      both.push(js_array_get(span, index))
    }
  }
  let draws = to_js(js_array_from(both))
  let total = js_array_length(draws)
  let inside : Array[Int32] = []
  let unseen : Array[Int32] = []
  let mut visible = 0
  let mut coverage = 0.0F
  let mut nearest = 1.0e9F
  let structure = plan.spaceTime
  let has_structure = !js_is_null(structure) && !js_is_undefined(structure)
  let structure_id = if has_structure { js_int(structure, "id") } else { 0 }
  let mut carrier_drawn = false
  for index in 0..<total {
    let draw = js_array_get(draws, index)
    let model = js_numbers(js_get(draw, "model"))
    let normal = js_numbers(js_get(draw, "normalMatrix"))
    let id = js_int(draw, "id")
    if id == structure_id {
      carrier_drawn = true
    }
    let (half_x, half_y, half_z) = entity_box_half(manifest, draw)
    let origin_x = model[12] - camera_x
    let origin_y = model[13] - camera_y
    let origin_z = model[14] - camera_z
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
      let rel_x = wx - camera_x
      let rel_y = wy - camera_y
      let rel_z = wz - camera_z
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

  // a structure is not a draw, but it is what the frame shows: its matter sizes it
  let entities = if has_structure { total + 1 } else { total }
  if has_structure {
    let centre = js_get(structure, "position")
    let rel_x = js_float(centre, "x") - camera_x
    let rel_y = js_float(centre, "y") - camera_y
    let rel_z = js_float(centre, "z") - camera_z
    let distance = (rel_x * rel_x + rel_y * rel_y + rel_z * rel_z).sqrt()
    let depth = rel_x * forward_x + rel_y * forward_y + rel_z * forward_z
    let radius = js_float(structure, "radius")
    let gap = distance - radius
    if gap < nearest {
      nearest = if gap < 0.0F { 0.0F } else { gap }
    }
    if depth > 0.0F {
      visible = visible + 1
      let matter = plan.celestial
      let reach = if !js_is_null(matter) && !js_is_undefined(matter) {
        radius * js_float(matter, "outer")
      } else {
        js_float(structure, "extent")
      }
      let half = reach * focal / (aspect * depth)
      let span = if half > 1.0F { 1.0F } else { half }
      coverage += span * span
    }
  }
  if coverage > 1.0F {
    coverage = 1.0F
  }
  let findings : Array[JsObject] = []
  if entities == 0 {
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
  if entities > 0 && visible == 0 {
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
  if carrier_drawn {
    findings.push(
      lint_finding(
        "AF317",
        "warning",
        "the carrier of the space-time structure is drawn as a body: hide it with opacityMode hidden unless it is one",
        [structure_id],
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
  let vertex_limit = @core.budget_mesh_vertices(asset_budget)
  let index_limit = @core.budget_mesh_indices(asset_budget)
  let meshes = to_js(manifest.meshes)
  for mesh_index in 0..<js_array_length(meshes) {
    let mesh = js_array_get(meshes, mesh_index)
    let mesh_id = js_int(mesh, "id")
    let vertex_count = js_int(mesh, "vertexCount")
    let index_count = js_int(mesh, "indexCount")
    if vertex_count > vertex_limit || index_count > index_limit {
      let users : Array[Int32] = []
      for draw in both {
        if js_int(draw, "meshId") == mesh_id {
          users.push(js_int(draw, "id"))
        }
      }
      findings.push(
        lint_finding(
          "AF318",
          "warning",
          "mesh \{mesh_id} has \{vertex_count} vertices and \{index_count} indices; the \{@core.budget_name(asset_budget)} tier holds \{vertex_limit} vertices and \{index_limit} indices: release it or declare a larger assetBudget",
          users,
        ),
      )
    }
  }
  if readiness_requested {
    for index in 0..<js_array_length(to_js(readiness)) {
      let entry = js_array_get(to_js(readiness), index)
      if js_string(entry, "status") == "missing" {
        findings.push(
          lint_finding(
            "AF319",
            "warning",
            "readiness \{js_string(entry, "ruler")}: \{js_string(entry, "detail")}",
            [],
          ),
        )
      }
    }
  }
  let report = js_object_new()
  js_set(report, "findings", to_js(js_array_from(findings)))
  js_set(report, "readiness", to_js(readiness))
  js_set(report, "entities", to_js(entities))
  js_set(report, "inView", to_js(visible))
  js_set(report, "coverage", to_js(coverage))
  js_set(report, "nearest", to_js(nearest))
  to_js(report)
}

///|
pub fn api_schema_objects() -> JsArray {
  let entries : Array[JsObject] = []
  for entry in api_schema() {
    entries.push(schema_object(entry))
  }
  js_array_from(entries)
}
