///|
// The serpent's skin, the drawing plan of the sculpting pipeline (`SkinPlan`):
// a serpent of the ash in the chapter's cold light, dark olive above with
// broken blotches of a darker brown down its back, flanks a lighter olive, and
// the belly a pale grey-green in transverse scutes. The scales overlap in
// staggered rows and carry a little relief; the head is darker on top with a
// pale lip under a dark mouth line; the eye is amber about a vertical slit and
// the glossiest thing on it; the tongue is dark.

const SERP_SKIN_W : Int32 = 1024

///|
const SERP_SKIN_H : Int32 = 256

///|
const SERP_SK_INSET : Float = 3.0F

///|
// the body from the tail to the snout: `a` rounds it from the belly and `b`
// runs along it
const SERP_SK_BODY : Int32 = 0

///|
const SERP_SK_EYE : Int32 = 1

///|
const SERP_SK_TONGUE : Int32 = 2

///|
const SERP_SK_REGIONS : Int32 = 3

///|
// where the head begins on the body, and where the mouth line runs
const SERP_HEAD : Float = 0.88F

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn serp_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == SERP_SK_BODY {
    (0, 2, 760, 250)
  } else if region == SERP_SK_EYE {
    (772, 176, 76, 76)
  } else {
    (772, 2, 76, 76)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts
fn serp_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == SERP_SK_BODY {
    (0.5F, 4.8F, 0.0016F)
  } else if region == SERP_SK_TONGUE {
    (0.012F, 0.012F, 0.0F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
fn serp_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<SERP_SK_REGIONS {
    rects.push(serp_skin_rect(region))
    metrics.push(serp_skin_metric(region))
  }
  SkinPlan::{
    width: SERP_SKIN_W,
    height: SERP_SKIN_H,
    inset: SERP_SK_INSET,
    rects,
    metrics,
    colour: serp_skin_colour,
    relief: serp_skin_relief,
    rough: serp_skin_rough,
  }
}

///|
// the body's coat at a point: how far round it is from the belly (0) to the
// back (1), and whether it is on the head
fn serp_back(a : Float) -> Float {
  0.5F - 0.5F * s_cos(6.2831853F * a)
}

///|
// the scales round the back and flanks, staggered row on row, and how domed
// the one at a point is (1 its middle, 0 past its edge)
fn serp_scale(a : Float, b : Float) -> Float {
  skin_scales(a, b, 16, 130, reach=0.62F).0
}

///|
// the belly's scutes: a transverse plate every so far along, its hind edge a
// line. Returns how close to an edge the point is (0 at the edge)
fn serp_scute(b : Float) -> Float {
  let at = s_abs(skin_frac(b * 150.0F) - 0.5F)
  (0.5F - at) * 2.0F
}

///|
fn serp_body_colour(a : Float, b : Float) -> Int32 {
  let back = serp_back(a)
  let belly = 1.0F - s_sstep(0.06F, 0.2F, back)
  let flank = s_mix_colour(0x5E5A3C, 0x3E422A, s_sstep(0.2F, 0.62F, back))
  let mut colour = s_mix_colour(flank, 0xA6AE94, belly)
  // broken blotches of a darker brown down the back
  let mask = 1.0F - s_sstep(0.13F, 0.25F, s_abs(a - 0.5F))
  let blotch = s_sstep(0.5F, 0.62F, s_value_noise(a * 2.0F, b * 15.0F, 8, 421)) *
    mask
  colour = s_mix_colour(colour, 0x241E12, blotch * 0.85F)
  // the belly's plates: a line at each hind edge
  colour = s_mix_colour(
    colour,
    0x767E68,
    belly * (1.0F - s_sstep(0.0F, 0.14F, serp_scute(b))),
  )
  // the head: darker on top, a pale lip under a dark mouth line on each side
  let head = s_sstep(SERP_HEAD - 0.012F, SERP_HEAD + 0.012F, b)
  colour = s_mix_colour(colour, s_mix_colour(colour, 0x34361F, 0.5F), head)
  let side = s_abs(s_abs(a - 0.5F) - 0.27F)
  let lip = (1.0F - s_sstep(0.008F, 0.02F, side)) *
    (1.0F - s_sstep(0.03F, 0.06F, back)) *
    head
  colour = s_mix_colour(colour, 0x9EA488, lip * 0.6F)
  let mouth = (1.0F - s_sstep(0.002F, 0.007F, s_abs(s_abs(a - 0.5F) - 0.235F))) *
    s_sstep(SERP_HEAD + 0.006F, SERP_HEAD + 0.012F, b) *
    (1.0F - s_sstep(0.986F, 0.991F, b))
  colour = s_mix_colour(colour, 0x120E0A, mouth)
  colour = s_mix_colour(colour, 0x241E12, s_sstep(0.99F, 0.998F, b) * 0.7F)
  // the scales' shade; the belly is smoother than the back
  let (shade, relief) = serp_fur(a, b)
  ignore(relief)
  skin_shade(colour, 1.0F + (shade - 1.0F) * (1.0F - belly) * (1.0F - head))
}

///|
// fine grain over the scales: a multiplier for the albedo and a relief
fn serp_fur(a : Float, b : Float) -> (Float, Float) {
  let grain = s_value_noise(a * 90.0F, b * 400.0F, 8, 431) - 0.5F
  (1.0F + 0.1F * grain, 0.5F + 0.4F * grain)
}

///|
fn serp_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
// the visible cap of the eyeball on a disc: amber with radial streaks, a
// vertical slit of a pupil, a dark rim and one painted catchlight
fn serp_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.38F
  let hv = b - 0.66F
  if hl * hl + hv * hv < 0.0022F {
    0xFFFFFF
  } else if s_abs(a - 0.5F) < 0.045F * (1.0F - s_abs(b - 0.5F) * 1.4F) {
    0x050403
  } else {
    let r = serp_eye_radius(a, b)
    if r < 0.74F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      skin_shade(0xA8761E, 1.0F + 0.16F * s_sin(19.0F * angle + 1.0F))
    } else if r < 0.86F {
      0x2A1C08
    } else {
      0x34361F
    }
  }
}

///|
fn serp_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == SERP_SK_BODY {
    serp_body_colour(a, b)
  } else if region == SERP_SK_EYE {
    serp_eye_colour(a, b)
  } else {
    skin_shade(0x3A1418, 1.0F + 0.1F * (serp_fur(a, b).0 - 1.0F))
  }
}

///|
fn serp_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == SERP_SK_BODY {
    let back = serp_back(a)
    let belly = 1.0F - s_sstep(0.06F, 0.2F, back)
    let dome = serp_scale(a, b)
    let plates = 1.0F - s_sstep(0.0F, 0.14F, serp_scute(b))
    (0.35F + 0.65F * dome) * (1.0F - belly) +
    (0.5F - 0.3F * plates) * belly +
    (serp_fur(a, b).1 - 0.5F) * 0.5F
  } else {
    0.5F
  }
}

///|
fn serp_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == SERP_SK_EYE {
    if serp_eye_radius(a, b) < 0.86F {
      0.06F
    } else {
      0.6F
    }
  } else if region == SERP_SK_BODY {
    let belly = 1.0F - s_sstep(0.06F, 0.2F, serp_back(a))
    0.56F -
    0.1F * belly -
    0.12F * s_sstep(SERP_HEAD - 0.01F, SERP_HEAD + 0.01F, b)
  } else {
    0.3F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("serp_skin_debug")
pub fn serp_skin_debug(kind : Int32) -> JsValue {
  let plan = serp_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
