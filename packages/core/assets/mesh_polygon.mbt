///|
fn polygon_area(points : Array[(Float, Float)]) -> Float {
  let count = points.length()
  let mut area = 0.0F
  for index in 0..<count {
    let a = points[index]
    let b = points[(index + 1) % count]
    area += a.0 * b.1 - b.0 * a.1
  }
  area / 2.0F
}

///|
fn polygon_cross(
  o : (Float, Float),
  a : (Float, Float),
  b : (Float, Float),
) -> Float {
  (a.0 - o.0) * (b.1 - o.1) - (a.1 - o.1) * (b.0 - o.0)
}

///|
fn polygon_contains(
  p : (Float, Float),
  a : (Float, Float),
  b : (Float, Float),
  c : (Float, Float),
) -> Bool {
  let d1 = (p.0 - b.0) * (a.1 - b.1) - (a.0 - b.0) * (p.1 - b.1)
  let d2 = (p.0 - c.0) * (b.1 - c.1) - (b.0 - c.0) * (p.1 - c.1)
  let d3 = (p.0 - a.0) * (c.1 - a.1) - (c.0 - a.0) * (p.1 - a.1)
  let has_negative = d1 < 0.0F || d2 < 0.0F || d3 < 0.0F
  let has_positive = d1 > 0.0F || d2 > 0.0F || d3 > 0.0F
  !(has_negative && has_positive)
}

///|
fn polygon_points(data : FixedArray[Float]) -> Array[(Float, Float)] {
  let points : Array[(Float, Float)] = []
  for index in 0..<(data.length() / 2) {
    points.push((data[index * 2], data[index * 2 + 1]))
  }
  points
}

///|
fn polygon_bounds(
  points : Array[(Float, Float)],
) -> (Float, Float, Float, Float) {
  let mut min_x = points[0].0
  let mut max_x = points[0].0
  let mut min_y = points[0].1
  let mut max_y = points[0].1
  for point in points {
    if point.0 < min_x {
      min_x = point.0
    }
    if point.0 > max_x {
      max_x = point.0
    }
    if point.1 < min_y {
      min_y = point.1
    }
    if point.1 > max_y {
      max_y = point.1
    }
  }
  (min_x, max_x, min_y, max_y)
}

///|
fn triangulate_polygon(
  points : Array[(Float, Float)],
) -> Result[(Array[Int32], Bool), Int32] {
  let count = points.length()
  if count < 3 {
    return Err(ERR_INVALID_VALUE)
  }
  let area = polygon_area(points)
  if mesh_abs(area) < COLLINEAR {
    return Err(ERR_INVALID_VALUE)
  }
  let clockwise = area < 0.0F
  let order : Array[Int32] = []
  for index in 0..<count {
    order.push(if clockwise { count - 1 - index } else { index })
  }
  let triangles : Array[Int32] = []
  let mut remaining = count
  let mut cursor = 0
  let mut budget = count * count * 8
  while remaining > 3 && budget > 0 {
    budget -= 1
    let previous = order[(cursor + remaining - 1) % remaining]
    let current = order[cursor]
    let next = order[(cursor + 1) % remaining]
    let turn = polygon_cross(points[previous], points[current], points[next])
    if turn <= COLLINEAR {
      if mesh_abs(turn) <= COLLINEAR {
        ignore(order.remove(cursor))
        remaining -= 1
        if remaining < 3 {
          return Err(ERR_INVALID_VALUE)
        }
        cursor = cursor % remaining
      } else {
        cursor = (cursor + 1) % remaining
      }
      continue
    }
    let mut blocked = false
    for scan in 0..<remaining {
      let other = order[scan]
      if other == previous || other == current || other == next {
        continue
      }
      if polygon_contains(
          points[other],
          points[previous],
          points[current],
          points[next],
        ) {
        blocked = true
        break
      }
    }
    if blocked {
      cursor = (cursor + 1) % remaining
      continue
    }
    triangles.push(previous)
    triangles.push(current)
    triangles.push(next)
    ignore(order.remove(cursor))
    remaining -= 1
    if cursor >= remaining {
      cursor = 0
    }
  }
  if remaining != 3 {
    return Err(ERR_INVALID_VALUE)
  }
  for index in 0..<3 {
    triangles.push(order[index])
  }
  Ok((triangles, clockwise))
}

///|
fn cap_triangles(
  builder : MeshBuilder,
  triangles : Array[Int32],
  to_point : (Int32) -> (Float, Float, Float),
  to_uv : (Int32) -> (Float, Float),
  nx : Float,
  ny : Float,
  nz : Float,
  reverse : Bool,
) -> Unit {
  for index in 0..<(triangles.length() / 3) {
    let base = builder.count()
    for corner in 0..<3 {
      let vertex = triangles[index * 3 + corner]
      let point = to_point(vertex)
      let uv = to_uv(vertex)
      ignore(builder.vertex(point.0, point.1, point.2, nx, ny, nz, uv.0, uv.1))
    }
    if reverse {
      builder.triangle(base, base + 2, base + 1)
    } else {
      builder.triangle(base, base + 1, base + 2)
    }
  }
}

///|
fn build_extrude(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let height = mesh_param(params, 0)
  if !(height > 0.0F) || !valid_data(data, 2, 3) {
    return Err(ERR_INVALID_VALUE)
  }
  let points = polygon_points(data)
  let (triangles, clockwise) = match triangulate_polygon(points) {
    Ok(result) => result
    Err(code) => return Err(code)
  }
  let count = points.length()
  let ring : Array[Int32] = []
  for index in 0..<count {
    ring.push(if clockwise { count - 1 - index } else { index })
  }
  let builder = MeshBuilder::new()
  let half = height / 2.0F
  let edge_lengths : Array[Float] = []
  let mut perimeter = 0.0F
  for index in 0..<count {
    let a = points[ring[index]]
    let b = points[ring[(index + 1) % count]]
    let length = mesh_length(b.0 - a.0, b.1 - a.1, 0.0F)
    if length < COLLINEAR {
      return Err(ERR_INVALID_VALUE)
    }
    edge_lengths.push(length)
    perimeter += length
  }
  let mut offset = 0.0F
  for index in 0..<count {
    let a = points[ring[index]]
    let b = points[ring[(index + 1) % count]]
    let (nx, ny, _) = mesh_unit(b.1 - a.1, a.0 - b.0, 0.0F)
    let u0 = offset / perimeter
    let u1 = (offset + edge_lengths[index]) / perimeter
    let start = builder.count()
    ignore(builder.vertex(a.0, a.1, -half, nx, ny, 0.0F, u0, 0.0F))
    ignore(builder.vertex(b.0, b.1, -half, nx, ny, 0.0F, u1, 0.0F))
    ignore(builder.vertex(b.0, b.1, half, nx, ny, 0.0F, u1, 1.0F))
    ignore(builder.vertex(a.0, a.1, half, nx, ny, 0.0F, u0, 1.0F))
    builder.quad(start, start + 1, start + 2, start + 3)
    offset += edge_lengths[index]
  }
  let (min_x, max_x, min_y, max_y) = polygon_bounds(points)
  let span_x = if max_x > min_x { max_x - min_x } else { 1.0F }
  let span_y = if max_y > min_y { max_y - min_y } else { 1.0F }
  let cap_uv = fn(index : Int32) -> (Float, Float) {
    ((points[index].0 - min_x) / span_x, (points[index].1 - min_y) / span_y)
  }
  cap_triangles(
    builder,
    triangles,
    fn(index : Int32) -> (Float, Float, Float) {
      (points[index].0, points[index].1, half)
    },
    cap_uv,
    0.0F,
    0.0F,
    1.0F,
    false,
  )
  cap_triangles(
    builder,
    triangles,
    fn(index : Int32) -> (Float, Float, Float) {
      (points[index].0, points[index].1, -half)
    },
    cap_uv,
    0.0F,
    0.0F,
    -1.0F,
    true,
  )
  Ok(builder)
}

///|
fn lathe_profile(
  data : FixedArray[Float],
) -> Result[Array[(Float, Float)], Int32] {
  let points : Array[(Float, Float)] = []
  for index in 0..<(data.length() / 2) {
    let radius = data[index * 2]
    let y = data[index * 2 + 1]
    if radius < 0.0F {
      return Err(ERR_INVALID_VALUE)
    }
    if points.length() > 0 {
      let last = points[points.length() - 1]
      if last.0 == radius && last.1 == y {
        continue
      }
    }
    points.push((radius, y))
  }
  if points.length() < 2 {
    return Err(ERR_INVALID_VALUE)
  }
  if points[points.length() - 1].1 < points[0].1 {
    return Ok(reversed(points))
  }
  Ok(points)
}

///|
fn lathe_rings(
  points : Array[(Float, Float)],
) -> Array[(Float, Float, Float, Float)] {
  let segment_count = points.length() - 1
  let segment_normals = FixedArray::makei(segment_count, fn(
    index : Int32,
  ) -> (Float, Float) {
    let a = points[index]
    let b = points[index + 1]
    let dr = b.0 - a.0
    let dy = b.1 - a.1
    let length = mesh_length(dr, dy, 0.0F)
    (dy / length, -dr / length)
  })
  let rings : Array[(Float, Float, Float, Float)] = []
  for index in 0..<points.length() {
    let point = points[index]
    let previous = if index == 0 {
      segment_normals[0]
    } else {
      segment_normals[index - 1]
    }
    let following = if index == segment_count {
      segment_normals[segment_count - 1]
    } else {
      segment_normals[index]
    }
    let crease = previous.0 * following.0 + previous.1 * following.1 <
      CREASE_COSINE
    if index > 0 && crease {
      rings.push((point.0, point.1, previous.0, previous.1))
    }
    if index == 0 || index == segment_count || crease {
      rings.push((point.0, point.1, following.0, following.1))
    } else {
      let (nx, ny, _) = mesh_unit(
        previous.0 + following.0,
        previous.1 + following.1,
        0.0F,
      )
      rings.push((point.0, point.1, nx, ny))
    }
  }
  rings
}

///|
fn build_lathe(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let segments = params[0]
  let sweep = mesh_param(params, 1)
  let caps = params[2]
  if !valid_segments(segments, 3) ||
    !valid_flag(caps) ||
    !valid_data(data, 2, 2) ||
    sweep < 0.0F ||
    sweep > TWO_PI {
    return Err(ERR_INVALID_VALUE)
  }
  let points = match lathe_profile(data) {
    Ok(points) => points
    Err(code) => return Err(code)
  }
  let rings = lathe_rings(points)
  let span = if sweep == 0.0F { TWO_PI } else { sweep }
  let builder = MeshBuilder::new()
  let total = rings.length() - 1
  for row in 0..<=total {
    let ring = rings[row]
    for column in 0..<=segments {
      // a whole turn closes on the column that opened it; a shorter sweep ends where it says
      let angle = if span == TWO_PI {
        mesh_round(column, segments)
      } else {
        span * mesh_ratio(column, segments)
      }
      let cos_value = mesh_cos(angle)
      let sin_value = mesh_sin(angle)
      ignore(
        builder.vertex(
          ring.0 * cos_value,
          ring.1,
          ring.0 * sin_value,
          ring.2 * cos_value,
          ring.3,
          ring.2 * sin_value,
          mesh_ratio(column, segments),
          mesh_ratio(row, total),
        ),
      )
    }
  }
  builder.grid(0, segments, total, true)
  if caps == 1 && span < TWO_PI {
    let polygon : Array[(Float, Float)] = []
    if points[0].0 > 0.0F {
      polygon.push((0.0F, points[0].1))
    }
    for point in points {
      polygon.push(point)
    }
    let last = points[points.length() - 1]
    if last.0 > 0.0F {
      polygon.push((0.0F, last.1))
    }
    let (triangles, _) = match triangulate_polygon(polygon) {
      Ok(result) => result
      Err(code) => return Err(code)
    }
    let (min_r, max_r, min_y, max_y) = polygon_bounds(polygon)
    let span_r = if max_r > min_r { max_r - min_r } else { 1.0F }
    let span_y = if max_y > min_y { max_y - min_y } else { 1.0F }
    let cap_uv = fn(index : Int32) -> (Float, Float) {
      ((polygon[index].0 - min_r) / span_r, (polygon[index].1 - min_y) / span_y)
    }
    let end_cos = mesh_cos(span)
    let end_sin = mesh_sin(span)
    cap_triangles(
      builder,
      triangles,
      fn(index : Int32) -> (Float, Float, Float) {
        (
          polygon[index].0 * end_cos,
          polygon[index].1,
          polygon[index].0 * end_sin,
        )
      },
      cap_uv,
      -end_sin,
      0.0F,
      end_cos,
      false,
    )
    cap_triangles(
      builder,
      triangles,
      fn(index : Int32) -> (Float, Float, Float) {
        (polygon[index].0, polygon[index].1, 0.0F)
      },
      cap_uv,
      0.0F,
      0.0F,
      -1.0F,
      true,
    )
  }
  Ok(builder)
}
