///|
fn part_ints(values : Array[Int32]) -> JsValue {
  let items : Array[JsValue] = []
  for value in values {
    items.push(to_js(value))
  }
  to_js(js_array_from(items))
}

///|
fn part_upload(
  state : EngineState,
  vertices : Array[Float],
  indices : Array[Int32],
) -> MeshBuildResult {
  if vertices.length() / 8 > asset_mesh_vertices(state) ||
    indices.length() > asset_mesh_indices(state) {
    state.last_code = @core.ERR_CAPACITY
    return mesh_build_failure(@core.ERR_CAPACITY)
  }
  let upload = mesh_upload_state(
    state,
    sculpt_numbers(vertices),
    part_ints(indices),
  )
  if upload.code < 0 {
    state.last_code = upload.code
    return mesh_build_failure(upload.code)
  }
  let info = mesh_info_state(state, upload.id)
  state.last_code = 0
  info
}

///|
fn part_point_at(value : JsValue, index : Int32, axis : Int32) -> Float {
  js_float_or(js_array_get(js_array_get(value, index), axis), 0.0F)
}

///|
fn part_normalise(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let length = (x * x + y * y + z * z).sqrt()
  let divisor = if length == 0.0F { 1.0F } else { length }
  (x / divisor, y / divisor, z / divisor)
}

///|
// a strand: a tube swept along a spine, tapering to its tip. It is the
// generic hair/wire/tendril builder; the spine and the cross-section are the
// parameters, not a chapter's shape.
fn strand_state(state : EngineState, value : JsValue) -> MeshBuildResult {
  let config = config_object(value)
  let spine = js_get(to_js(config), "spine")
  if !js_is_array(spine) {
    state.last_code = @core.ERR_INVALID_VALUE
    return mesh_build_failure(@core.ERR_INVALID_VALUE)
  }
  let points = js_array_length(spine)
  let radius = js_float_or(js_get(to_js(config), "radius"), 0.05F)
  let taper = js_float_or(js_get(to_js(config), "taper"), 0.75F)
  let sides = cfg_int(config, "sides", 6)
  let twist = js_float_or(js_get(to_js(config), "twist"), 0.0F)
  if points < 2 ||
    points > 64 ||
    radius <= 0.0F ||
    radius > 4.0F ||
    taper < 0.0F ||
    taper > 1.0F ||
    sides < 3 ||
    sides > 16 ||
    twist < -16.0F ||
    twist > 16.0F {
    state.last_code = @core.ERR_INVALID_VALUE
    return mesh_build_failure(@core.ERR_INVALID_VALUE)
  }
  if points * sides > asset_mesh_vertices(state) ||
    (points - 1) * sides * 6 > asset_mesh_indices(state) {
    state.last_code = @core.ERR_CAPACITY
    return mesh_build_failure(@core.ERR_CAPACITY)
  }
  let vertices : Array[Float] = []
  for point in 0..<points {
    let x = part_point_at(spine, point, 0)
    let y = part_point_at(spine, point, 1)
    let z = part_point_at(spine, point, 2)
    let previous = if point > 0 { point - 1 } else { 0 }
    let next = if point + 1 < points { point + 1 } else { points - 1 }
    let tx = part_point_at(spine, next, 0) - part_point_at(spine, previous, 0)
    let ty = part_point_at(spine, next, 1) - part_point_at(spine, previous, 1)
    let tz = part_point_at(spine, next, 2) - part_point_at(spine, previous, 2)
    let (ux, uy, uz) = part_normalise(tx, ty, tz)
    let up_x = if uy.abs() > 0.9F { 1.0F } else { 0.0F }
    let up_y = if uy.abs() > 0.9F { 0.0F } else { 1.0F }
    let (nx, ny, nz) = part_normalise(
      uy * 0.0F - uz * up_y,
      uz * up_x - ux * 0.0F,
      ux * up_y - uy * up_x,
    )
    let (bx, by, bz) = part_normalise(
      uy * nz - uz * ny,
      uz * nx - ux * nz,
      ux * ny - uy * nx,
    )
    let t = Float::from_int(point) / Float::from_int(points - 1)
    let ring_radius = radius * (1.0F - taper * t)
    let turn = twist * t
    for side in 0..<sides {
      let angle = 6.2831855F * Float::from_int(side) / Float::from_int(sides) +
        turn
      let cos = @math.cos(angle.to_double())
      let sin = @math.sin(angle.to_double())
      let ox = Float::from_double(cos) * nx + Float::from_double(sin) * bx
      let oy = Float::from_double(cos) * ny + Float::from_double(sin) * by
      let oz = Float::from_double(cos) * nz + Float::from_double(sin) * bz
      vertices.push(x + ox * ring_radius)
      vertices.push(y + oy * ring_radius)
      vertices.push(z + oz * ring_radius)
      vertices.push(ox)
      vertices.push(oy)
      vertices.push(oz)
      vertices.push(Float::from_int(side) / Float::from_int(sides))
      vertices.push(t)
    }
  }
  let indices : Array[Int32] = []
  for point in 0..<(points - 1) {
    for side in 0..<sides {
      let next_side = (side + 1) % sides
      let a = point * sides + side
      let b = point * sides + next_side
      let c = (point + 1) * sides + side
      let d = (point + 1) * sides + next_side
      indices.push(a)
      indices.push(b)
      indices.push(c)
      indices.push(b)
      indices.push(d)
      indices.push(c)
    }
  }
  part_upload(state, vertices, indices)
}

///|
fn drape_normals(vertices : Array[Float], indices : Array[Int32]) -> Unit {
  let count = vertices.length() / 8
  let normals : Array[Float] = []
  for _ in 0..<count {
    normals.push(0.0F)
    normals.push(0.0F)
    normals.push(0.0F)
  }
  for triangle in 0..<(indices.length() / 3) {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    let ax = vertices[c * 8] - vertices[a * 8]
    let ay = vertices[c * 8 + 1] - vertices[a * 8 + 1]
    let az = vertices[c * 8 + 2] - vertices[a * 8 + 2]
    let bx = vertices[b * 8] - vertices[a * 8]
    let by = vertices[b * 8 + 1] - vertices[a * 8 + 1]
    let bz = vertices[b * 8 + 2] - vertices[a * 8 + 2]
    let nx = ay * bz - az * by
    let ny = az * bx - ax * bz
    let nz = ax * by - ay * bx
    for vertex in [a, b, c] {
      normals[vertex * 3] += nx
      normals[vertex * 3 + 1] += ny
      normals[vertex * 3 + 2] += nz
    }
  }
  for vertex in 0..<count {
    let (nx, ny, nz) = part_normalise(
      normals[vertex * 3],
      normals[vertex * 3 + 1],
      normals[vertex * 3 + 2],
    )
    vertices[vertex * 8 + 3] = nx
    vertices[vertex * 8 + 4] = ny
    vertices[vertex * 8 + 5] = nz
  }
}

///|
// a drape: a cloth sheet that sags and folds towards its free edge. The fold
// count, amplitude and sag are the parameters; it is the generic cloth builder.
fn drape_state(state : EngineState, value : JsValue) -> MeshBuildResult {
  let config = config_object(value)
  let width = js_float_or(js_get(to_js(config), "width"), 1.0F)
  let depth = js_float_or(js_get(to_js(config), "depth"), 1.0F)
  let columns = cfg_int(config, "segmentsX", 16)
  let rows = cfg_int(config, "segmentsZ", 16)
  let folds = cfg_int(config, "folds", 4)
  let amplitude = js_float_or(js_get(to_js(config), "amplitude"), 0.1F)
  let sag = js_float_or(js_get(to_js(config), "sag"), 0.1F)
  if width <= 0.0F ||
    width > 16.0F ||
    depth <= 0.0F ||
    depth > 16.0F ||
    columns < 2 ||
    columns > 64 ||
    rows < 2 ||
    rows > 64 ||
    folds < 0 ||
    folds > 16 ||
    amplitude < 0.0F ||
    amplitude > 2.0F ||
    sag < 0.0F ||
    sag > 4.0F {
    state.last_code = @core.ERR_INVALID_VALUE
    return mesh_build_failure(@core.ERR_INVALID_VALUE)
  }
  let vertex_count = (columns + 1) * (rows + 1)
  if vertex_count > asset_mesh_vertices(state) ||
    columns * rows * 6 > asset_mesh_indices(state) {
    state.last_code = @core.ERR_CAPACITY
    return mesh_build_failure(@core.ERR_CAPACITY)
  }
  let vertices : Array[Float] = []
  for row in 0..<=rows {
    let v = Float::from_int(row) / Float::from_int(rows)
    let z = (v - 0.5F) * depth
    for column in 0..<=columns {
      let u = Float::from_int(column) / Float::from_int(columns)
      let x = (u - 0.5F) * width
      let fold = if folds > 0 {
        @math.sin((6.2831855F * Float::from_int(folds) * u).to_double())
      } else {
        0.0
      }
      let y = -sag * v + amplitude * Float::from_double(fold) * v
      vertices.push(x)
      vertices.push(y)
      vertices.push(z)
      vertices.push(0.0F)
      vertices.push(1.0F)
      vertices.push(0.0F)
      vertices.push(u)
      vertices.push(v)
    }
  }
  let indices : Array[Int32] = []
  for row in 0..<rows {
    for column in 0..<columns {
      let a = row * (columns + 1) + column
      let b = a + 1
      let c = a + columns + 1
      let d = c + 1
      indices.push(a)
      indices.push(b)
      indices.push(c)
      indices.push(b)
      indices.push(d)
      indices.push(c)
    }
  }
  drape_normals(vertices, indices)
  part_upload(state, vertices, indices)
}

///|
fn register_part_tools(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "strand",
    to_js(fn(value : JsValue) -> MeshBuildResult {
      note_config(state, "strand", value)
      let result = strand_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "drape",
    to_js(fn(value : JsValue) -> MeshBuildResult {
      note_config(state, "drape", value)
      let result = drape_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}
