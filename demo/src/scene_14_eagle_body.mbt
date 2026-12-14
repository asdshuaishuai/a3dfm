///|
// The eagle perched, made the way the pelican was: every part a surface
// through rings by `s_loft`, reading its own rectangle of one skin, and
// written in a rest frame of its own (ahead, up, right, the top of the branch
// under its toes) that the entity's turn carries onto its perch. A bald eagle
// after the field guides: a heavy dark body; a white head and neck set off by
// the hooked yellow bill, a brow standing out over each eye; the wings folded,
// their feathers shingled down the flank and the primaries hanging to the
// tail; a white wedge of a tail; yellow legs in dark trousers, the talons
// curled over the branch. And Veðrfölnir, the weather-bleached hawk, between
// its eyes.

const EAG_HEAD_X : Float = 0.33F

///|
const EAG_HEAD_Y : Float = 0.865F

///|
const EAG_EYE_AXIS_X : Float = 0.6F

///|
const EAG_EYE_AXIS_Y : Float = 0.17F

///|
const EAG_EYE_AXIS_Z : Float = 0.78F

///|
const EAG_BEAK_LENGTH : Float = 0.21F

///|
// the lids meet at the corners, level with the axis of the eye, and the lower
// lid's margin opens this far below it at the bottom
const EAG_EYE_UNDER : Float = 1.1170F

///|
// how far the upper lid turns from open to shut: open, its margin rests only a
// little above the axis, so the eye is an almond under its brow and not a
// round one, which reads as an owl's
const EAG_EYE_SWEEP : Float = 1.56F

///|
// how far the upper lid's shell reaches back from its margin: shut, it has to
// cover the whole opening up to under the brow
const EAG_EYE_REACH : Float = 2.31F

///|
// the torso in its rest pose: an egg round the x axis, fullest at the breast,
// thinned toward the tail. psi runs round it from the belly (-pi/2) through
// the right flank (0) to the back (pi/2); phi along it from the tail (-pi/2)
// to the breast (pi/2)
fn eag_body_rest(psi : Float, phi : Float) -> Vec3F {
  let cp = s_cos(phi)
  let dx = s_sin(phi)
  let rear = if dx < 0.0F { -dx } else { 0.0F }
  let taper = 1.0F - 0.36F * rear * rear
  s_v(
    -0.1F + 0.44F * (dx + 0.05F * dx * dx),
    0.49F + 0.235F * cp * s_sin(psi) * (taper + 0.05F),
    0.2F * cp * s_cos(psi) * taper,
  )
}

///|
// the point of the x axis behind a ring
fn eag_body_axis(phi : Float) -> Vec3F {
  let dx = s_sin(phi)
  s_v(-0.1F + 0.44F * (dx + 0.05F * dx * dx), 0.49F, 0.0F)
}

///|
// the outward normal of the torso at rest, from its own slope
fn eag_body_normal_rest(psi : Float, phi : Float) -> Vec3F {
  let e = 0.01F
  let here = eag_body_rest(psi, phi)
  let around = vector_sub(
    eag_body_rest(psi + e, phi),
    eag_body_rest(psi - e, phi),
  )
  let along = vector_sub(
    eag_body_rest(psi, phi + e),
    eag_body_rest(psi, phi - e),
  )
  let mut normal = vector_normalize(vector_cross(around, along))
  if s_dot(normal, vector_sub(here, eag_body_axis(phi))) < 0.0F {
    normal = vector_scale(normal, -1.0F)
  }
  normal
}

///|
fn eag_bird_torso(sink : MeshSink, plan : SkinPlan) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for r in 0..<=24 {
    let phi = -1.5707963F + 3.1415927F * Float::from_int(r) / 24.0F
    let ring : Array[Vec3F] = []
    for q in 0..<40 {
      ring.push(
        eag_body_rest(
          -1.5707963F + 6.2831853F * Float::from_int(q) / 40.0F,
          phi,
        ),
      )
    }
    rings.push(ring)
    // a point on the axis, kept clear of the poles so the pole rings keep a side
    let inner = if phi < -1.5208F {
      -1.5208F
    } else if phi > 1.5208F {
      1.5208F
    } else {
      phi
    }
    backs.push(eag_body_axis(inner))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_BODY,
      Float::from_int(j) / 40.0F,
      Float::from_int(i) / 24.0F,
    )
  })
}

///|
// a tube round a spine, its frame off a reference direction clear of the first
// leg, reading one region of the skin: a runs along it, b rounds it
fn eag_tube(
  sink : MeshSink,
  plan : SkinPlan,
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  region : Int32,
  reference~ : Vec3F = s_v(0.0F, 0.0F, 1.0F),
  a_from~ : Float = 0.0F,
  a_to~ : Float = 1.0F,
) -> Unit {
  let (axis_a, axis_b) = s_frames(points, reference)
  let last = points.length() - 1
  s_tube(sink, points, axis_a, axis_b, radii, sides, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      a_from + (a_to - a_from) * Float::from_int(i) / Float::from_int(last),
      Float::from_int(j) / Float::from_int(sides),
    )
  })
}

///|
fn eag_neck_radius(s : Float) -> Float {
  0.118F - 0.02F * s + 0.01F * s_sin(3.1415927F * s)
}

///|
// the neck: thick and short, a shallow S from the chest into the back of the
// head, white from its collar up
fn eag_bird_neck(sink : MeshSink, plan : SkinPlan) -> Unit {
  let spine = s_spline(
    [
      s_v(0.17F, 0.56F, 0.0F),
      s_v(0.25F, 0.66F, 0.0F),
      s_v(0.3F, 0.76F, 0.0F),
      s_v(0.315F, 0.84F, 0.0F),
    ],
    31,
  )
  let picked : Array[Vec3F] = []
  let radii : Array[Float] = []
  for i in 0..<16 {
    picked.push(spine[i * 2])
    radii.push(eag_neck_radius(Float::from_int(i) / 15.0F))
  }
  eag_tube(sink, plan, picked, radii, 18, EAG_SK_NECK)
}

///|
// the head round its centre: psi from the bill (0) through the right cheek
// (pi/2) to the back (pi), phi from the throat to the crown. The back of the
// crown bulges, the crown is flatter than a ball's, a brow stands out above
// each eye, and each eye sits in a shallow socket under its brow
fn eag_head_rest(psi : Float, phi : Float) -> Vec3F {
  let cp = s_cos(phi)
  let dir = s_v(cp * s_cos(psi), s_sin(phi), cp * s_sin(psi))
  let mut r = 1.0F + 0.06F * s_peak(dir, s_v(-0.75F, 0.5F, 0.0F), 2)
  for side in [1.0F, -1.0F] {
    let eye = s_v(EAG_EYE_AXIS_X, EAG_EYE_AXIS_Y, EAG_EYE_AXIS_Z * side)
    // the brow: a heavy ridge set out above and a little forward of the eye
    r = r + 0.15F * s_peak(dir, vector_add(eye, s_v(0.06F, 0.62F, 0.0F)), 2)
    r = r - 0.07F * s_sstep(0.885F, 0.965F, s_dot(dir, eye))
  }
  let dy = if dir.y > 0.0F {
    dir.y * (1.0F - 0.09F * dir.y * dir.y)
  } else {
    dir.y
  }
  s_v(
    EAG_HEAD_X + 0.135F * dir.x * r,
    EAG_HEAD_Y + 0.118F * dy * r,
    0.108F * dir.z * r,
  )
}

///|
fn eag_head_centre() -> Vec3F {
  s_v(EAG_HEAD_X, EAG_HEAD_Y, 0.0F)
}

///|
fn eag_bird_head(sink : MeshSink, plan : SkinPlan) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for r in 0..<=16 {
    let phi = -1.5707963F + 3.1415927F * Float::from_int(r) / 16.0F
    let ring : Array[Vec3F] = []
    for q in 0..<28 {
      ring.push(eag_head_rest(6.2831853F * Float::from_int(q) / 28.0F, phi))
    }
    rings.push(ring)
    backs.push(eag_head_centre())
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_HEAD,
      Float::from_int(j) / 28.0F,
      Float::from_int(i) / 16.0F,
    )
  })
}

///|
// the nape: a row of small white feathers off the lower back of the head,
// lying back and down along the neck, each over the one below it
fn eag_bird_nape(sink : MeshSink, plan : SkinPlan) -> Unit {
  let across = s_v(0.0F, 0.0F, 1.0F)
  let under = s_v(0.3F, -1.0F, 0.0F)
  for k in 0..<7 {
    let spread = Float::from_int(k) - 3.0F
    let psi = 3.1415927F + spread * 0.3F
    let root = eag_head_rest(psi, -0.35F)
    let tip = vector_add(root, s_v(-0.03F, -0.062F, spread * 0.008F))
    let centre = s_lerp(root, tip, 0.5F)
    let half = 0.019F
    let rings : Array[Array[Vec3F]] = [
      [
        vector_sub(root, vector_scale(across, half * 0.6F)),
        root,
        vector_add(root, vector_scale(across, half * 0.6F)),
      ],
      [
        vector_sub(centre, vector_scale(across, half)),
        centre,
        vector_add(centre, vector_scale(across, half)),
      ],
      [tip, tip, tip],
    ]
    let backs = [
      vector_sub(root, under),
      vector_sub(centre, under),
      vector_sub(tip, under),
    ]
    s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_HEAD,
        Float::from_int(j) / 2.0F,
        Float::from_int(i) / 2.0F,
      )
    })
  }
}

///|
// The eye looks out along an axis 52 degrees round from the bill and 10 up,
// under its brow
fn eag_eye_frame(side : Float) -> EyeFrame {
  let rest = s_v(EAG_EYE_AXIS_X, EAG_EYE_AXIS_Y, EAG_EYE_AXIS_Z * side)
  s_eye_frame(
    vector_add(eag_head_centre(), vector_scale(rest, 0.093F)),
    rest,
    s_v(0.0F, 1.0F, 0.0F),
  )
}

///|
// the lower lid's margin at a beta round the eye: an almond from corner to
// corner, widest at the bottom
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
  s_eye_cap(sink, eye, 0.0407F, 1.7453F, 8, 14, fn(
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
    fn(beta : Float) -> Float { eag_eye_lower(beta) + 1.2217F },
    3.1415927F,
    6.2831853F,
    0.0432F,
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
    3.1415927F,
    6.2831853F,
    0.0443F,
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
// the upper mandible's half width and depth along its length
fn eag_beak_half(s : Float) -> Float {
  (0.037F * (1.0F - 0.22F * s) + 0.003F) *
  (1.0F - 0.82F * s_sstep(0.86F, 1.0F, s))
}

///|
fn eag_beak_tall(s : Float) -> Float {
  0.042F * (1.0F - 0.55F * s) + 0.006F
}

///|
// how far the bill's centre line has drooped at s: the hook turns down steeply
// over its last sixth
fn eag_beak_droop(s : Float) -> Float {
  -0.02F * s * s - 0.05F * s_sstep(0.8F, 1.0F, s)
}

///|
fn eag_beak_frame(beak : EagBeak, s : Float) -> (Vec3F, Vec3F) {
  let tangent = vector_normalize(
    vector_add(
      vector_scale(beak.along, 1.0F),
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
// flat underneath, narrowing to a nail that hooks down
fn eag_bird_beak(sink : MeshSink, plan : SkinPlan) -> EagBeak {
  let along = s_v(0.9950F, -0.0998F, 0.0F)
  let head_up = s_v(0.0F, 1.0F, 0.0F)
  let up = vector_normalize(
    vector_sub(head_up, vector_scale(along, s_dot(head_up, along))),
  )
  let beak = EagBeak::{
    base: s_v(0.441F, 0.844F, 0.0F),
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
    let tall = eag_beak_tall(s)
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
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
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
      vector_scale(frame_up, -0.006F),
    )
    let half = 0.9F * eag_beak_half(s) * (1.0F - s_sstep(0.7F, 1.0F, s))
    let deep = 0.026F * (1.0F - 0.7F * s) * (1.0F - s_sstep(0.75F, 1.0F, s))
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
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_JAW,
      Float::from_int(i) / 10.0F,
      Float::from_int(j) / 12.0F,
    )
  })
}

///|
// a feather lying on the torso like a roof tile: it roots at (psi, phi) of the
// torso, runs `reach` down the flank while sweeping `sweep` back toward the
// tail, and lifts off the skin toward its tip. `band` picks its row of the
// wing's rectangle and `tone` shifts where on it the feather starts, so no two
// in a row read alike. Across it has five points, its spine a little proud of
// its edges
fn eag_bird_plume(
  sink : MeshSink,
  plan : SkinPlan,
  psi : Float,
  phi : Float,
  reach : Float,
  sweep : Float,
  half : Float,
  lift : Float,
  band : Int32,
  tone : Float,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<7 {
    let s = Float::from_int(k) / 6.0F
    let here_psi = psi + reach * s
    let here_phi = phi + sweep * s * (0.4F + 0.6F * s)
    let normal = eag_body_normal_rest(here_psi, here_phi)
    let across = vector_normalize(
      vector_sub(
        eag_body_rest(here_psi, here_phi + 0.02F),
        eag_body_rest(here_psi, here_phi - 0.02F),
      ),
    )
    let centre = vector_add(
      eag_body_rest(here_psi, here_phi),
      vector_scale(normal, lift + 0.026F * s * s),
    )
    // fullest a third of the way, then narrowing to a rounded point
    let width = half *
      (0.62F + 0.38F * s_sstep(0.0F, 0.3F, s)) *
      (1.0F - 0.86F * s_sstep(0.5F, 1.0F, s))
    let edge = vector_sub(centre, vector_scale(across, width))
    let near = vector_add(
      vector_sub(centre, vector_scale(across, width * 0.5F)),
      vector_scale(normal, width * 0.16F),
    )
    let spine = vector_add(centre, vector_scale(normal, width * 0.22F))
    let far_mid = vector_add(
      vector_add(centre, vector_scale(across, width * 0.5F)),
      vector_scale(normal, width * 0.16F),
    )
    let far = vector_add(centre, vector_scale(across, width))
    rings.push([edge, near, spine, far_mid, far])
    backs.push(vector_sub(centre, normal))
  }
  s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_WING,
      tone + (1.0F - tone) * Float::from_int(i) / 6.0F,
      (Float::from_int(band) + Float::from_int(j) / 4.0F) / 4.0F,
    )
  })
}

///|
// a flight feather hanging free off the flank: from its root to its tip, a
// little sag on the way, widest two fifths along, a shallow camber across
fn eag_bird_flight(
  sink : MeshSink,
  plan : SkinPlan,
  root : Vec3F,
  tip : Vec3F,
  half : Float,
  outward : Vec3F,
  tone : Float,
) -> Unit {
  let step = vector_sub(tip, root)
  let across = vector_normalize(vector_cross(step, outward))
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for i in 0..<8 {
    let s = Float::from_int(i) / 7.0F
    let centre = vector_add(
      vector_add(root, vector_scale(step, s)),
      s_v(0.0F, -0.014F * s_sin(3.1415927F * s), 0.0F),
    )
    let full = if s < 0.4F {
      0.45F + 0.55F * (s / 0.4F).sqrt()
    } else {
      let u = (s - 0.4F) / 0.6F
      1.0F - 0.9F * u * u
    }
    let width = half * full
    let camber = vector_scale(outward, width * 0.18F)
    let edge = vector_sub(centre, vector_scale(across, width))
    let near = vector_add(
      vector_sub(centre, vector_scale(across, width * 0.5F)),
      camber,
    )
    let spine = vector_add(centre, vector_scale(outward, width * 0.24F))
    let far_mid = vector_add(
      vector_add(centre, vector_scale(across, width * 0.5F)),
      camber,
    )
    let far = vector_add(centre, vector_scale(across, width))
    rings.push([edge, near, spine, far_mid, far])
    backs.push(vector_sub(centre, outward))
  }
  s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      EAG_SK_WING,
      tone + (1.0F - tone) * Float::from_int(i) / 7.0F,
      (3.0F + Float::from_int(j) / 4.0F) / 4.0F,
    )
  })
}

///|
// The folded wing: three rows of feathers shingled down the flank, the longer
// ones sweeping back toward the tail, and eight primaries hanging free under
// them to the tail's tip. Each feather starts a little way along its band of
// the skin, by its own share, so no two in a row read alike
fn eag_bird_wing(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  // the widest line of this flank is psi 0 on the right and pi on the left, so
  // every offset from it has the opposite sign on the left
  let flank = fn(offset : Float) -> Float {
    if side > 0.0F {
      offset
    } else {
      3.1415927F - offset
    }
  }
  let reach = fn(value : Float) -> Float {
    if side > 0.0F {
      value
    } else {
      -value
    }
  }
  let tone = fn(row : Int32, k : Int32) -> Float {
    0.14F * city_hash(Float::from_int(k), Float::from_int(row), 7.0F)
  }
  for k in 0..<7 {
    let f = Float::from_int(k)
    eag_bird_plume(
      sink,
      plan,
      flank(0.8F),
      0.95F - 0.2F * f,
      reach(-0.5F),
      -0.35F,
      0.047F,
      0.019F,
      0,
      tone(0, k),
    )
  }
  for k in 0..<7 {
    let f = Float::from_int(k)
    eag_bird_plume(
      sink,
      plan,
      flank(0.38F),
      0.95F - 0.21F * f,
      reach(-0.76F),
      -0.6F,
      0.058F,
      0.013F,
      1,
      tone(1, k),
    )
  }
  for k in 0..<7 {
    let f = Float::from_int(k)
    eag_bird_plume(
      sink,
      plan,
      flank(-0.04F),
      0.9F - 0.21F * f,
      reach(-1.0F),
      -0.9F,
      0.068F,
      0.007F,
      2,
      tone(2, k),
    )
  }
  let outward = s_v(0.0F, 0.0F, side)
  for k in 0..<8 {
    let f = Float::from_int(k)
    let psi = flank(-0.42F)
    let phi = 0.4F - 0.055F * f
    let root = vector_add(
      eag_body_rest(psi, phi),
      vector_scale(eag_body_normal_rest(psi, phi), 0.01F),
    )
    let length = 0.36F + 0.02F * f
    let slope = 0.3F + 0.05F * f
    eag_bird_flight(
      sink,
      plan,
      root,
      s_v(
        root.x - length * s_cos(slope),
        root.y - length * s_sin(slope),
        root.z + side * 0.03F,
      ),
      0.034F,
      outward,
      tone(3, k),
    )
  }
}

///|
// a rounded fan of nine white feathers off the tail
fn eag_bird_tail(sink : MeshSink, plan : SkinPlan) -> Unit {
  let lift = s_v(0.0F, 1.0F, 0.0F)
  for k in 0..<9 {
    let spread = Float::from_int(k) - 4.0F
    let root = eag_body_rest(1.5707963F + spread * 0.2F, -1.3F)
    let reach = 0.3F - 0.012F * s_abs(spread)
    let step = s_v(-1.0F, -0.2F - 0.02F * spread * spread, spread * 0.16F)
    let fan = spread / 4.0F * 1.1F
    let across = s_v(0.0F, s_sin(fan), s_cos(fan))
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for i in 0..<5 {
      let s = Float::from_int(i) / 4.0F
      let centre = vector_add(root, vector_scale(step, reach * s))
      let s2 = s * s
      let half = 0.032F * (1.0F - 0.35F * s2 * s2)
      rings.push([
        vector_sub(centre, vector_scale(across, half)),
        centre,
        vector_add(centre, vector_scale(across, half)),
      ])
      backs.push(vector_sub(centre, lift))
    }
    s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_TAIL,
        Float::from_int(i) / 4.0F,
        Float::from_int(j) / 2.0F,
      )
    })
  }
}

///|
// a leg: the feathered trouser, the scaled tarsus, and a foot of three toes
// forward and one back, a talon curled down from each. The toes fold over the
// top of the branch
fn eag_bird_leg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let z = 0.088F * side
  let trouser : Array[Vec3F] = []
  let trouser_radii : Array[Float] = []
  for i in 0..<6 {
    let s = Float::from_int(i) / 5.0F
    trouser.push(s_v(0.0F + 0.02F * s, 0.34F - 0.17F * s, z))
    trouser_radii.push(0.072F * (1.0F - 0.42F * s) + 0.004F)
  }
  eag_tube(sink, plan, trouser, trouser_radii, 14, EAG_SK_LEG)
  let tarsus : Array[Vec3F] = []
  let tarsus_radii : Array[Float] = []
  for i in 0..<5 {
    let s = Float::from_int(i) / 4.0F
    tarsus.push(s_v(0.02F + 0.01F * s, 0.2F - 0.165F * s, z))
    tarsus_radii.push(0.021F + 0.002F * s_sin(3.1415927F * s))
  }
  eag_tube(sink, plan, tarsus, tarsus_radii, 10, EAG_SK_TARSUS)
  s_ball(
    sink,
    s_v(0.03F, 0.035F, z),
    s_v(0.024F, 0.02F, 0.026F),
    s_rot_identity(),
    10,
    5,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        EAG_SK_TARSUS,
        Float::from_int(j) / 10.0F,
        Float::from_int(i) / 5.0F,
      )
    },
  )
  for turn in [-0.5F, 0.0F, 0.5F, 3.1415927F] {
    let foot = s_v(0.03F, 0.035F, z)
    let back = turn > 3.0F
    let length = if back { 0.062F } else { 0.088F }
    let toe = fn(share : Float, drop : Float) -> Vec3F {
      s_v(
        foot.x + s_cos(turn) * length * share,
        foot.y - drop,
        foot.z + s_sin(turn) * length * share,
      )
    }
    let toe_spine : Array[Vec3F] = [
      toe(0.0F, 0.0F),
      toe(0.35F, 0.002F),
      toe(0.65F, 0.014F),
      toe(0.88F, 0.034F),
      toe(1.0F, 0.058F),
    ]
    // the frame's reference is picked so the sole is a quarter of the way
    // round, whichever way the toe runs
    let facing = if back {
      s_v(0.0F, 0.0F, -1.0F)
    } else {
      s_v(0.0F, 0.0F, 1.0F)
    }
    eag_tube(
      sink,
      plan,
      toe_spine,
      [0.0135F, 0.0125F, 0.0115F, 0.0105F, 0.009F],
      8,
      EAG_SK_FOOT,
      reference=facing,
    )
    let end = toe(1.0F, 0.058F)
    let claw : Array[Vec3F] = [
      end,
      s_v(
        end.x + s_cos(turn) * 0.014F,
        end.y - 0.012F,
        end.z + s_sin(turn) * 0.014F,
      ),
      s_v(
        end.x + s_cos(turn) * 0.016F,
        end.y - 0.032F,
        end.z + s_sin(turn) * 0.016F,
      ),
    ]
    eag_tube(
      sink,
      plan,
      claw,
      [0.0082F, 0.0055F, 0.0014F],
      7,
      EAG_SK_TALON,
      reference=facing,
    )
  }
}

///|
// Veðrfölnir between the eagle's eyes, facing the way it does: a small hawk in
// a blue-grey coat with a pale head, its tail over the eagle's nape
fn eag_hawk(sink : MeshSink, plan : SkinPlan) -> Unit {
  s_ball(
    sink,
    s_v(0.3F, 1.004F, 0.0F),
    s_v(0.052F, 0.034F, 0.03F),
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
    s_v(0.352F, 1.04F, 0.0F),
    s_v(0.024F, 0.023F, 0.021F),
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
  eag_tube(
    sink,
    plan,
    [
      s_v(0.372F, 1.04F, 0.0F),
      s_v(0.386F, 1.037F, 0.0F),
      s_v(0.397F, 1.032F, 0.0F),
    ],
    [0.0068F, 0.0046F, 0.0008F],
    6,
    EAG_SK_RAMP,
    a_from=0.1F,
    a_to=0.1F,
  )
  let across = s_v(0.0F, 0.0F, 1.0F)
  let under = s_v(0.0F, -1.0F, 0.0F)
  for k in 0..<5 {
    let spread = Float::from_int(k) - 2.0F
    let root = s_v(0.262F, 1.004F, spread * 0.011F)
    let tip = s_v(0.19F, 0.982F, spread * 0.022F)
    let centre = s_lerp(root, tip, 0.5F)
    let half = 0.013F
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
  for side in [1.0F, -1.0F] {
    eag_tube(
      sink,
      plan,
      [
        s_v(0.33F, 1.004F, side * 0.028F),
        s_v(0.29F, 1.0F, side * 0.033F),
        s_v(0.252F, 0.99F, side * 0.028F),
      ],
      [0.006F, 0.0055F, 0.0035F],
      6,
      EAG_SK_HAWK,
      a_from=0.5F,
      a_to=1.0F,
    )
  }
}

///|
fn eag_bird_write(sink : MeshSink, plan : SkinPlan) -> Unit {
  eag_bird_torso(sink, plan)
  eag_bird_neck(sink, plan)
  eag_bird_head(sink, plan)
  eag_bird_nape(sink, plan)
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
