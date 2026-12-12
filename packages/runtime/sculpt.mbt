///|
fn sculpt_numbers(value : Array[Float]) -> JsValue {
  let items : Array[JsValue] = []
  for item in value {
    items.push(to_js(item))
  }
  to_js(js_array_from(items))
}

///|
fn sculpt_dot(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
) -> Float {
  ax * bx + ay * by + az * bz
}

///|
fn sculpt_brush_valid(brush : String) -> Bool {
  brush == "raise" ||
  brush == "flatten" ||
  brush == "gather" ||
  brush == "smooth" ||
  brush == "crease" ||
  brush == "clamp"
}

///|
fn sculpt_state(state : EngineState, value : JsValue) -> JsValue {
  let config = config_object(value)
  let mesh_id = cfg_int(config, "meshId", 0)
  if mesh_id == outside_every_range {
    state.last_code = @core.ERR_INVALID_VALUE
    return sculpt_failure(state, @core.ERR_INVALID_VALUE)
  }
  let found = host_mesh_index(state, mesh_id)
  if found < 0 {
    state.last_code = @core.ERR_NOT_FOUND
    return sculpt_failure(state, @core.ERR_NOT_FOUND)
  }
  let brush = js_string_or(js_get(to_js(config), "brush"), "raise")
  if !sculpt_brush_valid(brush) {
    state.last_code = @core.ERR_INVALID_VALUE
    return sculpt_failure(state, @core.ERR_INVALID_VALUE)
  }
  let centre = config_vec3(config, "centre", Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.0F,
  })
  let radius = js_float_or(js_get(to_js(config), "radius"), 0.0F)
  let strength = js_float_or(js_get(to_js(config), "strength"), 0.0F)
  let falloff = js_float_or(js_get(to_js(config), "falloff"), 2.0F)
  if radius <= 0.0F || radius > 16.0F || falloff < 0.25F || falloff > 8.0F {
    state.last_code = @core.ERR_INVALID_VALUE
    return sculpt_failure(state, @core.ERR_INVALID_VALUE)
  }
  let vertex_count = state.host.meshes[found].vertexCount
  let source = to_js(state.host.meshes[found].vertices)
  let vertices : Array[Float] = []
  for index in 0..<js_array_length(source) {
    vertices.push(js_float_or(js_array_get(source, index), 0.0F))
  }
  let index_source = to_js(state.host.meshes[found].indices)
  let triangles = js_array_length(index_source) / 3
  let indices : Array[Int32] = []
  for index in 0..<js_array_length(index_source) {
    indices.push(js_whole(js_array_get(index_source, index)))
  }
  let neighbours : Array[Array[Int32]] = []
  for _ in 0..<vertex_count {
    neighbours.push([])
  }
  for triangle in 0..<triangles {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    neighbours[a].push(b)
    neighbours[b].push(a)
    neighbours[b].push(c)
    neighbours[c].push(b)
    neighbours[c].push(a)
    neighbours[a].push(c)
  }
  let direction_value = js_get(to_js(config), "direction")
  let has_direction = !(js_is_undefined(direction_value) ||
    js_is_null(direction_value))
  let direction = if has_direction {
    config_vec3(config, "direction", Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, })
  } else {
    Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }
  }
  let mask_value = js_get(to_js(config), "mask")
  let has_mask = !(js_is_undefined(mask_value) || js_is_null(mask_value))
  let mask : Array[Float] = []
  if has_mask {
    if !js_is_array(mask_value) || js_array_length(mask_value) != vertex_count {
      state.last_code = @core.ERR_INVALID_VALUE
      return sculpt_failure(state, @core.ERR_INVALID_VALUE)
    }
    for index in 0..<vertex_count {
      mask.push(js_float_or(js_array_get(mask_value, index), 0.0F))
    }
  }
  let mut moved = 0
  for vertex in 0..<vertex_count {
    let base = vertex * 8
    let px = vertices[base]
    let py = vertices[base + 1]
    let pz = vertices[base + 2]
    let dx = px - centre.x
    let dy = py - centre.y
    let dz = pz - centre.z
    let distance = (dx * dx + dy * dy + dz * dz).sqrt()
    if distance >= radius {
      continue
    }
    let mut weight = @math.powf(1.0F - distance / radius, falloff)
    if has_mask {
      weight *= mask[vertex]
    }
    if weight <= 0.0F {
      continue
    }
    let normal_x = if has_direction { direction.x } else { vertices[base + 3] }
    let normal_y = if has_direction { direction.y } else { vertices[base + 4] }
    let normal_z = if has_direction { direction.z } else { vertices[base + 5] }
    let length = (normal_x * normal_x +
    normal_y * normal_y +
    normal_z * normal_z).sqrt()
    let divisor = if length == 0.0F { 1.0F } else { length }
    let nx = normal_x / divisor
    let ny = normal_y / divisor
    let nz = normal_z / divisor
    if brush == "raise" || brush == "crease" {
      let amount = if brush == "crease" { weight * weight } else { weight }
      vertices[base] = px + nx * strength * amount
      vertices[base + 1] = py + ny * strength * amount
      vertices[base + 2] = pz + nz * strength * amount
    } else if brush == "flatten" || brush == "clamp" {
      let plane = sculpt_dot(
        centre.x - px,
        centre.y - py,
        centre.z - pz,
        nx,
        ny,
        nz,
      )
      let amount = plane *
        weight *
        (if strength > 1.0F { 1.0F } else { strength })
      vertices[base] = px + nx * amount
      vertices[base + 1] = py + ny * amount
      vertices[base + 2] = pz + nz * amount
    } else if brush == "gather" {
      let tx = centre.x - px
      let ty = centre.y - py
      let tz = centre.z - pz
      let along = sculpt_dot(tx, ty, tz, nx, ny, nz)
      let gx = tx - nx * along
      let gy = ty - ny * along
      let gz = tz - nz * along
      vertices[base] = px +
        gx * weight * (if strength > 1.0F { 1.0F } else { strength })
      vertices[base + 1] = py +
        gy * weight * (if strength > 1.0F { 1.0F } else { strength })
      vertices[base + 2] = pz +
        gz * weight * (if strength > 1.0F { 1.0F } else { strength })
    } else if brush == "smooth" {
      let list = neighbours[vertex]
      if list.length() > 0 {
        let mut sx = 0.0F
        let mut sy = 0.0F
        let mut sz = 0.0F
        for other in list {
          sx += vertices[other * 8]
          sy += vertices[other * 8 + 1]
          sz += vertices[other * 8 + 2]
        }
        let n = Float::from_int(list.length())
        let amount = if strength * weight > 1.0F {
          1.0F
        } else {
          strength * weight
        }
        vertices[base] = px + (sx / n - px) * amount
        vertices[base + 1] = py + (sy / n - py) * amount
        vertices[base + 2] = pz + (sz / n - pz) * amount
      }
    }
    moved += 1
  }
  // the normals of the moved mesh are recomputed from its triangles
  let normals : Array[Float] = []
  for _ in 0..<vertex_count {
    normals.push(0.0F)
    normals.push(0.0F)
    normals.push(0.0F)
  }
  for triangle in 0..<triangles {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    let ax = vertices[b * 8] - vertices[a * 8]
    let ay = vertices[b * 8 + 1] - vertices[a * 8 + 1]
    let az = vertices[b * 8 + 2] - vertices[a * 8 + 2]
    let bx = vertices[c * 8] - vertices[a * 8]
    let by = vertices[c * 8 + 1] - vertices[a * 8 + 1]
    let bz = vertices[c * 8 + 2] - vertices[a * 8 + 2]
    let cx = ay * bz - az * by
    let cy = az * bx - ax * bz
    let cz = ax * by - ay * bx
    for vertex in [a, b, c] {
      normals[vertex * 3] += cx
      normals[vertex * 3 + 1] += cy
      normals[vertex * 3 + 2] += cz
    }
  }
  for vertex in 0..<vertex_count {
    let nx = normals[vertex * 3]
    let ny = normals[vertex * 3 + 1]
    let nz = normals[vertex * 3 + 2]
    let length = (nx * nx + ny * ny + nz * nz).sqrt()
    let divisor = if length == 0.0F { 1.0F } else { length }
    vertices[vertex * 8 + 3] = nx / divisor
    vertices[vertex * 8 + 4] = ny / divisor
    vertices[vertex * 8 + 5] = nz / divisor
  }
  let code = mesh_update_state(state, mesh_id, sculpt_numbers(vertices))
  state.last_code = code
  if code < 0 {
    return sculpt_failure(state, code)
  }
  let info = mesh_info_state(state, mesh_id)
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "meshId", to_js(mesh_id))
  js_set(result, "hashHex", to_js(info.hashHex))
  js_set(result, "vertices", to_js(vertex_count))
  js_set(result, "moved", to_js(moved))
  to_js(result)
}

///|
fn sculpt_failure(state : EngineState, code : Int32) -> JsValue {
  let result = js_object_new()
  js_set(result, "code", to_js(code))
  js_set(result, "meshId", to_js(0))
  js_set(result, "hashHex", to_js("0000000000000000"))
  js_set(result, "vertices", to_js(0))
  js_set(result, "moved", to_js(0))
  js_set(result, "diagnostics", to_js(diagnostics_for(state, code)))
  to_js(result)
}

///|
fn register_sculpt(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "sculpt",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "sculpt", value)
      let result = sculpt_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}
