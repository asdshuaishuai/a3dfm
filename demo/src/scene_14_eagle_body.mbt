///|
// The great eagle, made the way the pelican and the squirrel are: every part a
// surface through rings by `s_loft`, reading its own rectangle of one skin, and
// written in a rest frame of its own (ahead, up, right) whose origin is the top
// of the branch, between its feet. It is built at the size of a white-tailed
// sea eagle and set out `EAG_SIZE` times over, which is the eagle of the myth.
//
// Its body, neck and head are one surface, the axon: a table of stations read
// from the vent up the trunk, in at the shoulders, through a short thick neck,
// to a skull broad behind the eyes and on to the bill's base. The head is the
// front of that surface, and what makes it a raptor's head — a brow standing
// over each eye, a forehead rising into the culmen, the socket, the cheeks,
// the feathered chin and a full nape — are strokes on it. Its wings are folded:
// each a mass with thickness lofted along its leading edge, with feathers laid
// on its outer face in the order they overlap on a bird, the coverts over the
// secondaries and the primaries hanging under all of them toward the tail. The
// first eagle had an egg, a tube for a neck, a cone for a head and a fan of
// straight blades for a wing, and from every bearing it read as a bird of toys.

///|
// how many times a white-tailed sea eagle the eagle of the myth is
const EAG_SIZE : Float = 2.2F

///|
const EAG_AXON_STEPS : Int32 = 4

///|
const EAG_AXON_SIDES : Int32 = 40

///|
// the eye looks out along an axis 37 degrees round from the bill and 10 up.
// Its eyeball sits deep, its centre this far out from the head's, and what
// shows of it is a shallow dome under the brow
const EAG_EYE_AXIS_X : Float = 0.6F

///|
const EAG_EYE_AXIS_Y : Float = 0.17F

///|
const EAG_EYE_AXIS_Z : Float = 0.78F

///|
const EAG_EYE_OUT : Float = 0.041F

///|
// the lids meet at the corners, level with the axis of the eye, and the lower
// lid's margin opens this far below it at the bottom
const EAG_EYE_UNDER : Float = 0.55F

///|
// how far the upper lid turns from open to shut. Open, it comes down to a
// third of a radian above the axis: a raptor's eye is hooded, and an eye that
// opened round read as an owl's
const EAG_EYE_SWEEP : Float = 0.85F

///|
// how far the upper lid's shell reaches back from its margin: shut, it covers
// the whole opening
const EAG_EYE_REACH : Float = 2.4F

///|
// where each lid's band begins before the eye's far corner: its azimuth runs
// from here past both corners to the matching end, so the bands' open ends lie
// under each other and under the face
const EAG_EYE_CORNER : Float = 2.9F

///|
const EAG_BEAK_LENGTH : Float = 0.1F

///|
// the rings between two stations of the wing, and the points round each
const EAG_WING_STEPS : Int32 = 3

///|
const EAG_WING_SIDES : Int32 = 20

///|
fn eag_head_centre() -> Vec3F {
  s_v(0.246F, 0.795F, 0.0F)
}

///|
// The axon's stations: where its spine passes and the half height and the half
// width of its section, read like a table off a sea eagle's side and front
// views. From the vent's pole up a trunk that leans back — every station is
// tipped forward 8 degrees about a point above the legs, so the breast is
// forward and the tail hangs behind it: upright, the bird stood like a penguin — in at the shoulders,
// through a neck shorter and thicker than a swan's, to a skull wider behind
// the eyes than it is tall, narrowing to the cere. Near each pole the sections
// shrink as a sphere's would, so the ends are round and not caps
fn eag_axon_stations() -> Array[(Vec3F, Vec3F)] {
  let spine : Array[Vec3F] = []
  let girth : Array[Vec3F] = []
  for
    (at, size) in [
      (s_v(-0.1533F, 0.248F, 0.0F), s_v(0.0000F, 0.0000F, 0.0F)),
      (s_v(-0.1356F, 0.274F, 0.0F), s_v(0.0460F, 0.0540F, 0.0F)),
      (s_v(-0.1028F, 0.323F, 0.0F), s_v(0.0874F, 0.0966F, 0.0F)),
      (s_v(-0.0521F, 0.399F, 0.0F), s_v(0.1120F, 0.1239F, 0.0F)),
      (s_v(-0.0015F, 0.475F, 0.0F), s_v(0.1210F, 0.1302F, 0.0F)),
      (s_v(0.0491F, 0.551F, 0.0F), s_v(0.1165F, 0.1239F, 0.0F)),
      (s_v(0.0975F, 0.625F, 0.0F), s_v(0.1008F, 0.1050F, 0.0F)),
      (s_v(0.1261F, 0.672F, 0.0F), s_v(0.0780F, 0.0820F, 0.0F)),
      (s_v(0.1434F, 0.71F, 0.0F), s_v(0.0700F, 0.0700F, 0.0F)),
      (s_v(0.1667F, 0.748F, 0.0F), s_v(0.0720F, 0.0680F, 0.0F)),
      (s_v(0.2055F, 0.782F, 0.0F), s_v(0.0780F, 0.0750F, 0.0F)),
      (s_v(0.2480F, 0.8F, 0.0F), s_v(0.0760F, 0.0730F, 0.0F)),
      (s_v(0.2904F, 0.803F, 0.0F), s_v(0.0620F, 0.0540F, 0.0F)),
      (s_v(0.3180F, 0.8F, 0.0F), s_v(0.0440F, 0.0370F, 0.0F)),
      (s_v(0.3276F, 0.797F, 0.0F), s_v(0.0000F, 0.0000F, 0.0F)),
    ] {
    spine.push(at)
    girth.push(size)
  }
  let stations : Array[(Vec3F, Vec3F)] = []
  for k in 0..<spine.length() {
    stations.push((spine[k], girth[k]))
  }
  stations
}

///|
fn eag_axon() -> SkinAxon {
  skin_axon(eag_axon_stations(), EAG_AXON_STEPS)
}

///|
fn eag_eye_centre(side : Float) -> Vec3F {
  vector_add(
    eag_head_centre(),
    vector_scale(
      s_v(EAG_EYE_AXIS_X, EAG_EYE_AXIS_Y, EAG_EYE_AXIS_Z * side),
      EAG_EYE_OUT,
    ),
  )
}

///|
// The strokes, on the axon's own surface: each a share of a direction's own
// reach that falls smoothly to nothing before the surface turns aside. On the
// head the forehead rises into the base of the bill, the chin's feathering
// swells under it and the nape is full. Round each eye a press-in, measured
// from the eye's centre, is the socket; the brow stands over it and the cheek
// fills out below it, and both are let into nothing inside the socket, so the
// brow overhangs the lid instead of closing over the eye
fn eag_axon_stroke(point : Vec3F) -> Vec3F {
  let face = vector_normalize(vector_sub(point, eag_head_centre()))
  let forehead = s_peak(face, s_v(0.82F, 0.5F, 0.0F), 3)
  let chin = s_peak(face, s_v(0.75F, -0.62F, 0.0F), 3)
  let nape = s_peak(face, s_v(-0.7F, 0.4F, 0.0F), 2)
  let mut out = vector_add(
    point,
    vector_scale(
      face,
      0.011F * forehead * forehead + 0.012F * chin * chin + 0.01F * nape,
    ),
  )
  for side in [1.0F, -1.0F] {
    let brow = s_peak(face, s_v(0.5F, 0.75F, side * 0.45F), 2)
    let cheek = s_peak(face, s_v(0.3F, -0.6F, side * 0.74F), 2)
    let off = vector_sub(point, eag_eye_centre(side))
    let socket = 1.0F -
      s_sstep(
        0.046F,
        0.059F,
        (off.x * off.x + off.y * off.y + off.z * off.z).sqrt(),
      )
    out = vector_add(
      out,
      vector_scale(
        face,
        -0.012F * socket +
        0.017F * (1.0F - socket) * brow +
        0.009F * (1.0F - socket) * cheek,
      ),
    )
  }
  out
}

///|
fn eag_bird_axon(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  skin_axon_loft(sink, plan, axon, EAG_SK_AXON, EAG_AXON_SIDES, eag_axon_stroke)
}

///|
// The eye looks out along an axis 37 degrees round from the bill and 10 up,
// under its brow
fn eag_eye_frame(side : Float) -> EyeFrame {
  let rest = s_v(EAG_EYE_AXIS_X, EAG_EYE_AXIS_Y, EAG_EYE_AXIS_Z * side)
  s_eye_frame(eag_eye_centre(side), rest, s_v(0.0F, 1.0F, 0.0F))
}

///|
fn eag_eye_lower(beta : Float) -> Float {
  s_eye_margin(beta, EAG_EYE_UNDER)
}

///|
// the texture of a lid's rows: its margin is the margin colour whole, the next
// row half of it and the rest lid
fn eag_lid_row_uv(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, EAG_SK_RAMP, EAG_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, EAG_SK_RAMP, EAG_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, EAG_SK_RAMP, EAG_RAMP_LID, 0.5F)
  }
}

///|
// the eyeball's cap with the iris painted round its axis, the lower lid, and
// the upper lid's shell, which `lid` 1 shuts over the whole opening
fn eag_bird_eye(
  sink : MeshSink,
  plan : SkinPlan,
  side : Float,
  lid : Float,
) -> Unit {
  let eye = eag_eye_frame(side)
  s_eye_cap(sink, eye, 0.0225F, 1.7453F, 7, 14, fn(
    alpha : Float,
    beta : Float,
  ) {
    skin_uv(
      plan,
      EAG_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
  s_eye_lid(
    sink,
    eye,
    eag_eye_lower,
    fn(beta : Float) -> Float { eag_eye_lower(beta) + 1.1F },
    EAG_EYE_CORNER,
    6.2831853F - EAG_EYE_CORNER,
    0.024F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { eag_lid_row_uv(plan, j) },
  )
  s_eye_shell(
    sink,
    eye,
    lid,
    eag_eye_lower,
    EAG_EYE_SWEEP,
    EAG_EYE_REACH,
    EAG_EYE_CORNER,
    6.2831853F - EAG_EYE_CORNER,
    0.0248F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { eag_lid_row_uv(plan, j) },
  )
}

///|
priv struct EagBeak {
  base : Vec3F
  along : Vec3F
  up : Vec3F
  side : Vec3F
}

///|
// the upper mandible's half width along its length: wide over the cere, and
// gathered to the nail at the end
fn eag_beak_half(s : Float) -> Float {
  (0.033F * (1.0F - 0.22F * s) + 0.0028F) *
  (1.0F - 0.82F * s_sstep(0.86F, 1.0F, s))
}

///|
fn eag_beak_tall(s : Float) -> Float {
  0.042F * (1.0F - 0.55F * s) + 0.0055F
}

///|
// how far the bill's centre line has drooped at s: the culmen bows out and
// the hook turns down steeply over its last fifth
fn eag_beak_droop(s : Float) -> Float {
  -0.014F * s * s - 0.034F * s_sstep(0.8F, 1.0F, s)
}

///|
fn eag_beak_frame(beak : EagBeak, s : Float) -> (Vec3F, Vec3F) {
  let tangent = vector_normalize(
    vector_add(
      beak.along,
      vector_scale(beak.up, -0.14F * s - 1.25F * s_sstep(0.84F, 1.0F, s)),
    ),
  )
  let up = vector_normalize(
    vector_sub(beak.up, vector_scale(tangent, s_dot(beak.up, tangent))),
  )
  (tangent, up)
}

///|
fn eag_beak_centre(beak : EagBeak, s : Float) -> Vec3F {
  vector_add(
    vector_add(beak.base, vector_scale(beak.along, EAG_BEAK_LENGTH * s)),
    vector_scale(beak.up, eag_beak_droop(s)),
  )
}

///|
// the upper mandible: deep at its root over the cere, rounded over the top and
// flat underneath, narrowing to a nail that hooks down. Its first ring lies
// inside the head, so where it leaves the head is the cere's edge and no open
// end shows
fn eag_bird_beak(sink : MeshSink, plan : SkinPlan) -> EagBeak {
  let along = s_v(0.995F, -0.0998F, 0.0F)
  let head_up = s_v(0.0F, 1.0F, 0.0F)
  let up = vector_normalize(
    vector_sub(head_up, vector_scale(along, s_dot(head_up, along))),
  )
  let beak = EagBeak::{
    base: s_v(0.306F, 0.8F, 0.0F),
    along,
    up,
    side: vector_normalize(vector_cross(along, up)),
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=28 {
    let s = Float::from_int(k) / 28.0F
    let (_, frame_up) = eag_beak_frame(beak, s)
    let centre = eag_beak_centre(beak, s)
    let tall = eag_beak_tall(s) * (1.0F - 0.1F * (1.0F - s))
    let ring : Array[Vec3F] = []
    for j in 0..<14 {
      let theta = 6.2831853F * (Float::from_int(j) / 14.0F - 0.5F)
      let c = s_cos(theta)
      let rise = if c > 0.0F {
        tall * c * c.sqrt().sqrt()
      } else {
        0.22F * tall * c
      }
      ring.push(
        vector_add(
          centre,
          vector_add(
            vector_scale(beak.side, eag_beak_half(s) * s_sin(theta)),
            vector_scale(frame_up, rise),
          ),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_BEAK,
      Float::from_int(i) / 28.0F,
      Float::from_int(j) / 14.0F,
    )
  })
  beak
}

///|
// the lower mandible: flat along the bill's underside, rounded below, short of
// the nail
fn eag_bird_jaw(sink : MeshSink, plan : SkinPlan, beak : EagBeak) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=10 {
    let s = 0.8F * Float::from_int(k) / 10.0F
    let (_, frame_up) = eag_beak_frame(beak, s)
    let centre = vector_add(
      eag_beak_centre(beak, s),
      vector_scale(frame_up, -0.005F),
    )
    let half = 0.9F * eag_beak_half(s) * (1.0F - s_sstep(0.7F, 1.0F, s))
    let deep = 0.025F * (1.0F - 0.7F * s) * (1.0F - s_sstep(0.75F, 1.0F, s))
    let ring : Array[Vec3F] = []
    for j in 0..<12 {
      let theta = 6.2831853F * Float::from_int(j) / 12.0F
      let under = 0.5F * (1.0F - s_cos(theta))
      ring.push(
        vector_add(
          vector_add(centre, vector_scale(beak.side, half * s_sin(theta))),
          vector_scale(frame_up, -deep * o_pow(under, 0.7F)),
        ),
      )
    }
    rings.push(ring)
    backs.push(vector_sub(centre, vector_scale(frame_up, 0.02F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_JAW,
      Float::from_int(i) / 10.0F,
      Float::from_int(j) / 12.0F,
    )
  })
}

///|
// The folded wing of one side: a mass with thickness, lofted along the wing's
// leading edge from the shoulder to the primaries' tip. Every station says
// where the leading edge passes, which way the chord runs from it toward the
// trailing edge, how far, and how thick the wing is there
priv struct EagWing {
  lead : Array[Vec3F]
  chord : Array[Vec3F]
  reach : Array[Float]
  thick : Array[Float]
  out : Vec3F
}

///|
fn eag_wing(side : Float) -> EagWing {
  let lead : Array[Vec3F] = []
  let plane : Array[Vec3F] = []
  let bulk : Array[Vec3F] = []
  for
    (at, dir, reach, thick) in [
      (s_v(0.1036F, 0.64F, 0.096F), s_v(-0.985F, -0.17F, 0.0F), 0.012F, 0.012F),
      (s_v(0.0940F, 0.6F, 0.112F), s_v(-0.98F, -0.2F, 0.0F), 0.07F, 0.02F),
      (s_v(0.0783F, 0.545F, 0.126F), s_v(-0.95F, -0.3F, 0.0F), 0.115F, 0.024F),
      (s_v(0.0606F, 0.49F, 0.132F), s_v(-0.9F, -0.436F, 0.0F), 0.16F, 0.024F),
      (s_v(0.0409F, 0.435F, 0.13F), s_v(-0.85F, -0.53F, 0.0F), 0.2F, 0.023F),
      (s_v(0.0195F, 0.382F, 0.118F), s_v(-0.8F, -0.6F, 0.0F), 0.24F, 0.021F),
      (s_v(-0.0051F, 0.335F, 0.1F), s_v(-0.77F, -0.638F, 0.0F), 0.235F, 0.017F),
      (s_v(-0.0343F, 0.298F, 0.08F), s_v(-0.74F, -0.67F, 0.0F), 0.18F, 0.011F),
      (s_v(-0.0679F, 0.272F, 0.06F), s_v(-0.72F, -0.69F, 0.0F), 0.09F, 0.005F),
      (s_v(-0.1053F, 0.255F, 0.04F), s_v(-0.7F, -0.71F, 0.0F), 0.015F, 0.002F),
    ] {
    lead.push(s_v(at.x, at.y, at.z * side))
    plane.push(s_v(dir.x, dir.y, reach))
    bulk.push(s_v(thick, 0.0F, 0.0F))
  }
  let count = (lead.length() - 1) * EAG_WING_STEPS + 1
  let points = s_spline(lead, count)
  let planes = s_spline(plane, count)
  let bulks = s_spline(bulk, count)
  let chord : Array[Vec3F] = []
  let reach : Array[Float] = []
  let thick : Array[Float] = []
  for i in 0..<count {
    chord.push(vector_normalize(planes[i]))
    reach.push(s_abs(planes[i].z))
    thick.push(s_abs(bulks[i].x))
  }
  EagWing::{ lead: points, chord, reach, thick, out: s_v(0.0F, 0.0F, side), }
}

///|
// A point of the wing: `u` of the way along the leading edge and `v` of the
// way across the chord, 0 at the leading edge. Past the trailing edge (v over
// 1) the surface runs straight on, which is where the primaries hang free.
// Returns the point, the way along the leading edge, the way across the chord,
// the wing's outward side and how long the chord is there
fn eag_wing_face(
  wing : EagWing,
  u : Float,
  v : Float,
) -> (Vec3F, Vec3F, Vec3F, Vec3F, Float) {
  let last = wing.lead.length() - 1
  let reach = Float::from_int(last)
  // u is not cut off at the wing's ends: a feather rooted near the tip drifts on
  // past it, and the leading edge there runs straight on. The chord and the
  // thickness hold their end values instead (to run them on linearly carried a
  // chord of 1.5 cm past zero, and a feather rooted at the tip shot off the
  // wing, backwards, two metres long)
  let at = u * reach
  let i = if at >= reach { last - 1 } else { at.to_int() }
  let f = at - Float::from_int(i)
  let lead = s_lerp(wing.lead[i], wing.lead[i + 1], f)
  let chord = vector_normalize(s_lerp(wing.chord[i], wing.chord[i + 1], f))
  let long = wing.reach[i] + (wing.reach[i + 1] - wing.reach[i]) * s_clamp01(f)
  let thick = wing.thick[i] + (wing.thick[i + 1] - wing.thick[i]) * s_clamp01(f)
  let bulge = o_pow(s_sin(3.1415927F * s_clamp01(v)), 0.8F)
  let point = vector_add(
    vector_add(lead, vector_scale(chord, long * v)),
    vector_scale(wing.out, thick * bulge),
  )
  (
    point,
    vector_normalize(vector_sub(wing.lead[i + 1], wing.lead[i])),
    chord,
    wing.out,
    long,
  )
}

///|
// the wing's own mass, its coat reading the mantle's rectangle: `a` runs along
// the leading edge and `b` across the chord
fn eag_bird_wing_mass(sink : MeshSink, plan : SkinPlan, wing : EagWing) -> Unit {
  let last = wing.lead.length() - 1
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for i in 0..<=last {
    let ring : Array[Vec3F] = []
    for j in 0..<EAG_WING_SIDES {
      let theta = 6.2831853F *
        Float::from_int(j) /
        Float::from_int(EAG_WING_SIDES)
      let v = 0.5F - 0.5F * s_cos(theta)
      let sine = s_sin(theta)
      let bulge = o_pow(s_sin(3.1415927F * v), 0.8F) *
        (if sine < 0.0F { -1.0F } else { 1.0F })
      ring.push(
        vector_add(
          vector_add(
            wing.lead[i],
            vector_scale(wing.chord[i], wing.reach[i] * v),
          ),
          vector_scale(wing.out, wing.thick[i] * bulge),
        ),
      )
    }
    rings.push(ring)
    backs.push(
      vector_add(
        wing.lead[i],
        vector_scale(wing.chord[i], wing.reach[i] * 0.5F),
      ),
    )
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    let v = 0.5F -
      0.5F *
      s_cos(6.2831853F * Float::from_int(j) / Float::from_int(EAG_WING_SIDES))
    skin_uv(
      plan,
      EAG_SK_MANTLE,
      Float::from_int(i) / Float::from_int(wing.lead.length() - 1),
      v,
    )
  })
}

///|
// The feathers of a folded wing, laid on its outer face in the order they
// overlap on a bird: each lies along the chord toward the trailing edge, and
// one nearer the leading edge lies over the one behind it. Lesser and median
// coverts run down the leading edge, the greater coverts under them with their
// rounded tips in a line across the wing's front half; the secondaries and the
// tertials under those, and the primaries hang under everything toward the
// tail, their tips spreading into fingers. The alula lies forward along the
// leading edge at the wrist. The coverts were as long as the chord itself at
// first, and each of them ran off the wing's trailing edge
fn eag_bird_wing(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let wing = eag_wing(side)
  eag_bird_wing_mass(sink, plan, wing)
  // one feather: it roots at (u, v) of the face, runs `reach` along the chord
  // while drifting `drift` of the way down the leading edge, and stands `lift`
  // off the face. A covert stops short of the trailing edge; a flight feather
  // (`free`) hangs on past it
  let lay = fn(
    u : Float,
    v : Float,
    reach : Float,
    drift : Float,
    half : Float,
    lift : Float,
    band : Int32,
    tone : Float,
    free : Bool,
  ) -> Unit {
    skin_vane(
      sink,
      plan,
      EAG_SK_WING,
      fn(s : Float) -> (Vec3F, Vec3F, Vec3F) {
        let (_, _, _, _, long) = eag_wing_face(wing, u + drift * s, v)
        let chord = reach * s / (if long > 0.001F { long } else { 0.001F })
        let short = (0.6F - v) * s
        let run = if free || chord < short { chord } else { short }
        let (there, _, across, out, _) = eag_wing_face(
          wing,
          u + drift * s,
          v + run,
        )
        (
          vector_add(there, vector_scale(out, lift * (1.0F + 0.3F * s))),
          vector_normalize(vector_cross(out, across)),
          out,
        )
      },
      half,
      a_from=tone,
      b_from=Float::from_int(band) / 4.0F,
      b_to=Float::from_int(band + 1) / 4.0F,
    )
  }
  let tone = fn(row : Int32, k : Int32) -> Float {
    0.14F * city_hash(Float::from_int(k), Float::from_int(row), 7.0F)
  }
  // four rows of coverts down the leading edge, each longer than the row before
  // it and lying over it: narrow feathers, a length and a half to twice their
  // width. Short and as wide as they were long they read as a string of rolls
  for k in 0..<16 {
    let f = Float::from_int(k)
    lay(
      0.08F + 0.058F * f,
      0.04F,
      0.035F,
      0.03F,
      0.012F,
      0.0028F,
      0,
      tone(0, k),
      false,
    )
  }
  for k in 0..<15 {
    let f = Float::from_int(k)
    lay(
      0.1F + 0.06F * f,
      0.14F,
      0.05F,
      0.03F,
      0.016F,
      0.0024F,
      0,
      tone(1, k),
      false,
    )
  }
  for k in 0..<14 {
    let f = Float::from_int(k)
    lay(
      0.14F + 0.062F * f,
      0.24F,
      0.055F,
      0.04F,
      0.017F,
      0.0021F,
      1,
      tone(2, k),
      false,
    )
  }
  // the greater coverts: their tips the line across the wing
  for k in 0..<12 {
    let f = Float::from_int(k)
    lay(
      0.22F + 0.066F * f,
      0.34F,
      0.075F,
      0.05F,
      0.02F,
      0.0018F,
      1,
      tone(3, k),
      false,
    )
  }
  // the alula at the wrist, along the leading edge
  for k in 0..<3 {
    let f = Float::from_int(k)
    lay(
      0.56F + 0.05F * f,
      -0.01F,
      0.012F,
      0.14F,
      0.014F,
      0.0028F,
      1,
      tone(4, k),
      false,
    )
  }
  // the primaries: ten, from the wrist toward the tail, the outer ones
  // drifting further down the wing so the tips spread
  for k in 0..<10 {
    let f = Float::from_int(k)
    lay(
      0.5F + 0.032F * f,
      0.46F + 0.006F * f,
      0.26F + 0.025F * s_sin(3.1415927F * (f + 1.0F) / 11.0F),
      0.03F + 0.02F * f,
      0.034F,
      0.0008F,
      3,
      tone(5, k),
      true,
    )
  }
  // the secondaries over the primaries' roots, and the tertials nearest the body
  for k in 0..<6 {
    let f = Float::from_int(k)
    lay(
      0.5F + 0.064F * f,
      0.5F,
      0.15F + 0.025F * f,
      0.05F,
      0.032F,
      0.0014F,
      2,
      tone(6, k),
      true,
    )
  }
  for k in 0..<3 {
    let f = Float::from_int(k)
    lay(
      0.74F + 0.07F * f,
      0.54F,
      0.19F + 0.015F * f,
      0.06F,
      0.034F,
      0.002F,
      2,
      tone(7, k),
      true,
    )
  }
}

// the tail: twelve white feathers in a rounded fan that leaves the vent and
// runs down and back, the middle pair the longest and lying over the rest

///|
fn eag_bird_tail(sink : MeshSink, plan : SkinPlan) -> Unit {
  let root = s_v(-0.143F, 0.256F, 0.0F)
  for k in 0..<12 {
    let spread = (Float::from_int(k) - 5.5F) / 6.0F
    let turn = spread * 0.29F
    let along = s_v(-0.8F * s_cos(turn), -0.6F, 0.8F * s_sin(turn))
    let lift = s_v(-0.6F * s_cos(turn), 0.8F, 0.6F * s_sin(turn))
    let across = vector_normalize(vector_cross(lift, along))
    let reach = 0.31F - 0.05F * spread * spread
    let stack = 0.006F * (1.0F - s_abs(spread))
    skin_vane(
      sink,
      plan,
      EAG_SK_TAIL,
      fn(s : Float) -> (Vec3F, Vec3F, Vec3F) {
        (
          vector_add(
            vector_add(root, vector_scale(along, reach * s)),
            vector_scale(lift, stack + 0.004F * s * s),
          ),
          across,
          lift,
        )
      },
      0.03F,
    )
  }
}

///|
// a leg: the feathered trouser hanging from the belly, its hem a ring of loose
// feathers; the bare scaled tarsus; and a foot of three toes forward and one
// back, each with a talon that curls down into the bark. The toes lie along the
// top of the branch and fold over its front
fn eag_bird_leg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let z = 0.068F * side
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.03F, 0.35F, z * 0.9F), 0.062F),
      (s_v(-0.022F, 0.29F, z), 0.054F),
      (s_v(-0.016F, 0.24F, z), 0.046F),
      (s_v(-0.013F, 0.2F, z), 0.036F),
      (s_v(-0.012F, 0.175F, z), 0.028F),
    ],
    9,
    14,
    EAG_SK_TROUSER,
  )
  // the hem: loose feathers hanging from the trouser's rim, each its own length
  // and lean, so the leg ends in a skirt and not in a drum's edge
  let hem = s_v(-0.012F, 0.18F, z)
  for k in 0..<9 {
    let turn = 6.2831853F * (Float::from_int(k) + 0.5F) / 9.0F
    let outward = s_v(s_cos(turn), 0.0F, s_sin(turn))
    let lean = 0.35F + 0.5F * city_hash(Float::from_int(k), 2.0F, 33.0F)
    let along = vector_normalize(
      s_v(lean * s_cos(turn), -1.0F, lean * s_sin(turn)),
    )
    let across = vector_normalize(vector_cross(outward, along))
    let start = vector_add(hem, vector_scale(outward, 0.024F))
    let reach = 0.04F + 0.03F * city_hash(Float::from_int(k), 1.0F, 31.0F)
    skin_vane(
      sink,
      plan,
      EAG_SK_TROUSER,
      fn(s : Float) -> (Vec3F, Vec3F, Vec3F) {
        (vector_add(start, vector_scale(along, reach * s)), across, outward)
      },
      0.016F,
      a_from=0.55F,
    )
  }
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.012F, 0.19F, z), 0.016F),
      (s_v(-0.008F, 0.11F, z), 0.0165F),
      (s_v(-0.003F, 0.06F, z), 0.02F),
      (s_v(0.0F, 0.04F, z), 0.021F),
    ],
    7,
    10,
    EAG_SK_TARSUS,
  )
  let pad = s_v(0.0F, 0.036F, z)
  // the toe toward the body's middle is the longer of the two side toes
  let toes = if side > 0.0F {
    [(-0.62F, 0.088F), (0.0F, 0.1F), (0.62F, 0.074F), (3.1415927F, 0.066F)]
  } else {
    [(0.62F, 0.088F), (0.0F, 0.1F), (-0.62F, 0.074F), (3.1415927F, 0.066F)]
  }
  for (turn, length) in toes {
    let dir = s_v(s_cos(turn), 0.0F, s_sin(turn))
    let toe = fn(share : Float) -> Vec3F {
      let drop = -0.024F * share - 0.05F * s_sstep(0.62F, 1.0F, share)
      vector_add(
        vector_add(pad, vector_scale(dir, length * share)),
        s_v(0.0F, drop, 0.0F),
      )
    }
    // the frame's reference is picked so the sole is a quarter of the way
    // round, whichever way the toe runs
    let facing = if turn > 3.0F {
      s_v(0.0F, 0.0F, -1.0F)
    } else {
      s_v(0.0F, 0.0F, 1.0F)
    }
    skin_limb(
      sink,
      plan,
      [
        (toe(0.0F), 0.014F),
        (toe(0.35F), 0.0135F),
        (toe(0.65F), 0.0125F),
        (toe(0.88F), 0.011F),
        (toe(1.0F), 0.0095F),
      ],
      8,
      8,
      EAG_SK_FOOT,
      reference=facing,
    )
    let end = toe(1.0F)
    skin_limb(
      sink,
      plan,
      [
        (vector_add(end, vector_scale(dir, 0.001F)), 0.009F),
        (
          vector_add(
            vector_add(end, vector_scale(dir, 0.013F)),
            s_v(0.0F, -0.006F, 0.0F),
          ),
          0.0068F,
        ),
        (
          vector_add(
            vector_add(end, vector_scale(dir, 0.019F)),
            s_v(0.0F, -0.02F, 0.0F),
          ),
          0.0042F,
        ),
        (
          vector_add(
            vector_add(end, vector_scale(dir, 0.014F)),
            s_v(0.0F, -0.04F, 0.0F),
          ),
          0.0012F,
        ),
      ],
      7,
      7,
      EAG_SK_TALON,
      reference=facing,
    )
  }
}

///|
// Veðrfölnir on the crown between the eagle's eyes, facing the way it does: a
// small hawk in a blue-grey coat with a pale head, its tail over the eagle's
// nape
fn eag_hawk(sink : MeshSink, plan : SkinPlan) -> Unit {
  // the hawk is written in a frame of its own and shrunk onto the crown
  // between the eyes, about the point its feet stand on
  let at = fn(x : Float, y : Float, z : Float) -> Vec3F {
    s_v(0.246F + (x - 0.3F) * 0.72F, 0.866F + (y - 1.004F) * 0.72F, z * 0.72F)
  }
  s_ball(
    sink,
    at(0.3F, 1.004F, 0.0F),
    s_v(0.037F, 0.0245F, 0.0216F),
    s_rot_identity(),
    12,
    6,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_HAWK,
        Float::from_int(j) / 12.0F,
        0.5F * Float::from_int(i) / 6.0F,
      )
    },
  )
  s_ball(
    sink,
    at(0.352F, 1.04F, 0.0F),
    s_v(0.0173F, 0.0166F, 0.0151F),
    s_rot_identity(),
    10,
    5,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_HAWK_HEAD,
        Float::from_int(j) / 10.0F,
        Float::from_int(i) / 5.0F,
      )
    },
  )
  skin_tube(
    sink,
    plan,
    [
      at(0.372F, 1.04F, 0.0F),
      at(0.386F, 1.037F, 0.0F),
      at(0.397F, 1.032F, 0.0F),
    ],
    [0.0049F, 0.0033F, 0.0006F],
    6,
    EAG_SK_RAMP,
    a_from=0.1F,
    a_to=0.1F,
  )
  let across = s_v(0.0F, 0.0F, 1.0F)
  let under = s_v(0.0F, -1.0F, 0.0F)
  // its tail lies back over the eagle's nape, short of it
  for k in 0..<5 {
    let spread = Float::from_int(k) - 2.0F
    let root = at(0.262F, 1.0F, spread * 0.011F)
    let tip = at(0.212F, 0.988F, spread * 0.018F)
    let centre = s_lerp(root, tip, 0.5F)
    let half = 0.0094F
    let rings : Array[Array[Vec3F]] = [
      [
        vector_sub(root, vector_scale(across, half * 0.5F)),
        root,
        vector_add(root, vector_scale(across, half * 0.5F)),
      ],
      [
        vector_sub(centre, vector_scale(across, half)),
        centre,
        vector_add(centre, vector_scale(across, half)),
      ],
      [
        vector_sub(tip, vector_scale(across, half * 0.7F)),
        tip,
        vector_add(tip, vector_scale(across, half * 0.7F)),
      ],
    ]
    let backs = [
      vector_sub(root, under),
      vector_sub(centre, under),
      vector_sub(tip, under),
    ]
    s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_HAWK,
        Float::from_int(j) / 2.0F,
        0.5F + 0.5F * Float::from_int(i) / 2.0F,
      )
    })
  }
  // its folded wings, lying along its sides
  for side in [1.0F, -1.0F] {
    skin_tube(
      sink,
      plan,
      [
        at(0.33F, 1.006F, side * 0.026F),
        at(0.29F, 1.002F, side * 0.029F),
        at(0.254F, 0.994F, side * 0.024F),
      ],
      [0.0043F, 0.0038F, 0.0024F],
      6,
      EAG_SK_HAWK,
      a_from=0.5F,
      a_to=1.0F,
    )
  }
}

///|
fn eag_bird_write(sink : MeshSink, plan : SkinPlan) -> Unit {
  let axon = eag_axon()
  eag_bird_axon(sink, plan, axon)
  for side in [1.0F, -1.0F] {
    eag_bird_eye(sink, plan, side, 0.0F)
    eag_bird_wing(sink, plan, side)
    eag_bird_leg(sink, plan, side)
  }
  let beak = eag_bird_beak(sink, plan)
  eag_bird_jaw(sink, plan, beak)
  eag_bird_tail(sink, plan)
  eag_hawk(sink, plan)
}
