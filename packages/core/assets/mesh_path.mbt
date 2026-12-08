///|
fn path_points(
  data : FixedArray[Float],
) -> Result[Array[(Float, Float, Float)], Int32] {
  let points : Array[(Float, Float, Float)] = []
  for index in 0..<(data.length() / 3) {
    let point = (data[index * 3], data[index * 3 + 1], data[index * 3 + 2])
    if points.length() > 0 {
      let last = points[points.length() - 1]
      if last.0 == point.0 && last.1 == point.1 && last.2 == point.2 {
        continue
      }
    }
    points.push(point)
  }
  if points.length() < 2 {
    return Err(ERR_INVALID_VALUE)
  }
  Ok(points)
}

///|
fn transport_normal(
  normal : (Float, Float, Float),
  from : (Float, Float, Float),
  to : (Float, Float, Float),
) -> (Float, Float, Float) {
  let axis_x = from.1 * to.2 - from.2 * to.1
  let axis_y = from.2 * to.0 - from.0 * to.2
  let axis_z = from.0 * to.1 - from.1 * to.0
  let sine = mesh_length(axis_x, axis_y, axis_z)
  let cosine = from.0 * to.0 + from.1 * to.1 + from.2 * to.2
  if sine < COLLINEAR {
    return normal
  }
  rotate_about_angle(
    normal,
    mesh_unit(axis_x, axis_y, axis_z),
    Float::from_double(@math.atan2(sine.to_double(), cosine.to_double())),
  )
}

///|
fn rotate_about_angle(
  vector : (Float, Float, Float),
  axis : (Float, Float, Float),
  angle : Float,
) -> (Float, Float, Float) {
  let cosine = mesh_cos(angle)
  let sine = mesh_sin(angle)
  let cross_x = axis.1 * vector.2 - axis.2 * vector.1
  let cross_y = axis.2 * vector.0 - axis.0 * vector.2
  let cross_z = axis.0 * vector.1 - axis.1 * vector.0
  let dot = axis.0 * vector.0 + axis.1 * vector.1 + axis.2 * vector.2
  let scale = dot * (1.0F - cosine)
  (
    vector.0 * cosine + cross_x * sine + axis.0 * scale,
    vector.1 * cosine + cross_y * sine + axis.1 * scale,
    vector.2 * cosine + cross_z * sine + axis.2 * scale,
  )
}

///|
fn signed_angle(
  from : (Float, Float, Float),
  to : (Float, Float, Float),
  axis : (Float, Float, Float),
) -> Float {
  let cross_x = from.1 * to.2 - from.2 * to.1
  let cross_y = from.2 * to.0 - from.0 * to.2
  let cross_z = from.0 * to.1 - from.1 * to.0
  let sine = cross_x * axis.0 + cross_y * axis.1 + cross_z * axis.2
  let cosine = from.0 * to.0 + from.1 * to.1 + from.2 * to.2
  Float::from_double(@math.atan2(sine.to_double(), cosine.to_double()))
}

///|
pub const MAX_TUBE_POINTS : Int32 = 1_024

///|
pub const MAX_TUBE_SUBDIVIDE : Int32 = 16

///|
fn valid_tube_data(data : FixedArray[Float]) -> Bool {
  if data.length() % 3 != 0 ||
    data.length() / 3 < 2 ||
    data.length() / 3 > MAX_TUBE_POINTS {
    return false
  }
  for value in data {
    if !mesh_finite(value) {
      return false
    }
  }
  true
}

///|
fn catmull_rom_axis(
  p0 : Float,
  p1 : Float,
  p2 : Float,
  p3 : Float,
  t : Float,
) -> Float {
  let t2 = t * t
  let t3 = t2 * t
  0.5F *
  (
    2.0F * p1 +
    (-p0 + p2) * t +
    (2.0F * p0 - 5.0F * p1 + 4.0F * p2 - p3) * t2 +
    (-p0 + 3.0F * p1 - 3.0F * p2 + p3) * t3
  )
}

///|
fn subdivide_path(
  points : Array[(Float, Float, Float)],
  steps : Int32,
  looped : Bool,
) -> Array[(Float, Float, Float)] {
  let n = points.length()
  if steps <= 0 || n < 3 {
    return points
  }
  let out : Array[(Float, Float, Float)] = []
  let segs = if looped { n } else { n - 1 }
  for seg in 0..<segs {
    let i0 = if looped {
      (seg + n - 1) % n
    } else if seg == 0 {
      0
    } else {
      seg - 1
    }
    let i1 = seg % n
    let i2 = if looped { (seg + 1) % n } else { seg + 1 }
    let i3 = if looped {
      (seg + 2) % n
    } else if seg + 2 >= n {
      n - 1
    } else {
      seg + 2
    }
    let p0 = points[i0]
    let p1 = points[i1]
    let p2 = points[i2]
    let p3 = points[i3]
    for sub in 0..<steps {
      let t = mesh_ratio(sub, steps)
      out.push(
        (
          catmull_rom_axis(p0.0, p1.0, p2.0, p3.0, t),
          catmull_rom_axis(p0.1, p1.1, p2.1, p3.1, t),
          catmull_rom_axis(p0.2, p1.2, p2.2, p3.2, t),
        ),
      )
    }
  }
  if !looped {
    out.push(points[n - 1])
  }
  out
}

///|
fn build_tube(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let radius = mesh_param(params, 0)
  let segments = params[1]
  let closed = params[2]
  let caps = params[3]
  let subdivide = params[4]
  let miter = params[5]
  if !(radius > 0.0F) ||
    !valid_segments(segments, 3) ||
    !valid_flag(closed) ||
    !valid_flag(caps) ||
    subdivide < 0 ||
    subdivide > MAX_TUBE_SUBDIVIDE ||
    !valid_flag(miter) ||
    !valid_tube_data(data) {
    return Err(ERR_INVALID_VALUE)
  }
  let raw_points = match path_points(data) {
    Ok(points) => points
    Err(code) => return Err(code)
  }
  let looped = closed == 1 && raw_points.length() >= 3
  let points = if subdivide > 0 {
    subdivide_path(raw_points, subdivide, looped)
  } else {
    raw_points
  }
  let total = points.length()
  if total > MAX_TUBE_POINTS {
    return Err(ERR_CAPACITY)
  }
  let tangents : Array[(Float, Float, Float)] = []
  let bend_axes : Array[(Float, Float, Float)] = []
  let miter_scales : Array[Float] = []
  for index in 0..<total {
    let before = if looped {
      points[(index + total - 1) % total]
    } else if index == 0 {
      points[0]
    } else {
      points[index - 1]
    }
    let after = if looped {
      points[(index + 1) % total]
    } else if index == total - 1 {
      points[total - 1]
    } else {
      points[index + 1]
    }
    let tangent = mesh_unit(
      after.0 - before.0,
      after.1 - before.1,
      after.2 - before.2,
    )
    if tangent.0 == 0.0F && tangent.1 == 0.0F && tangent.2 == 0.0F {
      return Err(ERR_INVALID_VALUE)
    }
    tangents.push(tangent)
    if miter == 1 && (looped || (index > 0 && index < total - 1)) {
      let here = points[index]
      let t_in = mesh_unit(
        here.0 - before.0,
        here.1 - before.1,
        here.2 - before.2,
      )
      let t_out = mesh_unit(
        after.0 - here.0,
        after.1 - here.1,
        after.2 - here.2,
      )
      let cos_turn = t_in.0 * t_out.0 + t_in.1 * t_out.1 + t_in.2 * t_out.2
      if cos_turn < 0.999F {
        let bisector = mesh_unit(
          t_in.0 + t_out.0,
          t_in.1 + t_out.1,
          t_in.2 + t_out.2,
        )
        let bend = mesh_unit(
          t_out.0 - t_in.0,
          t_out.1 - t_in.1,
          t_out.2 - t_in.2,
        )
        let cos_half = t_in.0 * bisector.0 +
          t_in.1 * bisector.1 +
          t_in.2 * bisector.2
        let denom = if cos_half < 0.5F { 0.5F } else { cos_half }
        bend_axes.push(bend)
        miter_scales.push(1.0F / denom)
      } else {
        bend_axes.push((0.0F, 0.0F, 0.0F))
        miter_scales.push(1.0F)
      }
    } else {
      bend_axes.push((0.0F, 0.0F, 0.0F))
      miter_scales.push(1.0F)
    }
  }
  let normals : Array[(Float, Float, Float)] = []
  let first = tangents[0]
  let seed = if mesh_abs(first.0) < 0.7F {
    (1.0F, 0.0F, 0.0F)
  } else {
    (0.0F, 1.0F, 0.0F)
  }
  let seed_dot = seed.0 * first.0 + seed.1 * first.1 + seed.2 * first.2
  normals.push(
    mesh_unit(
      seed.0 - first.0 * seed_dot,
      seed.1 - first.1 * seed_dot,
      seed.2 - first.2 * seed_dot,
    ),
  )
  for index in 1..<total {
    normals.push(
      transport_normal(normals[index - 1], tangents[index - 1], tangents[index]),
    )
  }
  if looped {
    let wrapped = transport_normal(
      normals[total - 1],
      tangents[total - 1],
      tangents[0],
    )
    let twist = signed_angle(wrapped, normals[0], tangents[0])
    for index in 1..<total {
      normals[index] = rotate_about_angle(
        normals[index],
        tangents[index],
        twist * mesh_ratio(index, total),
      )
    }
  }
  let arc : Array[Float] = [0.0F]
  for index in 1..<total {
    let previous = points[index - 1]
    let point = points[index]
    arc.push(
      arc[index - 1] +
      mesh_length(
        point.0 - previous.0,
        point.1 - previous.1,
        point.2 - previous.2,
      ),
    )
  }
  let length = if arc[total - 1] > 0.0F { arc[total - 1] } else { 1.0F }
  let rows = if looped { total } else { total - 1 }
  let builder = MeshBuilder::new()
  for row in 0..<=rows {
    let index = row % total
    let tangent = tangents[index]
    let normal = normals[index]
    let binormal = (
      tangent.1 * normal.2 - tangent.2 * normal.1,
      tangent.2 * normal.0 - tangent.0 * normal.2,
      tangent.0 * normal.1 - tangent.1 * normal.0,
    )
    let v = if looped { mesh_ratio(row, total) } else { arc[index] / length }
    let point = points[index]
    let bend = bend_axes[index]
    let m_scale = miter_scales[index]
    for column in 0..<=segments {
      let phi = TWO_PI * mesh_ratio(column, segments)
      let cos_value = mesh_cos(phi)
      let sin_value = mesh_sin(phi)
      let dx = normal.0 * cos_value + binormal.0 * sin_value
      let dy = normal.1 * cos_value + binormal.1 * sin_value
      let dz = normal.2 * cos_value + binormal.2 * sin_value
      let (ox, oy, oz) = if m_scale > 1.0001F {
        let proj = dx * bend.0 + dy * bend.1 + dz * bend.2
        let boost = (m_scale - 1.0F) * proj
        (dx + bend.0 * boost, dy + bend.1 * boost, dz + bend.2 * boost)
      } else {
        (dx, dy, dz)
      }
      ignore(
        builder.vertex(
          point.0 + radius * ox,
          point.1 + radius * oy,
          point.2 + radius * oz,
          dx,
          dy,
          dz,
          mesh_ratio(column, segments),
          v,
        ),
      )
    }
  }
  builder.grid(0, segments, rows, false)
  if caps == 1 && !looped {
    let start = points[0]
    let start_tangent = tangents[0]
    let end = points[total - 1]
    let end_tangent = tangents[total - 1]
    let start_center = builder.vertex(
      start.0,
      start.1,
      start.2,
      -start_tangent.0,
      -start_tangent.1,
      -start_tangent.2,
      0.5F,
      0.0F,
    )
    let end_center = builder.vertex(
      end.0,
      end.1,
      end.2,
      end_tangent.0,
      end_tangent.1,
      end_tangent.2,
      0.5F,
      1.0F,
    )
    builder.fan(start_center, 0, segments, true)
    builder.fan(end_center, (total - 1) * (segments + 1), segments, false)
  }
  Ok(builder)
}

///|
fn build_grid(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let columns = params[0]
  let rows = params[1]
  let width = mesh_param(params, 2)
  let depth = mesh_param(params, 3)
  let scale = mesh_param(params, 4)
  if columns < 2 ||
    rows < 2 ||
    columns > MAX_MESH_BUILD_POINTS ||
    rows > MAX_MESH_BUILD_POINTS ||
    !(width > 0.0F) ||
    !(depth > 0.0F) ||
    !mesh_finite(scale) ||
    data.length() != columns * rows {
    return Err(ERR_INVALID_VALUE)
  }
  for value in data {
    if !mesh_finite(value) {
      return Err(ERR_INVALID_VALUE)
    }
  }
  let cell_x = width / Float::from_int(columns - 1)
  let cell_z = depth / Float::from_int(rows - 1)
  let builder = MeshBuilder::new()
  for row in 0..<rows {
    for column in 0..<columns {
      let index = row * columns + column
      let left = data[row * columns +
        (if column > 0 { column - 1 } else { column })]
      let column_after = if column < columns - 1 { column + 1 } else { column }
      let row_before = if row > 0 { row - 1 } else { row }
      let row_after = if row < rows - 1 { row + 1 } else { row }
      let right = data[row * columns + column_after]
      let back = data[row_before * columns + column]
      let front = data[row_after * columns + column]
      let span_x = if column > 0 && column < columns - 1 {
        cell_x * 2.0F
      } else {
        cell_x
      }
      let span_z = if row > 0 && row < rows - 1 {
        cell_z * 2.0F
      } else {
        cell_z
      }
      let (nx, ny, nz) = mesh_unit(
        -(right - left) * scale / span_x,
        1.0F,
        -(front - back) * scale / span_z,
      )
      ignore(
        builder.vertex(
          (mesh_ratio(column, columns - 1) - 0.5F) * width,
          data[index] * scale,
          (mesh_ratio(row, rows - 1) - 0.5F) * depth,
          nx,
          ny,
          nz,
          mesh_ratio(column, columns - 1),
          mesh_ratio(row, rows - 1),
        ),
      )
    }
  }
  builder.grid(0, columns - 1, rows - 1, true)
  Ok(builder)
}

///|
fn mesh_q(value : Int32) -> Float {
  Float::from_int(value) / 65_536.0F
}

///|
fn merge_transform(
  data : FixedArray[Float],
  base : Int32,
) -> Result[
  ((Float, Float, Float), (Float, Float, Float), (Float, Float, Float)),
  Int32,
] {
  let words = FixedArray::make(9, 0)
  for index in 0..<9 {
    let value = data[base + 1 + index]
    let word = value.to_int()
    if Float::from_int(word) != value {
      return Err(ERR_INVALID_VALUE)
    }
    words[index] = word
  }
  if words[3] == 0 || words[4] == 0 || words[5] == 0 {
    return Err(ERR_INVALID_VALUE)
  }
  Ok(
    (
      (mesh_q(words[0]), mesh_q(words[1]), mesh_q(words[2])),
      (mesh_q(words[3]), mesh_q(words[4]), mesh_q(words[5])),
      (mesh_q(words[6]), mesh_q(words[7]), mesh_q(words[8])),
    ),
  )
}

///|
fn build_merge(
  store : MeshStore,
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  if !valid_data(data, MERGE_PART_FLOATS, 1) {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  for part in 0..<(data.length() / MERGE_PART_FLOATS) {
    let base = part * MERGE_PART_FLOATS
    let mesh_id = data[base].to_int()
    if Float::from_int(mesh_id) != data[base] {
      return Err(ERR_INVALID_VALUE)
    }
    let mesh = match store.get(mesh_id) {
      Some(mesh) => mesh
      None => return Err(ERR_NOT_FOUND)
    }
    let (position, scale, rotation) = match merge_transform(data, base) {
      Ok(transform) => transform
      Err(code) => return Err(code)
    }
    let matrix = Mat4::compose(position, scale, rotation)
    let values = matrix.values
    let inverse = match matrix.inverse() {
      Some(inverse) => inverse
      None => return Err(ERR_INVALID_VALUE)
    }
    let a = values[0]
    let b = values[4]
    let c = values[8]
    let d = values[1]
    let e = values[5]
    let f = values[9]
    let g = values[2]
    let h = values[6]
    let i = values[10]
    let determinant = a * (e * i - f * h) -
      b * (d * i - f * g) +
      c * (d * h - e * g)
    let flip = determinant < 0.0F
    let offset = builder.count()
    for vertex in 0..<mesh.vertex_count() {
      let source = vertex * MESH_VERTEX_FLOATS
      let px = mesh.vertices[source]
      let py = mesh.vertices[source + 1]
      let pz = mesh.vertices[source + 2]
      let nx = mesh.vertices[source + 3]
      let ny = mesh.vertices[source + 4]
      let nz = mesh.vertices[source + 5]
      let (ux, uy, uz) = mesh_unit(
        inverse.values[0] * nx + inverse.values[1] * ny + inverse.values[2] * nz,
        inverse.values[4] * nx + inverse.values[5] * ny + inverse.values[6] * nz,
        inverse.values[8] * nx +
        inverse.values[9] * ny +
        inverse.values[10] * nz,
      )
      ignore(
        builder.vertex(
          values[0] * px + values[4] * py + values[8] * pz + values[12],
          values[1] * px + values[5] * py + values[9] * pz + values[13],
          values[2] * px + values[6] * py + values[10] * pz + values[14],
          ux,
          uy,
          uz,
          mesh.vertices[source + 6],
          mesh.vertices[source + 7],
        ),
      )
    }
    for index in 0..<(mesh.indices.length() / 3) {
      let a = offset + mesh.indices[index * 3].reinterpret_as_int()
      let b = offset + mesh.indices[index * 3 + 1].reinterpret_as_int()
      let c = offset + mesh.indices[index * 3 + 2].reinterpret_as_int()
      if flip {
        builder.triangle(a, c, b)
      } else {
        builder.triangle(a, b, c)
      }
    }
  }
  Ok(builder)
}

///|
fn build_polyline(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let closed = params[0] != 0
  if data.length() % 3 != 0 {
    return Err(ERR_INVALID_VALUE)
  }
  let count = data.length() / 3
  let min_points = if closed { 3 } else { 2 }
  if count < min_points || count > 1024 {
    return Err(ERR_INVALID_VALUE)
  }
  for value in data {
    if !mesh_finite(value) {
      return Err(ERR_INVALID_VALUE)
    }
  }
  let lengths : Array[Float] = [0.0F]
  let mut total = 0.0F
  for i in 1..<count {
    let dx = data[i * 3] - data[(i - 1) * 3]
    let dy = data[i * 3 + 1] - data[(i - 1) * 3 + 1]
    let dz = data[i * 3 + 2] - data[(i - 1) * 3 + 2]
    total = total + (dx * dx + dy * dy + dz * dz).sqrt()
    lengths.push(total)
  }
  if total <= COINCIDENT {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  builder.topology = MESH_TOPOLOGY_LINE_STRIP
  for i in 0..<count {
    let u = lengths[i] / total
    ignore(
      builder.vertex(
        data[i * 3],
        data[i * 3 + 1],
        data[i * 3 + 2],
        0.0F,
        1.0F,
        0.0F,
        u,
        0.0F,
      ),
    )
    builder.indices.push(i.reinterpret_as_uint())
  }
  if closed {
    builder.indices.push(0U)
  }
  Ok(builder)
}

///|
fn build_lines(data : FixedArray[Float]) -> Result[MeshBuilder, Int32] {
  if data.length() % 6 != 0 {
    return Err(ERR_INVALID_VALUE)
  }
  let count = data.length() / 3
  if count < 2 || count > 2048 {
    return Err(ERR_INVALID_VALUE)
  }
  for value in data {
    if !mesh_finite(value) {
      return Err(ERR_INVALID_VALUE)
    }
  }
  let builder = MeshBuilder::new()
  builder.topology = MESH_TOPOLOGY_LINES
  for i in 0..<count {
    let u = if (i & 1) == 0 { 0.0F } else { 1.0F }
    ignore(
      builder.vertex(
        data[i * 3],
        data[i * 3 + 1],
        data[i * 3 + 2],
        0.0F,
        1.0F,
        0.0F,
        u,
        0.0F,
      ),
    )
    builder.indices.push(i.reinterpret_as_uint())
  }
  Ok(builder)
}

///|
fn build_mesh(
  store : MeshStore,
  kind : Int32,
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  match kind {
    MESH_PLANE => build_plane(params)
    MESH_BOX => build_box(params)
    MESH_SPHERE => build_sphere(params)
    MESH_CYLINDER => build_cylinder(params)
    MESH_CAPSULE => build_capsule(params)
    MESH_TORUS => build_torus(params)
    MESH_LATHE => build_lathe(params, data)
    MESH_TUBE => build_tube(params, data)
    MESH_EXTRUDE => build_extrude(params, data)
    MESH_GRID => build_grid(params, data)
    MESH_MERGE => build_merge(store, data)
    MESH_SDF => build_sdf(params, data)
    MESH_PETAL => build_petal(params, data)
    MESH_RIPPLE => build_ripple(params, data)
    MESH_POLYLINE => build_polyline(params, data)
    MESH_LINES => build_lines(data)
    _ => Err(ERR_UNKNOWN_COMMAND)
  }
}
