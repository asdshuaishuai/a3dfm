///|
// The pelican's skin is one 1024 x 512 albedo atlas with a normal map and a
// roughness map at half size over the same layout. Every part of the bird reads
// its own rectangle, so each pattern is a function of rectangle-local (a, b).
// Nothing here depends on the tick: the maps are generated once per session.

const PEL_SKIN_W : Int32 = 1024

///|
const PEL_SKIN_H : Int32 = 512

///|
const PEL_SK_INSET : Float = 3.0F

///|
const PEL_SK_RAMP : Int32 = 0

///|
const PEL_SK_EYE : Int32 = 1

///|
const PEL_SK_SHIN : Int32 = 2

///|
const PEL_SK_FOOT : Int32 = 3

///|
const PEL_SK_THIGH : Int32 = 4

///|
const PEL_SK_SCARF : Int32 = 5

///|
const PEL_SK_BEAK : Int32 = 6

///|
const PEL_SK_POUCH : Int32 = 7

///|
const PEL_SK_HEAD : Int32 = 8

///|
const PEL_SK_TAIL : Int32 = 9

///|
const PEL_SK_WING : Int32 = 10

///|
const PEL_SK_NECK : Int32 = 11

///|
const PEL_SK_BODY : Int32 = 12

///|
const PEL_SK_REGIONS : Int32 = 13

///|
const PEL_SK_RAMP_LID : Int32 = 0

///|
const PEL_SK_RAMP_MARGIN : Int32 = 1

///|
const PEL_SK_RAMP_WHITE : Int32 = 2

///|
const PEL_SK_RAMP_MOUTH : Int32 = 3

///|
const PEL_SK_MOUTH_GLOW : Int32 = 0xD9604A

///|
fn pel_frac(value : Float) -> Float {
  value - value.floor()
}

///|
// a soft bump: one at the centre, a quarter of that one width away
fn pel_fall(value : Float, width : Float) -> Float {
  let t = 1.0F + value * value / (width * width)
  1.0F / (t * t)
}

///|
// The scalloped feather field in feather units: `along` grows toward the roots
// by one per row and alternate rows are staggered by half a feather, so every
// feather lies on the one behind it and shows a rounded lobe of depth `lobe`.
// A feather is highest at its tip edge and sinks under the next one, so each
// edge is a step down. Returns the albedo multiplier and the relief (0 .. 1).
fn pel_feather(across : Float, along : Float, lobe : Float) -> (Float, Float) {
  let row = along.floor()
  let fb = along - row
  let fa = pel_frac(across - 0.5F * Float::from_int(row.to_int() & 1))
  let split = 2.0F * fa - 1.0F
  let dome = 1.0F - split * split
  let edge = 1.0F - lobe * dome.sqrt()
  if fb > edge {
    let d = fb - edge
    (
      1.0F +
      0.05F * pel_fall(d - 0.05F, 0.045F) -
      0.05F * pel_fall(d, 0.012F) +
      0.03F * dome +
      0.012F * s_sin(43.9823F * (s_abs(split) - 0.3F * d)),
      0.30F +
      0.30F * (1.0F - s_sstep(0.0F, 1.3F, d)) +
      0.05F * dome +
      0.04F * pel_fall(split, 0.12F),
    )
  } else {
    let low = 2.0F * pel_frac(fa + 0.5F) - 1.0F
    let dome_low = 1.0F - low * low
    let reach = fb + lobe * dome_low
    (
      1.0F -
      0.14F * pel_fall(edge - fb - 0.02F, 0.07F) +
      0.03F * dome_low +
      0.012F * s_sin(43.9823F * (s_abs(low) - 0.3F * reach)),
      0.30F +
      0.30F * (1.0F - s_sstep(0.0F, 1.3F, reach)) +
      0.05F * dome_low +
      0.04F * pel_fall(low, 0.12F),
    )
  }
}

///|
// The feather field over a rectangle: `count` feathers round and `rows` rows
// along, both wobbling a little so they are not a grid; `soft` scales how
// strongly the edges are shaded.
fn pel_feather_field(
  a : Float,
  b : Float,
  count : Int32,
  rows : Int32,
  lobe : Float,
  soft : Float,
  seed : Int32,
) -> (Float, Float) {
  let across = a * Float::from_int(count) +
    0.30F * (s_value_noise(a, b, 6, seed) - 0.5F)
  let along = b * Float::from_int(rows) +
    64.0F +
    0.35F * (s_value_noise(a, b, 5, seed + 1) - 0.5F)
  let (shade, relief) = pel_feather(across, along, lobe)
  (1.0F + (shade - 1.0F) * soft, relief)
}

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn pel_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == PEL_SK_BODY {
    (0, 256, 512, 256)
  } else if region == PEL_SK_NECK {
    (512, 256, 128, 256)
  } else if region == PEL_SK_WING {
    (640, 256, 384, 256)
  } else if region == PEL_SK_HEAD {
    (0, 64, 256, 192)
  } else if region == PEL_SK_TAIL {
    (256, 160, 128, 96)
  } else if region == PEL_SK_POUCH {
    (256, 64, 256, 96)
  } else if region == PEL_SK_BEAK {
    (384, 160, 240, 96)
  } else if region == PEL_SK_SCARF {
    (624, 128, 192, 128)
  } else if region == PEL_SK_EYE {
    (816, 160, 96, 96)
  } else if region == PEL_SK_RAMP {
    (912, 160, 112, 72)
  } else if region == PEL_SK_SHIN {
    (624, 0, 48, 96)
  } else if region == PEL_SK_FOOT {
    (672, 0, 96, 96)
  } else {
    (768, 0, 96, 96)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts
fn pel_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == PEL_SK_BODY {
    (2.30F, 1.10F, 0.030F)
  } else if region == PEL_SK_NECK {
    (0.95F, 0.55F, 0.005F)
  } else if region == PEL_SK_WING {
    (0.46F, 0.10F, 0.010F)
  } else if region == PEL_SK_HEAD {
    (1.00F, 0.47F, 0.004F)
  } else if region == PEL_SK_TAIL {
    (0.30F, 0.07F, 0.008F)
  } else if region == PEL_SK_POUCH {
    (0.74F, 0.40F, 0.012F)
  } else if region == PEL_SK_BEAK {
    (0.74F, 0.30F, 0.006F)
  } else if region == PEL_SK_SCARF {
    (1.00F, 0.28F, 0.006F)
  } else if region == PEL_SK_SHIN {
    (0.22F, 0.40F, 0.004F)
  } else if region == PEL_SK_FOOT {
    (0.22F, 0.16F, 0.003F)
  } else if region == PEL_SK_THIGH {
    (0.55F, 0.40F, 0.012F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
// uv inside one region of the skin atlas from rectangle-local coordinates
fn pel_skin_uv(region : Int32, a : Float, b : Float) -> (Float, Float) {
  let (x, y, w, h) = pel_skin_rect(region)
  s_atlas_uv(x, y, w, h, PEL_SK_INSET, PEL_SKIN_W, PEL_SKIN_H, a, b)
}

///|
// The ramp block holds flat colours in sixteen rows of four texels that start
// three texels above the block's floor, inside its gutter. `t` blends from a
// row into the one above it, which is how an eyelid gets its dark margin: the
// sample runs from the first texel of a row to the first of the next.
fn pel_skin_ramp_uv(row : Int32, t : Float) -> (Float, Float) {
  s_atlas_ramp_uv(0.95F, 163, 4, PEL_SKIN_H, row, t)
}

///|
// the row a rectangle-local height falls in; rows are four texels of the
// block's sixty-six inner ones
fn pel_skin_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn pel_skin_ramp_colour(row : Int32) -> Int32 {
  if row == PEL_SK_RAMP_LID {
    0xF4EBDD
  } else if row == PEL_SK_RAMP_MARGIN {
    0x4A3830
  } else if row == PEL_SK_RAMP_WHITE {
    0xFDFBF6
  } else if row == PEL_SK_RAMP_MOUTH {
    0x5E2222
  } else if row == 4 {
    0x110D0B
  } else if row == 5 {
    0xC8352E
  } else if row == 6 {
    0xE8922C
  } else if row == 7 {
    0xF4CB6C
  } else if row == 8 {
    0xE68130
  } else if row == 9 {
    0xF1B964
  } else if row == 10 {
    0xDDDFE2
  } else if row == 11 {
    0xD4582A
  } else if row == 12 {
    0xFFFFFF
  } else if row == 13 {
    0xC9D3D8
  } else {
    0x6F8A96
  }
}

///|
fn pel_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == PEL_SK_BODY {
    let (shade, _) = pel_feather_field(a, b, 38, 19, 0.72F, 0.9F, 31)
    let back = pel_fall(a - 0.5F, 0.24F)
    pel_shade_colour(
      0xFDFBF6,
      shade * (1.0F - 0.06F * back) +
      0.025F * (s_value_noise(a, b, 8, 5) - 0.5F),
    )
  } else if region == PEL_SK_NECK {
    let (shade, _) = pel_feather_field(a, b, 20, 30, 0.5F, 0.4F, 37)
    pel_shade_colour(
      0xFBF8F2,
      shade * (1.0F - 0.05F * pel_fall(a - 0.5F, 0.22F)),
    )
  } else if region == PEL_SK_THIGH {
    let (shade, _) = pel_feather_field(a, b, 10, 10, 0.6F, 0.8F, 41)
    pel_shade_colour(0xFDFBF6, shade)
  } else if region == PEL_SK_WING {
    let (base, bar, shaft, barbs) = pel_sk_wing_parts(a, b)
    pel_shade_colour(
      s_mix_colour(base, 0x50545C, bar * 0.85F),
      1.0F + 0.05F * shaft + barbs,
    )
  } else if region == PEL_SK_TAIL {
    let c = b - 0.5F
    pel_shade_colour(
      s_mix_colour(0xFCFAF5, 0xD3D7DC, a * a),
      1.0F +
      0.05F * pel_fall(c, 0.06F) +
      0.02F * s_sin(100.531F * (s_abs(c) - 0.3F * a)),
    )
  } else if region == PEL_SK_HEAD {
    // fine streaks combed back from the beak, bare yellowish skin at the face
    // and a ring of it around each eye
    let front = pel_fall(if a < 0.5F { a } else { 1.0F - a }, 0.1F) *
      pel_fall(b - 0.5F, 0.28F)
    let eye_a = if a < 0.5F { 0.161F } else { 0.839F }
    let ra = (a - eye_a) / 0.048F
    let rb = (b - 0.55F) / 0.1F
    let ring = pel_fall((ra * ra + rb * rb).sqrt() - 1.0F, 0.22F)
    pel_shade_colour(
      s_mix_colour(
        s_mix_colour(0xFBF8F2, 0xEFCF96, front * 0.8F),
        0xE3B273,
        ring * 0.6F,
      ),
      1.0F + 0.03F * (s_value_noise(a * 2.0F, b * 44.0F, 8, 11) - 0.5F),
    )
  } else if region == PEL_SK_BEAK {
    let edge = if b < 0.5F { b } else { 1.0F - b }
    let base = s_mix_colour(
      s_mix_colour(0xF4CB6C, 0xF2A94A, s_sstep(0.0F, 0.5F, a)),
      0xE68130,
      s_sstep(0.45F, 1.0F, a),
    )
    let pale = s_mix_colour(
      base,
      0xF9E2AE,
      0.55F * (1.0F - s_sstep(0.0F, 0.14F, edge)),
    )
    let grooves = s_sin(
      138.23F * b + 2.0F * s_value_noise(a * 4.0F, b * 3.0F, 8, 3),
    )
    s_mix_colour(
      pel_shade_colour(
        pale,
        1.0F - 0.13F * pel_fall(b - 0.5F, 0.05F) + 0.03F * grooves,
      ),
      0xD4582A,
      s_sstep(0.905F, 0.95F, a),
    )
  } else if region == PEL_SK_POUCH {
    let across = s_abs(b - 0.5F) * 2.0F
    let colour = s_mix_colour(
      s_mix_colour(
        0xD9945E,
        s_mix_colour(0xF7C86E, 0xEDAA4C, 1.0F - across),
        s_sstep(0.0F, 0.4F, a),
      ),
      0xF8DA9A,
      0.5F * (1.0F - s_sstep(0.0F, 0.1F, across)),
    )
    let (fold, crease) = pel_sk_pouch_folds(a, b)
    pel_shade_colour(colour, 1.0F - 0.05F * fold + 0.03F * crease)
  } else if region == PEL_SK_SCARF {
    let (rib, weave) = pel_sk_scarf_weave(a, b)
    pel_shade_colour(
      0xC8352E,
      1.0F +
      0.07F * rib +
      0.03F * weave +
      0.04F * (s_value_noise(a, b, 8, 17) - 0.5F),
    )
  } else if region == PEL_SK_EYE {
    pel_sk_eye_colour(a, b)
  } else if region == PEL_SK_SHIN {
    let (dome, _) = pel_sk_scale_dome(a, b)
    pel_shade_colour(0xE8922C, 0.9F + 0.1F * dome)
  } else if region == PEL_SK_FOOT {
    let (dome, web) = pel_sk_scale_dome(a, b)
    pel_shade_colour(
      s_mix_colour(0xE28A2A, 0xC8741E, web),
      0.9F + 0.1F * dome * (1.0F - web),
    )
  } else if region == PEL_SK_RAMP {
    pel_skin_ramp_colour(pel_skin_ramp_row(b))
  } else {
    0x808080
  }
}

///|
// four bands of long feather across b: coverts, greater coverts with a dark
// bar, then secondaries and primaries that are black over their outer half.
// Returns the base colour, the dark bar, the shaft and the barbs.
fn pel_sk_wing_parts(a : Float, b : Float) -> (Int32, Float, Float, Float) {
  let band = (b * 4.0F).to_int()
  let band = if band < 0 { 0 } else if band > 3 { 3 } else { band }
  let c = b * 4.0F - Float::from_int(band) - 0.5F
  let base = if band <= 1 {
    s_mix_colour(0xFBFAF6, 0xDDDFE2, a)
  } else {
    s_mix_colour(0xE6E8EA, 0x2B2E33, s_sstep(0.2F, 0.62F, a))
  }
  let bar = if band == 1 {
    s_sstep(0.74F, 0.8F, a) * (1.0F - s_sstep(0.9F, 0.96F, a))
  } else {
    0.0F
  }
  (
    base,
    bar,
    pel_fall(c, 0.06F),
    0.025F * s_sin(100.531F * (s_abs(c) - 0.28F * a)),
  )
}

///|
// the long folds of the pouch that wander along it, and cross wrinkles
// near the throat
fn pel_sk_pouch_folds(a : Float, b : Float) -> (Float, Float) {
  (
    s_sin(34.557F * b + 3.0F * s_value_noise(a * 3.0F, b * 2.0F, 8, 9)),
    s_sin(138.23F * a) * (1.0F - s_sstep(0.1F, 0.5F, a)),
  )
}

///|
// a twill weave: diagonal ribs over a finer cross thread
fn pel_sk_scarf_weave(a : Float, b : Float) -> (Float, Float) {
  (
    s_sin(150.796F * a + 100.531F * b),
    s_sin(301.593F * a) * s_sin(201.062F * b),
  )
}

///|
// overlapping scales: a runs around the limb, b along it. Returns how domed
// the cell is and, on a foot, how far into the webbing
fn pel_sk_scale_dome(a : Float, b : Float) -> (Float, Float) {
  let row = (b * 14.0F).floor()
  let ca = pel_frac(a * 6.0F + 0.5F * Float::from_int(row.to_int() & 1)) - 0.5F
  let cb = pel_frac(b * 14.0F) - 0.5F
  (
    1.0F - s_sstep(0.25F, 0.52F, (ca * ca * 4.0F + cb * cb * 1.44F).sqrt()),
    1.0F - s_sstep(0.3F, 0.42F, b),
  )
}

///|
// the visible hemisphere of the eyeball projected onto a disc: pupil, iris
// with radial streaks, a dark rim, skin, and one painted catchlight
fn pel_sk_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn pel_sk_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.405F
  let hv = b - 0.625F
  if hl * hl + hv * hv < 0.0072F {
    0xFFFFFF
  } else {
    let r = pel_sk_eye_radius(a, b)
    if r < 0.30F {
      0x110D0B
    } else if r < 0.335F {
      0x5A3410
    } else if r < 0.62F {
      let angle = pel_atan2(b - 0.5F, a - 0.5F)
      pel_shade_colour(
        0xE29C36,
        (
          1.0F +
          0.09F * s_sin(29.0F * angle + 3.0F * s_value_noise(a, b, 8, 23))
        ) *
        (0.72F + 0.28F * s_sstep(0.335F, 0.5F, r)),
      )
    } else if r < 0.70F {
      0x2E2014
    } else {
      0xF2E6D4
    }
  }
}

///|
fn pel_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == PEL_SK_BODY {
    pel_feather_field(a, b, 38, 19, 0.72F, 0.9F, 31).1
  } else if region == PEL_SK_NECK {
    pel_feather_field(a, b, 20, 30, 0.5F, 0.4F, 37).1
  } else if region == PEL_SK_THIGH {
    pel_feather_field(a, b, 10, 10, 0.6F, 0.8F, 41).1
  } else if region == PEL_SK_WING {
    0.5F + 0.4F * pel_sk_wing_parts(a, b).2
  } else if region == PEL_SK_TAIL {
    0.5F + 0.35F * pel_fall(b - 0.5F, 0.07F)
  } else if region == PEL_SK_BEAK {
    let edge = if b < 0.5F { b } else { 1.0F - b }
    0.5F +
    0.25F * (1.0F - s_sstep(0.0F, 0.25F, edge)) +
    0.06F * s_sin(138.23F * b + 2.0F * s_value_noise(a * 4.0F, b * 3.0F, 8, 3))
  } else if region == PEL_SK_POUCH {
    let (fold, crease) = pel_sk_pouch_folds(a, b)
    0.5F + 0.22F * fold * (1.3F - a) + 0.08F * crease
  } else if region == PEL_SK_SCARF {
    let (rib, weave) = pel_sk_scarf_weave(a, b)
    0.5F + 0.3F * rib + 0.1F * weave
  } else if region == PEL_SK_SHIN || region == PEL_SK_FOOT {
    let (dome, web) = pel_sk_scale_dome(a, b)
    0.5F + 0.4F * dome * (if region == PEL_SK_FOOT { 1.0F - web } else { 1.0F })
  } else {
    0.5F
  }
}

///|
fn pel_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == PEL_SK_EYE {
    let hl = a - 0.405F
    let hv = b - 0.625F
    if hl * hl + hv * hv < 0.0072F {
      0.08F
    } else {
      let r = pel_sk_eye_radius(a, b)
      if r < 0.335F {
        0.12F
      } else if r < 0.70F {
        0.14F
      } else {
        0.8F
      }
    }
  } else if region == PEL_SK_BEAK {
    0.45F
  } else if region == PEL_SK_POUCH {
    0.6F
  } else if region == PEL_SK_SHIN || region == PEL_SK_FOOT {
    0.55F
  } else if region == PEL_SK_WING {
    0.8F
  } else if region == PEL_SK_TAIL {
    0.85F
  } else if region == PEL_SK_HEAD {
    0.9F
  } else if region == PEL_SK_RAMP {
    if pel_skin_ramp_row(b) == 4 {
      0.12F
    } else {
      0.8F
    }
  } else if region == PEL_SK_BODY {
    0.86F
  } else if region == PEL_SK_SCARF {
    0.9F
  } else {
    0.88F
  }
}

///|
fn pel_skin_region_map() -> FixedArray[Int32] {
  let map = FixedArray::make(PEL_SKIN_W * PEL_SKIN_H, -1)
  for region in 0..<PEL_SK_REGIONS {
    let (x, y, w, h) = pel_skin_rect(region)
    for row in 0..<h {
      let at = (y + row) * PEL_SKIN_W + x
      for col in 0..<w {
        map[at + col] = region
      }
    }
  }
  map
}

///|
// texel centre of a full-size pixel in one region, in rectangle-local units
fn pel_skin_local(region : Int32, px : Int32, py : Int32) -> (Float, Float) {
  let (x, y, w, h) = pel_skin_rect(region)
  s_atlas_local(x, y, w, h, PEL_SK_INSET, px, py)
}

///|
fn pel_skin_albedo() -> JsUint8Array {
  let data = js_u8_array_new(PEL_SKIN_W * PEL_SKIN_H * 4)
  let map = pel_skin_region_map()
  let mut at = 0
  for y in 0..<PEL_SKIN_H {
    let line = y * PEL_SKIN_W
    for x in 0..<PEL_SKIN_W {
      let region = map[line + x]
      let (a, b) = pel_skin_local(region, x, y)
      let colour = pel_skin_colour(region, a, b)
      u8_set(data, at, colour >> 16)
      u8_set(data, at + 1, colour >> 8)
      u8_set(data, at + 2, colour)
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
fn pel_skin_roughness() -> JsUint8Array {
  let width = PEL_SKIN_W / 2
  let height = PEL_SKIN_H / 2
  let data = js_u8_array_new(width * height * 4)
  let map = pel_skin_region_map()
  let mut at = 0
  for y in 0..<height {
    let line = y * 2 * PEL_SKIN_W
    for x in 0..<width {
      let region = map[line + x * 2]
      let (a, b) = pel_skin_local(region, x * 2, y * 2)
      s_atlas_store(data, at, pel_skin_rough(region, a, b))
      at += 4
    }
  }
  data
}

///|
// the relief sampled one texel either way: a slope per world unit, so the
// strength of a bump does not depend on the size of its rectangle
fn pel_skin_normal() -> JsUint8Array {
  let width = PEL_SKIN_W / 2
  let height = PEL_SKIN_H / 2
  let data = js_u8_array_new(width * height * 4)
  let map = pel_skin_region_map()
  let mut at = 0
  for y in 0..<height {
    let line = y * 2 * PEL_SKIN_W
    for x in 0..<width {
      let region = map[line + x * 2]
      let (a, b) = pel_skin_local(region, x * 2, y * 2)
      let (_, _, rw, rh) = pel_skin_rect(region)
      let (extent_a, extent_b, lift) = pel_skin_metric(region)
      if lift <= 0.0F {
        u8_set(data, at, 128)
        u8_set(data, at + 1, 128)
        u8_set(data, at + 2, 255)
      } else {
        let step_a = 2.0F / (Float::from_int(rw) - 2.0F * PEL_SK_INSET)
        let step_b = 2.0F / (Float::from_int(rh) - 2.0F * PEL_SK_INSET)
        let nx = (
            pel_skin_relief(region, a - step_a, b) -
            pel_skin_relief(region, a + step_a, b)
          ) *
          lift /
          (2.0F * step_a * extent_a)
        let ny = (
            pel_skin_relief(region, a, b - step_b) -
            pel_skin_relief(region, a, b + step_b)
          ) *
          lift /
          (2.0F * step_b * extent_b)
        let length = (nx * nx + ny * ny + 1.0F).sqrt()
        u8_set(data, at, (127.5F + 127.5F * nx / length).to_int())
        u8_set(data, at + 1, (127.5F + 127.5F * ny / length).to_int())
        u8_set(data, at + 2, (127.5F + 127.5F / length).to_int())
      }
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// the mouth's glow patch in the half-size emission map: eleven columns by nine
// rows of texels under the mouth's ramp texel
const PEL_SK_MOUTH_HALF_X : Int32 = 5

///|
const PEL_SK_MOUTH_HALF_Y : Int32 = 4

///|
const PEL_SK_MOUTH_THROAT : Int32 = 0x8E2A26

///|
const PEL_SK_MOUTH_TONGUE : Int32 = 0xF2A48C

///|
// the texel the mouth's ramp row falls on in the half-size maps
fn pel_skin_mouth_centre() -> (Int32, Int32) {
  let (u, v) = pel_skin_ramp_uv(PEL_SK_RAMP_MOUTH, 0.5F)
  (
    (u * Float::from_int(PEL_SKIN_W / 2)).to_int(),
    (v * Float::from_int(PEL_SKIN_H / 2)).to_int(),
  )
}

///|
// a place on the glow patch: `along` runs throat to tip and `across` lip to
// lip, each kept a texel and a half inside so no black blends in
fn pel_skin_mouth_uv(along : Float, across : Float) -> (Float, Float) {
  let (centre_x, centre_y) = pel_skin_mouth_centre()
  (
    (
      Float::from_int(centre_x - PEL_SK_MOUTH_HALF_X) +
      1.5F +
      s_clamp01(along) * Float::from_int(2 * PEL_SK_MOUTH_HALF_X - 2)
    ) /
    Float::from_int(PEL_SKIN_W / 2),
    (
      Float::from_int(centre_y - PEL_SK_MOUTH_HALF_Y) +
      1.5F +
      s_clamp01(across) * Float::from_int(2 * PEL_SK_MOUTH_HALF_Y - 2)
    ) /
    Float::from_int(PEL_SKIN_H / 2),
  )
}

///|
// The mouth shines on its own: black everywhere but for the glow patch, where
// a lit flesh colour stands in for the bounce light the shaders do not
// compute. The floor of an open beak faces down, away from the key light, and
// read as a hole without it. The patch runs deep red at the throat to flesh at
// the tip and lightens over the tongue in its middle rows.
fn pel_skin_emissive() -> JsUint8Array {
  let width = PEL_SKIN_W / 2
  let height = PEL_SKIN_H / 2
  let data = js_u8_array_new(width * height * 4)
  let mut alpha = 3
  while alpha < width * height * 4 {
    u8_set(data, alpha, 255)
    alpha += 4
  }
  let (centre_x, centre_y) = pel_skin_mouth_centre()
  for
    row in (centre_y - PEL_SK_MOUTH_HALF_Y)..<=(centre_y + PEL_SK_MOUTH_HALF_Y) {
    let across = Float::from_int(row - centre_y + PEL_SK_MOUTH_HALF_Y) /
      Float::from_int(2 * PEL_SK_MOUTH_HALF_Y)
    let tongue = 1.0F - s_abs(2.0F * across - 1.0F)
    for
      column in (centre_x - PEL_SK_MOUTH_HALF_X)..<=(centre_x +
      PEL_SK_MOUTH_HALF_X) {
      let along = Float::from_int(column - centre_x + PEL_SK_MOUTH_HALF_X) /
        Float::from_int(2 * PEL_SK_MOUTH_HALF_X)
      let colour = s_mix_colour(
        s_mix_colour(PEL_SK_MOUTH_THROAT, PEL_SK_MOUTH_GLOW, along),
        PEL_SK_MOUTH_TONGUE,
        tongue * tongue * 0.5F,
      )
      let at = (row * width + column) * 4
      u8_set(data, at, colour >> 16)
      u8_set(data, at + 1, colour >> 8)
      u8_set(data, at + 2, colour)
      u8_set(data, at + 3, 255)
    }
  }
  data
}

///|
// Uploads the four maps once per page session and binds them to the bird.
fn pel_skin_bind(state : AppState, bird : Int32) -> Unit {
  let albedo = s_upload_bytes_cached(
    state,
    "pelican-skin",
    PEL_SKIN_W,
    PEL_SKIN_H,
    @core.TEXTURE_WRAP_CLAMP,
    pel_skin_albedo,
  )
  let normal = s_upload_bytes_cached(
    state,
    "pelican-skin-normal",
    PEL_SKIN_W / 2,
    PEL_SKIN_H / 2,
    @core.TEXTURE_WRAP_CLAMP,
    pel_skin_normal,
  )
  let rough = s_upload_bytes_cached(
    state,
    "pelican-skin-rough",
    PEL_SKIN_W / 2,
    PEL_SKIN_H / 2,
    @core.TEXTURE_WRAP_CLAMP,
    pel_skin_roughness,
  )
  let glow = s_upload_bytes_cached(
    state,
    "pelican-skin-emissive",
    PEL_SKIN_W / 2,
    PEL_SKIN_H / 2,
    @core.TEXTURE_WRAP_CLAMP,
    pel_skin_emissive,
  )
  engine_do(state, "texture", [to_js(bird), to_js(albedo)])
  engine_do(state, "normalTexture", [to_js(bird), to_js(normal)])
  engine_do(state, "roughnessTexture", [to_js(bird), to_js(rough)])
  engine_do(state, "emissiveTexture", [to_js(bird), to_js(glow)])
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("pel_skin_debug")
pub fn pel_skin_debug(kind : Int32) -> JsValue {
  if kind == 0 {
    to_js(pel_skin_albedo())
  } else if kind == 1 {
    to_js(pel_skin_normal())
  } else if kind == 2 {
    to_js(pel_skin_roughness())
  } else {
    to_js(pel_skin_emissive())
  }
}
