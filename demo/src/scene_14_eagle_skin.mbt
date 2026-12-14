///|
// The great eagle's skin, the drawing plan of the sculpting pipeline
// (`SkinPlan`): a white-tailed sea eagle after the Norse coast, grown to the
// bird of the myth — a pale head and neck over a dark brown body, a jagged
// collar between them; a white tail; a yellow bill with a horn tip over a
// yellow cere; scaly yellow legs with black talons; and the hawk's blue-grey.
//
// The body, the neck and the head are one surface, the axon, and read one
// rectangle: `a` rounds it from the chest's middle (0) through the right flank
// (1/4) and the back (1/2) to the chest again, `b` runs from the vent (0) up
// to the bill's base (1), so where the coat changes is a place on the bird and
// not a seam between parts. A wing feather reads its rectangle along itself,
// and across it the band of its row, from the coverts to the near-black
// primaries.

const EAG_SKIN_W : Int32 = 1024

///|
const EAG_SKIN_H : Int32 = 512

///|
const EAG_SK_INSET : Float = 3.0F

///|
const EAG_SK_AXON : Int32 = 0

///|
const EAG_SK_WING : Int32 = 1

///|
const EAG_SK_TAIL : Int32 = 2

///|
const EAG_SK_JAW : Int32 = 3

///|
const EAG_SK_BEAK : Int32 = 4

///|
const EAG_SK_EYE : Int32 = 5

///|
const EAG_SK_RAMP : Int32 = 6

///|
const EAG_SK_TROUSER : Int32 = 7

///|
const EAG_SK_TARSUS : Int32 = 8

///|
const EAG_SK_FOOT : Int32 = 9

///|
const EAG_SK_TALON : Int32 = 10

///|
const EAG_SK_HAWK : Int32 = 11

///|
const EAG_SK_HAWK_HEAD : Int32 = 12

///|

///|
// the folded wing's own face, under the feathers laid on it
const EAG_SK_MANTLE : Int32 = 13

///|
const EAG_SK_REGIONS : Int32 = 14

///|
// the ramp block's rows of flat colour
const EAG_RAMP_LID : Int32 = 0

///|
const EAG_RAMP_MARGIN : Int32 = 1

///|
const EAG_RAMP_HAWK_BEAK : Int32 = 2

///|
const EAG_RAMP_MOUTH : Int32 = 3

///|
const EAG_RAMP_NOSE : Int32 = 4

///|
const EAG_RAMP_CERE : Int32 = 5

///|
// the brown of the body, the pale of the head and the tail, the yellow of the
// bill and the feet
const EAG_BROWN : Int32 = 0x3D2C1E

///|
const EAG_WHITE : Int32 = 0xD4CFC2

///|
const EAG_YELLOW : Int32 = 0xC79C30

///|
// where on the axon the pale of the neck takes over from the brown of the
// chest, as a share of the way from the vent to the bill's base
const EAG_COLLAR : Float = 0.49F

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn eag_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == EAG_SK_AXON {
    (0, 256, 512, 256)
  } else if region == EAG_SK_WING {
    (512, 256, 384, 256)
  } else if region == EAG_SK_TAIL {
    (896, 256, 128, 256)
  } else if region == EAG_SK_JAW {
    (0, 128, 128, 96)
  } else if region == EAG_SK_BEAK {
    (128, 128, 240, 96)
  } else if region == EAG_SK_EYE {
    (368, 128, 96, 96)
  } else if region == EAG_SK_RAMP {
    (464, 128, 112, 72)
  } else if region == EAG_SK_TROUSER {
    (0, 0, 128, 128)
  } else if region == EAG_SK_TARSUS {
    (128, 0, 64, 128)
  } else if region == EAG_SK_FOOT {
    (192, 0, 112, 128)
  } else if region == EAG_SK_TALON {
    (304, 0, 96, 128)
  } else if region == EAG_SK_HAWK {
    (400, 0, 128, 128)
  } else if region == EAG_SK_HAWK_HEAD {
    (528, 0, 112, 128)
  } else {
    (576, 128, 256, 96)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts.
// The axon's a rounds it and its b runs along it; a feather reads a along
// itself and b across its band
fn eag_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == EAG_SK_AXON {
    (0.72F, 0.95F, 0.004F)
  } else if region == EAG_SK_WING {
    (0.3F, 0.08F, 0.005F)
  } else if region == EAG_SK_TAIL {
    (0.3F, 0.07F, 0.006F)
  } else if region == EAG_SK_JAW {
    (0.07F, 0.05F, 0.002F)
  } else if region == EAG_SK_BEAK {
    (0.085F, 0.06F, 0.003F)
  } else if region == EAG_SK_TROUSER {
    (0.17F, 0.34F, 0.008F)
  } else if region == EAG_SK_TARSUS {
    (0.13F, 0.09F, 0.003F)
  } else if region == EAG_SK_FOOT {
    (0.11F, 0.07F, 0.003F)
  } else if region == EAG_SK_TALON {
    (0.045F, 0.03F, 0.001F)
  } else if region == EAG_SK_HAWK {
    (0.1F, 0.1F, 0.003F)
  } else if region == EAG_SK_HAWK_HEAD {
    (0.05F, 0.06F, 0.002F)
  } else if region == EAG_SK_MANTLE {
    (0.5F, 0.12F, 0.003F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
fn eag_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<EAG_SK_REGIONS {
    rects.push(eag_skin_rect(region))
    metrics.push(eag_skin_metric(region))
  }
  SkinPlan::{
    width: EAG_SKIN_W,
    height: EAG_SKIN_H,
    inset: EAG_SK_INSET,
    rects,
    metrics,
    colour: eag_skin_colour,
    relief: eag_skin_relief,
    rough: eag_skin_rough,
  }
}

///|
// the row of the ramp a rectangle-local height falls in
fn eag_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn eag_ramp_colour(row : Int32) -> Int32 {
  if row == EAG_RAMP_LID {
    EAG_WHITE
  } else if row == EAG_RAMP_MARGIN {
    0x2B2218
  } else if row == EAG_RAMP_HAWK_BEAK {
    0x1C1814
  } else if row == EAG_RAMP_MOUTH {
    0x3A1512
  } else if row == EAG_RAMP_NOSE {
    0x1E160C
  } else if row == EAG_RAMP_CERE {
    0x8F7F52
  } else {
    0x808080
  }
}

///|
// the white of the head and neck: fine feathers, streaked back from the bill.
// `along` is the same streak on the head and the neck
fn eag_white(
  a : Float,
  b : Float,
  count : Int32,
  rows : Int32,
  seed : Int32,
) -> Int32 {
  let (shade, _) = skin_feather_field(a, b, count, rows, 0.5F, 0.45F, seed)
  skin_shade(
    EAG_WHITE,
    shade + 0.025F * (s_value_noise(a * 2.0F, b * 30.0F, 8, 11) - 0.5F),
  )
}

///|
// the coat of the axon: the body's brown in scalloped contour feathers, the
// pale of the neck and head above a collar whose edge the noise breaks. `a`
// rounds it from the chest's middle and `b` runs from the vent to the bill's
// base
fn eag_axon_colour(a : Float, b : Float) -> Int32 {
  let back = 0.5F - 0.5F * s_cos(6.2831853F * a)
  let (shade, _) = skin_feather_field(a, b * 2.0F, 34, 28, 0.72F, 0.9F, 71)
  // the breast is a shade warmer and lighter than the back
  let coat = s_mix_colour(0x4A3626, EAG_BROWN, s_sstep(0.2F, 0.8F, back))
  let body = skin_shade(
    coat,
    shade * (0.94F + 0.12F * s_value_noise(a, b, 4, 5)),
  )
  let pale = eag_white(a, (b - EAG_COLLAR) / (1.0F - EAG_COLLAR), 26, 40, 73)
  let collar = s_sstep(
    EAG_COLLAR - 0.02F,
    EAG_COLLAR + 0.05F,
    b + 0.03F * (s_value_noise(b, a, 8, 13) - 0.5F),
  )
  s_mix_colour(body, pale, collar)
}

///|
// the four bands of a wing feather across b, a running down the feather from
// its root: the coverts are the body's brown, the greater coverts a shade
// darker, the secondaries darken toward their tips and the primaries end near
// black. Each band is one feather's width: its vane is darkest along both
// edges, with a pale shaft up the middle. Returns the base colour, the shaft,
// the barbs and how far inside its edges the point lies
fn eag_wing_parts(a : Float, b : Float) -> (Int32, Float, Float, Float) {
  let band = (b * 4.0F).to_int()
  let band = if band < 0 { 0 } else if band > 3 { 3 } else { band }
  let within = b * 4.0F - Float::from_int(band)
  let c = within - 0.5F
  let base = if band == 0 {
    s_mix_colour(0x624A35, 0x4A3629, s_sstep(0.55F, 1.0F, a))
  } else if band == 1 {
    s_mix_colour(0x4E3A2A, 0x32261C, s_sstep(0.6F, 1.0F, a))
  } else if band == 2 {
    s_mix_colour(0x3C2E22, 0x2A2019, s_sstep(0.3F, 0.75F, a))
  } else {
    s_mix_colour(0x2E241B, 0x1A1511, s_sstep(0.25F, 0.8F, a))
  }
  let inside = s_sstep(0.0F, 0.09F, s_abs(within - 0.5F) + 0.41F)
  (
    base,
    skin_fall(c, 0.05F),
    0.03F * s_sin(100.531F * (s_abs(c) - 0.28F * a)),
    inside,
  )
}

///|
fn eag_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == EAG_SK_AXON {
    // the cere, the bare skin the bill grows out of
    s_mix_colour(eag_axon_colour(a, b), 0x8F7F52, s_sstep(0.988F, 1.0F, b))
  } else if region == EAG_SK_WING {
    let (base, shaft, barbs, inside) = eag_wing_parts(a, b)
    // a covert has a pale fringe round its tip
    let fringe = s_sstep(0.9F, 0.97F, a) *
      (1.0F - s_sstep(0.985F, 1.0F, a)) *
      (1.0F - s_sstep(0.5F, 0.54F, b))
    skin_shade(
      s_mix_colour(base, 0x8A7358, fringe * 0.6F),
      (0.68F + 0.32F * inside) * (1.0F + 0.3F * shaft) + barbs,
    )
  } else if region == EAG_SK_TAIL {
    // a runs out a feather: the white shades to a grey-brown tip, with a pale
    // shaft and a faint bar or two
    let c = b - 0.5F
    let bars = 0.04F * s_cos(56.55F * a + 1.0F) * s_sstep(0.2F, 0.5F, a)
    skin_shade(
      s_mix_colour(EAG_WHITE, 0xB9B4A8, a * a * 0.7F),
      1.0F + 0.05F * skin_fall(c, 0.06F) - bars,
    )
  } else if region == EAG_SK_BEAK {
    let edge = if b < 0.5F { b } else { 1.0F - b }
    let base = s_mix_colour(0xD9B24A, EAG_YELLOW, s_sstep(0.04F, 0.16F, a))
    // the tomium, the cutting edge, pale; a dark nail over the hook; the cere
    // a grey yellow at the root
    let pale = s_mix_colour(
      base,
      0xE6CC7C,
      0.6F * (1.0F - s_sstep(0.0F, 0.12F, edge)),
    )
    let grooves = s_sin(
      138.23F * b + 2.0F * s_value_noise(a * 4.0F, b * 3.0F, 8, 3),
    )
    let horn = s_mix_colour(
      skin_shade(
        pale,
        1.0F - 0.13F * skin_fall(b - 0.5F, 0.05F) + 0.03F * grooves,
      ),
      0x4E3A0E,
      s_sstep(0.86F, 0.93F, a),
    )
    s_mix_colour(horn, 0x8F7F52, 0.6F * (1.0F - s_sstep(0.0F, 0.07F, a)))
  } else if region == EAG_SK_JAW {
    s_mix_colour(0xB98C2C, 0x2A1210, s_sstep(0.72F, 0.98F, b))
  } else if region == EAG_SK_EYE {
    eag_eye_colour(a, b)
  } else if region == EAG_SK_MANTLE {
    // the folded wing's own face: small coverts in rows that run with the
    // chord (`b`), darkest toward the trailing edge
    let (shade, _) = skin_feather_field(a, b, 22, 9, 0.6F, 0.8F, 75)
    skin_shade(s_mix_colour(0x624A35, 0x34281E, s_sstep(0.25F, 0.9F, b)), shade)
  } else if region == EAG_SK_TROUSER {
    // the thigh's feathering hangs in long streaks down the leg (`a`)
    let streaks = s_value_noise(b, a * 0.25F, 24, 83) - 0.5F
    let broad = s_value_noise(b, a * 0.08F, 6, 85) - 0.5F
    skin_shade(EAG_BROWN, 1.0F + 0.22F * streaks + 0.16F * broad)
  } else if region == EAG_SK_TARSUS {
    let (dome, _, _) = skin_scales(b, a, 6, 14)
    skin_shade(s_mix_colour(0x8E6E20, EAG_YELLOW, dome), 0.92F + 0.08F * dome)
  } else if region == EAG_SK_FOOT {
    let (dome, _, _) = skin_scales(b, a, 8, 12, reach=0.7F)
    // the sole under the toe is darker and flat: a quarter of the way round
    let sole = s_sstep(0.1F, 0.19F, b) * (1.0F - s_sstep(0.31F, 0.4F, b))
    skin_shade(
      s_mix_colour(0x7A5E22, EAG_YELLOW, dome * (1.0F - sole)),
      0.9F + 0.1F * dome,
    )
  } else if region == EAG_SK_TALON {
    skin_shade(0x241E1A, 1.0F + 0.5F * s_sstep(0.5F, 1.0F, a))
  } else if region == EAG_SK_RAMP {
    eag_ramp_colour(eag_ramp_row(b))
  } else if region == EAG_SK_HAWK {
    let (shade, _) = skin_feather_field(a, b, 14, 8, 0.5F, 0.6F, 89)
    skin_shade(0x5F6C7A, shade)
  } else if region == EAG_SK_HAWK_HEAD {
    eag_white(a, b, 12, 10, 97)
  } else {
    0x808080
  }
}

///|
// the visible hemisphere of the eyeball projected onto a disc: pupil, iris
// with radial streaks, a dark rim, the skin round it, and one painted catchlight
fn eag_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn eag_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.41F
  let hv = b - 0.63F
  if hl * hl + hv * hv < 0.006F {
    0xFFFFFF
  } else {
    let r = eag_eye_radius(a, b)
    if r < 0.36F {
      0x070504
    } else if r < 0.40F {
      0x3A2408
    } else if r < 0.64F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      // a raptor's iris: amber-brown, darker toward the rim
      skin_shade(
        0x8E5E16,
        (1.0F + 0.1F * s_sin(31.0F * angle + 3.0F * s_value_noise(a, b, 8, 23))) *
        (0.7F + 0.3F * s_sstep(0.4F, 0.56F, r)),
      )
    } else if r < 0.70F {
      0x24180C
    } else {
      EAG_WHITE
    }
  }
}

///|
fn eag_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == EAG_SK_AXON {
    let body = skin_feather_field(a, b * 2.0F, 34, 28, 0.72F, 0.5F, 71).1
    let pale = skin_feather_field(
        a,
        (b - EAG_COLLAR) / (1.0F - EAG_COLLAR),
        26,
        40,
        0.5F,
        0.45F,
        73,
      ).1
    body + (pale - body) * s_sstep(EAG_COLLAR - 0.02F, EAG_COLLAR + 0.05F, b)
  } else if region == EAG_SK_WING {
    0.5F +
    0.4F * eag_wing_parts(a, b).1 -
    0.25F * (1.0F - eag_wing_parts(a, b).3)
  } else if region == EAG_SK_TAIL {
    0.5F + 0.35F * skin_fall(b - 0.5F, 0.07F)
  } else if region == EAG_SK_BEAK {
    let edge = if b < 0.5F { b } else { 1.0F - b }
    0.5F +
    0.25F * (1.0F - s_sstep(0.0F, 0.25F, edge)) +
    0.06F * s_sin(138.23F * b + 2.0F * s_value_noise(a * 4.0F, b * 3.0F, 8, 3))
  } else if region == EAG_SK_JAW {
    0.5F + 0.15F * (1.0F - s_sstep(0.0F, 0.3F, b))
  } else if region == EAG_SK_MANTLE {
    skin_feather_field(a, b, 22, 9, 0.6F, 0.8F, 75).1
  } else if region == EAG_SK_TROUSER {
    0.5F + 0.5F * (s_value_noise(b, a * 0.25F, 24, 83) - 0.5F)
  } else if region == EAG_SK_TARSUS {
    skin_scales(b, a, 6, 14).0
  } else if region == EAG_SK_FOOT {
    0.5F + 0.5F * skin_scales(b, a, 8, 12, reach=0.7F).0
  } else if region == EAG_SK_TALON {
    0.5F + 0.08F * s_sin(90.0F * b + 6.0F * a)
  } else if region == EAG_SK_HAWK {
    skin_feather_field(a, b, 14, 8, 0.5F, 0.6F, 89).1
  } else if region == EAG_SK_HAWK_HEAD {
    skin_feather_field(a, b, 12, 10, 0.5F, 0.45F, 97).1
  } else {
    0.5F
  }
}

///|
fn eag_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == EAG_SK_EYE {
    let hl = a - 0.41F
    let hv = b - 0.63F
    if hl * hl + hv * hv < 0.006F {
      0.08F
    } else if eag_eye_radius(a, b) < 0.64F {
      0.12F
    } else {
      0.8F
    }
  } else if region == EAG_SK_BEAK || region == EAG_SK_JAW {
    0.45F
  } else if region == EAG_SK_TARSUS || region == EAG_SK_FOOT {
    0.55F
  } else if region == EAG_SK_TALON {
    0.3F
  } else if region == EAG_SK_WING {
    0.8F
  } else if region == EAG_SK_TAIL || region == EAG_SK_HAWK_HEAD {
    0.85F
  } else if region == EAG_SK_RAMP {
    let row = eag_ramp_row(b)
    if row == EAG_RAMP_HAWK_BEAK || row == EAG_RAMP_CERE {
      0.4F
    } else {
      0.8F
    }
  } else {
    0.86F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("eag_skin_debug")
pub fn eag_skin_debug(kind : Int32) -> JsValue {
  let plan = eag_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
