///|
fn uv_seam_normal(
  vertices : Array[Float],
  indices : Array[Int32],
  triangle : Int32,
) -> (Float, Float, Float) {
  let a = indices[triangle * 3]
  let b = indices[triangle * 3 + 1]
  let c = indices[triangle * 3 + 2]
  let ax = uv_point(vertices, b, 0) - uv_point(vertices, a, 0)
  let ay = uv_point(vertices, b, 1) - uv_point(vertices, a, 1)
  let az = uv_point(vertices, b, 2) - uv_point(vertices, a, 2)
  let bx = uv_point(vertices, c, 0) - uv_point(vertices, a, 0)
  let by = uv_point(vertices, c, 1) - uv_point(vertices, a, 1)
  let bz = uv_point(vertices, c, 2) - uv_point(vertices, a, 2)
  let (nx, ny, nz) = uv_cross(ax, ay, az, bx, by, bz)
  uv_unit(nx, ny, nz)
}

///|
fn uv_seam_crosses_plane(
  vertices : Array[Float],
  a : Int32,
  b : Int32,
  axis : Int32,
) -> Bool {
  let left = uv_point(vertices, a, axis)
  let right = uv_point(vertices, b, axis)
  (left > 0.0F && right < 0.0F) ||
  (left < 0.0F && right > 0.0F) ||
  (left == 0.0F && right == 0.0F)
}

///|
fn uv_seam_edge(
  vertices : Array[Float],
  normals : Array[Float],
  second : Map[Int64, Int32],
  key : Int64,
  triangle : Int32,
  regions : Array[Int32],
  a : Int32,
  b : Int32,
  cos_threshold : Float,
  angle_active : Bool,
  symmetry : Int32,
) -> Bool {
  let other = match second.get(key) {
    Some(value) => value
    None => -1
  }
  if other < 0 {
    return true
  }
  if regions[triangle] >= 0 || regions[other] >= 0 {
    if regions[triangle] != regions[other] {
      return true
    }
  }
  if angle_active {
    let nx = normals[triangle * 3]
    let ny = normals[triangle * 3 + 1]
    let nz = normals[triangle * 3 + 2]
    let ox = normals[other * 3]
    let oy = normals[other * 3 + 1]
    let oz = normals[other * 3 + 2]
    let dot = nx * ox + ny * oy + nz * oz
    if dot < cos_threshold {
      return true
    }
  }
  if symmetry >= 0 && uv_seam_crosses_plane(vertices, a, b, symmetry) {
    return true
  }
  false
}

///|
fn uv_build_seam_charts(
  vertices : Array[Float],
  indices : Array[Int32],
  vertex_count : Int32,
  triangle_count : Int32,
  angle : Float,
  symmetry : Int32,
  regions : Array[Int32],
  extra : Array[Int64],
) -> (
  Array[Float],
  Array[Int32],
  Array[UvChart],
  Array[Int32],
  Array[Array[Int32]],
) {
  let normals = Array::make(triangle_count * 3, 0.0F)
  for triangle in 0..<triangle_count {
    let (nx, ny, nz) = uv_seam_normal(vertices, indices, triangle)
    normals[triangle * 3] = nx
    normals[triangle * 3 + 1] = ny
    normals[triangle * 3 + 2] = nz
  }
  let first : Map[Int64, Int32] = Map([])
  let second : Map[Int64, Int32] = Map([])
  for triangle in 0..<triangle_count {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      let key = uv_edge_key(pair.0, pair.1)
      match first.get(key) {
        Some(_) =>
          match second.get(key) {
            Some(_) => second[key] = -2
            None => second[key] = triangle
          }
        None => first[key] = triangle
      }
    }
  }
  let angle_active = angle > 0.0F && angle < 180.0F
  let cos_threshold = if angle_active {
    Float::from_double(@core.dcos((angle * 3.1415927F / 180.0F).to_double()))
  } else {
    -2.0F
  }
  // the seams placed by another rule, each an edge of the source mesh
  let placed : Map[Int64, Bool] = Map([])
  for key in extra {
    placed[key] = true
  }
  let parent = Array::make(triangle_count, 0)
  for triangle in 0..<triangle_count {
    parent[triangle] = triangle
  }
  for triangle in 0..<triangle_count {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      let key = uv_edge_key(pair.0, pair.1)
      let seam = uv_seam_edge(
        vertices,
        normals,
        second,
        key,
        triangle,
        regions,
        pair.0,
        pair.1,
        cos_threshold,
        angle_active,
        symmetry,
      )
      if !seam && !placed.contains(key) {
        match second.get(key) {
          Some(other) =>
            if other >= 0 {
              let left = uv_find(parent, triangle)
              let right = uv_find(parent, other)
              if left != right {
                parent[right] = left
              }
            }
          None => ()
        }
      }
    }
  }
  let roots : Array[Int32] = Array::make(triangle_count, -1)
  let chart_faces : Array[Array[Int32]] = []
  for triangle in 0..<triangle_count {
    let root = uv_find(parent, triangle)
    let mut chart = -1
    for index in 0..<chart_faces.length() {
      if roots[index] == root {
        chart = index
      }
    }
    if chart < 0 {
      chart = chart_faces.length()
      roots[chart] = root
      chart_faces.push([])
    }
    chart_faces[chart].push(triangle)
  }
  let new_vertices : Array[Float] = []
  let new_indices : Array[Int32] = []
  let source_map : Array[Int32] = []
  let charts : Array[UvChart] = []
  for chart in 0..<chart_faces.length() {
    let seen : Map[Int32, Int32] = Map([])
    let chart_vertices : Array[Int32] = []
    let chart_triangles : Array[Int32] = []
    for triangle in chart_faces[chart] {
      for corner in 0..<3 {
        let source = indices[triangle * 3 + corner]
        if source < 0 || source >= vertex_count {
          continue
        }
        let slot = match seen.get(source) {
          Some(value) => value
          None => {
            let value = chart_vertices.length()
            seen[source] = value
            let vertex = new_vertices.length() / 8
            chart_vertices.push(vertex)
            for word in 0..<8 {
              new_vertices.push(vertices[source * 8 + word])
            }
            source_map.push(source)
            value
          }
        }
        chart_triangles.push(slot)
        new_indices.push(chart_vertices[slot])
      }
    }
    charts.push(UvChart::{
      vertices: chart_vertices,
      triangles: chart_triangles,
      uv: [],
      area3d: 0.0F,
      area_uv: 0.0F,
      disk: false,
      closed: true,
      conformal: 0.0F,
      max_stretch: 1.0F,
      width: 0.0F,
      height: 0.0F,
      place_x: 0.0F,
      place_y: 0.0F,
    })
  }
  (new_vertices, new_indices, charts, source_map, chart_faces)
}

///|
// `solved` holds the maps of the charts as an earlier pass found them, by their faces: a
// chart whose faces are there is not solved again
fn uv_pack_charts(
  vertices : Array[Float],
  charts : Array[UvChart],
  chart_faces : Array[Array[Int32]],
  margin : Float,
  iterations : Int32,
  solved : Map[Int64, UvMeasure]?,
) -> (Int32, Float, Float, Float, Float, JsArray) {
  let mut rough = 0
  let mut total_area = 0.0F
  let mut weighted_conformal = 0.0F
  let mut weighted_area = 0.0F
  let mut max_stretch = 1.0F
  let mut area_stretch = 1.0F
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    let found = match solved {
      Some(table) => table.get(uv_faces_key(chart_faces[chart_index]))
      None => None
    }
    let (uv, disk) = match found {
      Some(measure) => (measure.uv.copy(), measure.disk)
      None => uv_chart_disk(chart, vertices, iterations)
    }
    let (area3d, area_uv, conformal, stretch, width, height) = uv_normalise(
      chart, vertices, uv,
    )
    charts[chart_index].uv = uv
    charts[chart_index].area3d = area3d
    charts[chart_index].area_uv = area_uv
    charts[chart_index].conformal = conformal
    charts[chart_index].max_stretch = stretch
    charts[chart_index].width = width
    charts[chart_index].height = height
    charts[chart_index].disk = disk
    if !disk {
      rough += 1
    }
    total_area += area3d
    weighted_conformal += conformal * conformal * area3d
    weighted_area += area3d
    if stretch > max_stretch {
      max_stretch = stretch
    }
    // the chart's own map, before the packing scales it: the stretch is relative to the
    // chart and the packing scales every chart alike
    let (chart_stretch, _) = uv_chart_area_stretch(chart, vertices, chart.uv)
    if chart_stretch > area_stretch {
      area_stretch = chart_stretch
    }
  }
  let order : Array[Int32] = []
  for chart in 0..<charts.length() {
    order.push(chart)
  }
  order.sort_by(fn(a : Int32, b : Int32) -> Int32 {
    let left = charts[a]
    let right = charts[b]
    if left.height > right.height {
      -1
    } else if left.height < right.height {
      1
    } else if a < b {
      -1
    } else if a > b {
      1
    } else {
      0
    }
  })
  let available = (1.0F - margin * 2.0F) * (1.0F - margin * 2.0F)
  let mut scale = if total_area > 0.0000001F && available > 0.0F {
    (available * 0.7F / total_area).sqrt()
  } else {
    1.0F
  }
  let gap = margin * 0.5F
  let mut placed = false
  let mut attempts = 0
  while attempts < 24 && !placed {
    let mut x = margin
    let mut y = margin
    let mut shelf = 0.0F
    let mut overflow = false
    for chart_index in order {
      let width = charts[chart_index].width * scale
      let height = charts[chart_index].height * scale
      if width > 1.0F - margin * 2.0F || height > 1.0F - margin * 2.0F {
        overflow = true
        break
      }
      if x + width > 1.0F - margin && x > margin {
        x = margin
        y += shelf + gap
        shelf = 0.0F
      }
      if y + height > 1.0F - margin {
        overflow = true
        break
      }
      charts[chart_index].place_x = x
      charts[chart_index].place_y = y
      x += width + gap
      if height > shelf {
        shelf = height
      }
    }
    if overflow {
      scale *= 0.85F
      attempts += 1
    } else {
      placed = true
    }
  }
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    for slot in 0..<chart.vertices.length() {
      let vertex = chart.vertices[slot]
      vertices[vertex * 8 + 6] = chart.place_x + chart.uv[slot * 2] * scale
      vertices[vertex * 8 + 7] = chart.place_y + chart.uv[slot * 2 + 1] * scale
    }
  }
  let table = js_array_new()
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    let item = js_object_new()
    js_set(item, "index", to_js(chart_index))
    js_set(item, "vertices", to_js(chart.vertices.length()))
    js_set(item, "faces", to_js(chart.triangles.length() / 3))
    js_set(item, "minU", to_js(chart.place_x))
    js_set(item, "minV", to_js(chart.place_y))
    js_set(item, "maxU", to_js(chart.place_x + chart.width * scale))
    js_set(item, "maxV", to_js(chart.place_y + chart.height * scale))
    js_array_push(table, to_js(item))
  }
  let conformal = if weighted_area > 0.0F {
    (weighted_conformal / weighted_area).sqrt()
  } else {
    0.0F
  }
  let utilization = if available > 0.0F {
    total_area * scale * scale / available
  } else {
    0.0F
  }
  (rough, conformal, max_stretch, area_stretch, utilization, table)
}

///|
fn uv_seam_set_charts(
  state : EngineState,
  target_id : Int32,
  charts : Array[UvChart],
) -> Int32 {
  let words : Array[Int32] = []
  let mut face_start = 0
  let mut vertex_start = 0
  for chart in charts {
    let faces = chart.triangles.length() / 3
    let vertices = chart.vertices.length()
    words.push(face_start)
    words.push(faces)
    words.push(vertex_start)
    words.push(vertices)
    face_start += faces
    vertex_start += vertices
  }
  let view = memory_u32(
    state.memory,
    wasm_mesh_address(state.exports),
    words.length(),
  )
  for index in 0..<words.length() {
    u32_set(view, index, words[index].reinterpret_as_uint())
  }
  let code = wasm_mesh_charts_set(state.exports, target_id, words.length())
  if code < 0 {
    return code
  }
  let target = host_mesh_index(state, target_id)
  if target >= 0 {
    let previous = state.host.meshes[target]
    state.host.meshes[target] = MeshResource::{
      ..previous,
      hashHex: mesh_hash_hex(state, target_id),
    }
    state.manifest_revision = -1
    state.plan_valid = false
  }
  0
}

///|
fn uv_seam_copy_bake(
  state : EngineState,
  source_id : Int32,
  target_id : Int32,
  source_map : Array[Int32],
  target_vertex_count : Int32,
  target_index_count : Int32,
) -> Int32 {
  let map_view = memory_u32(
    state.memory,
    wasm_mesh_address(state.exports),
    target_vertex_count,
  )
  for index in 0..<target_vertex_count {
    u32_set(map_view, index, source_map[index].reinterpret_as_uint())
  }
  let code = wasm_mesh_bake_copy(
    state.exports,
    source_id,
    target_id,
    target_vertex_count,
  )
  if code < 0 {
    return code
  }
  let target = host_mesh_index(state, target_id)
  if target >= 0 {
    let previous = state.host.meshes[target]
    let bake = mesh_bake_view(
      state, target_id, target_vertex_count, target_index_count,
    )
    state.host.meshes[target] = MeshResource::{
      ..previous,
      hashHex: mesh_hash_hex(state, target_id),
      bake,
    }
    state.manifest_revision = -1
    state.plan_valid = false
  }
  0
}

///|
fn uv_seam_copy_attributes(
  state : EngineState,
  source_found : Int32,
  target_id : Int32,
  source_map : Array[Int32],
  target_vertex_count : Int32,
) -> Int32 {
  let source = state.host.meshes[source_found]
  let bake = source.bake
  if !js_is_null(bake) && !js_is_undefined(bake) {
    let code = uv_seam_copy_bake(
      state,
      source.id,
      target_id,
      source_map,
      target_vertex_count,
      js_array_length(to_js(state.host.meshes[source_found].indices)),
    )
    if code < 0 {
      return code
    }
  }
  let colours = source.colours
  if !js_is_null(colours) && !js_is_undefined(colours) {
    let map_view = memory_u32(
      state.memory,
      wasm_mesh_address(state.exports),
      target_vertex_count,
    )
    for index in 0..<target_vertex_count {
      u32_set(map_view, index, source_map[index].reinterpret_as_uint())
    }
    let code = wasm_mesh_colours_copy(
      state.exports,
      source.id,
      target_id,
      target_vertex_count,
    )
    if code < 0 {
      return code
    }
    mesh_attributes_refresh(state, target_id)
  }
  let bones = source.bones
  let skin = source.skin
  if !js_is_null(bones) &&
    !js_is_undefined(bones) &&
    !js_is_null(skin) &&
    !js_is_undefined(skin) {
    let skin_list = to_js(skin)
    let source_vertices = state.host.meshes[source_found].vertexCount
    if js_array_length(skin_list) == source_vertices * 2 {
      let indices : Array[Int32] = []
      let weights : Array[Float] = []
      for vertex in 0..<target_vertex_count {
        let from = source_map[vertex]
        let index_word = js_whole(js_array_get(skin_list, from * 2))
        let weight_word = js_whole(js_array_get(skin_list, from * 2 + 1))
        for slot in 0..<4 {
          indices.push((index_word >> (slot * 8)) & 255)
          weights.push(
            Float::from_int((weight_word >> (slot * 8)) & 255) / 255.0F,
          )
        }
      }
      let config = js_object_new()
      js_set(config, "bones", bones)
      js_set(config, "indices", part_ints(indices))
      js_set(config, "weights", sculpt_numbers(weights))
      ignore(mesh_skin_state(state, target_id, config))
      if state.last_code < 0 {
        return state.last_code
      }
    }
  }
  0
}

///|
fn unwrap_seams_state(
  state : EngineState,
  mesh_id : Int32,
  found : Int32,
  angle : Float,
  symmetry_axis : Int32,
  margin : Float,
  iterations : Int32,
  vertices : Array[Float],
  indices : Array[Int32],
  regions : Array[Int32],
  cuts : Array[Int64],
  cut_count : Int32,
  solved : Map[Int64, UvMeasure]?,
) -> JsValue {
  let vertex_count = state.host.meshes[found].vertexCount
  let triangle_count = indices.length() / 3
  if triangle_count == 0 || vertices.length() != vertex_count * 8 {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  let (new_vertices, new_indices, charts, source_map, chart_faces) = uv_build_seam_charts(
    vertices, indices, vertex_count, triangle_count, angle, symmetry_axis, regions,
    cuts,
  )
  if new_vertices.length() / 8 > asset_mesh_vertices(state) ||
    new_indices.length() > asset_mesh_indices(state) {
    state.last_code = @core.ERR_CAPACITY
    return unwrap_failure(state, @core.ERR_CAPACITY)
  }
  let (rough, conformal, max_stretch, area_stretch, utilization, table) = uv_pack_charts(
    new_vertices, charts, chart_faces, margin, iterations, solved,
  )
  let upload = mesh_upload_state(
    state,
    sculpt_numbers(new_vertices),
    part_ints(new_indices),
    js_undefined(),
  )
  state.last_code = upload.code
  if upload.code < 0 {
    return unwrap_failure(state, upload.code)
  }
  let copy_code = uv_seam_copy_attributes(
    state,
    found,
    upload.id,
    source_map,
    new_vertices.length() / 8,
  )
  if copy_code < 0 {
    return unwrap_failure(state, copy_code)
  }
  let charts_code = uv_seam_set_charts(state, upload.id, charts)
  if charts_code < 0 {
    return unwrap_failure(state, charts_code)
  }
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "meshId", to_js(upload.id))
  js_set(result, "sourceMeshId", to_js(mesh_id))
  js_set(result, "hashHex", to_js(mesh_hash_hex(state, upload.id)))
  js_set(result, "charts", to_js(charts.length()))
  js_set(result, "roughCharts", to_js(rough))
  js_set(result, "faces", to_js(new_indices.length() / 3))
  js_set(result, "vertices", to_js(new_vertices.length() / 8))
  js_set(
    result,
    "conformalEnergy",
    to_js(if uv_finite(conformal) { conformal } else { 1.0F }),
  )
  js_set(result, "maxStretch", to_js(max_stretch))
  js_set(result, "areaStretch", to_js(area_stretch))
  js_set(result, "cuts", to_js(cut_count))
  js_set(
    result,
    "utilization",
    to_js(if uv_finite(utilization) { utilization } else { 0.0F }),
  )
  js_set(result, "margin", to_js(margin))
  js_set(result, "iterations", to_js(iterations))
  js_set(result, "chartTable", to_js(table))
  to_js(result)
}

///|
fn uv_charts_state(state : EngineState, value : JsValue) -> JsValue {
  let config = config_object(value)
  let mesh_id = cfg_int(config, "meshId", 0)
  if mesh_id == outside_every_range {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  let found = host_mesh_index(state, mesh_id)
  if found < 0 {
    state.last_code = @core.ERR_NOT_FOUND
    return unwrap_failure(state, @core.ERR_NOT_FOUND)
  }
  let vertex_count = state.host.meshes[found].vertexCount
  let source = to_js(state.host.meshes[found].vertices)
  let vertices : Array[Float] = []
  for index in 0..<js_array_length(source) {
    vertices.push(js_float_or(js_array_get(source, index), 0.0F))
  }
  let index_source = to_js(state.host.meshes[found].indices)
  let indices : Array[Int32] = []
  for index in 0..<js_array_length(index_source) {
    indices.push(js_whole(js_array_get(index_source, index)))
  }
  let triangle_count = indices.length() / 3
  let stored = wasm_mesh_charts_length(state.exports, mesh_id)
  if stored > 0 {
    ignore(wasm_mesh_charts_read(state.exports, mesh_id))
    let view = memory_data_view(
      state.memory,
      wasm_mesh_address(state.exports),
      stored * 4,
    )
    // a face is a chart's when its three corners are: the table gives each chart's
    // vertices, and the faces of a chart the builder stored do not have to stand together
    let chart_count = stored / 4
    let chart_of = Array::make(vertex_count, -1)
    let first_of = Array::make(chart_count, 0)
    for chart_index in 0..<chart_count {
      let first = view_u32(view, chart_index * 16 + 8)
      let count = view_u32(view, chart_index * 16 + 12)
      first_of[chart_index] = first
      for at in first..<(first + count) {
        if at >= 0 && at < vertex_count {
          chart_of[at] = chart_index
        }
      }
    }
    let faces_of : Array[Array[Int32]] = Array::makei(chart_count, fn(_) { [] })
    for face in 0..<(indices.length() / 3) {
      let a = indices[face * 3]
      let b = indices[face * 3 + 1]
      let c = indices[face * 3 + 2]
      if a >= 0 &&
        a < vertex_count &&
        b >= 0 &&
        b < vertex_count &&
        c >= 0 &&
        c < vertex_count &&
        chart_of[a] >= 0 &&
        chart_of[a] == chart_of[b] &&
        chart_of[a] == chart_of[c] {
        // the corners as slots of the chart's own vertices
        faces_of[chart_of[a]].push(a - first_of[chart_of[a]])
        faces_of[chart_of[a]].push(b - first_of[chart_of[a]])
        faces_of[chart_of[a]].push(c - first_of[chart_of[a]])
      }
    }
    let table = js_array_new()
    for chart_index in 0..<chart_count {
      let faces = view_u32(view, chart_index * 16 + 4)
      let vertex = view_u32(view, chart_index * 16 + 8)
      let vertices_in_chart = view_u32(view, chart_index * 16 + 12)
      let mut min_u = 1.0e9F
      let mut min_v = 1.0e9F
      let mut max_u = -1.0e9F
      let mut max_v = -1.0e9F
      for vertex_index in vertex..<(vertex + vertices_in_chart) {
        let u = vertices[vertex_index * 8 + 6]
        let v = vertices[vertex_index * 8 + 7]
        if u < min_u {
          min_u = u
        }
        if v < min_v {
          min_v = v
        }
        if u > max_u {
          max_u = u
        }
        if v > max_v {
          max_v = v
        }
      }
      let item = js_object_new()
      js_set(item, "index", to_js(chart_index))
      js_set(item, "vertices", to_js(vertices_in_chart))
      js_set(item, "faces", to_js(faces))
      js_set(item, "minU", to_js(min_u))
      js_set(item, "minV", to_js(min_v))
      js_set(item, "maxU", to_js(max_u))
      js_set(item, "maxV", to_js(max_v))
      let (stretch, domain) = uv_chart_area_stretch_of(
        UvChart::{
          vertices: Array::makei(vertices_in_chart, fn(slot : Int32) {
            vertex + slot
          }),
          triangles: faces_of[chart_index],
          uv: [],
          area3d: 0.0F,
          area_uv: 0.0F,
          disk: false,
          closed: true,
          conformal: 0.0F,
          max_stretch: 1.0F,
          width: 0.0F,
          height: 0.0F,
          place_x: 0.0F,
          place_y: 0.0F,
        },
        vertices,
      )
      js_set(item, "stretch", to_js(if domain { stretch } else { 0.0F }))
      js_array_push(table, to_js(item))
    }
    let result = js_object_new()
    js_set(result, "code", to_js(0))
    js_set(result, "meshId", to_js(mesh_id))
    js_set(result, "charts", to_js(table))
    return to_js(result)
  }
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  let table = js_array_new()
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    let mut min_u = 1.0e9F
    let mut min_v = 1.0e9F
    let mut max_u = -1.0e9F
    let mut max_v = -1.0e9F
    for slot in 0..<chart.vertices.length() {
      let vertex = chart.vertices[slot]
      let u = vertices[vertex * 8 + 6]
      let v = vertices[vertex * 8 + 7]
      if u < min_u {
        min_u = u
      }
      if v < min_v {
        min_v = v
      }
      if u > max_u {
        max_u = u
      }
      if v > max_v {
        max_v = v
      }
    }
    let item = js_object_new()
    js_set(item, "index", to_js(chart_index))
    js_set(item, "vertices", to_js(chart.vertices.length()))
    js_set(item, "faces", to_js(chart.triangles.length() / 3))
    js_set(item, "minU", to_js(min_u))
    js_set(item, "minV", to_js(min_v))
    js_set(item, "maxU", to_js(max_u))
    js_set(item, "maxV", to_js(max_v))
    let (stretch, domain) = uv_chart_area_stretch_of(chart, vertices)
    js_set(item, "stretch", to_js(if domain { stretch } else { 0.0F }))
    js_array_push(table, to_js(item))
  }
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "meshId", to_js(mesh_id))
  js_set(result, "charts", to_js(table))
  to_js(result)
}

///|
// a chart's worst relative area stretch with the uv every one of its vertices carries, and
// whether the uv square gives it any area
fn uv_chart_area_stretch_of(
  chart : UvChart,
  vertices : Array[Float],
) -> (Float, Bool) {
  let uv = Array::make(chart.vertices.length() * 2, 0.0F)
  for slot in 0..<chart.vertices.length() {
    uv[slot * 2] = vertices[chart.vertices[slot] * 8 + 6]
    uv[slot * 2 + 1] = vertices[chart.vertices[slot] * 8 + 7]
  }
  uv_chart_area_stretch(chart, vertices, uv)
}

///|
// a mesh's worst relative area stretch as installed, over its vertex-connected charts, and
// whether the uv square gives every one of them area
fn uv_mesh_area_stretch(
  vertices : Array[Float],
  indices : Array[Int32],
  vertex_count : Int32,
) -> (Float, Bool) {
  let charts = uv_build_charts(indices, vertex_count, indices.length() / 3)
  let mut worst = 1.0F
  let mut domain = charts.length() > 0
  for chart in charts {
    let (stretch, has_area) = uv_chart_area_stretch_of(chart, vertices)
    if !has_area {
      domain = false
    }
    if stretch > worst {
      worst = stretch
    }
  }
  (worst, domain)
}
