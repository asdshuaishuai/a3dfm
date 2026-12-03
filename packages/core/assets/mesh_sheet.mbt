///|
pub const MESH_PETAL : Int32 = 13

///|
pub const MESH_RIPPLE : Int32 = 14

///|
pub const RIPPLE_FIELDS : Int32 = 11

///|
pub fn noise_hash(x : Int32, y : Int32, seed : Int32) -> Int32 {
  let mut value = x * 374761393 + y * 668265263 + seed * 1274126177
  value = (value ^ (value >> 13)) * 1274126177
  value ^ (value >> 16)
}

///|
fn lattice(x : Int32, y : Int32, seed : Int32) -> Float {
  Float::from_int(noise_hash(x, y, seed) & 0xFFFF) / 32767.5F - 1.0F
}

///|
fn noise_blend(
  ix : Int32,
  iy : Int32,
  sx : Float,
  sy : Float,
  period_x : Int32,
  period_y : Int32,
  seed : Int32,
) -> Float {
  let (x0, y0, x1, y1) = if period_x <= 0 || period_y <= 0 {
    (ix, iy, ix + 1, iy + 1)
  } else {
    let wrapped_x = (ix % period_x + period_x) % period_x
    let wrapped_y = (iy % period_y + period_y) % period_y
    (
      wrapped_x,
      wrapped_y,
      (wrapped_x + 1) % period_x,
      (wrapped_y + 1) % period_y,
    )
  }
  let low = lattice(x0, y0, seed) * (1.0F - sx) + lattice(x1, y0, seed) * sx
  let high = lattice(x0, y1, seed) * (1.0F - sx) + lattice(x1, y1, seed) * sx
  low * (1.0F - sy) + high * sy
}

///|
pub fn mesh_noise(x : Float, y : Float, seed : Int32) -> Float {
  let fx = x.floor()
  let fy = y.floor()
  let tx = x - fx
  let ty = y - fy
  let sx = tx * tx * (3.0F - 2.0F * tx)
  let sy = ty * ty * (3.0F - 2.0F * ty)
  noise_blend(fx.to_int(), fy.to_int(), sx, sy, 0, 0, seed)
}

///|
pub fn tile_noise(
  x : Float,
  y : Float,
  period_x : Int32,
  period_y : Int32,
  seed : Int32,
) -> Float {
  let fx = x.floor()
  let fy = y.floor()
  let tx = x - fx
  let ty = y - fy
  let sx = tx * tx * (3.0F - 2.0F * tx)
  let sy = ty * ty * (3.0F - 2.0F * ty)
  noise_blend(fx.to_int(), fy.to_int(), sx, sy, period_x, period_y, seed)
}

///|
fn quintic(t : Float) -> Float {
  t * t * t * (t * (t * 6.0F - 15.0F) + 10.0F)
}

///|
pub fn tile_noise_smooth(
  x : Float,
  y : Float,
  period_x : Int32,
  period_y : Int32,
  seed : Int32,
) -> Float {
  let fx = x.floor()
  let fy = y.floor()
  let sx = quintic(x - fx)
  let sy = quintic(y - fy)
  noise_blend(fx.to_int(), fy.to_int(), sx, sy, period_x, period_y, seed)
}

///|
pub fn mesh_noise_smooth(x : Float, y : Float, seed : Int32) -> Float {
  tile_noise_smooth(x, y, 0, 0, seed)
}

///|
pub fn mesh_fbm(x : Float, y : Float, seed : Int32) -> Float {
  mesh_noise(x, y, seed) * 0.55F +
  mesh_noise(x * 2.03F + 17.1F, y * 2.03F, seed + 1) * 0.28F +
  mesh_noise(x * 4.11F, y * 4.11F + 9.4F, seed + 2) * 0.17F
}

///|
test "smooth tile noise is periodic, bounded and continuous across a lattice line" {
  for seed in [3, 91] {
    assert_true(
      tile_noise_smooth(0.0F, 0.0F, 8, 8, seed) ==
      tile_noise_smooth(8.0F, 8.0F, 8, 8, seed),
    )
    assert_true(
      tile_noise_smooth(3.0F, 5.0F, 8, 8, seed) ==
      tile_noise_smooth(11.0F, -3.0F, 8, 8, seed),
    )
    for step in 0..<40 {
      let t = Float::from_int(step) / 40.0F
      let value = tile_noise_smooth(2.0F + t, 7.0F, 8, 8, seed)
      assert_true(value >= -1.0F && value <= 1.0F)
    }
  }
  let left = tile_noise_smooth(4.0F - 0.0001F, 2.0F, 0, 0, 11)
  let right = tile_noise_smooth(4.0F + 0.0001F, 2.0F, 0, 0, 11)
  assert_true((left - right).abs() < 0.001F)
  assert_true(
    mesh_noise_smooth(1.5F, 2.5F, 4) == tile_noise_smooth(1.5F, 2.5F, 0, 0, 4),
  )
}

///|
fn petal_reach(u : Float, params : FixedArray[Int32], seed : Int32) -> Float {
  let shift = mesh_param(params, 12)
  let t = if u < shift {
    (shift - u) / (shift + 1.0F)
  } else {
    (u - shift) / (1.0F - shift)
  }
  let envelope = mesh_cos(t * HALF_TURN / 2.0F)
  let peak = if envelope > 0.0F {
    let root = envelope.sqrt()
    root * root.sqrt()
  } else {
    0.0F
  }
  let ragged = 1.0F +
    mesh_param(params, 13) *
    mesh_noise(u * 9.0F + 3.0F, Float::from_int(seed % 97), seed)
  mesh_param(params, 4) * peak * ragged
}

///|
fn petal_point(
  u : Float,
  v : Float,
  params : FixedArray[Int32],
  seed : Int32,
) -> (Float, Float, Float) {
  let spread = mesh_param(params, 10)
  let twist = mesh_param(params, 11)
  let angle = u * mesh_param(params, 5) * (1.0F + spread * v) + twist * v
  let noise_amp = mesh_param(params, 7)
  let lift = v * v
  let radial = mesh_param(params, 2) +
    mesh_param(params, 3) * lift +
    mesh_param(params, 6) * lift * v +
    noise_amp * v * mesh_fbm(u * 2.2F, v * 2.6F, seed)
  let rise = petal_reach(u, params, seed) * v +
    noise_amp * 0.6F * v * mesh_fbm(u * 3.1F + 7.7F, v * 3.3F, seed + 31)
  (radial * mesh_cos(angle), rise, radial * mesh_sin(angle))
}

///|
fn petal_normal(
  u : Float,
  v : Float,
  params : FixedArray[Int32],
  seed : Int32,
) -> (Float, Float, Float) {
  let step = 1.0F / 512.0F
  let low_u = if u - step < -1.0F { -1.0F } else { u - step }
  let high_u = if u + step > 1.0F { 1.0F } else { u + step }
  let low_v = if v - step < 0.0F { 0.0F } else { v - step }
  let high_v = if v + step > 1.0F { 1.0F } else { v + step }
  let (ax, ay, az) = petal_point(high_u, v, params, seed)
  let (bx, by, bz) = petal_point(low_u, v, params, seed)
  let (cx, cy, cz) = petal_point(u, high_v, params, seed)
  let (dx, dy, dz) = petal_point(u, low_v, params, seed)
  let du_x = ax - bx
  let du_y = ay - by
  let du_z = az - bz
  let dv_x = cx - dx
  let dv_y = cy - dy
  let dv_z = cz - dz
  mesh_unit(
    du_y * dv_z - du_z * dv_y,
    du_z * dv_x - du_x * dv_z,
    du_x * dv_y - du_y * dv_x,
  )
}

///|
fn build_petal(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let columns = params[0]
  let rows = params[1]
  let half_angle = mesh_param(params, 5)
  let height = mesh_param(params, 4)
  let thickness = mesh_param(params, 8)
  let seed = params[9]
  if !valid_segments(columns, 2) ||
    !valid_segments(rows, 2) ||
    !(half_angle > 0.0F) ||
    half_angle > HALF_TURN ||
    !(height > 0.0F) ||
    !(thickness > 0.0F) ||
    mesh_param(params, 2) < 0.0F ||
    mesh_param(params, 3) < 0.0F ||
    mesh_param(params, 6) < 0.0F ||
    mesh_param(params, 7) < 0.0F ||
    mesh_abs(mesh_param(params, 12)) >= 1.0F ||
    mesh_param(params, 13) < 0.0F ||
    mesh_param(params, 13) > 1.0F ||
    data.length() != 0 {
    return Err(ERR_INVALID_VALUE)
  }
  let builder = MeshBuilder::new()
  let stride = columns + 1
  let face = stride * (rows + 1)
  for side in 0..<2 {
    let sign = if side == 0 { 1.0F } else { -1.0F }
    for row in 0..<=rows {
      let v = mesh_ratio(row, rows)
      for column in 0..<=columns {
        let u = mesh_ratio(column, columns) * 2.0F - 1.0F
        let (px, py, pz) = petal_point(u, v, params, seed)
        let (nx, ny, nz) = petal_normal(u, v, params, seed)
        ignore(
          builder.vertex(
            px + nx * thickness * sign,
            py + ny * thickness * sign,
            pz + nz * thickness * sign,
            nx * sign,
            ny * sign,
            nz * sign,
            mesh_ratio(column, columns),
            v,
          ),
        )
      }
    }
  }
  builder.grid(0, columns, rows, false)
  builder.grid(face, columns, rows, true)
  for column in 0..<columns {
    builder.quad(column, face + column, face + column + 1, column + 1)
    let top = rows * stride
    builder.quad(
      top + column,
      top + column + 1,
      face + top + column + 1,
      face + top + column,
    )
  }
  for row in 0..<rows {
    let low = row * stride
    builder.quad(low, low + stride, face + low + stride, face + low)
    let edge = low + columns
    builder.quad(edge + stride, edge, face + edge, face + edge + stride)
  }
  Ok(builder)
}

///|
fn mesh_exp(value : Float) -> Float {
  Float::from_double(@math.exp(value.to_double()))
}

///|
pub fn ripple_height(x : Float, z : Float, field : FixedArray[Float]) -> Float {
  let radius = (x * x + z * z).sqrt()
  let mound = radius / field[1]
  let ring = (radius - field[2]) / field[3]
  let mut height = field[0] * mesh_exp(-mound * mound) -
    field[4] * mesh_exp(-ring * ring)
  if radius > field[2] {
    let travel = radius - field[2]
    height += field[5] *
      mesh_sin(field[6] * travel) *
      mesh_exp(-(travel / field[7]))
  }

  let seed = field[10].to_int()
  height + field[8] * mesh_fbm(x * field[9] + 3.0F, z * field[9], seed)
}

///|
fn build_ripple(
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Result[MeshBuilder, Int32] {
  let segments = params[0]
  let rings = params[1]
  let radius = mesh_param(params, 2)
  let power = mesh_param(params, 3)
  if !valid_segments(segments, 3) ||
    !valid_segments(rings, 1) ||
    !(radius > 0.0F) ||
    !(power >= 1.0F) ||
    power > 4.0F ||
    data.length() != RIPPLE_FIELDS ||
    !(data[1] > 0.0F) ||
    !(data[3] > 0.0F) ||
    !(data[7] > 0.0F) ||
    data[8] < 0.0F {
    return Err(ERR_INVALID_VALUE)
  }
  for value in data {
    if !mesh_finite(value) {
      return Err(ERR_INVALID_VALUE)
    }
  }
  let builder = MeshBuilder::new()
  let step = radius / 256.0F
  for ring in 0..<=rings {
    let distance = radius * @math.powf(mesh_ratio(ring, rings), power)
    for segment in 0..<=segments {
      let angle = TWO_PI * mesh_ratio(segment, segments)
      let x = distance * mesh_cos(angle)
      let z = distance * mesh_sin(angle)
      let east = ripple_height(x + step, z, data)
      let west = ripple_height(x - step, z, data)
      let south = ripple_height(x, z + step, data)
      let north = ripple_height(x, z - step, data)
      let (nx, ny, nz) = mesh_unit(
        -(east - west) / (2.0F * step),
        1.0F,
        -(south - north) / (2.0F * step),
      )
      ignore(
        builder.vertex(
          x,
          ripple_height(x, z, data),
          z,
          nx,
          ny,
          nz,
          x / (2.0F * radius) + 0.5F,
          z / (2.0F * radius) + 0.5F,
        ),
      )
    }
  }
  builder.grid(0, segments, rings, false)
  Ok(builder)
}
