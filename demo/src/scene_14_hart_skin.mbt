///|
// The hart's skin, the drawing plan of the sculpting pipeline (`SkinPlan`):
// a red deer's summer coat, a red-brown bay over the back that pales down the
// flanks to a cream belly, a pale patch on the rump and a dark stripe down the
// spine; a grey-brown face toward a dark muzzle and a black-brown nose; a pale
// ring of hairs round each eye, and a big dark eye with a painted catchlight;
// legs that wear the body's bay, darker toward black hooves; a tail bay above
// and cream below; leaf ears tawny behind and dark in the cup; and antlers of
// pale bone, dark and rough at their burrs.

const HRT_SKIN_W : Int32 = 1024

///|
const HRT_SKIN_H : Int32 = 512

///|
const HRT_SK_INSET : Float = 3.0F

///|
// the axon: rump, body, neck and head in one surface
const HRT_SK_AXON : Int32 = 0

///|
const HRT_SK_LEG : Int32 = 1

///|
const HRT_SK_HOOF : Int32 = 2

///|
const HRT_SK_TAIL : Int32 = 3

///|
const HRT_SK_EAR : Int32 = 4

///|
const HRT_SK_EYE : Int32 = 5

///|
const HRT_SK_RAMP : Int32 = 6

///|
const HRT_SK_ANTLER : Int32 = 7

///|
const HRT_SK_REGIONS : Int32 = 8

///|
// the ramp block's rows of flat colour
const HRT_RAMP_MARGIN : Int32 = 0

///|
const HRT_RAMP_LID : Int32 = 1

///|
const HRT_RAMP_NOSE : Int32 = 2

///|
const HRT_RAMP_HOOF : Int32 = 3

///|
// the bay of the back, the lighter flanks, the cream of the belly: a dull
// red-brown, which under the chapter's moon still reads as fur and not as a
// lamp
const HRT_BAY : Int32 = 0x6B4024

///|
const HRT_FLANK : Int32 = 0x845432

///|
const HRT_BELLY : Int32 = 0xD2BB94

///|
// where on the axon, as a share of the way from the rump to the nose, the face
// begins and the eye sits round from the belly line
const HRT_FACE : Float = 0.6

///|
const HRT_EYE_AT : Float = 0.275

///|
const HRT_EYE_ALONG : Float = 0.712

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn hrt_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == HRT_SK_AXON {
    (0, 256, 576, 256)
  } else if region == HRT_SK_LEG {
    (576, 256, 128, 128)
  } else if region == HRT_SK_HOOF {
    (704, 256, 64, 64)
  } else if region == HRT_SK_TAIL {
    (768, 256, 64, 128)
  } else if region == HRT_SK_EAR {
    (832, 256, 96, 128)
  } else if region == HRT_SK_EYE {
    (928, 256, 96, 96)
  } else if region == HRT_SK_RAMP {
    (928, 160, 96, 80)
  } else {
    (832, 128, 96, 128)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts.
// The axon's a rounds it and its b runs along it; on a tube and a spike a runs
// along it and b rounds it
fn hrt_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == HRT_SK_AXON {
    (1.3F, 2.0F, 0.002F)
  } else if region == HRT_SK_LEG {
    (0.32F, 1.0F, 0.002F)
  } else if region == HRT_SK_HOOF {
    (0.09F, 0.1F, 0.001F)
  } else if region == HRT_SK_TAIL {
    (0.22F, 0.22F, 0.003F)
  } else if region == HRT_SK_EAR {
    (0.17F, 0.24F, 0.002F)
  } else if region == HRT_SK_ANTLER {
    (0.2F, 0.6F, 0.002F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
fn hrt_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<HRT_SK_REGIONS {
    rects.push(hrt_skin_rect(region))
    metrics.push(hrt_skin_metric(region))
  }
  SkinPlan::{
    width: HRT_SKIN_W,
    height: HRT_SKIN_H,
    inset: HRT_SK_INSET,
    rects,
    metrics,
    colour: hrt_skin_colour,
    relief: hrt_skin_relief,
    rough: hrt_skin_rough,
  }
}

///|
// the row of the ramp a rectangle-local height falls in
fn hrt_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn hrt_ramp_colour(row : Int32) -> Int32 {
  if row == HRT_RAMP_MARGIN {
    0x1C120C
  } else if row == HRT_RAMP_LID {
    HRT_BAY
  } else if row == HRT_RAMP_NOSE {
    0x1A1210
  } else if row == HRT_RAMP_HOOF {
    0x2C2622
  } else {
    0x808080
  }
}

///|
// fur: fine streaks across the coat, `across` whole periods of them, over
// broader waves half as many, drawn out `along` times: a streak is many times
// longer than it is wide. Returns the albedo multiplier and the relief
fn hrt_fur(
  a : Float,
  b : Float,
  across : Int32,
  along : Float,
  seed : Int32,
) -> (Float, Float) {
  let fine = s_value_noise(a * Float::from_int(across), b * along, 8, seed) -
    0.5F
  let broad = s_value_noise(
      a * Float::from_int(across / 2),
      b * along * 0.5F,
      8,
      seed + 1,
    ) -
    0.5F
  (1.0F + 0.14F * fine + 0.1F * broad, 0.5F + 0.5F * fine + 0.3F * broad)
}

///|
// how far a point of the axon's coat is from the belly line, as a share of the
// half way round to the back line: 0 on the belly, 0.5 on the back. `a` rounds
// the axon from the belly
fn hrt_side(a : Float) -> Float {
  if a < 0.5F {
    a
  } else {
    1.0F - a
  }
}

///|
// the coat of the axon: `a` rounds it from the belly (0) through the right
// flank (1/4) and the back (1/2) to the left, and `b` runs from the rump (0)
// to the nose (1)
fn hrt_axon_colour(a : Float, b : Float) -> Int32 {
  let back = 0.5F - 0.5F * s_cos(6.2831853F * a)
  let (shade, _) = hrt_fur(a, b, 48, 4.0F, 301)
  let coat = s_mix_colour(HRT_FLANK, HRT_BAY, s_sstep(0.35F, 0.78F, back))
  let mut colour = s_mix_colour(
    coat,
    HRT_BELLY,
    1.0F - s_sstep(0.06F, 0.28F, back),
  )
  // the stripe down the spine, a darker bay in a narrow band over the back line
  colour = s_mix_colour(
    colour,
    0x5A3418,
    1.0F - s_sstep(0.0F, 0.06F, 1.0F - back),
  )
  // the pale patch of the rump, which the tail divides
  let rump = 1.0F - s_sstep(0.05F, 0.15F, b)
  colour = s_mix_colour(colour, 0xD8C7A0, rump * 0.75F)
  // the face: grey-brown, with a pale ring of hairs round each eye; a darker
  // muzzle toward a black-brown nose, a mouth line under it
  let side = hrt_side(a)
  let face = s_sstep(HRT_FACE - 0.05F, HRT_FACE + 0.05F, b)
  colour = s_mix_colour(colour, s_mix_colour(colour, 0x7A5A3E, 0.55F), face)
  let muzzle = s_sstep(0.85F, 0.94F, b) * (1.0F - s_sstep(0.3F, 0.45F, side))
  let eye = ((side - HRT_EYE_AT) / 0.075F * ((side - HRT_EYE_AT) / 0.075F) +
  (b - HRT_EYE_ALONG) / 0.04F * ((b - HRT_EYE_ALONG) / 0.04F)).sqrt()
  let ring = (1.0F - s_sstep(0.85F, 1.3F, eye)) *
    (1.0F - s_sstep(0.3F, 0.6F, muzzle))
  colour = s_mix_colour(colour, 0xC9B48E, ring * 0.6F)
  colour = s_mix_colour(colour, 0x4C3C32, muzzle * 0.8F)
  let mouth = (1.0F - s_sstep(0.003F, 0.012F, side)) *
    s_sstep(0.895F, 0.905F, b) *
    (1.0F - s_sstep(0.925F, 0.935F, b))
  colour = s_mix_colour(colour, 0x1C120C, mouth)
  let nose = s_sstep(0.955F, 0.985F, b)
  // the streaks run out under the nose, which is smooth
  skin_shade(
    s_mix_colour(colour, 0x1A1210, nose),
    1.0F + (shade - 1.0F) * (1.0F - nose),
  )
}

///|
// the visible hemisphere of the eyeball projected onto a disc: a large pupil,
// a dark brown iris with radial streaks, a rim, and one painted catchlight
fn hrt_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn hrt_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.405F
  let hv = b - 0.63F
  if hl * hl + hv * hv < 0.0032F {
    0xFFFFFF
  } else {
    let r = hrt_eye_radius(a, b)
    if r < 0.52F {
      0x050403
    } else if r < 0.7F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      skin_shade(0x3A2410, 1.0F + 0.12F * s_sin(27.0F * angle + 2.0F))
    } else if r < 0.78F {
      0x140C06
    } else {
      HRT_BAY
    }
  }
}

///|
// the antler: pale bone that darkens toward the burr, with ridges that run
// along it and a pearl at every ring near the burr. `a` runs along it
fn hrt_antler_colour(a : Float, b : Float) -> Int32 {
  let ridge = s_value_noise(b * 9.0F, a * 40.0F, 8, 331) - 0.5F
  let pearl = s_value_noise(b * 14.0F, a * 90.0F, 8, 333) - 0.5F
  let bone = s_mix_colour(0xC4B99E, 0xA89C82, 0.5F + ridge)
  let burr = 1.0F - s_sstep(0.05F, 0.3F, a)
  skin_shade(
    s_mix_colour(bone, 0x6E5A42, burr * 0.8F),
    1.0F + 0.1F * pearl * (1.0F - s_sstep(0.2F, 0.5F, a)),
  )
}

///|
fn hrt_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == HRT_SK_AXON {
    hrt_axon_colour(a, b)
  } else if region == HRT_SK_LEG {
    // a runs down the leg: the body's bay, a little darker, and dark toward the
    // hoof. A leg of its own colour read as a sleeve set on the body
    let (shade, _) = hrt_fur(b, a, 16, 4.0F, 313)
    skin_shade(
      s_mix_colour(0x74482A, 0x40301F, s_sstep(0.72F, 0.98F, a)),
      shade,
    )
  } else if region == HRT_SK_HOOF {
    // b rounds the hoof: a band of lighter horn where the hair ends
    let band = s_sstep(0.0F, 0.08F, a) * (1.0F - s_sstep(0.14F, 0.26F, a))
    s_mix_colour(0x2A2521, 0x6A5C4C, band)
  } else if region == HRT_SK_TAIL {
    // b rounds the tail from its underside: cream under, bay over
    let (shade, _) = hrt_fur(b, a, 8, 1.2F, 315)
    skin_shade(s_mix_colour(HRT_BELLY, HRT_BAY, s_sstep(0.3F, 0.5F, b)), shade)
  } else if region == HRT_SK_EYE {
    hrt_eye_colour(a, b)
  } else if region == HRT_SK_EAR {
    // b rounds the leaf of the ear from its front edge: its cup faces a quarter
    // round, its back edge is at half, its back faces three quarters round
    let face = s_abs(4.0F * b - 1.0F)
    let cup = 1.0F - s_sstep(0.55F, 1.0F, face)
    let (shade, _) = hrt_fur(b, a, 8, 0.6F, 317)
    let leaf = s_mix_colour(
      s_mix_colour(0x9C7044, 0x3E3028, cup * s_sstep(0.05F, 0.3F, a)),
      0x5A4430,
      s_sstep(0.8F, 0.98F, a),
    )
    s_mix_colour(
      skin_shade(leaf, shade),
      0x2A2018,
      cup * s_sstep(0.5F, 0.95F, a) * 0.5F,
    )
  } else if region == HRT_SK_ANTLER {
    hrt_antler_colour(a, b)
  } else if region == HRT_SK_RAMP {
    hrt_ramp_colour(hrt_ramp_row(b))
  } else {
    0x808080
  }
}

///|
fn hrt_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == HRT_SK_AXON {
    hrt_fur(a, b, 48, 4.0F, 301).1 * (1.0F - s_sstep(0.93F, 0.955F, b))
  } else if region == HRT_SK_LEG {
    hrt_fur(b, a, 16, 4.0F, 313).1
  } else if region == HRT_SK_TAIL {
    hrt_fur(b, a, 8, 1.2F, 315).1
  } else if region == HRT_SK_EAR {
    hrt_fur(b, a, 8, 0.6F, 317).1
  } else if region == HRT_SK_ANTLER {
    let ridge = s_value_noise(b * 9.0F, a * 40.0F, 8, 331)
    let pearl = s_value_noise(b * 14.0F, a * 90.0F, 8, 333)
    0.5F +
    (ridge - 0.5F) * 0.8F +
    (pearl - 0.5F) * 0.8F * (1.0F - s_sstep(0.2F, 0.5F, a))
  } else {
    0.5F
  }
}

///|
fn hrt_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == HRT_SK_EYE {
    if hrt_eye_radius(a, b) < 0.7F {
      0.08F
    } else {
      0.8F
    }
  } else if region == HRT_SK_AXON {
    0.9F - 0.5F * s_sstep(0.955F, 0.985F, b)
  } else if region == HRT_SK_HOOF {
    0.45F
  } else if region == HRT_SK_ANTLER {
    0.62F
  } else if region == HRT_SK_RAMP {
    let row = hrt_ramp_row(b)
    if row == HRT_RAMP_NOSE || row == HRT_RAMP_HOOF {
      0.4F
    } else {
      0.85F
    }
  } else {
    0.9F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("hrt_skin_debug")
pub fn hrt_skin_debug(kind : Int32) -> JsValue {
  let plan = hrt_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
