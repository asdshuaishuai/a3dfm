///|
// Níðhöggr's head on the sculpting pipeline (`SkinPlan`; its drawing is
// `scene_14_nidhogg_skin.mbt`): a crocodile's skull on the body of a lindworm.
// It stands on the neck's last ring, and that ring is its seam: the upper jaw
// takes the ring above the lips and the lower jaw the ring under them, and
// from there forward each is an arch with thick walls (`skin_arch`), the mouth
// between them. What makes it a skull are strokes on those arches — the brow
// over each eye, the cheekbone, the ridges of the nose, the socket, the
// nostrils, the roots of the teeth — so it is one surface and not parts set
// side by side. The upper jaw, its teeth, the horns and the lids follow the
// bone of the skull whole; the lower jaw, its teeth and the tongue follow the
// bone of the jaw, and the throat between gives from the one bone to the
// other, as skin does.
//
// Everything is placed in the head's own frame: `x` along it from the seam,
// `h` out of the lip plane (up for the upper jaw, down for the lower), `z` to
// the side of the ring.

///|
// from the seam with the neck to the tip of the snout
const NID_HEAD_LENGTH : Float = 1.86

///|
// seven points to a tenth of the way round an arch
const NID_ARCH_SIDES : Int32 = 70

///|
// where the lip plane cuts the neck's end ring, under the ring's centre: the
// corners of the mouth at the seam
const NID_SEAM_LIP : Float = -0.12

///|
const NID_LIP_EDGE : Float = 0.012

///|
// the mouth's line rises a little toward the tip of the snout, and opens from
// nothing at the seam to a slit
const NID_LIP_RISE : Float = 0.05

///|
const NID_LIP_GAP : Float = 0.004

///|
// how far along the seam the head turns from the neck's way to its own
const NID_TURN_REACH : Float = 0.3

///|
// the world the two arches' rectangles cover across, and the share of that
// each lip's rounded edge takes
const NID_SKULL_SPAN : Float = 3.1

///|
// the belly's band of the dragon's hide: its half-width in turns of the ring
// (forty degrees either side of its line), the band in the middle of the map
const NID_HIDE_BAND : Float = 0.2F

// how far before the seam the hide's scales lie down: the neck's last ring is
// the bare section, the one the head's first ring closes onto

///|
const NID_HIDE_LIE : Float = 0.3F

///|
const NID_JAW_SPAN : Float = 1.7

///|
const NID_LIP_SHARE : Float = 0.03

///|
// the eye: where it stands along the skull, how far its centre lies over the
// lip plane and out to the side, how far it lies under the surface, how big
// it is, and the way it looks
const NID_EYE_X : Float = 0.36

///|
const NID_EYE_OUT : Float = 0.35

///|
// how far round the arch of the skull its crown is from over the eye
const NID_EYE_ROUND : Float = 0.4

///|
const NID_EYE_SINK : Float = 0.05

///|
const NID_EYE_RADIUS : Float = 0.085

///|
// where the jaw turns, in the head's frame: behind the corner of the mouth,
// under the hinge of the mandible
const NID_HINGE_X : Float = 0.12

///|
const NID_HINGE_H : Float = -0.1

///|
// a station of a jaw: how far along, how wide, how high over the lip plane,
// where it is widest (out of the lip plane), how deep the mouth's floor or roof
// lies, how thick its walls are, how square
type NidStation = (Float, Float, Float, Float, Float, Float, Float)

///|
// the upper jaw's; the first is the neck's own ring, cut by the lip plane
let nid_skull_stations : Array[NidStation] = [
  (0.0, 0.42, 0.515, 0.12, 0.0, 0.0, 2.0),
  (0.16, 0.455, 0.47, 0.07, 0.006, 0.05, 3.4),
  (0.3, 0.47, 0.455, 0.04, 0.02, 0.06, 4.0),
  (0.42, 0.435, 0.445, 0.02, 0.04, 0.065, 3.6),
  (0.52, 0.385, 0.375, 0.0, 0.05, 0.07, 3.0),
  (0.62, 0.36, 0.335, 0.0, 0.065, 0.07, 2.8),
  (0.8, 0.34, 0.315, 0.0, 0.075, 0.07, 2.6),
  (1.02, 0.32, 0.295, 0.0, 0.085, 0.07, 2.5),
  (1.24, 0.305, 0.275, 0.0, 0.085, 0.07, 2.4),
  (1.46, 0.29, 0.255, 0.0, 0.08, 0.07, 2.4),
  (1.62, 0.285, 0.24, 0.0, 0.08, 0.065, 2.3),
  (1.72, 0.26, 0.215, 0.0, 0.07, 0.06, 2.3),
  (1.8, 0.19, 0.17, 0.0, 0.05, 0.045, 2.2),
  (1.845, 0.1, 0.11, 0.0, 0.03, 0.025, 2.1),
  (1.86, 0.035, 0.05, 0.0, 0.012, 0.01, 2.0),
  (1.862, 0.004, 0.006, 0.0, 0.0, 0.0, 2.0),
]

///|
// the lower jaw's, the same way: `h` is down from its lip plane, and the first
// is the ring's lower half, widest above the lips. It runs inside the upper
// one all along, by more than a tooth, so the upper teeth hang outside it
let nid_jaw_stations : Array[NidStation] = [
  (0.0, 0.42, 0.275, -0.12, 0.0, 0.0, 2.0),
  (0.16, 0.43, 0.275, -0.1, 0.006, 0.05, 2.4),
  (0.3, 0.425, 0.26, -0.07, 0.02, 0.06, 2.5),
  (0.44, 0.365, 0.235, -0.04, 0.035, 0.06, 2.6),
  (0.58, 0.31, 0.205, -0.015, 0.05, 0.065, 2.6),
  (0.74, 0.28, 0.175, 0.0, 0.055, 0.065, 2.4),
  (0.94, 0.255, 0.15, 0.0, 0.06, 0.06, 2.3),
  (1.16, 0.235, 0.125, 0.0, 0.06, 0.06, 2.3),
  (1.38, 0.22, 0.1, 0.0, 0.055, 0.055, 2.2),
  (1.56, 0.21, 0.085, 0.0, 0.05, 0.055, 2.2),
  (1.7, 0.205, 0.07, 0.0, 0.04, 0.05, 2.1),
  (1.78, 0.15, 0.055, 0.0, 0.03, 0.04, 2.1),
  (1.835, 0.075, 0.04, 0.0, 0.018, 0.02, 2.0),
  (1.85, 0.004, 0.006, 0.0, 0.0, 0.0, 2.0),
]

///|
// the teeth: where each stands along its jaw and how long it is. The upper
// teeth hang outside the wall of the lower jaw (the overbite a crocodile
// shows), the lower stand inside the mouth and stay under its roof
let nid_upper_teeth : Array[(Float, Float)] = [
  (0.5, 0.065),
  (0.62, 0.105),
  (0.74, 0.07),
  (0.86, 0.075),
  (0.98, 0.105),
  (1.1, 0.075),
  (1.22, 0.07),
  (1.34, 0.072),
  (1.46, 0.075),
  (1.58, 0.07),
  (1.69, 0.06),
  (1.78, 0.05),
]

///|
let nid_lower_teeth : Array[(Float, Float)] = [
  (0.56, 0.04),
  (0.7, 0.055),
  (0.86, 0.05),
  (1.02, 0.065),
  (1.18, 0.045),
  (1.34, 0.04),
  (1.5, 0.035),
  (1.65, 0.03),
  (1.76, 0.03),
]

///|
let nid_upper_teeth_x : Array[Float] = {
  let out : Array[Float] = []
  for (x, _) in nid_upper_teeth {
    out.push(x)
  }
  out
}

///|
let nid_lower_teeth_x : Array[Float] = {
  let out : Array[Float] = []
  for (x, _) in nid_lower_teeth {
    out.push(x)
  }
  out
}

///|
priv struct NidCurve {
  knots : Array[Float]
  values : Array[Array[Float]]
  slopes : Array[Array[Float]]
}

///|
// a table of stations read smoothly between its rows: a cubic through them
// whose slope at a row never overshoots the two beside it
fn nid_curve_new(stations : Array[NidStation]) -> NidCurve {
  let knots : Array[Float] = []
  let values : Array[Array[Float]] = []
  for _column in 0..<6 {
    values.push([])
  }
  for station in stations {
    let (x, wide, crown, belly, deep, wall, round) = station
    knots.push(x)
    values[0].push(wide)
    values[1].push(crown)
    values[2].push(belly)
    values[3].push(deep)
    values[4].push(wall)
    values[5].push(round)
  }
  let count = knots.length()
  let slopes : Array[Array[Float]] = []
  for column in 0..<6 {
    let line = values[column]
    let secants : Array[Float] = []
    for k in 0..<(count - 1) {
      secants.push((line[k + 1] - line[k]) / (knots[k + 1] - knots[k]))
    }
    let own : Array[Float] = []
    for k in 0..<count {
      if k == 0 {
        own.push(secants[0])
      } else if k == count - 1 {
        own.push(secants[count - 2])
      } else if secants[k - 1] * secants[k] <= 0.0F {
        own.push(0.0F)
      } else {
        let mean = 0.5F * (secants[k - 1] + secants[k])
        let bound = 3.0F * city_min(s_abs(secants[k - 1]), s_abs(secants[k]))
        own.push(
          if s_abs(mean) > bound {
            if mean < 0.0F {
              0.0F - bound
            } else {
              bound
            }
          } else {
            mean
          },
        )
      }
    }
    slopes.push(own)
  }
  NidCurve::{ knots, values, slopes, }
}

///|
let nid_skull_curve : NidCurve = nid_curve_new(nid_skull_stations)

///|
let nid_jaw_curve : NidCurve = nid_curve_new(nid_jaw_stations)

///|
fn nid_curve_read(curve : NidCurve, column : Int32, x : Float) -> Float {
  let knots = curve.knots
  let last = knots.length() - 1
  let at = city_max(city_min(x, knots[last]), knots[0])
  let mut k = 0
  while k < last - 1 && at > knots[k + 1] {
    k += 1
  }
  let span = knots[k + 1] - knots[k]
  let t = (at - knots[k]) / span
  let t2 = t * t
  let t3 = t2 * t
  curve.values[column][k] * (2.0F * t3 - 3.0F * t2 + 1.0F) +
  curve.slopes[column][k] * span * (t3 - 2.0F * t2 + t) +
  curve.values[column][k + 1] * (0.0F - 2.0F * t3 + 3.0F * t2) +
  curve.slopes[column][k + 1] * span * (t3 - t2)
}

///|
// the arch of a jaw at `x` along it. The lip's edge is nothing at the seam,
// where the neck's ring passes through the corner of the mouth
fn nid_section(upper : Bool, x : Float) -> SkinArch {
  let curve = if upper { nid_skull_curve } else { nid_jaw_curve }
  let wide = city_max(nid_curve_read(curve, 0, x), 0.002F)
  SkinArch::{
    wide,
    crown: city_max(nid_curve_read(curve, 1, x), 0.002F),
    belly: nid_curve_read(curve, 2, x),
    deep: city_max(nid_curve_read(curve, 3, x), 0.0F),
    wall: city_max(nid_curve_read(curve, 4, x), 0.0F),
    edge: city_min(NID_LIP_EDGE, wide * 0.4F) * s_sstep(0.0F, 0.08F, x) +
    0.0008F,
    round: nid_curve_read(curve, 5, x),
  }
}

///|
// the places of an arch's rings from the seam to its tip: every station, and
// between two of them enough rings that none is more than about 0.035 apart
fn nid_ring_places(stations : Array[NidStation]) -> Array[Float] {
  let out : Array[Float] = []
  for k in 0..<(stations.length() - 1) {
    let span = stations[k + 1].0 - stations[k].0
    let steps = city_max(span / 0.035F, 1.0F).to_int()
    for step in 0..<steps {
      out.push(
        stations[k].0 + span * Float::from_int(step) / Float::from_int(steps),
      )
    }
  }
  out.push(stations[stations.length() - 1].0)
  out
}

///|
// how far round the outside one arch is, at one place along it
fn nid_arch_reach(section : SkinArch) -> Float {
  let (start_h, start_w) = skin_arch(section, 0.3F)
  let mut h = start_h
  let mut w = start_w
  let mut length = 0.0F
  for step in 1..<=64 {
    let (h2, w2) = skin_arch(
      section,
      0.3F + 0.4F * Float::from_int(step) / 64.0F,
    )
    length += ((h2 - h) * (h2 - h) + (w2 - w) * (w2 - w)).sqrt()
    h = h2
    w = w2
  }
  length
}

///|
// how far it is round the outside of each arch at a hundred and twenty-nine
// places from the seam to the tip: where the lips are on a given `b`
fn nid_arch_reaches() -> (Array[Float], Array[Float]) {
  let roof : Array[Float] = []
  let chin : Array[Float] = []
  for upper in [true, false] {
    let reach = if upper { roof } else { chin }
    let table = if upper { nid_skull_stations } else { nid_jaw_stations }
    let last = table[table.length() - 1].0
    for sample in 0..<129 {
      reach.push(
        nid_arch_reach(
          nid_section(upper, last * Float::from_int(sample) / 128.0F),
        ),
      )
    }
  }
  (roof, chin)
}

///|
priv struct NidHead {
  origin : Vec3F
  neck : Vec3F
  ahead : Vec3F
  side : Vec3F
  up : Vec3F
  bend : Vec3F
  turn : Float
}

///|
// the head's frame on the neck's last ring: the ring's centre is the seam, its
// own axis is the side, and the head turns from the way the neck runs there to
// its own way over the first stretch of its length
fn nid_head(station : OrganicStation, ahead : Vec3F) -> NidHead {
  let neck = station.along
  let flat = vector_sub(ahead, vector_scale(neck, s_dot(ahead, neck)))
  let along = if s_dot(flat, flat) > 1.0e-8F {
    vector_normalize(flat)
  } else {
    station.side
  }
  let align = city_max(city_min(s_dot(neck, ahead), 1.0F), -1.0F)
  NidHead::{
    origin: station.at,
    neck,
    ahead,
    side: station.side,
    up: station.up,
    bend: along,
    turn: s_atan2((1.0F - align * align).sqrt(), align),
  }
}

///|
// a point of the head's spine `x` out from the seam along it (behind the
// seam it runs straight on along the neck's way), and the up of the ring there
fn nid_head_spine(head : NidHead, x : Float) -> (Vec3F, Vec3F) {
  if x <= 0.0F || head.turn < 0.0005F {
    (vector_add(head.origin, vector_scale(head.neck, x)), head.up)
  } else {
    let radius = NID_TURN_REACH / head.turn
    let theta = city_min(head.turn * x / NID_TURN_REACH, head.turn)
    let point = vector_add(
      head.origin,
      vector_add(
        vector_scale(head.bend, radius * (1.0F - s_cos(theta))),
        vector_scale(head.neck, radius * s_sin(theta)),
      ),
    )
    let up = vector_add(
      vector_scale(head.up, s_cos(theta)),
      vector_scale(head.neck, s_sin(theta)),
    )
    if x <= NID_TURN_REACH {
      (point, up)
    } else {
      (vector_add(point, vector_scale(head.ahead, x - NID_TURN_REACH)), up)
    }
  }
}

///|
// the lip plane's origin of a jaw at `x`, and the up of its ring there
fn nid_head_lip(head : NidHead, x : Float, upper : Bool) -> (Vec3F, Vec3F) {
  let (point, up) = nid_head_spine(head, x)
  let lip = NID_SEAM_LIP +
    NID_LIP_RISE * s_sstep(0.9F, NID_HEAD_LENGTH, x) -
    (if upper { 0.0F } else { NID_LIP_GAP * s_sstep(0.0F, 0.14F, x) })
  (vector_add(point, vector_scale(up, lip)), up)
}

///|
// a point of the head's frame in the world: `h` out of a lip plane whose
// origin and up are given, `z` to the side
fn nid_on(
  origin : Vec3F,
  up : Vec3F,
  side : Vec3F,
  h : Float,
  z : Float,
) -> Vec3F {
  vector_add(origin, vector_add(vector_scale(up, h), vector_scale(side, z)))
}

///|
priv struct NidStroke {
  chain : Array[(Float, Float, Float)]
  reach : Float
  lift : Float
  funnel : Bool
}

///|
// the height of the outside of a jaw over a place (x, z) of the head's frame:
// where a stroke set down there stands
fn nid_surface(upper : Bool, x : Float, z : Float) -> Float {
  let section = nid_section(upper, x)
  let half = skin_arch(section, 0.3F).1
  let share = city_max(city_min(z / city_max(half, 0.001F), 1.0F), 0.0F)
  // the outside from the corner (a 0.3) to the crown (a 0.5)
  let (first_h, first_w) = skin_arch(section, 0.3F)
  let mut ha = first_h
  let mut wa = first_w
  for step in 1..<=48 {
    let (hb, wb) = skin_arch(
      section,
      0.3F + 0.2F * Float::from_int(step) / 48.0F,
    )
    if wb <= share * half {
      let t = if wa - wb > 1.0e-9F {
        (wa - share * half) / (wa - wb)
      } else {
        0.0F
      }
      return ha + (hb - ha) * t
    }
    ha = hb
    wa = wb
  }
  ha
}

///|
// a stroke set down on a jaw: its path is given as places (x, z) of the head's
// frame, z on one side of it, and each is lifted onto the outside of the arch
// there, so the stroke follows the skull wherever it stands. `reach` is how
// far it is felt either side of its path and `lift` how far it raises the
// surface (or presses it in, when negative); a funnel's press turns toward the
// stroke's point
fn nid_stroke(
  upper : Bool,
  path : Array[(Float, Float)],
  reach : Float,
  lift : Float,
  funnel~ : Bool = false,
) -> NidStroke {
  let chain : Array[(Float, Float, Float)] = []
  for (x, z) in path {
    chain.push((x, nid_surface(upper, x, s_abs(z)), z))
  }
  NidStroke::{ chain, reach, lift, funnel, }
}

///|
// a closed ring of places round one place of the head's frame (x, z), for a
// stroke that runs round something: the rim of an orbit, the root of a horn
fn nid_ring(x : Float, z : Float, reach : Float) -> Array[(Float, Float)] {
  let ring : Array[(Float, Float)] = []
  for step in 0..<10 {
    let turn = 6.2831853F * Float::from_int(step) / 10.0F
    ring.push((x + reach * s_cos(turn), z + reach * s_sin(turn)))
  }
  ring.push(ring[0])
  ring
}

///|
// the strokes of the upper jaw, each on both sides: the brow over the eye and
// the rim of its orbit, the cheekbone under it and the crease from the corner
// of the mouth, the ridges of the nose, the flap of the ear and the mound of a
// nostril; and pressed in, the socket, the temple, the nostril's pit and that
// crease
fn nid_skull_table() -> Array[NidStroke] {
  let brow = nid_stroke(
    true,
    [(0.26, 0.17), (0.36, 0.21), (0.44, 0.27), (0.5, 0.34), (0.57, 0.31)],
    0.05,
    0.045,
  )
  let orbit = nid_stroke(
    true,
    nid_ring(NID_EYE_X, NID_EYE_OUT, 0.1),
    0.032,
    0.03,
  )
  let table = nid_stroke(
    true,
    [(0.08, 0.26), (0.2, 0.3), (0.32, 0.31)],
    0.04,
    0.02,
  )
  let cheek = nid_stroke(
    true,
    [(0.18, 0.45), (0.4, 0.41), (0.6, 0.34), (0.78, 0.29)],
    0.045,
    0.03,
  )
  let nose = nid_stroke(
    true,
    [(0.62, 0.08), (1.0, 0.07), (1.45, 0.065), (1.62, 0.06)],
    0.045,
    0.02,
  )
  let ear = nid_stroke(true, [(0.1, 0.41), (0.15, 0.44)], 0.045, 0.025)
  let mound = nid_stroke(true, [(1.6, 0.03), (1.72, 0.07)], 0.085, 0.035)
  let socket = nid_stroke(true, [(NID_EYE_X, NID_EYE_OUT)], 0.1, -0.05)
  let temple = nid_stroke(true, [(0.18, 0.13)], 0.1, -0.03)
  let pit = nid_stroke(true, [(1.68, 0.085)], 0.032, -0.035, funnel=true)
  let corner = nid_stroke(true, [(0.13, 0.44), (0.06, 0.4)], 0.03, -0.018)
  // a boss of skin stands round the root of every horn
  let bosses : Array[NidStroke] = []
  for (chain, foot, _, _) in nid_horns {
    let (x, _, z) = chain[0]
    bosses.push(
      nid_stroke(
        true,
        nid_ring(x, s_abs(z), foot * 1.5F + 0.03F),
        0.045F,
        0.03F,
      ),
    )
  }
  let out : Array[NidStroke] = [
    brow, orbit, table, cheek, nose, ear, mound, socket, temple, pit, corner,
  ]
  for boss in bosses {
    out.push(boss)
  }
  out
}

///|
// the one stroke of the upper jaw that crosses its crown: the crest at the
// back of the skull
fn nid_skull_crest() -> NidStroke {
  nid_stroke(true, [(0.07, -0.3), (0.06, 0.0), (0.07, 0.3)], 0.06, 0.022)
}

///|
// the strokes of the lower jaw on both sides: the crease along the lower edge
// of the mandible's bar, the angle of the mandible at its hinge, the sag of
// the throat under it and the keel of the chin
fn nid_jaw_table() -> Array[NidStroke] {
  let edge : Array[(Float, Float)] = []
  for x in [0.3F, 0.46F, 0.62F, 0.8F, 1.0F, 1.15F, 1.3F] {
    edge.push((x, 0.8F * skin_arch(nid_section(false, x), 0.3F).1))
  }
  let bar = nid_stroke(false, edge, 0.035, -0.026)
  let angle = nid_stroke(false, [(0.16, 0.36)], 0.09, 0.02)
  let sag = nid_stroke(false, [(0.38, 0.0)], 0.3, 0.05)
  let keel = nid_stroke(false, [(1.2, 0.0), (1.8, 0.0)], 0.04, 0.008)
  [bar, angle, sag, keel]
}

///|
// how near a point is to a chain of points: 1 on the chain and nothing
// `reach` away from it
fn nid_chain(
  x : Float,
  h : Float,
  z : Float,
  chain : Array[(Float, Float, Float)],
  reach : Float,
) -> Float {
  let mut best = 1.0e9F
  for k in 0..<(chain.length() - 1) {
    let (ax, ah, az) = chain[k]
    let (bx, bh, bz) = chain[k + 1]
    let dx = bx - ax
    let dh = bh - ah
    let dz = bz - az
    let t = s_clamp01(
      ((x - ax) * dx + (h - ah) * dh + (z - az) * dz) /
      city_max(dx * dx + dh * dh + dz * dz, 1.0e-9F),
    )
    let ex = x - (ax + dx * t)
    let eh = h - (ah + dh * t)
    let ez = z - (az + dz * t)
    best = city_min(best, ex * ex + eh * eh + ez * ez)
  }
  if chain.length() == 1 {
    let (ax, ah, az) = chain[0]
    best = (x - ax) * (x - ax) + (h - ah) * (h - ah) + (z - az) * (z - az)
  }
  1.0F - s_sstep(0.0F, reach, best.sqrt())
}

///|
// how near a point is to one point of the head's frame
fn nid_near(
  x : Float,
  h : Float,
  z : Float,
  at : (Float, Float, Float),
  reach : Float,
) -> Float {
  let (px, ph, pz) = at
  1.0F -
  s_sstep(
    0.0F,
    reach,
    ((px - x) * (px - x) + (ph - h) * (ph - h) + (pz - z) * (pz - z)).sqrt(),
  )
}

///|
// one stroke at a point of an arch: how far the point moves out of the
// surface and how far to the side. A ridge stands out along the surface's own
// outward line, a press goes straight in, and a funnel's press turns toward
// the stroke's point
fn nid_stroke_apply(
  x : Float,
  h : Float,
  z : Float,
  outward : Float,
  stroke : NidStroke,
) -> (Float, Float) {
  let weight = if stroke.chain.length() == 1 {
    nid_near(x, h, z, stroke.chain[0], stroke.reach)
  } else {
    nid_chain(x, h, z, stroke.chain, stroke.reach)
  }
  if stroke.funnel {
    let (px, ph, pz) = stroke.chain[0]
    let off = city_max(
      ((px - x) * (px - x) + (ph - h) * (ph - h) + (pz - z) * (pz - z)).sqrt(),
      0.002F,
    )
    let pull = 0.0F - stroke.lift * weight / off
    (pull * (ph - h), pull * (pz - z))
  } else {
    let radial = city_max(((h - outward) * (h - outward) + z * z).sqrt(), 0.01F)
    let shift = stroke.lift * weight
    (shift * (h - outward) / radial, shift * z / radial)
  }
}

///|
// all the strokes of a jaw at a point of it, and nothing of them at the seam
// itself, where the neck's ring has none. `half` is how far the corner of the
// mouth is out to the side there
fn nid_strokes(
  upper : Bool,
  x : Float,
  h : Float,
  z : Float,
  outward : Float,
  half : Float,
  table : Array[NidStroke],
  crest : NidStroke,
) -> (Float, Float) {
  let side = if z < 0.0F { -1.0F } else { 1.0F }
  let place = side * z
  let mut out = 0.0F
  let mut wide = 0.0F
  for stroke in table {
    let (dh, dz) = nid_stroke_apply(x, h, place, outward, stroke)
    out += dh
    wide += side * dz
  }
  if upper {
    let (dh, dz) = nid_stroke_apply(x, h, z, outward, crest)
    out += dh
    wide += dz
  }
  // the roots of the teeth swell the lip between them
  let teeth = if upper { nid_upper_teeth } else { nid_lower_teeth }
  for (tx, _) in teeth {
    let weight = nid_near(x, h, place, (tx, 0.0F, half - 0.005F), 0.045F)
    out += 0.01F * weight
    wide += side * 0.006F * weight
  }
  let fade = s_sstep(0.0F, 0.1F, x)
  (out * fade, wide * fade)
}

///|
// the uv of a point of an arch: the outside reads the jaw's rectangle, uniform
// in world distance from lip to lip, the lip's rounded edge taking a narrow
// band at each end of it; the inside reads the mouth's, from its middle to its
// corner. `round` is how far round the outside the point is on its ring and
// `reach` how far round that ring is
fn nid_arch_uv(
  plan : SkinPlan,
  outer : Int32,
  inner : Int32,
  j : Int32,
  b : Float,
  round : Float,
  reach : Float,
) -> (Float, Float) {
  let seventh = Float::from_int(NID_ARCH_SIDES / 7)
  let at = Float::from_int(j)
  if j < NID_ARCH_SIDES / 5 {
    skin_uv(plan, inner, at / (2.0F * seventh), b)
  } else if j < NID_ARCH_SIDES * 3 / 10 {
    skin_uv(plan, outer, NID_LIP_SHARE * (at - 2.0F * seventh) / seventh, b)
  } else if j < NID_ARCH_SIDES * 7 / 10 {
    skin_uv(
      plan,
      outer,
      NID_LIP_SHARE +
      (1.0F - 2.0F * NID_LIP_SHARE) * round / city_max(reach, 1.0e-6F),
      b,
    )
  } else if j < NID_ARCH_SIDES * 8 / 10 {
    skin_uv(
      plan,
      outer,
      1.0F - NID_LIP_SHARE + NID_LIP_SHARE * (at - 5.0F * seventh) / seventh,
      b,
    )
  } else {
    skin_uv(plan, inner, 1.0F - (at - 6.0F * seventh) / (2.0F * seventh), b)
  }
}

///|
// a jaw written as one closed loft from the seam to its tip, reading the plan.
// Its first ring is the neck's last, where the hide's scales have lain down
fn nid_jaw_loft(
  sink : MeshSink,
  plan : SkinPlan,
  head : NidHead,
  upper : Bool,
  table : Array[NidStroke],
  crest : NidStroke,
) -> Unit {
  let sides = NID_ARCH_SIDES
  let places = nid_ring_places(
    if upper {
      nid_skull_stations
    } else {
      nid_jaw_stations
    },
  )
  let corner = sides * 3 / 10
  let far = sides * 7 / 10
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let rounds : Array[Array[Float]] = []
  let reaches : Array[Float] = []
  for i in 0..<places.length() {
    let x = places[i]
    let shaped = nid_section(upper, x)
    let section = if i == 0 {
      SkinArch::{
        wide: shaped.wide,
        crown: shaped.crown,
        belly: shaped.belly,
        deep: shaped.deep,
        wall: shaped.wall,
        edge: 0.0008F,
        round: shaped.round,
      }
    } else {
      shaped
    }
    let half = skin_arch(section, 0.3F).1
    let (origin, up) = nid_head_lip(head, x, upper)
    let ring : Array[Vec3F] = []
    let round : Array[Float] = []
    let (first_h, first_w) = skin_arch(section, 0.0F)
    let mut last_h = first_h
    let mut last_w = first_w
    let mut reach = 0.0F
    for j in 0..<sides {
      let (h0, w0) = skin_arch(
        section,
        Float::from_int(j) / Float::from_int(sides),
      )
      if j >= corner && j <= far {
        reach += ((h0 - last_h) * (h0 - last_h) + (w0 - last_w) * (w0 - last_w)).sqrt()
        round.push(reach)
      } else {
        round.push(0.0F)
      }
      last_h = h0
      last_w = w0
      let (dh, dz) = nid_strokes(
        upper,
        x,
        h0,
        w0,
        section.belly,
        half,
        table,
        crest,
      )
      let h = h0 + dh
      let w = w0 + dz
      ring.push(
        nid_on(origin, up, head.side, if upper { h } else { 0.0F - h }, w),
      )
    }
    rings.push(ring)
    backs.push(origin)
    rounds.push(round)
    reaches.push(reach)
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    let k = if j == sides { 0 } else { j }
    nid_arch_uv(
      plan,
      if upper {
        NID_SK_SKULL
      } else {
        NID_SK_JAW
      },
      if upper {
        NID_SK_PALATE
      } else {
        NID_SK_FLOOR
      },
      k,
      Float::from_int(i) / Float::from_int(places.length() - 1),
      rounds[i][k],
      reaches[i],
    )
  })
}

///|
// a tooth: a cone that curves back a little, standing from its root in the
// lip. The upper ones hang outside the wall of the lower jaw, the lower stand
// inside the mouth
fn nid_tooth(
  sink : MeshSink,
  plan : SkinPlan,
  head : NidHead,
  upper : Bool,
  side : Float,
  x : Float,
  length : Float,
) -> Unit {
  let (origin, up) = nid_head_lip(head, x, upper)
  let skull = skin_arch(nid_section(true, x), 0.3F).1
  let jaw = skin_arch(nid_section(false, x), 0.3F).1
  let root = 0.006F + length * 0.16F
  let z = if upper {
    city_max(skull - 0.035F, jaw + root + 0.008F)
  } else {
    jaw - 0.03F
  }
  // `h` is out of the lip plane, the way the tooth points
  let way = if upper { -1.0F } else { 1.0F }
  let control : Array[Vec3F] = []
  for
    (reach, turn) in [
      (-0.012F, 0.0F),
      (-0.012F - length * 0.5F, 0.002F),
      (-0.012F - length * 0.94F, 0.006F),
    ] {
    control.push(nid_on(origin, up, head.side, way * reach, side * (z - turn)))
  }
  // the point of the tooth turns back along the jaw
  let tip = vector_sub(
    control[2],
    vector_scale(head.ahead, length * 0.2F + 0.006F),
  )
  control[2] = tip
  let points = s_spline(control, 9)
  let radii : Array[Float] = []
  for k in 0..<9 {
    let t = Float::from_int(k) / 8.0F
    radii.push((root + 0.002F) * o_pow(1.0F - t, 0.75F) + 0.0004F)
  }
  skin_tube(
    sink,
    plan,
    points,
    radii,
    10,
    NID_SK_TOOTH,
    reference=head.ahead,
    a_from=0.0F,
    a_to=0.96F,
  )
}

///|
// the tongue: flat and wide on the floor of the mouth, forked toward its tip
fn nid_tongue(sink : MeshSink, plan : SkinPlan, head : NidHead) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let count = 34
  for k in 0..<=count {
    let t = Float::from_int(k) / Float::from_int(count)
    let x = 0.3F + t
    let section = nid_section(false, x)
    let half = skin_arch(section, 0.3F).1
    let (origin, up) = nid_head_lip(head, x, false)
    let spread = s_sstep(0.0F, 0.2F, t) *
      (1.0F - s_sstep(0.72F, 1.0F, t)) *
      (half - 0.07F) *
      0.62F +
      0.002F
    // the floor of the mouth lies `deep` in toward the roof of it
    let floor = 0.0F - section.deep
    let thick = 0.013F * city_min(spread / 0.03F, 1.0F) + 0.001F
    let centre = nid_on(origin, up, head.side, floor - 0.003F - thick, 0.0F)
    rings.push(s_ring(centre, head.side, up, spread, thick, 16, 2))
    backs.push(nid_on(origin, up, head.side, floor + 0.02F, 0.0F))
  }
  s_loft(
    sink,
    rings,
    backs,
    true,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        NID_SK_TONGUE,
        Float::from_int(i) / Float::from_int(count),
        Float::from_int(j) / 16.0F,
      )
    },
    wrap_uv=true,
  )
  // the fork: two thin tips that part from the tongue's end
  for side in [1.0F, -1.0F] {
    let control : Array[Vec3F] = []
    for
      (x, off) in [(1.22F, 0.0F), (1.34F, side * 0.022F), (1.46F, side * 0.04F)] {
      let section = nid_section(false, x)
      let (origin, up) = nid_head_lip(head, x, false)
      control.push(
        nid_on(origin, up, head.side, 0.0F - section.deep - 0.014F, off),
      )
    }
    let points = s_spline(control, 9)
    let radii : Array[Float] = []
    for k in 0..<9 {
      let t = Float::from_int(k) / 8.0F
      radii.push(0.011F * o_pow(1.0F - t, 0.8F) + 0.0006F)
    }
    skin_tube(
      sink,
      plan,
      points,
      radii,
      8,
      NID_SK_TONGUE,
      reference=head.side,
      a_from=0.9F,
      a_to=1.0F,
    )
  }
}

///|
// the eye looks up and out and a little forward, from under the brow
fn nid_eye_frame(head : NidHead, side : Float) -> EyeFrame {
  let (origin, up) = nid_head_lip(head, NID_EYE_X, true)
  let axis = vector_normalize(
    vector_add(
      vector_scale(up, 0.6F),
      vector_add(
        vector_scale(head.side, 0.74F * side),
        vector_scale(head.ahead, 0.3F),
      ),
    ),
  )
  let surface = nid_on(
    origin,
    up,
    head.side,
    nid_surface(true, NID_EYE_X, NID_EYE_OUT),
    side * NID_EYE_OUT,
  )
  let centre = vector_sub(surface, vector_scale(axis, NID_EYE_SINK))
  s_eye_frame(centre, axis, up)
}

///|
// the lids' margin round the eye: the corners far back, the upper lid heavy
// over it, the lower one coming higher
fn nid_lid_upper(beta : Float) -> Float {
  1.2F + (0.6F - 1.2F) * s_sin(beta) * s_sin(beta)
}

///|
fn nid_lid_lower(beta : Float) -> Float {
  1.2F + (0.88F - 1.2F) * s_sin(beta) * s_sin(beta)
}

///|
fn nid_lid_row(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, NID_SK_RAMP, NID_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, NID_SK_RAMP, NID_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, NID_SK_RAMP, NID_RAMP_LID, 0.5F)
  }
}

///|
// the iris of an eye painted round its axis on a disc
fn nid_eye_uv(plan : SkinPlan, alpha : Float, beta : Float) -> (Float, Float) {
  skin_uv(
    plan,
    NID_SK_EYE,
    0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
    0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
  )
}

///|
// a horn: a tube along a chain of points that thins to a point and is ringed
// as it goes, its root buried in the skull. It reads `a_from` to `a_to` of the
// horn's rectangle
fn nid_horn(
  sink : MeshSink,
  plan : SkinPlan,
  head : NidHead,
  chain : Array[(Float, Float, Float)],
  side : Float,
  foot : Float,
  a_from : Float,
  a_to : Float,
) -> Unit {
  let control : Array[Vec3F] = []
  for (x, h, z) in chain {
    let (here, up) = nid_head_lip(head, x, true)
    control.push(nid_on(here, up, head.side, h, side * z))
  }
  // the root runs on into the skull, toward the axis of the arch, so the horn
  // grows out of it and is not set on it
  let (root_x, _, root_z) = chain[0]
  let section = nid_section(true, root_x)
  let (here, up) = nid_head_lip(head, root_x, true)
  let axis = nid_on(here, up, head.side, section.belly, side * root_z * 0.6F)
  control.insert(
    0,
    vector_add(control[0], vector_scale(vector_sub(axis, control[0]), 0.35F)),
  )
  let points = s_spline(control, 49)
  let radii : Array[Float] = []
  for k in 0..<49 {
    let t = Float::from_int(k) / 48.0F
    let ring = nid_horn_rings(a_from + (a_to - a_from) * t)
    radii.push(
      (foot * o_pow(1.0F - t, 0.9F) + 0.0025F) * (0.94F + 0.12F * ring),
    )
  }
  skin_tube(
    sink,
    plan,
    points,
    radii,
    14,
    NID_SK_HORN,
    reference=s_v(0.0F, 1.0F, 0.0F),
    a_from~,
    a_to~,
  )
}

///|
// the horns, each on both sides: a long pair that sweeps back over the neck
// from the back of the skull, a short one under each from the temple, and two
// spikes from each cheek. Each path starts where the horn leaves the skull
// (the builder buries its root under that place); then how thick it is there
// and the part of the horn's rectangle it reads
let nid_horns : Array[(Array[(Float, Float, Float)], Float, Float, Float)] = [
  (
    [
      (0.12, 0.41, 0.26),
      (-0.22, 0.5, 0.36),
      (-0.62, 0.58, 0.5),
      (-1.0, 0.6, 0.64),
      (-1.34, 0.56, 0.78),
      (-1.58, 0.48, 0.9),
      (-1.74, 0.4, 1.0),
    ],
    0.075,
    0.0,
    0.5,
  ),
  (
    [(0.1, 0.25, 0.42), (-0.16, 0.4, 0.54), (-0.4, 0.44, 0.66)],
    0.038,
    0.5,
    0.74,
  ),
  (
    [(0.14, 0.12, 0.44), (-0.06, 0.17, 0.56), (-0.26, 0.22, 0.64)],
    0.028,
    0.74,
    0.87,
  ),
  (
    [(0.05, 0.06, 0.4), (-0.2, 0.1, 0.54), (-0.38, 0.14, 0.62)],
    0.024,
    0.87,
    1.0,
  ),
]

///|
// the whole head: the upper jaw into `skull`, with its teeth, the lids and the
// horns; the lower into `jaw`, with its teeth and the tongue; the globes of
// the eyes into `eyes`
fn nid_head_write(
  skull : MeshSink,
  jaw : MeshSink,
  eyes : MeshSink,
  plan : SkinPlan,
  head : NidHead,
) -> Unit {
  let skull_table = nid_skull_table()
  let crest = nid_skull_crest()
  nid_jaw_loft(skull, plan, head, true, skull_table, crest)
  nid_jaw_loft(jaw, plan, head, false, nid_jaw_table(), crest)
  for (x, length) in nid_upper_teeth {
    for side in [1.0F, -1.0F] {
      nid_tooth(skull, plan, head, true, side, x, length)
    }
  }
  for (x, length) in nid_lower_teeth {
    for side in [1.0F, -1.0F] {
      nid_tooth(jaw, plan, head, false, side, x, length)
    }
  }
  nid_tongue(jaw, plan, head)
  for side in [1.0F, -1.0F] {
    let eye = nid_eye_frame(head, side)
    s_eye_lid(
      skull,
      eye,
      nid_lid_upper,
      fn(_beta : Float) { 2.35F },
      0.0F,
      3.1415927F,
      NID_EYE_RADIUS + 0.0025F,
      12,
      5,
      fn(j : Int32) { nid_lid_row(plan, j) },
    )
    s_eye_lid(
      skull,
      eye,
      nid_lid_lower,
      fn(_beta : Float) { 2.15F },
      3.1415927F,
      6.2831853F,
      NID_EYE_RADIUS + 0.0025F,
      12,
      5,
      fn(j : Int32) { nid_lid_row(plan, j) },
    )
    s_eye_cap(eyes, eye, NID_EYE_RADIUS, 1.9F, 7, 16, fn(
      alpha : Float,
      beta : Float,
    ) {
      nid_eye_uv(plan, alpha, beta)
    })
  }
  for (chain, foot, a_from, a_to) in nid_horns {
    for side in [1.0F, -1.0F] {
      nid_horn(skull, plan, head, chain, side, foot, a_from, a_to)
    }
  }
}

///|
// where the head last built put things in the world, nine at a time (a point
// and two directions): the seam (with the head's own way and its side), each
// eye (its centre, the way it looks and its up), the tip of the snout (with
// the neck's way and the head's up), the hinge of the jaw
let nid_places : Array[Float] = []

///|
fn nid_note(place : Vec3F, first : Vec3F, second : Vec3F) -> Unit {
  for
    value in [
      place.x,
      place.y,
      place.z,
      first.x,
      first.y,
      first.z,
      second.x,
      second.y,
      second.z,
    ] {
    nid_places.push(value)
  }
}

///|
// those places, for the tests and for aiming a camera at the head
#export_name("nid_head_debug")
pub fn nid_head_debug() -> JsValue {
  to_js(js_array_from(nid_places))
}

///|
// the hinge of the jaw in the world
fn nid_hinge(head : NidHead) -> Vec3F {
  let (origin, up) = nid_head_lip(head, NID_HINGE_X, true)
  nid_on(origin, up, head.side, NID_HINGE_H, 0.0F)
}

///|
// The head set on the dragon: two meshes off the pipeline. The skull, its
// teeth, the horns and the lids follow the bone of the skull; the lower jaw,
// its teeth and the tongue follow the bone of the jaw from a little ahead of
// the hinge, and the throat between gives from one to the other. The eyes
// glow, so they are an entity of their own
fn nid_head_set(
  state : AppState,
  station : OrganicStation,
  ahead : Vec3F,
  bones : Array[JsValue],
) -> Unit {
  let head = nid_head(station, ahead)
  nid_places.clear()
  let (tip, _) = nid_head_spine(head, NID_HEAD_LENGTH)
  nid_note(head.origin, head.ahead, head.side)
  for side in [1.0F, -1.0F] {
    let eye = nid_eye_frame(head, side)
    nid_note(eye.centre, eye.axis, eye.up)
  }
  nid_note(tip, head.neck, head.up)
  nid_note(nid_hinge(head), head.ahead, head.side)
  let rows = station.distance * 16.0F
  let (roof, chin) = nid_arch_reaches()
  let plan = nid_skin_plan(roof, chin, rows)
  let skull_sink = s_sink_new(110000, true)
  let jaw_sink = s_sink_new(90000, true)
  let eye_sink = s_sink_new(3000, true)
  nid_head_write(skull_sink, jaw_sink, eye_sink, plan, head)
  let skull = skin_bound(skull_sink, 26, 26, fn(_point : Vec3F) { 0.0F })
  let jaw = skin_bound(jaw_sink, 26, 27, fn(point : Vec3F) {
    s_sstep(0.04F, 0.26F, s_dot(vector_sub(point, head.origin), head.ahead))
  })
  let eyes = skin_bound(eye_sink, 26, 26, fn(_point : Vec3F) { 0.0F })
  folk_merge(skull, jaw)
  let mesh = folk_mesh_id(state, "ygg-nidhogg-head", skull)
  ygg_cavity(state, mesh, skull, 0.5F)
  let id = s_spawn_mesh(
    state,
    mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="nidhogg-head",
  )
  folk_skin(state, mesh, bones, skull)
  s_mat(state, id, 0.1F, 1.0F, clearcoat=0.25F)
  let albedo = s_upload_bytes_cached(
    state,
    "ygg-nidhogg-skin",
    plan.width,
    plan.height,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_albedo(plan) },
  )
  let normal = s_upload_bytes_cached(
    state,
    "ygg-nidhogg-skin-normal",
    plan.width / 2,
    plan.height / 2,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_normal(plan) },
  )
  let rough = s_upload_bytes_cached(
    state,
    "ygg-nidhogg-skin-rough",
    plan.width / 2,
    plan.height / 2,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { skin_roughness(plan) },
  )
  engine_do(state, "texture", [to_js(id), to_js(albedo)])
  engine_do(state, "normalTexture", [to_js(id), to_js(normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(rough)])
  let eye_mesh = folk_mesh_id(state, "ygg-nidhogg-eyes", eyes)
  let eye = s_spawn_mesh(
    state,
    eye_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="nidhogg-eye",
  )
  folk_skin(state, eye_mesh, bones, eyes)
  s_mat(state, eye, 0.0F, 0.12F, emissive=1.4F)
  engine_do(state, "texture", [to_js(eye), to_js(albedo)])
}
