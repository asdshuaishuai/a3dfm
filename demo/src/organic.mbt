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
// `firsts[i]` and bone `seconds[i]` with a share of `shares[i]`
fn o_stations(
  joints : Array[Vec3F],
  wides : Array[Float],
  highs : Array[Float],
  firsts : Array[Int32],
  seconds : Array[Int32],
  shares : Array[Float],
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
    aside = if o_length(carried) > 0.0001F {
      o_norm(carried)
    } else {
      o_level(along).0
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
// A strip lying on the stations' skin from `centre - half` round to
// `centre + half`, lifted by `lift`: a belly's plates, the web between spines.
// Its map runs from `u0` to `u1` across
fn o_band(
  mesh : FolkMesh,
  stations : Array[OrganicStation],
  centre : Float,
  half : Float,
  across : Int32,
  colour : Int32,
  repeat : Float,
  u0~ : Float = 0.0F,
  u1~ : Float = 1.0F,
  lift~ : Float = 1.03F,
) -> Unit {
  for station in stations {
    for step in 0..<=across {
      let angle = centre -
        half +
        2.0F * half * Float::from_int(step) / Float::from_int(across)
      let c = s_cos(angle)
      let s = s_sin(angle)
      let facing = o_norm(
        o_add(
          o_scale(
            station.side,
            c / (if station.wide > 0.001F { station.wide } else { 0.001F }),
          ),
          o_scale(
            station.up,
            s / (if station.high > 0.001F { station.high } else { 0.001F }),
          ),
        ),
      )
      o_vertex(
        mesh,
        o_add(
          station.at,
          o_add(
            o_scale(station.side, c * station.wide * lift),
            o_scale(station.up, s * station.high * lift),
          ),
        ),
        facing,
        colour,
        station.first,
        station.second,
        station.share,
        u0 + (u1 - u0) * Float::from_int(step) / Float::from_int(across),
        station.distance / repeat,
      )
    }
  }
  folk_grid(mesh, stations.length() - 1, across)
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
  let wrap = fn(value : Int32) -> Int32 {
    let rest = value % side
    if rest < 0 {
      rest + side
    } else {
      rest
    }
  }
  field[wrap(row) * side + wrap(column)]
}

///|
// the slope of a relief at a texel, across and up the map
fn o_slope(
  field : Array[Float],
  side : Int32,
  column : Int32,
  row : Int32,
) -> (Float, Float) {
  let unit = 1.0F / Float::from_int(side)
  let across = (
      o_at(field, side, column + 1, row) - o_at(field, side, column - 1, row)
    ) /
    (2.0F * unit)
  let upward = (
      o_at(field, side, column, row + 1) - o_at(field, side, column, row - 1)
    ) /
    (2.0F * unit)
  (across, upward)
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
// A map from what each texel shows of a relief: where it is, how high it is
// and how it slopes
fn o_map(
  side : Int32,
  field : Array[Float],
  shade : (Float, Float, Float, Float, Float) -> (Int32, Int32, Int32, Int32),
) -> JsUint8Array {
  let data = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    for column in 0..<side {
      let u = (Float::from_int(column) + 0.5F) * unit
      let (across, upward) = o_slope(field, side, column, row)
      let (r, g, b, a) = shade(
        u,
        v,
        o_at(field, side, column, row),
        across,
        upward,
      )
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
// the normal map of a relief, written the way the engine writes its own
fn o_normal_map(
  side : Int32,
  field : Array[Float],
  strength : Float,
) -> JsUint8Array {
  o_map(side, field, fn(
    _u : Float,
    _v : Float,
    _h : Float,
    across : Float,
    upward : Float,
  ) {
    let x = 0.0F - across * strength
    let y = 0.0F - upward * strength
    let length = (x * x + y * y + 1.0F).sqrt()
    let channel = fn(value : Float) -> Int32 {
      o_byte((value / length + 1.0F) * 0.5F)
    }
    (channel(x), channel(y), 255, 255)
  })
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
  let mut reach = cells
  let mut amplitude = 1.0F
  for octave in 0..<octaves {
    sum = sum +
      city_tiled_noise(u, v, reach, seed + Float::from_int(octave) * 7.0F) *
      amplitude
    weight = weight + amplitude
    reach = reach * 2.0F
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
