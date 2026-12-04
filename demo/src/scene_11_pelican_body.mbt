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
// the neck is a thick S from the chest into the back of the head; its control
// points follow the head with a rising weight
fn pel_bird_neck(sink : MeshSink, pose : PelPose) -> PelNeck {
  let neck_rest = [
    s_v(0.19F, 1.50F, 0.0F),
    s_v(0.29F, 1.66F, 0.0F),
    s_v(0.365F, 1.81F, 0.0F),
    s_v(0.395F, 1.95F, 0.0F),
  ]
  let weights = [0.0F, 0.08F, 0.28F, 0.6F]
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
  pel_sink_tube(sink, picked, picked_a, picked_b, radii, 18, PEL_SK_NECK, false)
  PelNeck::{ spine: picked, axis_a: picked_a, axis_b: picked_b, radii, }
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
// An eyelid is a band of a sphere a little larger than the eyeball, from its
// margin (the polar angle `margin` gives at each beta) back under the skin to
// `outer`. The band is two strips that meet on the eyeball's pole: the one
// over the pole always runs from the pole back to `outer`, and the flap under
// it runs from the margin to the pole while the margin has crossed the pole
// (a sliver of a hair's width until then, because the vertex count is fixed).
// One strip bent through the pole would twist where it crosses.
fn pel_eye_lid(
  sink : MeshSink,
  eye : PelEye,
  margin : (Float) -> Float,
  outer : (Float) -> Float,
  beta_from : Float,
  beta_to : Float,
  flap~ : Bool = true,
) -> Unit {
  let steps = 10
  let across = 6
  let beta_at = fn(i : Int32) -> Float {
    beta_from +
    (beta_to - beta_from) * Float::from_int(i) / Float::from_int(steps)
  }
  // the dark edge sits on the margin alone: on the flap while the margin is
  // under the pole, on the strip over it while the margin is above
  let edge = fn(i : Int32, j : Int32, under : Bool) -> (Float, Float) {
    let crossed = margin(beta_at(i)) < 0.0F
    let dark = if under { crossed } else { !crossed }
    let travel = if dark {
      1.0F - s_sstep(0.0F, 0.2F, Float::from_int(j) / Float::from_int(across))
    } else {
      0.0F
    }
    pel_skin_ramp_uv(PEL_SK_RAMP_LID, travel)
  }
  let lower : Array[Array[Vec3F]] = []
  let upper : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for q in 0..<=steps {
    let beta = beta_at(q)
    let from = margin(beta)
    let to = outer(beta)
    let pivot = if from < 0.0F { from - 0.0005F } else { -0.0005F }
    let start = if from > 0.0F { from } else { 0.0F }
    let low : Array[Vec3F] = []
    let high : Array[Vec3F] = []
    for k in 0..<=across {
      let f = Float::from_int(k) / Float::from_int(across)
      // dense near the margin, where the dark edge is
      let square = f * f
      low.push(
        vector_add(
          eye.centre,
          vector_scale(pel_eye_dir(eye, pivot * (1.0F - square), beta), 0.0595F),
        ),
      )
      high.push(
        vector_add(
          eye.centre,
          vector_scale(
            pel_eye_dir(eye, start + (to - start) * square, beta),
            0.0595F,
          ),
        ),
      )
    }
    lower.push(low)
    upper.push(high)
    backs.push(eye.centre)
  }
  if flap {
    s_loft(sink, lower, backs, false, fn(i : Int32, j : Int32) {
      edge(i, j, true)
    })
  }
  s_loft(sink, upper, backs, false, fn(i : Int32, j : Int32) {
    edge(i, j, false)
  })
}

///|
// The lids meet at the corners, level with the axis of the eye, and open 54
// degrees above it and 64 below. The upper one comes down over the whole eye
// when the bird blinks: its edge is an almond while open and, shut, lies on
// the lower lid's margin, so the band covers everything the lower lid leaves
// open. Its outer edge stays under the skin, so the band widens as it closes
// instead of sliding across the eyeball.
fn pel_bird_eye(sink : MeshSink, pose : PelPose, side : Float) -> Unit {
  let eye = pel_bird_eye_frame(pose, side)
  pel_bird_eyeball(sink, eye)
  let corner = 1.5010F
  let under = 1.1170F
  let lid = pose.lid
  let open = fn(beta : Float) -> Float {
    let sine = s_sin(beta)
    corner - (corner - 0.9425F) * sine * sine
  }
  let low = fn(beta : Float) -> Float {
    let sine = s_sin(beta)
    corner + (under - corner) * sine * sine
  }
  let shut = fn(beta : Float) -> Float { -low(beta) }
  // The seam reads as one curve from corner to corner all through the blink:
  // in the middle it travels with the lid, while its ends stay at the corners
  // until the lid is more than half down and then hand over to the corners of
  // the shut seam, which lie on the other side of the pole.
  let stick = fn(beta : Float) -> Float {
    let edge = 1.0F - s_sin(beta)
    edge * edge
  }
  let hand = s_sstep(0.4F, 0.6F, lid)
  let seam = fn(beta : Float) -> Float {
    let near = stick(beta)
    let travel = lid * (1.0F - near) + hand * near
    open(beta) * (1.0F - travel) + shut(beta) * travel
  }
  pel_eye_lid(
    sink,
    eye,
    seam,
    fn(beta : Float) -> Float { open(beta) + 1.2217F },
    0.0F,
    3.1415927F,
  )
  pel_eye_lid(
    sink,
    eye,
    low,
    fn(beta : Float) -> Float { low(beta) + 1.2217F },
    3.1415927F,
    6.2831853F,
    flap=false,
  )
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
// The whole bird, in one pass over the parts. The order is the order of the
// vertices, which never changes: only their values follow the tick.
fn pel_bird_write(sink : MeshSink, tick : Int32) -> Unit {
  let pose = pel_bird_pose(tick)
  pel_bird_torso(sink, pose)
  let neck = pel_bird_neck(sink, pose)
  pel_bird_head(sink, pose)
  pel_bird_crest(sink, pose)
  for side in [1.0F, -1.0F] {
    pel_bird_eye(sink, pose, side)
  }
  let beak = pel_bird_beak(sink, pose)
  pel_bird_pouch(sink, pose, beak)
  pel_bird_scarf(sink, pose, neck)
  pel_bird_tail(sink, pose)
  for side in [1.0F, -1.0F] {
    pel_bird_wing(sink, pose, side)
    pel_bird_leg(sink, pose, side)
  }
}
