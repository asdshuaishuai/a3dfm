///|
// The torso, neck, head, eyes, beak and pouch of the pelican, in the rest pose
// each and moved by the pose. Every part reads its own rectangle of the skin.

const PEL_HEAD_X : Float = 0.40F

///|
const PEL_HEAD_Y : Float = 2.06F

///|
const PEL_EYE_AXIS_X : Float = 0.524F

///|
const PEL_EYE_AXIS_Y : Float = 0.156F

///|
const PEL_EYE_AXIS_Z : Float = 0.838F

///|
const PEL_BEAK_LENGTH : Float = 0.74F

///|
// the torso in its rest pose: an egg round the x axis, thinner toward the
// tail. psi runs round it from the belly (-pi/2) through the right flank (0)
// to the back (pi/2); phi along it from the tail (-pi/2) to the chest (pi/2).
fn pel_body_rest(psi : Float, phi : Float) -> Vec3F {
  let cp = s_cos(phi)
  let dx = s_sin(phi)
  let rear = if dx < 0.0F { -dx } else { 0.0F }
  let taper = 1.0F - 0.30F * rear * rear
  s_v(
    -0.13F + 0.52F * (dx + 0.05F * dx * dx),
    1.30F + 0.40F * cp * s_sin(psi) * (taper + 0.04F),
    0.35F * cp * s_cos(psi) * taper,
  )
}

///|
// the outward normal of the torso at rest, from its own slope
fn pel_body_normal_rest(psi : Float, phi : Float) -> Vec3F {
  let e = 0.01F
  let here = pel_body_rest(psi, phi)
  let around = vector_sub(
    pel_body_rest(psi + e, phi),
    pel_body_rest(psi - e, phi),
  )
  let along = vector_sub(
    pel_body_rest(psi, phi + e),
    pel_body_rest(psi, phi - e),
  )
  let mut normal = vector_normalize(vector_cross(around, along))
  let dx = s_sin(phi)
  let axis = s_v(-0.13F + 0.52F * (dx + 0.05F * dx * dx), 1.30F, 0.0F)
  if s_dot(normal, vector_sub(here, axis)) < 0.0F {
    normal = vector_scale(normal, -1.0F)
  }
  normal
}

///|
fn pel_bird_torso(sink : MeshSink, pose : PelPose) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for r in 0..<=24 {
    let phi = -1.5707963F + 3.1415927F * Float::from_int(r) / 24.0F
    let ring : Array[Vec3F] = []
    for q in 0..<40 {
      ring.push(
        pel_pose_place(
          pose,
          pel_body_rest(
            -1.5707963F + 6.2831853F * Float::from_int(q) / 40.0F,
            phi,
          ),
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
    let dx = s_sin(inner)
    backs.push(
      pel_pose_place(
        pose,
        s_v(-0.13F + 0.52F * (dx + 0.05F * dx * dx), 1.30F, 0.0F),
      ),
    )
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_BODY,
      Float::from_int(j) / 40.0F,
      Float::from_int(i) / 24.0F,
    )
  })
}

///|
priv struct PelNeck {
  spine : Array[Vec3F]
  axis_a : Array[Vec3F]
  axis_b : Array[Vec3F]
  radii : Array[Float]
}

///|
// the weight each neck control point gives the head, from the chest to the
// head itself: the fifth is the head's attachment
fn pel_neck_weights() -> Array[Float] {
  [0.0F, 0.08F, 0.28F, 0.6F, 1.0F]
}

///|
// the neck's frames in the pose, before anything is written: a thick S from
// the chest into the back of the head, its control points following the head
// with a rising weight
fn pel_neck_frames(pose : PelPose) -> PelNeck {
  let neck_rest = [
    s_v(0.19F, 1.50F, 0.0F),
    s_v(0.29F, 1.66F, 0.0F),
    s_v(0.365F, 1.81F, 0.0F),
    s_v(0.395F, 1.95F, 0.0F),
  ]
  let weights = pel_neck_weights()
  let control : Array[Vec3F] = []
  for i in 0..<4 {
    let rest = neck_rest[i]
    control.push(
      s_lerp(pel_pose_place(pose, rest), pel_pose_head(pose, rest), weights[i]),
    )
  }
  control.push(pel_pose_head(pose, s_v(0.37F, 2.00F, 0.0F)))
  let spine = s_spline(control, 31)
  let (axis_a, axis_b) = s_frames(spine, s_v(1.0F, 0.0F, 0.0F))
  let picked : Array[Vec3F] = []
  let picked_a : Array[Vec3F] = []
  let picked_b : Array[Vec3F] = []
  let radii : Array[Float] = []
  for i in 0..<16 {
    let at = i * 2
    let s = Float::from_int(i) / 15.0F
    picked.push(spine[at])
    picked_a.push(axis_a[at])
    picked_b.push(axis_b[at])
    radii.push(pel_neck_radius(s))
  }
  PelNeck::{ spine: picked, axis_a: picked_a, axis_b: picked_b, radii, }
}

///|
fn pel_bird_neck(sink : MeshSink, pose : PelPose) -> PelNeck {
  let neck = pel_neck_frames(pose)
  pel_sink_tube(
    sink,
    neck.spine,
    neck.axis_a,
    neck.axis_b,
    neck.radii,
    18,
    PEL_SK_NECK,
    false,
  )
  neck
}

///|
fn pel_neck_radius(s : Float) -> Float {
  0.170F - 0.048F * s + 0.012F * s_sin(3.1415927F * s)
}

///|
// the head in its rest pose round its centre: psi from the beak (0) through
// the right cheek (pi/2) to the back (pi), phi from the throat to the crown.
// The back of the crown bulges and each eye sits in a shallow socket.
fn pel_head_rest(psi : Float, phi : Float) -> Vec3F {
  let cp = s_cos(phi)
  let dir = s_v(cp * s_cos(psi), s_sin(phi), cp * s_sin(psi))
  let mut r = 1.0F + 0.07F * s_peak(dir, s_v(-0.8F, 0.45F, 0.0F), 2)
  for side in [1.0F, -1.0F] {
    r = r -
      0.07F *
      s_sstep(
        0.895F,
        0.972F,
        s_dot(dir, s_v(PEL_EYE_AXIS_X, PEL_EYE_AXIS_Y, PEL_EYE_AXIS_Z * side)),
      )
  }
  s_v(
    PEL_HEAD_X + 0.186F * dir.x * r,
    PEL_HEAD_Y + 0.170F * dir.y * r,
    0.158F * dir.z * r,
  )
}

///|
fn pel_head_centre_rest() -> Vec3F {
  s_v(PEL_HEAD_X, PEL_HEAD_Y, 0.0F)
}

///|
fn pel_bird_head(sink : MeshSink, pose : PelPose) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for r in 0..<=16 {
    let phi = -1.5707963F + 3.1415927F * Float::from_int(r) / 16.0F
    let ring : Array[Vec3F] = []
    for q in 0..<28 {
      ring.push(
        pel_pose_head(
          pose,
          pel_head_rest(6.2831853F * Float::from_int(q) / 28.0F, phi),
        ),
      )
    }
    rings.push(ring)
    backs.push(pel_pose_head(pose, pel_head_centre_rest()))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_HEAD,
      Float::from_int(j) / 28.0F,
      Float::from_int(i) / 16.0F,
    )
  })
}

///|
priv struct PelEye {
  centre : Vec3F
  axis : Vec3F
  up : Vec3F
  right : Vec3F
}

///|
// The eye looks out along an axis 58 degrees round from the beak and 9 up.
fn pel_bird_eye_frame(pose : PelPose, side : Float) -> PelEye {
  let rest = s_v(PEL_EYE_AXIS_X, PEL_EYE_AXIS_Y, PEL_EYE_AXIS_Z * side)
  let axis = vector_normalize(pel_pose_head_dir(pose, rest))
  let head_up = pel_pose_head_dir(pose, s_v(0.0F, 1.0F, 0.0F))
  let up = vector_normalize(
    vector_sub(head_up, vector_scale(axis, s_dot(head_up, axis))),
  )
  PelEye::{
    centre: pel_pose_head(
      pose,
      vector_add(pel_head_centre_rest(), vector_scale(rest, 0.128F)),
    ),
    axis,
    up,
    right: vector_normalize(vector_cross(up, axis)),
  }
}

///|
// a cap of the eyeball round its axis, the iris painted round that axis
fn pel_bird_eyeball(sink : MeshSink, eye : PelEye) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let shape : Array[(Float, Float)] = []
  for k in 0..<=8 {
    let alpha = 1.7453F * Float::from_int(k) / 8.0F
    let ring : Array[Vec3F] = []
    for q in 0..<14 {
      let beta = 6.2831853F * Float::from_int(q) / 14.0F
      let dir = pel_eye_dir(eye, alpha, beta)
      ring.push(vector_add(eye.centre, vector_scale(dir, 0.056F)))
      shape.push((alpha, beta))
    }
    rings.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    let (alpha, beta) = shape[i * 14 + j]
    pel_skin_uv(
      PEL_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
}

///|
// a direction round the eye's axis: beta runs from the beak side (0) over the
// top (pi/2) to the back (pi) and under (3pi/2)
fn pel_eye_dir(eye : PelEye, alpha : Float, beta : Float) -> Vec3F {
  vector_add(
    vector_scale(eye.axis, s_cos(alpha)),
    vector_add(
      vector_scale(eye.right, s_cos(beta) * s_sin(alpha)),
      vector_scale(eye.up, s_sin(beta) * s_sin(alpha)),
    ),
  )
}

///|
// the lids meet at the corners, level with the axis of the eye: the polar
// angle of a margin at a corner, and how far the lower lid's margin opens
// below the axis at the bottom
const PEL_EYE_CORNER : Float = 1.5010F

///|
const PEL_EYE_UNDER : Float = 1.1170F

///|
// how far the upper lid turns from open to shut: it opens as far above the
// axis as the lower lid's margin lies below it, a little more in the middle
const PEL_EYE_SWEEP : Float = 2.0595F

///|
// how far the upper lid's shell reaches back from its margin: shut, it has to
// cover the whole opening up to under the brow, a quarter radian past where
// its margin comes to rest when the eye is open
const PEL_EYE_REACH : Float = 2.31F

///|
// the lower lid's margin at a beta round the eye: an almond from corner to
// corner, widest at the bottom
fn pel_eye_lower(beta : Float) -> Float {
  let sine = s_sin(beta)
  PEL_EYE_CORNER + (PEL_EYE_UNDER - PEL_EYE_CORNER) * sine * sine
}

///|
// a point of a sphere round the eye's centre at a polar angle from its axis
// and an azimuth beta round it
fn pel_eye_point(
  eye : PelEye,
  polar : Float,
  beta : Float,
  radius : Float,
) -> Vec3F {
  vector_add(eye.centre, vector_scale(pel_eye_dir(eye, polar, beta), radius))
}

///|
// the texture of a lid's rows: its margin is the margin colour whole, the next
// row half of it and the rest lid. A sample on the edge between two ramp rows
// blends them, so the margin reads the middle of the margin's own row
fn pel_lid_row_uv(j : Int32) -> (Float, Float) {
  if j == 0 {
    pel_skin_ramp_uv(PEL_SK_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    pel_skin_ramp_uv(PEL_SK_RAMP_LID, 1.0F)
  } else {
    pel_skin_ramp_uv(PEL_SK_RAMP_LID, 0.5F)
  }
}

///|
// A lid is a band of a sphere a little larger than the eyeball (0.0595
// against 0.056), from its margin, the polar angle `margin` gives at each
// beta, back under the skin to `outer`. The dark edge sits on the margin
fn pel_eye_lid(
  sink : MeshSink,
  eye : PelEye,
  margin : (Float) -> Float,
  outer : (Float) -> Float,
  beta_from : Float,
  beta_to : Float,
) -> Unit {
  let steps = 10
  let across = 6
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for q in 0..<=steps {
    let beta = beta_from +
      (beta_to - beta_from) * Float::from_int(q) / Float::from_int(steps)
    let from = margin(beta)
    let to = outer(beta)
    let ring : Array[Vec3F] = []
    for k in 0..<=across {
      // dense near the margin, where the dark edge is
      let square = Float::from_int(k) / Float::from_int(across)
      ring.push(
        pel_eye_point(eye, from + (to - from) * square * square, beta, 0.0595F),
      )
    }
    rings.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, rings, backs, false, fn(_i : Int32, j : Int32) {
    pel_lid_row_uv(j)
  })
}

///|
// The upper lid is a rigid shell that turns about the line from corner to
// corner. Shut, it lies over the whole opening, from the lower lid's margin up
// to under the brow: each of its rows sets out from a point of that margin and
// follows the circle the turn carries it along. Open, the same shell has
// turned up by the sweep: its margin is the lower lid's margin come back up
// over the eye, an almond again, and the rest of it is under the brow. One
// bone turns it, so it never widens or folds however far it has come. It
// rides a little outside the lower lid, so shut, its dark edge lies over that
// lid's margin: the seam of a shut eye
fn pel_eye_shell(sink : MeshSink, eye : PelEye, lid : Float) -> Unit {
  let steps = 10
  let across = 6
  let turn = PEL_EYE_SWEEP * (1.0F - lid)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for q in 0..<=steps {
    let beta = 3.1415927F +
      3.1415927F * Float::from_int(q) / Float::from_int(steps)
    let margin = pel_eye_dir(eye, pel_eye_lower(beta), beta)
    let ring : Array[Vec3F] = []
    for k in 0..<=across {
      // dense near the margin, where the dark edge is
      let square = Float::from_int(k) / Float::from_int(across)
      // over the opening and on under the brow: the way the shell turns to open
      let direction = pel_rot_vec(
        eye.right,
        margin,
        -(PEL_EYE_REACH * square * square + turn),
      )
      ring.push(vector_add(eye.centre, vector_scale(direction, 0.0610F)))
    }
    rings.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, rings, backs, false, fn(_i : Int32, j : Int32) {
    pel_lid_row_uv(j)
  })
}

///|
// The lids meet at the corners, level with the axis of the eye, and the lower
// one opens 64 degrees below it. The upper lid's margin opens 54 degrees above
// the axis in the middle, and when the bird blinks the shell comes down over
// the whole eye and its dark edge comes to rest on the lower lid's margin
fn pel_bird_eye(sink : MeshSink, pose : PelPose, side : Float) -> Unit {
  let eye = pel_bird_eye_frame(pose, side)
  pel_bird_eyeball(sink, eye)
  pel_eye_lid(
    sink,
    eye,
    pel_eye_lower,
    fn(beta : Float) -> Float { pel_eye_lower(beta) + 1.2217F },
    3.1415927F,
    6.2831853F,
  )
  pel_eye_shell(sink, eye, pose.lid)
}

///|
priv struct PelBeak {
  base : Vec3F
  along : Vec3F
  up : Vec3F
  side : Vec3F
}

///|
// the upper mandible's half width and height along its length
fn pel_beak_half(s : Float) -> Float {
  (0.060F * (1.0F - 0.30F * s) + 0.003F) *
  (1.0F - 0.72F * s_sstep(0.90F, 1.0F, s))
}

///|
fn pel_beak_tall(s : Float) -> Float {
  0.040F * (1.0F - 0.66F * s) + 0.005F
}

///|
// how far the beak's centre line has drooped at s
fn pel_beak_droop(s : Float) -> Float {
  -0.05F * s * s - 0.035F * s_sstep(0.90F, 1.0F, s)
}

///|
fn pel_beak_frame(beak : PelBeak, s : Float) -> (Vec3F, Vec3F) {
  // the line leans further down toward the hooked tip
  let tangent = vector_normalize(
    vector_add(
      vector_scale(beak.along, 1.0F),
      vector_scale(beak.up, -0.12F * s - 1.0F * s_sstep(0.90F, 1.0F, s)),
    ),
  )
  let up = vector_normalize(
    vector_sub(beak.up, vector_scale(tangent, s_dot(beak.up, tangent))),
  )
  (tangent, up)
}

///|
fn pel_beak_centre(beak : PelBeak, s : Float) -> Vec3F {
  vector_add(
    vector_add(beak.base, vector_scale(beak.along, PEL_BEAK_LENGTH * s)),
    vector_scale(beak.up, pel_beak_droop(s)),
  )
}

///|
// a long flat upper mandible with a ridge on top and a hooked nail, hanging
// off the front of the head
fn pel_bird_beak(sink : MeshSink, pose : PelPose) -> PelBeak {
  let along = pel_pose_head_dir(pose, s_v(0.9950F, -0.0998F, 0.0F))
  let head_up = pel_pose_head_dir(pose, s_v(0.0F, 1.0F, 0.0F))
  let up = vector_normalize(
    vector_sub(head_up, vector_scale(along, s_dot(head_up, along))),
  )
  let beak = PelBeak::{
    base: pel_pose_head(pose, s_v(0.552F, 2.030F, 0.0F)),
    along,
    up,
    side: vector_normalize(vector_cross(along, up)),
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=28 {
    let s = Float::from_int(k) / 28.0F
    let (_, frame_up) = pel_beak_frame(beak, s)
    let centre = pel_beak_centre(beak, s)
    let tall = pel_beak_tall(s)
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
            vector_scale(beak.side, pel_beak_half(s) * s_sin(theta)),
            vector_scale(frame_up, rise),
          ),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_BEAK,
      Float::from_int(i) / 28.0F,
      Float::from_int(j) / 14.0F,
    )
  })
  beak
}

///|
// v turned about a unit axis by an angle, Rodrigues' form
fn pel_rot_vec(axis : Vec3F, v : Vec3F, angle : Float) -> Vec3F {
  let c = s_cos(angle)
  let s = s_sin(angle)
  vector_add(
    vector_add(vector_scale(v, c), vector_scale(vector_cross(axis, v), s)),
    vector_scale(axis, s_dot(axis, v) * (1.0F - c)),
  )
}

///|
// how far the pouch hangs below the beak along its length: full a third of the
// way from the throat, then a straight taper to the tip
fn pel_pouch_sag(t : Float) -> Float {
  if t < 0.34F {
    0.32F * (t / 0.34F).sqrt()
  } else {
    let u = (t - 0.34F) / 0.66F
    0.32F * (1.0F - u * u.sqrt())
  }
}

///|
// The pouch is a bag whose two top edges are the beak's lower edges; it starts
// under the throat and hangs deepest a third of the way along. An open jaw
// swings its front down about the beak's root and the bag stretches after it.
fn pel_bird_pouch(sink : MeshSink, pose : PelPose, beak : PelBeak) -> Unit {
  let throat = pel_pose_head(pose, s_v(0.42F, 1.925F, 0.0F))
  let bag : Array[Array[Vec3F]] = []
  let roof : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let jaw = 0.5F * pose.jaw
  for k in 0..<=32 {
    let t = Float::from_int(k) / 32.0F
    let (_, frame_up) = pel_beak_frame(beak, s_sstep(0.16F, 1.0F, t))
    let top = if t < 0.16F {
      let u = s_sstep(0.0F, 1.0F, t / 0.16F)
      s_lerp(throat, pel_beak_centre(beak, 0.0F), u)
    } else {
      let s = (t - 0.16F) / 0.84F
      vector_sub(
        pel_beak_centre(beak, s),
        vector_scale(pel_beak_frame(beak, s).1, 0.22F * pel_beak_tall(s)),
      )
    }
    let half = if t < 0.16F {
      0.100F + (pel_beak_half(0.0F) - 0.100F) * s_sstep(0.0F, 1.0F, t / 0.16F)
    } else {
      pel_beak_half((t - 0.16F) / 0.84F)
    }
    // fullest a third of the way along, then tapering to the tip
    let sag = pel_pouch_sag(t) * pose.pouch
    let ring : Array[Vec3F] = []
    let lip : Array[Vec3F] = []
    for j in 0..<13 {
      let alpha = 3.1415927F * Float::from_int(j) / 12.0F
      let raw_down = s_sin(alpha)
      let down = if raw_down < 0.0F { 0.0F } else { raw_down }
      let point = vector_sub(
        vector_sub(top, vector_scale(beak.side, half * s_cos(alpha))),
        vector_scale(frame_up, sag * down + 0.004F * (1.0F - down)),
      )
      // the front of the lower jaw swings down about the beak's root
      let swing = jaw * s_sstep(0.12F, 0.4F, t)
      let turned = vector_add(
        beak.base,
        pel_rot_vec(beak.side, vector_sub(point, beak.base), -swing),
      )
      ring.push(turned)
      if j == 0 || j == 12 {
        lip.push(turned)
      }
    }
    bag.push(ring)
    backs.push(vector_add(top, vector_scale(frame_up, 0.05F)))
    roof.push([lip[0], top, lip[1]])
  }
  s_loft(sink, bag, backs, false, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_POUCH,
      Float::from_int(i) / 32.0F,
      Float::from_int(j) / 12.0F,
    )
  })
  // the floor of the mouth, seen only when the jaw opens
  let under : Array[Vec3F] = []
  for point in backs {
    under.push(point)
  }
  // the floor of the mouth reads the glow patch: throat to tip along, lip to lip across
  let rows = roof.length()
  s_loft(sink, roof, under, false, fn(i : Int32, j : Int32) {
    pel_skin_mouth_uv(
      Float::from_int(i) / Float::from_int(rows - 1),
      Float::from_int(j) / 2.0F,
    )
  })
}

///|
// a soft crest: four short feathers in the plane of the profile, from the
// crown down the back of the head, the lowest the longest, all swept back
fn pel_bird_crest(sink : MeshSink, pose : PelPose) -> Unit {
  for k in 0..<4 {
    let f = Float::from_int(k)
    let root = s_v(
      PEL_HEAD_X - 0.176F + 0.010F * f,
      PEL_HEAD_Y + 0.090F - 0.036F * f,
      (f - 1.5F) * 0.012F,
    )
    let reach = s_v(-0.070F - 0.016F * f, 0.026F - 0.030F * f, 0.0F)
    let across = vector_normalize(vector_cross(reach, s_v(0.0F, 0.0F, 1.0F)))
    let face = pel_pose_head_dir(pose, s_v(0.0F, 0.0F, 1.0F))
    // a closed lenticular section, thin across: both cheeks of the blade have
    // their own outward normal
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for i in 0..<4 {
      let s = Float::from_int(i) / 3.0F
      let centre = pel_pose_head(pose, vector_add(root, vector_scale(reach, s)))
      let wide = pel_pose_head_dir(pose, across)
      let taper = 1.0F - 0.75F * s * s * s
      let half = 0.021F * taper
      let thick = 0.007F * taper
      rings.push([
        vector_sub(centre, vector_scale(wide, half)),
        vector_add(centre, vector_scale(face, thick)),
        vector_add(centre, vector_scale(wide, half)),
        vector_sub(centre, vector_scale(face, thick)),
      ])
      backs.push(centre)
    }
    s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
      pel_skin_uv(
        PEL_SK_HEAD,
        0.40F + 0.20F * Float::from_int(i) / 3.0F,
        0.25F * Float::from_int(j),
      )
    })
  }
}

///|
// the pieces of the bird in the order their vertices are written: the torso
// is 0 and each piece that follows is one more, the right eye before the left
// and the right wing and leg before the left; 14 is the end of the mesh
const PEL_PIECES : Int32 = 14

///|
// The whole bird, in one pass over the parts. The order is the order of the
// vertices, which never changes: the skeleton is bound to that order.
fn pel_bird_write(sink : MeshSink, tick : Int32) -> Unit {
  pel_bird_walk(sink, tick, fn(_piece : Int32, _start : Int32) -> Unit { () })
}

///|
// the same pass, telling `mark` where in the vertex order each piece begins
fn pel_bird_walk(
  sink : MeshSink,
  tick : Int32,
  mark : (Int32, Int32) -> Unit,
) -> Unit {
  let pose = pel_bird_pose(tick)
  mark(0, sink.cursor / 8)
  pel_bird_torso(sink, pose)
  mark(1, sink.cursor / 8)
  let neck = pel_bird_neck(sink, pose)
  mark(2, sink.cursor / 8)
  pel_bird_head(sink, pose)
  mark(3, sink.cursor / 8)
  pel_bird_crest(sink, pose)
  for side in [1.0F, -1.0F] {
    mark(if side > 0.0F { 4 } else { 5 }, sink.cursor / 8)
    pel_bird_eye(sink, pose, side)
  }
  mark(6, sink.cursor / 8)
  let beak = pel_bird_beak(sink, pose)
  mark(7, sink.cursor / 8)
  pel_bird_pouch(sink, pose, beak)
  mark(8, sink.cursor / 8)
  pel_bird_scarf(sink, pose, neck)
  mark(9, sink.cursor / 8)
  pel_bird_tail(sink, pose)
  for side in [1.0F, -1.0F] {
    mark(if side > 0.0F { 10 } else { 12 }, sink.cursor / 8)
    pel_bird_wing(sink, pose, side)
    mark(if side > 0.0F { 11 } else { 13 }, sink.cursor / 8)
    pel_bird_leg(sink, pose, side)
  }
  mark(PEL_PIECES, sink.cursor / 8)
}
