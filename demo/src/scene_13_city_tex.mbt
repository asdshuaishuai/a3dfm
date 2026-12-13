///|
// The city's textures, written texel by texel once per page session: a wall atlas
// with its windows and the same layout as a glow map, roof tiles, the stone of
// the castle with its arrow slits, a round tower's wall, and a banner. The city
// walks its visitors up to its walls, so the colour maps carry twice the texels
// a panorama alone would need (the glow maps hold soft blocks of light and stay):
// the chapter declares the hero asset tier for them.
const CITY_ATLAS_W : Int32 = 1152

///|
const CITY_ATLAS_H : Int32 = 768

///|
// a hash of three numbers as a fraction in [0, 1): the same numbers always give
// the same one, so the lit windows are the same on every visit
fn city_hash(a : Float, b : Float, c : Float) -> Float {
  let value = s_sin(a * 12.9898F + b * 78.233F + c * 37.719F) * 43758.5453F
  value - value.floor()
}

///|
fn city_shade(colour : Int32, factor : Float) -> Int32 {
  let r = (s_clamp01(Float::from_int((colour >> 16) & 255) / 255.0F * factor) *
  255.0F +
  0.5F).to_int()
  let g = (s_clamp01(Float::from_int((colour >> 8) & 255) / 255.0F * factor) *
  255.0F +
  0.5F).to_int()
  let b = (s_clamp01(Float::from_int(colour & 255) / 255.0F * factor) * 255.0F +
  0.5F).to_int()
  (r << 16) | (g << 8) | b
}

///|
fn city_store(data : JsUint8Array, at : Int32, colour : Int32) -> Unit {
  u8_set(data, at, (colour >> 16) & 255)
  u8_set(data, at + 1, (colour >> 8) & 255)
  u8_set(data, at + 2, colour & 255)
  u8_set(data, at + 3, 255)
}

///|
// 0 outside a window, 1 in its frame, 2 in its glass; `du` across and `dv` up
// from its centre. The top is a round arch of the window's own width.
fn city_window(du : Float, dv : Float, half_w : Float, half_h : Float) -> Int32 {
  let arch = half_w
  let spring = half_h - arch
  let round = if dv > spring {
    du * du + (dv - spring) * (dv - spring) <= arch * arch
  } else {
    true
  }
  if s_abs(du) > half_w || dv < -half_h || dv > half_h || !round {
    return 0
  }
  let frame = half_w - 0.012F
  let edge = s_abs(du) > frame ||
    dv < -half_h + 0.012F ||
    (dv > spring && du * du + (dv - spring) * (dv - spring) > frame * frame)
  if edge {
    1
  } else {
    2
  }
}

///|
// One wall of a house at (u, v), u across it and v up it: plaster between dark
// timbers, three floors of arched windows in three columns and, on the faces
// that look out, a door with an arch. The second number is what the wall gives
// off: the lit windows, warm.
fn city_wall_texel(u : Float, v : Float, face : Int32) -> (Int32, Int32) {
  let grain = city_hash(
    (u * 73.0F).floor(),
    (v * 73.0F).floor(),
    Float::from_int(face),
  )
  let plaster = city_shade(0xDAD2C4, 0.94F + grain * 0.1F)
  let timber = city_shade(0x4A3426, 0.86F + grain * 0.24F)
  let mut colour = plaster
  let mut glow = 0
  if face == 2 || face == 3 {
    colour = city_shade(0x8C8068, 0.9F + grain * 0.16F)
    return (colour, glow)
  }
  // the frame: the four edges and a rail under each floor of windows
  if u < 0.016F ||
    u > 0.984F ||
    v < 0.022F ||
    v > 0.982F ||
    s_abs(v - 0.075F) < 0.009F ||
    s_abs(v - 0.4F) < 0.009F ||
    s_abs(v - 0.695F) < 0.009F {
    colour = timber
  }
  // the door stands where the middle window of the ground floor would be
  let door_part = if face == 5 || face == 0 || face == 1 {
    city_window(u - 0.5F, v - 0.235F, 0.07F, 0.15F)
  } else {
    0
  }
  if door_part == 1 {
    colour = timber
  } else if door_part == 2 {
    if v > 0.335F {
      // the fanlight over the door
      colour = 0xFFC070
      glow = 0xC07830
    } else if u * 30.0F % 1.0F < 0.14F {
      colour = 0x241A12
    } else {
      colour = city_shade(0x5C4030, 0.88F + grain * 0.2F)
    }
  } else {
    for floor in 0..<3 {
      for column in 0..<3 {
        let du = u - (0.2F + Float::from_int(column) * 0.3F)
        let dv = v - (0.25F + Float::from_int(floor) * 0.295F)
        let key = Float::from_int(face * 31 + floor * 7 + column * 2)
        let lit = city_hash(key, 3.0F, 1.0F) < 0.58F
        match city_window(du, dv, 0.055F, 0.105F) {
          0 => ()
          1 => colour = timber
          _ =>
            if lit {
              let level = 0.7F + 0.4F * city_hash(key, 5.0F, 2.0F)
              colour = city_shade(0x6A3A10, level)
              glow = city_shade(0xFF9028, level)
            } else {
              colour = city_shade(0x3A4E66, 0.84F + grain * 0.24F)
            }
        }
      }
    }
  }
  (colour, glow)
}

///|
// The wall atlas: a 3 x 2 grid in the box atlas's order — +x, -x and the top on
// the upper row; the bottom, +z and -z on the lower one — a face 384 by 256
// texels. `share` 2 writes it at half the size.
fn city_wall_map(share : Int32, glow : Bool) -> JsUint8Array {
  let width = CITY_ATLAS_W / share
  let height = CITY_ATLAS_H / share
  let cell_w = 384 / share
  let cell_h = 256 / share
  let data = js_u8_array_new(width * height * 4)
  let mut at = 0
  for py in 0..<height {
    for px in 0..<width {
      let face = px / cell_w + 3 * (py / cell_h)
      let u = (Float::from_int(px % cell_w) + 0.5F) / Float::from_int(cell_w)
      // v runs up the wall: the first row of the image is the top of the cell
      let v = 1.0F -
        (Float::from_int(py % cell_h) + 0.5F) / Float::from_int(cell_h)
      let (colour, light) = city_wall_texel(u, v, face)
      city_store(data, at, if glow { light } else { colour })
      at += 4
    }
  }
  data
}

///|
fn city_wall_atlas() -> JsUint8Array {
  city_wall_map(1, false)
}

///|
// the glow map at half the size: it holds soft blocks of light and nothing fine
fn city_wall_glow() -> JsUint8Array {
  city_wall_map(2, true)
}

///|
// roof tiles: rows down the slope (u), half-round tiles side by side along the
// ridge (v), each row offset by half a tile
fn city_roof_texel(u : Float, v : Float) -> Int32 {
  let row = (u * 9.0F).floor()
  let shifted = v + 0.5F * (row % 2.0F) * 0.125F
  let column = (shifted * 8.0F).floor()
  let across = shifted * 8.0F - column
  let down = u * 9.0F - row
  let variation = 0.82F + 0.3F * city_hash(column, row, 4.0F)
  // the rounded tile: bright on its crown, dark where it meets the next one
  let crown = 1.0F - 2.2F * (across - 0.5F) * (across - 0.5F)
  let lip = if down < 0.12F { 0.55F } else { 0.96F + 0.12F * (down - 0.12F) }
  city_shade(0xFFFFFF, variation * crown * lip)
}

///|
fn city_roof_tiles() -> JsUint8Array {
  let data = js_u8_array_new(256 * 256 * 4)
  let mut at = 0
  for py in 0..<256 {
    for px in 0..<256 {
      city_store(
        data,
        at,
        city_roof_texel(
          (Float::from_int(px) + 0.5F) / 256.0F,
          (Float::from_int(py) + 0.5F) / 256.0F,
        ),
      )
      at += 4
    }
  }
  data
}

///|
// One face of castle stone at (u, v): courses of blocks with mortar between
// them and, on the walls, an arrow slit with a cross at its middle. The second
// number is what the slit gives off when a light is behind it.
fn city_stone_texel(u : Float, v : Float, face : Int32) -> (Int32, Int32) {
  let course = (v * 8.0F).floor()
  let shifted = u + 0.5F * (course % 2.0F) * 0.25F
  let block = (shifted * 4.0F).floor()
  let joint = shifted * 4.0F - block < 0.035F || v * 8.0F - course < 0.07F
  let grain = city_hash(
    (u * 90.0F).floor(),
    (v * 90.0F).floor(),
    Float::from_int(face),
  )
  let mut colour = if joint {
    city_shade(0x3C3A38, 0.9F + grain * 0.2F)
  } else {
    city_shade(
      0x8C8A84,
      0.78F +
      0.32F * city_hash(block, course, Float::from_int(face)) +
      grain * 0.08F,
    )
  }
  let mut glow = 0
  if face != 2 && face != 3 {
    let du = u - 0.5F
    let dv = v - 0.52F
    let slit = s_abs(du) < 0.022F && s_abs(dv) < 0.2F
    let cross = s_abs(du) < 0.07F && s_abs(dv) < 0.02F
    if slit || cross {
      let lit = city_hash(Float::from_int(face), 9.0F, 3.0F) < 0.7F
      if lit {
        colour = 0xFFC070
        glow = 0xFFB050
      } else {
        colour = 0x14161A
      }
    }
  }
  (colour, glow)
}

///|
// the castle's atlas in the box atlas's order, cells of 128 texels
fn city_stone_atlas(glow~ : Bool = false) -> JsUint8Array {
  // the glow map at half the size: it holds soft blocks of light and nothing fine
  let cell = if glow { 128 } else { 256 }
  let width = 3 * cell
  let height = 2 * cell
  let data = js_u8_array_new(width * height * 4)
  let mut at = 0
  for py in 0..<height {
    for px in 0..<width {
      let face = px / cell + 3 * (py / cell)
      let u = (Float::from_int(px % cell) + 0.5F) / Float::from_int(cell)
      let v = 1.0F - (Float::from_int(py % cell) + 0.5F) / Float::from_int(cell)
      let (colour, light) = city_stone_texel(u, v, face)
      city_store(data, at, if glow { light } else { colour })
      at += 4
    }
  }
  data
}

///|
// a round tower's wall in the cylinder atlas's order: the side on the upper
// half with three lit windows round it, the two caps plain below
fn city_tower_atlas(glow~ : Bool = false) -> JsUint8Array {
  let side = if glow { 256 } else { 512 }
  let data = js_u8_array_new(side * side * 4)
  let mut at = 0
  for py in 0..<side {
    for px in 0..<side {
      let u = (Float::from_int(px) + 0.5F) / Float::from_int(side)
      let v = 1.0F - (Float::from_int(py) + 0.5F) / Float::from_int(side)
      let (colour, light) = if v < 0.5F {
        (city_shade(0x55524E, 0.9F), 0)
      } else {
        city_stone_texel(u, (v - 0.5F) * 2.0F, 4)
      }
      city_store(data, at, if glow { light } else { colour })
      at += 4
    }
  }
  data
}

///|
// a banner: two stripes of the city's colour and a star in the middle
fn city_banner_texel(u : Float, v : Float, colour : Int32) -> Int32 {
  let star_x = u - 0.5F
  let star_y = (v - 0.5F) * 1.5F
  let reach = 0.3F *
    (
      0.55F +
      0.45F * s_abs(s_cos(star_y * 9.0F + s_atan2(star_y, star_x) * 4.0F))
    )
  if s_abs(star_x) * 0.9F + s_abs(star_y) < reach {
    0xF2D878
  } else if v < 0.17F || v > 0.83F {
    city_shade(colour, 0.7F)
  } else {
    city_shade(colour, 1.0F - 0.12F * (u * 40.0F) % 1.0F)
  }
}

///|
fn city_banner(colour : Int32) -> JsUint8Array {
  let data = js_u8_array_new(96 * 64 * 4)
  let mut at = 0
  for py in 0..<64 {
    for px in 0..<96 {
      city_store(
        data,
        at,
        city_banner_texel(
          (Float::from_int(px) + 0.5F) / 96.0F,
          1.0F - (Float::from_int(py) + 0.5F) / 64.0F,
          colour,
        ),
      )
      at += 4
    }
  }
  data
}

///|
// stone without windows, for the quay, the bridge and whatever repeats it
fn city_rock_texel(u : Float, v : Float) -> Int32 {
  let course = (v * 6.0F).floor()
  let shifted = (u + 0.5F * (course % 2.0F) * 0.25F) % 1.0F
  let block = (shifted * 4.0F).floor()
  let joint = shifted * 4.0F - block < 0.04F || v * 6.0F - course < 0.08F
  let grain = city_hash((u * 70.0F).floor(), (v * 70.0F).floor(), 21.0F)
  if joint {
    city_shade(0x3E3C38, 0.9F + grain * 0.2F)
  } else {
    city_shade(
      0x8E8B84,
      0.8F + 0.3F * city_hash(block, course, 22.0F) + grain * 0.08F,
    )
  }
}

///|
fn city_rock() -> JsUint8Array {
  let data = js_u8_array_new(128 * 128 * 4)
  let mut at = 0
  for py in 0..<128 {
    for px in 0..<128 {
      city_store(
        data,
        at,
        city_rock_texel(
          (Float::from_int(px) + 0.5F) / 128.0F,
          (Float::from_int(py) + 0.5F) / 128.0F,
        ),
      )
      at += 4
    }
  }
  data
}

///|
// falling water for a sheet that hangs below an island and adds its light to
// what is behind it: bright streaks down it (v) on black, each lane its own
// length of run. It tiles in both directions, so the sheet can scroll it.
fn city_fall() -> JsUint8Array {
  let data = js_u8_array_new(64 * 128 * 4)
  let mut at = 0
  for py in 0..<128 {
    for px in 0..<64 {
      let u = (Float::from_int(px) + 0.5F) / 64.0F
      let v = (Float::from_int(py) + 0.5F) / 128.0F
      let lane = (u * 16.0F).floor()
      let key = city_hash(lane, 2.0F, 31.0F)
      let phase = key * 6.2831855F
      let across = u * 16.0F - lane
      let soft = s_sin(across * 3.1415927F)
      let run = 0.5F +
        0.5F *
        s_sin(v * 12.566371F + phase) *
        s_sin(v * 18.849556F + phase * 1.7F)
      let level = s_clamp01(
        soft * (0.25F + 0.75F * key) * (0.4F + 0.6F * run) * 1.9F,
      )
      city_store_level(data, at, (level * 255.0F + 0.5F).to_int())
      at += 4
    }
  }
  data
}

///|
fn city_store_level(data : JsUint8Array, at : Int32, level : Int32) -> Unit {
  u8_set(data, at, level)
  u8_set(data, at + 1, level)
  u8_set(data, at + 2, level)
  u8_set(data, at + 3, 255)
}

///|
// value noise that tiles over the unit square, `cells` lattice points to a side
fn city_tiled_noise(u : Float, v : Float, cells : Float, seed : Float) -> Float {
  let x = u * cells
  let y = v * cells
  let gx = x.floor()
  let gy = y.floor()
  let fx = s_smooth(x - gx)
  let fy = s_smooth(y - gy)
  let corner = fn(a : Float, b : Float) -> Float {
    city_hash((a % cells + cells) % cells, (b % cells + cells) % cells, seed)
  }
  let a = corner(gx, gy)
  let b = corner(gx + 1.0F, gy)
  let c = corner(gx, gy + 1.0F)
  let d = corner(gx + 1.0F, gy + 1.0F)
  let near = a + (b - a) * fx
  let far = c + (d - c) * fx
  near + (far - near) * fy
}

///|
// the ground's detail: soft mottling in grey, meant to be multiplied by the
// ground's own colour at each vertex
fn city_ground_detail() -> JsUint8Array {
  let data = js_u8_array_new(256 * 256 * 4)
  let mut at = 0
  for py in 0..<256 {
    for px in 0..<256 {
      let u = Float::from_int(px) / 256.0F
      let v = Float::from_int(py) / 256.0F
      let broad = city_tiled_noise(u, v, 4.0F, 71.0F)
      let mid = city_tiled_noise(u, v, 12.0F, 72.0F)
      let fine = city_tiled_noise(u, v, 48.0F, 73.0F)
      let level = 0.62F + 0.22F * broad + 0.12F * mid + 0.06F * fine
      let value = (s_clamp01(level) * 255.0F + 0.5F).to_int()
      city_store_level(data, at, value)
      at += 4
    }
  }
  data
}

///|
// the light along the lighthouse's beam: all of it where it leaves the lamp
// (the first row) and nothing at its tip (the last)
fn city_beam_light() -> JsUint8Array {
  let data = js_u8_array_new(4 * 64 * 4)
  let mut at = 0
  for py in 0..<64 {
    let v = (Float::from_int(py) + 0.5F) / 64.0F
    let level = ((1.0F - v) * (1.0F - v) * 255.0F + 0.5F).to_int()
    for _ in 0..<4 {
      city_store_level(data, at, level)
      at += 4
    }
  }
  data
}
