///|
// The red squirrel's skin, the drawing plan of the sculpting pipeline
// (`SkinPlan`): a rust coat over the back, head and tail, grizzled flanks, a
// cream belly and throat; streaks that run with the fur and meet themselves
// round every part; a pale muzzle over a dark nose and a pale ring round each
// eye; a big dark eye with a painted catchlight; dark cups in rust ears; brown
// legs and paws with dark claws; and the tail's plume, rust that pales toward
// its tip.

const SQU_SKIN_W : Int32 = 1024

///|
const SQU_SKIN_H : Int32 = 512

///|
const SQU_SK_INSET : Float = 3.0F

///|
// the axon: rump, body, neck and head in one surface
const SQU_SK_AXON : Int32 = 0

///|
const SQU_SK_TAIL : Int32 = 1

///|
const SQU_SK_EYE : Int32 = 2

///|
const SQU_SK_RAMP : Int32 = 3

///|
const SQU_SK_EAR : Int32 = 4

///|
const SQU_SK_TUFT : Int32 = 5

///|
const SQU_SK_FORELEG : Int32 = 6

///|
const SQU_SK_HINDLEG : Int32 = 7

///|
const SQU_SK_PAW : Int32 = 8

///|
const SQU_SK_TOE : Int32 = 9

///|
const SQU_SK_REGIONS : Int32 = 10

///|
// the ramp block's rows of flat colour
const SQU_RAMP_MARGIN : Int32 = 0

///|
const SQU_RAMP_LID : Int32 = 1

///|
const SQU_RAMP_NOSE : Int32 = 2

///|
const SQU_RAMP_CLAW : Int32 = 3

///|
const SQU_RAMP_MOUTH : Int32 = 4

///|
// the rust of the back, the lighter flanks, the cream of the belly: a dull
// rust, which under the chapter's moon still reads as fur and not as a lamp
const SQU_RUST : Int32 = 0x8A4A2C

///|
const SQU_FLANK : Int32 = 0xA2623E

///|
const SQU_CREAM : Int32 = 0xE6D8BE

///|
// where on the axon, as a share of the way from the rump to the nose, the face
// begins and the eye sits round from the belly line
const SQU_FACE : Float = 0.58F

///|
const SQU_EYE_AT : Float = 0.289F

///|
const SQU_EYE_ALONG : Float = 0.745F

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn squ_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == SQU_SK_AXON {
    (0, 256, 640, 256)
  } else if region == SQU_SK_TAIL {
    (640, 256, 288, 256)
  } else if region == SQU_SK_EYE {
    (928, 256, 96, 96)
  } else if region == SQU_SK_RAMP {
    (912, 160, 112, 72)
  } else if region == SQU_SK_EAR {
    (0, 128, 96, 128)
  } else if region == SQU_SK_TUFT {
    (96, 128, 64, 128)
  } else if region == SQU_SK_FORELEG {
    (160, 128, 96, 128)
  } else if region == SQU_SK_HINDLEG {
    (256, 128, 96, 128)
  } else if region == SQU_SK_PAW {
    (352, 128, 96, 128)
  } else {
    (448, 128, 64, 128)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts.
// The axon's a rounds it and its b runs along it; on a tube and a spike a runs
// along it and b rounds it
fn squ_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == SQU_SK_AXON {
    (0.7F, 0.8F, 0.0025F)
  } else if region == SQU_SK_TAIL {
    (0.78F, 0.6F, 0.006F)
  } else if region == SQU_SK_EAR {
    (0.11F, 0.17F, 0.003F)
  } else if region == SQU_SK_TUFT {
    (0.055F, 0.014F, 0.001F)
  } else if region == SQU_SK_FORELEG {
    (0.24F, 0.17F, 0.003F)
  } else if region == SQU_SK_HINDLEG {
    (0.3F, 0.3F, 0.003F)
  } else if region == SQU_SK_PAW {
    (0.11F, 0.13F, 0.002F)
  } else if region == SQU_SK_TOE {
    (0.035F, 0.04F, 0.001F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
fn squ_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<SQU_SK_REGIONS {
    rects.push(squ_skin_rect(region))
    metrics.push(squ_skin_metric(region))
  }
  SkinPlan::{
    width: SQU_SKIN_W,
    height: SQU_SKIN_H,
    inset: SQU_SK_INSET,
    rects,
    metrics,
    colour: squ_skin_colour,
    relief: squ_skin_relief,
    rough: squ_skin_rough,
  }
}

///|
// the row of the ramp a rectangle-local height falls in
fn squ_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn squ_ramp_colour(row : Int32) -> Int32 {
  if row == SQU_RAMP_MARGIN {
    0x2A160C
  } else if row == SQU_RAMP_LID {
    SQU_RUST
  } else if row == SQU_RAMP_NOSE {
    0x1E1210
  } else if row == SQU_RAMP_CLAW {
    0x2A2420
  } else if row == SQU_RAMP_MOUTH {
    0x2A120E
  } else {
    0x808080
  }
}

///|
// fur: fine streaks across the coat, `across` whole periods of them, over
// broader waves half as many, drawn out `along` times: a streak is many times
// longer than it is wide. Returns the albedo
// multiplier and the relief. `across` is whole, so where it is the axis a part
// wraps round, the coat meets itself
fn squ_fur(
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
  (1.0F + 0.16F * fine + 0.1F * broad, 0.5F + 0.5F * fine + 0.3F * broad)
}

///|
// how far a point of the axon's coat is from the belly line, as a share of the
// half way round to the back line: 0 on the belly, 0.5 on the back. `a` rounds
// the axon from the belly
fn squ_side(a : Float) -> Float {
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
fn squ_axon_colour(a : Float, b : Float) -> Int32 {
  let back = 0.5F - 0.5F * s_cos(6.2831853F * a)
  let (shade, _) = squ_fur(a, b, 44, 3.5F, 201)
  let coat = s_mix_colour(SQU_FLANK, SQU_RUST, s_sstep(0.35F, 0.75F, back))
  let mut colour = s_mix_colour(
    coat,
    SQU_CREAM,
    1.0F - s_sstep(0.08F, 0.3F, back),
  )
  // the face: tawnier than the body, with a pale ring round each eye that the
  // lids sit inside; a pale muzzle toward a dark nose, a mouth line under it
  let side = squ_side(a)
  let face = s_sstep(SQU_FACE - 0.05F, SQU_FACE + 0.05F, b)
  colour = s_mix_colour(colour, s_mix_colour(colour, 0xA65A30, 0.5F), face)
  let muzzle = s_sstep(0.76F, 0.88F, b) * (1.0F - s_sstep(0.3F, 0.45F, side))
  let eye = ((side - SQU_EYE_AT) / 0.085F * ((side - SQU_EYE_AT) / 0.085F) +
  (b - SQU_EYE_ALONG) / 0.058F * ((b - SQU_EYE_ALONG) / 0.058F)).sqrt()
  let ring = (1.0F - s_sstep(0.85F, 1.3F, eye)) *
    (1.0F - s_sstep(0.3F, 0.6F, muzzle))
  colour = s_mix_colour(colour, 0xD9BC90, ring * 0.7F)
  colour = s_mix_colour(colour, 0xC98A5A, muzzle * 0.75F)
  // the thigh's fold: where the haunch's swell turns back into the flank, a
  // soft crease that runs down and back in front of the knee, so the thigh
  // reads over the belly it is part of
  let fold = 0.3F - 0.5F * (0.25F - side)
  let crease = skin_fall(b - fold, 0.014F) *
    s_sstep(0.06F, 0.1F, side) *
    (1.0F - s_sstep(0.24F, 0.3F, side))
  colour = skin_shade(colour, 1.0F - 0.14F * crease)
  let mouth = (1.0F - s_sstep(0.003F, 0.01F, side)) *
    s_sstep(0.898F, 0.91F, b) *
    (1.0F - s_sstep(0.918F, 0.928F, b))
  colour = s_mix_colour(colour, 0x2A120E, mouth)
  let nose = s_sstep(0.925F, 0.962F, b)
  // the streaks run out under the nose, which is smooth
  skin_shade(
    s_mix_colour(colour, 0x1E1210, nose),
    1.0F + (shade - 1.0F) * (1.0F - nose),
  )
}

///|
fn squ_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == SQU_SK_AXON {
    squ_axon_colour(a, b)
  } else if region == SQU_SK_TAIL {
    // a runs up the tail: rust that pales toward its tip, the hairs in long
    // streaks
    let (shade, _) = squ_fur(b, a, 36, 0.8F, 207)
    let pale = s_sstep(0.7F, 0.98F, a) * 0.4F
    let coat = s_mix_colour(SQU_RUST, 0xE0C9A8, pale)
    skin_shade(s_mix_colour(SQU_FLANK, coat, 0.35F + 0.65F * a), shade)
  } else if region == SQU_SK_EYE {
    squ_eye_colour(a, b)
  } else if region == SQU_SK_EAR {
    // b rounds the leaf of the ear from its front edge: its cup faces a quarter
    // round, its back edge is at half, its back faces three quarters round (the
    // cup's darkness was first painted a quarter round the wrong way, on the
    // back of the ear). The cup is dark with a pale fringe toward the ear's tip
    let face = s_abs(4.0F * b - 1.0F)
    let cup = 1.0F - s_sstep(0.55F, 1.0F, face)
    let (shade, _) = squ_fur(b, a, 8, 0.5F, 209)
    let leaf = s_mix_colour(
      s_mix_colour(SQU_RUST, 0x4A2A1E, cup * s_sstep(0.05F, 0.3F, a)),
      0xE2CDAE,
      s_sstep(0.7F, 0.95F, a),
    )
    s_mix_colour(
      skin_shade(leaf, shade),
      0x2E1A12,
      cup * s_sstep(0.55F, 0.95F, a) * 0.6F,
    )
  } else if region == SQU_SK_TUFT {
    let (shade, _) = squ_fur(b, a, 2, 0.3F, 211)
    skin_shade(s_mix_colour(SQU_RUST, 0xE2CDAE, s_sstep(0.45F, 1.0F, a)), shade)
  } else if region == SQU_SK_FORELEG || region == SQU_SK_HINDLEG {
    let (shade, _) = squ_fur(b, a, 12, 2.5F, 213)
    // the legs wear the body's rust, darker only toward the paws: a leg of its
    // own colour read as a sleeve set on the body
    skin_shade(s_mix_colour(0x94562F, 0x5E3C26, s_sstep(0.6F, 1.0F, a)), shade)
  } else if region == SQU_SK_PAW {
    let (shade, _) = squ_fur(b, a, 8, 1.0F, 215)
    skin_shade(s_mix_colour(0x6E3A1C, 0x241E1A, s_sstep(0.78F, 0.9F, a)), shade)
  } else if region == SQU_SK_TOE {
    let (shade, _) = squ_fur(b, a, 3, 0.6F, 217)
    skin_shade(s_mix_colour(0x6E3A1C, 0x241E1A, s_sstep(0.62F, 0.8F, a)), shade)
  } else if region == SQU_SK_RAMP {
    squ_ramp_colour(squ_ramp_row(b))
  } else {
    0x808080
  }
}

///|
// the visible hemisphere of the eyeball projected onto a disc: a large pupil,
// a dark iris with radial streaks, a rim, and one painted catchlight
fn squ_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn squ_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.405F
  let hv = b - 0.63F
  if hl * hl + hv * hv < 0.0032F {
    0xFFFFFF
  } else {
    let r = squ_eye_radius(a, b)
    if r < 0.5F {
      0x060403
    } else if r < 0.7F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      skin_shade(0x3A220E, 1.0F + 0.12F * s_sin(27.0F * angle + 2.0F))
    } else if r < 0.78F {
      0x140C06
    } else {
      SQU_RUST
    }
  }
}

///|
fn squ_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == SQU_SK_AXON {
    squ_fur(a, b, 44, 3.5F, 201).1 * (1.0F - s_sstep(0.9F, 0.95F, b))
  } else if region == SQU_SK_TAIL {
    squ_fur(b, a, 36, 0.8F, 207).1
  } else if region == SQU_SK_EAR {
    squ_fur(b, a, 8, 0.5F, 209).1
  } else if region == SQU_SK_TUFT {
    0.5F + 0.4F * skin_fall(b - 0.5F, 0.16F)
  } else if region == SQU_SK_FORELEG || region == SQU_SK_HINDLEG {
    squ_fur(b, a, 12, 2.5F, 213).1
  } else if region == SQU_SK_PAW {
    0.5F +
    0.25F * s_sin(25.132F * b) * (1.0F - s_sstep(0.6F, 0.85F, a)) +
    0.2F * (squ_fur(b, a, 8, 1.0F, 215).1 - 0.5F)
  } else if region == SQU_SK_TOE {
    0.5F + 0.3F * skin_fall(b - 0.25F, 0.3F) * (1.0F - s_sstep(0.6F, 0.85F, a))
  } else {
    0.5F
  }
}

///|
fn squ_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == SQU_SK_EYE {
    if squ_eye_radius(a, b) < 0.7F {
      0.08F
    } else {
      0.8F
    }
  } else if region == SQU_SK_AXON {
    0.9F - 0.58F * s_sstep(0.925F, 0.962F, b)
  } else if region == SQU_SK_PAW {
    if s_sstep(0.78F, 0.9F, a) > 0.5F {
      0.3F
    } else {
      0.75F
    }
  } else if region == SQU_SK_TOE {
    if s_sstep(0.62F, 0.8F, a) > 0.5F {
      0.3F
    } else {
      0.75F
    }
  } else if region == SQU_SK_RAMP {
    let row = squ_ramp_row(b)
    if row == SQU_RAMP_NOSE || row == SQU_RAMP_CLAW {
      0.3F
    } else {
      0.85F
    }
  } else {
    0.9F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("squ_skin_debug")
pub fn squ_skin_debug(kind : Int32) -> JsValue {
  let plan = squ_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
