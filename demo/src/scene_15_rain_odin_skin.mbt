///|
// Odin on the sculpting pipeline: a rider on the skeleton the father's rig
// solves, seated on Sleipnir and facing the way it does. His seat, trunk, neck
// and head are one surface, the axon, read upward from the saddle through a
// table of stations with its height carried forward; what makes a face of its
// front — the nose, the brow, the sockets, the cheekbones, the hollow cheeks,
// the chin — are strokes on it, and each eye has a lid of its own: one open on
// a pale iris, one shut over the eye he gave. His arms and legs are tubes along
// the bones the rig places, his hands are fists that curl round what they hold,
// and his beard, his moustache and his hair are locks of solid hair. His
// armour, its gold and its runes are skinned meshes on the same bones: plates
// lofted off the body's own surface. Everything is written in the frame of his
// root: y up from his seat, z the way he faces, x to his left
const ODN_SCALE : Float = 1.55F

///|
const ODN_AXON_STEPS : Int32 = 4

///|
const ODN_AXON_SIDES : Int32 = 48

///|
const ODN_SK_BODY : Int32 = 0

///|
const ODN_SK_HAIR : Int32 = 1

///|
const ODN_SK_LIMB : Int32 = 2

///|
const ODN_SK_BOOT : Int32 = 3

///|
const ODN_SK_EYE : Int32 = 4

///|
const ODN_SK_RAMP : Int32 = 5

///|
const ODN_SK_METAL : Int32 = 6

///|
const ODN_SK_GOLD : Int32 = 7

///|
const ODN_SK_CLOAK : Int32 = 8

///|
const ODN_SK_FUR : Int32 = 9

///|
const ODN_SK_REGIONS : Int32 = 10

///|
const ODN_RAMP_MARGIN : Int32 = 0

///|
const ODN_RAMP_LID : Int32 = 1

///|
const ODN_RAMP_SKIN : Int32 = 2

///|
// weathered skin, the wool of his tunic, the leather of his belt and boots, the
// grey of his hair, the blue-black of his steel and cloth, and his gold
const ODN_SKIN : Int32 = 0xC2967A

///|
const ODN_WOOL : Int32 = 0x161B24

///|
const ODN_LEATHER : Int32 = 0x1A1411

///|
const ODN_HAIR : Int32 = 0xB4B9C0

///|
const ODN_STEEL : Int32 = 0x1E2834

///|
const ODN_GOLD : Int32 = 0xC0913E

///|
const ODN_CLOTH : Int32 = 0x0C1320

///|
// where on the axon, as a share of the way from the seat to the crown, the
// tunic ends, the neck begins, the jaw begins and the scalp does
const ODN_NECK : Float = 0.417F

///|
const ODN_JAW : Float = 0.583F

///|
const ODN_SCALP : Float = 0.833F

///|
// Odin's seventeen joints in the frame of his root, seated on Sleipnir: the
// chain up from his seat to his head; a shoulder under each side of the
// chest, the elbow hung down under it and the wrist where the hand closes, on
// the reins forward and on Gungnir out; and a hip at each side of the seat,
// the knee forward and apart over the barrel and the ankle down in the
// stirrup. The father's rig sizes the bones and its two-bone solve bends them
fn odin_joints() -> Array[Vec3F] {
  let scale = ODN_SCALE
  let joints : Array[Vec3F] = []
  for _index in 0..<RAIN_F_BONES {
    joints.push(Vec3F::zero())
  }
  joints[RAIN_F_PELVIS] = s_v(0.0F, 0.114F, 0.0F)
  joints[RAIN_F_SPINE] = s_v(0.0F, 0.114F + 0.20F * scale, 0.0F)
  joints[RAIN_F_CHEST] = s_v(0.0F, 0.114F + 0.42F * scale, 0.0F)
  joints[RAIN_F_HEAD] = s_v(0.0F, 0.114F + 0.64F * scale, 0.0F)
  for
    (side, arm, fore, hand, wrist, pole) in [
      (
        -1.0F,
        RAIN_F_ARM_L,
        RAIN_F_FORE_L,
        RAIN_F_HAND_L,
        s_v(-0.28F, 0.85F, 0.40F),
        s_v(-0.3F, -1.0F, -0.4F),
      ),
      (
        1.0F,
        RAIN_F_ARM_R,
        RAIN_F_FORE_R,
        RAIN_F_HAND_R,
        s_v(0.60F, 1.00F, 0.28F),
        s_v(0.6F, -1.0F, -0.3F),
      ),
    ] {
    let shoulder = s_v(side * 0.235F * scale, 0.114F + 0.49F * scale, 0.0F)
    joints[arm] = shoulder
    joints[hand] = wrist
    let (elbow, _) = rig_two_bone(
      shoulder,
      wrist,
      0.29F * scale,
      0.27F * scale,
      vector_add(shoulder, vector_scale(pole, scale)),
    )
    joints[fore] = elbow
  }
  for
    (side, thigh, shin, foot, ankle, pole) in [
      (
        -1.0F,
        RAIN_F_THIGH_L,
        RAIN_F_SHIN_L,
        RAIN_F_FOOT_L,
        s_v(-0.43F, -0.80F, 0.36F),
        s_v(-0.45F, 0.3F, 1.0F),
      ),
      (
        1.0F,
        RAIN_F_THIGH_R,
        RAIN_F_SHIN_R,
        RAIN_F_FOOT_R,
        s_v(0.43F, -0.80F, 0.36F),
        s_v(0.45F, 0.3F, 1.0F),
      ),
    ] {
    let hip = s_v(side * 0.115F * scale, 0.114F - 0.02F * scale, 0.0F)
    joints[thigh] = hip
    joints[foot] = ankle
    let (knee, _) = rig_two_bone(
      hip,
      ankle,
      0.43F * scale,
      0.43F * scale,
      vector_add(hip, vector_scale(pole, scale)),
    )
    joints[shin] = knee
  }
  joints
}

///|
// the joints on their own, for the tests
#export_name("odin_joints_debug")
pub fn odin_joints_debug() -> JsValue {
  let joints = odin_joints()
  let out : Array[JsValue] = []
  for joint in joints {
    out.push(to_js(joint.x))
    out.push(to_js(joint.y))
    out.push(to_js(joint.z))
  }
  to_js(js_array_from(out))
}

///|
// The axon's stations: where its spine passes at each height and the half
// depth and half width of its section there, read like a table off a seated
// rider's side and front views: from the saddle up a trunk that narrows at the
// waist and broadens to the chest, in over the shoulders and up a neck, out
// over the jaw and round a face that is widest at its cheekbones, and over a
// brow and a forehead to the crown. Near the seat and the crown the sections
// shrink, so both ends are round
fn odin_stations() -> Array[(Vec3F, Vec3F)] {
  let stations : Array[(Vec3F, Vec3F)] = []
  for
    (at, size) in [
      (s_v(0.0F, 0.050F, 0.000F), s_v(0.020F, 0.040F, 0.0F)),
      (s_v(0.0F, 0.090F, 0.000F), s_v(0.100F, 0.150F, 0.0F)),
      (s_v(0.0F, 0.140F, 0.000F), s_v(0.130F, 0.185F, 0.0F)),
      (s_v(0.0F, 0.260F, 0.000F), s_v(0.118F, 0.175F, 0.0F)),
      (s_v(0.0F, 0.400F, 0.005F), s_v(0.122F, 0.183F, 0.0F)),
      (s_v(0.0F, 0.540F, 0.010F), s_v(0.135F, 0.212F, 0.0F)),
      (s_v(0.0F, 0.660F, 0.012F), s_v(0.150F, 0.248F, 0.0F)),
      (s_v(0.0F, 0.770F, 0.015F), s_v(0.163F, 0.282F, 0.0F)),
      (s_v(0.0F, 0.850F, 0.015F), s_v(0.155F, 0.294F, 0.0F)),
      (s_v(0.0F, 0.900F, 0.012F), s_v(0.135F, 0.220F, 0.0F)),
      (s_v(0.0F, 0.950F, 0.008F), s_v(0.103F, 0.140F, 0.0F)),
      (s_v(0.0F, 1.000F, 0.004F), s_v(0.082F, 0.097F, 0.0F)),
      (s_v(0.0F, 1.060F, 0.000F), s_v(0.070F, 0.074F, 0.0F)),
      (s_v(0.0F, 1.110F, -0.004F), s_v(0.066F, 0.068F, 0.0F)),
      (s_v(0.0F, 1.160F, -0.004F), s_v(0.085F, 0.078F, 0.0F)),
      (s_v(0.0F, 1.210F, 0.000F), s_v(0.098F, 0.084F, 0.0F)),
      (s_v(0.0F, 1.260F, 0.004F), s_v(0.104F, 0.092F, 0.0F)),
      (s_v(0.0F, 1.300F, 0.004F), s_v(0.106F, 0.096F, 0.0F)),
      (s_v(0.0F, 1.340F, 0.000F), s_v(0.106F, 0.100F, 0.0F)),
      (s_v(0.0F, 1.380F, -0.006F), s_v(0.104F, 0.101F, 0.0F)),
      (s_v(0.0F, 1.430F, -0.010F), s_v(0.100F, 0.098F, 0.0F)),
      (s_v(0.0F, 1.480F, -0.014F), s_v(0.088F, 0.087F, 0.0F)),
      (s_v(0.0F, 1.520F, -0.014F), s_v(0.062F, 0.064F, 0.0F)),
      (s_v(0.0F, 1.550F, -0.014F), s_v(0.030F, 0.032F, 0.0F)),
      (s_v(0.0F, 1.565F, -0.014F), s_v(0.000F, 0.000F, 0.0F)),
    ] {
    stations.push((at, size))
  }
  stations
}

///|
// where the axon's spine passes at height `y` and its share of the way there,
// read straight between two stations
fn odin_level(y : Float) -> (Float, Float) {
  let stations = odin_stations()
  let mut z = stations[0].0.z
  let mut b = 0.0F
  for index in 1..<stations.length() {
    let before = stations[index - 1].0
    let after = stations[index].0
    if y <= after.y {
      let t = s_clamp01((y - before.y) / (after.y - before.y))
      z = before.z + (after.z - before.z) * t
      b = (Float::from_int(index) - 1.0F + t) /
        Float::from_int(stations.length() - 1)
      break
    }
  }
  (z, b)
}

///|
// how much of a stroke is left at `point`, whole within `inner` of `place` and
// gone by `outer`
fn odin_reach(
  point : Vec3F,
  place : Vec3F,
  inner : Float,
  outer : Float,
) -> Float {
  let off = vector_sub(point, place)
  1.0F -
  s_sstep(inner, outer, (off.x * off.x + off.y * off.y + off.z * off.z).sqrt())
}

///|
// The strokes, along the axon's own outward direction at each point: the nose
// is a wedge from the brow to its tip and back under to its base, widening to
// the wings of the nostrils; a heavy brow stands over each socket, each eye
// sits in a press-in, the cheekbones stand out over hollow cheeks, the lips and
// the chin stand forward; the Adam's apple stands out of the neck, the chest
// forward and the shoulders' blades back, and the spine's line is a groove
fn odin_stroke(point : Vec3F) -> Vec3F {
  let (axis, _) = odin_level(point.y)
  let out = vector_normalize(s_v(point.x * 0.8F, 0.0F, point.z - axis))
  let mut lift = 0.0F
  let brow = 1.375F
  let tip = 1.305F
  let base = 1.285F
  let mut proud = 0.0F
  let mut half = 0.0F
  if point.y >= tip && point.y <= brow {
    proud = 0.036F * (brow - point.y) / (brow - tip)
    half = 0.016F + 0.008F * (brow - point.y) / (brow - tip)
  } else if point.y >= base && point.y < tip {
    proud = 0.036F * o_pow((point.y - base) / (tip - base), 0.6F)
    half = 0.024F + 0.014F * (tip - point.y) / (tip - base)
  }
  if proud > 0.0F {
    let lateral = 1.0F - point.x * point.x / (half * half)
    if lateral > 0.0F {
      lift += proud * o_pow(lateral, 0.7F)
    }
  }
  let face = s_sstep(1.14F, 1.19F, point.y) *
    (1.0F - s_sstep(1.45F, 1.49F, point.y)) *
    s_sstep(-0.01F, 0.02F, point.z - axis)
  if face > 0.0F {
    let across = s_abs(point.x)
    let side = if point.x >= 0.0F { 1.0F } else { -1.0F }
    let socket = odin_reach(
      point,
      s_v(side * 0.052F, 1.335F, 0.10F),
      0.03F,
      0.052F,
    )
    let cheekbone = odin_reach(
      point,
      s_v(side * 0.078F, 1.295F, 0.07F),
      0.03F,
      0.06F,
    )
    let hollow = odin_reach(
      point,
      s_v(side * 0.082F, 1.235F, 0.06F),
      0.025F,
      0.055F,
    )
    let chin = odin_reach(point, s_v(0.0F, 1.215F, 0.095F), 0.02F, 0.045F)
    let upper_lip = odin_reach(point, s_v(0.0F, 1.272F, 0.105F), 0.02F, 0.045F)
    let lower_lip = odin_reach(point, s_v(0.0F, 1.246F, 0.100F), 0.02F, 0.045F)
    let mouth = s_bump(point.y, 1.259F, 0.005F) *
      (1.0F - s_sstep(0.030F, 0.050F, across))
    let nostril = odin_reach(point, s_v(0.0F, point.y, 0.11F), 0.03F, 0.06F) *
      (1.0F - s_sstep(0.020F, 0.034F, across)) *
      s_bump(point.y, 1.292F, 0.012F)
    lift += face *
      (
        0.012F *
        s_bump(point.y, 1.385F, 0.020F) *
        (1.0F - s_sstep(0.060F, 0.105F, across)) -
        0.013F * socket +
        0.007F * cheekbone -
        0.006F * hollow +
        0.010F * chin +
        0.004F * upper_lip +
        0.004F * lower_lip -
        0.004F * mouth -
        0.006F * nostril
      )
  }
  let trunk = (1.0F - s_sstep(0.96F, 1.02F, point.y)) *
    s_sstep(0.16F, 0.24F, point.y)
  let front = s_sstep(0.0F, 0.03F, point.z - axis)
  let back = s_sstep(0.0F, 0.03F, axis - point.z)
  let side = if point.x >= 0.0F { 1.0F } else { -1.0F }
  lift += trunk *
    (
      0.012F *
      odin_reach(point, s_v(side * 0.11F, 0.72F, 0.15F), 0.08F, 0.17F) *
      front +
      0.008F *
      odin_reach(point, s_v(side * 0.09F, 0.72F, -0.15F), 0.06F, 0.14F) *
      back -
      0.008F *
      (1.0F - s_sstep(0.015F, 0.035F, s_abs(point.x))) *
      s_bump(point.y, 0.55F, 0.25F) *
      back
    )
  lift += 0.008F * odin_reach(point, s_v(0.0F, 1.05F, 0.06F), 0.015F, 0.035F)
  vector_add(point, vector_scale(out, lift))
}

///|
fn odin_axon() -> SkinAxon {
  skin_axon(odin_stations(), ODN_AXON_STEPS, reference=s_v(0.0F, 0.0F, 1.0F))
}

///|
// a point of the axon's skin at height `y`, `a` round it as the coat reads it
// (its back at 0, its face at 1/2), `lift` proud of the skin, before any stroke:
// where the armour stands and the hair grows
fn odin_coat(axon : SkinAxon, y : Float, a : Float, lift : Float) -> Vec3F {
  let (_, b) = odin_level(y)
  let base = skin_axon_base(axon, a, b)
  let last = axon.spine.length() - 1
  let reach = Float::from_int(last)
  let at = s_clamp01(b) * reach
  let i = if at >= reach { last - 1 } else { at.to_int() }
  let turn = 6.2831853F * a - 1.5707963F
  let out = vector_normalize(
    vector_add(
      vector_scale(axon.up[i], axon.tall[i] * s_sin(turn)),
      vector_scale(axon.side[i], axon.wide[i] * s_cos(turn)),
    ),
  )
  vector_add(base, vector_scale(out, lift))
}

///|
// the two bones a point of the trunk follows: the pelvis below the waist, the
// spine through the belly, the chest through the shoulders and the neck's foot,
// the head from the jaw
fn odin_trunk_weights(point : Vec3F) -> (Int32, Float, Int32) {
  let head = s_sstep(0.96F, 1.14F, point.y)
  let high = s_sstep(0.58F, 0.78F, point.y)
  let up = s_sstep(0.26F, 0.46F, point.y)
  if head > 0.0F {
    (RAIN_F_CHEST, head, RAIN_F_HEAD)
  } else if high > 0.0F {
    (RAIN_F_SPINE, high, RAIN_F_CHEST)
  } else {
    (RAIN_F_PELVIS, up, RAIN_F_SPINE)
  }
}

///|
// the bones a point of a limb follows: `first` from `from` toward `joint`,
// `second` from `joint` toward `to`, and `third` beyond, each handover over the
// last fifth of a bone
fn odin_chain_weights(
  first : Int32,
  second : Int32,
  third : Int32,
  from : Vec3F,
  joint : Vec3F,
  to : Vec3F,
) -> (Vec3F) -> (Int32, Float, Int32) {
  fn(point : Vec3F) {
    let upper = vector_sub(joint, from)
    let lower = vector_sub(to, joint)
    let along = s_dot(vector_sub(point, from), upper) / s_dot(upper, upper)
    let below = s_dot(vector_sub(point, joint), lower) / s_dot(lower, lower)
    if along < 1.0F {
      (first, s_sstep(0.8F, 1.0F, along), second)
    } else {
      (second, s_sstep(0.8F, 1.0F, below), third)
    }
  }
}

///|
// a limb's stations: points from `near` to `far` of the way from one joint to
// another, with a radius each
fn odin_limb(
  from : Vec3F,
  to : Vec3F,
  near : Float,
  far : Float,
  radii : Array[Float],
) -> Array[(Vec3F, Float)] {
  let stations : Array[(Vec3F, Float)] = []
  let count = radii.length() - 1
  for index in 0..<radii.length() {
    let t = near +
      (far - near) * Float::from_int(index) / Float::from_int(count)
    stations.push((s_lerp(from, to, t), radii[index]))
  }
  stations
}

///|
// the eye looks out of the front of the face, a little to its own side
fn odin_eye(side : Float) -> EyeFrame {
  s_eye_frame(
    s_v(side * 0.052F, 1.335F, 0.092F),
    s_v(side * 0.22F, 0.04F, 0.97F),
    s_v(0.0F, 1.0F, 0.0F),
  )
}

///|
fn odin_lid_row(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, ODN_SK_RAMP, ODN_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, ODN_SK_RAMP, ODN_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, ODN_SK_RAMP, ODN_RAMP_SKIN, 0.5F)
  }
}

///|
fn odin_lower_lid(beta : Float) -> Float {
  s_eye_margin(beta, 0.82F)
}

///|
// each eye: the left one open — the eyeball's cap with a pale iris, the lower
// lid and the upper lid's shell — and the right one shut, a lid closed over
// the eye he gave
fn odin_eyes(sink : MeshSink, plan : SkinPlan) -> Unit {
  let open = odin_eye(1.0F)
  s_eye_cap(sink, open, 0.034F, 1.05F, 6, 14, fn(alpha : Float, beta : Float) {
    skin_uv(
      plan,
      ODN_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
  s_eye_lid(
    sink,
    open,
    odin_lower_lid,
    fn(beta : Float) -> Float { odin_lower_lid(beta) + 1.1F },
    2.9F,
    6.2831853F - 2.9F,
    0.0355F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { odin_lid_row(plan, j) },
  )
  s_eye_shell(
    sink,
    open,
    0.0F,
    odin_lower_lid,
    1.75F,
    2.0F,
    2.9F,
    6.2831853F - 2.9F,
    0.0365F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { odin_lid_row(plan, j) },
  )
  let shut = odin_eye(-1.0F)
  s_eye_shell(
    sink,
    shut,
    1.0F,
    odin_lower_lid,
    1.75F,
    2.0F,
    2.9F,
    6.2831853F - 2.9F,
    0.0350F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { odin_lid_row(plan, j) },
  )
}

///|
// an ear: a narrow leaf that stands from the side of the head and leans back
fn odin_ear(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let base = s_v(side * 0.102F, 1.345F, -0.008F)
  let top = s_v(side * 0.128F, 1.415F, -0.030F)
  let axis = vector_normalize(vector_sub(top, base))
  let reach = vector_sub(top, base)
  let opening = s_v(side * 0.9F, 0.1F, 0.4F)
  let cup = vector_normalize(
    vector_sub(opening, vector_scale(axis, s_dot(opening, axis))),
  )
  let across = vector_cross(cup, axis)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=8 {
    let s = Float::from_int(k) / 8.0F
    let leaf = 0.006F * (1.0F - s) +
      0.026F * o_pow(s_sin(3.1415927F * s), 0.7F) * (1.0F - 0.12F * s) +
      0.001F
    let centre = vector_add(
      vector_add(base, vector_scale(reach, s)),
      vector_scale(cup, -0.008F * s_sin(3.1415927F * s)),
    )
    rings.push(
      s_ring(
        centre,
        across,
        cup,
        leaf,
        0.004F + 0.003F * s_sin(3.1415927F * s),
        10,
        2,
      ),
    )
    backs.push(vector_sub(centre, vector_scale(axis, 0.01F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_BODY,
      0.300F + Float::from_int(j) / 500.0F,
      0.500F + Float::from_int(i) / 200.0F,
    )
  })
}

///|
// the beard: a row of locks along the jaw from ear to ear and a shorter row
// over them, the middle ones longest, hanging a little forward as they fall;
// and the moustache, a lock a side over the lips
fn odin_beard(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  for row in 0..<2 {
    let count = if row == 0 { 25 } else { 13 }
    for lock in 0..<count {
      let share = Float::from_int(lock) / Float::from_int(count - 1) - 0.5F
      let a = 0.5F + share * (if row == 0 { 0.42F } else { 0.36F })
      let y = 1.192F +
        0.075F * share * share * 4.0F +
        Float::from_int(row) * 0.045F
      let root = odin_coat(axon, y, a, -0.012F)
      let length = (0.33F - 0.16F * share * share * 4.0F) *
        (1.0F - Float::from_int(row) * 0.12F) +
        rain_hash(lock, row, 501) * 0.03F
      let drift = (if root.x >= 0.0F { 1.0F } else { -1.0F }) *
        (0.012F + s_abs(root.x) * 0.25F)
      let thick = if row == 0 { 0.031F } else { 0.026F }
      skin_limb(
        sink,
        plan,
        [
          (root, thick),
          (vector_add(root, s_v(drift * 0.2F, -0.09F, 0.014F)), thick * 0.95F),
          (
            vector_add(root, s_v(drift * 0.6F, -length * 0.55F, 0.018F)),
            thick * 0.8F,
          ),
          (vector_add(root, s_v(drift, -length * 0.82F, 0.008F)), thick * 0.52F),
          (vector_add(root, s_v(drift * 1.3F, -length, -0.012F)), 0.0F),
        ],
        8,
        7,
        ODN_SK_HAIR,
      )
    }
  }
  for side in [-1.0F, 1.0F] {
    skin_limb(
      sink,
      plan,
      [
        (s_v(side * 0.018F, 1.290F, 0.122F), 0.020F),
        (s_v(side * 0.050F, 1.262F, 0.140F), 0.019F),
        (s_v(side * 0.080F, 1.205F, 0.130F), 0.012F),
        (s_v(side * 0.092F, 1.150F, 0.110F), 0.0F),
      ],
      6,
      7,
      ODN_SK_HAIR,
    )
  }
}

///|
// the hair: locks that leave the back of the head under the helm, from above
// one ear to above the other, and fall over the shoulders behind
fn odin_hair(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  for lock in 0..<17 {
    let share = Float::from_int(lock) / 16.0F - 0.5F
    let a = 1.0F + share * 0.26F
    let y = 1.415F - 0.055F * share * share * 4.0F
    let root = odin_coat(axon, y, a, -0.012F)
    let length = 0.30F + rain_hash(lock, 3, 517) * 0.06F
    let out = root.x * 0.9F
    skin_limb(
      sink,
      plan,
      [
        (root, 0.033F),
        (vector_add(root, s_v(out * 0.2F, -0.09F, -0.018F)), 0.031F),
        (vector_add(root, s_v(out * 0.6F, -length * 0.55F, -0.050F)), 0.026F),
        (vector_add(root, s_v(out, -length * 0.84F, -0.062F)), 0.017F),
        (vector_add(root, s_v(out * 1.2F, -length, -0.055F)), 0.0F),
      ],
      8,
      7,
      ODN_SK_HAIR,
    )
  }
}

///|
// a hose through stations of place and radius, each with its own radius, on a
// region of the plan
fn odin_strand(
  sink : MeshSink,
  plan : SkinPlan,
  path : Array[(Vec3F, Float)],
  region : Int32,
  a_from : Float,
  a_to : Float,
  b_from : Float,
  b_to : Float,
) -> Unit {
  let points : Array[Vec3F] = []
  let radii : Array[Float] = []
  for (point, radius) in path {
    points.push(point)
    radii.push(radius)
  }
  s_hose(sink, points, radii, 8, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      a_from +
      (a_to - a_from) *
      Float::from_int(i) /
      Float::from_int(points.length() - 1),
      b_from + (b_to - b_from) * Float::from_int(j) / 8.0F,
    )
  })
}

///|
// a fist round a grip: the palm a rounded block on from the wrist along the
// forearm, four fingers that curl from its end round the grip's axis toward the
// palm's inner side, and a thumb across them. Returns where the grip passes
fn odin_fist(
  sink : MeshSink,
  plan : SkinPlan,
  wrist : Vec3F,
  elbow : Vec3F,
  grip : Vec3F,
  inner : Vec3F,
  thumb : Float,
) -> Vec3F {
  let along = vector_normalize(vector_sub(wrist, elbow))
  let held = vector_normalize(
    vector_sub(grip, vector_scale(along, s_dot(grip, along))),
  )
  let mut facing = vector_normalize(vector_cross(along, held))
  if s_dot(facing, inner) < 0.0F {
    facing = vector_scale(facing, -1.0F)
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for
    (reach, wide, deep) in [
      (-0.02F, 0.054F, 0.044F),
      (0.05F, 0.068F, 0.049F),
      (0.12F, 0.070F, 0.048F),
      (0.165F, 0.062F, 0.040F),
    ] {
    let centre = vector_add(
      vector_add(wrist, vector_scale(along, reach)),
      vector_scale(facing, 0.012F * (reach + 0.02F) / 0.185F),
    )
    rings.push(s_ring(centre, held, facing, wide, deep, 16, 4))
    backs.push(wrist)
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      0.02F + Float::from_int(j) / 160.0F,
      0.56F + Float::from_int(i) / 40.0F,
    )
  })
  let knuckle = vector_add(wrist, vector_scale(along, 0.165F))
  for finger in 0..<4 {
    let aside = (Float::from_int(finger) / 3.0F - 0.5F) * 0.098F
    let base = vector_add(
      knuckle,
      vector_add(
        vector_scale(held, aside),
        vector_scale(
          facing,
          0.004F * (1.5F - s_abs(Float::from_int(finger) - 1.5F)),
        ),
      ),
    )
    let path : Array[(Vec3F, Float)] = [
      (vector_sub(base, vector_scale(along, 0.03F)), 0.0230F),
      (vector_add(base, vector_scale(along, 0.040F)), 0.0220F),
      (
        vector_add(
          vector_add(base, vector_scale(along, 0.050F)),
          vector_scale(facing, 0.050F),
        ),
        0.0205F,
      ),
      (
        vector_add(
          vector_add(base, vector_scale(along, 0.020F)),
          vector_scale(facing, 0.086F),
        ),
        0.0165F,
      ),
      (
        vector_add(
          vector_sub(base, vector_scale(along, 0.034F)),
          vector_scale(facing, 0.098F),
        ),
        0.0F,
      ),
    ]
    odin_strand(
      sink,
      plan,
      path,
      ODN_SK_METAL,
      0.14F,
      0.22F,
      0.68F + Float::from_int(finger) * 0.03F,
      0.71F + Float::from_int(finger) * 0.03F,
    )
  }
  let thumb_root = vector_add(
    vector_add(wrist, vector_scale(along, 0.040F)),
    vector_scale(held, thumb * 0.066F),
  )
  let thumb_path : Array[(Vec3F, Float)] = [
    (vector_add(thumb_root, vector_scale(facing, 0.012F)), 0.027F),
    (
      vector_add(
        vector_add(thumb_root, vector_scale(along, 0.075F)),
        vector_add(
          vector_scale(held, -thumb * 0.012F),
          vector_scale(facing, 0.034F),
        ),
      ),
      0.023F,
    ),
    (
      vector_add(
        vector_add(thumb_root, vector_scale(along, 0.100F)),
        vector_add(
          vector_scale(held, thumb * 0.020F),
          vector_scale(facing, 0.070F),
        ),
      ),
      0.018F,
    ),
    (
      vector_add(
        vector_add(thumb_root, vector_scale(along, 0.080F)),
        vector_add(
          vector_scale(held, thumb * 0.046F),
          vector_scale(facing, 0.090F),
        ),
      ),
      0.0F,
    ),
  ]
  odin_strand(sink, plan, thumb_path, ODN_SK_METAL, 0.24F, 0.28F, 0.68F, 0.78F)
  vector_add(
    vector_add(wrist, vector_scale(along, 0.190F)),
    vector_scale(facing, 0.058F),
  )
}

///|
// a boot: a rounded block that slopes forward from the ankle to a pointed toe
fn odin_sabaton(
  sink : MeshSink,
  plan : SkinPlan,
  ankle : Vec3F,
  region : Int32,
  a_from : Float,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for
    (reach, wide, high, lift) in [
      (-0.075F, 0.054F, 0.070F, -0.030F),
      (0.0F, 0.066F, 0.090F, -0.040F),
      (0.10F, 0.068F, 0.076F, -0.052F),
      (0.20F, 0.060F, 0.054F, -0.066F),
      (0.28F, 0.040F, 0.030F, -0.074F),
      (0.33F, 0.0F, 0.0F, -0.076F),
    ] {
    let centre = s_v(ankle.x, ankle.y + lift, ankle.z + reach)
    rings.push(
      s_ring(
        centre,
        s_v(1.0F, 0.0F, 0.0F),
        s_v(0.0F, 1.0F, 0.0F),
        wide,
        high,
        16,
        4,
      ),
    )
    backs.push(s_v(ankle.x, ankle.y - 0.04F, ankle.z - 0.12F))
  }
  s_loft(sink, rings, backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      region,
      a_from + Float::from_int(i) / 80.0F,
      0.1F + Float::from_int(j) / 20.0F,
    )
  })
}

///|
// one Odin off the pipeline in the pose the rig places him: the trunk, neck
// and head as the axon with its eyes, ears, beard and hair; the arms and legs
// as tubes along his bones and a boot on each foot; all of it between the bones
// by its place
fn odin_body(plan : SkinPlan, joints : Array[Vec3F]) -> FolkMesh {
  let axon = odin_axon()
  let skin = folk_mesh_new()
  let trunk = s_sink_new(150000, true)
  skin_axon_loft(trunk, plan, axon, ODN_SK_BODY, ODN_AXON_SIDES, odin_stroke)
  folk_merge(skin, sle_bound(trunk, odin_trunk_weights))
  let face = s_sink_new(20000, true)
  odin_eyes(face, plan)
  folk_merge(
    skin,
    skin_bound(face, RAIN_F_HEAD, RAIN_F_HEAD, fn(_p : Vec3F) { 0.0F }),
  )
  for side in [1.0F, -1.0F] {
    let ear = s_sink_new(4000, true)
    odin_ear(ear, plan, side)
    folk_merge(
      skin,
      skin_bound(ear, RAIN_F_HEAD, RAIN_F_HEAD, fn(_p : Vec3F) { 0.0F }),
    )
  }
  let hair = s_sink_new(90000, true)
  odin_beard(hair, plan, axon)
  odin_hair(hair, plan, axon)
  folk_merge(
    skin,
    skin_bound(hair, RAIN_F_HEAD, RAIN_F_HEAD, fn(_p : Vec3F) { 0.0F }),
  )
  for
    (arm, fore, hand) in [
      (RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L),
      (RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R),
    ] {
    let shoulder = joints[arm]
    let elbow = joints[fore]
    let wrist = joints[hand]
    let weights = odin_chain_weights(arm, fore, hand, shoulder, elbow, wrist)
    let upper = s_sink_new(30000, true)
    skin_limb(
      upper,
      plan,
      odin_limb(shoulder, elbow, -0.1F, 1.0F, [
        0.085F, 0.106F, 0.102F, 0.088F, 0.074F, 0.070F,
      ]),
      14,
      12,
      ODN_SK_LIMB,
      a_from=0.0F,
      a_to=0.5F,
    )
    folk_merge(skin, sle_bound(upper, weights))
    let lower = s_sink_new(30000, true)
    skin_limb(
      lower,
      plan,
      odin_limb(elbow, wrist, 0.0F, 1.0F, [
        0.072F, 0.084F, 0.080F, 0.066F, 0.054F,
      ]),
      14,
      12,
      ODN_SK_LIMB,
      a_from=0.5F,
      a_to=1.0F,
    )
    folk_merge(skin, sle_bound(lower, weights))
  }
  for
    (thigh, shin, foot) in [
      (RAIN_F_THIGH_L, RAIN_F_SHIN_L, RAIN_F_FOOT_L),
      (RAIN_F_THIGH_R, RAIN_F_SHIN_R, RAIN_F_FOOT_R),
    ] {
    let hip = joints[thigh]
    let knee = joints[shin]
    let ankle = joints[foot]
    let weights = odin_chain_weights(thigh, shin, foot, hip, knee, ankle)
    let upper = s_sink_new(30000, true)
    skin_limb(
      upper,
      plan,
      odin_limb(hip, knee, -0.15F, 1.0F, [0.10F, 0.150F, 0.140F, 0.120F, 0.105F]),
      14,
      12,
      ODN_SK_LIMB,
      a_from=0.0F,
      a_to=0.5F,
    )
    folk_merge(skin, sle_bound(upper, weights))
    let lower = s_sink_new(30000, true)
    skin_limb(
      lower,
      plan,
      odin_limb(knee, ankle, 0.0F, 1.0F, [0.100F, 0.105F, 0.085F, 0.062F]),
      14,
      12,
      ODN_SK_LIMB,
      a_from=0.5F,
      a_to=1.0F,
    )
    folk_merge(skin, sle_bound(lower, weights))
    let boot = s_sink_new(8000, true)
    odin_sabaton(boot, plan, ankle, ODN_SK_BOOT, 0.0F)
    folk_merge(skin, skin_bound(boot, foot, foot, fn(_p : Vec3F) { 0.0F }))
  }
  skin
}

///|
priv struct RainOdinGrips {
  mut rein : Vec3F
  mut spear : Vec3F
}

///|
// a ball of a plan's region at a joint
fn odin_joint_ball(
  sink : MeshSink,
  plan : SkinPlan,
  centre : Vec3F,
  radius : Vec3F,
  a_from : Float,
  a_to : Float,
) -> Unit {
  s_ball(sink, centre, radius, s_rot_identity(), 14, 9, fn(
    i : Int32,
    j : Int32,
  ) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      a_from + (a_to - a_from) * Float::from_int(i) / 9.0F,
      0.5F + Float::from_int(j) / 28.0F,
    )
  })
}

///|
// Odin's armour on his bones: a breastplate and a backplate lofted off the
// trunk's own surface and three faulds below them; a pauldron of three lames
// over each shoulder and guards down each arm to a gauntlet that is a fist; a
// cuisse, a knee cop and a greave down each leg to a sabaton; and the helm, a
// dome over the head with a nose bracer and two cheek plates. Returns where each
// fist closes: the rein in one, Gungnir in the other
fn odin_armour(
  plan : SkinPlan,
  joints : Array[Vec3F],
) -> (FolkMesh, RainOdinGrips) {
  let axon = odin_axon()
  let mesh = folk_mesh_new()
  let steel = s_sink_new(120000, true)
  let front : Array[Array[Vec3F]] = []
  let front_backs : Array[Vec3F] = []
  for row in 0..<10 {
    let t = Float::from_int(row) / 9.0F
    let ring : Array[Vec3F] = []
    for column in 0..<17 {
      let arc = Float::from_int(column) / 8.0F - 1.0F
      let top = 1.005F - 0.075F * (1.0F - arc * arc)
      ring.push(
        odin_coat(
          axon,
          0.42F + (top - 0.42F) * t,
          0.5F + arc * 0.20F,
          0.022F + 0.012F * (1.0F - arc * arc),
        ),
      )
    }
    front.push(ring)
    front_backs.push(s_v(0.0F, 0.42F + 0.58F * t, 0.0F))
  }
  s_loft(steel, front, front_backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      0.02F + Float::from_int(j) / 34.0F,
      0.55F + Float::from_int(i) / 21.0F,
    )
  })
  let back : Array[Array[Vec3F]] = []
  let back_backs : Array[Vec3F] = []
  for row in 0..<10 {
    let t = Float::from_int(row) / 9.0F
    let ring : Array[Vec3F] = []
    for column in 0..<17 {
      let arc = Float::from_int(column) / 8.0F - 1.0F
      let top = 1.03F - 0.05F * arc * arc
      ring.push(
        odin_coat(
          axon,
          0.42F + (top - 0.42F) * t,
          1.0F + arc * 0.30F,
          0.022F + 0.008F * arc * arc,
        ),
      )
    }
    back.push(ring)
    back_backs.push(s_v(0.0F, 0.42F + 0.60F * t, 0.0F))
  }
  s_loft(steel, back, back_backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      0.52F + Float::from_int(j) / 34.0F,
      0.55F + Float::from_int(i) / 21.0F,
    )
  })
  for lame in 0..<3 {
    let fauld : Array[Array[Vec3F]] = []
    let fauld_backs : Array[Vec3F] = []
    for row in 0..<4 {
      let t = Float::from_int(row) / 3.0F
      let ring : Array[Vec3F] = []
      for column in 0..<21 {
        let arc = Float::from_int(column) / 10.0F - 1.0F
        let hem = 0.29F -
          Float::from_int(lame) * 0.105F +
          0.014F * s_cos(arc * 15.7F) * t
        let y = (0.44F - Float::from_int(lame) * 0.10F) * (1.0F - t) + hem * t
        ring.push(
          odin_coat(
            axon,
            y,
            0.5F + arc * 0.38F,
            0.026F + Float::from_int(lame) * 0.014F + 0.010F * t,
          ),
        )
      }
      fauld.push(ring)
      fauld_backs.push(s_v(0.0F, 0.36F, 0.0F))
    }
    s_loft(steel, fauld, fauld_backs, false, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        ODN_SK_METAL,
        0.02F + Float::from_int(j) / 42.0F,
        0.02F + Float::from_int(lame) * 0.09F + Float::from_int(i) / 42.0F,
      )
    })
  }
  // the belt round the waist, in the leather of the boots
  let belt : Array[Array[Vec3F]] = []
  let belt_backs : Array[Vec3F] = []
  for (y, lift) in [(0.375F, 0.026F), (0.425F, 0.026F)] {
    let ring : Array[Vec3F] = []
    for column in 0..<33 {
      ring.push(odin_coat(axon, y, Float::from_int(column) / 32.0F, lift))
    }
    belt.push(ring)
    belt_backs.push(s_v(0.0F, y, 0.0F))
  }
  s_loft(steel, belt, belt_backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_BOOT,
      0.1F + Float::from_int(j) / 40.0F,
      0.2F + Float::from_int(i) / 4.0F,
    )
  })
  folk_merge(mesh, sle_bound(steel, odin_trunk_weights))
  let grips = RainOdinGrips::{ rein: Vec3F::zero(), spear: Vec3F::zero(), }
  for
    (side, arm, fore, hand, thumb) in [
      (-1.0F, RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L, 1.0F),
      (1.0F, RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R, -1.0F),
    ] {
    let shoulder = joints[arm]
    let elbow = joints[fore]
    let wrist = joints[hand]
    let weights = odin_chain_weights(arm, fore, hand, shoulder, elbow, wrist)
    let along = vector_normalize(vector_sub(elbow, shoulder))
    let outward = vector_normalize(
      vector_sub(s_v(side, 0.0F, 0.0F), vector_scale(along, along.x * side)),
    )
    let across = vector_normalize(vector_cross(along, outward))
    let limb = s_sink_new(60000, true)
    for lame in 0..<3 {
      let plate : Array[Array[Vec3F]] = []
      let plate_backs : Array[Vec3F] = []
      for row in 0..<4 {
        let t = Float::from_int(row) / 3.0F
        let reach = 0.02F +
          Float::from_int(lame) * 0.10F +
          t * (0.15F - Float::from_int(lame) * 0.015F)
        let radius = 0.165F + Float::from_int(lame) * 0.017F + t * 0.014F
        let centre = vector_add(shoulder, vector_scale(along, reach))
        let ring : Array[Vec3F] = []
        for column in 0..<13 {
          let angle = (Float::from_int(column) / 6.0F - 1.0F) * 2.1F
          ring.push(
            vector_add(
              centre,
              vector_add(
                vector_scale(outward, radius * s_cos(angle)),
                vector_scale(across, radius * s_sin(angle)),
              ),
            ),
          )
        }
        plate.push(ring)
        plate_backs.push(shoulder)
      }
      s_loft(limb, plate, plate_backs, false, fn(i : Int32, j : Int32) {
        skin_uv(
          plan,
          ODN_SK_METAL,
          0.02F + Float::from_int(j) / 60.0F,
          0.30F + Float::from_int(lame) * 0.07F + Float::from_int(i) / 57.0F,
        )
      })
    }
    let bracer = s_sink_new(60000, true)
    skin_limb(
      bracer,
      plan,
      odin_limb(shoulder, elbow, 0.36F, 0.94F, [
        0.108F, 0.104F, 0.096F, 0.088F, 0.086F,
      ]),
      10,
      12,
      ODN_SK_METAL,
      a_from=0.34F,
      a_to=0.46F,
    )
    odin_joint_ball(
      bracer,
      plan,
      elbow,
      s_v(0.088F, 0.088F, 0.088F),
      0.46F,
      0.50F,
    )
    skin_limb(
      bracer,
      plan,
      odin_limb(elbow, wrist, 0.06F, 0.92F, [
        0.090F, 0.098F, 0.092F, 0.078F, 0.068F,
      ]),
      10,
      12,
      ODN_SK_METAL,
      a_from=0.50F,
      a_to=0.62F,
    )
    let cuff = s_sink_new(60000, true)
    let grip = if side < 0.0F {
      s_v(0.05F, -0.55F, 0.83F)
    } else {
      s_v(0.0F, 1.0F, 0.0F)
    }
    let inner = if side < 0.0F {
      s_v(0.35F, -1.0F, -0.2F)
    } else {
      s_v(-1.0F, 0.0F, 0.0F)
    }
    let closed = odin_fist(cuff, plan, wrist, elbow, grip, inner, thumb)
    if side < 0.0F {
      grips.rein = closed
    } else {
      grips.spear = closed
    }
    folk_merge(mesh, sle_bound(limb, weights))
    folk_merge(mesh, sle_bound(bracer, weights))
    folk_merge(mesh, skin_bound(cuff, hand, hand, fn(_p : Vec3F) { 0.0F }))
  }
  for
    (thigh, shin, foot) in [
      (RAIN_F_THIGH_L, RAIN_F_SHIN_L, RAIN_F_FOOT_L),
      (RAIN_F_THIGH_R, RAIN_F_SHIN_R, RAIN_F_FOOT_R),
    ] {
    let hip = joints[thigh]
    let knee = joints[shin]
    let ankle = joints[foot]
    let leg = s_sink_new(60000, true)
    skin_limb(
      leg,
      plan,
      odin_limb(hip, knee, 0.12F, 0.86F, [
        0.162F, 0.160F, 0.150F, 0.132F, 0.124F,
      ]),
      10,
      12,
      ODN_SK_METAL,
      a_from=0.66F,
      a_to=0.76F,
    )
    odin_joint_ball(leg, plan, knee, s_v(0.118F, 0.112F, 0.118F), 0.76F, 0.80F)
    skin_limb(
      leg,
      plan,
      odin_limb(knee, ankle, 0.07F, 0.96F, [0.116F, 0.120F, 0.100F, 0.078F]),
      10,
      12,
      ODN_SK_METAL,
      a_from=0.80F,
      a_to=0.92F,
    )
    odin_sabaton(leg, plan, ankle, ODN_SK_METAL, 0.0F)
    folk_merge(
      mesh,
      sle_bound(leg, odin_chain_weights(thigh, shin, foot, hip, knee, ankle)),
    )
  }
  // the helm: a dome over the head from a brow that stands over the eyes down
  // to a rim that drops at the sides and the back, a nose bracer down the
  // bridge of the nose, and two cheek plates hanging from the rim
  let helm = s_sink_new(40000, true)
  let dome : Array[Array[Vec3F]] = []
  let dome_backs : Array[Vec3F] = []
  for row in 0..<9 {
    let t = Float::from_int(row) / 8.0F
    let ring : Array[Vec3F] = []
    for column in 0..<33 {
      let a = Float::from_int(column) / 32.0F
      let frontness = 1.0F - s_abs(a - 0.5F) * 2.0F
      let rim = 1.29F + 0.085F * o_pow(frontness, 3.0F)
      ring.push(
        odin_coat(axon, rim + (1.556F - rim) * t, a, 0.016F + 0.006F * t),
      )
    }
    dome.push(ring)
    dome_backs.push(s_v(0.0F, 1.40F, -0.01F))
  }
  s_loft(helm, dome, dome_backs, true, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      0.52F + Float::from_int(j) / 70.0F,
      0.04F + Float::from_int(i) / 47.0F,
    )
  })
  let nose : Array[Array[Vec3F]] = []
  let nose_backs : Array[Vec3F] = []
  for row in 0..<6 {
    let t = Float::from_int(row) / 5.0F
    let y = 1.385F - 0.10F * t
    nose.push([
      odin_coat(axon, y, 0.484F, 0.016F),
      odin_coat(axon, y, 0.5F, 0.050F - 0.012F * t),
      odin_coat(axon, y, 0.516F, 0.016F),
    ])
    nose_backs.push(s_v(0.0F, y, -0.01F))
  }
  s_loft(helm, nose, nose_backs, false, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      ODN_SK_METAL,
      0.02F + Float::from_int(j) / 50.0F,
      0.04F + Float::from_int(i) / 83.0F,
    )
  })
  for (from, to) in [(0.08F, 0.24F), (0.76F, 0.92F)] {
    let plate : Array[Array[Vec3F]] = []
    let plate_backs : Array[Vec3F] = []
    for row in 0..<4 {
      let t = Float::from_int(row) / 3.0F
      let y = 1.33F - 0.13F * t
      let ring : Array[Vec3F] = []
      for column in 0..<9 {
        ring.push(
          odin_coat(
            axon,
            y,
            from + (to - from) * Float::from_int(column) / 8.0F,
            0.018F + 0.006F * t,
          ),
        )
      }
      plate.push(ring)
      plate_backs.push(s_v(0.0F, y, -0.01F))
    }
    s_loft(helm, plate, plate_backs, false, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        ODN_SK_METAL,
        0.30F + Float::from_int(j) / 40.0F,
        0.04F + Float::from_int(i) / 100.0F,
      )
    })
  }
  folk_merge(
    mesh,
    skin_bound(helm, RAIN_F_HEAD, RAIN_F_HEAD, fn(_p : Vec3F) { 0.0F }),
  )
  (mesh, grips)
}

///|
// the gold on his armour: the piping of the breastplate's neck, a rib down its
// centre under a roundel, the hems of the faulds, a rivet on each lame of each
// pauldron, a strip over each gauntlet's knuckles, and on the helm a brow band
// and a crest from the brow over the crown to the back
fn odin_gold(plan : SkinPlan, joints : Array[Vec3F]) -> FolkMesh {
  let axon = odin_axon()
  let mesh = folk_mesh_new()
  let trunk = s_sink_new(40000, true)
  let neck : Array[Vec3F] = []
  for column in 0..<17 {
    let arc = Float::from_int(column) / 8.0F - 1.0F
    neck.push(
      odin_coat(
        axon,
        1.0F - 0.075F * (1.0F - arc * arc),
        0.5F + arc * 0.20F,
        0.036F,
      ),
    )
  }
  rain_odin_hose(trunk, neck, 21, fn(_t : Float) -> Float { 0.009F }, 6)
  let rib : Array[Vec3F] = []
  for k in 0..<9 {
    rib.push(
      odin_coat(axon, 0.44F + 0.30F * Float::from_int(k) / 8.0F, 0.5F, 0.040F),
    )
  }
  rain_odin_hose(trunk, rib, 11, fn(_t : Float) -> Float { 0.010F }, 6)
  let roundel = odin_coat(axon, 0.78F, 0.5F, 0.040F)
  s_disc(
    trunk,
    roundel,
    vector_normalize(vector_sub(roundel, s_v(0.0F, 0.78F, 0.0F))),
    0.0F,
    0.075F,
    16,
    fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        ODN_SK_GOLD,
        Float::from_int(j) / 40.0F,
        Float::from_int(i) / 32.0F,
      )
    },
  )
  for lame in 0..<3 {
    let hem : Array[Vec3F] = []
    for column in 0..<21 {
      let arc = Float::from_int(column) / 10.0F - 1.0F
      hem.push(
        odin_coat(
          axon,
          0.29F - Float::from_int(lame) * 0.105F + 0.014F * s_cos(arc * 15.7F),
          0.5F + arc * 0.38F,
          0.040F + Float::from_int(lame) * 0.014F,
        ),
      )
    }
    rain_odin_hose(trunk, hem, 25, fn(_t : Float) -> Float { 0.006F }, 5)
  }
  folk_merge(mesh, sle_bound(trunk, odin_trunk_weights))
  let helm = s_sink_new(20000, true)
  let brow : Array[Vec3F] = []
  for column in 0..<15 {
    brow.push(
      odin_coat(
        axon,
        1.376F,
        0.20F + 0.60F * Float::from_int(column) / 14.0F,
        0.034F,
      ),
    )
  }
  rain_odin_hose(helm, brow, 17, fn(_t : Float) -> Float { 0.010F }, 6)
  let crest : Array[Vec3F] = []
  for
    (y, a) in [
      (1.405F, 0.70F),
      (1.470F, 0.615F),
      (1.525F, 0.50F),
      (1.470F, 0.385F),
      (1.405F, 0.30F),
    ] {
    crest.push(odin_coat(axon, y, a, 0.030F))
  }
  rain_odin_hose(helm, crest, 13, fn(_t : Float) -> Float { 0.014F }, 6)
  folk_merge(
    mesh,
    skin_bound(helm, RAIN_F_HEAD, RAIN_F_HEAD, fn(_p : Vec3F) { 0.0F }),
  )
  for
    (arm, fore, hand) in [
      (RAIN_F_ARM_L, RAIN_F_FORE_L, RAIN_F_HAND_L),
      (RAIN_F_ARM_R, RAIN_F_FORE_R, RAIN_F_HAND_R),
    ] {
    let shoulder = joints[arm]
    let elbow = joints[fore]
    let wrist = joints[hand]
    let along = vector_normalize(vector_sub(elbow, shoulder))
    let side = if shoulder.x >= 0.0F { 1.0F } else { -1.0F }
    let outward = vector_normalize(
      vector_sub(s_v(side, 0.0F, 0.0F), vector_scale(along, along.x * side)),
    )
    let across = vector_normalize(vector_cross(along, outward))
    let studs = s_sink_new(20000, true)
    for lame in 0..<3 {
      for column in [1, 3, 5, 7, 9, 11] {
        let angle = (Float::from_int(column) / 6.0F - 1.0F) * 2.1F
        let reach = 0.17F + Float::from_int(lame) * 0.085F
        let radius = 0.179F + Float::from_int(lame) * 0.017F
        let at = vector_add(
          vector_add(shoulder, vector_scale(along, reach)),
          vector_add(
            vector_scale(outward, radius * s_cos(angle)),
            vector_scale(across, radius * s_sin(angle)),
          ),
        )
        let normal = vector_normalize(vector_sub(at, shoulder))
        s_disc(
          studs,
          vector_add(at, vector_scale(normal, 0.004F)),
          normal,
          0.0F,
          0.018F,
          8,
          fn(i : Int32, j : Int32) {
            skin_uv(
              plan,
              ODN_SK_GOLD,
              0.1F + Float::from_int(j) / 20.0F,
              0.1F + Float::from_int(i) / 16.0F,
            )
          },
        )
      }
    }
    let knuckles = vector_add(wrist, vector_scale(along, 0.19F))
    let knuckle_sink = s_sink_new(4000, true)
    rain_odin_hose(
      knuckle_sink,
      [
        vector_sub(knuckles, vector_scale(across, 0.052F)),
        knuckles,
        vector_add(knuckles, vector_scale(across, 0.052F)),
      ],
      7,
      fn(_t : Float) -> Float { 0.008F },
      6,
    )
    folk_merge(
      mesh,
      sle_bound(
        studs,
        odin_chain_weights(arm, fore, hand, shoulder, elbow, wrist),
      ),
    )
    folk_merge(
      mesh,
      skin_bound(knuckle_sink, hand, hand, fn(_p : Vec3F) { 0.0F }),
    )
  }
  mesh
}

///|
// the runes that burn on the breastplate round the roundel, strokes of the
// elder futhark
fn odin_runes() -> FolkMesh {
  let axon = odin_axon()
  let sink = s_sink_new(30000, true)
  for
    (glyph, a, y) in [
      (0, 0.40F, 0.82F),
      (1, 0.60F, 0.82F),
      (2, 0.40F, 0.66F),
      (3, 0.60F, 0.66F),
      (4, 0.5F, 0.52F),
      (5, 0.5F, 0.92F),
    ] {
    let centre = odin_coat(axon, y, a, 0.040F)
    let across = vector_normalize(
      vector_sub(
        odin_coat(axon, y, a + 0.02F, 0.040F),
        odin_coat(axon, y, a - 0.02F, 0.040F),
      ),
    )
    let up = vector_normalize(
      vector_sub(
        odin_coat(axon, y + 0.02F, a, 0.040F),
        odin_coat(axon, y - 0.02F, a, 0.040F),
      ),
    )
    let strokes : Array[(Float, Float, Float, Float)] = if glyph == 0 {
      [
        (0.0F, -1.0F, 0.0F, 1.0F),
        (0.0F, 1.0F, 0.7F, 0.3F),
        (0.0F, -0.2F, 0.7F, -0.9F),
      ]
    } else if glyph == 1 {
      [
        (0.0F, -1.0F, 0.0F, 1.0F),
        (0.0F, 1.0F, -0.7F, 0.3F),
        (0.0F, -0.2F, -0.7F, -0.9F),
      ]
    } else if glyph == 2 {
      [
        (-0.6F, -1.0F, -0.6F, 1.0F),
        (0.6F, -1.0F, 0.6F, 1.0F),
        (-0.6F, 1.0F, 0.6F, -1.0F),
      ]
    } else if glyph == 3 {
      [
        (0.0F, -1.0F, 0.0F, 1.0F),
        (0.0F, 0.5F, -0.8F, 1.0F),
        (0.0F, 0.5F, 0.8F, 1.0F),
        (0.0F, -0.5F, -0.8F, -1.0F),
        (0.0F, -0.5F, 0.8F, -1.0F),
      ]
    } else if glyph == 4 {
      [
        (0.0F, -1.0F, 0.0F, 1.0F),
        (0.0F, 1.0F, -0.8F, 0.2F),
        (0.0F, -1.0F, 0.8F, -0.2F),
      ]
    } else {
      [
        (0.0F, -1.0F, 0.0F, 1.0F),
        (0.0F, 1.0F, 0.8F, 0.2F),
        (0.0F, -1.0F, -0.8F, -0.2F),
      ]
    }
    for (ax, ay, bx, by) in strokes {
      let from = vector_add(
        centre,
        vector_add(
          vector_scale(across, ax * 0.030F),
          vector_scale(up, ay * 0.030F),
        ),
      )
      let to = vector_add(
        centre,
        vector_add(
          vector_scale(across, bx * 0.030F),
          vector_scale(up, by * 0.030F),
        ),
      )
      rain_odin_line(sink, from, to, 0.0075F, sides=5)
    }
  }
  sle_bound(sink, odin_trunk_weights)
}

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn odin_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == ODN_SK_BODY {
    (0, 0, 320, 512)
  } else if region == ODN_SK_HAIR {
    (320, 0, 128, 256)
  } else if region == ODN_SK_LIMB {
    (448, 0, 128, 256)
  } else if region == ODN_SK_BOOT {
    (576, 0, 128, 128)
  } else if region == ODN_SK_EYE {
    (704, 0, 96, 96)
  } else if region == ODN_SK_RAMP {
    (800, 0, 64, 32)
  } else if region == ODN_SK_METAL {
    (320, 256, 256, 256)
  } else if region == ODN_SK_GOLD {
    (576, 256, 192, 128)
  } else if region == ODN_SK_CLOAK {
    (576, 384, 192, 128)
  } else {
    (768, 256, 256, 256)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts
fn odin_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == ODN_SK_BODY {
    (0.8F, 1.55F, 0.0012F)
  } else if region == ODN_SK_HAIR {
    (0.22F, 0.36F, 0.002F)
  } else if region == ODN_SK_LIMB {
    (0.55F, 0.50F, 0.0015F)
  } else if region == ODN_SK_BOOT {
    (0.12F, 0.34F, 0.001F)
  } else if region == ODN_SK_METAL {
    (0.6F, 0.6F, 0.0008F)
  } else if region == ODN_SK_GOLD {
    (0.6F, 0.4F, 0.0004F)
  } else if region == ODN_SK_CLOAK {
    (1.2F, 1.6F, 0.002F)
  } else if region == ODN_SK_FUR {
    (0.4F, 0.3F, 0.003F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
// the face, on the front of the head's share of the axon: `a` rounds it from
// the jaw's right (a little past the face's middle toward 1/2 + ...) and `b`
// runs from under the jaw to the crown. The sockets are shaded, the brows grey,
// the lips muted, the nostrils dark, a pale scar runs through the right eye's
// lid, and the scalp under the helm is hair
fn odin_face_colour(a : Float, b : Float) -> Int32 {
  let weather = s_value_noise(a * 40.0F, b * 60.0F, 8, 601) - 0.5F
  let mut colour = skin_shade(ODN_SKIN, 1.0F + 0.10F * weather)
  let aside = s_abs(a - 0.5F)
  // the eye nearer: the left at 0.4125, the right at 0.5875
  let near = s_abs(aside - 0.0875F)
  let at_eye = 1.0F - s_sstep(0.012F, 0.036F, s_abs(b - 0.744F))
  let socket = (1.0F - s_sstep(0.030F, 0.080F, near)) *
    (1.0F - s_sstep(0.014F, 0.040F, s_abs(b - 0.744F)))
  colour = s_mix_colour(colour, 0x7E6450, 0.45F * socket)
  colour = s_mix_colour(
    colour,
    0xB48C78,
    (1.0F - s_sstep(0.012F, 0.030F, near)) * at_eye * 0.6F,
  )
  let brow = (1.0F - s_sstep(0.040F, 0.062F, near)) *
    (1.0F - s_sstep(0.006F, 0.014F, s_abs(b - 0.772F)))
  colour = s_mix_colour(colour, 0x9A9EA6, brow)
  let lips = (1.0F - s_sstep(0.020F, 0.030F, aside)) *
    (1.0F - s_sstep(0.004F, 0.008F, s_abs(b - 0.662F)))
  colour = s_mix_colour(colour, 0x8E6256, lips * 0.8F)
  let mouth = (1.0F - s_sstep(0.018F, 0.030F, aside)) *
    (1.0F - s_sstep(0.0008F, 0.0022F, s_abs(b - 0.6585F)))
  colour = s_mix_colour(colour, 0x4A3028, mouth)
  let nostril = (1.0F - s_sstep(0.003F, 0.007F, s_abs(aside - 0.030F))) *
    (1.0F - s_sstep(0.002F, 0.005F, s_abs(b - 0.703F)))
  colour = s_mix_colour(colour, 0x2A1C16, nostril)
  // the scar, from the brow over the right eye down through its lid
  let scar_line = 0.585F - 0.010F * (0.80F - b) / 0.11F
  let scar = (1.0F - s_sstep(0.0050F, 0.0110F, s_abs(a - scar_line))) *
    s_sstep(0.685F, 0.695F, b) *
    (1.0F - s_sstep(0.795F, 0.805F, b))
  colour = s_mix_colour(colour, 0xC9B5A8, scar * 0.8F)
  // the lines of the forehead
  for line in [0.800F, 0.815F, 0.830F] {
    let wrinkle = (1.0F - s_sstep(0.0020F, 0.0040F, s_abs(b - line))) *
      (1.0F - s_sstep(0.050F, 0.070F, aside))
    colour = s_mix_colour(colour, 0x8A6A55, wrinkle * 0.5F)
  }
  // the beard's shadow on the jaw
  let stubble = s_sstep(0.585F, 0.60F, b) *
    (1.0F - s_sstep(0.68F, 0.70F, b)) *
    (1.0F - s_sstep(0.17F, 0.21F, aside))
  colour = s_mix_colour(colour, 0x6E7076, stubble * 0.45F)
  // the scalp: hair above the forehead's line, and down the nape at the back
  let scalp = s_sstep(ODN_SCALP, ODN_SCALP + 0.017F, b) *
    s_sstep(0.075F, 0.085F, aside) +
    s_sstep(0.880F, 0.890F, b)
  let nape = s_sstep(0.060F, 0.090F, aside) *
    s_sstep(0.420F, 0.45F, b) *
    (1.0F - s_sstep(0.560F, 0.590F, b))
  colour = s_mix_colour(colour, ODN_HAIR, s_clamp01(scalp) * 0.9F + nape * 0.5F)
  colour
}

///|
// the body of the axon: the trousers' leather on the seat, the tunic's wool up
// the trunk with a weave, the skin of the neck and of the face
fn odin_body_colour(a : Float, b : Float) -> Int32 {
  if b >= ODN_JAW {
    odin_face_colour(a, b)
  } else if b >= ODN_NECK {
    let weather = s_value_noise(a * 30.0F, b * 50.0F, 8, 603) - 0.5F
    skin_shade(ODN_SKIN, 1.0F + 0.08F * weather)
  } else if b < 0.125F {
    let crease = s_value_noise(a * 50.0F, b * 80.0F, 8, 605) - 0.5F
    skin_shade(ODN_LEATHER, 1.0F + 0.12F * crease)
  } else {
    let weave = s_value_noise(a * 160.0F, b * 240.0F, 8, 607) - 0.5F
    skin_shade(ODN_WOOL, 1.0F + 0.16F * weave)
  }
}

///|
fn odin_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
// the visible hemisphere of the eyeball projected onto a disc: a wide dark
// pupil in a pale grey-blue iris with radial streaks, a rim, and one painted
// catchlight
fn odin_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.405F
  let hv = b - 0.63F
  if hl * hl + hv * hv < 0.0032F {
    0xFFFFFF
  } else {
    let wide = (a - 0.5F) / 0.30F * ((a - 0.5F) / 0.30F) +
      (b - 0.5F) * (b - 0.5F)
    let r = odin_eye_radius(a, b)
    if wide < 0.09F {
      0x05070A
    } else if r < 0.50F {
      let angle = s_atan2(b - 0.5F, a - 0.5F)
      skin_shade(0x8FA6B6, 1.0F + 0.12F * s_sin(19.0F * angle + 0.5F))
    } else if r < 0.60F {
      0x2A2A2E
    } else {
      0xB9B3AB
    }
  }
}

///|
fn odin_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn odin_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == ODN_SK_BODY {
    odin_body_colour(a, b)
  } else if region == ODN_SK_HAIR {
    let streak = s_value_noise(a * 3.0F, b * 24.0F, 8, 621) - 0.5F
    let root = s_sstep(0.0F, 0.12F, a)
    s_mix_colour(
      skin_shade(0x7E848C, 1.0F + 0.14F * streak),
      skin_shade(ODN_HAIR, 1.0F + 0.14F * streak),
      root,
    )
  } else if region == ODN_SK_LIMB {
    let weave = s_value_noise(a * 120.0F, b * 90.0F, 8, 611) - 0.5F
    let seam = 1.0F - s_sstep(0.004F, 0.012F, s_abs(b - 0.5F))
    s_mix_colour(
      skin_shade(ODN_WOOL, 1.0F + 0.16F * weave),
      0x0C1016,
      seam * 0.6F,
    )
  } else if region == ODN_SK_BOOT {
    let crease = s_value_noise(a * 14.0F, b * 90.0F, 8, 613) - 0.5F
    s_mix_colour(
      skin_shade(ODN_LEATHER, 1.0F + 0.14F * crease),
      0x3A2E24,
      s_sstep(0.62F, 0.70F, a) * 0.5F,
    )
  } else if region == ODN_SK_EYE {
    odin_eye_colour(a, b)
  } else if region == ODN_SK_METAL {
    let brushed = s_value_noise(a * 90.0F, b * 6.0F, 8, 631) - 0.5F
    let edge = 1.0F - s_sstep(0.02F, 0.06F, s_abs(a - 0.5F) * 2.0F)
    let worn = s_sstep(0.94F, 1.0F, s_abs(a - 0.5F) * 2.0F)
    s_mix_colour(
      skin_shade(ODN_STEEL, 1.0F + 0.10F * brushed),
      0x4A5666,
      worn * 0.55F + edge * 0.0F,
    )
  } else if region == ODN_SK_GOLD {
    let grain = s_value_noise(a * 40.0F, b * 40.0F, 8, 633) - 0.5F
    skin_shade(ODN_GOLD, 1.0F + 0.08F * grain)
  } else if region == ODN_SK_CLOAK {
    let weave = s_value_noise(a * 180.0F, b * 240.0F, 8, 635) - 0.5F
    skin_shade(ODN_CLOTH, 1.0F + 0.18F * weave)
  } else if region == ODN_SK_FUR {
    let streak = s_value_noise(a * 24.0F, b * 3.0F, 8, 641) - 0.5F
    s_mix_colour(0x5E646C, 0xA6ACB4, s_clamp01(0.5F + streak))
  } else if region == ODN_SK_RAMP {
    let row = odin_ramp_row(b)
    if row == ODN_RAMP_MARGIN {
      0x1E1512
    } else if row == ODN_RAMP_LID {
      ODN_SKIN
    } else if row == ODN_RAMP_SKIN {
      ODN_SKIN
    } else {
      0x808080
    }
  } else {
    0x808080
  }
}

///|
fn odin_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == ODN_SK_BODY {
    if b >= ODN_JAW {
      0.5F + 0.03F * (s_value_noise(a * 120.0F, b * 180.0F, 8, 651) - 0.5F)
    } else if b >= ODN_NECK {
      0.5F + 0.03F * (s_value_noise(a * 90.0F, b * 130.0F, 8, 653) - 0.5F)
    } else {
      0.5F + 0.06F * (s_value_noise(a * 160.0F, b * 240.0F, 8, 607) - 0.5F)
    }
  } else if region == ODN_SK_HAIR {
    skin_fur(a * 2.0F, b * 7.0F, 1, 1.0F, 623).1
  } else if region == ODN_SK_LIMB {
    0.5F + 0.05F * (s_value_noise(a * 120.0F, b * 90.0F, 8, 611) - 0.5F)
  } else if region == ODN_SK_BOOT {
    0.5F + 0.08F * (s_value_noise(a * 14.0F, b * 90.0F, 8, 613) - 0.5F)
  } else if region == ODN_SK_METAL {
    0.5F + 0.02F * (s_value_noise(a * 90.0F, b * 6.0F, 8, 631) - 0.5F)
  } else if region == ODN_SK_CLOAK {
    0.5F + 0.07F * (s_value_noise(a * 180.0F, b * 240.0F, 8, 635) - 0.5F)
  } else if region == ODN_SK_FUR {
    0.5F + 0.2F * (s_value_noise(a * 24.0F, b * 3.0F, 8, 641) - 0.5F)
  } else {
    0.5F
  }
}

///|
fn odin_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == ODN_SK_BODY {
    if b >= ODN_JAW {
      0.62F
    } else if b >= ODN_NECK {
      0.6F
    } else if b < 0.125F {
      0.5F
    } else {
      0.9F
    }
  } else if region == ODN_SK_HAIR {
    0.6F
  } else if region == ODN_SK_LIMB {
    0.9F
  } else if region == ODN_SK_BOOT {
    0.5F
  } else if region == ODN_SK_EYE {
    if odin_eye_radius(a, b) < 0.60F {
      0.08F
    } else {
      0.8F
    }
  } else if region == ODN_SK_METAL {
    0.36F
  } else if region == ODN_SK_GOLD {
    0.26F
  } else if region == ODN_SK_CLOAK {
    0.92F
  } else if region == ODN_SK_FUR {
    0.95F
  } else if region == ODN_SK_RAMP {
    let row = odin_ramp_row(b)
    if row == ODN_RAMP_MARGIN {
      0.5F
    } else {
      0.62F
    }
  } else {
    0.7F
  }
}

///|
fn odin_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<ODN_SK_REGIONS {
    rects.push(odin_skin_rect(region))
    metrics.push(odin_skin_metric(region))
  }
  SkinPlan::{
    width: 1024,
    height: 512,
    inset: 3.0F,
    rects,
    metrics,
    colour: odin_skin_colour,
    relief: odin_skin_relief,
    rough: odin_skin_rough,
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("odin_skin_debug")
pub fn odin_skin_debug(kind : Int32) -> JsValue {
  let plan = odin_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}

///|
priv struct RainOdinBody {
  root : Int32
  head : Int32
  rein : Vec3F
  spear : Vec3F
}

///|
// Odin on the father's skeleton under `horse`: his root on the saddle, the
// hidden bones where the rig places them in his seated pose, and four skinned
// meshes on them — his body, his armour, its gold and its runes — each with the
// one atlas bound to it
fn rain_odin_bind(state : AppState, horse : Int32) -> RainOdinBody {
  let plan = odin_skin_plan()
  let joints = odin_joints()
  let (armour, grips) = odin_armour(plan, joints)
  let body_mesh = odin_body(plan, joints)
  let gold_mesh = odin_gold(plan, joints)
  let runes_mesh = odin_runes()
  let root = rain_root(state, s_v(0.0F, 1.58F, -0.04F), "God_Odin")
  engine_do(state, "parent", [to_js(root), to_js(horse)])
  let ids : Array[Int32] = [root]
  let slots : Array[JsValue] = [to_js(root)]
  for slot in 1..<RAIN_F_BONES {
    let parent = rain_father_parent(slot)
    let id = sle_bone(
      state,
      ids[parent],
      vector_sub(joints[slot], joints[parent]),
      "God_Odin_Joint",
    )
    ids.push(id)
    slots.push(to_js(id))
  }
  let body_id = folk_mesh_id(state, "rain-odin-body", body_mesh)
  let plate_id = folk_mesh_id(state, "rain-odin-armour", armour)
  let gold_id = folk_mesh_id(state, "rain-odin-gold", gold_mesh)
  let runes_id = folk_mesh_id(state, "rain-odin-runes", runes_mesh)
  let body = rain_mesh_part(
    state,
    root,
    body_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Body",
  )
  let plate = rain_mesh_part(
    state,
    root,
    plate_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Armor",
  )
  let gold = rain_mesh_part(
    state,
    root,
    gold_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Gold",
  )
  let runes = rain_mesh_part(
    state,
    root,
    runes_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Runes",
  )
  for
    (entity, mesh_id, mesh) in [
      (body, body_id, body_mesh),
      (plate, plate_id, armour),
      (gold, gold_id, gold_mesh),
      (runes, runes_id, runes_mesh),
    ] {
    skin_bind(state, plan, "rain-odin-skin", entity)
    folk_skin(state, mesh_id, slots, mesh)
  }
  s_mat(state, body, 0.0F, 0.85F, scatter=0.08F)
  s_mat(state, plate, 0.88F, 0.36F, clearcoat=0.12F)
  s_mat(state, gold, 0.94F, 0.28F, emissive=0.05F)
  s_mat(state, runes, 0.2F, 0.3F, emissive=2.2F)
  RainOdinBody::{
    root,
    head: ids[RAIN_F_HEAD],
    rein: grips.rein,
    spear: grips.spear,
  }
}
