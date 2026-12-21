///|
const RAIN_CAR_ATLAS_SIZE : Int32 = 1024

///|
const RAIN_CAR_REGION_SIZE : Int32 = 256

///|
const RAIN_CAR_PAINT : Int32 = 0

///|
const RAIN_CAR_CHROME : Int32 = 1

///|
const RAIN_CAR_GLASS : Int32 = 2

///|
const RAIN_CAR_RUBBER : Int32 = 3

///|
const RAIN_CAR_LEATHER : Int32 = 4

///|
const RAIN_CAR_CARPET : Int32 = 5

///|
const RAIN_CAR_HEADLIGHT : Int32 = 6

///|
const RAIN_CAR_TAILLIGHT : Int32 = 7

///|
const RAIN_CAR_AMBER : Int32 = 8

///|
const RAIN_CAR_WATER : Int32 = 9

///|
const RAIN_CAR_BRAKE : Int32 = 10

///|
const RAIN_CAR_GRILLE : Int32 = 11

///|
const RAIN_CAR_INTERIOR_METAL : Int32 = 12

///|
const RAIN_CAR_WIPER : Int32 = 13

///|
const RAIN_CAR_MARKER : Int32 = 14

///|
const RAIN_CAR_UNDERBODY : Int32 = 3

///|
const RAIN_CAR_PLATE : Int32 = 15

///|
priv struct RainCarMaps {
  albedo : Int32
  normal : Int32
  rough : Int32
}

///|
fn rain_car_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  (
    region % 4 * RAIN_CAR_REGION_SIZE,
    region / 4 * RAIN_CAR_REGION_SIZE,
    RAIN_CAR_REGION_SIZE,
    RAIN_CAR_REGION_SIZE,
  )
}

///|
fn rain_car_region_at(x : Int32, y : Int32) -> Int32 {
  y / RAIN_CAR_REGION_SIZE * 4 + x / RAIN_CAR_REGION_SIZE
}

///|
fn rain_car_local(region : Int32, x : Int32, y : Int32) -> (Float, Float) {
  let (rx, ry, rw, rh) = rain_car_rect(region)
  s_atlas_local(rx, ry, rw, rh, 2.0F, x, y)
}

///|
fn rain_car_uv(region : Int32, a : Float, b : Float) -> (Float, Float) {
  let (rx, ry, rw, rh) = rain_car_rect(region)
  s_atlas_uv(
    rx,
    ry,
    rw,
    rh,
    2.0F,
    RAIN_CAR_ATLAS_SIZE,
    RAIN_CAR_ATLAS_SIZE,
    a,
    b,
  )
}

///|
fn rain_car_tint(colour : Int32, factor : Float) -> Int32 {
  let mut out = 0
  for shift in [16, 8, 0] {
    let value = (Float::from_int((colour >> shift) & 0xFF) * factor).to_int()
    let byte = if value < 0 { 0 } else if value > 255 { 255 } else { value }
    out = out | (byte << shift)
  }
  out
}

///|
fn rain_car_edge_wear(a : Float, b : Float) -> Float {
  let edge = if a < b { a } else { b }
  let far = if 1.0F - a < 1.0F - b { 1.0F - a } else { 1.0F - b }
  let nearest = if edge < far { edge } else { far }
  s_clamp01((0.065F - nearest) / 0.065F)
}

///|
fn rain_car_paint_peel(px : Int32, py : Int32) -> Float {
  let x = Float::from_int(px)
  let y = Float::from_int(py)
  s_sin(x * 0.47F + s_sin(y * 0.13F) * 2.1F) *
  s_sin(y * 0.39F + s_sin(x * 0.09F) * 1.7F)
}

///|
fn rain_car_paint_flake(px : Int32, py : Int32) -> Bool {
  rain_hash(px, py, 877) > 0.996F
}

///|
fn rain_car_plate_ink(a : Float, b : Float) -> Bool {
  let cell = (a * 9.0F).to_int()
  let row = (b * 5.0F).to_int()
  if row == 1 {
    cell > 0 && cell < 8
  } else if row == 2 {
    cell == 1 || cell == 3 || cell == 5 || cell == 7
  } else if row == 3 {
    cell > 0 && cell < 8
  } else {
    cell == 2 || cell == 6
  }
}

///|
fn rain_car_atlas_colour(region : Int32, a : Float, b : Float) -> Int32 {
  let px = (s_clamp01(a) * 1023.0F).to_int()
  let py = (s_clamp01(b) * 1023.0F).to_int()
  let grain = rain_hash(px, py, region * 101 + 17) - 0.5F
  let fine = rain_hash(px, py, region * 101 + 29) - 0.5F
  if region == RAIN_CAR_PAINT {
    let peel = rain_car_paint_peel(px, py)
    let base = rain_car_tint(0x151D29, 0.94F + grain * 0.10F + peel * 0.012F)
    if rain_car_paint_flake(px, py) {
      rain_car_tint(0x43566F, 0.45F + fine * 0.12F)
    } else {
      base
    }
  } else if region == RAIN_CAR_CHROME {
    let wear = rain_car_edge_wear(a, b)
    let brushed = s_sin(b * 420.0F + grain * 2.0F) * 0.018F
    s_mix_colour(
      0x707A86,
      0xF4F7FB,
      s_clamp01(0.32F + b * 0.55F + grain * 0.05F + brushed - wear * 0.16F),
    )
  } else if region == RAIN_CAR_GLASS {
    let band = s_bump(b, 0.64F, 0.16F) * 0.55F + s_bump(a, 0.24F, 0.09F) * 0.20F
    let edge = rain_car_edge_wear(a, b)
    s_mix_colour(
      0x03090F,
      0x1E3A4A,
      s_clamp01(0.08F + band + grain * 0.025F - edge * 0.05F),
    )
  } else if region == RAIN_CAR_RUBBER {
    rain_car_tint(0x0C0E12, 0.90F + grain * 0.12F + fine * 0.04F)
  } else if region == RAIN_CAR_LEATHER {
    let edge = s_abs(2.0F * s_clamp01(a) - 1.0F)
    let seam = s_abs(2.0F * s_clamp01(b) - 1.0F)
    let pore = if rain_hash(px, py, 941) > 0.93F { 0.82F } else { 1.0F }
    if edge > 0.94F || seam > 0.94F {
      0x5A483C
    } else {
      rain_car_tint(0x2A211C, (0.88F + grain * 0.16F) * pore)
    }
  } else if region == RAIN_CAR_CARPET {
    let fibre = s_sin(a * 517.0F + b * 83.0F) * 0.05F
    rain_car_tint(0x090B0F, 0.82F + grain * 0.22F + fibre)
  } else if region == RAIN_CAR_HEADLIGHT {
    let line = s_bump(b, 0.34F, 0.045F) + s_bump(b, 0.66F, 0.045F)
    let facet = skin_frac(a * 8.0F) * skin_frac(b * 4.0F)
    if line > 0.35F {
      0xF2FAFF
    } else if facet < 0.10F {
      0x8FB4CC
    } else {
      s_mix_colour(0x6F94AF, 0xE6F6FF, s_clamp01(0.48F + grain * 0.08F))
    }
  } else if region == RAIN_CAR_TAILLIGHT {
    let line = s_bump(b, 0.30F, 0.055F) + s_bump(b, 0.70F, 0.055F)
    let cell = skin_frac(a * 10.0F) * skin_frac(b * 5.0F)
    if line > 0.35F {
      0xFF3B30
    } else if cell < 0.12F {
      0xB3222A
    } else {
      rain_car_tint(0xA5121B, 0.84F + grain * 0.14F)
    }
  } else if region == RAIN_CAR_AMBER {
    rain_car_tint(0xD97616, 0.84F + grain * 0.16F)
  } else if region == RAIN_CAR_WATER {
    let streak = s_abs(s_sin(a * 173.0F + b * 9.0F))
    s_mix_colour(0x07131B, 0x9FC9DA, 0.18F + streak * 0.38F)
  } else if region == RAIN_CAR_BRAKE {
    let ring = skin_frac(b * 54.0F)
    let wear = rain_car_edge_wear(a, b)
    rain_car_tint(
      0x59616A,
      0.78F +
      grain * 0.16F +
      (if ring < 0.18F { -0.10F } else { 0.04F }) -
      wear * 0.12F,
    )
  } else if region == RAIN_CAR_GRILLE {
    let cell = skin_frac(a * 48.0F) * skin_frac(b * 24.0F)
    if cell < 0.12F {
      0x1C232B
    } else {
      rain_car_tint(0x05070A, 0.88F + grain * 0.12F + fine * 0.04F)
    }
  } else if region == RAIN_CAR_INTERIOR_METAL {
    let brush = s_sin(b * 390.0F) * 0.06F
    s_mix_colour(
      0x3D4650,
      0xAAB4BE,
      s_clamp01(0.25F + b * 0.52F + grain * 0.06F + brush),
    )
  } else if region == RAIN_CAR_WIPER {
    rain_car_tint(0x171C22, 0.84F + grain * 0.14F)
  } else if region == RAIN_CAR_MARKER {
    rain_car_tint(0xE8F4FF, 0.90F + grain * 0.08F)
  } else if region == RAIN_CAR_PLATE {
    let border = a < 0.045F || a > 0.955F || b < 0.12F || b > 0.88F
    let blue = b > 0.80F && b < 0.86F && a > 0.08F && a < 0.30F
    if border {
      0x11161C
    } else if blue {
      0x285A8E
    } else if rain_car_plate_ink(a, b) {
      0x17202A
    } else {
      rain_car_tint(0xE8EDF2, 0.94F + grain * 0.04F)
    }
  } else {
    rain_car_tint(0x0B0D10, 0.82F + grain * 0.18F)
  }
}

///|
fn rain_car_atlas_rough(region : Int32, a : Float, b : Float) -> Float {
  let px = (s_clamp01(a) * 1023.0F).to_int()
  let py = (s_clamp01(b) * 1023.0F).to_int()
  let grain = rain_hash(px, py, region * 131 + 41) - 0.5F
  if region == RAIN_CAR_PAINT {
    let peel = rain_car_paint_peel(px, py)
    let flake = if rain_car_paint_flake(px, py) { 0.070F } else { 0.0F }
    0.145F + grain * 0.016F + peel * 0.006F + flake
  } else if region == RAIN_CAR_CHROME {
    0.065F + grain * 0.010F + rain_car_edge_wear(a, b) * 0.16F
  } else if region == RAIN_CAR_GLASS {
    0.035F + grain * 0.008F + rain_car_edge_wear(a, b) * 0.035F
  } else if region == RAIN_CAR_RUBBER {
    0.790F + grain * 0.050F
  } else if region == RAIN_CAR_LEATHER {
    0.540F + grain * 0.060F + s_abs(2.0F * s_clamp01(a) - 1.0F) * 0.05F
  } else if region == RAIN_CAR_CARPET {
    0.900F + grain * 0.040F
  } else if region == RAIN_CAR_HEADLIGHT {
    0.120F + grain * 0.020F
  } else if region == RAIN_CAR_TAILLIGHT {
    0.160F + grain * 0.028F
  } else if region == RAIN_CAR_AMBER {
    0.180F + grain * 0.030F
  } else if region == RAIN_CAR_WATER {
    0.030F + grain * 0.008F
  } else if region == RAIN_CAR_BRAKE {
    0.480F + grain * 0.080F + rain_car_edge_wear(a, b) * 0.140F
  } else if region == RAIN_CAR_GRILLE {
    let cell = skin_frac(a * 48.0F) * skin_frac(b * 24.0F)
    if cell < 0.12F {
      0.360F + grain * 0.050F
    } else {
      0.520F + grain * 0.060F
    }
  } else if region == RAIN_CAR_INTERIOR_METAL {
    0.27F + grain * 0.05F
  } else if region == RAIN_CAR_WIPER {
    0.46F + grain * 0.07F
  } else if region == RAIN_CAR_MARKER {
    0.16F + grain * 0.03F
  } else if region == RAIN_CAR_PLATE {
    0.38F + grain * 0.05F
  } else {
    0.82F + grain * 0.05F
  }
}

///|
fn rain_car_drop(
  a : Float,
  b : Float,
  cells_x : Int32,
  cells_y : Int32,
  seed : Int32,
) -> Float {
  let gx = a * Float::from_int(cells_x)
  let gy = b * Float::from_int(cells_y)
  let ix = gx.to_int()
  let iy = gy.to_int()
  let hx = rain_hash(ix, iy, seed)
  let hy = rain_hash(ix, iy, seed + 1)
  let cx = Float::from_int(ix) + 0.18F + hx * 0.64F
  let cy = Float::from_int(iy) + 0.18F + hy * 0.64F
  let dx = gx - cx
  let dy = gy - cy
  let distance = (dx * dx + dy * dy).sqrt()
  if distance < 0.24F {
    let dome = 1.0F - distance / 0.24F
    dome * dome
  } else {
    0.0F
  }
}

///|
fn rain_car_atlas_relief(region : Int32, a : Float, b : Float) -> Float {
  let px = (s_clamp01(a) * 1023.0F).to_int()
  let py = (s_clamp01(b) * 1023.0F).to_int()
  let grain = rain_hash(px, py, region * 151 + 53) - 0.5F
  if region == RAIN_CAR_PAINT {
    let peel = rain_car_paint_peel(px, py)
    grain * 0.008F + peel * 0.004F + rain_car_drop(a, b, 18, 12, 907) * 0.035F
  } else if region == RAIN_CAR_CHROME {
    let scratch = s_sin(a * 310.0F + b * 37.0F) * s_sin(b * 97.0F)
    grain * 0.008F + scratch * 0.003F + rain_car_edge_wear(a, b) * 0.006F
  } else if region == RAIN_CAR_GLASS {
    let wave = s_sin(a * 151.0F + s_sin(b * 21.0F) * 1.7F)
    let streak = wave * wave
    streak * streak * streak * 0.025F + grain * 0.006F
  } else if region == RAIN_CAR_RUBBER {
    s_sin(a * 201.0F) * 0.028F + s_sin(b * 73.0F) * 0.010F + grain * 0.010F
  } else if region == RAIN_CAR_LEATHER {
    grain * 0.030F + rain_car_drop(a, b, 28, 28, 911) * 0.024F
  } else if region == RAIN_CAR_CARPET {
    s_sin(a * 463.0F + b * 109.0F) * 0.018F + grain * 0.030F
  } else if region == RAIN_CAR_BRAKE {
    let groove = skin_frac(b * 54.0F)
    grain * 0.012F + (if groove < 0.12F { -0.045F } else { 0.0F })
  } else if region == RAIN_CAR_GRILLE {
    let cell = skin_frac(a * 48.0F) * skin_frac(b * 24.0F)
    if cell < 0.12F {
      0.045F
    } else {
      grain * 0.012F
    }
  } else if region == RAIN_CAR_PLATE {
    if rain_car_plate_ink(a, b) {
      0.035F
    } else {
      grain * 0.008F
    }
  } else if region == RAIN_CAR_WATER {
    let streak = s_abs(s_sin(a * 197.0F + b * 13.0F))
    streak * streak * streak * 0.08F
  } else {
    grain * 0.014F
  }
}

///|
fn rain_car_atlas_albedo() -> JsUint8Array {
  let data = js_u8_array_new(RAIN_CAR_ATLAS_SIZE * RAIN_CAR_ATLAS_SIZE * 4)
  let mut at = 0
  for y in 0..<RAIN_CAR_ATLAS_SIZE {
    for x in 0..<RAIN_CAR_ATLAS_SIZE {
      let region = rain_car_region_at(x, y)
      let (a, b) = rain_car_local(region, x, y)
      let colour = rain_car_atlas_colour(region, a, b)
      u8_set(data, at, (colour >> 16) & 0xFF)
      u8_set(data, at + 1, (colour >> 8) & 0xFF)
      u8_set(data, at + 2, colour & 0xFF)
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
fn rain_car_atlas_normal() -> JsUint8Array {
  let width = RAIN_CAR_ATLAS_SIZE / 2
  let height = RAIN_CAR_ATLAS_SIZE / 2
  let data = js_u8_array_new(width * height * 4)
  let step = 2.0F / 252.0F
  let mut at = 0
  for y in 0..<height {
    for x in 0..<width {
      let region = rain_car_region_at(x * 2, y * 2)
      let (a, b) = rain_car_local(region, x * 2, y * 2)
      let (extent, lift) = if region == RAIN_CAR_PAINT {
        (3.2F, 0.010F)
      } else if region == RAIN_CAR_CHROME {
        (1.4F, 0.0035F)
      } else if region == RAIN_CAR_GLASS {
        (2.0F, 0.003F)
      } else if region == RAIN_CAR_RUBBER {
        (1.1F, 0.018F)
      } else if region == RAIN_CAR_LEATHER {
        (1.3F, 0.009F)
      } else if region == RAIN_CAR_BRAKE {
        (1.0F, 0.006F)
      } else if region == RAIN_CAR_GRILLE {
        (1.0F, 0.008F)
      } else if region == RAIN_CAR_PLATE {
        (1.0F, 0.004F)
      } else if region == RAIN_CAR_WATER {
        (1.5F, 0.003F)
      } else {
        (1.0F, 0.0015F)
      }
      let nx = (
          rain_car_atlas_relief(region, a - step, b) -
          rain_car_atlas_relief(region, a + step, b)
        ) *
        lift /
        (2.0F * step * extent)
      let ny = (
          rain_car_atlas_relief(region, a, b - step) -
          rain_car_atlas_relief(region, a, b + step)
        ) *
        lift /
        (2.0F * step * extent)
      let length = (nx * nx + ny * ny + 1.0F).sqrt()
      u8_set(data, at, (127.5F + 127.5F * nx / length).to_int())
      u8_set(data, at + 1, (127.5F + 127.5F * ny / length).to_int())
      u8_set(data, at + 2, (127.5F + 127.5F / length).to_int())
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
fn rain_car_atlas_roughness() -> JsUint8Array {
  let width = RAIN_CAR_ATLAS_SIZE / 2
  let height = RAIN_CAR_ATLAS_SIZE / 2
  let data = js_u8_array_new(width * height * 4)
  let mut at = 0
  for y in 0..<height {
    for x in 0..<width {
      let region = rain_car_region_at(x * 2, y * 2)
      let (a, b) = rain_car_local(region, x * 2, y * 2)
      s_atlas_store(data, at, rain_car_atlas_rough(region, a, b))
      at += 4
    }
  }
  data
}

///|
fn rain_car_maps(state : AppState) -> RainCarMaps {
  let albedo = s_upload_bytes_cached(
    state,
    "rain-car-atlas",
    RAIN_CAR_ATLAS_SIZE,
    RAIN_CAR_ATLAS_SIZE,
    @core.TEXTURE_WRAP_CLAMP,
    rain_car_atlas_albedo,
  )
  let normal = s_upload_bytes_cached(
    state,
    "rain-car-atlas-normal",
    RAIN_CAR_ATLAS_SIZE / 2,
    RAIN_CAR_ATLAS_SIZE / 2,
    @core.TEXTURE_WRAP_CLAMP,
    rain_car_atlas_normal,
  )
  let rough = s_upload_bytes_cached(
    state,
    "rain-car-atlas-rough",
    RAIN_CAR_ATLAS_SIZE / 2,
    RAIN_CAR_ATLAS_SIZE / 2,
    @core.TEXTURE_WRAP_CLAMP,
    rain_car_atlas_roughness,
  )
  RainCarMaps::{ albedo, normal, rough, }
}

///|
fn rain_car_upload(
  state : AppState,
  key : String,
  build : (MeshSink) -> Unit,
  capacity~ : Int32 = 65536,
) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let sink = s_sink_new(capacity, true)
  build(sink)
  let data = js_f32_array_new(sink.cursor)
  for index in 0..<sink.cursor {
    float_set(data, index, float_get(sink.data, index))
  }
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(sink.indices)),
    ]),
    "id",
  )
  if id <= 0 {
    abort("could not upload \{key}")
  }
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn rain_car_vertex(
  sink : MeshSink,
  point : Vec3F,
  normal : Vec3F,
  region : Int32,
  a : Float,
  b : Float,
) -> Unit {
  let (u, v) = rain_car_uv(region, a, b)
  s_sink_vertex(sink, point, normal, u, v)
}

///|
fn rain_car_triangle(sink : MeshSink, a : Int32, b : Int32, c : Int32) -> Unit {
  s_sink_tri(sink, a, b, c)
}

///|
fn rain_car_quad(
  sink : MeshSink,
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  p3 : Vec3F,
  normal : Vec3F,
  region : Int32,
) -> Unit {
  let base = sink.cursor / 8
  rain_car_vertex(sink, p0, normal, region, 0.0F, 0.0F)
  rain_car_vertex(sink, p1, normal, region, 1.0F, 0.0F)
  rain_car_vertex(sink, p2, normal, region, 1.0F, 1.0F)
  rain_car_vertex(sink, p3, normal, region, 0.0F, 1.0F)
  rain_car_triangle(sink, base, base + 1, base + 2)
  rain_car_triangle(sink, base, base + 2, base + 3)
}

///|
fn rain_car_quad_shaded(
  sink : MeshSink,
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  p3 : Vec3F,
  guide : Vec3F,
  region : Int32,
) -> Unit {
  let mut normal = vector_normalize(
    vector_cross(vector_sub(p1, p0), vector_sub(p3, p0)),
  )
  if s_dot(normal, guide) < 0.0F {
    normal = vector_scale(normal, -1.0F)
  }
  rain_car_quad(sink, p0, p1, p2, p3, normal, region)
}

///|
fn rain_car_disc(
  sink : MeshSink,
  centre : Vec3F,
  axis : Vec3F,
  inner : Float,
  outer : Float,
  sides : Int32,
  region : Int32,
) -> Unit {
  s_disc(sink, centre, axis, inner, outer, sides, fn(i : Int32, j : Int32) {
    rain_car_uv(
      region,
      Float::from_int(j),
      Float::from_int(i) / Float::from_int(sides),
    )
  })
}

///|
fn rain_car_ring_x(
  sink : MeshSink,
  x : Float,
  radius : Float,
  tube : Float,
  sides : Int32,
  region : Int32,
) -> Unit {
  let points : Array[Vec3F] = []
  for k in 0..<sides {
    let angle = 6.2831853F * Float::from_int(k) / Float::from_int(sides)
    points.push(s_v(x, s_cos(angle) * radius, s_sin(angle) * radius))
  }
  points.push(points[0])
  rain_car_tube(sink, points, tube, 6, region)
}

///|
fn rain_car_spoke(
  sink : MeshSink,
  side : Float,
  angle : Float,
  split : Float,
) -> Unit {
  let radial = s_v(0.0F, s_cos(angle + split), s_sin(angle + split))
  let tangent = s_v(0.0F, -s_sin(angle + split), s_cos(angle + split))
  let inner = vector_scale(radial, 0.072F)
  let outer = vector_scale(radial, 0.252F)
  let near_x = side * 0.122F
  let far_x = side * 0.082F
  let p0 = vector_add(inner, s_v(far_x, 0.0F, 0.0F))
  let p1 = vector_add(outer, s_v(far_x, 0.0F, 0.0F))
  let p2 = vector_add(outer, s_v(near_x, 0.0F, 0.0F))
  let p3 = vector_add(inner, s_v(near_x, 0.0F, 0.0F))
  let q0 = vector_sub(p0, vector_scale(tangent, 0.016F))
  let q1 = vector_sub(p1, vector_scale(tangent, 0.025F))
  let q2 = vector_sub(p2, vector_scale(tangent, 0.025F))
  let q3 = vector_sub(p3, vector_scale(tangent, 0.016F))
  let r0 = vector_add(p0, vector_scale(tangent, 0.016F))
  let r1 = vector_add(p1, vector_scale(tangent, 0.025F))
  let r2 = vector_add(p2, vector_scale(tangent, 0.025F))
  let r3 = vector_add(p3, vector_scale(tangent, 0.016F))
  rain_car_quad_shaded(
    sink,
    q3,
    q2,
    q1,
    q0,
    s_v(side, 0.0F, 0.0F),
    RAIN_CAR_CHROME,
  )
  rain_car_quad_shaded(
    sink,
    r0,
    r1,
    r2,
    r3,
    s_v(-side, 0.0F, 0.0F),
    RAIN_CAR_CHROME,
  )
  rain_car_quad_shaded(sink, q0, q1, r1, r0, radial, RAIN_CAR_CHROME)
  rain_car_quad_shaded(
    sink,
    r3,
    r2,
    q2,
    q3,
    vector_scale(radial, -1.0F),
    RAIN_CAR_CHROME,
  )
  rain_car_quad_shaded(
    sink,
    q0,
    r0,
    r3,
    q3,
    vector_scale(tangent, -1.0F),
    RAIN_CAR_CHROME,
  )
  rain_car_quad_shaded(sink, q1, q2, r2, r1, tangent, RAIN_CAR_CHROME)
}

///|
fn rain_car_box(
  sink : MeshSink,
  centre : Vec3F,
  size : Vec3F,
  region : Int32,
  rot~ : MeshRot = s_rot_identity(),
) -> Unit {
  let half = s_v(size.x / 2.0F, size.y / 2.0F, size.z / 2.0F)
  let faces : Array[(Vec3F, Vec3F, Vec3F, Vec3F, Vec3F)] = [
    (
      s_v(1.0F, 0.0F, 0.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(1.0F, 1.0F, -1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(1.0F, -1.0F, 1.0F),
    ),
    (
      s_v(-1.0F, 0.0F, 0.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
    ),
    (
      s_v(0.0F, 1.0F, 0.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(1.0F, 1.0F, -1.0F),
    ),
    (
      s_v(0.0F, -1.0F, 0.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(1.0F, -1.0F, 1.0F),
    ),
    (
      s_v(0.0F, 0.0F, 1.0F),
      s_v(-1.0F, -1.0F, 1.0F),
      s_v(1.0F, -1.0F, 1.0F),
      s_v(1.0F, 1.0F, 1.0F),
      s_v(-1.0F, 1.0F, 1.0F),
    ),
    (
      s_v(0.0F, 0.0F, -1.0F),
      s_v(1.0F, -1.0F, -1.0F),
      s_v(-1.0F, -1.0F, -1.0F),
      s_v(-1.0F, 1.0F, -1.0F),
      s_v(1.0F, 1.0F, -1.0F),
    ),
  ]
  for face in faces {
    let (normal, c0, c1, c2, c3) = face
    let point = fn(corner : Vec3F) -> Vec3F {
      let offset = s_v(corner.x * half.x, corner.y * half.y, corner.z * half.z)
      vector_add(centre, s_rot_apply(rot, offset))
    }
    rain_car_quad(
      sink,
      point(c0),
      point(c1),
      point(c2),
      point(c3),
      s_rot_apply(rot, normal),
      region,
    )
  }
}

///|
fn rain_car_surface(
  sink : MeshSink,
  region : Int32,
  across : Int32,
  along : Int32,
  point : (Float, Float) -> Vec3F,
  outward : Vec3F,
) -> Unit {
  let base = sink.cursor / 8
  let epsilon = 0.001F
  for j in 0..<=along {
    let v = Float::from_int(j) / Float::from_int(along)
    for i in 0..<=across {
      let u = Float::from_int(i) / Float::from_int(across)
      let here = point(u, v)
      let du = vector_sub(point(u + epsilon, v), point(u - epsilon, v))
      let dv = vector_sub(point(u, v + epsilon), point(u, v - epsilon))
      let mut normal = vector_normalize(vector_cross(du, dv))
      if s_dot(normal, outward) < 0.0F {
        normal = vector_scale(normal, -1.0F)
      }
      rain_car_vertex(sink, here, normal, region, u, v)
    }
  }
  let stride = across + 1
  for j in 0..<along {
    for i in 0..<across {
      let a = base + j * stride + i
      let b = a + 1
      let d = a + stride
      let c = d + 1
      rain_car_triangle(sink, a, b, c)
      rain_car_triangle(sink, a, c, d)
    }
  }
}

///|
fn rain_car_surface_outline(
  point : (Float, Float) -> Vec3F,
  steps : Int32,
) -> Array[Vec3F] {
  let outline : Array[Vec3F] = []
  for i in 0..<steps {
    outline.push(point(Float::from_int(i) / Float::from_int(steps), 0.0F))
  }
  for i in 0..<steps {
    outline.push(point(1.0F, Float::from_int(i) / Float::from_int(steps)))
  }
  for i in 0..<steps {
    outline.push(
      point(1.0F - Float::from_int(i) / Float::from_int(steps), 1.0F),
    )
  }
  for i in 0..<steps {
    outline.push(
      point(0.0F, 1.0F - Float::from_int(i) / Float::from_int(steps)),
    )
  }
  outline.push(outline[0])
  outline
}

///|
fn rain_car_tube(
  sink : MeshSink,
  points : Array[Vec3F],
  radius : Float,
  sides : Int32,
  region : Int32,
) -> Unit {
  let radii : Array[Float] = []
  for _ in 0..<points.length() {
    radii.push(radius)
  }
  let count = points.length()
  s_hose(sink, points, radii, sides, fn(i : Int32, j : Int32) {
    rain_car_uv(
      region,
      Float::from_int(j) / Float::from_int(sides),
      Float::from_int(i) / Float::from_int(count - 1),
    )
  })
}

///|
fn rain_car_ball(
  sink : MeshSink,
  centre : Vec3F,
  radii : Vec3F,
  region : Int32,
  rot~ : MeshRot = s_rot_identity(),
  segments~ : Int32 = 16,
  rings~ : Int32 = 8,
) -> Unit {
  s_ball(sink, centre, radii, rot, segments, rings, fn(i : Int32, j : Int32) {
    rain_car_uv(
      region,
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  })
}

///|
fn rain_car_body_arch(z : Float) -> Float {
  let mut lower = 0.30F
  for axle in [-1.72F, 1.70F] {
    let delta = s_abs(z - axle)
    if delta < 0.425F {
      let t = delta / 0.425F
      let arch = 0.30F + 0.475F * s_clamp01(1.0F - t * t).sqrt()
      if arch > lower {
        lower = arch
      }
    }
  }
  lower
}

///|
fn rain_car_body_profile(z : Float) -> (Float, Float, Float) {
  let t = s_clamp01((z + 2.7F) / 5.4F)
  let crown = s_clamp01(s_sin(3.1415927F * t)).sqrt()
  let front_shoulder = 0.018F * s_bump(z, -1.72F, 0.62F)
  let rear_haunch = 0.032F * s_bump(z, 1.55F, 0.82F)
  let width = 0.750F + crown * 0.170F + front_shoulder + rear_haunch
  let top = 0.860F + crown * 0.145F + rear_haunch * 0.35F
  (width, top, rain_car_body_arch(z))
}

///|
fn rain_car_cabin_tub(z : Float) -> Float {
  let enter = s_smooth(s_clamp01((z + 1.08F) / 0.18F))
  let leave = 1.0F - s_smooth(s_clamp01((z - 1.34F) / 0.22F))
  enter * leave
}

///|
fn rain_car_body_ring(z : Float) -> Array[Vec3F] {
  let (width, top, lower) = rain_car_body_profile(z)
  let tub = rain_car_cabin_tub(z)
  let side_upper = if top - 0.32F > lower + 0.045F {
    top - 0.32F
  } else {
    lower + 0.045F
  }
  let lip = lower + 0.010F
  let return_y = if lower > 0.34F { lower - 0.008F } else { 0.300F }
  let inner_y = if lower > 0.34F { lower - 0.018F } else { 0.260F }
  let shell : Array[(Float, Float)] = [
    (0.0F, top + 0.018F),
    (0.18F, top + 0.016F),
    (0.38F, top + 0.010F),
    (0.58F, top - 0.002F),
    (0.74F, top - 0.018F),
    (0.86F, top - 0.034F),
    (0.93F, top - 0.064F),
    (0.975F, top - 0.108F),
    (0.995F, top - 0.165F),
    (1.0F, top - 0.225F),
    (0.998F, side_upper),
    (0.982F, lip),
    (0.88F, return_y),
    (0.66F, inner_y),
    (0.0F, 0.245F),
  ]
  let cabin : Array[(Float, Float)] = [
    (0.0F, 0.600F),
    (0.18F, 0.600F),
    (0.38F, 0.612F),
    (0.58F, 0.660F),
    (0.74F, 0.840F),
    (0.86F, top - 0.006F),
    (0.93F, top - 0.018F),
    (0.975F, top - 0.055F),
    (0.995F, top - 0.105F),
    (1.0F, top - 0.175F),
    (0.998F, side_upper),
    (0.982F, lip),
    (0.88F, return_y),
    (0.66F, inner_y),
    (0.0F, 0.245F),
  ]
  let end = s_clamp01((s_abs(z) - 2.22F) / 0.48F)
  let nose = if z < 0.0F { -1.0F } else { 1.0F }
  let right : Array[(Float, Float)] = []
  for index in 0..<shell.length() {
    let (across, shell_y) = shell[index]
    let (_, cabin_y) = cabin[index]
    right.push((across, shell_y + (cabin_y - shell_y) * tub))
  }
  let points : Array[Vec3F] = []
  for (across, y) in right {
    let x = across * width
    let crown = 1.0F - across * across
    let curve = end *
      (0.065F * crown + 0.018F * s_clamp01(1.0F - s_abs(y - 0.62F) / 0.45F))
    points.push(s_v(x, y, z + nose * curve))
  }
  let mut index = right.length() - 2
  while index > 0 {
    let (across, y) = right[index]
    let x = -across * width
    let crown = 1.0F - across * across
    let curve = end *
      (0.065F * crown + 0.018F * s_clamp01(1.0F - s_abs(y - 0.62F) / 0.45F))
    points.push(s_v(x, y, z + nose * curve))
    index -= 1
  }
  points
}

///|
fn rain_car_body_guide(j : Int32) -> Vec3F {
  let side = if j <= 14 { 1.0F } else { -1.0F }
  let index = if j <= 14 { j } else { 28 - j }
  if index <= 4 {
    vector_normalize(s_v(side * 0.35F, 1.0F, 0.0F))
  } else if index <= 9 {
    vector_normalize(s_v(side * 0.90F, 0.45F, 0.0F))
  } else if index <= 11 {
    s_v(side, 0.0F, 0.0F)
  } else {
    s_v(0.0F, -1.0F, 0.0F)
  }
}

///|
fn rain_car_body_loft(
  sink : MeshSink,
  rings : Array[Array[Vec3F]],
  rows : Int32,
) -> Unit {
  let sides = rings[0].length()
  let base = sink.cursor / 8
  let squared = fn(v : Vec3F) -> Float { v.x * v.x + v.y * v.y + v.z * v.z }
  let tangent = fn(row : Int32, j : Int32) -> Vec3F {
    let jp = if j + 1 < sides { j + 1 } else { 0 }
    let jm = if j > 0 { j - 1 } else { sides - 1 }
    vector_sub(rings[row][jp], rings[row][jm])
  }
  for i in 0..<rows {
    let before = if i > 0 { i - 1 } else { 0 }
    let after = if i < rows - 1 { i + 1 } else { rows - 1 }
    for j in 0..<sides {
      let here = rings[i][j]
      let along = vector_sub(rings[after][j], rings[before][j])
      let cross = vector_cross(tangent(i, j), along)
      let guide = rain_car_body_guide(j)
      let mut normal = if squared(cross) > 1.0e-12F {
        vector_normalize(cross)
      } else {
        guide
      }
      if s_dot(normal, guide) < 0.0F {
        normal = vector_scale(normal, -1.0F)
      }
      rain_car_vertex(
        sink,
        here,
        normal,
        RAIN_CAR_PAINT,
        Float::from_int(j) / Float::from_int(sides),
        Float::from_int(i) / Float::from_int(rows - 1),
      )
    }
  }
  for i in 0..<(rows - 1) {
    for j in 0..<sides {
      let jp = if j + 1 < sides { j + 1 } else { 0 }
      let a = base + i * sides + j
      let b = base + i * sides + jp
      let c = base + (i + 1) * sides + jp
      let d = base + (i + 1) * sides + j
      rain_car_triangle(sink, a, b, c)
      rain_car_triangle(sink, a, c, d)
    }
  }
}

///|
fn rain_car_body(sink : MeshSink) -> Unit {
  let rows = 73
  let rings : Array[Array[Vec3F]] = []
  for i in 0..<rows {
    let z = -2.7F + 5.4F * Float::from_int(i) / Float::from_int(rows - 1)
    rings.push(rain_car_body_ring(z))
  }
  rain_car_body_loft(sink, rings, rows)
  for
    (z, normal) in [
      (-2.7F, s_v(0.0F, 0.0F, -1.0F)),
      (2.7F, s_v(0.0F, 0.0F, 1.0F)),
    ] {
    let ring = rain_car_body_ring(z)
    let (_, top, _) = rain_car_body_profile(z)
    let centre = s_v(0.0F, (top + 0.27F) / 2.0F, z + normal.z * 0.085F)
    for j in 0..<ring.length() {
      let next = if j + 1 < ring.length() { j + 1 } else { 0 }
      let base = sink.cursor / 8
      rain_car_vertex(sink, centre, normal, RAIN_CAR_PAINT, 0.5F, 0.5F)
      rain_car_vertex(sink, ring[j], normal, RAIN_CAR_PAINT, 0.0F, 0.0F)
      rain_car_vertex(sink, ring[next], normal, RAIN_CAR_PAINT, 1.0F, 1.0F)
      rain_car_triangle(sink, base, base + 1, base + 2)
    }
  }
}

///|
fn rain_car_hood_point(u : Float, v : Float) -> Vec3F {
  let across = u * 2.0F - 1.0F
  let z = -2.48F + 1.60F * v + 0.018F * (1.0F - across * across)
  let (width, top, _) = rain_car_body_profile(z)
  let crown = 0.038F * (1.0F - across * across) * s_sin(3.1415927F * v)
  let power = 0.026F * s_bump(across, 0.0F, 0.24F) * s_bump(v, 0.58F, 0.36F)
  let channel = -0.010F *
    s_bump(s_abs(across), 0.62F, 0.16F) *
    s_sin(3.1415927F * v)
  let edge = 0.030F * across * across * across * across
  s_v(across * width * 0.84F, top + 0.008F + crown + power + channel - edge, z)
}

///|
fn rain_car_boot_point(u : Float, v : Float) -> Vec3F {
  let across = u * 2.0F - 1.0F
  let z = 1.50F + 1.02F * v - 0.014F * (1.0F - across * across)
  let (width, top, _) = rain_car_body_profile(z)
  let crown = 0.026F * (1.0F - across * across) * s_sin(3.1415927F * v)
  let edge = 0.018F * across * across * across * across
  s_v(across * width * 0.82F, top + 0.008F + crown - edge, z)
}

///|
fn rain_car_cabin_profile(z : Float) -> (Float, Float) {
  let stations : Array[(Float, Float, Float)] = [
    (-1.00F, 0.82F, 1.00F),
    (-0.72F, 0.79F, 1.20F),
    (-0.30F, 0.735F, 1.44F),
    (0.30F, 0.745F, 1.51F),
    (0.90F, 0.77F, 1.48F),
    (1.45F, 0.82F, 1.27F),
    (1.90F, 0.85F, 1.02F),
  ]
  let mut index = 0
  while index + 1 < stations.length() && z > stations[index + 1].0 {
    index += 1
  }
  let a = stations[index]
  let b = stations[if index + 1 < stations.length() {
      index + 1
    } else {
      index
    }]
  let t = if b.0 == a.0 { 0.0F } else { s_smooth((z - a.0) / (b.0 - a.0)) }
  (a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}

///|
fn rain_car_roof_point(u : Float, v : Float) -> Vec3F {
  let across = u * 2.0F - 1.0F
  let z = -0.36F + 1.48F * v
  let (width, height) = rain_car_cabin_profile(z)
  s_v(
    across * width * 0.95F,
    height + 0.018F + 0.026F * (1.0F - across * across),
    z,
  )
}

///|
fn rain_car_windshield_point(u : Float, v : Float) -> Vec3F {
  let across = u * 2.0F - 1.0F
  let width = 0.83F + (0.72F - 0.83F) * v
  let z = -0.94F + 0.58F * v + 0.030F * (1.0F - across * across)
  let y = 1.02F + 0.43F * v + 0.032F * (1.0F - across * across)
  s_v(across * width, y, z)
}

///|
fn rain_car_rear_glass_point(u : Float, v : Float) -> Vec3F {
  let across = u * 2.0F - 1.0F
  let width = 0.73F + (0.84F - 0.73F) * v
  let z = 1.08F + 0.78F * v + 0.026F * (1.0F - across * across)
  let y = 1.47F - 0.44F * v + 0.028F * (1.0F - across * across)
  s_v(across * width, y, z)
}

///|
fn rain_car_side_window_point(
  side : Float,
  rear : Bool,
  u : Float,
  v : Float,
) -> Vec3F {
  let (base_front, base_back, top_front, top_back) = if rear {
    (0.52F, 1.55F, 0.47F, 1.12F)
  } else {
    (-0.82F, 0.42F, -0.33F, 0.37F)
  }
  let base_z = base_front + (base_back - base_front) * u
  let top_z = top_front + (top_back - top_front) * u
  let z = base_z + (top_z - base_z) * v
  let y = 1.010F + 0.440F * v + 0.012F * s_sin(3.1415927F * u) * v
  let width = 0.885F + (0.735F - 0.885F) * v
  let crown = 0.010F * (1.0F - (u * 2.0F - 1.0F) * (u * 2.0F - 1.0F)) * v
  s_v(side * (width + 0.006F + crown), y, z)
}

///|
fn rain_car_door_point(
  side : Float,
  front : Float,
  back : Float,
  u : Float,
  v : Float,
) -> Vec3F {
  let z = front + (back - front) * u
  let (width, _, _) = rain_car_body_profile(z)
  let belly = 0.012F * s_sin(3.1415927F * u) * s_sin(3.1415927F * v)
  let x = 0.895F + (width - 0.895F) * (1.0F - v) + belly
  let y = 0.430F + 0.582F * v
  s_v(side * x, y, z)
}

///|
fn rain_car_door_seam(
  side : Float,
  front : Float,
  back : Float,
) -> Array[Vec3F] {
  rain_car_surface_outline(
    fn(u : Float, v : Float) -> Vec3F {
      rain_car_door_point(side, front, back, u, v)
    },
    7,
  )
}

///|
fn rain_car_arch_outer_x(axle : Float) -> Float {
  let (width, _, _) = rain_car_body_profile(axle)
  width + 0.055F
}

///|
fn rain_car_fender(sink : MeshSink, side : Float, axle : Float) -> Unit {
  let outer = rain_car_arch_outer_x(axle)
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    9,
    30,
    fn(u : Float, v : Float) -> Vec3F {
      let angle = 0.04F * 3.1415927F + 0.92F * 3.1415927F * v
      let radius = 0.417F + 0.008F * s_sin(3.1415927F * u)
      s_v(
        side * (0.700F + (outer - 0.700F) * u),
        0.36F + s_sin(angle) * radius,
        axle + s_cos(angle) * radius,
      )
    },
    s_v(side * 0.35F, 0.80F, 0.0F),
  )
}

///|
fn rain_car_window_outline(side : Float, rear : Bool) -> Array[Vec3F] {
  rain_car_surface_outline(
    fn(u : Float, v : Float) -> Vec3F {
      rain_car_side_window_point(side, rear, u, v)
    },
    7,
  )
}

///|
fn rain_car_bumper(sink : MeshSink, front : Bool) -> Unit {
  let sign = if front { -1.0F } else { 1.0F }
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    18,
    7,
    fn(u : Float, v : Float) -> Vec3F {
      let across = u * 2.0F - 1.0F
      let width = 0.855F + 0.050F * v
      let y = 0.265F + 0.205F * v
      let z = sign *
        (
          2.760F +
          0.035F * (1.0F - across * across) +
          0.012F * s_sin(3.1415927F * v)
        )
      s_v(across * width, y, z)
    },
    s_v(0.0F, 0.0F, sign),
  )
  for side in [-1.0F, 1.0F] {
    rain_car_surface(
      sink,
      RAIN_CAR_PAINT,
      7,
      7,
      fn(u : Float, v : Float) -> Vec3F {
        let z = sign * (2.47F + 0.23F * u)
        let x = side * (0.70F + 0.17F * v)
        let y = 0.40F + 0.29F * v
        let bulge = 0.028F * s_sin(3.1415927F * u) * s_sin(3.1415927F * v)
        s_v(x, y, z + sign * bulge)
      },
      s_v(side, 0.0F, sign * 0.25F),
    )
  }
}

///|
fn rain_car_plate(sink : MeshSink, front : Bool) -> Unit {
  let sign = if front { -1.0F } else { 1.0F }
  let y = if front { 0.515F } else { 0.625F }
  rain_car_box(
    sink,
    s_v(0.0F, y, sign * 2.805F),
    s_v(0.48F, 0.145F, 0.026F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_quad(
    sink,
    s_v(-0.215F, y - 0.058F, sign * 2.824F),
    s_v(0.215F, y - 0.058F, sign * 2.824F),
    s_v(0.215F, y + 0.058F, sign * 2.824F),
    s_v(-0.215F, y + 0.058F, sign * 2.824F),
    s_v(0.0F, 0.0F, sign),
    RAIN_CAR_PLATE,
  )
  rain_car_box(
    sink,
    s_v(0.0F, y + 0.071F, sign * 2.829F),
    s_v(0.46F, 0.012F, 0.012F),
    RAIN_CAR_CHROME,
  )
  rain_car_box(
    sink,
    s_v(0.0F, y - 0.071F, sign * 2.829F),
    s_v(0.46F, 0.012F, 0.012F),
    RAIN_CAR_CHROME,
  )
  for side in [-1.0F, 1.0F] {
    rain_car_box(
      sink,
      s_v(side * 0.232F, y, sign * 2.829F),
      s_v(0.012F, 0.145F, 0.012F),
      RAIN_CAR_CHROME,
    )
  }
}

///|
fn rain_car_paint_mesh(sink : MeshSink) -> Unit {
  rain_car_body(sink)
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    14,
    22,
    rain_car_hood_point,
    s_v(0.0F, 1.0F, 0.0F),
  )
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    14,
    18,
    rain_car_roof_point,
    s_v(0.0F, 1.0F, 0.0F),
  )
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    12,
    14,
    rain_car_boot_point,
    s_v(0.0F, 1.0F, 0.0F),
  )
  rain_car_bumper(sink, true)
  rain_car_bumper(sink, false)
  for side in [-1.0F, 1.0F] {
    for axle in [-1.72F, 1.70F] {
      rain_car_fender(sink, side, axle)
    }
    rain_car_tube(
      sink,
      [
        rain_car_windshield_point(if side < 0.0F { 0.0F } else { 1.0F }, 0.0F),
        rain_car_windshield_point(if side < 0.0F { 0.0F } else { 1.0F }, 1.0F),
      ],
      0.026F,
      7,
      RAIN_CAR_PAINT,
    )
    rain_car_tube(
      sink,
      [
        rain_car_rear_glass_point(if side < 0.0F { 0.0F } else { 1.0F }, 0.0F),
        rain_car_rear_glass_point(if side < 0.0F { 0.0F } else { 1.0F }, 1.0F),
      ],
      0.030F,
      7,
      RAIN_CAR_PAINT,
    )
    rain_car_tube(
      sink,
      [s_v(side * 0.82F, 1.03F, 0.46F), s_v(side * 0.76F, 1.45F, 0.43F)],
      0.024F,
      7,
      RAIN_CAR_PAINT,
    )
    let roof_rail : Array[Vec3F] = []
    for k in 0..<=12 {
      roof_rail.push(
        rain_car_roof_point(
          if side < 0.0F {
            0.0F
          } else {
            1.0F
          },
          Float::from_int(k) / 12.0F,
        ),
      )
    }
    rain_car_tube(sink, roof_rail, 0.018F, 7, RAIN_CAR_PAINT)
  }
  for side in [-1.0F, 1.0F] {
    rain_car_ball(
      sink,
      s_v(side * 0.80F, 0.55F, -2.55F),
      s_v(0.15F, 0.13F, 0.20F),
      RAIN_CAR_PAINT,
    )
    rain_car_ball(
      sink,
      s_v(side * 0.80F, 0.57F, 2.55F),
      s_v(0.15F, 0.13F, 0.20F),
      RAIN_CAR_PAINT,
    )
    if side > 0.0F {
      rain_car_surface(
        sink,
        RAIN_CAR_PAINT,
        7,
        5,
        fn(u : Float, v : Float) {
          rain_car_door_point(side, -0.76F, 0.48F, u, v)
        },
        s_v(side, 0.0F, 0.0F),
      )
    }
    rain_car_surface(
      sink,
      RAIN_CAR_PAINT,
      7,
      5,
      fn(u : Float, v : Float) { rain_car_door_point(side, 0.52F, 1.48F, u, v) },
      s_v(side, 0.0F, 0.0F),
    )
    rain_car_ball(
      sink,
      s_v(side * 1.045F, 1.125F, -0.62F),
      s_v(0.145F, 0.070F, 0.105F),
      RAIN_CAR_PAINT,
    )
  }
}

///|
fn rain_car_driver_paint_mesh(sink : MeshSink) -> Unit {
  let hinge = s_v(-0.91F, 0.0F, -0.78F)
  rain_car_surface(
    sink,
    RAIN_CAR_PAINT,
    8,
    6,
    fn(u : Float, v : Float) {
      vector_sub(rain_car_door_point(-1.0F, -0.76F, 0.48F, u, v), hinge)
    },
    s_v(-1.0F, 0.0F, 0.0F),
  )
  rain_car_ball(
    sink,
    vector_sub(s_v(-1.045F, 1.125F, -0.62F), hinge),
    s_v(0.145F, 0.070F, 0.105F),
    RAIN_CAR_PAINT,
  )
}

///|
fn rain_car_glass_mesh(sink : MeshSink) -> Unit {
  rain_car_surface(
    sink,
    RAIN_CAR_GLASS,
    12,
    10,
    rain_car_windshield_point,
    s_v(0.0F, 0.8F, -0.6F),
  )
  rain_car_surface(
    sink,
    RAIN_CAR_GLASS,
    12,
    10,
    rain_car_rear_glass_point,
    s_v(0.0F, 0.8F, 0.6F),
  )
  rain_car_surface(
    sink,
    RAIN_CAR_GLASS,
    6,
    6,
    fn(u : Float, v : Float) { rain_car_side_window_point(1.0F, false, u, v) },
    s_v(1.0F, 0.0F, 0.0F),
  )
  for side in [-1.0F, 1.0F] {
    rain_car_surface(
      sink,
      RAIN_CAR_GLASS,
      6,
      6,
      fn(u : Float, v : Float) { rain_car_side_window_point(side, true, u, v) },
      s_v(side, 0.0F, 0.0F),
    )
  }
  for side in [-1.0F, 1.0F] {
    rain_car_ball(
      sink,
      s_v(side * 1.045F, 1.125F, -0.516F),
      s_v(0.108F, 0.047F, 0.012F),
      RAIN_CAR_GLASS,
      segments=20,
      rings=10,
    )
  }
}

///|
fn rain_car_driver_glass_mesh(sink : MeshSink) -> Unit {
  let hinge = s_v(-0.91F, 0.0F, -0.78F)
  rain_car_surface(
    sink,
    RAIN_CAR_GLASS,
    6,
    6,
    fn(u : Float, v : Float) {
      vector_sub(rain_car_side_window_point(-1.0F, false, u, v), hinge)
    },
    s_v(-1.0F, 0.0F, 0.0F),
  )
  rain_car_ball(
    sink,
    vector_sub(s_v(-1.045F, 1.125F, -0.516F), hinge),
    s_v(0.108F, 0.047F, 0.012F),
    RAIN_CAR_GLASS,
    segments=20,
    rings=10,
  )
}

///|
fn rain_car_chrome_mesh(sink : MeshSink) -> Unit {
  rain_car_box(
    sink,
    s_v(0.0F, 0.875F, -2.805F),
    s_v(1.08F, 0.026F, 0.034F),
    RAIN_CAR_CHROME,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.525F, -2.805F),
    s_v(1.08F, 0.026F, 0.034F),
    RAIN_CAR_CHROME,
  )
  rain_car_box(
    sink,
    s_v(-0.527F, 0.70F, -2.805F),
    s_v(0.026F, 0.35F, 0.034F),
    RAIN_CAR_CHROME,
  )
  rain_car_box(
    sink,
    s_v(0.527F, 0.70F, -2.805F),
    s_v(0.026F, 0.35F, 0.034F),
    RAIN_CAR_CHROME,
  )
  for slat in 0..<11 {
    let x = -0.450F + 0.090F * Float::from_int(slat)
    rain_car_box(
      sink,
      s_v(x, 0.70F, -2.817F),
      s_v(0.012F, 0.290F, 0.020F),
      RAIN_CAR_CHROME,
    )
  }
  for y in [0.610F, 0.790F] {
    rain_car_box(
      sink,
      s_v(0.0F, y, -2.824F),
      s_v(0.960F, 0.008F, 0.012F),
      RAIN_CAR_CHROME,
    )
  }
  for offset in [-0.038F, 0.038F] {
    rain_car_tube(
      sink,
      [
        s_v(offset - 0.026F, 0.655F, -2.832F),
        s_v(offset - 0.026F, 0.745F, -2.832F),
        s_v(offset, 0.705F, -2.832F),
        s_v(offset + 0.026F, 0.745F, -2.832F),
        s_v(offset + 0.026F, 0.655F, -2.832F),
      ],
      0.005F,
      6,
      RAIN_CAR_CHROME,
    )
  }
  rain_car_box(
    sink,
    s_v(0.0F, 0.385F, -2.805F),
    s_v(1.54F, 0.032F, 0.040F),
    RAIN_CAR_CHROME,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.395F, 2.805F),
    s_v(1.54F, 0.032F, 0.040F),
    RAIN_CAR_CHROME,
  )
  rain_car_tube(
    sink,
    rain_car_surface_outline(rain_car_windshield_point, 9),
    0.009F,
    6,
    RAIN_CAR_CHROME,
  )
  rain_car_tube(
    sink,
    rain_car_surface_outline(rain_car_rear_glass_point, 9),
    0.009F,
    6,
    RAIN_CAR_CHROME,
  )
  for side in [-1.0F, 1.0F] {
    rain_car_tube(
      sink,
      rain_car_window_outline(side, true),
      0.009F,
      7,
      RAIN_CAR_CHROME,
    )
    rain_car_tube(
      sink,
      [
        rain_car_side_window_point(side, true, 0.72F, 0.0F),
        rain_car_side_window_point(side, true, 0.72F, 1.0F),
      ],
      0.011F,
      7,
      RAIN_CAR_CHROME,
    )
    let sill : Array[Vec3F] = []
    for k in 0..<=12 {
      let z = -0.84F + 2.38F * Float::from_int(k) / 12.0F
      let (width, _, _) = rain_car_body_profile(z)
      sill.push(s_v(side * (width * 0.970F), 1.005F, z))
    }
    rain_car_tube(sink, sill, 0.010F, 7, RAIN_CAR_CHROME)
    rain_car_tube(
      sink,
      [s_v(side * 0.950F, 0.300F, -1.25F), s_v(side * 0.950F, 0.300F, 1.25F)],
      0.012F,
      7,
      RAIN_CAR_CHROME,
    )
    for axle in [-1.72F, 1.70F] {
      let arch : Array[Vec3F] = []
      for k in 0..<=28 {
        let angle = 0.04F * 3.1415927F +
          0.92F * 3.1415927F * Float::from_int(k) / 28.0F
        arch.push(
          s_v(
            side * (rain_car_arch_outer_x(axle) - 0.004F),
            0.36F + s_sin(angle) * 0.423F,
            axle + s_cos(angle) * 0.423F,
          ),
        )
      }
      rain_car_tube(sink, arch, 0.007F, 7, RAIN_CAR_CHROME)
    }
    for z in [0.20F, 1.24F] {
      if side > 0.0F || z > 0.5F {
        let (width, _, _) = rain_car_body_profile(z)
        rain_car_box(
          sink,
          s_v(side * (width + 0.006F), 0.885F, z),
          s_v(0.024F, 0.040F, 0.17F),
          RAIN_CAR_UNDERBODY,
        )
        rain_car_box(
          sink,
          s_v(side * (width + 0.022F), 0.890F, z),
          s_v(0.020F, 0.022F, 0.13F),
          RAIN_CAR_CHROME,
        )
      }
    }
    if side > 0.0F {
      rain_car_tube(
        sink,
        [
          s_v(side * 0.900F, 1.055F, -0.66F),
          s_v(side * 0.980F, 1.095F, -0.64F),
          s_v(side * 1.035F, 1.120F, -0.62F),
        ],
        0.020F,
        8,
        RAIN_CAR_CHROME,
      )
      rain_car_ball(
        sink,
        s_v(side * 0.965F, 1.085F, -0.62F),
        s_v(0.060F, 0.035F, 0.060F),
        RAIN_CAR_CHROME,
      )
      let mirror_rim : Array[Vec3F] = []
      for k in 0..<24 {
        let angle = 6.2831853F * Float::from_int(k) / 23.0F
        mirror_rim.push(
          s_v(
            side * 1.045F + s_cos(angle) * 0.110F,
            1.125F + s_sin(angle) * 0.049F,
            -0.503F,
          ),
        )
      }
      rain_car_tube(sink, mirror_rim, 0.005F, 6, RAIN_CAR_CHROME)
    }
  }
  rain_car_tube(
    sink,
    [s_v(0.0F, 0.965F, -2.43F), s_v(0.0F, 1.025F, -2.43F)],
    0.009F,
    7,
    RAIN_CAR_CHROME,
  )
  rain_car_ball(
    sink,
    s_v(0.0F, 1.032F, -2.43F),
    s_v(0.026F, 0.018F, 0.026F),
    RAIN_CAR_CHROME,
  )
  for side in [-1.0F, 1.0F] {
    rain_car_tube(
      sink,
      [s_v(side * 0.68F, 0.345F, 2.60F), s_v(side * 0.68F, 0.345F, 2.82F)],
      0.050F,
      12,
      RAIN_CAR_CHROME,
    )
    rain_car_disc(
      sink,
      s_v(side * 0.68F, 0.345F, 2.838F),
      s_v(0.0F, 0.0F, 1.0F),
      0.0F,
      0.040F,
      16,
      RAIN_CAR_UNDERBODY,
    )
  }
}

///|
fn rain_car_driver_chrome_mesh(sink : MeshSink) -> Unit {
  let hinge = s_v(-0.91F, 0.0F, -0.78F)
  let (width, _, _) = rain_car_body_profile(0.20F)
  rain_car_box(
    sink,
    vector_sub(s_v(-(width + 0.006F), 0.885F, 0.20F), hinge),
    s_v(0.024F, 0.040F, 0.17F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_box(
    sink,
    vector_sub(s_v(-(width + 0.022F), 0.890F, 0.20F), hinge),
    s_v(0.020F, 0.022F, 0.13F),
    RAIN_CAR_CHROME,
  )
  rain_car_tube(
    sink,
    [
      vector_sub(s_v(-0.900F, 1.055F, -0.66F), hinge),
      vector_sub(s_v(-0.980F, 1.095F, -0.64F), hinge),
      vector_sub(s_v(-1.035F, 1.120F, -0.62F), hinge),
    ],
    0.020F,
    8,
    RAIN_CAR_CHROME,
  )
  rain_car_ball(
    sink,
    vector_sub(s_v(-0.965F, 1.085F, -0.62F), hinge),
    s_v(0.060F, 0.035F, 0.060F),
    RAIN_CAR_CHROME,
  )
  let mirror_rim : Array[Vec3F] = []
  for k in 0..<24 {
    let angle = 6.2831853F * Float::from_int(k) / 23.0F
    mirror_rim.push(
      vector_sub(
        s_v(
          -1.045F + s_cos(angle) * 0.110F,
          1.125F + s_sin(angle) * 0.049F,
          -0.503F,
        ),
        hinge,
      ),
    )
  }
  rain_car_tube(sink, mirror_rim, 0.005F, 6, RAIN_CAR_CHROME)
  let outline : Array[Vec3F] = []
  let gasket : Array[Vec3F] = []
  for point in rain_car_window_outline(-1.0F, false) {
    outline.push(vector_sub(point, hinge))
    gasket.push(vector_sub(s_v(point.x + 0.007F, point.y, point.z), hinge))
  }
  rain_car_tube(sink, gasket, 0.011F, 7, RAIN_CAR_RUBBER)
  rain_car_tube(sink, outline, 0.009F, 7, RAIN_CAR_CHROME)
  let sill : Array[Vec3F] = []
  for k in 0..<10 {
    let z = -0.84F + 1.30F * Float::from_int(k) / 9.0F
    let (sill_width, _, _) = rain_car_body_profile(z)
    sill.push(vector_sub(s_v(-sill_width * 0.970F, 1.005F, z), hinge))
  }
  rain_car_tube(sink, sill, 0.010F, 7, RAIN_CAR_CHROME)
  let hinge_points : Array[Vec3F] = []
  for point in rain_car_door_seam(-1.0F, -0.78F, 0.50F) {
    hinge_points.push(vector_sub(point, hinge))
  }
  rain_car_tube(sink, hinge_points, 0.004F, 5, RAIN_CAR_RUBBER)
}

///|
fn rain_car_grille_mesh(sink : MeshSink) -> Unit {
  rain_car_box(
    sink,
    s_v(0.0F, 0.70F, -2.790F),
    s_v(1.03F, 0.32F, 0.028F),
    RAIN_CAR_GRILLE,
  )
  for side in [-1.0F, 1.0F] {
    rain_car_box(
      sink,
      s_v(side * 0.64F, 0.455F, -2.795F),
      s_v(0.36F, 0.12F, 0.032F),
      RAIN_CAR_GRILLE,
    )
    for slat in 0..<4 {
      rain_car_box(
        sink,
        s_v(side * 0.64F, 0.415F + 0.027F * Float::from_int(slat), -2.815F),
        s_v(0.31F, 0.008F, 0.010F),
        RAIN_CAR_CHROME,
      )
    }
  }
  rain_car_box(
    sink,
    s_v(0.0F, 0.335F, -2.760F),
    s_v(1.30F, 0.08F, 0.16F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.335F, 2.760F),
    s_v(1.30F, 0.08F, 0.16F),
    RAIN_CAR_UNDERBODY,
  )
  for fin in 0..<7 {
    rain_car_box(
      sink,
      s_v(-0.54F + 0.18F * Float::from_int(fin), 0.315F, -2.805F),
      s_v(0.018F, 0.070F, 0.12F),
      RAIN_CAR_UNDERBODY,
    )
  }
  rain_car_plate(sink, true)
  rain_car_plate(sink, false)
}

///|
fn rain_car_trim_mesh(sink : MeshSink) -> Unit {
  let hood : Array[Vec3F] = []
  for point in rain_car_surface_outline(rain_car_hood_point, 10) {
    hood.push(s_v(point.x, point.y + 0.006F, point.z))
  }
  rain_car_tube(sink, hood, 0.0035F, 5, RAIN_CAR_RUBBER)
  let boot : Array[Vec3F] = []
  for point in rain_car_surface_outline(rain_car_boot_point, 9) {
    boot.push(s_v(point.x, point.y + 0.006F, point.z))
  }
  rain_car_tube(sink, boot, 0.0035F, 5, RAIN_CAR_RUBBER)
  for side in [-1.0F, 1.0F] {
    let rear_gasket : Array[Vec3F] = []
    for point in rain_car_window_outline(side, true) {
      rear_gasket.push(s_v(point.x - side * 0.007F, point.y, point.z))
    }
    rain_car_tube(sink, rear_gasket, 0.011F, 7, RAIN_CAR_RUBBER)
    if side > 0.0F {
      let front_gasket : Array[Vec3F] = []
      for point in rain_car_window_outline(side, false) {
        front_gasket.push(s_v(point.x - side * 0.007F, point.y, point.z))
      }
      rain_car_tube(sink, front_gasket, 0.011F, 7, RAIN_CAR_RUBBER)
    }
    rain_car_tube(
      sink,
      rain_car_door_seam(side, 0.50F, 1.50F),
      0.004F,
      5,
      RAIN_CAR_RUBBER,
    )
    if side > 0.0F {
      rain_car_tube(
        sink,
        rain_car_door_seam(side, -0.78F, 0.50F),
        0.004F,
        5,
        RAIN_CAR_RUBBER,
      )
      let (fuel_width, _, _) = rain_car_body_profile(1.96F)
      let fuel : Array[Vec3F] = []
      for k in 0..<16 {
        let angle = 6.2831853F * Float::from_int(k) / 15.0F
        fuel.push(
          s_v(
            side * (fuel_width + 0.012F),
            0.76F + s_sin(angle) * 0.085F,
            1.96F + s_cos(angle) * 0.11F,
          ),
        )
      }
      rain_car_tube(sink, fuel, 0.0035F, 5, RAIN_CAR_RUBBER)
    }
    rain_car_box(
      sink,
      s_v(side * 0.94F, 0.24F, 0.0F),
      s_v(0.055F, 0.12F, 2.55F),
      RAIN_CAR_UNDERBODY,
    )
    for axle in [-1.72F, 1.70F] {
      let liner : Array[Vec3F] = []
      for k in 0..<=24 {
        let angle = 0.04F * 3.1415927F +
          0.92F * 3.1415927F * Float::from_int(k) / 24.0F
        liner.push(
          s_v(
            side * 0.705F,
            0.36F + s_sin(angle) * 0.409F,
            axle + s_cos(angle) * 0.409F,
          ),
        )
      }
      rain_car_tube(sink, liner, 0.016F, 7, RAIN_CAR_RUBBER)
    }
  }
}

///|
fn rain_car_interior_mesh(sink : MeshSink) -> Unit {
  rain_car_box(
    sink,
    s_v(0.0F, 0.985F, -0.57F),
    s_v(1.48F, 0.16F, 0.30F),
    RAIN_CAR_LEATHER,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.79F, 0.10F),
    s_v(0.20F, 0.26F, 0.72F),
    RAIN_CAR_LEATHER,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.60F, 0.10F),
    s_v(1.46F, 0.08F, 1.90F),
    RAIN_CAR_CARPET,
  )
  for side in [-1.0F, 1.0F] {
    rain_car_ball(
      sink,
      s_v(side * 0.42F, 0.73F, 0.14F),
      s_v(0.23F, 0.085F, 0.27F),
      RAIN_CAR_LEATHER,
      segments=20,
      rings=10,
    )
    rain_car_ball(
      sink,
      s_v(side * 0.42F, 0.99F, 0.38F),
      s_v(0.22F, 0.27F, 0.085F),
      RAIN_CAR_LEATHER,
      rot=s_rot_axis(0, -0.12F),
      segments=20,
      rings=10,
    )
    rain_car_ball(
      sink,
      s_v(side * 0.42F, 1.29F, 0.41F),
      s_v(0.13F, 0.085F, 0.065F),
      RAIN_CAR_LEATHER,
      segments=18,
      rings=9,
    )
    for bolster in [-1.0F, 1.0F] {
      rain_car_ball(
        sink,
        s_v(side * 0.42F + bolster * 0.18F, 0.76F, 0.14F),
        s_v(0.055F, 0.070F, 0.25F),
        RAIN_CAR_LEATHER,
      )
    }
    rain_car_tube(
      sink,
      [
        s_v(side * 0.42F - 0.13F, 0.82F, 0.075F),
        s_v(side * 0.42F, 0.84F, 0.060F),
        s_v(side * 0.42F + 0.13F, 0.82F, 0.075F),
      ],
      0.0035F,
      5,
      RAIN_CAR_INTERIOR_METAL,
    )
    for offset in [-0.125F, 0.125F] {
      rain_car_tube(
        sink,
        [
          s_v(side * 0.42F + offset, 0.82F, 0.302F),
          s_v(side * 0.42F + offset, 1.02F, 0.294F),
          s_v(side * 0.42F + offset, 1.18F, 0.310F),
        ],
        0.0025F,
        5,
        RAIN_CAR_INTERIOR_METAL,
      )
    }
    rain_car_tube(
      sink,
      [
        s_v(side * 0.42F - 0.105F, 1.235F, 0.405F),
        s_v(side * 0.42F, 1.225F, 0.348F),
        s_v(side * 0.42F + 0.105F, 1.235F, 0.405F),
      ],
      0.0025F,
      5,
      RAIN_CAR_INTERIOR_METAL,
    )
  }
  rain_car_ball(
    sink,
    s_v(0.0F, 0.75F, 1.16F),
    s_v(0.64F, 0.09F, 0.25F),
    RAIN_CAR_LEATHER,
  )
  rain_car_ball(
    sink,
    s_v(0.0F, 1.01F, 1.42F),
    s_v(0.64F, 0.25F, 0.085F),
    RAIN_CAR_LEATHER,
    rot=s_rot_axis(0, -0.10F),
  )
  rain_car_ball(
    sink,
    s_v(0.0F, 1.015F, -0.640F),
    s_v(0.730F, 0.070F, 0.170F),
    RAIN_CAR_LEATHER,
    segments=24,
    rings=10,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.972F, -0.414F),
    s_v(1.280F, 0.028F, 0.032F),
    RAIN_CAR_INTERIOR_METAL,
  )
  rain_car_box(
    sink,
    s_v(-0.420F, 1.065F, -0.405F),
    s_v(0.350F, 0.115F, 0.040F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_box(
    sink,
    s_v(-0.420F, 1.065F, -0.382F),
    s_v(0.314F, 0.088F, 0.014F),
    RAIN_CAR_GLASS,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 1.045F, -0.402F),
    s_v(0.250F, 0.145F, 0.026F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 1.045F, -0.385F),
    s_v(0.222F, 0.120F, 0.012F),
    RAIN_CAR_GLASS,
  )
  for x in [-0.210F, 0.210F] {
    rain_car_box(
      sink,
      s_v(x, 0.955F, -0.410F),
      s_v(0.120F, 0.032F, 0.018F),
      RAIN_CAR_UNDERBODY,
    )
  }
  rain_car_box(
    sink,
    s_v(0.0F, 0.885F, 1.310F),
    s_v(1.300F, 0.060F, 0.360F),
    RAIN_CAR_CARPET,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 1.435F, 0.250F),
    s_v(0.220F, 0.018F, 0.100F),
    RAIN_CAR_MARKER,
  )
}

///|
fn rain_car_headlight_mesh(sink : MeshSink) -> Unit {
  for side in [-1.0F, 1.0F] {
    rain_car_ball(
      sink,
      s_v(side * 0.63F, 0.815F, -2.770F),
      s_v(0.245F, 0.062F, 0.050F),
      RAIN_CAR_UNDERBODY,
      segments=24,
      rings=12,
    )
    rain_car_ball(
      sink,
      s_v(side * 0.63F, 0.815F, -2.795F),
      s_v(0.228F, 0.051F, 0.035F),
      RAIN_CAR_HEADLIGHT,
      segments=24,
      rings=12,
    )
    let rim : Array[Vec3F] = []
    for k in 0..<32 {
      let angle = 6.2831853F * Float::from_int(k) / 31.0F
      rim.push(
        s_v(
          side * 0.63F + s_cos(angle) * 0.232F,
          0.815F + s_sin(angle) * 0.054F,
          -2.833F,
        ),
      )
    }
    rain_car_tube(sink, rim, 0.006F, 6, RAIN_CAR_CHROME)
    for projector in [-1.0F, 1.0F] {
      let x = side * 0.63F + projector * 0.088F
      rain_car_disc(
        sink,
        s_v(x, 0.815F, -2.838F),
        s_v(0.0F, 0.0F, -1.0F),
        0.025F,
        0.036F,
        18,
        RAIN_CAR_CHROME,
      )
      rain_car_disc(
        sink,
        s_v(x, 0.815F, -2.841F),
        s_v(0.0F, 0.0F, -1.0F),
        0.0F,
        0.024F,
        18,
        RAIN_CAR_MARKER,
      )
    }
    rain_car_box(
      sink,
      s_v(side * 0.63F, 0.750F, -2.838F),
      s_v(0.340F, 0.016F, 0.018F),
      RAIN_CAR_MARKER,
    )
    rain_car_box(
      sink,
      s_v(side * 0.83F, 0.770F, -2.812F),
      s_v(0.035F, 0.045F, 0.020F),
      RAIN_CAR_AMBER,
    )
  }
}

///|
fn rain_car_taillight_mesh(sink : MeshSink) -> Unit {
  for side in [-1.0F, 1.0F] {
    rain_car_ball(
      sink,
      s_v(side * 0.64F, 0.815F, 2.765F),
      s_v(0.235F, 0.060F, 0.048F),
      RAIN_CAR_UNDERBODY,
      segments=24,
      rings=12,
    )
    rain_car_ball(
      sink,
      s_v(side * 0.64F, 0.815F, 2.785F),
      s_v(0.220F, 0.052F, 0.034F),
      RAIN_CAR_TAILLIGHT,
      segments=24,
      rings=12,
    )
    let rim : Array[Vec3F] = []
    for k in 0..<32 {
      let angle = 6.2831853F * Float::from_int(k) / 31.0F
      rim.push(
        s_v(
          side * 0.64F + s_cos(angle) * 0.224F,
          0.815F + s_sin(angle) * 0.056F,
          2.824F,
        ),
      )
    }
    rain_car_tube(sink, rim, 0.006F, 6, RAIN_CAR_CHROME)
    rain_car_box(
      sink,
      s_v(side * 0.64F, 0.872F, 2.832F),
      s_v(0.320F, 0.014F, 0.016F),
      RAIN_CAR_TAILLIGHT,
    )
    rain_car_box(
      sink,
      s_v(side * 0.64F, 0.758F, 2.832F),
      s_v(0.320F, 0.012F, 0.016F),
      RAIN_CAR_TAILLIGHT,
    )
    rain_car_box(
      sink,
      s_v(side * 0.47F, 0.815F, 2.836F),
      s_v(0.055F, 0.040F, 0.014F),
      RAIN_CAR_MARKER,
    )
  }
  rain_car_box(
    sink,
    s_v(0.0F, 0.815F, 2.824F),
    s_v(0.340F, 0.018F, 0.018F),
    RAIN_CAR_CHROME,
  )
}

///|
fn rain_car_water_mesh(sink : MeshSink) -> Unit {
  let windshield_normal = vector_normalize(s_v(0.0F, 0.80F, -0.60F))
  for index in 0..<34 {
    let u = -0.90F + rain_hash(index, 1, 1201) * 1.80F
    let v = 0.18F + rain_hash(index, 2, 1202) * 0.66F
    let length = 0.07F + rain_hash(index, 3, 1203) * 0.18F
    let width = 0.0018F + rain_hash(index, 4, 1204) * 0.0038F
    let low = s_clamp01(v - length)
    let point = fn(a : Float, b : Float) -> Vec3F {
      vector_add(
        rain_car_windshield_point((a + 1.0F) / 2.0F, b),
        vector_scale(windshield_normal, 0.008F),
      )
    }
    rain_car_quad(
      sink,
      point(u - width, v),
      point(u + width, v),
      point(u + width * 0.65F, low),
      point(u - width * 0.65F, low),
      windshield_normal,
      RAIN_CAR_WATER,
    )
  }
  for index in 0..<22 {
    let u = -0.88F + rain_hash(index, 5, 1211) * 1.76F
    let v = 0.10F + rain_hash(index, 6, 1212) * 0.74F
    let length = 0.08F + rain_hash(index, 7, 1213) * 0.20F
    let width = 0.002F + rain_hash(index, 8, 1214) * 0.004F
    let high = s_clamp01(v + length)
    let point = fn(a : Float, b : Float) -> Vec3F {
      let p = rain_car_hood_point((a + 1.0F) / 2.0F, b)
      s_v(p.x, p.y + 0.009F, p.z)
    }
    rain_car_quad(
      sink,
      point(u - width, v),
      point(u + width, v),
      point(u + width * 0.6F, high),
      point(u - width * 0.6F, high),
      s_v(0.0F, 1.0F, 0.0F),
      RAIN_CAR_WATER,
    )
  }
  let rear_normal = vector_normalize(s_v(0.0F, 0.80F, 0.60F))
  for index in 0..<12 {
    let u = -0.82F + rain_hash(index, 9, 1221) * 1.64F
    let v = 0.16F + rain_hash(index, 10, 1222) * 0.62F
    let length = 0.07F + rain_hash(index, 11, 1223) * 0.15F
    let width = 0.002F + rain_hash(index, 12, 1224) * 0.003F
    let low = s_clamp01(v - length)
    let point = fn(a : Float, b : Float) -> Vec3F {
      vector_add(
        rain_car_rear_glass_point((a + 1.0F) / 2.0F, b),
        vector_scale(rear_normal, 0.008F),
      )
    }
    rain_car_quad(
      sink,
      point(u - width, v),
      point(u + width, v),
      point(u + width * 0.6F, low),
      point(u - width * 0.6F, low),
      rear_normal,
      RAIN_CAR_WATER,
    )
  }
}

///|
fn rain_car_tire_radius(x : Float) -> Float {
  let t = s_clamp01((x + 0.15F) / 0.30F)
  let groove = 0.0045F *
    (
      s_bump(x, -0.105F, 0.010F) +
      s_bump(x, -0.035F, 0.010F) +
      s_bump(x, 0.035F, 0.010F) +
      s_bump(x, 0.105F, 0.010F)
    )
  0.305F + 0.055F * s_sin(3.1415927F * t) - groove
}

///|
fn rain_car_tire_mesh(sink : MeshSink) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for i in 0..<=18 {
    let x = -0.15F + 0.30F * Float::from_int(i) / 18.0F
    let radius = rain_car_tire_radius(x)
    let ring : Array[Vec3F] = []
    for j in 0..<56 {
      let angle = 6.2831853F * Float::from_int(j) / 56.0F
      ring.push(s_v(x, s_cos(angle) * radius, s_sin(angle) * radius))
    }
    rings.push(ring)
    backs.push(s_v(x, 0.0F, 0.0F))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    rain_car_uv(
      RAIN_CAR_RUBBER,
      Float::from_int(j) / 56.0F,
      Float::from_int(i) / 18.0F,
    )
  })
  for tread in 0..<48 {
    let base = 6.2831853F * Float::from_int(tread) / 48.0F
    let sipe : Array[Vec3F] = []
    for k in 0..<=4 {
      let x = -0.132F + 0.264F * Float::from_int(k) / 4.0F
      let angle = base + x * 0.55F
      let radius = rain_car_tire_radius(x) + 0.0015F
      sipe.push(s_v(x, s_cos(angle) * radius, s_sin(angle) * radius))
    }
    rain_car_tube(sink, sipe, 0.0022F, 5, RAIN_CAR_RUBBER)
  }
  for side in [-1.0F, 1.0F] {
    rain_car_ring_x(sink, side * 0.147F, 0.312F, 0.003F, 48, RAIN_CAR_RUBBER)
    rain_car_ring_x(sink, side * 0.137F, 0.326F, 0.004F, 48, RAIN_CAR_RUBBER)
    rain_car_ring_x(sink, side * 0.120F, 0.341F, 0.004F, 48, RAIN_CAR_RUBBER)
    for rib in 0..<24 {
      let angle = 6.2831853F * Float::from_int(rib) / 24.0F
      rain_car_tube(
        sink,
        [
          s_v(side * 0.146F, s_cos(angle) * 0.300F, s_sin(angle) * 0.300F),
          s_v(side * 0.146F, s_cos(angle) * 0.328F, s_sin(angle) * 0.328F),
        ],
        0.0023F,
        5,
        RAIN_CAR_RUBBER,
      )
    }
  }
}

///|
fn rain_car_rim_mesh(sink : MeshSink) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for i in 0..<=5 {
    let x = -0.12F + 0.24F * Float::from_int(i) / 5.0F
    let radius = if i == 0 || i == 5 { 0.255F } else { 0.267F }
    let ring : Array[Vec3F] = []
    for j in 0..<40 {
      let angle = 6.2831853F * Float::from_int(j) / 40.0F
      ring.push(s_v(x, s_cos(angle) * radius, s_sin(angle) * radius))
    }
    rings.push(ring)
    backs.push(s_v(x, 0.0F, 0.0F))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    rain_car_uv(
      RAIN_CAR_CHROME,
      Float::from_int(j) / 40.0F,
      Float::from_int(i) / 5.0F,
    )
  })
  let inner : Array[Array[Vec3F]] = []
  let inner_backs : Array[Vec3F] = []
  for i in 0..<=2 {
    let x = -0.10F + 0.20F * Float::from_int(i) / 2.0F
    let ring : Array[Vec3F] = []
    for j in 0..<40 {
      let angle = 6.2831853F * Float::from_int(j) / 40.0F
      ring.push(s_v(x, s_cos(angle) * 0.244F, s_sin(angle) * 0.244F))
    }
    inner.push(ring)
    inner_backs.push(s_v(x, 0.0F, 0.0F))
  }
  s_loft(sink, inner, inner_backs, true, fn(i : Int32, j : Int32) {
    rain_car_uv(
      RAIN_CAR_UNDERBODY,
      Float::from_int(j) / 40.0F,
      Float::from_int(i) / 2.0F,
    )
  })
  for spoke in 0..<12 {
    let angle = 6.2831853F * Float::from_int(spoke) / 12.0F
    for side in [-1.0F, 1.0F] {
      rain_car_spoke(sink, side, angle, -0.052F)
      rain_car_spoke(sink, side, angle, 0.052F)
    }
  }
  let hub : Array[Array[Vec3F]] = []
  let hub_backs : Array[Vec3F] = []
  for i in 0..<=3 {
    let x = -0.13F + 0.26F * Float::from_int(i) / 3.0F
    let radius = if i == 0 || i == 3 { 0.068F } else { 0.078F }
    let ring : Array[Vec3F] = []
    for j in 0..<24 {
      let angle = 6.2831853F * Float::from_int(j) / 24.0F
      ring.push(s_v(x, s_cos(angle) * radius, s_sin(angle) * radius))
    }
    hub.push(ring)
    hub_backs.push(s_v(x, 0.0F, 0.0F))
  }
  s_loft(sink, hub, hub_backs, true, fn(_i : Int32, j : Int32) {
    rain_car_uv(RAIN_CAR_CHROME, Float::from_int(j) / 24.0F, 0.5F)
  })
  for side in [-1.0F, 1.0F] {
    rain_car_ring_x(sink, side * 0.123F, 0.266F, 0.011F, 40, RAIN_CAR_CHROME)
    rain_car_ring_x(
      sink,
      side * 0.128F,
      0.254F,
      0.005F,
      40,
      RAIN_CAR_INTERIOR_METAL,
    )
    rain_car_disc(
      sink,
      s_v(side * 0.134F, 0.0F, 0.0F),
      s_v(side, 0.0F, 0.0F),
      0.0F,
      0.052F,
      24,
      RAIN_CAR_UNDERBODY,
    )
    rain_car_disc(
      sink,
      s_v(side * 0.142F, 0.0F, 0.0F),
      s_v(side, 0.0F, 0.0F),
      0.040F,
      0.052F,
      24,
      RAIN_CAR_CHROME,
    )
    for lug in 0..<5 {
      let angle = 6.2831853F * Float::from_int(lug) / 5.0F
      rain_car_disc(
        sink,
        s_v(side * 0.142F, s_cos(angle) * 0.086F, s_sin(angle) * 0.086F),
        s_v(side, 0.0F, 0.0F),
        0.0F,
        0.010F,
        8,
        RAIN_CAR_INTERIOR_METAL,
      )
    }
  }
}

///|
fn rain_car_brake_mesh(sink : MeshSink) -> Unit {
  rain_car_disc(
    sink,
    Vec3F::zero(),
    s_v(1.0F, 0.0F, 0.0F),
    0.055F,
    0.225F,
    40,
    RAIN_CAR_BRAKE,
  )
  rain_car_disc(
    sink,
    Vec3F::zero(),
    s_v(1.0F, 0.0F, 0.0F),
    0.0F,
    0.072F,
    24,
    RAIN_CAR_BRAKE,
  )
  for side in [-1.0F, 1.0F] {
    for hole in 0..<18 {
      let angle = 6.2831853F * Float::from_int(hole) / 18.0F
      let radius = 0.175F + 0.018F * s_sin(angle * 3.0F)
      rain_car_disc(
        sink,
        s_v(side * 0.006F, s_cos(angle) * radius, s_sin(angle) * radius),
        s_v(side, 0.0F, 0.0F),
        0.0F,
        0.007F,
        8,
        RAIN_CAR_UNDERBODY,
      )
    }
    for groove in 0..<12 {
      let angle = 6.2831853F * Float::from_int(groove) / 12.0F
      rain_car_tube(
        sink,
        [
          s_v(side * 0.008F, s_cos(angle) * 0.085F, s_sin(angle) * 0.085F),
          s_v(side * 0.008F, s_cos(angle) * 0.205F, s_sin(angle) * 0.205F),
        ],
        0.0025F,
        5,
        RAIN_CAR_UNDERBODY,
      )
    }
  }
  rain_car_box(
    sink,
    s_v(0.0F, 0.165F, 0.055F),
    s_v(0.10F, 0.15F, 0.085F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_ball(
    sink,
    s_v(0.0F, 0.17F, 0.070F),
    s_v(0.062F, 0.085F, 0.055F),
    RAIN_CAR_AMBER,
  )
  rain_car_box(
    sink,
    s_v(0.0F, 0.205F, 0.105F),
    s_v(0.070F, 0.030F, 0.030F),
    RAIN_CAR_AMBER,
  )
}

///|
fn rain_car_wiper_mesh(sink : MeshSink, side : Float) -> Unit {
  rain_car_ball(
    sink,
    Vec3F::zero(),
    s_v(0.026F, 0.018F, 0.022F),
    RAIN_CAR_UNDERBODY,
  )
  rain_car_tube(
    sink,
    [
      s_v(0.0F, 0.0F, 0.0F),
      s_v(side * 0.18F, 0.060F, 0.036F),
      s_v(side * 0.34F, 0.120F, 0.070F),
    ],
    0.009F,
    7,
    RAIN_CAR_WIPER,
  )
  rain_car_tube(
    sink,
    [s_v(side * 0.34F, 0.120F, 0.070F), s_v(side * 0.48F, 0.180F, 0.104F)],
    0.011F,
    7,
    RAIN_CAR_INTERIOR_METAL,
  )
  rain_car_tube(
    sink,
    [
      s_v(side * 0.24F, 0.092F, 0.052F),
      s_v(side * 0.42F, 0.176F, 0.100F),
      s_v(side * 0.60F, 0.252F, 0.146F),
    ],
    0.012F,
    7,
    RAIN_CAR_RUBBER,
  )
  rain_car_tube(
    sink,
    [
      s_v(side * 0.27F, 0.104F, 0.060F),
      s_v(side * 0.44F, 0.184F, 0.106F),
      s_v(side * 0.61F, 0.257F, 0.150F),
    ],
    0.004F,
    6,
    RAIN_CAR_WIPER,
  )
}

///|
fn rain_car_material(
  state : AppState,
  id : Int32,
  maps : RainCarMaps,
  metallic : Float,
  clearcoat : Float,
  emissive~ : Float = 0.0F,
  transmission~ : Float = 0.0F,
  opacity~ : Float = 1.0F,
) -> Unit {
  s_mat(state, id, metallic, 1.0F, emissive~, clearcoat~)
  engine_do(state, "texture", [to_js(id), to_js(maps.albedo)])
  engine_do(state, "normalTexture", [to_js(id), to_js(maps.normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(maps.rough)])
  if transmission > 0.0F {
    engine_do(state, "transmission", [to_js(id), to_js(transmission)])
    engine_do(state, "ior", [to_js(id), to_js(1.52F)])
    engine_do(state, "absorption", [to_js(id), to_js(0.18F)])
  }
  if opacity < 1.0F {
    engine_do(state, "opacity", [to_js(id), to_js(opacity)])
  }
}

///|
fn rain_car_spawn_mesh(
  state : AppState,
  parent : Int32,
  key : String,
  build : (MeshSink) -> Unit,
  label : String,
  capacity~ : Int32 = 65536,
) -> Int32 {
  let mesh = rain_car_upload(state, key, build, capacity~)
  rain_mesh_part(
    state,
    parent,
    mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label,
  )
}

///|
fn rain_car_wheel_track(state : AppState, id : Int32, root : Int32) -> Unit {
  s_track_keys(
    state,
    id,
    root,
    "rotation",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2520.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2700.0F, -1.6F, 0.0F, 0.0F),
      s_key4(2760.0F, -9.5F, 0.0F, 0.0F),
      s_key4(2840.0F, -35.0F, 0.0F, 0.0F),
      s_key4(2860.0F, -35.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), -35.0F, 0.0F, 0.0F),
    ],
    angles=true,
  )
}

///|
fn rain_car_wiper_track(
  state : AppState,
  id : Int32,
  root : Int32,
  phase : Float,
) -> Unit {
  let keys : Array[JsValue] = []
  for sample in 0..<=12 {
    let tick = Float::from_int(sample * 15)
    let angle = 0.20F +
      s_sin(6.2831853F * Float::from_int(sample) / 12.0F + phase) * 0.38F
    keys.push(s_key4(tick, 0.0F, 0.0F, angle))
  }
  s_track_keys(state, id, root, "rotation", "loop", "linear", 180, keys)
}

///|
fn rain_car_build(state : AppState, road_y : Float) -> Int32 {
  let root = rain_root(state, s_v(0.0F, road_y, 0.0F), "Car_MaiBach")
  let headlight_carrier = rain_root(
    state,
    s_v(0.0F, 0.72F, -3.0F),
    "Maybach_Headlight_Carrier",
  )
  engine_do(state, "parent", [to_js(headlight_carrier), to_js(root)])
  let headlight_lamp = js_object_new()
  js_set(headlight_lamp, "target", to_js(headlight_carrier))
  js_set(headlight_lamp, "color", to_js(0xFFE2B8))
  js_set(headlight_lamp, "intensity", to_js(0.65F))
  engine_do(state, "lamp", [to_js(headlight_lamp)])
  let maps = rain_car_maps(state)

  let paint = rain_car_spawn_mesh(
    state, root, "rain-car-paint", rain_car_paint_mesh, "Maybach_Paint",
  )
  rain_car_material(state, paint, maps, 0.48F, 1.0F)

  let driver_paint = rain_car_spawn_mesh(
    state, root, "rain-car-driver-paint", rain_car_driver_paint_mesh, "Maybach_Driver_Door_Paint",
  )
  rain_car_material(state, driver_paint, maps, 0.48F, 1.0F)

  let glass = rain_car_spawn_mesh(
    state, root, "rain-car-glass", rain_car_glass_mesh, "Maybach_Glass",
  )
  rain_car_material(state, glass, maps, 0.0F, 1.0F, transmission=0.88F)

  let driver_glass = rain_car_spawn_mesh(
    state, root, "rain-car-driver-glass", rain_car_driver_glass_mesh, "Maybach_Driver_Window",
  )
  rain_car_material(state, driver_glass, maps, 0.0F, 1.0F, transmission=0.88F)

  let chrome = rain_car_spawn_mesh(
    state, root, "rain-car-chrome", rain_car_chrome_mesh, "Maybach_Chrome",
  )
  rain_car_material(state, chrome, maps, 1.0F, 0.35F)

  let driver_chrome = rain_car_spawn_mesh(
    state, root, "rain-car-driver-chrome", rain_car_driver_chrome_mesh, "Maybach_Driver_Chrome",
  )
  rain_car_material(state, driver_chrome, maps, 1.0F, 0.35F)

  let grille = rain_car_spawn_mesh(
    state, root, "rain-car-grille", rain_car_grille_mesh, "Maybach_Grille",
  )
  rain_car_material(state, grille, maps, 0.85F, 0.30F)

  let trim = rain_car_spawn_mesh(
    state, root, "rain-car-trim", rain_car_trim_mesh, "Maybach_Weatherstrip",
  )
  rain_car_material(state, trim, maps, 0.0F, 0.05F)

  let interior = rain_car_spawn_mesh(
    state, root, "rain-car-interior", rain_car_interior_mesh, "Maybach_Interior",
  )
  rain_car_material(state, interior, maps, 0.08F, 0.18F)

  let headlights = rain_car_spawn_mesh(
    state, root, "rain-car-headlights", rain_car_headlight_mesh, "Maybach_Headlights",
  )
  rain_car_material(state, headlights, maps, 0.12F, 1.0F, emissive=1.65F)

  let taillights = rain_car_spawn_mesh(
    state, root, "rain-car-taillights", rain_car_taillight_mesh, "Maybach_Taillights",
  )
  rain_car_material(state, taillights, maps, 0.12F, 1.0F, emissive=1.05F)

  let water = rain_car_spawn_mesh(
    state, root, "rain-car-rain-streaks", rain_car_water_mesh, "Maybach_Rain_Streaks",
  )
  rain_car_material(
    state,
    water,
    maps,
    0.0F,
    1.0F,
    transmission=0.35F,
    opacity=0.42F,
  )

  let tire = rain_car_upload(state, "rain-car-tire", rain_car_tire_mesh)
  let rim = rain_car_upload(state, "rain-car-rim", rain_car_rim_mesh)
  let brake = rain_car_upload(state, "rain-car-brake", rain_car_brake_mesh)
  let wheel_positions : Array[(Float, Float)] = [
    (-0.84F, -1.72F),
    (0.84F, -1.72F),
    (-0.84F, 1.70F),
    (0.84F, 1.70F),
  ]
  let wheel_names : Array[String] = ["FL", "FR", "RL", "RR"]
  for index in 0..<wheel_positions.length() {
    let (x, z) = wheel_positions[index]
    let wheel = rain_root(
      state,
      s_v(x, 0.36F, z),
      "Maybach_Wheel_\{wheel_names[index]}",
    )
    engine_do(state, "parent", [to_js(wheel), to_js(root)])
    let tire_part = rain_mesh_part(
      state,
      wheel,
      tire,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFFFFF,
      "Maybach_Tire_\{wheel_names[index]}",
    )
    let rim_part = rain_mesh_part(
      state,
      wheel,
      rim,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFFFFF,
      "Maybach_Rim_\{wheel_names[index]}",
    )
    let brake_part = rain_mesh_part(
      state,
      wheel,
      brake,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFFFFF,
      "Maybach_Brake_\{wheel_names[index]}",
    )
    rain_car_material(state, tire_part, maps, 0.0F, 0.02F)
    rain_car_material(state, rim_part, maps, 0.95F, 0.45F)
    rain_car_material(state, brake_part, maps, 0.65F, 0.12F)
    rain_car_wheel_track(state, 6 + index, wheel)
  }

  for index in 0..<2 {
    let side = if index == 0 { -1.0F } else { 1.0F }
    let pivot = rain_root(
      state,
      s_v(if index == 0 { -0.48F } else { 0.30F }, 1.045F, -0.905F),
      "Maybach_Wiper_\{index}",
    )
    engine_do(state, "parent", [to_js(pivot), to_js(root)])
    let wiper = rain_car_spawn_mesh(
      state,
      pivot,
      "rain-car-wiper-\{index}",
      fn(sink : MeshSink) { rain_car_wiper_mesh(sink, side) },
      "Maybach_Wiper_Blade_\{index}",
      capacity=8192,
    )
    rain_car_material(state, wiper, maps, 0.20F, 0.15F)
    rain_car_wiper_track(
      state,
      10 + index,
      pivot,
      Float::from_int(index) * 1.2F,
    )
  }

  let door = rain_root(
    state,
    s_v(-0.91F, 0.0F, -0.78F),
    "Maybach_Driver_Door_Hinge",
  )
  engine_do(state, "parent", [to_js(door), to_js(root)])
  engine_do(state, "parent", [to_js(driver_paint), to_js(door)])
  engine_do(state, "parent", [to_js(driver_glass), to_js(door)])
  engine_do(state, "parent", [to_js(driver_chrome), to_js(door)])
  s_track_keys(state, 12, door, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(600.0F, 0.0F, 0.0F, 0.0F),
    s_key4(630.0F, 0.0F, -0.58F, 0.0F),
    s_key4(660.0F, 0.0F, -0.58F, 0.0F),
    s_key4(700.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
  ])

  s_track_keys(state, 13, headlights, "opacity", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.80F, 0.0F, 0.0F),
    s_key4(600.0F, 0.80F, 0.0F, 0.0F),
    s_key4(606.0F, 0.45F, 0.0F, 0.0F),
    s_key4(612.0F, 0.90F, 0.0F, 0.0F),
    s_key4(2640.0F, 0.90F, 0.0F, 0.0F),
    s_key4(2700.0F, 1.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(RAIN_LOOP), 1.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 14, taillights, "opacity", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.55F, 0.0F, 0.0F),
    s_key4(2640.0F, 0.55F, 0.0F, 0.0F),
    s_key4(2700.0F, 1.0F, 0.0F, 0.0F),
    s_key4(2760.0F, 1.0F, 0.0F, 0.0F),
    s_key4(2840.0F, 1.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(RAIN_LOOP), 1.0F, 0.0F, 0.0F),
  ])
  root
}
