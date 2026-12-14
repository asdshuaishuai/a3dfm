///|
// The eagle's skin: one atlas, a rectangle a part, and what each texel of a
// part shows. The drawing plan of the sculpting pipeline (`SkinPlan`): brown
// contour feathers over the body and the trousers, the white of a bald eagle
// over the head and the neck with a jagged collar between, four bands of
// feather on the wing from the coverts to the near-black primaries, a white
// tail, a yellow bill with a pale cere and a dark nail, an amber eye with its
// painted catchlight, scaled yellow legs and dark talons; and the hawk's
// blue-grey.

const EAG_SKIN_W : Int32 = 1024

///|
const EAG_SKIN_H : Int32 = 512

///|
const EAG_SK_INSET : Float = 3.0F

///|
const EAG_SK_BODY : Int32 = 0

///|
const EAG_SK_NECK : Int32 = 1

///|
const EAG_SK_WING : Int32 = 2

///|
const EAG_SK_HEAD : Int32 = 3

///|
const EAG_SK_TAIL : Int32 = 4

///|
const EAG_SK_JAW : Int32 = 5

///|
const EAG_SK_BEAK : Int32 = 6

///|
const EAG_SK_LEG : Int32 = 7

///|
const EAG_SK_EYE : Int32 = 8

///|
const EAG_SK_RAMP : Int32 = 9

///|
const EAG_SK_TARSUS : Int32 = 10

///|
const EAG_SK_FOOT : Int32 = 11

///|
const EAG_SK_TALON : Int32 = 12

///|
const EAG_SK_HAWK : Int32 = 13

///|
const EAG_SK_HAWK_HEAD : Int32 = 14

///|
const EAG_SK_REGIONS : Int32 = 15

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
// the brown of the body, the white of the head, the yellow of the bill and feet
const EAG_BROWN : Int32 = 0x3D2C1E

///|
const EAG_FLIGHT : Int32 = 0x2E2218

///|
const EAG_WHITE : Int32 = 0xE6E2D8

///|
const EAG_YELLOW : Int32 = 0xC79C30

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn eag_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == EAG_SK_BODY {
    (0, 256, 512, 256)
  } else if region == EAG_SK_NECK {
    (512, 256, 128, 256)
  } else if region == EAG_SK_WING {
    (640, 256, 384, 256)
  } else if region == EAG_SK_HEAD {
    (0, 64, 256, 192)
  } else if region == EAG_SK_TAIL {
    (256, 160, 128, 96)
  } else if region == EAG_SK_JAW {
    (256, 64, 128, 96)
  } else if region == EAG_SK_BEAK {
    (384, 160, 240, 96)
  } else if region == EAG_SK_LEG {
    (624, 128, 192, 128)
  } else if region == EAG_SK_EYE {
    (816, 160, 96, 96)
  } else if region == EAG_SK_RAMP {
    (912, 160, 112, 72)
  } else if region == EAG_SK_TARSUS {
    (624, 0, 48, 96)
  } else if region == EAG_SK_FOOT {
    (672, 0, 96, 96)
  } else if region == EAG_SK_TALON {
    (768, 0, 96, 96)
  } else if region == EAG_SK_HAWK {
    (384, 64, 128, 96)
  } else {
    (512, 64, 112, 96)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts.
// On a tube a runs along it and b rounds it; on a plume a runs down it and b
// picks its band
fn eag_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == EAG_SK_BODY {
    (1.45F, 0.95F, 0.012F)
  } else if region == EAG_SK_NECK {
    (0.27F, 0.68F, 0.004F)
  } else if region == EAG_SK_WING {
    (0.42F, 0.10F, 0.010F)
  } else if region == EAG_SK_HEAD {
    (0.76F, 0.62F, 0.003F)
  } else if region == EAG_SK_TAIL {
    (0.32F, 0.075F, 0.008F)
  } else if region == EAG_SK_JAW {
    (0.17F, 0.10F, 0.004F)
  } else if region == EAG_SK_BEAK {
    (0.25F, 0.16F, 0.005F)
  } else if region == EAG_SK_LEG {
    (0.17F, 0.40F, 0.008F)
  } else if region == EAG_SK_TARSUS {
    (0.17F, 0.14F, 0.003F)
  } else if region == EAG_SK_FOOT {
    (0.11F, 0.07F, 0.003F)
  } else if region == EAG_SK_TALON {
    (0.04F, 0.03F, 0.002F)
  } else if region == EAG_SK_HAWK {
    (0.30F, 0.16F, 0.003F)
  } else if region == EAG_SK_HAWK_HEAD {
    (0.15F, 0.12F, 0.002F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
// the plan: its rectangles and metrics, and its three drawings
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
// the row of the ramp a rectangle-local height falls in: rows are four texels
// of the block's sixty-six inner ones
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
    s_mix_colour(0x4A3626, 0x3A2A1C, s_sstep(0.55F, 1.0F, a))
  } else if band == 1 {
    s_mix_colour(0x40301F, 0x2E2216, s_sstep(0.6F, 1.0F, a))
  } else if band == 2 {
    s_mix_colour(0x35281C, EAG_FLIGHT, s_sstep(0.3F, 0.75F, a))
  } else {
    s_mix_colour(EAG_FLIGHT, 0x17120E, s_sstep(0.25F, 0.8F, a))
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
  if region == EAG_SK_BODY {
    let (shade, _) = skin_feather_field(a, b, 34, 22, 0.72F, 0.9F, 71)
    skin_shade(EAG_BROWN, shade * (0.94F + 0.12F * s_value_noise(a, b, 4, 5)))
  } else if region == EAG_SK_NECK {
    // the collar where the white of the neck meets the brown of the body,
    // its edge broken by the noise
    let collar = s_sstep(
      0.1F,
      0.24F,
      a + 0.05F * (s_value_noise(b, a, 8, 13) - 0.5F),
    )
    let (shade, _) = skin_feather_field(b, a, 26, 10, 0.5F, 0.55F, 73)
    s_mix_colour(skin_shade(EAG_BROWN, shade), EAG_WHITE, collar)
  } else if region == EAG_SK_HEAD {
    eag_white(a, b, 24, 20, 79)
  } else if region == EAG_SK_WING {
    let (base, shaft, barbs, inside) = eag_wing_parts(a, b)
    skin_shade(base, (0.5F + 0.5F * inside) * (1.0F + 0.16F * shaft) + barbs)
  } else if region == EAG_SK_TAIL {
    let c = b - 0.5F
    skin_shade(
      s_mix_colour(EAG_WHITE, 0xB9B4A8, a * a * 0.7F),
      1.0F +
      0.05F * skin_fall(c, 0.06F) +
      0.02F * s_sin(100.531F * (s_abs(c) - 0.3F * a)),
    )
  } else if region == EAG_SK_BEAK {
    let edge = if b < 0.5F { b } else { 1.0F - b }
    let base = s_mix_colour(0xD9B24A, EAG_YELLOW, s_sstep(0.04F, 0.16F, a))
    // the tomium, the cutting edge, pale; a dark nail over the hook
    let pale = s_mix_colour(
      base,
      0xE6CC7C,
      0.6F * (1.0F - s_sstep(0.0F, 0.12F, edge)),
    )
    let grooves = s_sin(
      138.23F * b + 2.0F * s_value_noise(a * 4.0F, b * 3.0F, 8, 3),
    )
    s_mix_colour(
      skin_shade(
        pale,
        1.0F - 0.13F * skin_fall(b - 0.5F, 0.05F) + 0.03F * grooves,
      ),
      0x4E3A0E,
      s_sstep(0.86F, 0.93F, a),
    )
  } else if region == EAG_SK_JAW {
    s_mix_colour(0xB98C2C, 0x2A1210, s_sstep(0.72F, 0.98F, b))
  } else if region == EAG_SK_LEG {
    let (shade, _) = skin_feather_field(b, a, 18, 8, 0.6F, 0.8F, 83)
    skin_shade(EAG_BROWN, shade)
  } else if region == EAG_SK_EYE {
    eag_eye_colour(a, b)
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
  if region == EAG_SK_BODY {
    skin_feather_field(a, b, 34, 22, 0.72F, 0.9F, 71).1
  } else if region == EAG_SK_NECK {
    skin_feather_field(b, a, 26, 10, 0.5F, 0.45F, 73).1
  } else if region == EAG_SK_HEAD {
    skin_feather_field(a, b, 24, 20, 0.5F, 0.45F, 79).1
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
  } else if region == EAG_SK_LEG {
    skin_feather_field(b, a, 18, 8, 0.6F, 0.8F, 83).1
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
    if eag_ramp_row(b) == EAG_RAMP_HAWK_BEAK {
      0.3F
    } else {
      0.8F
    }
  } else if region == EAG_SK_HEAD {
    0.9F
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
