///|
priv struct UvChart {
  vertices : Array[Int32]
  triangles : Array[Int32]
  mut uv : Array[Float]
  mut area3d : Float
  mut area_uv : Float
  mut disk : Bool
  mut closed : Bool
  mut conformal : Float
  mut max_stretch : Float
  mut width : Float
  mut height : Float
  mut place_x : Float
  mut place_y : Float
}

///|
fn uv_dot(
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
fn uv_cross(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
) -> (Float, Float, Float) {
  (ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
}

///|
fn uv_unit(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let length = (x * x + y * y + z * z).sqrt()
  if length < 0.0000001F {
    (0.0F, 0.0F, 0.0F)
  } else {
    (x / length, y / length, z / length)
  }
}

///|
fn uv_finite(value : Float) -> Bool {
  value == value &&
  value < 100000000000000000000.0F &&
  value > -100000000000000000000.0F
}

///|
fn uv_edge_key(a : Int32, b : Int32) -> Int64 {
  let low = if a < b { a } else { b }
  let high = if a < b { b } else { a }
  (low.to_int64() << 32) | high.to_int64()
}

///|
fn uv_find(parent : Array[Int32], start : Int32) -> Int32 {
  let mut index = start
  while parent[index] != index {
    parent[index] = parent[parent[index]]
    index = parent[index]
  }
  index
}

///|
fn uv_union(parent : Array[Int32], a : Int32, b : Int32) -> Unit {
  let left = uv_find(parent, a)
  let right = uv_find(parent, b)
  if left != right {
    parent[right] = left
  }
}

///|
fn uv_point(vertices : Array[Float], index : Int32, axis : Int32) -> Float {
  vertices[index * 8 + axis]
}

///|
fn uv_build_charts(
  indices : Array[Int32],
  vertex_count : Int32,
  triangle_count : Int32,
) -> Array[UvChart] {
  let used = Array::make(vertex_count, false)
  for corner in 0..<(triangle_count * 3) {
    let vertex = indices[corner]
    if vertex >= 0 && vertex < vertex_count {
      used[vertex] = true
    }
  }
  let parent = Array::make(vertex_count, 0)
  for vertex in 0..<vertex_count {
    parent[vertex] = vertex
  }
  for triangle in 0..<triangle_count {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    if a >= 0 &&
      a < vertex_count &&
      b >= 0 &&
      b < vertex_count &&
      c >= 0 &&
      c < vertex_count {
      uv_union(parent, a, b)
      uv_union(parent, b, c)
    }
  }
  let root_chart = Array::make(vertex_count, -1)
  let chart_vertices : Array[Array[Int32]] = []
  let chart_of = Array::make(vertex_count, -1)
  for vertex in 0..<vertex_count {
    if !used[vertex] {
      continue
    }
    let root = uv_find(parent, vertex)
    if root_chart[root] < 0 {
      root_chart[root] = chart_vertices.length()
      chart_vertices.push([])
    }
    let chart = root_chart[root]
    chart_of[vertex] = chart
    chart_vertices[chart].push(vertex)
  }
  let chart_triangles : Array[Array[Int32]] = []
  for _ in 0..<chart_vertices.length() {
    chart_triangles.push([])
  }
  let local_of = Array::make(vertex_count, -1)
  for chart in 0..<chart_vertices.length() {
    for slot in 0..<chart_vertices[chart].length() {
      local_of[chart_vertices[chart][slot]] = slot
    }
  }
  for triangle in 0..<triangle_count {
    let a = indices[triangle * 3]
    let b = indices[triangle * 3 + 1]
    let c = indices[triangle * 3 + 2]
    if a < 0 ||
      a >= vertex_count ||
      b < 0 ||
      b >= vertex_count ||
      c < 0 ||
      c >= vertex_count {
      continue
    }
    let chart = chart_of[a]
    if chart < 0 || chart_of[b] != chart || chart_of[c] != chart {
      continue
    }
    chart_triangles[chart].push(local_of[a])
    chart_triangles[chart].push(local_of[b])
    chart_triangles[chart].push(local_of[c])
  }
  let charts : Array[UvChart] = []
  for chart in 0..<chart_vertices.length() {
    charts.push(UvChart::{
      vertices: chart_vertices[chart],
      triangles: chart_triangles[chart],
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
  charts
}

///|
fn uv_chart_edges(chart : UvChart) -> (Int32, Int32, Array[Bool]) {
  let counts : Map[Int64, Int32] = Map([])
  let mut edge_count = 0
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      let key = uv_edge_key(pair.0, pair.1)
      match counts.get(key) {
        Some(count) => counts[key] = count + 1
        None => {
          counts[key] = 1
          edge_count += 1
        }
      }
    }
  }
  let boundary = Array::make(chart.vertices.length(), false)
  let mut boundary_edges = 0
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    for pair in [(a, b), (b, c), (c, a)] {
      let key = uv_edge_key(pair.0, pair.1)
      match counts.get(key) {
        Some(count) =>
          if count == 1 {
            boundary_edges += 1
            boundary[pair.0] = true
            boundary[pair.1] = true
          }
        None => ()
      }
    }
  }
  (edge_count, boundary_edges, boundary)
}

///|
fn uv_boundary_pins(
  chart : UvChart,
  vertices : Array[Float],
  boundary : Array[Bool],
) -> (Int32, Int32) {
  let boundary_vertices : Array[Int32] = []
  for slot in 0..<chart.vertices.length() {
    if boundary[slot] {
      boundary_vertices.push(slot)
    }
  }
  if boundary_vertices.length() < 2 {
    return (-1, -1)
  }
  let mut centre_x = 0.0F
  let mut centre_y = 0.0F
  let mut centre_z = 0.0F
  for slot in boundary_vertices {
    let global = chart.vertices[slot]
    centre_x += uv_point(vertices, global, 0)
    centre_y += uv_point(vertices, global, 1)
    centre_z += uv_point(vertices, global, 2)
  }
  let count = Float::from_int(boundary_vertices.length())
  centre_x /= count
  centre_y /= count
  centre_z /= count
  let mut pin = boundary_vertices[0]
  let mut best = -1.0F
  for slot in boundary_vertices {
    let global = chart.vertices[slot]
    let dx = uv_point(vertices, global, 0) - centre_x
    let dy = uv_point(vertices, global, 1) - centre_y
    let dz = uv_point(vertices, global, 2) - centre_z
    let distance = dx * dx + dy * dy + dz * dz
    if distance > best {
      best = distance
      pin = slot
    }
  }
  let pin0 = pin
  let start_x = uv_point(vertices, chart.vertices[pin0], 0)
  let start_y = uv_point(vertices, chart.vertices[pin0], 1)
  let start_z = uv_point(vertices, chart.vertices[pin0], 2)
  let mut far = pin0
  best = -1.0F
  for slot in boundary_vertices {
    let global = chart.vertices[slot]
    let dx = uv_point(vertices, global, 0) - start_x
    let dy = uv_point(vertices, global, 1) - start_y
    let dz = uv_point(vertices, global, 2) - start_z
    let distance = dx * dx + dy * dy + dz * dz
    if distance > best {
      best = distance
      far = slot
    }
  }
  (pin0, far)
}

///|
fn uv_chart_plane(
  chart : UvChart,
  vertices : Array[Float],
) -> (Float, Float, Float, Float, Float, Float) {
  let mut nx = 0.0F
  let mut ny = 0.0F
  let mut nz = 0.0F
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.vertices[chart.triangles[triangle * 3]]
    let b = chart.vertices[chart.triangles[triangle * 3 + 1]]
    let c = chart.vertices[chart.triangles[triangle * 3 + 2]]
    let ax = uv_point(vertices, b, 0) - uv_point(vertices, a, 0)
    let ay = uv_point(vertices, b, 1) - uv_point(vertices, a, 1)
    let az = uv_point(vertices, b, 2) - uv_point(vertices, a, 2)
    let bx = uv_point(vertices, c, 0) - uv_point(vertices, a, 0)
    let by = uv_point(vertices, c, 1) - uv_point(vertices, a, 1)
    let bz = uv_point(vertices, c, 2) - uv_point(vertices, a, 2)
    let (cx, cy, cz) = uv_cross(ax, ay, az, bx, by, bz)
    nx += cx
    ny += cy
    nz += cz
  }
  let (ux, uy, uz) = uv_unit(nx, ny, nz)
  let axis_x = if ux.abs() < 0.9F { 1.0F } else { 0.0F }
  let axis_y = if ux.abs() < 0.9F { 0.0F } else { 1.0F }
  let (tx, ty, tz) = uv_cross(ux, uy, uz, axis_x, axis_y, 0.0F)
  let (ex, ey, ez) = uv_unit(tx, ty, tz)
  let (fx, fy, fz) = uv_cross(ux, uy, uz, ex, ey, ez)
  (ex, ey, ez, fx, fy, fz)
}

///|
fn uv_project_chart(chart : UvChart, vertices : Array[Float]) -> Array[Float] {
  let (ex, ey, ez, fx, fy, fz) = uv_chart_plane(chart, vertices)
  let uv = Array::make(chart.vertices.length() * 2, 0.0F)
  for slot in 0..<chart.vertices.length() {
    let global = chart.vertices[slot]
    let px = uv_point(vertices, global, 0)
    let py = uv_point(vertices, global, 1)
    let pz = uv_point(vertices, global, 2)
    uv[slot * 2] = uv_dot(px, py, pz, ex, ey, ez)
    uv[slot * 2 + 1] = uv_dot(px, py, pz, fx, fy, fz)
  }
  uv
}

///|
fn uv_triangle_frame(
  vertices : Array[Float],
  chart : UvChart,
  a : Int32,
  b : Int32,
  c : Int32,
) -> (Float, Float, Float, Float, Float, Float) {
  let ga = chart.vertices[a]
  let gb = chart.vertices[b]
  let gc = chart.vertices[c]
  let ax = uv_point(vertices, gb, 0) - uv_point(vertices, ga, 0)
  let ay = uv_point(vertices, gb, 1) - uv_point(vertices, ga, 1)
  let az = uv_point(vertices, gb, 2) - uv_point(vertices, ga, 2)
  let length = (ax * ax + ay * ay + az * az).sqrt()
  if length < 0.0000001F {
    return (0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F)
  }
  let bx = uv_point(vertices, gc, 0) - uv_point(vertices, ga, 0)
  let by = uv_point(vertices, gc, 1) - uv_point(vertices, ga, 1)
  let bz = uv_point(vertices, gc, 2) - uv_point(vertices, ga, 2)
  let (nx, ny, nz) = uv_cross(ax, ay, az, bx, by, bz)
  let (tx, ty, tz) = uv_unit(nx, ny, nz)
  let ex_x = ax / length
  let ex_y = ay / length
  let ex_z = az / length
  let ey_x = ty * ex_z - tz * ex_y
  let ey_y = tz * ex_x - tx * ex_z
  let ey_z = tx * ex_y - ty * ex_x
  let qcx = uv_dot(bx, by, bz, ex_x, ex_y, ex_z)
  let qcy = uv_dot(bx, by, bz, ey_x, ey_y, ey_z)
  let centre_x = (length + qcx) / 3.0F
  let centre_y = qcy / 3.0F
  (
    -centre_x,
    -centre_y,
    length - centre_x,
    -centre_y,
    qcx - centre_x,
    qcy - centre_y,
  )
}

///|
fn uv_chart_areas(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> (Float, Float) {
  let mut area3d = 0.0F
  let mut area_uv = 0.0F
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let ga = chart.vertices[a]
    let gb = chart.vertices[b]
    let gc = chart.vertices[c]
    let ax = uv_point(vertices, gb, 0) - uv_point(vertices, ga, 0)
    let ay = uv_point(vertices, gb, 1) - uv_point(vertices, ga, 1)
    let az = uv_point(vertices, gb, 2) - uv_point(vertices, ga, 2)
    let bx = uv_point(vertices, gc, 0) - uv_point(vertices, ga, 0)
    let by = uv_point(vertices, gc, 1) - uv_point(vertices, ga, 1)
    let bz = uv_point(vertices, gc, 2) - uv_point(vertices, ga, 2)
    let (cx, cy, cz) = uv_cross(ax, ay, az, bx, by, bz)
    area3d += (cx * cx + cy * cy + cz * cz).sqrt() * 0.5F
    let ux = uv[b * 2] - uv[a * 2]
    let uy = uv[b * 2 + 1] - uv[a * 2 + 1]
    let vx = uv[c * 2] - uv[a * 2]
    let vy = uv[c * 2 + 1] - uv[a * 2 + 1]
    area_uv += (ux * vy - uy * vx).abs() * 0.5F
  }
  (area3d, area_uv)
}

///|
fn uv_chart_quality(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> (Float, Float) {
  let mut weighted = 0.0F
  let mut total = 0.0F
  let mut stretch = 1.0F
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let (qax, qay, qbx, qby, qcx, qcy) = uv_triangle_frame(
      vertices, chart, a, b, c,
    )
    let sum_q = qax * qax +
      qay * qay +
      qbx * qbx +
      qby * qby +
      qcx * qcx +
      qcy * qcy
    if sum_q < 0.0000000001F {
      continue
    }
    let ux0 = uv[a * 2]
    let uy0 = uv[a * 2 + 1]
    let ux1 = uv[b * 2]
    let uy1 = uv[b * 2 + 1]
    let ux2 = uv[c * 2]
    let uy2 = uv[c * 2 + 1]
    let mean_x = (ux0 + ux1 + ux2) / 3.0F
    let mean_y = (uy0 + uy1 + uy2) / 3.0F
    let total_t = (ux0 - mean_x) * (ux0 - mean_x) +
      (uy0 - mean_y) * (uy0 - mean_y) +
      (ux1 - mean_x) * (ux1 - mean_x) +
      (uy1 - mean_y) * (uy1 - mean_y) +
      (ux2 - mean_x) * (ux2 - mean_x) +
      (uy2 - mean_y) * (uy2 - mean_y)
    if total_t < 0.0000000001F {
      continue
    }
    let dot_a = ux0 * qax +
      uy0 * qay +
      ux1 * qbx +
      uy1 * qby +
      ux2 * qcx +
      uy2 * qcy
    let dot_b = -ux0 * qay +
      uy0 * qax -
      ux1 * qby +
      uy1 * qbx -
      ux2 * qcy +
      uy2 * qcx
    let mut residual = 0.0F
    let corners = [
      (qax, qay, ux0, uy0),
      (qbx, qby, ux1, uy1),
      (qcx, qcy, ux2, uy2),
    ]
    for corner in corners {
      let px = mean_x + (dot_a * corner.0 - dot_b * corner.1) / sum_q
      let py = mean_y + (dot_a * corner.1 + dot_b * corner.0) / sum_q
      residual += (corner.2 - px) * (corner.2 - px) +
        (corner.3 - py) * (corner.3 - py)
    }
    let triangle_area = uv_triangle_area(vertices, chart, a, b, c)
    weighted += triangle_area * (residual / total_t)
    total += triangle_area
    let lab = ((qbx - qax) * (qbx - qax) + (qby - qay) * (qby - qay)).sqrt()
    let lbc = ((qcx - qbx) * (qcx - qbx) + (qcy - qby) * (qcy - qby)).sqrt()
    let lca = ((qax - qcx) * (qax - qcx) + (qay - qcy) * (qay - qcy)).sqrt()
    let uab = ((ux1 - ux0) * (ux1 - ux0) + (uy1 - uy0) * (uy1 - uy0)).sqrt()
    let ubc = ((ux2 - ux1) * (ux2 - ux1) + (uy2 - uy1) * (uy2 - uy1)).sqrt()
    let uca = ((ux0 - ux2) * (ux0 - ux2) + (uy0 - uy2) * (uy0 - uy2)).sqrt()
    let r_ab = uab / lab
    let r_bc = ubc / lbc
    let r_ca = uca / lca
    let mut low = r_ab
    let mut high = r_ab
    if r_bc < low {
      low = r_bc
    }
    if r_bc > high {
      high = r_bc
    }
    if r_ca < low {
      low = r_ca
    }
    if r_ca > high {
      high = r_ca
    }
    if low > 0.0000001F {
      let ratio = high / low
      if ratio > stretch {
        stretch = ratio
      }
    }
  }
  if total <= 0.0F {
    return (0.0F, stretch)
  }
  let value = (weighted / total).sqrt()
  (if uv_finite(value) { value } else { 1.0F }, stretch)
}

///|
fn uv_triangle_area(
  vertices : Array[Float],
  chart : UvChart,
  a : Int32,
  b : Int32,
  c : Int32,
) -> Float {
  let ga = chart.vertices[a]
  let gb = chart.vertices[b]
  let gc = chart.vertices[c]
  let ax = uv_point(vertices, gb, 0) - uv_point(vertices, ga, 0)
  let ay = uv_point(vertices, gb, 1) - uv_point(vertices, ga, 1)
  let az = uv_point(vertices, gb, 2) - uv_point(vertices, ga, 2)
  let bx = uv_point(vertices, gc, 0) - uv_point(vertices, ga, 0)
  let by = uv_point(vertices, gc, 1) - uv_point(vertices, ga, 1)
  let bz = uv_point(vertices, gc, 2) - uv_point(vertices, ga, 2)
  let (nx, ny, nz) = uv_cross(ax, ay, az, bx, by, bz)
  (nx * nx + ny * ny + nz * nz).sqrt() * 0.5F
}

///|
// the worst relative area stretch a chart is read at: a collapsed or vanishing face
const UV_STRETCH_CAP : Float = 10000.0F

///|
// the cuts a budget may place when the config does not say, and the most it may name
const UV_DEFAULT_CUTS : Int32 = 12

///|
const UV_MAX_CUTS : Int32 = 32

///|
// the relative area stretch of every face of a chart, from any map of it: a face's uv area
// over its 3d area, against the chart's mean of the same. 1 is the mean, a face stretched or
// compressed twofold reads 2 either way, a face without area on the surface reads 1, and one
// collapsed in the map reads the cap. A chart the map gives no area to reads 1 throughout, and
// is told apart by uv_chart_area_stretch
fn uv_chart_face_stretch(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> Array[Float] {
  let count = chart.triangles.length() / 3
  let stretch = Array::make(count, 1.0F)
  let solid = Array::make(count, 0.0F)
  let flat = Array::make(count, 0.0F)
  let mut area3d = 0.0F
  let mut area_uv = 0.0F
  for triangle in 0..<count {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    solid[triangle] = uv_triangle_area(vertices, chart, a, b, c)
    let ux = uv[b * 2] - uv[a * 2]
    let uy = uv[b * 2 + 1] - uv[a * 2 + 1]
    let vx = uv[c * 2] - uv[a * 2]
    let vy = uv[c * 2 + 1] - uv[a * 2 + 1]
    flat[triangle] = (ux * vy - uy * vx).abs() * 0.5F
    area3d += solid[triangle]
    area_uv += flat[triangle]
  }
  if area3d <= 0.0000000001F || area_uv <= 0.0000000001F {
    return stretch
  }
  let mean = area_uv / area3d
  for triangle in 0..<count {
    if solid[triangle] <= 0.0000000001F {
      continue
    }
    if flat[triangle] <= 0.0000000001F {
      stretch[triangle] = UV_STRETCH_CAP
      continue
    }
    let ratio = flat[triangle] / solid[triangle] / mean
    let value = if ratio < 1.0F { 1.0F / ratio } else { ratio }
    stretch[triangle] = if value < UV_STRETCH_CAP {
      value
    } else {
      UV_STRETCH_CAP
    }
  }
  stretch
}

///|
// eight directions round a circle
let uv_turnings : Array[(Float, Float)] = [
  (1.0F, 0.0F),
  (0.70710678F, 0.70710678F),
  (0.0F, 1.0F),
  (-0.70710678F, 0.70710678F),
  (-1.0F, 0.0F),
  (-0.70710678F, -0.70710678F),
  (0.0F, -1.0F),
  (0.70710678F, -0.70710678F),
]

///|
// The conformal map of a disk is fixed by its two pins up to a Möbius transformation of
// the plane, and which one the pins happen to pick decides where the area distortion
// gathers: one half of a sphere has read 5.3 and the other 83. So among the map as solved
// and its inversions about points outside it — a disc is taken to a disc, nothing folds
// through infinity — the one which stretches the least is kept; a trial which turns a face
// over is not one of them. The pins stay where they are, so the seam is undisturbed
fn uv_mobius_best(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> Array[Float] {
  let count = chart.vertices.length()
  let mut min_u = uv[0]
  let mut max_u = uv[0]
  let mut min_v = uv[1]
  let mut max_v = uv[1]
  for slot in 0..<count {
    let u = uv[slot * 2]
    let v = uv[slot * 2 + 1]
    if u < min_u {
      min_u = u
    }
    if u > max_u {
      max_u = u
    }
    if v < min_v {
      min_v = v
    }
    if v > max_v {
      max_v = v
    }
  }
  let centre_u = (min_u + max_u) * 0.5F
  let centre_v = (min_v + max_v) * 0.5F
  // half the diagonal of the map's box: the whole map lies within this circle
  let wide = max_u - min_u
  let high = max_v - min_v
  let radius = (wide * wide + high * high).sqrt() * 0.5F
  let (solved_stretch, has_area) = uv_chart_area_stretch(chart, vertices, uv)
  let mut best_stretch = solved_stretch
  let mut best = uv
  if !has_area || radius <= 0.0F {
    return best
  }
  let trial = Array::make(count * 2, 0.0F)
  // the points the map is inverted about: eight directions, each at five reaches beyond
  // the circle
  for turning in uv_turnings {
    for reach in [1.3F, 1.8F, 2.6F, 4.0F, 6.5F] {
      let about_u = centre_u + turning.0 * radius * reach
      let about_v = centre_v + turning.1 * radius * reach
      for slot in 0..<count {
        let dx = uv[slot * 2] - about_u
        let dy = uv[slot * 2 + 1] - about_v
        let squared = dx * dx + dy * dy
        trial[slot * 2] = dx / squared
        trial[slot * 2 + 1] = -dy / squared
      }
      if uv_chart_turns(chart, uv, trial) {
        continue
      }
      let (stretch, area) = uv_chart_area_stretch(chart, vertices, trial)
      if area && stretch < best_stretch * 0.999F {
        best_stretch = stretch
        best = trial.copy()
      }
    }
  }
  best
}

///|
// whether a map turns any face over which the one before it did not
fn uv_chart_turns(
  chart : UvChart,
  before : Array[Float],
  after : Array[Float],
) -> Bool {
  for triangle in 0..<(chart.triangles.length() / 3) {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let old = (before[b * 2] - before[a * 2]) *
      (before[c * 2 + 1] - before[a * 2 + 1]) -
      (before[b * 2 + 1] - before[a * 2 + 1]) * (before[c * 2] - before[a * 2])
    let new = (after[b * 2] - after[a * 2]) *
      (after[c * 2 + 1] - after[a * 2 + 1]) -
      (after[b * 2 + 1] - after[a * 2 + 1]) * (after[c * 2] - after[a * 2])
    if (old > 0.0F && new <= 0.0F) || (old < 0.0F && new >= 0.0F) {
      return true
    }
  }
  false
}

///|
// the worst relative area stretch of a chart, and whether the map gives it any area at all
fn uv_chart_area_stretch(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> (Float, Bool) {
  let (area3d, area_uv) = uv_chart_areas(chart, vertices, uv)
  if area3d <= 0.0000000001F || area_uv <= 0.0000000001F {
    return (1.0F, false)
  }
  let stretch = uv_chart_face_stretch(chart, vertices, uv)
  let mut worst = 1.0F
  for triangle in 0..<stretch.length() {
    if stretch[triangle] > worst {
      worst = stretch[triangle]
    }
  }
  (worst, true)
}

///|
fn uv_apply(
  chart : UvChart,
  frames : Array[Float],
  weights : Array[Float],
  valid : Array[Bool],
  source : Array[Float],
  target : Array[Float],
) -> Unit {
  for index in 0..<target.length() {
    target[index] = 0.0F
  }
  for triangle in 0..<(chart.triangles.length() / 3) {
    if !valid[triangle] {
      continue
    }
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let ux0 = source[a * 2]
    let uy0 = source[a * 2 + 1]
    let ux1 = source[b * 2]
    let uy1 = source[b * 2 + 1]
    let ux2 = source[c * 2]
    let uy2 = source[c * 2 + 1]
    let mean_x = (ux0 + ux1 + ux2) / 3.0F
    let mean_y = (uy0 + uy1 + uy2) / 3.0F
    let qax = frames[triangle * 6]
    let qay = frames[triangle * 6 + 1]
    let qbx = frames[triangle * 6 + 2]
    let qby = frames[triangle * 6 + 3]
    let qcx = frames[triangle * 6 + 4]
    let qcy = frames[triangle * 6 + 5]
    let sum_q = qax * qax +
      qay * qay +
      qbx * qbx +
      qby * qby +
      qcx * qcx +
      qcy * qcy
    if sum_q < 0.0000000001F {
      continue
    }
    let dot_a = ux0 * qax +
      uy0 * qay +
      ux1 * qbx +
      uy1 * qby +
      ux2 * qcx +
      uy2 * qcy
    let dot_b = -ux0 * qay +
      uy0 * qax -
      ux1 * qby +
      uy1 * qbx -
      ux2 * qcy +
      uy2 * qcx
    let weight = weights[triangle]
    let corners = [
      (a, qax, qay, ux0, uy0),
      (b, qbx, qby, ux1, uy1),
      (c, qcx, qcy, ux2, uy2),
    ]
    for corner in corners {
      let px = mean_x + (dot_a * corner.1 - dot_b * corner.2) / sum_q
      let py = mean_y + (dot_a * corner.2 + dot_b * corner.1) / sum_q
      target[corner.0 * 2] += weight * (corner.3 - px)
      target[corner.0 * 2 + 1] += weight * (corner.4 - py)
    }
  }
}

///|
fn uv_dot_free(
  a : Array[Float],
  b : Array[Float],
  pin0 : Int32,
  pin1 : Int32,
) -> Float {
  let mut total = 0.0F
  for index in 0..<a.length() {
    let vertex = index / 2
    if vertex == pin0 || vertex == pin1 {
      continue
    }
    total += a[index] * b[index]
  }
  total
}

///|
fn uv_lscm(
  chart : UvChart,
  vertices : Array[Float],
  pin0 : Int32,
  pin1 : Int32,
  iterations : Int32,
) -> Array[Float] {
  let count = chart.vertices.length()
  let triangle_count = chart.triangles.length() / 3
  let frames = Array::make(triangle_count * 6, 0.0F)
  let weights = Array::make(triangle_count, 0.0F)
  let valid = Array::make(triangle_count, false)
  for triangle in 0..<triangle_count {
    let a = chart.triangles[triangle * 3]
    let b = chart.triangles[triangle * 3 + 1]
    let c = chart.triangles[triangle * 3 + 2]
    let (qax, qay, qbx, qby, qcx, qcy) = uv_triangle_frame(
      vertices, chart, a, b, c,
    )
    frames[triangle * 6] = qax
    frames[triangle * 6 + 1] = qay
    frames[triangle * 6 + 2] = qbx
    frames[triangle * 6 + 3] = qby
    frames[triangle * 6 + 4] = qcx
    frames[triangle * 6 + 5] = qcy
    let ga = chart.vertices[a]
    let gb = chart.vertices[b]
    let gc = chart.vertices[c]
    let ab_x = uv_point(vertices, gb, 0) - uv_point(vertices, ga, 0)
    let ab_y = uv_point(vertices, gb, 1) - uv_point(vertices, ga, 1)
    let ab_z = uv_point(vertices, gb, 2) - uv_point(vertices, ga, 2)
    let ac_x = uv_point(vertices, gc, 0) - uv_point(vertices, ga, 0)
    let ac_y = uv_point(vertices, gc, 1) - uv_point(vertices, ga, 1)
    let ac_z = uv_point(vertices, gc, 2) - uv_point(vertices, ga, 2)
    let (nx, ny, nz) = uv_cross(ab_x, ab_y, ab_z, ac_x, ac_y, ac_z)
    let area = (nx * nx + ny * ny + nz * nz).sqrt() * 0.5F
    let sum_q = qax * qax +
      qay * qay +
      qbx * qbx +
      qby * qby +
      qcx * qcx +
      qcy * qcy
    if area > 0.0000000001F && sum_q > 0.0000000001F {
      weights[triangle] = area
      valid[triangle] = true
    }
  }
  let uv = uv_project_chart(chart, vertices)
  let u0 = uv[pin0 * 2]
  let v0 = uv[pin0 * 2 + 1]
  let u1 = uv[pin1 * 2]
  let v1 = uv[pin1 * 2 + 1]
  let dx = u1 - u0
  let dy = v1 - v0
  let length = (dx * dx + dy * dy).sqrt()
  if length > 0.0000001F {
    let inverse = 1.0F / (length * length)
    for slot in 0..<count {
      let pu = uv[slot * 2] - u0
      let pv = uv[slot * 2 + 1] - v0
      uv[slot * 2] = (pu * dx + pv * dy) * inverse
      uv[slot * 2 + 1] = (-pu * dy + pv * dx) * inverse
    }
  }
  uv[pin0 * 2] = 0.0F
  uv[pin0 * 2 + 1] = 0.0F
  uv[pin1 * 2] = 1.0F
  uv[pin1 * 2 + 1] = 0.0F
  let diagonal = Array::make(count * 2, 0.0F)
  for triangle in 0..<triangle_count {
    if !valid[triangle] {
      continue
    }
    let qax = frames[triangle * 6]
    let qay = frames[triangle * 6 + 1]
    let qbx = frames[triangle * 6 + 2]
    let qby = frames[triangle * 6 + 3]
    let qcx = frames[triangle * 6 + 4]
    let qcy = frames[triangle * 6 + 5]
    let sum_q = qax * qax +
      qay * qay +
      qbx * qbx +
      qby * qby +
      qcx * qcx +
      qcy * qcy
    let weight = weights[triangle]
    let corners = [
      (chart.triangles[triangle * 3], qax, qay),
      (chart.triangles[triangle * 3 + 1], qbx, qby),
      (chart.triangles[triangle * 3 + 2], qcx, qcy),
    ]
    for corner in corners {
      let value = weight *
        (2.0F / 3.0F - (corner.1 * corner.1 + corner.2 * corner.2) / sum_q)
      diagonal[corner.0 * 2] += value
      diagonal[corner.0 * 2 + 1] += value
    }
  }
  for index in 0..<diagonal.length() {
    if diagonal[index] < 0.000001F {
      diagonal[index] = 0.000001F
    }
  }
  let applied = Array::make(count * 2, 0.0F)
  uv_apply(chart, frames, weights, valid, uv, applied)
  let residual = Array::make(count * 2, 0.0F)
  let direction = Array::make(count * 2, 0.0F)
  let preconditioned = Array::make(count * 2, 0.0F)
  let mut initial = 0.0F
  for index in 0..<residual.length() {
    let vertex = index / 2
    if vertex == pin0 || vertex == pin1 {
      residual[index] = 0.0F
    } else {
      residual[index] = -applied[index]
    }
    preconditioned[index] = residual[index] / diagonal[index]
    direction[index] = preconditioned[index]
    initial += residual[index] * residual[index]
  }
  initial = initial.sqrt()
  let mut rz = uv_dot_free(residual, preconditioned, pin0, pin1)
  if initial < 0.000001F || rz <= 0.0F {
    return uv
  }
  for _ in 0..<iterations {
    uv_apply(chart, frames, weights, valid, direction, applied)
    let pap = uv_dot_free(direction, applied, pin0, pin1)
    if pap <= 0.0000000001F {
      break
    }
    let alpha = rz / pap
    for index in 0..<residual.length() {
      let vertex = index / 2
      if vertex == pin0 || vertex == pin1 {
        continue
      }
      uv[index] += alpha * direction[index]
      residual[index] -= alpha * applied[index]
      preconditioned[index] = residual[index] / diagonal[index]
    }
    let next = uv_dot_free(residual, preconditioned, pin0, pin1)
    let beta = next / rz
    let mut norm = 0.0F
    for index in 0..<direction.length() {
      let vertex = index / 2
      if vertex == pin0 || vertex == pin1 {
        direction[index] = 0.0F
      } else {
        direction[index] = preconditioned[index] + beta * direction[index]
        norm += residual[index] * residual[index]
      }
    }
    rz = next
    if norm.sqrt() < initial * 0.000001F {
      break
    }
  }
  for index in 0..<uv.length() {
    if !uv_finite(uv[index]) {
      return uv_project_chart(chart, vertices)
    }
  }
  uv
}

///|
fn uv_chart_disk(
  chart : UvChart,
  vertices : Array[Float],
  iterations : Int32,
) -> (Array[Float], Bool) {
  let (uv, disk, _, _) = uv_chart_disk_pins(chart, vertices, iterations)
  (uv, disk)
}

///|
// the same, naming the two vertices the map is pinned at (-1 for a chart which fell back to
// a planar projection)
fn uv_chart_disk_pins(
  chart : UvChart,
  vertices : Array[Float],
  iterations : Int32,
) -> (Array[Float], Bool, Int32, Int32) {
  let triangle_count = chart.triangles.length() / 3
  let (edge_count, boundary_edges, boundary) = uv_chart_edges(chart)
  let vertex_count = chart.vertices.length()
  let chi = vertex_count - edge_count + triangle_count
  let disk = chi == 1 && boundary_edges > 0 && vertex_count >= 3
  if disk {
    let (pin0, pin1) = uv_boundary_pins(chart, vertices, boundary)
    if pin0 >= 0 && pin1 >= 0 && pin0 != pin1 {
      let uv = uv_lscm(chart, vertices, pin0, pin1, iterations)
      return (uv, true, pin0, pin1)
    }
  }
  (uv_project_chart(chart, vertices), false, -1, -1)
}

///|
fn uv_normalise(
  chart : UvChart,
  vertices : Array[Float],
  uv : Array[Float],
) -> (Float, Float, Float, Float, Float, Float) {
  let (area3d, area_uv) = uv_chart_areas(chart, vertices, uv)
  let mut min_u = uv[0]
  let mut min_v = uv[1]
  for slot in 0..<chart.vertices.length() {
    let u = uv[slot * 2]
    let v = uv[slot * 2 + 1]
    if u < min_u {
      min_u = u
    }
    if v < min_v {
      min_v = v
    }
  }
  let density = if area_uv > 0.0000000001F && area3d > 0.0F {
    (area3d / area_uv).sqrt()
  } else {
    1.0F
  }
  for slot in 0..<chart.vertices.length() {
    uv[slot * 2] = (uv[slot * 2] - min_u) * density
    uv[slot * 2 + 1] = (uv[slot * 2 + 1] - min_v) * density
  }
  let (_, area_after) = uv_chart_areas(chart, vertices, uv)
  let (conformal, stretch) = uv_chart_quality(chart, vertices, uv)
  let mut width = 0.0F
  let mut height = 0.0F
  for slot in 0..<chart.vertices.length() {
    let u = uv[slot * 2]
    let v = uv[slot * 2 + 1]
    if u > width {
      width = u
    }
    if v > height {
      height = v
    }
  }
  (
    area3d,
    area_after,
    conformal,
    stretch,
    if uv_finite(width) {
      width
    } else {
      0.0F
    },
    if uv_finite(height) {
      height
    } else {
      0.0F
    },
  )
}

///|
fn unwrap_state(state : EngineState, value : JsValue) -> JsValue {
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
  let margin = js_float_or(js_get(to_js(config), "margin"), 0.01F)
  let iterations = cfg_int(config, "iterations", 128)
  let angle = js_float_or(js_get(to_js(config), "angle"), 0.0F)
  let symmetry = js_string_or(js_get(to_js(config), "symmetry"), "none")
  if margin < 0.0F ||
    margin > 0.25F ||
    iterations < 8 ||
    iterations > 1024 ||
    angle < 0.0F ||
    angle > 180.0F ||
    (
      symmetry != "none" &&
      symmetry != "x" &&
      symmetry != "y" &&
      symmetry != "z"
    ) {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  let stretch_budget = js_float_or(js_get(to_js(config), "stretchBudget"), 0.0F)
  let max_cuts = cfg_int(config, "maxCuts", UV_DEFAULT_CUTS)
  if stretch_budget < 0.0F ||
    stretch_budget > 1000.0F ||
    max_cuts < 0 ||
    max_cuts > UV_MAX_CUTS {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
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
  if triangle_count == 0 || vertices.length() != vertex_count * 8 {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  let regions = match uv_regions(state, config, triangle_count) {
    Some(value) => value
    None => return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  let has_regions = {
    let mut any = false
    for face in regions {
      if face >= 0 {
        any = true
      }
    }
    any
  }
  let symmetry_axis = match symmetry {
    "x" => 0
    "y" => 1
    "z" => 2
    _ => -1
  }
  let split = (angle > 0.0F && angle < 180.0F) ||
    symmetry_axis >= 0 ||
    has_regions
  // the seams by distortion are placed on the source mesh before anything is split; with a
  // budget and nothing to cut, and no seam of another rule, the mesh stays where it is
  let cuts : Array[Int64] = []
  let mut cut_count = 0
  let mut solved : Map[Int64, UvMeasure]? = None
  if stretch_budget > 0.0F {
    let (seams, kept, measures) = uv_distortion_cuts(
      vertices, indices, vertex_count, triangle_count, angle, symmetry_axis, regions,
      stretch_budget, max_cuts,
    )
    for key in seams {
      cuts.push(key)
    }
    cut_count = kept
    solved = Some(measures)
  }
  if split || cut_count > 0 {
    return unwrap_seams_state(
      state, mesh_id, found, angle, symmetry_axis, margin, iterations, vertices,
      indices, regions, cuts, cut_count, solved,
    )
  }
  let charts = uv_build_charts(indices, vertex_count, triangle_count)
  if charts.length() == 0 {
    state.last_code = @core.ERR_INVALID_VALUE
    return unwrap_failure(state, @core.ERR_INVALID_VALUE)
  }
  // with a budget the charts were solved as the loop over seams found them, and polished;
  // those maps are the ones written back when the loop kept no seam
  let (polished, polished_disks) = uv_polished_charts(
    charts, indices, triangle_count, vertex_count, solved,
  )
  let mut rough = 0
  let mut total_area = 0.0F
  let mut weighted_conformal = 0.0F
  let mut weighted_area = 0.0F
  let mut max_stretch = 1.0F
  let mut area_stretch = 1.0F
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    let (uv, disk) = if polished[chart_index].length() ==
      chart.vertices.length() * 2 {
      (polished[chart_index], polished_disks[chart_index])
    } else {
      uv_chart_disk(chart, vertices, iterations)
    }
    let (area3d, area_uv, conformal, stretch, width, height) = uv_normalise(
      chart, vertices, uv,
    )
    let (chart_stretch, _) = uv_chart_area_stretch(chart, vertices, uv)
    if chart_stretch > area_stretch {
      area_stretch = chart_stretch
    }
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
  }
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    let (_, boundary_edges, _) = uv_chart_edges(chart)
    charts[chart_index].closed = boundary_edges == 0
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
  let uv = Array::make(vertex_count * 2, 0.0F)
  for vertex in 0..<vertex_count {
    uv[vertex * 2] = vertices[vertex * 8 + 6]
    uv[vertex * 2 + 1] = vertices[vertex * 8 + 7]
  }
  for chart_index in 0..<charts.length() {
    let chart = charts[chart_index]
    for slot in 0..<chart.vertices.length() {
      let vertex = chart.vertices[slot]
      uv[vertex * 2] = chart.place_x + chart.uv[slot * 2] * scale
      uv[vertex * 2 + 1] = chart.place_y + chart.uv[slot * 2 + 1] * scale
    }
  }
  for vertex in 0..<vertex_count {
    vertices[vertex * 8 + 6] = uv[vertex * 2]
    vertices[vertex * 8 + 7] = uv[vertex * 2 + 1]
  }
  let code = mesh_update_state(state, mesh_id, sculpt_numbers(vertices))
  state.last_code = code
  if code < 0 {
    return unwrap_failure(state, code)
  }
  let info = mesh_info_state(state, mesh_id)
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
  let result = js_object_new()
  js_set(result, "code", to_js(0))
  js_set(result, "meshId", to_js(mesh_id))
  js_set(result, "hashHex", to_js(info.hashHex))
  js_set(result, "charts", to_js(charts.length()))
  js_set(result, "roughCharts", to_js(rough))
  js_set(result, "faces", to_js(triangle_count))
  js_set(result, "vertices", to_js(vertex_count))
  js_set(
    result,
    "conformalEnergy",
    to_js(if uv_finite(conformal) { conformal } else { 1.0F }),
  )
  js_set(result, "maxStretch", to_js(max_stretch))
  js_set(result, "areaStretch", to_js(area_stretch))
  js_set(result, "cuts", to_js(0))
  js_set(
    result,
    "utilization",
    to_js(if uv_finite(utilization) { utilization } else { 0.0F }),
  )
  js_set(result, "margin", to_js(margin))
  js_set(result, "iterations", to_js(iterations))
  to_js(result)
}

///|
// The maps the loop over seams found for the charts of the unsplit mesh, in the slot order
// of `uv_build_charts`, and whether each is a disk's; an empty array for a chart which the
// loop did not solve. The loop names a chart by its faces and keeps the source vertex of
// every slot, so a chart is found by its faces again and its map is read slot by slot
fn uv_polished_charts(
  charts : Array[UvChart],
  indices : Array[Int32],
  triangle_count : Int32,
  vertex_count : Int32,
  solved : Map[Int64, UvMeasure]?,
) -> (Array[Array[Float]], Array[Bool]) {
  let polished = Array::makei(charts.length(), fn(_) { [] })
  let disks = Array::make(charts.length(), false)
  let table = match solved {
    Some(value) => value
    None => return (polished, disks)
  }
  let chart_of = Array::make(vertex_count, -1)
  for chart_index in 0..<charts.length() {
    for vertex in charts[chart_index].vertices {
      chart_of[vertex] = chart_index
    }
  }
  let faces_of : Array[Array[Int32]] = Array::makei(charts.length(), fn(_) {
    []
  })
  for face in 0..<triangle_count {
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
      faces_of[chart_of[a]].push(face)
    }
  }
  for chart_index in 0..<charts.length() {
    let measure = match table.get(uv_faces_key(faces_of[chart_index])) {
      Some(value) => value
      None => continue
    }
    let slot_of : Map[Int32, Int32] = Map([])
    for slot in 0..<charts[chart_index].vertices.length() {
      slot_of[charts[chart_index].vertices[slot]] = slot
    }
    let uv = Array::make(charts[chart_index].vertices.length() * 2, 0.0F)
    for slot in 0..<measure.sources.length() {
      let target = match slot_of.get(measure.sources[slot]) {
        Some(value) => value
        None => continue
      }
      uv[target * 2] = measure.uv[slot * 2]
      uv[target * 2 + 1] = measure.uv[slot * 2 + 1]
    }
    polished[chart_index] = uv
    disks[chart_index] = measure.disk
  }
  (polished, disks)
}

///|
// the face spans a config names as regions, -1 for a face in none of them; None when a span
// does not name faces of the mesh or names one twice
fn uv_regions(
  state : EngineState,
  config : JsObject,
  triangle_count : Int32,
) -> Array[Int32]? {
  let regions = Array::make(triangle_count, -1)
  let value = js_get(to_js(config), "regions")
  if js_is_undefined(value) || js_is_null(value) {
    return Some(regions)
  }
  let spans = match nested_numbers(value, 2) {
    Ok(spans) => spans
    Err(_) => {
      state.last_code = @core.ERR_INVALID_VALUE
      return None
    }
  }
  for span in 0..<(spans.length() / 2) {
    let first = spans[span * 2].to_int()
    let count = spans[span * 2 + 1].to_int()
    if first < 0 || count < 0 || first + count > triangle_count {
      state.last_code = @core.ERR_INVALID_VALUE
      return None
    }
    for face in first..<(first + count) {
      if regions[face] >= 0 {
        state.last_code = @core.ERR_INVALID_VALUE
        return None
      }
      regions[face] = span
    }
  }
  Some(regions)
}

///|
fn unwrap_failure(state : EngineState, code : Int32) -> JsValue {
  let result = js_object_new()
  js_set(result, "code", to_js(code))
  js_set(result, "meshId", to_js(0))
  js_set(result, "hashHex", to_js("0000000000000000"))
  js_set(result, "charts", to_js(0))
  js_set(result, "roughCharts", to_js(0))
  js_set(result, "faces", to_js(0))
  js_set(result, "vertices", to_js(0))
  js_set(result, "conformalEnergy", to_js(0.0F))
  js_set(result, "maxStretch", to_js(0.0F))
  js_set(result, "areaStretch", to_js(0.0F))
  js_set(result, "cuts", to_js(0))
  js_set(result, "utilization", to_js(0.0F))
  js_set(result, "margin", to_js(0.0F))
  js_set(result, "iterations", to_js(0))
  js_set(result, "diagnostics", to_js(diagnostics_for(state, code)))
  to_js(result)
}

///|
fn register_unwrap(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "unwrap",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "unwrap", value)
      let result = unwrap_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "uvCharts",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "uvCharts", value)
      let result = uv_charts_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}
