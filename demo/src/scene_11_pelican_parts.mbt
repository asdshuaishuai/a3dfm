///|
// The wings, tail, scarf and legs of the pelican.

///|
// a feather lying on the torso like a roof tile: it roots at (psi, phi) of the
// torso, runs `reach` down the flank while sweeping `sweep` back toward the
// tail, and lifts off the skin toward its tip
fn pel_bird_plume(
  sink : MeshSink,
  pose : PelPose,
  psi : Float,
  phi : Float,
  reach : Float,
  sweep : Float,
  half : Float,
  lift : Float,
  band : Int32,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<6 {
    let s = Float::from_int(k) / 5.0F
    let here_psi = psi + reach * s
    let here_phi = phi + sweep * s * (0.4F + 0.6F * s)
    let normal = pel_pose_dir(pose, pel_body_normal_rest(here_psi, here_phi))
    let across = vector_normalize(
      pel_pose_dir(
        pose,
        vector_sub(
          pel_body_rest(here_psi, here_phi + 0.02F),
          pel_body_rest(here_psi, here_phi - 0.02F),
        ),
      ),
    )
    let centre = vector_add(
      pel_pose_place(pose, pel_body_rest(here_psi, here_phi)),
      vector_scale(normal, lift + 0.030F * s * s),
    )
    let s2 = s * s
    let width = half * (1.0F - 0.45F * s2 * s2 * s2)
    rings.push([
      vector_sub(centre, vector_scale(across, width)),
      centre,
      vector_add(centre, vector_scale(across, width)),
    ])
    backs.push(vector_sub(centre, normal))
  }
  s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_WING,
      Float::from_int(i) / 5.0F,
      (Float::from_int(band) + Float::from_int(j) / 2.0F) / 4.0F,
    )
  })
}

///|
// The folded wing: three rows of flank feathers shingled down the side, the
// long ones sweeping back toward the tail; a feathered arm from the shoulder
// down to the handlebar; and five dark primaries curled round the grip like
// fingers.
fn pel_bird_wing(sink : MeshSink, pose : PelPose, side : Float) -> Unit {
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
  for k in 0..<7 {
    let f = Float::from_int(k)
    pel_bird_plume(
      sink,
      pose,
      flank(0.78F),
      0.95F - 0.2F * f,
      reach(-0.50F),
      -0.35F,
      0.055F,
      0.022F,
      0,
    )
  }
  for k in 0..<7 {
    let f = Float::from_int(k)
    pel_bird_plume(
      sink,
      pose,
      flank(0.38F),
      0.95F - 0.21F * f,
      reach(-0.76F),
      -0.60F,
      0.068F,
      0.015F,
      1,
    )
  }
  for k in 0..<7 {
    let f = Float::from_int(k)
    pel_bird_plume(
      sink,
      pose,
      flank(-0.04F),
      0.90F - 0.21F * f,
      reach(-1.00F),
      -0.90F,
      0.080F,
      0.008F,
      if k < 3 {
        1
      } else {
        2
      },
    )
  }

  let shoulder_skin = pel_body_normal_rest(flank(0.55F), 0.80F)
  let shoulder = pel_body_rest(flank(0.55F), 0.80F)
  // the arm starts inside the chest so its open end never shows
  let root = vector_sub(shoulder, vector_scale(shoulder_skin, 0.07F))
  let wrist = s_v(0.375F, 1.115F, 0.252F * side)
  let bend = vector_add(
    s_lerp(root, wrist, 0.5F),
    s_v(0.014F, 0.0F, 0.020F * side),
  )
  let spine = s_spline([root, bend, wrist], 11)
  let placed : Array[Vec3F] = []
  for point in spine {
    placed.push(pel_pose_place(pose, point))
  }
  let (axis_a, axis_b) = s_frames(placed, s_v(0.0F, 0.0F, side))
  let radii : Array[Float] = []
  for i in 0..<11 {
    let s = Float::from_int(i) / 10.0F
    radii.push(0.080F - 0.034F * s + 0.008F * s_sin(3.1415927F * s))
  }
  pel_sink_tube(
    sink,
    placed,
    axis_a,
    axis_b,
    radii,
    10,
    PEL_SK_WING,
    false,
    v_from=0.0F,
    v_to=0.25F,
  )

  // the fingers wrap the bar from above, the longest reaching under it
  let grip = s_v(0.375F, 1.080F, 0.235F * side)
  let wide = s_v(0.0F, 0.0F, 1.0F)
  for k in 0..<5 {
    let f = Float::from_int(k)
    let radius = 0.050F + 0.007F * f
    let from = 1.92F
    let to = from -
      (2.62F - 0.21F * f) +
      0.08F * pose.flutter * (f + 1.0F) / 5.0F
    let rings : Array[Array[Vec3F]] = []
    let outside : Array[Vec3F] = []
    let inside : Array[Vec3F] = []
    for i in 0..<5 {
      let angle = from + (to - from) * Float::from_int(i) / 4.0F
      let centre = s_v(
        grip.x + radius * s_cos(angle),
        grip.y + radius * s_sin(angle),
        grip.z + (0.020F * f - 0.030F) * side,
      )
      let s = Float::from_int(i) / 4.0F
      let half = 0.027F * (1.0F - 0.3F * s * s)
      rings.push([
        vector_sub(centre, vector_scale(wide, half)),
        centre,
        vector_add(centre, vector_scale(wide, half)),
      ])
      let outward = vector_scale(vector_sub(centre, grip), 1.0F / radius)
      inside.push(vector_sub(centre, outward))
      outside.push(vector_add(centre, outward))
    }
    let uv = fn(i : Int32, j : Int32) -> (Float, Float) {
      pel_skin_uv(
        PEL_SK_WING,
        Float::from_int(i) / 4.0F,
        (3.0F + Float::from_int(j) / 2.0F) / 4.0F,
      )
    }
    s_loft(sink, rings, inside, false, uv)
    s_loft(sink, rings, outside, false, uv)
  }
}

///|
// a short rounded fan of nine feathers off the tail, wagging with the pedal strokes
fn pel_bird_tail(sink : MeshSink, pose : PelPose) -> Unit {
  let yaw = s_rot_axis(1, pose.tail_yaw)
  let lift = pel_pose_dir(pose, s_v(0.0F, 1.0F, 0.0F))
  for k in 0..<9 {
    let spread = Float::from_int(k) - 4.0F
    let root = pel_body_rest(1.5707963F + spread * 0.21F, -1.15F)
    let reach = 0.30F - 0.012F * s_abs(spread)
    let step = vector_normalize(
      s_rot_apply(
        yaw,
        s_v(-1.0F, -0.16F - 0.02F * spread * spread, spread * 0.17F),
      ),
    )
    let fan = spread / 4.0F * 1.1F
    let across = pel_pose_dir(pose, s_v(0.0F, s_sin(fan), s_cos(fan)))
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for i in 0..<5 {
      let s = Float::from_int(i) / 4.0F
      let centre = pel_pose_place(
        pose,
        vector_add(root, vector_scale(step, reach * s)),
      )
      let s2 = s * s
      let half = 0.034F * (1.0F - 0.35F * s2 * s2)
      rings.push([
        vector_sub(centre, vector_scale(across, half)),
        centre,
        vector_add(centre, vector_scale(across, half)),
      ])
      backs.push(vector_sub(centre, lift))
    }
    s_loft(sink, rings, backs, false, fn(i : Int32, j : Int32) {
      pel_skin_uv(
        PEL_SK_TAIL,
        Float::from_int(i) / 4.0F,
        Float::from_int(j) / 2.0F,
      )
    })
  }
}

///|
// the knot of the neckerchief sits on the back right of the neck's fourth ring
fn pel_scarf_knot(neck : PelNeck) -> Vec3F {
  let at = 4
  // the front of the neck is axis_a, so the back is against it and the bird's
  // right is against axis_b
  let back = vector_scale(neck.axis_a[at], -1.0F)
  let right = vector_scale(neck.axis_b[at], -1.0F)
  vector_add(
    neck.spine[at],
    vector_scale(
      vector_normalize(
        vector_add(vector_scale(back, 0.7F), vector_scale(right, 0.6F)),
      ),
      neck.radii[at] + 0.012F + 0.022F,
    ),
  )
}

///|
priv struct PelScarf {
  lengths : Array[Float]
  phases : Array[Float]
  drifts : Array[Float]
  slow : Float
  cross : Float
  fast : Float
}

///|
// the two tails share one clock: three travelling waves whose periods all
// divide the loop
fn pel_scarf_clock(pose : PelPose) -> PelScarf {
  PelScarf::{
    lengths: [0.85F, 0.62F],
    phases: [0.0F, 2.1F],
    drifts: [0.25F, -0.22F],
    slow: 6.2831853F * pose.time / 90.0F,
    cross: 6.2831853F * pose.time / 48.0F,
    fast: 6.2831853F * pose.time / 60.0F,
  }
}

///|
// the centre line of one tail `s` of the way from the knot: back along -x,
// sagging, on a travelling wave in each of two directions
fn pel_scarf_point(
  clock : PelScarf,
  start : Vec3F,
  which : Int32,
  s : Float,
) -> Vec3F {
  let wave_y = 0.080F * s * s_sin(6.2F * s - clock.fast + clock.phases[which])
  let wave_z = 0.070F *
    s *
    s_sin(4.7F * s - clock.cross + 1.1F + clock.phases[which])
  vector_add(
    start,
    s_v(
      -clock.lengths[which] * s,
      0.12F * clock.lengths[which] * s - 0.17F * s * s + wave_y,
      clock.drifts[which] * clock.lengths[which] * s + wave_z,
    ),
  )
}

///|
// the tail's twelve centre points, knot first
fn pel_scarf_points(
  clock : PelScarf,
  start : Vec3F,
  which : Int32,
) -> Array[Vec3F] {
  let points : Array[Vec3F] = []
  for j in 0..<12 {
    points.push(
      pel_scarf_point(clock, start, which, Float::from_int(j) / 11.0F),
    )
  }
  points
}

///|
// how far the cloth has turned across its own length at `s`
fn pel_scarf_twist(clock : PelScarf, which : Int32, s : Float) -> Float {
  0.9F * s * s * s_sin(5.0F * s - clock.slow + clock.phases[which])
}

///|
// the direction across the ribbon at point `j`, turned by its twist
fn pel_scarf_across(
  ribbon_a : Array[Vec3F],
  ribbon_b : Array[Vec3F],
  j : Int32,
  twist : Float,
) -> Vec3F {
  vector_normalize(
    vector_add(
      vector_scale(ribbon_a[j], s_cos(twist)),
      vector_scale(ribbon_b[j], s_sin(twist)),
    ),
  )
}

///|
// the ribbon's thickness direction: along the tail, then across
fn pel_scarf_thick(points : Array[Vec3F], across : Vec3F, j : Int32) -> Vec3F {
  let before = points[if j > 0 { j - 1 } else { 0 }]
  let after = points[if j < 11 { j + 1 } else { 11 }]
  vector_normalize(vector_cross(vector_sub(after, before), across))
}

///|
// a neckerchief: a band round the lower neck, a knot on the back right, and
// two tails that stream backwards on a travelling wave and a slow twist
fn pel_bird_scarf(sink : MeshSink, pose : PelPose, neck : PelNeck) -> Unit {
  let at = 4
  let axis = vector_normalize(
    vector_sub(neck.spine[at + 1], neck.spine[at - 1]),
  )
  let around = neck.radii[at] + 0.012F
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for i in 0..<=18 {
    let angle = 6.2831853F * Float::from_int(i % 18) / 18.0F
    let radial = vector_normalize(
      vector_add(
        vector_scale(neck.axis_a[at], s_cos(angle)),
        vector_scale(neck.axis_b[at], s_sin(angle)),
      ),
    )
    let centre = vector_add(neck.spine[at], vector_scale(radial, around))
    rings.push(
      s_ring(
        centre,
        radial,
        axis,
        0.034F * (1.0F + 0.08F * s_cos(3.0F * angle)),
        0.030F,
        8,
        2,
      ),
    )
    backs.push(centre)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    pel_skin_uv(
      PEL_SK_SCARF,
      Float::from_int(i) / 18.0F,
      Float::from_int(j) / 8.0F,
    )
  })
  let knot = pel_scarf_knot(neck)
  pel_sink_ball(
    sink,
    knot,
    s_v(0.036F, 0.030F, 0.040F),
    s_rot_identity(),
    10,
    6,
    PEL_SK_SCARF,
  )
  let back = vector_scale(neck.axis_a[at], -1.0F)
  let clock = pel_scarf_clock(pose)
  for k in 0..<2 {
    let start = vector_add(knot, vector_scale(back, 0.012F))
    let points = pel_scarf_points(clock, start, k)
    let (ribbon_a, ribbon_b) = s_frames(points, s_v(0.0F, 1.0F, 0.0F))
    let ribbons : Array[Array[Vec3F]] = []
    for j in 0..<12 {
      let s = Float::from_int(j) / 11.0F
      let across = pel_scarf_across(
        ribbon_a,
        ribbon_b,
        j,
        pel_scarf_twist(clock, k, s),
      )
      let thick = pel_scarf_thick(points, across, j)
      let half = 0.0425F * (1.0F - 0.35F * s)
      ribbons.push(s_ring_ribbon(points[j], across, thick, half, 0.004F))
    }
    s_loft(sink, ribbons, points, true, fn(i : Int32, j : Int32) {
      pel_skin_uv(
        PEL_SK_SCARF,
        Float::from_int(i) / 11.0F,
        Float::from_int(j) / 4.0F,
      )
    })
  }
}

///|
// one leg from the inverse kinematics: a feathered thigh, an orange shin with
// a knee, and a webbed foot flat on its pedal. The hips stay where the
// inverse kinematics put them so the feet stay exactly on the pedals.
fn pel_bird_leg(sink : MeshSink, pose : PelPose, side : Float) -> Unit {
  let phase = if side > 0.0F { 0.0F } else { 3.1415927F }
  let phi = -12.566371F * pose.time / 180.0F + phase
  let (thigh, shin) = pel_leg_angles(phi)
  let z = 0.11F * side
  let hip = s_v(-0.14F, 1.0F, z)
  let knee = s_v(-0.14F + 0.46F * s_sin(thigh), 1.0F - 0.46F * s_cos(thigh), z)
  let ankle = s_v(knee.x + 0.44F * s_sin(shin), knee.y - 0.44F * s_cos(shin), z)

  let direction = vector_normalize(vector_sub(knee, hip))
  let thigh_spine : Array[Vec3F] = []
  let thigh_radii : Array[Float] = []
  for i in 0..<6 {
    let s = Float::from_int(i) / 5.0F
    thigh_spine.push(
      s_lerp(vector_sub(hip, vector_scale(direction, 0.10F)), knee, s),
    )
    thigh_radii.push(0.108F * (1.0F - 0.38F * s) + 0.008F)
  }
  let (thigh_a, thigh_b) = s_frames(thigh_spine, s_v(0.0F, 0.0F, 1.0F))
  pel_sink_tube(
    sink,
    thigh_spine,
    thigh_a,
    thigh_b,
    thigh_radii,
    12,
    PEL_SK_THIGH,
    false,
  )
  pel_sink_ball(
    sink,
    knee,
    s_v(0.046F, 0.046F, 0.044F),
    s_rot_identity(),
    10,
    5,
    PEL_SK_SHIN,
  )
  let shin_spine : Array[Vec3F] = []
  let shin_radii : Array[Float] = []
  for i in 0..<6 {
    let s = Float::from_int(i) / 5.0F
    shin_spine.push(s_lerp(knee, ankle, s))
    shin_radii.push(0.036F - 0.007F * s)
  }
  let (shin_a, shin_b) = s_frames(shin_spine, s_v(0.0F, 0.0F, 1.0F))
  pel_sink_tube(
    sink,
    shin_spine,
    shin_a,
    shin_b,
    shin_radii,
    10,
    PEL_SK_SHIN,
    false,
  )

  // the sole rests two millimetres above the pedal and rolls a little with it
  let pedal_y = 0.30F + 0.17F * s_sin(phi)
  let pitch = 0.04F * s_sin(phi - 0.6F) - 0.02F
  let hub = s_v(ankle.x + 0.012F, pedal_y + 0.013F, 0.125F * side)
  let ankle_bone : Array[Vec3F] = [
    vector_add(ankle, s_v(0.0F, 0.020F, 0.0F)),
    ankle,
    vector_add(hub, s_v(0.0F, 0.004F, 0.0F)),
  ]
  let (bone_a, bone_b) = s_frames(ankle_bone, s_v(0.0F, 0.0F, 1.0F))
  pel_sink_tube(
    sink,
    ankle_bone,
    bone_a,
    bone_b,
    [0.017F, 0.019F, 0.022F],
    8,
    PEL_SK_SHIN,
    false,
  )

  // the webbed foot seen from above: a hallux behind, three toes in front with
  // the web pulled in between them. Star-shaped round the hub.
  let outline : Array[(Float, Float)] = [
    (-0.072F, 0.0F),
    (-0.030F, -0.014F),
    (0.030F, -0.028F),
    (0.085F, -0.048F),
    (0.100F, -0.053F),
    (0.088F, -0.040F),
    (0.080F, -0.026F),
    (0.095F, -0.011F),
    (0.128F, 0.0F),
    (0.095F, 0.011F),
    (0.080F, 0.026F),
    (0.088F, 0.040F),
    (0.100F, 0.053F),
    (0.085F, 0.048F),
    (0.030F, 0.028F),
    (-0.030F, 0.014F),
  ]
  let c = s_cos(pitch)
  let sn = s_sin(pitch)
  let top_normal = s_v(-sn, c, 0.0F)
  let base = sink.cursor / 8
  for layer in 0..<2 {
    let up = layer == 0
    let lift = if up { 0.006F } else { -0.004F }
    let normal = if up { top_normal } else { vector_scale(top_normal, -1.0F) }
    let (u, v) = pel_skin_uv(PEL_SK_FOOT, 0.5F, 0.06F)
    s_sink_vertex(sink, vector_add(hub, s_v(0.0F, lift, 0.0F)), normal, u, v)
    for k in 0..<16 {
      let (ox, oz) = outline[k]
      let (u, v) = pel_skin_uv(
        PEL_SK_FOOT,
        (oz + 0.062F) / 0.124F,
        (ox + 0.08F) / 0.215F,
      )
      s_sink_vertex(
        sink,
        s_v(hub.x + ox * c, hub.y + ox * sn + lift, hub.z + oz),
        normal,
        u,
        v,
      )
    }
  }
  for layer in 0..<2 {
    let o = base + layer * 17
    for k in 0..<16 {
      let a = o + 1 + k
      let b = o + 1 + (k + 1) % 16
      if layer == 0 {
        s_sink_tri(sink, o, a, b)
      } else {
        s_sink_tri(sink, o, b, a)
      }
    }
  }
}
