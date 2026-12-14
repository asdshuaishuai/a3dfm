///|
// Organic shapes for the page's creatures and trees: a loft along a curve — a
// body, a horn, a branch, a root — with a frame carried along it, a band on its
// skin for a belly or a web, cards for leaves, and maps written texel by texel
// from a relief that tiles. A loft goes into a FolkMesh, so it can be skinned
// like a figure, or its vertices and indices go up as they are

priv struct OrganicStation {
  at : Vec3F
  side : Vec3F
  up : Vec3F
  along : Vec3F
  wide : Float
  high : Float
  slope : Float
  first : Int32
  second : Int32
  share : Float
  distance : Float
}

///|
fn o_add(a : Vec3F, b : Vec3F) -> Vec3F {
  s_v(a.x + b.x, a.y + b.y, a.z + b.z)
}

///|
fn o_sub(a : Vec3F, b : Vec3F) -> Vec3F {
  s_v(a.x - b.x, a.y - b.y, a.z - b.z)
}

///|
fn o_scale(a : Vec3F, by : Float) -> Vec3F {
  s_v(a.x * by, a.y * by, a.z * by)
}

///|
fn o_lerp(a : Vec3F, b : Vec3F, t : Float) -> Vec3F {
  o_add(a, o_scale(o_sub(b, a), t))
}

///|
fn o_dot(a : Vec3F, b : Vec3F) -> Float {
  a.x * b.x + a.y * b.y + a.z * b.z
}

///|
fn o_cross(a : Vec3F, b : Vec3F) -> Vec3F {
  s_v(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
}

///|
fn o_length(a : Vec3F) -> Float {
  (a.x * a.x + a.y * a.y + a.z * a.z).sqrt()
}

///|
fn o_norm(a : Vec3F) -> Vec3F {
  let length = o_length(a)
  if length > 0.000001F {
    o_scale(a, 1.0F / length)
  } else {
    s_v(0.0F, 0.0F, 1.0F)
  }
}

///|
// the frame of a direction: `aside` across it, level with the ground, and `up`
fn o_level(along : Vec3F) -> (Vec3F, Vec3F) {
  let flat = o_cross(s_v(0.0F, 1.0F, 0.0F), along)
  let aside = if o_length(flat) > 0.0001F {
    o_norm(flat)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  (aside, o_cross(along, aside))
}

///|
// a point `t` of the way along a curve that runs through `points`, smooth at
// each of them
fn o_spline(points : Array[Vec3F], t : Float) -> Vec3F {
  let last = points.length() - 1
  let cut = if t < 0.0F { 0.0F } else if t > 1.0F { 1.0F } else { t }
  let scaled = cut * Float::from_int(last)
  let whole = scaled.floor().to_int()
  let index = if whole > last - 1 { last - 1 } else { whole }
  let rest = scaled - Float::from_int(index)
  let p0 = points[if index > 0 { index - 1 } else { 0 }]
  let p1 = points[index]
  let p2 = points[index + 1]
  let p3 = points[if index + 2 <= last { index + 2 } else { last }]
  let blend = fn(a : Float, b : Float, c : Float, d : Float) -> Float {
    0.5F *
    (
      2.0F * b +
      (c - a) * rest +
      (2.0F * a - 5.0F * b + 4.0F * c - d) * rest * rest +
      (3.0F * b - a - 3.0F * c + d) * rest * rest * rest
    )
  }
  s_v(
    blend(p0.x, p1.x, p2.x, p3.x),
    blend(p0.y, p1.y, p2.y, p3.y),
    blend(p0.z, p1.z, p2.z, p3.z),
  )
}

///|
// `count` joints along the curve through `points`, the first and the last on it
fn o_path(points : Array[Vec3F], count : Int32) -> Array[Vec3F] {
  let out : Array[Vec3F] = []
  for index in 0..<count {
    let t = if count > 1 {
      Float::from_int(index) / Float::from_int(count - 1)
    } else {
      0.0F
    }
    out.push(o_spline(points, t))
  }
  out
}

///|
// a list of `count` of one value
fn o_filled(count : Int32, value : Float) -> Array[Float] {
  let out : Array[Float] = []
  for _index in 0..<count {
    out.push(value)
  }
  out
}

///|
// a chain of `count` joints that bends with nothing
fn o_rigid(count : Int32) -> (Array[Int32], Array[Int32], Array[Float]) {
  let slots : Array[Int32] = []
  for _index in 0..<count {
    slots.push(0)
  }
  (slots, slots, o_filled(count, 0.0F))
}

///|
// The rings of a loft along `joints`: each carries the frame of the curve there
// and its two radii, `wide` across and `high` up. A joint follows bone
// `firsts[i]` and bone `seconds[i]` with a share of `shares[i]`. The frame is
// carried along the curve, which turns as the curve turns in depth: a limb
// that climbs while it bends rolls over (the dragon's neck, by a third of a
// half turn), and what was laid on its belly came out along a flank. `level`
// keeps every ring's across axis level with the ground instead
fn o_stations(
  joints : Array[Vec3F],
  wides : Array[Float],
  highs : Array[Float],
  firsts : Array[Int32],
  seconds : Array[Int32],
  shares : Array[Float],
  level~ : Bool = false,
) -> Array[OrganicStation] {
  let out : Array[OrganicStation] = []
  let count = joints.length()
  let mut aside = s_v(0.0F, 0.0F, 0.0F)
  let mut distance = 0.0F
  for index in 0..<count {
    let before = joints[if index > 0 { index - 1 } else { 0 }]
    let after = joints[if index + 1 < count { index + 1 } else { count - 1 }]
    let along = o_norm(o_sub(after, before))
    let carried = o_sub(aside, o_scale(along, o_dot(aside, along)))
    aside = if level || o_length(carried) <= 0.0001F {
      o_level(along).0
    } else {
      o_norm(carried)
    }
    let reach = o_length(o_sub(after, before))
    let wide_before = wides[if index > 0 { index - 1 } else { 0 }]
    let wide_after = wides[if index + 1 < count {
        index + 1
      } else {
        count - 1
      }]
    let high_before = highs[if index > 0 { index - 1 } else { 0 }]
    let high_after = highs[if index + 1 < count {
        index + 1
      } else {
        count - 1
      }]
    let slope = if reach > 0.0001F {
      (wide_after - wide_before + (high_after - high_before)) * 0.5F / reach
    } else {
      0.0F
    }
    if index > 0 {
      distance = distance + o_length(o_sub(joints[index], joints[index - 1]))
    }
    out.push(OrganicStation::{
      at: joints[index],
      side: aside,
      up: o_cross(along, aside),
      along,
      wide: wides[index],
      high: highs[index],
      slope,
      first: firsts[index],
      second: seconds[index],
      share: shares[index],
      distance,
    })
  }
  out
}

///|
// The map's place round a hide whose map has a band in the middle of it (a
// belly's plates, from 0.38 to 0.62 of the way across) and scales on either
// side: the band must land once, on the belly, and never on a flank or the
// back. `belly` is the angle of the belly and `band` the band's half-width in
// turns of the ring. The band takes that arc, and the rest of the way round
// runs through the scales on one side of the map, from one edge of the band
// round to the other, so the scales are `across` of the map's over 0.76 of it
// round the hide
fn o_once(angle : Float, belly : Float, band : Float) -> Float {
  let turn = angle - belly
  let turn = turn - 6.2831853F * (turn / 6.2831853F).floor()
  let turn = if turn > 3.1415927F { turn - 6.2831853F } else { turn }
  let edge = band * 3.1415927F
  if s_abs(turn) <= edge {
    0.5F + turn * 0.12F / city_max(edge, 1.0e-6F)
  } else {
    let round = city_max(6.2831853F - 2.0F * edge, 1.0e-6F)
    let along = if turn > 0.0F { turn - edge } else { turn + 6.2831853F - edge }
    0.62F + 0.76F * along / round
  }
}

///|
// a vertex with its place in the map too
fn o_vertex(
  mesh : FolkMesh,
  position : Vec3F,
  normal : Vec3F,
  colour : Int32,
  first : Int32,
  second : Int32,
  share : Float,
  u : Float,
  v : Float,
) -> Unit {
  for
    value in [
      position.x,
      position.y,
      position.z,
      normal.x,
      normal.y,
      normal.z,
      u,
      v,
    ] {
    mesh.vertices.push(value)
  }
  for channel in 0..<3 {
    mesh.colours.push(
      Float::from_int((colour >> (16 - channel * 8)) & 255) / 255.0F,
    )
  }
  for slot in [first, second, 0, 0] {
    mesh.bones.push(slot)
  }
  for weight in [1.0F - share, share, 0.0F, 0.0F] {
    mesh.weights.push(weight)
  }
}

///|
// the section of a ring: a power below one squares it off
fn o_mould(value : Float, power : Float) -> Float {
  if value < 0.0F {
    0.0F - o_pow(0.0F - value, power)
  } else {
    o_pow(value, power)
  }
}

///|
// A skin over the stations: `sides` round, the same at every ring, its map
// repeated every `repeat` units along and `around` times round. `tint` says
// what each ring shows
fn o_skin(
  mesh : FolkMesh,
  stations : Array[OrganicStation],
  sides : Int32,
  repeat : Float,
  tint~ : (Int32) -> Int32,
  around~ : Float = 1.0F,
  turn~ : Float = 0.0F,
  boxy~ : Float = 0.0F,
) -> Unit {
  let power = 1.0F - boxy
  let flat = 1.0F - boxy * 0.5F
  for index in 0..<stations.length() {
    let station = stations[index]
    let colour = tint(index)
    for side in 0..<=sides {
      let angle = 6.2831853F * Float::from_int(side) / Float::from_int(sides) +
        turn
      let across = o_mould(s_cos(angle), power)
      let upward = o_mould(s_sin(angle), power)
      let toward = o_add(
        o_scale(station.side, across * station.wide),
        o_scale(station.up, upward * station.high),
      )
      let facing = o_add(
        o_add(
          o_scale(
            station.side,
            o_mould(s_cos(angle), flat) /
            (if station.wide > 0.001F { station.wide } else { 0.001F }),
          ),
          o_scale(
            station.up,
            o_mould(s_sin(angle), flat) /
            (if station.high > 0.001F { station.high } else { 0.001F }),
          ),
        ),
        o_scale(station.along, 0.0F - station.slope),
      )
      o_vertex(
        mesh,
        o_add(station.at, toward),
        o_norm(facing),
        colour,
        station.first,
        station.second,
        station.share,
        around * Float::from_int(side) / Float::from_int(sides),
        station.distance / repeat,
      )
    }
  }
  folk_grid(mesh, stations.length() - 1, sides)
}

///|
// a loft along the curve through `points`, rigid on the bone `slot` (0 for
// none): `count` joints, its radius `radius(t)` of the way along, `flat` times
// as high as wide
fn o_limb(
  mesh : FolkMesh,
  points : Array[Vec3F],
  count : Int32,
  radius : (Float) -> Float,
  sides : Int32,
  repeat : Float,
  flat~ : Float = 1.0F,
  around~ : Float = 1.0F,
  turn~ : Float = 0.0F,
  boxy~ : Float = 0.0F,
  slot~ : Int32 = 0,
  tint~ : (Float) -> Int32,
) -> Array[OrganicStation] {
  let joints = o_path(points, count)
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  let (firsts, seconds, shares) = o_rigid(count)
  for index in 0..<count {
    firsts[index] = slot
    seconds[index] = slot
  }
  for index in 0..<count {
    let t = if count > 1 {
      Float::from_int(index) / Float::from_int(count - 1)
    } else {
      0.0F
    }
    let reach = radius(t)
    wides.push(reach)
    highs.push(reach * flat)
  }
  let stations = o_stations(joints, wides, highs, firsts, seconds, shares)
  o_skin(
    mesh,
    stations,
    sides,
    repeat,
    tint=fn(index : Int32) -> Int32 {
      tint(Float::from_int(index) / Float::from_int(count - 1))
    },
    around~,
    turn~,
    boxy~,
  )
  stations
}

///|
// `count` cards strewn through an ellipsoid of radii `reach` round `centre`,
// each half `size` across and `size * tall` up, turned its own way and leaning
// on the bone `slot`, into `mesh`; a card with `both` has a face that looks
// out of either side, lit from the way it is seen
fn o_cards(
  mesh : FolkMesh,
  slot : Int32,
  centre : Vec3F,
  reach : Vec3F,
  size : Float,
  count : Int32,
  seed : Int32,
  tint : (Int32) -> Int32,
  lean~ : Float = 1.6F,
  tall~ : Float = 1.0F,
  both~ : Bool = false,
  keep~ : Array[Vec3F] = [],
  clear~ : Float = 0.0F,
) -> Unit {
  for index in 0..<count {
    let a = city_hash(Float::from_int(seed), Float::from_int(index), 1.0F)
    let b = city_hash(Float::from_int(seed), Float::from_int(index), 2.0F)
    let c = city_hash(Float::from_int(seed), Float::from_int(index), 3.0F)
    let d = city_hash(Float::from_int(seed), Float::from_int(index), 4.0F)
    let e = city_hash(Float::from_int(seed), Float::from_int(index), 5.0F)
    let f = city_hash(Float::from_int(seed), Float::from_int(index), 6.0F)
    let direction = o_norm(
      s_v(b * 2.0F - 1.0F, c * 2.0F - 1.0F, d * 2.0F - 1.0F),
    )
    let reach_by = a * a
    let at = o_add(
      centre,
      s_v(
        direction.x * reach.x * reach_by,
        direction.y * reach.y * reach_by,
        direction.z * reach.z * reach_by,
      ),
    )
    // a card that would stand within `clear` of a point of `keep` is left
    // out: what something perches on, or a line of sight to it, stays open
    let mut blocked = false
    for point in keep {
      if o_length(o_sub(point, at)) < clear {
        blocked = true
      }
    }
    if blocked {
      continue
    }
    let facing = o_norm(s_v(e * 2.0F - 1.0F, lean + f, (d - 0.5F) * 2.0F))
    let right = o_norm(o_cross(facing, s_v(0.21F, 1.0F, 0.17F)))
    let upward = o_cross(right, facing)
    let colour = tint(index)
    let corners = [(0.0F, 0.0F), (1.0F, 0.0F), (0.0F, 1.0F), (1.0F, 1.0F)]
    for face in 0..<(if both { 2 } else { 1 }) {
      let toward = if face == 0 { facing } else { o_scale(facing, -1.0F) }
      let base = (mesh.vertices.length() / 8).to_int()
      for corner in corners {
        let (u, v) = corner
        let sx = u * 2.0F - 1.0F
        let sy = (v * 2.0F - 1.0F) * tall
        o_vertex(
          mesh,
          o_add(
            at,
            o_add(o_scale(right, size * sx), o_scale(upward, size * sy)),
          ),
          toward,
          colour,
          slot,
          0,
          0.0F,
          u,
          v,
        )
      }
      if face == 0 {
        s_triangles(
          mesh.indices,
          base,
          base + 1,
          base + 2,
          base + 1,
          base + 3,
          base + 2,
        )
      } else {
        s_triangles(
          mesh.indices,
          base,
          base + 2,
          base + 1,
          base + 1,
          base + 2,
          base + 3,
        )
      }
    }
  }
}

///|
// a relief: `side` to a side samples of a height that tiles, row by row
fn o_relief(side : Int32, height : (Float, Float) -> Float) -> Array[Float] {
  let field : Array[Float] = []
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    for column in 0..<side {
      field.push(height((Float::from_int(column) + 0.5F) * unit, v))
    }
  }
  field
}

///|
fn o_at(
  field : Array[Float],
  side : Int32,
  column : Int32,
  row : Int32,
) -> Float {
  let mut across = column % side
  if across < 0 {
    across = across + side
  }
  let mut along = row % side
  if along < 0 {
    along = along + side
  }
  field[along * side + across]
}

///|
// a byte of a channel in 0..1
fn o_byte(value : Float) -> Int32 {
  let cut = if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
  (cut * 255.0F + 0.5F).floor().to_int()
}

///|
// noise in 0..1 that tiles over the unit square, in `octaves` octaves from
// `cells` lattice points to a side

///|
// an integer hash to 0..1: multiplications that wrap and shifts that mix
fn o_hash(across : Int32, along : Int32, seed : Int32) -> Float {
  let mut mixed = across * 374761393 + along * 668265263 + seed * 2135248149
  mixed = (mixed ^ (mixed >> 13)) * 1274126177
  mixed = mixed ^ (mixed >> 16)
  Float::from_int(mixed & 16777215) / 16777216.0F
}

///|
// the lattice point under a coordinate, wrapped to the lattice's side
fn o_cell(at : Int32, cells : Int32) -> Int32 {
  let rest = at % cells
  if rest < 0 {
    rest + cells
  } else {
    rest
  }
}

///|
// value noise in 0..1 on a lattice of `cells` points to a side, smooth at
// every point of it, that tiles over the unit square
fn o_noise(u : Float, v : Float, cells : Int32, seed : Int32) -> Float {
  let x = u * Float::from_int(cells)
  let y = v * Float::from_int(cells)
  let column = x.floor().to_int()
  let row = y.floor().to_int()
  let rest_x = x - x.floor()
  let rest_y = y - y.floor()
  let ease_x = rest_x * rest_x * (3.0F - 2.0F * rest_x)
  let ease_y = rest_y * rest_y * (3.0F - 2.0F * rest_y)
  let here = o_cell(column, cells)
  let next = o_cell(column + 1, cells)
  let low = o_cell(row, cells)
  let high = o_cell(row + 1, cells)
  let near = o_hash(here, low, seed) +
    (o_hash(next, low, seed) - o_hash(here, low, seed)) * ease_x
  let far = o_hash(here, high, seed) +
    (o_hash(next, high, seed) - o_hash(here, high, seed)) * ease_x
  near + (far - near) * ease_y
}

///|
// noise in 0..1 that tiles over the unit square, in `octaves` octaves from
// `cells` lattice points to a side
fn o_fbm(
  u : Float,
  v : Float,
  cells : Float,
  seed : Float,
  octaves : Int32,
) -> Float {
  let mut sum = 0.0F
  let mut weight = 0.0F
  let mut reach = cells.to_int()
  let base = seed.to_int()
  let mut amplitude = 1.0F
  for octave in 0..<octaves {
    sum = sum + o_noise(u, v, reach, base + octave * 17) * amplitude
    weight = weight + amplitude
    reach = reach * 2
    amplitude = amplitude * 0.5F
  }
  sum / weight
}

///|
fn o_pow(base : Float, power : Float) -> Float {
  // a base a hair below zero is the rounding of sine at half a turn: it is zero
  @math.powf(if base < 0.0F { 0.0F } else { base }, power)
}

///|
fn o_abs(value : Float) -> Float {
  if value < 0.0F {
    0.0F - value
  } else {
    value
  }
}

///|
// a map of `side` to a side from what each texel holds
fn o_pixels(
  side : Int32,
  texel : (Float, Float) -> (Int32, Int32, Int32, Int32),
) -> JsUint8Array {
  let data = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    for column in 0..<side {
      let (r, g, b, a) = texel((Float::from_int(column) + 0.5F) * unit, v)
      let at = (row * side + column) * 4
      u8_set(data, at, r)
      u8_set(data, at + 1, g)
      u8_set(data, at + 2, b)
      u8_set(data, at + 3, a)
    }
  }
  data
}

///|
// a colour from three channels in 0..1
fn o_rgb(r : Float, g : Float, b : Float) -> Int32 {
  (o_byte(r) << 16) | (o_byte(g) << 8) | o_byte(b)
}

///|
// A skin pushed out by a relief: a vertex moves along its normal by `depth`
// times how far the relief stands above its middle, read where the vertex
// falls in the map. With rings close enough the relief shows in the silhouette.
// Over the last `lie` of the way the relief lies down, so the ring at the end
// is the bare section and another skin can close onto it
fn o_relief_skin(
  mesh : FolkMesh,
  stations : Array[OrganicStation],
  sides : Int32,
  repeat : Float,
  tint~ : (Int32) -> Int32,
  around~ : Float = 1.0F,
  relief~ : (Float, Float) -> Float,
  depth~ : Float,
  belly~ : Float = 0.0F,
  band~ : Float = 0.0F,
  lie~ : Float = 0.0F,
) -> Unit {
  for index in 0..<stations.length() {
    let station = stations[index]
    let colour = tint(index)
    for side in 0..<=sides {
      let angle = 6.2831853F * Float::from_int(side) / Float::from_int(sides)
      let across = s_cos(angle)
      let upward = s_sin(angle)
      let facing = o_norm(
        o_add(
          o_scale(
            station.side,
            across / (if station.wide > 0.001F { station.wide } else { 0.001F }),
          ),
          o_scale(
            station.up,
            upward / (if station.high > 0.001F { station.high } else { 0.001F }),
          ),
        ),
      )
      let u = if band > 0.0F {
        o_once(angle, belly, band)
      } else {
        around * Float::from_int(side) / Float::from_int(sides)
      }
      let v = station.distance / repeat
      let standing = if lie > 0.0F {
        s_sstep(
          0.0F,
          lie,
          stations[stations.length() - 1].distance - station.distance,
        )
      } else {
        1.0F
      }
      let lift = (relief(u, v) - 0.5F) * depth * standing
      o_vertex(
        mesh,
        o_add(
          o_add(
            station.at,
            o_add(
              o_scale(station.side, across * station.wide),
              o_scale(station.up, upward * station.high),
            ),
          ),
          o_scale(facing, lift),
        ),
        facing,
        colour,
        station.first,
        station.second,
        station.share,
        u,
        v,
      )
    }
  }
  folk_grid(mesh, stations.length() - 1, sides)
}

///|
// a limb whose skin a relief pushes out
fn o_limb_relief(
  mesh : FolkMesh,
  points : Array[Vec3F],
  count : Int32,
  radius : (Float) -> Float,
  sides : Int32,
  repeat : Float,
  flat~ : Float = 1.0F,
  around~ : Float = 1.0F,
  relief~ : (Float, Float) -> Float,
  depth~ : Float,
  tint~ : (Float) -> Int32,
) -> Unit {
  let joints = o_path(points, count)
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  let (firsts, seconds, shares) = o_rigid(count)
  for index in 0..<count {
    let t = if count > 1 {
      Float::from_int(index) / Float::from_int(count - 1)
    } else {
      0.0F
    }
    let reach = radius(t)
    wides.push(reach)
    highs.push(reach * flat)
  }
  let stations = o_stations(joints, wides, highs, firsts, seconds, shares)
  let ring = stations.length()
  o_relief_skin(
    mesh,
    stations,
    sides,
    repeat,
    tint=fn(index : Int32) -> Int32 {
      tint(Float::from_int(index) / Float::from_int(ring - 1))
    },
    around~,
    relief~,
    depth~,
  )
}

///|
// The plate a point of a jittered lattice lies on: how far it is from the
// lattice's nearest point, and from the line between two (nothing on the line)
fn o_plate(
  u : Float,
  v : Float,
  across : Int32,
  along : Int32,
  seed : Float,
) -> (Float, Float, Float) {
  let wide = Float::from_int(across)
  let deep = Float::from_int(along)
  let x = u * wide
  let y = v * deep
  let column = x.floor()
  let row = y.floor()
  let mut best = 9.0F
  let mut second = 9.0F
  let mut plate = 0.0F
  for dj in -1..<=1 {
    for di in -1..<=1 {
      let cx = column + Float::from_int(di)
      let cy = row + Float::from_int(dj)
      let wx = (cx % wide + wide) % wide
      let wy = (cy % deep + deep) % deep
      let grain = seed.to_int()
      let px = cx + o_hash(wx.to_int(), wy.to_int(), grain)
      let py = cy + o_hash(wx.to_int(), wy.to_int(), grain + 1)
      let dx = x - px
      let dy = y - py
      let d = (dx * dx + dy * dy).sqrt()
      if d < best {
        second = best
        best = d
        plate = o_hash(wx.to_int(), wy.to_int(), grain + 2)
      } else if d < second {
        second = d
      }
    }
  }
  (best, second - best, plate)
}

///|
// a blob: a sphere's grid, every vertex of it shared by its neighbours and
// pushed in or out by a field of its two angles, shaded smooth off that field
// and carrying one map over the whole of it. `rings` from pole to pole,
// `sides` round
fn o_blob(
  mesh : FolkMesh,
  at : Vec3F,
  scale : Vec3F,
  yaw : Float,
  rings : Int32,
  sides : Int32,
  field : (Float, Float) -> Float,
  tint~ : (Int32) -> Int32,
) -> Unit {
  let turn = s_cos(yaw)
  let bend = s_sin(yaw)
  let point = fn(theta : Float, phi : Float) -> Vec3F {
    let reach = field(theta, phi)
    let nx = s_sin(theta) * s_cos(phi) * reach
    let deep = s_sin(theta) * s_sin(phi) * reach
    let across = nx * scale.x
    let full = deep * scale.z
    s_v(
      at.x + across * turn + full * bend,
      at.y + s_cos(theta) * reach * scale.y,
      at.z + full * turn - across * bend,
    )
  }
  for ring in 0..<=rings {
    let theta = 3.1415927F * Float::from_int(ring) / Float::from_int(rings)
    let colour = tint(ring)
    for side in 0..<=sides {
      let phi = 6.2831853F * Float::from_int(side) / Float::from_int(sides)
      let here = point(theta, phi)
      let mut facing = o_cross(
        o_sub(point(theta, phi + 0.01F), point(theta, phi - 0.01F)),
        o_sub(point(theta + 0.01F, phi), point(theta - 0.01F, phi)),
      )
      if o_dot(facing, o_sub(here, at)) < 0.0F {
        facing = o_scale(facing, -1.0F)
      }
      o_vertex(
        mesh,
        here,
        o_norm(facing),
        colour,
        0,
        0,
        0.0F,
        Float::from_int(side) / Float::from_int(sides),
        Float::from_int(ring) / Float::from_int(rings),
      )
    }
  }
  folk_grid(mesh, rings, sides)
}

///|
// The field at twice the side: every sample of it, between its neighbours,
// raised by a fine `detail` read where it falls in the map, so one map carries
// two scales of a surface
fn o_refined(
  field : Array[Float],
  side : Int32,
  detail : (Float, Float) -> Float,
) -> Array[Float] {
  let fine = side * 2
  let span = Float::from_int(side)
  let out : Array[Float] = []
  for row in 0..<fine {
    let v = (Float::from_int(row) + 0.5F) / Float::from_int(fine)
    let fy = v * span - 0.5F
    let y0 = fy.floor()
    for column in 0..<fine {
      let u = (Float::from_int(column) + 0.5F) / Float::from_int(fine)
      let fx = u * span - 0.5F
      let x0 = fx.floor()
      let rest_x = fx - x0
      let rest_y = fy - y0
      let at_x = x0.to_int()
      let at_y = y0.to_int()
      let low = o_at(field, side, at_x, at_y)
      let near = low + (o_at(field, side, at_x + 1, at_y) - low) * rest_x
      let high = o_at(field, side, at_x, at_y + 1)
      let far = high + (o_at(field, side, at_x + 1, at_y + 1) - high) * rest_x
      out.push(near + (far - near) * rest_y + detail(u, v))
    }
  }
  out
}

///|
// how much of its sky a point of a relief sees: the steepest rise of the
// ground round it, in six directions, each as far as `reach` samples
fn o_sky(
  field : Array[Float],
  side : Int32,
  column : Int32,
  row : Int32,
  reach : Float,
) -> Float {
  let here = o_at(field, side, column, row)
  let mut open = 1.0F
  let steps_x = [1.0F, 0.5F, -0.5F, -1.0F, -0.5F, 0.5F]
  let steps_y = [0.0F, 0.8660254F, 0.8660254F, 0.0F, -0.8660254F, -0.8660254F]
  for turn in 0..<6 {
    let step_x = steps_x[turn]
    let step_y = steps_y[turn]
    let mut steepest = 0.0F
    for stride in 1..<=3 {
      let run = Float::from_int(stride * stride) * reach
      let rise = o_at(
          field,
          side,
          (Float::from_int(column) + step_x * run + 0.5F).floor().to_int(),
          (Float::from_int(row) + step_y * run + 0.5F).floor().to_int(),
        ) -
        here
      let slope = rise / run
      if slope > steepest {
        steepest = slope
      }
    }
    open = open * (1.0F - city_min(steepest * 30.0F, 0.8F))
  }
  open
}

///|
// a relief's bend at a texel: below zero on a ridge, above zero in a pit
fn o_bend(
  field : Array[Float],
  side : Int32,
  column : Int32,
  row : Int32,
) -> Float {
  (
    o_at(field, side, column + 1, row) +
    o_at(field, side, column - 1, row) +
    o_at(field, side, column, row + 1) +
    o_at(field, side, column, row - 1) -
    4.0F * o_at(field, side, column, row)
  ) *
  4.0F
}

///|
// A map from what each texel shows of a relief and of what is round it: where
// it is, how high it stands, how much sky it sees, whether it is a ridge or a
// pit, and how it slopes across and up the map
fn o_layered(
  field : Array[Float],
  shade : (Float, Float, Float, Float, Float, Float, Float) -> (
    Int32,
    Int32,
    Int32,
    Int32,
  ),
) -> JsUint8Array {
  let side = Float::from_int(field.length()).sqrt().to_int()
  let data = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  let reach = Float::from_int(side) / 100.0F
  let half = side / 2
  let skies : Array[Float] = []
  for sky_row in 0..<half {
    for sky_column in 0..<half {
      skies.push(o_sky(field, side, sky_column * 2, sky_row * 2, reach))
    }
  }
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    let sky_y = city_max(
      city_min(Float::from_int(row) * 0.5F - 0.25F, Float::from_int(half - 2)),
      0.0F,
    )
    let sky_row = sky_y.floor().to_int()
    for column in 0..<side {
      let u = (Float::from_int(column) + 0.5F) * unit
      let sky_x = city_max(
        city_min(
          Float::from_int(column) * 0.5F - 0.25F,
          Float::from_int(half - 2),
        ),
        0.0F,
      )
      let sky_column = sky_x.floor().to_int()
      let sky_low = skies[sky_row * half + sky_column] +
        (
          skies[sky_row * half + sky_column + 1] -
          skies[sky_row * half + sky_column]
        ) *
        (sky_x - sky_x.floor())
      let sky_high = skies[(sky_row + 1) * half + sky_column] +
        (
          skies[(sky_row + 1) * half + sky_column + 1] -
          skies[(sky_row + 1) * half + sky_column]
        ) *
        (sky_x - sky_x.floor())
      let sky = sky_low + (sky_high - sky_low) * (sky_y - sky_y.floor())
      let here = o_at(field, side, column, row)
      let across = (
          o_at(field, side, column + 1, row) -
          o_at(field, side, column - 1, row)
        ) /
        (2.0F * unit)
      let upward = (
          o_at(field, side, column, row + 1) -
          o_at(field, side, column, row - 1)
        ) /
        (2.0F * unit)

      let bend = o_bend(field, side, column, row)
      let (r, g, b, a) = shade(u, v, here, sky, bend, across, upward)
      let at = (row * side + column) * 4
      u8_set(data, at, r)
      u8_set(data, at + 1, g)
      u8_set(data, at + 2, b)
      u8_set(data, at + 3, a)
    }
  }
  data
}

///|
// the normal map of a relief at two scales, written the way the engine writes
// its own
fn o_normals(field : Array[Float], strength : Float) -> JsUint8Array {
  let side = Float::from_int(field.length()).sqrt().to_int()
  let data = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    for column in 0..<side {
      let across = (
          o_at(field, side, column + 1, row) -
          o_at(field, side, column - 1, row)
        ) /
        (2.0F * unit)
      let upward = (
          o_at(field, side, column, row + 1) -
          o_at(field, side, column, row - 1)
        ) /
        (2.0F * unit)
      let x = 0.0F - across * strength
      let y = 0.0F - upward * strength
      let length = (x * x + y * y + 1.0F).sqrt()
      let at = (row * side + column) * 4
      u8_set(data, at, o_byte((x / length + 1.0F) * 0.5F))
      u8_set(data, at + 1, o_byte((y / length + 1.0F) * 0.5F))
      u8_set(data, at + 2, 255)
      u8_set(data, at + 3, 255)
    }
  }
  data
}
