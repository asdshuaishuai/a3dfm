///|
fn build_plane(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let width = mesh_param(params, 0)
  let depth = mesh_param(params, 1)
  let segments_x = params[2]
  let segments_z = params[3]
  if !(width > 0.0F) ||
    !(depth > 0.0F) ||
    !valid_segments(segments_x, 1) ||
    !valid_segments(segments_z, 1) {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  for row in 0..<=segments_z {
    for column in 0..<=segments_x {
      ignore(
        builder.vertex(
          (mesh_ratio(column, segments_x) - 0.5F) * width,
          0.0F,
          (mesh_ratio(row, segments_z) - 0.5F) * depth,
          0.0F,
          1.0F,
          0.0F,
          mesh_ratio(column, segments_x),
          mesh_ratio(row, segments_z),
        ),
      )
    }
  }
  builder.grid(0, segments_x, segments_z, true)
  Ok(builder)
}

///|
fn build_box(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let width = mesh_param(params, 0)
  let height = mesh_param(params, 1)
  let depth = mesh_param(params, 2)
  let segments : Array[Int32] = [params[3], params[4], params[5]]
  if !(width > 0.0F) ||
    !(height > 0.0F) ||
    !(depth > 0.0F) ||
    !valid_segments(segments[0], 1) ||
    !valid_segments(segments[1], 1) ||
    !valid_segments(segments[2], 1) {
    return Err(ERR_INVALID_VALUE)
  }
  let half : Array[Float] = [width / 2.0F, height / 2.0F, depth / 2.0F]
  let atlas = params[15] == 1
  let builder = MeshBuilder::new()
  let mut face = 0
  for axis in 0..<3 {
    for sign in [1.0F, -1.0F] {
      let (u, v) = if sign > 0.0F {
        ((axis + 1) % 3, (axis + 2) % 3)
      } else {
        ((axis + 2) % 3, (axis + 1) % 3)
      }
      let center : Array[Float] = [0.0F, 0.0F, 0.0F]
      let normal : Array[Float] = [0.0F, 0.0F, 0.0F]
      center[axis] = sign * half[axis]
      normal[axis] = sign
      let start = builder.count()
      for b in 0..<=segments[v] {
        for a in 0..<=segments[u] {
          let point : Array[Float] = [center[0], center[1], center[2]]
          point[u] = point[u] +
            half[u] * (mesh_ratio(a, segments[u]) - 0.5F) * 2.0F
          point[v] = point[v] +
            half[v] * (mesh_ratio(b, segments[v]) - 0.5F) * 2.0F
          ignore(
            builder.vertex(
              point[0],
              point[1],
              point[2],
              normal[0],
              normal[1],
              normal[2],
              if atlas {
                (Float::from_int(face % 3) + mesh_ratio(a, segments[u])) / 3.0F
              } else {
                mesh_ratio(a, segments[u])
              },
              if atlas {
                (Float::from_int(face / 3) + mesh_ratio(b, segments[v])) / 2.0F
              } else {
                mesh_ratio(b, segments[v])
              },
            ),
          )
        }
      }
      builder.grid(start, segments[u], segments[v], false)
      face += 1
    }
  }
  Ok(builder)
}

///|
fn build_sphere(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let radius = mesh_param(params, 0)
  let segments = params[1]
  let rings = params[2]
  if !(radius > 0.0F) ||
    !valid_segments(segments, 3) ||
    !valid_segments(rings, 2) {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  for row in 0..<=rings {
    let (sin_theta, cos_theta) = mesh_polar(row, rings)
    for column in 0..<=segments {
      let phi = mesh_round(column, segments)
      let x = sin_theta * mesh_cos(phi)
      let z = sin_theta * mesh_sin(phi)
      ignore(
        builder.vertex(
          x * radius,
          cos_theta * radius,
          z * radius,
          x,
          cos_theta,
          z,
          mesh_ratio(column, segments),
          mesh_ratio(row, rings),
        ),
      )
    }
  }
  builder.grid(0, segments, rings, false)
  Ok(builder)
}

///|
fn disc(
  builder : MeshBuilder,
  radius : Float,
  y : Float,
  segments : Int32,
  facing_up : Bool,
  u0 : Float,
  v0 : Float,
  span_u : Float,
  span_v : Float,
) -> Unit {
  let ny = if facing_up { 1.0F } else { -1.0F }
  let center = builder.vertex(
    0.0F,
    y,
    0.0F,
    0.0F,
    ny,
    0.0F,
    u0 + 0.5F * span_u,
    v0 + 0.5F * span_v,
  )
  let first = builder.count()
  for index in 0..<segments {
    let phi = TWO_PI * mesh_ratio(index, segments)
    let cos_value = mesh_cos(phi)
    let sin_value = mesh_sin(phi)
    ignore(
      builder.vertex(
        radius * cos_value,
        y,
        radius * sin_value,
        0.0F,
        ny,
        0.0F,
        u0 + (cos_value * 0.5F + 0.5F) * span_u,
        v0 + (sin_value * 0.5F + 0.5F) * span_v,
      ),
    )
  }
  builder.fan(center, first, segments, facing_up)
}

///|
fn build_cylinder(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let radius_bottom = mesh_param(params, 0)
  let radius_top = mesh_param(params, 1)
  let height = mesh_param(params, 2)
  let segments = params[3]
  let rows = params[4]
  let caps = params[5]
  if radius_bottom < 0.0F ||
    radius_top < 0.0F ||
    radius_bottom + radius_top <= 0.0F ||
    !(height > 0.0F) ||
    !valid_segments(segments, 3) ||
    !valid_segments(rows, 1) ||
    !valid_flag(caps) {
    return Err(ERR_INVALID_VALUE)
  }
  let slope = (radius_bottom - radius_top) / height
  let atlas = params[15] == 1
  let builder = MeshBuilder::new()
  for row in 0..<=rows {
    let t = mesh_ratio(row, rows)
    let radius = radius_bottom + (radius_top - radius_bottom) * t
    let y = (t - 0.5F) * height
    for column in 0..<=segments {
      let phi = mesh_round(column, segments)
      let cos_value = mesh_cos(phi)
      let sin_value = mesh_sin(phi)
      let (nx, ny, nz) = mesh_unit(cos_value, slope, sin_value)
      ignore(
        builder.vertex(
          radius * cos_value,
          y,
          radius * sin_value,
          nx,
          ny,
          nz,
          mesh_ratio(column, segments),
          if atlas && caps == 1 {
            t * 0.5F
          } else {
            t
          },
        ),
      )
    }
  }
  builder.grid(0, segments, rows, true)
  if caps == 1 {
    if radius_bottom > 0.0F {
      if atlas {
        disc(
          builder,
          radius_bottom,
          -height / 2.0F,
          segments,
          false,
          0.0F,
          0.5F,
          0.5F,
          0.5F,
        )
      } else {
        disc(
          builder,
          radius_bottom,
          -height / 2.0F,
          segments,
          false,
          0.0F,
          0.0F,
          1.0F,
          1.0F,
        )
      }
    }
    if radius_top > 0.0F {
      if atlas {
        disc(
          builder,
          radius_top,
          height / 2.0F,
          segments,
          true,
          0.5F,
          0.5F,
          0.5F,
          0.5F,
        )
      } else {
        disc(
          builder,
          radius_top,
          height / 2.0F,
          segments,
          true,
          0.0F,
          0.0F,
          1.0F,
          1.0F,
        )
      }
    }
  }
  Ok(builder)
}

///|
fn build_capsule(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let radius = mesh_param(params, 0)
  let length = mesh_param(params, 1)
  let segments = params[2]
  let cap_segments = params[3]
  if !(radius > 0.0F) ||
    length < 0.0F ||
    !valid_segments(segments, 3) ||
    !valid_segments(cap_segments, 1) {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  let rows = cap_segments * 2
  let half = length / 2.0F
  for row in 0..<=rows {
    // the poles exactly, as the sphere has them: the sine of a half turn is not nothing
    let (sin_theta, cos_theta) = if row == 0 {
      (0.0F, -1.0F)
    } else if row == rows {
      (0.0F, 1.0F)
    } else {
      let theta = HALF_TURN * (1.0F - mesh_ratio(row, rows))
      (mesh_sin(theta), mesh_cos(theta))
    }
    let center = if row <= cap_segments { -half } else { half }
    for column in 0..<=segments {
      let phi = mesh_round(column, segments)
      let x = sin_theta * mesh_cos(phi)
      let z = sin_theta * mesh_sin(phi)
      ignore(
        builder.vertex(
          x * radius,
          center + radius * cos_theta,
          z * radius,
          x,
          cos_theta,
          z,
          mesh_ratio(column, segments),
          mesh_ratio(row, rows),
        ),
      )
    }
  }
  builder.grid(0, segments, rows, true)
  Ok(builder)
}

///|
fn build_torus(params : FixedArray[Int32]) -> Result[MeshBuilder, Int32] {
  let major = mesh_param(params, 0)
  let minor = mesh_param(params, 1)
  let major_segments = params[2]
  let minor_segments = params[3]
  if !(major > 0.0F) ||
    !(minor > 0.0F) ||
    !valid_segments(major_segments, 3) ||
    !valid_segments(minor_segments, 3) {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  for i in 0..<=major_segments {
    let phi = mesh_round(i, major_segments)
    let cos_phi = mesh_cos(phi)
    let sin_phi = mesh_sin(phi)
    for j in 0..<=minor_segments {
      let psi = mesh_round(j, minor_segments)
      let cos_psi = mesh_cos(psi)
      let sin_psi = mesh_sin(psi)
      let tube = major + minor * cos_psi
      ignore(
        builder.vertex(
          tube * cos_phi,
          minor * sin_psi,
          tube * sin_phi,
          cos_psi * cos_phi,
          sin_psi,
          cos_psi * sin_phi,
          mesh_ratio(j, minor_segments),
          mesh_ratio(i, major_segments),
        ),
      )
    }
  }
  builder.grid(0, minor_segments, major_segments, false)
  Ok(builder)
}
