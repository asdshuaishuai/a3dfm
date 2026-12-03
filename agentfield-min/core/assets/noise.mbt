///|
pub const NOISE_SIDE : Int32 = 48

///|
pub const NOISE_GENERATOR : Int32 = 1

///|
pub const NOISE_VALUE_PERIOD : Int32 = 6

///|
pub const NOISE_CELL_PERIOD : Int32 = 12

///|
pub const NOISE_CHANNELS : Int32 = 4

///|
pub fn noise_hash3(x : Int32, y : Int32, z : Int32, seed : Int32) -> Int32 {
  let mut value = x * 374_761_393 +
    y * 668_265_263 +
    z * 1_274_121_77 +
    seed * 2_143_262_521
  value = (value ^ (value >> 13)) * 1_274_126_177
  value ^ (value >> 16)
}

///|
fn noise_wrap(cell : Int32, period : Int32) -> Int32 {
  (cell % period + period) % period
}

///|
fn noise_lattice(x : Int32, y : Int32, z : Int32, seed : Int32) -> Float {
  Float::from_int(noise_hash3(x, y, z, seed) & 0xFFFF) / 32767.5F - 1.0F
}

///|
pub fn tile_value_noise3(
  x : Float,
  y : Float,
  z : Float,
  period : Int32,
  seed : Int32,
) -> Float {
  let fx = x.floor()
  let fy = y.floor()
  let fz = z.floor()
  let sx = quintic(x - fx)
  let sy = quintic(y - fy)
  let sz = quintic(z - fz)
  let ix = fx.to_int()
  let iy = fy.to_int()
  let iz = fz.to_int()
  let corner = fn(dx : Int32, dy : Int32, dz : Int32) -> Float {
    noise_lattice(
      noise_wrap(ix + dx, period),
      noise_wrap(iy + dy, period),
      noise_wrap(iz + dz, period),
      seed,
    )
  }
  let c000 = corner(0, 0, 0)
  let c100 = corner(1, 0, 0)
  let c010 = corner(0, 1, 0)
  let c110 = corner(1, 1, 0)
  let c001 = corner(0, 0, 1)
  let c101 = corner(1, 0, 1)
  let c011 = corner(0, 1, 1)
  let c111 = corner(1, 1, 1)
  let x00 = c000 * (1.0F - sx) + c100 * sx
  let x10 = c010 * (1.0F - sx) + c110 * sx
  let x01 = c001 * (1.0F - sx) + c101 * sx
  let x11 = c011 * (1.0F - sx) + c111 * sx
  let y0 = x00 * (1.0F - sy) + x10 * sy
  let y1 = x01 * (1.0F - sy) + x11 * sy
  y0 * (1.0F - sz) + y1 * sz
}

///|
pub fn tile_worley3(
  x : Float,
  y : Float,
  z : Float,
  period : Int32,
  seed : Int32,
) -> Float {
  let bx = (x - 0.5F).floor().to_int()
  let by = (y - 0.5F).floor().to_int()
  let bz = (z - 0.5F).floor().to_int()
  let mut best = 1.0e9F
  for dx in 0..<2 {
    for dy in 0..<2 {
      for dz in 0..<2 {
        let cx = bx + dx
        let cy = by + dy
        let cz = bz + dz
        let wx = noise_wrap(cx, period)
        let wy = noise_wrap(cy, period)
        let wz = noise_wrap(cz, period)
        let px = Float::from_int(cx) +
          0.5F +
          (
            Float::from_int(noise_hash3(wx, wy, wz, seed) & 0xFFFF) / 65535.0F -
            0.5F
          ) *
          0.5F
        let py = Float::from_int(cy) +
          0.5F +
          (
            Float::from_int(noise_hash3(wx, wy, wz, seed + 7919) & 0xFFFF) /
            65535.0F -
            0.5F
          ) *
          0.5F
        let pz = Float::from_int(cz) +
          0.5F +
          (
            Float::from_int(noise_hash3(wx, wy, wz, seed + 104729) & 0xFFFF) /
            65535.0F -
            0.5F
          ) *
          0.5F
        let ex = px - x
        let ey = py - y
        let ez = pz - z
        let distance = ex * ex + ey * ey + ez * ez
        if distance < best {
          best = distance
        }
      }
    }
  }
  let value = 1.0F - best.sqrt() / 0.75F
  if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
}

///|
fn noise_byte(value : Float) -> Byte {
  (value.clamp(min=0.0F, max=255.0F) + 0.5F).to_int().to_byte()
}

///|
pub fn build_noise_texture(side : Int32, seed : Int32) -> FixedArray[Byte] {
  let pixels : FixedArray[Byte] = FixedArray::make(
    side * side * side * NOISE_CHANNELS,
    (0).to_byte(),
  )
  let cells = Float::from_int(NOISE_VALUE_PERIOD)
  let fine = Float::from_int(NOISE_CELL_PERIOD)
  for k in 0..<side {
    let w = (Float::from_int(k) + 0.5F) / Float::from_int(side)
    for j in 0..<side {
      let v = (Float::from_int(j) + 0.5F) / Float::from_int(side)
      for i in 0..<side {
        let u = (Float::from_int(i) + 0.5F) / Float::from_int(side)
        let base = ((k * side + j) * side + i) * NOISE_CHANNELS
        let coarse_value = tile_value_noise3(
          u * cells,
          v * cells,
          w * cells,
          NOISE_VALUE_PERIOD,
          seed,
        )
        let coarse_cell = tile_worley3(
          u * cells,
          v * cells,
          w * cells,
          NOISE_VALUE_PERIOD,
          seed + 101,
        )
        let fine_value = tile_value_noise3(
          u * fine,
          v * fine,
          w * fine,
          NOISE_CELL_PERIOD,
          seed + 7,
        )
        let fine_cell = tile_worley3(
          u * fine,
          v * fine,
          w * fine,
          NOISE_CELL_PERIOD,
          seed + 303,
        )
        pixels[base] = noise_byte((coarse_value + 1.0F) * 127.5F)
        pixels[base + 1] = noise_byte(coarse_cell * 255.0F)
        pixels[base + 2] = noise_byte((fine_value + 1.0F) * 127.5F)
        pixels[base + 3] = noise_byte(fine_cell * 255.0F)
      }
    }
  }
  pixels
}

///|
pub fn noise_texture_hash(side : Int32, seed : Int32) -> UInt64 {
  let mut hash = hash_u64(0x9E37_79B9_7F4A_7C15UL, NOISE_GENERATOR.to_uint64())
  hash = hash_u64(hash, side.to_uint64())
  hash_u64(hash, seed.reinterpret_as_uint().to_uint64())
}
