///|
// The dragon's head on the sculpting pipeline, the drawing plan of its skin
// (`SkinPlan`): a crocodile's skull and jaw in the hide of the body it is set
// on, so the seam with the neck does not show. The roof of the skull carries
// great plates with cracks between them, the flanks and the snout the body's
// own teardrop scales, and round the eyes and under them small pebbly ones;
// the lips are a row of swollen labial scales, one between each pair of teeth.
// The throat takes the belly's pale plates from the neck and folds them
// lengthwise under the jaw; the mouth is dark flesh, a tongue, and teeth the
// colour of old ivory; the horns are ringed; the eye is an ember with a slit.
//
// `a` and `b` of the two arches are uniform in world distance: `a` runs from
// one lip's edge over the crown to the other, `b` from the seam with the neck
// to the tip of the snout. Where the lips are on a given `b` the drawing works
// out from how far round the arch is there (`reach`).

const NID_SKIN_W : Int32 = 1024

///|
const NID_SKIN_H : Int32 = 512

///|
const NID_SK_INSET : Float = 3.0F

///|
const NID_SK_SKULL : Int32 = 0

///|
const NID_SK_JAW : Int32 = 1

///|
const NID_SK_HORN : Int32 = 2

///|
const NID_SK_PALATE : Int32 = 3

///|
const NID_SK_FLOOR : Int32 = 4

///|
const NID_SK_TONGUE : Int32 = 5

///|
const NID_SK_TOOTH : Int32 = 6

///|
const NID_SK_EYE : Int32 = 7

///|
const NID_SK_RAMP : Int32 = 8

///|
const NID_SK_REGIONS : Int32 = 9

///|
const NID_RAMP_MARGIN : Int32 = 0

///|
const NID_RAMP_LID : Int32 = 1

///|
const NID_RAMP_MOUTH : Int32 = 2

///|
const NID_RAMP_NOSE : Int32 = 3

///|
// the pale bone of a horn and of a tooth, the flesh of a mouth, a tongue, the
// ember of an eye, the dark of a lid, and the grey of a belly's plates
const NID_HORN : Int32 = 0xB3A78C

///|
const NID_TOOTH : Int32 = 0xE4DAC2

///|
const NID_FLESH : Int32 = 0x7C383C

///|
const NID_TONGUE : Int32 = 0x98505A

///|
const NID_IRIS : Int32 = 0xD98A24

///|
const NID_LID : Int32 = 0x16151C

///|
const NID_BELLY : Int32 = 0x34353C

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn nid_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == NID_SK_SKULL {
    (0, 256, 512, 256)
  } else if region == NID_SK_JAW {
    (512, 256, 320, 256)
  } else if region == NID_SK_HORN {
    (832, 256, 192, 256)
  } else if region == NID_SK_PALATE {
    (0, 128, 192, 128)
  } else if region == NID_SK_FLOOR {
    (192, 128, 160, 128)
  } else if region == NID_SK_TONGUE {
    (352, 128, 128, 128)
  } else if region == NID_SK_TOOTH {
    (480, 128, 96, 128)
  } else if region == NID_SK_EYE {
    (576, 128, 128, 128)
  } else {
    (704, 128, 112, 72)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1
// lifts. The two arches are uniform in world distance on both axes
fn nid_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == NID_SK_SKULL {
    (NID_SKULL_SPAN / (1.0F - 2.0F * NID_LIP_SHARE), NID_HEAD_LENGTH, 0.009F)
  } else if region == NID_SK_JAW {
    (NID_JAW_SPAN / (1.0F - 2.0F * NID_LIP_SHARE), NID_HEAD_LENGTH, 0.009F)
  } else if region == NID_SK_HORN {
    (0.6F, 1.9F, 0.004F)
  } else if region == NID_SK_PALATE {
    (0.8F, NID_HEAD_LENGTH, 0.003F)
  } else if region == NID_SK_FLOOR {
    (0.78F, NID_HEAD_LENGTH, 0.002F)
  } else if region == NID_SK_TONGUE {
    (0.36F, 1.3F, 0.003F)
  } else if region == NID_SK_TOOTH {
    (0.11F, 0.16F, 0.001F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
// the drawing plan of the head. `roof` and `chin` are how far it is round the
// outside of each arch at a hundred and twenty-nine places from the seam to
// the tip, and `rows` is where the neck's own rows of scales stand at the
// seam: the head's hide carries them on across it
fn nid_skin_plan(
  roof : Array[Float],
  chin : Array[Float],
  rows : Float,
) -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<NID_SK_REGIONS {
    rects.push(nid_skin_rect(region))
    metrics.push(nid_skin_metric(region))
  }
  SkinPlan::{
    width: NID_SKIN_W,
    height: NID_SKIN_H,
    inset: NID_SK_INSET,
    rects,
    metrics,
    colour: fn(region : Int32, a : Float, b : Float) {
      nid_skin_colour(region, a, b, roof, chin, rows)
    },
    relief: fn(region : Int32, a : Float, b : Float) {
      nid_skin_relief(region, a, b, roof, chin, rows)
    },
    rough: fn(region : Int32, a : Float, b : Float) {
      nid_skin_rough(region, a, b, roof, chin, rows)
    },
  }
}

///|
// the world place of a texel of one of the arches: `across` from the crown to
// the side the lip's edge is on, and `x` along from the seam. `reach` is how
// far round the outside is there, so the lips stand at plus and minus half of
// it; `span` is the world the rectangle's width covers between them
fn nid_arch_place(
  a : Float,
  b : Float,
  reach : Array[Float],
  span : Float,
) -> (Float, Float, Float) {
  let last = reach.length() - 1
  let at = s_clamp01(b) * Float::from_int(last)
  let i = if at >= Float::from_int(last) { last - 1 } else { at.to_int() }
  let half = 0.5F *
    (reach[i] + (reach[i + 1] - reach[i]) * (at - Float::from_int(i)))
  let across = (a - 0.5F) * span / (1.0F - 2.0F * NID_LIP_SHARE)
  (across, s_clamp01(b) * NID_HEAD_LENGTH, half)
}

///|
// a scale of the hide, the way the body's map draws it, in world units: a
// teardrop that points on along the animal, its free end lifted over the row
// behind it. `across` is the way round from the crown of the ring and `x` the
// way along from the seam, in the lattice the neck's map lays over them (a
// scale is a forty-eighth of the way round the neck and a row a sixteenth of a
// unit long), `rows` where the neck's rows stand at the seam. Returns the
// scale's height and the tint that tells it from its neighbours
fn nid_hide_scale(across : Float, x : Float, rows : Float) -> (Float, Float) {
  let wide = across * 48.75F + 39.4F
  let along = x * 16.0F + rows
  let row = along.floor()
  let shift = if row % 2.0F == 1.0F { 0.5F } else { 0.0F }
  let dome = fn(r : Float, other : Bool) -> Float {
    let b = along - r - 0.5F
    if b < -0.56F {
      return 0.0F
    }
    let stagger = if other { 1.0F - shift } else { shift }
    let raw = wide + stagger
    let a = raw - raw.floor() - 0.5F
    let breadth = 0.25F + 0.42F * (b + 0.5F)
    let d = a / breadth * (a / breadth) + (b + 0.1F) * (b + 0.1F) * 3.6F
    let rise = 1.0F - d
    if rise > 0.0F {
      rise * (0.82F + 0.36F * (b + 0.5F))
    } else {
      0.0F
    }
  }
  let height = city_max(
    dome(row, false),
    city_max(dome(row - 1.0F, true), dome(row + 1.0F, true)),
  )
  (height, o_hash(wide.floor().to_int(), row.to_int(), 5))
}

///|
// the hide's colour for a scale of height `height` and tint `tint`: black with
// a blue sheen, as dark as the body's own map, the top of a scale half as
// bright again as the seam round it, so the scales read under a light too dim
// for their relief
fn nid_hide_colour(height : Float, tint : Float, grain : Float) -> Int32 {
  let r = 0.135F + height * 0.1F + grain * 0.02F + tint * 0.012F
  let g = 0.132F + height * 0.095F + grain * 0.02F + tint * 0.006F
  let bl = 0.19F + height * 0.11F + grain * 0.02F + tint * 0.03F
  (o_byte(r) << 16) | (o_byte(g) << 8) | o_byte(bl)
}

///|
// the great plates of the roof: a jittered grid of them, each bevelled at its
// edge and domed, with dark cracks between. Returns the plate's relief and
// the hash that tells one from another
fn nid_roof_plate(across : Float, x : Float) -> (Float, Float) {
  let wob = 0.012F * (s_value_noise(x * 6.0F, across * 6.0F, 8, 51) - 0.5F)
  let column = (across / 0.165F + 2.5F).floor().to_int()
  let row = (x / 0.165F).floor().to_int()
  let ca = skin_frac(across / 0.165F + 2.5F) - 0.5F
  let cb = skin_frac(x / 0.165F) - 0.5F
  let da = (0.5F - s_abs(ca)) * 0.165F + wob
  let db = (0.5F - s_abs(cb)) * 0.165F - wob
  let edge = s_sstep(0.0F, 0.016F, city_min(da, db))
  let dome = 1.0F - 2.2F * (ca * ca + cb * cb)
  (edge * city_max(dome, 0.2F), o_hash(column, row, 71))
}

///|
// the pebbly scales round the eyes and on the snout: the hide's scale at
// three fifths of its size, so they read small against the flanks
fn nid_pebble(across : Float, x : Float) -> (Float, Float) {
  nid_hide_scale(across * 1.7F, x * 1.7F, 0.0F)
}

///|
// a lip's labial scales: a swollen scale between each pair of teeth, grooved
// where a tooth stands. Returns how far from the grooves the place is
fn nid_labial(x : Float, teeth : Array[Float]) -> Float {
  let mut groove = 1.0F
  for tooth in teeth {
    groove = city_min(groove, s_sstep(0.006F, 0.02F, s_abs(x - tooth)))
  }
  groove
}

///|
// the belly's plates as the neck's map draws them, for the throat at the seam
fn nid_belly_plate(x : Float, rows : Float) -> Float {
  let rest = skin_frac(x * 16.0F + rows)
  0.45F + 0.35F * o_pow(s_sin(rest * 3.1415927F), 0.7F)
}

///|
// where the throat is pale: the belly's band as it comes over the seam (forty
// degrees either side of its line), widening a little under the jaw and gone
// before the chin
fn nid_gular(across : Float, x : Float) -> Float {
  let limit = 0.27F + 0.05F * s_sstep(0.0F, 0.35F, x)
  (1.0F - s_sstep(0.12F, 0.7F, x)) *
  (1.0F - s_sstep(limit - 0.02F, limit + 0.01F, s_abs(across)))
}

///|
// the folds that run lengthwise under the jaw
fn nid_fold(across : Float, x : Float) -> Float {
  (1.0F - s_abs(s_sin(across * 47.1239F))) *
  s_sstep(0.06F, 0.22F, x) *
  (1.0F - s_sstep(0.45F, 0.75F, x))
}

///|
fn nid_mix(a : Float, b : Float, t : Float) -> Float {
  a + (b - a) * t
}

///|
fn nid_skin_colour(
  region : Int32,
  a : Float,
  b : Float,
  roof : Array[Float],
  chin : Array[Float],
  rows : Float,
) -> Int32 {
  if region == NID_SK_SKULL || region == NID_SK_JAW {
    let upper = region == NID_SK_SKULL
    let (across, x, half) = nid_arch_place(
      a,
      b,
      if upper {
        roof
      } else {
        chin
      },
      if upper {
        NID_SKULL_SPAN
      } else {
        NID_JAW_SPAN
      },
    )
    let lip = half - s_abs(across)
    let grain = s_value_noise(across * 9.0F, x * 9.0F, 8, 13) - 0.5F
    let (height, tint) = nid_hide_scale(across, x, rows)
    let mut colour = nid_hide_colour(height, tint, grain)
    if upper {
      let shields = nid_shields(across, x)
      let (plate, plate_tint) = nid_roof_plate(across, x)
      colour = s_mix_colour(
        colour,
        nid_hide_colour(0.35F + plate * 0.55F, plate_tint, grain),
        shields,
      )
      let round = s_abs(across)
      let dx = x - NID_EYE_X
      let ds = round - NID_EYE_ROUND
      let r = (dx * dx + ds * ds).sqrt()
      let socket = 1.0F - s_sstep(0.07F, 0.1F, r)
      let rim = s_sstep(0.085F, 0.11F, r) * (1.0F - s_sstep(0.13F, 0.17F, r))
      let (pebble, pebble_tint) = nid_pebble(across, x)
      colour = s_mix_colour(
        colour,
        nid_hide_colour(pebble * 0.8F, pebble_tint, grain),
        city_max(rim, s_sstep(0.52F, 0.6F, x) * (1.0F - shields)),
      )
      colour = s_mix_colour(colour, 0x0C0B10, socket)
      // the nostril and the ear are holes
      let nose = 1.0F -
        s_sstep(
          0.012F,
          0.024F,
          ((x - 1.675F) * (x - 1.675F) + (round - 0.085F) * (round - 0.085F)).sqrt(),
        )
      colour = s_mix_colour(colour, 0x050406, nose)
      let ear = (1.0F - s_sstep(0.008F, 0.016F, s_abs(x - 0.13F))) *
        s_sstep(0.4F, 0.42F, round) *
        (1.0F - s_sstep(0.44F, 0.455F, round))
      colour = s_mix_colour(colour, 0x07060A, ear)
    } else {
      let gular = nid_gular(across, x)
      let fold = nid_fold(across, x)
      let plate = nid_belly_plate(x, rows)
      let pale = s_mix_colour(
        NID_BELLY,
        0x2C2C33,
        (1.0F - plate) * 0.7F + fold * 0.5F,
      )
      colour = s_mix_colour(colour, pale, gular)
    }
    // the lips: a swollen scale between the teeth, dark at the mouth's line
    let labial = 1.0F - s_sstep(0.028F, 0.06F, lip)
    let teeth = if upper { nid_upper_teeth_x } else { nid_lower_teeth_x }
    colour = s_mix_colour(
      colour,
      nid_hide_colour(0.55F * nid_labial(x, teeth), 0.03, grain),
      labial * 0.85F,
    )
    colour = s_mix_colour(
      colour,
      0x08070B,
      (1.0F - s_sstep(0.0F, 0.012F, lip)) * 0.8F,
    )
    colour
  } else if region == NID_SK_PALATE || region == NID_SK_FLOOR {
    let ridge = s_sin(b * 150.796F + 2.0F * s_value_noise(a, b, 6, 7)) * 0.06F
    let gum = s_sstep(0.72F, 0.95F, a)
    s_mix_colour(
      skin_shade(
        NID_FLESH,
        1.0F + ridge + 0.2F * (s_value_noise(a, b, 10, 9) - 0.5F),
      ),
      0xA86466,
      gum,
    )
  } else if region == NID_SK_TONGUE {
    let groove = skin_fall(a - 0.5F, 0.07F)
    let grain = s_value_noise(a * 20.0F, b * 40.0F, 24, 77) - 0.5F
    skin_shade(
      NID_TONGUE,
      1.0F + 0.22F * grain - 0.4F * groove + 0.15F * s_sstep(0.85F, 1.0F, b),
    )
  } else if region == NID_SK_TOOTH {
    let ring = s_sin(b * 251.327F) * 0.025F
    s_mix_colour(
      skin_shade(NID_TOOTH, 0.82F + 0.2F * s_sstep(0.0F, 0.3F, a) + ring),
      0xF4ECDA,
      s_sstep(0.7F, 1.0F, a) * 0.6F,
    )
  } else if region == NID_SK_HORN {
    nid_horn_colour(a, b)
  } else if region == NID_SK_EYE {
    nid_eye_colour(a, b)
  } else if region == NID_SK_RAMP {
    nid_ramp_colour(nid_ramp_row(b))
  } else {
    0x808080
  }
}

///|
// how much the great plates of the roof cover a place: from the crest to the
// first third of the snout, between the brows
fn nid_shields(across : Float, x : Float) -> Float {
  s_sstep(0.0F, 0.05F, x) *
  (1.0F - s_sstep(0.56F, 0.7F, x)) *
  (1.0F - s_sstep(0.3F, 0.38F, s_abs(across)))
}

///|
// the row of the ramp a rectangle-local height falls in
fn nid_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn nid_ramp_colour(row : Int32) -> Int32 {
  if row == NID_RAMP_LID {
    NID_LID
  } else if row == NID_RAMP_MARGIN || row == NID_RAMP_NOSE {
    0x08070A
  } else if row == NID_RAMP_MOUTH {
    0x2E1114
  } else {
    0x808080
  }
}

///|
// a horn along `a`: ringed, pale bone darkening to a polished point
fn nid_horn_colour(a : Float, b : Float) -> Int32 {
  let ring = nid_horn_rings(a)
  let streak = s_value_noise(b * 9.0F, a * 3.0F, 12, 61) - 0.5F
  let base = s_mix_colour(0x8F8468, NID_HORN, s_sstep(0.0F, 0.25F, a))
  skin_shade(
    s_mix_colour(base, 0xB9AA88, s_sstep(0.78F, 1.0F, a)),
    0.82F + 0.3F * ring + 0.1F * streak,
  )
}

///|
// where the rings of a horn stand along its rectangle: 1 on a ring's crest
// and 0 in its groove, the rings a little wider apart toward the point. The
// horn's own surface ripples by the same function
fn nid_horn_rings(a : Float) -> Float {
  let pitch = 0.055F + 0.05F * a
  0.5F + 0.5F * s_cos(6.2831853F * a * 1.9F / pitch)
}

///|
// the visible hemisphere of the eyeball projected onto a disc round its axis:
// a slit pupil, an amber iris with radial streaks, a dark rim, and one painted
// catchlight
fn nid_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn nid_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.47F
  let hv = b - 0.6F
  if hl * hl + hv * hv < 0.004F {
    0xFFE9C4
  } else {
    let r = nid_eye_radius(a, b)
    // the slit is widest at the middle of the eye and closes toward its ends
    let slit = s_abs(a - 0.5F) /
      (0.045F * (1.0F - 0.8F * (b - 0.5F) * (b - 0.5F) * 4.0F))
    if r < 0.62F && slit < 1.0F {
      0x060403
    } else if r < 0.62F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      skin_shade(
        NID_IRIS,
        (
          1.0F +
          0.12F * s_sin(37.0F * angle + 3.0F * s_value_noise(a, b, 8, 29))
        ) *
        (0.72F + 0.28F * s_sstep(0.4F, 0.6F, r)),
      )
    } else if r < 0.7F {
      0x2A1608
    } else {
      0x0B0A0E
    }
  }
}

///|
fn nid_skin_relief(
  region : Int32,
  a : Float,
  b : Float,
  roof : Array[Float],
  chin : Array[Float],
  rows : Float,
) -> Float {
  if region == NID_SK_SKULL || region == NID_SK_JAW {
    let upper = region == NID_SK_SKULL
    let (across, x, half) = nid_arch_place(
      a,
      b,
      if upper {
        roof
      } else {
        chin
      },
      if upper {
        NID_SKULL_SPAN
      } else {
        NID_JAW_SPAN
      },
    )
    let lip = half - s_abs(across)
    let (height, _) = nid_hide_scale(across, x, rows)
    let mut relief = 0.5F + 0.5F * (height - 0.5F)
    if upper {
      let shields = nid_shields(across, x)
      let (plate, _) = nid_roof_plate(across, x)
      relief = nid_mix(relief, 0.38F + 0.5F * plate, shields)
      let round = s_abs(across)
      let dx = x - NID_EYE_X
      let ds = round - NID_EYE_ROUND
      let r = (dx * dx + ds * ds).sqrt()
      let socket = 1.0F - s_sstep(0.07F, 0.1F, r)
      let rim = s_sstep(0.085F, 0.11F, r) * (1.0F - s_sstep(0.13F, 0.17F, r))
      let (pebble, _) = nid_pebble(across, x)
      relief = nid_mix(
        relief,
        0.45F + 0.5F * pebble,
        city_max(rim, s_sstep(0.52F, 0.6F, x) * (1.0F - shields)),
      )
      relief = nid_mix(relief, 0.42F, socket)
    } else {
      // the throat: the neck's plates across at the seam, folds along under the jaw
      let gular = nid_gular(across, x)
      let across_plates = 1.0F - s_sstep(0.1F, 0.3F, x)
      let fold = nid_fold(across, x)
      relief = nid_mix(
        relief,
        0.46F + 0.16F * (nid_belly_plate(x, rows) - 0.45F),
        gular * across_plates,
      )
      relief = nid_mix(
        relief,
        0.36F + 0.34F * fold,
        gular * (1.0F - across_plates),
      )
    }
    // the lips
    let labial = 1.0F - s_sstep(0.028F, 0.06F, lip)
    let teeth = if upper { nid_upper_teeth_x } else { nid_lower_teeth_x }
    relief = nid_mix(relief, 0.5F + 0.12F * nid_labial(x, teeth), labial)
    relief - 0.3F * (1.0F - s_sstep(0.0F, 0.012F, lip))
  } else if region == NID_SK_PALATE || region == NID_SK_FLOOR {
    let ridge = s_sin(b * 150.796F + 2.0F * s_value_noise(a, b, 6, 7))
    0.5F +
    0.3F * ridge * (1.0F - s_sstep(0.7F, 0.9F, a)) +
    0.1F * (s_value_noise(a, b, 10, 9) - 0.5F)
  } else if region == NID_SK_TONGUE {
    let groove = skin_fall(a - 0.5F, 0.07F)
    0.5F +
    0.5F * s_sin(a * 3.1415927F) -
    0.3F * groove +
    0.08F * (s_value_noise(a * 20.0F, b * 40.0F, 24, 77) - 0.5F)
  } else if region == NID_SK_TOOTH {
    0.5F + 0.08F * s_sin(b * 251.327F)
  } else if region == NID_SK_HORN {
    0.5F +
    0.4F * nid_horn_rings(a) +
    0.12F * (s_value_noise(b * 9.0F, a * 3.0F, 12, 61) - 0.5F)
  } else {
    0.5F
  }
}

///|

///|
// the roughness of every texel: a top of a scale of the hide is glossier than
// the seam round it, so where a light breaks on the head tells the scales
// where their colour is too dark to
fn nid_skin_rough(
  region : Int32,
  a : Float,
  b : Float,
  roof : Array[Float],
  chin : Array[Float],
  rows : Float,
) -> Float {
  if region == NID_SK_EYE {
    if nid_eye_radius(a, b) < 0.7F {
      0.1F
    } else {
      0.3F
    }
  } else if region == NID_SK_PALATE ||
    region == NID_SK_FLOOR ||
    region == NID_SK_TONGUE {
    // dull: a wet floor seen along the mouth is a mirror of the sky, and the
    // mouth reads as a pale blade
    0.55F
  } else if region == NID_SK_TOOTH {
    0.3F
  } else if region == NID_SK_HORN {
    0.5F - 0.14F * s_sstep(0.75F, 1.0F, a)
  } else if region == NID_SK_RAMP {
    let row = nid_ramp_row(b)
    if row == NID_RAMP_LID {
      0.32F
    } else if row == NID_RAMP_MOUTH {
      0.26F
    } else {
      0.5F
    }
  } else if region == NID_SK_SKULL || region == NID_SK_JAW {
    let upper = region == NID_SK_SKULL
    let (across, x, _) = nid_arch_place(
      a,
      b,
      if upper {
        roof
      } else {
        chin
      },
      if upper {
        NID_SKULL_SPAN
      } else {
        NID_JAW_SPAN
      },
    )
    0.5F - 0.2F * nid_hide_scale(across, x, rows).0
  } else {
    0.8F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("nid_skin_debug")
pub fn nid_skin_debug(kind : Int32) -> JsValue {
  let (roof, chin) = nid_arch_reaches()
  let plan = nid_skin_plan(roof, chin, 0.0F)
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}
