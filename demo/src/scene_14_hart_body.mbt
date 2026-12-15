///|
// The hart, made the way the squirrel was: every part a surface through rings
// by `s_loft`, reading its own rectangle of one skin, and written in a rest
// frame of its own (ahead, up, right) whose origin is the ground under the
// middle of its stance: the soles of its four hooves lie on y = 0. A red deer
// stag after the field guides: a long body deep in the chest, a neck that
// rises from the withers to a long head with a blunt muzzle, large leaf ears
// at the back corners of the skull behind the antlers, eyes well to the sides,
// legs long and thin below the knee, a short tail, and antlers of bone that
// sweep back and up with a brow tine, a bez, a trez and a crown fork.
//
// Its body is one surface, the axon: a table of stations read from the rump's
// pole to the nose, each where the spine passes and how tall and how wide the
// section is there, run through as splines and lofted. The head is not a part
// set on the neck but the front of that surface, and what makes a head of it —
// the muzzle, the cheeks, a socket round each eye under a brow, the chin and
// the nose's pad — are strokes on it.

///|
// the rings read between two stations of the axon, and the points round each
const HRT_AXON_STEPS : Int32 = 4

///|
const HRT_AXON_SIDES : Int32 = 40

///|
// the eye looks out along an axis 39 degrees forward from the side of the head
// and 7 up
const HRT_EYE_AXIS_X : Float = 0.66F

///|
const HRT_EYE_AXIS_Y : Float = 0.12F

///|
const HRT_EYE_AXIS_Z : Float = 0.74F

///|
// the eyeball's centre stands this far out from the head's, which puts it on
// the surface of the skull, so what shows of it is a dome in its socket (at
// 0.075 it sat inside the skull and never showed)
const HRT_EYE_OUT : Float = 0.1F

///|
const HRT_EYE_UNDER : Float = 0.9F

///|
const HRT_EYE_SWEEP : Float = 1.75F

///|
const HRT_EYE_REACH : Float = 2.4F

///|
const HRT_EYE_CORNER : Float = 2.9F

///|
fn hrt_head_centre() -> Vec3F {
  s_v(0.9F, 1.45F, 0.0F)
}

///|
fn hrt_hip_centre() -> Vec3F {
  s_v(-0.48F, 0.98F, 0.0F)
}

///|
fn hrt_shoulder_centre() -> Vec3F {
  s_v(0.34F, 1.0F, 0.0F)
}

///|
// The axon's stations: where its spine passes and the half height and the half
// width of its section, read like a table off a stag's side and front views.
// From the rump's pole down the barrel, deep through the chest, up a neck
// that rises at half a right angle to a skull longer than it is wide, and out
// along a muzzle that tapers to the nose. Near each pole the sections shrink
// as a sphere's would, so the ends are round and not caps
fn hrt_axon_stations() -> Array[(Vec3F, Vec3F)] {
  let stations : Array[(Vec3F, Vec3F)] = []
  for
    (at, size) in [
      (s_v(-0.74F, 1.0F, 0.0F), s_v(0.0F, 0.0F, 0.0F)),
      (s_v(-0.72F, 1.0F, 0.0F), s_v(0.06F, 0.07F, 0.0F)),
      (s_v(-0.67F, 1.0F, 0.0F), s_v(0.125F, 0.14F, 0.0F)),
      (s_v(-0.57F, 1.01F, 0.0F), s_v(0.185F, 0.175F, 0.0F)),
      (s_v(-0.44F, 1.02F, 0.0F), s_v(0.215F, 0.18F, 0.0F)),
      (s_v(-0.22F, 1.025F, 0.0F), s_v(0.22F, 0.17F, 0.0F)),
      (s_v(0.0F, 1.035F, 0.0F), s_v(0.225F, 0.165F, 0.0F)),
      (s_v(0.2F, 1.05F, 0.0F), s_v(0.228F, 0.15F, 0.0F)),
      (s_v(0.36F, 1.09F, 0.0F), s_v(0.2F, 0.125F, 0.0F)),
      (s_v(0.46F, 1.16F, 0.0F), s_v(0.15F, 0.115F, 0.0F)),
      (s_v(0.56F, 1.27F, 0.0F), s_v(0.12F, 0.1F, 0.0F)),
      (s_v(0.66F, 1.37F, 0.0F), s_v(0.1F, 0.09F, 0.0F)),
      (s_v(0.76F, 1.45F, 0.0F), s_v(0.09F, 0.085F, 0.0F)),
      (s_v(0.86F, 1.48F, 0.0F), s_v(0.095F, 0.088F, 0.0F)),
      (s_v(0.95F, 1.47F, 0.0F), s_v(0.088F, 0.088F, 0.0F)),
      (s_v(1.02F, 1.44F, 0.0F), s_v(0.08F, 0.078F, 0.0F)),
      (s_v(1.09F, 1.385F, 0.0F), s_v(0.068F, 0.068F, 0.0F)),
      (s_v(1.16F, 1.32F, 0.0F), s_v(0.058F, 0.058F, 0.0F)),
      (s_v(1.22F, 1.265F, 0.0F), s_v(0.05F, 0.048F, 0.0F)),
      (s_v(1.255F, 1.235F, 0.0F), s_v(0.032F, 0.034F, 0.0F)),
      (s_v(1.27F, 1.22F, 0.0F), s_v(0.0F, 0.0F, 0.0F)),
    ] {
    stations.push((at, size))
  }
  stations
}

///|
// The strokes, on the axon's own surface. A swell or a press-in is a share of
// a direction's own reach: it is whole where the surface faces that way and
// falls smoothly to nothing before it turns aside, so strokes blend into the
// form and never leave a seam. The haunches are the thighs, the shoulders the
// blades over each foreleg, the brisket stands down and forward of the chest.
// On the head the muzzle stands forward and gathers to the nose, the cheeks
// fill out below and behind each eye, the eye sits in a press-in that reaches
// as far as its lids, and a brow stands over it
fn hrt_axon_stroke(point : Vec3F) -> Vec3F {
  let mut out = point
  let hip = vector_normalize(vector_sub(point, hrt_hip_centre()))
  let shoulder = vector_normalize(vector_sub(point, hrt_shoulder_centre()))
  for side in [1.0F, -1.0F] {
    let haunch = s_peak(hip, s_v(-0.45F, -0.45F, side * 0.77F), 2)
    out = vector_add(out, vector_scale(hip, 0.04F * haunch))
    let blade = s_peak(shoulder, s_v(0.2F, 0.3F, side * 0.93F), 2)
    out = vector_add(out, vector_scale(shoulder, 0.025F * blade))
  }
  let brisket = s_peak(shoulder, s_v(0.8F, -0.6F, 0.0F), 2)
  out = vector_add(out, vector_scale(shoulder, 0.02F * brisket))
  let face = vector_normalize(vector_sub(point, hrt_head_centre()))
  let muzzle = s_peak(face, s_v(1.0F, -0.15F, 0.0F), 3)
  let chin = s_peak(face, s_v(0.8F, -0.6F, 0.0F), 3)
  let pad = s_peak(face, s_v(1.0F, 0.1F, 0.0F), 3)
  out = vector_add(
    out,
    vector_scale(
      face,
      0.022F * muzzle * muzzle + 0.008F * chin * chin + 0.012F * pad * pad * pad,
    ),
  )
  for side in [1.0F, -1.0F] {
    let cheek = s_peak(face, s_v(0.35F, -0.5F, side * 0.72F), 2)
    let brow = s_peak(face, s_v(0.3F, 0.85F, side * 0.4F), 2)
    // the socket: a press-in a little wider than the lids, measured from the
    // eye's centre, so it never reaches the muzzle or the neck
    let off = vector_sub(point, hrt_eye_centre(side))
    let socket = 1.0F -
      s_sstep(
        0.03F,
        0.045F,
        (off.x * off.x + off.y * off.y + off.z * off.z).sqrt(),
      )
    out = vector_add(
      out,
      vector_scale(face, 0.016F * cheek - 0.007F * socket + 0.012F * brow),
    )
  }
  out
}

///|
// the hart's axon, and its coat at a point of it after the strokes
fn hrt_axon() -> SkinAxon {
  skin_axon(hrt_axon_stations(), HRT_AXON_STEPS)
}

///|
fn hrt_animal_axon(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  skin_axon_loft(sink, plan, axon, HRT_SK_AXON, HRT_AXON_SIDES, hrt_axon_stroke)
}

///|
// The eye looks out along an axis 39 degrees round from the nose and 7 up: a
// deer's eyes sit well to the sides of its head
fn hrt_eye_frame(side : Float) -> EyeFrame {
  let rest = s_v(HRT_EYE_AXIS_X, HRT_EYE_AXIS_Y, HRT_EYE_AXIS_Z * side)
  s_eye_frame(hrt_eye_centre(side), rest, s_v(0.0F, 1.0F, 0.0F))
}

///|
fn hrt_eye_centre(side : Float) -> Vec3F {
  vector_add(
    hrt_head_centre(),
    vector_scale(
      s_v(HRT_EYE_AXIS_X, HRT_EYE_AXIS_Y, HRT_EYE_AXIS_Z * side),
      HRT_EYE_OUT,
    ),
  )
}

///|
fn hrt_eye_lower(beta : Float) -> Float {
  s_eye_margin(beta, HRT_EYE_UNDER)
}

///|
// the texture of a lid's rows: its margin is the margin colour whole, the next
// row half of it and the rest lid
fn hrt_lid_row_uv(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, HRT_SK_RAMP, HRT_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, HRT_SK_RAMP, HRT_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, HRT_SK_RAMP, HRT_RAMP_LID, 0.5F)
  }
}

///|
// the eyeball's cap with the iris painted round its axis, the lower lid, and
// the upper lid's shell, which `lid` 1 shuts over the whole opening
fn hrt_animal_eye(
  sink : MeshSink,
  plan : SkinPlan,
  side : Float,
  lid : Float,
) -> Unit {
  let eye = hrt_eye_frame(side)
  s_eye_cap(sink, eye, 0.026F, 1.7453F, 7, 14, fn(alpha : Float, beta : Float) {
    skin_uv(
      plan,
      HRT_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
  s_eye_lid(
    sink,
    eye,
    hrt_eye_lower,
    fn(beta : Float) -> Float { hrt_eye_lower(beta) + 1.1F },
    HRT_EYE_CORNER,
    6.2831853F - HRT_EYE_CORNER,
    0.028F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { hrt_lid_row_uv(plan, j) },
  )
  s_eye_shell(
    sink,
    eye,
    lid,
    hrt_eye_lower,
    HRT_EYE_SWEEP,
    HRT_EYE_REACH,
    HRT_EYE_CORNER,
    6.2831853F - HRT_EYE_CORNER,
    0.029F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { hrt_lid_row_uv(plan, j) },
  )
}

///|
// an ear: a long leaf that stands up from the back corner of the skull, behind
// the antlers, and leans out and back, bowed away from its cup so the cup
// opens outward, forward and up
fn hrt_animal_ear(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let base = hrt_ear_base(side)
  let top = s_v(0.72F, 1.72F, side * 0.19F)
  let axis = vector_normalize(vector_sub(top, base))
  let reach = vector_sub(top, base)
  let opening = s_v(0.55F, 0.25F, side * 0.8F)
  let cup = vector_normalize(
    vector_sub(opening, vector_scale(axis, s_dot(opening, axis))),
  )
  let across = vector_cross(cup, axis)
  let leaf = fn(s : Float) -> Float {
    0.016F * (1.0F - s) +
    0.07F * o_pow(s_sin(3.1415927F * s), 0.7F) * (1.0F - 0.15F * s) +
    0.001F
  }
  let centre = fn(s : Float) -> Vec3F {
    vector_add(
      vector_add(base, vector_scale(reach, s)),
      vector_scale(cup, -0.02F * s_sin(3.1415927F * s)),
    )
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=8 {
    let s = Float::from_int(k) / 8.0F
    rings.push(
      s_ring(
        centre(s),
        across,
        cup,
        leaf(s),
        0.005F + 0.005F * s_sin(3.1415927F * s),
        12,
        2,
      ),
    )
    backs.push(vector_sub(centre(s), vector_scale(axis, 0.012F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      HRT_SK_EAR,
      Float::from_int(i) / 8.0F,
      Float::from_int(j) / 12.0F,
    )
  })
}

///|
// The foreleg comes out of the underside of the chest, back to the elbow,
// forward to the knee, and straight down a thin cannon to the fetlock and a
// cloven hoof. A limb's first stations are well inside the body and its last
// is near a point, so neither of its open ends shows: with its root at the
// side of the chest the upper arm stood out of the flank like a sleeve (the
// squirrel's legs did the same)
fn hrt_foreleg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let s = side
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.36F, 1.05F, s * 0.07F), 0.065F),
      (s_v(0.37F, 0.92F, s * 0.1F), 0.06F),
      (s_v(0.36F, 0.74F, s * 0.112F), 0.046F),
      (s_v(0.37F, 0.5F, s * 0.112F), 0.028F),
      (s_v(0.375F, 0.26F, s * 0.108F), 0.021F),
      (s_v(0.38F, 0.13F, s * 0.106F), 0.025F),
      (s_v(0.385F, 0.07F, s * 0.105F), 0.022F),
    ],
    22,
    12,
    HRT_SK_LEG,
  )
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.385F, 0.08F, s * 0.105F), 0.026F),
      (s_v(0.405F, 0.035F, s * 0.105F), 0.035F),
      (s_v(0.425F, 0.0F, s * 0.105F), 0.037F),
    ],
    5,
    10,
    HRT_SK_HOOF,
  )
}

///|
// The hindleg: a thigh that fills the haunch, forward to the stifle, back to
// the hock, which is the joint a deer stands on with its leg bent, and down a
// cannon to the fetlock and the hoof
fn hrt_hindleg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let s = side
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.52F, 1.0F, s * 0.08F), 0.1F),
      (s_v(-0.46F, 0.9F, s * 0.11F), 0.095F),
      (s_v(-0.4F, 0.8F, s * 0.135F), 0.082F),
      (s_v(-0.34F, 0.72F, s * 0.14F), 0.064F),
      (s_v(-0.47F, 0.58F, s * 0.13F), 0.045F),
      (s_v(-0.58F, 0.44F, s * 0.122F), 0.032F),
      (s_v(-0.56F, 0.24F, s * 0.112F), 0.021F),
      (s_v(-0.535F, 0.12F, s * 0.108F), 0.025F),
      (s_v(-0.53F, 0.07F, s * 0.106F), 0.022F),
    ],
    28,
    12,
    HRT_SK_LEG,
  )
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.53F, 0.08F, s * 0.106F), 0.026F),
      (s_v(-0.515F, 0.035F, s * 0.106F), 0.035F),
      (s_v(-0.495F, 0.0F, s * 0.106F), 0.037F),
    ],
    5,
    10,
    HRT_SK_HOOF,
  )
}

///|
// the tail: a short flag that leaves the rump and hangs down behind it
fn hrt_animal_tail(sink : MeshSink, plan : SkinPlan) -> Unit {
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.64F, 1.0F, 0.0F), 0.042F),
      (s_v(-0.72F, 0.98F, 0.0F), 0.04F),
      (s_v(-0.79F, 0.9F, 0.0F), 0.034F),
      (s_v(-0.815F, 0.82F, 0.0F), 0.022F),
      (s_v(-0.82F, 0.775F, 0.0F), 0.004F),
    ],
    10,
    10,
    HRT_SK_TAIL,
    reference=s_v(0.0F, -1.0F, 0.0F),
  )
}

///|
// one side's antler: the beam sweeps up and back from its burr and forks at
// the top; the brow tine shoots forward over the face, the bez and the trez
// stand up off the beam
fn hrt_antler(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let s = side
  let tine = fn(points : Array[(Vec3F, Float)], sides : Int32) -> Unit {
    skin_limb(sink, plan, points, 7, sides, HRT_SK_ANTLER)
  }
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.84F, 1.555F, s * 0.05F), 0.038F),
      (s_v(0.8F, 1.7F, s * 0.13F), 0.03F),
      (s_v(0.72F, 1.86F, s * 0.22F), 0.024F),
      (s_v(0.61F, 2.0F, s * 0.28F), 0.018F),
      (s_v(0.5F, 2.1F, s * 0.31F), 0.011F),
      (s_v(0.44F, 2.14F, s * 0.32F), 0.002F),
    ],
    14,
    10,
    HRT_SK_ANTLER,
  )
  tine(
    [
      (s_v(0.82F, 1.66F, s * 0.105F), 0.022F),
      (s_v(0.9F, 1.76F, s * 0.14F), 0.013F),
      (s_v(0.98F, 1.84F, s * 0.16F), 0.002F),
    ],
    8,
  )
  tine(
    [
      (s_v(0.76F, 1.8F, s * 0.19F), 0.019F),
      (s_v(0.79F, 1.94F, s * 0.25F), 0.011F),
      (s_v(0.8F, 2.06F, s * 0.29F), 0.002F),
    ],
    8,
  )
  tine(
    [
      (s_v(0.66F, 1.93F, s * 0.25F), 0.017F),
      (s_v(0.63F, 2.08F, s * 0.33F), 0.01F),
      (s_v(0.61F, 2.2F, s * 0.37F), 0.002F),
    ],
    8,
  )
  tine(
    [
      (s_v(0.54F, 2.05F, s * 0.3F), 0.014F),
      (s_v(0.55F, 2.18F, s * 0.34F), 0.008F),
      (s_v(0.55F, 2.27F, s * 0.36F), 0.002F),
    ],
    8,
  )
}

///|
const HRT_B_ROOT : Int32 = 0

///|
const HRT_B_HEAD : Int32 = 1

///|
const HRT_B_EAR_A : Int32 = 2

///|
const HRT_B_EAR_B : Int32 = 3

///|
const HRT_B_HIND_A : Int32 = 4

///|
const HRT_B_HIND_B : Int32 = 5

///|
const HRT_B_TAIL : Int32 = 6

///|
// the top of a hindleg, where its bone turns: inside the haunch
fn hrt_hip(side : Float) -> Vec3F {
  s_v(-0.5F, 0.95F, side * 0.14F)
}

///|
// where the root of the ear stands on the skull
fn hrt_ear_base(side : Float) -> Vec3F {
  s_v(0.82F, 1.52F, side * 0.06F)
}

///|
// where the head's bone turns: the foot of the neck, as a stag lowers and
// raises its head from there, and between which stations of the body the
// surface gives from the body's bone to it
fn hrt_neck_foot() -> Vec3F {
  s_v(0.5F, 1.17F, 0.0F)
}

///|
fn hrt_neck_from() -> Float {
  0.38F
}

///|
fn hrt_neck_to() -> Float {
  0.62F
}

///|
// the share of the head's bone a point of the body takes: whole forward of the
// neck and none behind its foot, passing over a quarter of the way along it
fn hrt_head_share(point : Vec3F) -> Float {
  s_sstep(hrt_neck_from(), hrt_neck_to(), point.x)
}

///|
// one hart off the pipeline, unplaced: every part is written into a sink of
// its own and bound there. A hindleg follows its bone whole, turning about its
// hip, and its first ring is inside the body, so the turn does not open it;
// the forelegs have no bone of their own, since the hart stands on them, and
// are the body's. The body gives from its own bone to the head's over the foot
// of the neck; the ears, the eyes and the antlers are the head's. A mesh
// carries one skin, so every hart has a mesh of its own and they are alike
fn hrt_animal_skin(plan : SkinPlan) -> FolkMesh {
  let axon = hrt_axon()
  let body = s_sink_new(90000, true)
  hrt_animal_axon(body, plan, axon)
  for side in [1.0F, -1.0F] {
    hrt_animal_eye(body, plan, side, 0.0F)
  }
  let antlers = s_sink_new(90000, true)
  for side in [1.0F, -1.0F] {
    hrt_antler(antlers, plan, side)
  }
  let skin = skin_bound(body, HRT_B_ROOT, HRT_B_HEAD, hrt_head_share)
  folk_merge(
    skin,
    skin_bound(antlers, HRT_B_HEAD, HRT_B_HEAD, fn(_point : Vec3F) { 0.0F }),
  )
  let ear_a = s_sink_new(30000, true)
  hrt_animal_ear(ear_a, plan, 1.0F)
  let ear_b = s_sink_new(30000, true)
  hrt_animal_ear(ear_b, plan, -1.0F)
  let tail = s_sink_new(20000, true)
  hrt_animal_tail(tail, plan)
  let fore_a = s_sink_new(40000, true)
  hrt_foreleg(fore_a, plan, 1.0F)
  let fore_b = s_sink_new(40000, true)
  hrt_foreleg(fore_b, plan, -1.0F)
  let hind_a = s_sink_new(40000, true)
  hrt_hindleg(hind_a, plan, 1.0F)
  let hind_b = s_sink_new(40000, true)
  hrt_hindleg(hind_b, plan, -1.0F)
  for
    (part, slot) in [
      (ear_a, HRT_B_EAR_A),
      (ear_b, HRT_B_EAR_B),
      (tail, HRT_B_TAIL),
      (fore_a, HRT_B_ROOT),
      (fore_b, HRT_B_ROOT),
      (hind_a, HRT_B_HIND_A),
      (hind_b, HRT_B_HIND_B),
    ] {
    folk_merge(skin, skin_bound(part, slot, slot, fn(_point : Vec3F) { 0.0F }))
  }
  skin
}

///|
// one hart on its bones, where the stage sets it: `at` and `ahead` are against
// its parent, a limb's wind bone, or the world when it has none. Its frame is
// the way it faces and the way is up, taken off the limb it stands on; the
// ears hang on the bone of the head, so they go where it goes. Returns the
// animal and its bones
fn hrt_animal_bound(
  state : AppState,
  plan : SkinPlan,
  key : String,
  at : Vec3F,
  ahead : Vec3F,
  up : Vec3F,
  scale : Float,
  parent~ : Int32 = 0,
  label~ : String = "hart",
) -> (Int32, Array[JsValue]) {
  let skin = hrt_animal_skin(plan)
  let mesh = folk_mesh_id(state, key, skin)
  let right = vector_cross(ahead, up)
  let hart = s_spawn_mesh(
    state,
    mesh,
    at,
    s_v(scale, scale, scale),
    rig_euler(rig_rot_frame(ahead, up, right)),
    0xFFFFFF,
    label~,
  )
  if parent > 0 {
    engine_do(state, "parent", [to_js(hart), to_js(parent)])
  }
  s_mat(state, hart, 0.0F, 0.85F, scatter=0.25F)
  skin_bind(state, plan, "ygg-hart-skin", hart)
  let neck = hrt_neck_foot()
  let head = ygg_bone(state, hart, neck, "hart-bone")
  let bones : Array[JsValue] = [to_js(hart), to_js(head)]
  for side in [1.0F, -1.0F] {
    let bone = ygg_bone(
      state,
      head,
      vector_sub(hrt_ear_base(side), neck),
      "hart-bone",
    )
    bones.push(to_js(bone))
  }
  for at in [hrt_hip(1.0F), hrt_hip(-1.0F), s_v(-0.68F, 1.05F, 0.0F)] {
    let bone = ygg_bone(state, hart, at, "hart-bone")
    bones.push(to_js(bone))
  }
  folk_skin(state, mesh, bones, skin)
  (hart, bones)
}
