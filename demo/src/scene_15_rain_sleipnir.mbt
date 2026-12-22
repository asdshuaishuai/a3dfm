///|
// Sleipnir on the sculpting pipeline: one skinned mesh on bones of its own. Its
// barrel, neck and head are one surface, the axon, read from the rump's pole to
// the nose through a table of stations: a barrel level from the croup to the
// withers, a shoulder that turns the spine up along an arc, a neck that leans
// forward at half a right angle and narrows as it rises, and a head that leaves
// the poll at half a right angle down, deep at the jowl and blunt at the muzzle.
// What makes a head of its front — the jowl, the brow, a socket round each eye —
// are strokes on it. Eight legs in four pairs are tubes from inside the barrel
// to the coronet, each on an upper and a lower bone, with hooves and the feather
// of a draft horse hanging from the back of each fetlock; the mane, the
// forelock and the tail are locks of solid hair, not cards (a cut-out card
// throws a square shadow). It is written in the frame of its own entity: x to
// its left side, y up with the soles of its hooves on 0, and z ahead.
const SLE_AXON_STEPS : Int32 = 5

///|
const SLE_AXON_SIDES : Int32 = 48

///|
const SLE_SK_AXON : Int32 = 0

///|
const SLE_SK_LEG : Int32 = 1

///|
const SLE_SK_HOOF : Int32 = 2

///|
const SLE_SK_HAIR : Int32 = 3

///|
const SLE_SK_EAR : Int32 = 4

///|
const SLE_SK_EYE : Int32 = 5

///|
const SLE_SK_RAMP : Int32 = 6

///|
const SLE_SK_REGIONS : Int32 = 7

///|
const SLE_RAMP_MARGIN : Int32 = 0

///|
const SLE_RAMP_LID : Int32 = 1

///|
const SLE_RAMP_NOSE : Int32 = 2

///|
const SLE_RAMP_HOOF : Int32 = 3

///|
// the bones, in the order the skin names them: the mesh itself, the neck at its
// foot, the head at the poll, the tail at its dock, an ear a side, then the
// eight upper legs and under them the eight lower legs
const SLE_B_ROOT : Int32 = 0

///|
const SLE_B_NECK : Int32 = 1

///|
const SLE_B_HEAD : Int32 = 2

///|
const SLE_B_TAIL : Int32 = 3

///|
const SLE_B_EAR_A : Int32 = 4

///|
const SLE_B_EAR_B : Int32 = 5

///|
const SLE_B_LEG : Int32 = 6

///|
// a blue-black hide, the grey of its flanks and the black of its belly: a dark
// horse whose wet coat still reads as fur under the chapter's moon
const SLE_HIDE : Int32 = 0x12171D

///|
const SLE_FLANK : Int32 = 0x1D252E

///|
const SLE_BELLY : Int32 = 0x0B0E12

///|
// where on the axon, as a share of the way from the rump to the nose, the face
// begins, the eye sits, the mouth line runs and the nose starts: the stations
// of the forehead, the eyes, the mouth and the nose
const SLE_FACE : Float = 0.731F

///|
const SLE_EYE_ALONG : Float = 0.769F

///|
const SLE_MOUTH : Float = 0.846F

///|
const SLE_NOSE : Float = 0.962F

///|
// where round a ring of the head, as a share from its underside to its underside
// again, the eye sits: a little above the widest point of its side
const SLE_EYE_AT : Float = 0.30F

///|
// The axon's stations: where its spine passes and the half height and half
// width of its section, read like a table off a warhorse's side and front
// views. From the rump's pole down a barrel deep through the flank and level
// over the back to the withers; up a shoulder whose spine turns along an arc
// half a unit wide; on up a neck that leans forward at half a right angle and
// narrows as it rises; and down a head that leaves the poll at half a right
// angle, deep at the jowl, narrowing to a muzzle that ends blunt. Near each
// pole the sections shrink as a sphere's would, so the ends are round and not
// caps
fn sle_axon_stations() -> Array[(Vec3F, Vec3F)] {
  let stations : Array[(Vec3F, Vec3F)] = []
  for
    (at, size) in [
      (s_v(0.0F, 1.190F, -1.100F), s_v(0.000F, 0.000F, 0.0F)),
      (s_v(0.0F, 1.190F, -1.060F), s_v(0.080F, 0.120F, 0.0F)),
      (s_v(0.0F, 1.190F, -0.980F), s_v(0.220F, 0.270F, 0.0F)),
      (s_v(0.0F, 1.200F, -0.840F), s_v(0.330F, 0.360F, 0.0F)),
      (s_v(0.0F, 1.210F, -0.640F), s_v(0.380F, 0.400F, 0.0F)),
      (s_v(0.0F, 1.205F, -0.400F), s_v(0.360F, 0.385F, 0.0F)),
      (s_v(0.0F, 1.195F, -0.140F), s_v(0.345F, 0.360F, 0.0F)),
      (s_v(0.0F, 1.200F, 0.120F), s_v(0.350F, 0.362F, 0.0F)),
      (s_v(0.0F, 1.210F, 0.360F), s_v(0.375F, 0.350F, 0.0F)),
      (s_v(0.0F, 1.200F, 0.580F), s_v(0.355F, 0.338F, 0.0F)),
      (s_v(0.0F, 1.2105F, 0.680F), s_v(0.310F, 0.320F, 0.0F)),
      (s_v(0.0F, 1.2415F, 0.775F), s_v(0.278F, 0.300F, 0.0F)),
      (s_v(0.0F, 1.2917F, 0.862F), s_v(0.250F, 0.278F, 0.0F)),
      (s_v(0.0F, 1.3588F, 0.937F), s_v(0.224F, 0.250F, 0.0F)),
      (s_v(0.0F, 1.4400F, 0.996F), s_v(0.205F, 0.222F, 0.0F)),
      (s_v(0.0F, 1.5266F, 1.046F), s_v(0.182F, 0.200F, 0.0F)),
      (s_v(0.0F, 1.6132F, 1.096F), s_v(0.162F, 0.172F, 0.0F)),
      (s_v(0.0F, 1.6998F, 1.146F), s_v(0.142F, 0.150F, 0.0F)),
      (s_v(0.0F, 1.7860F, 1.196F), s_v(0.120F, 0.118F, 0.0F)),
      (s_v(0.0F, 1.7260F, 1.256F), s_v(0.118F, 0.110F, 0.0F)),
      (s_v(0.0F, 1.6660F, 1.316F), s_v(0.138F, 0.100F, 0.0F)),
      (s_v(0.0F, 1.6020F, 1.380F), s_v(0.120F, 0.085F, 0.0F)),
      (s_v(0.0F, 1.5390F, 1.443F), s_v(0.095F, 0.068F, 0.0F)),
      (s_v(0.0F, 1.4820F, 1.500F), s_v(0.078F, 0.060F, 0.0F)),
      (s_v(0.0F, 1.4320F, 1.550F), s_v(0.064F, 0.054F, 0.0F)),
      (s_v(0.0F, 1.3940F, 1.588F), s_v(0.046F, 0.040F, 0.0F)),
      (s_v(0.0F, 1.3760F, 1.606F), s_v(0.000F, 0.000F, 0.0F)),
    ] {
    stations.push((at, size))
  }
  stations
}

///|
fn sle_eye_centre(side : Float) -> Vec3F {
  s_v(side * 0.096F, 1.695F, 1.345F)
}

///|
// The strokes, on the axon's own surface: a swell or a press-in is a share of a
// direction's own reach, whole where the surface faces that way and fading
// smoothly to nothing before it turns aside, so strokes blend into the form and
// leave no seam. The haunches are the thighs, the blades the shoulders over each
// foreleg, the brisket stands down and forward of the chest. On the head the
// bridge stands a little proud, the jowl fills out below and behind each eye,
// the eye sits in a press-in that reaches as far as its lids, and a brow stands
// over it
fn sle_stroke(point : Vec3F) -> Vec3F {
  let mut out = point
  let hip = vector_normalize(vector_sub(point, s_v(0.0F, 1.10F, -0.74F)))
  let shoulder = vector_normalize(vector_sub(point, s_v(0.0F, 1.18F, 0.50F)))
  for side in [1.0F, -1.0F] {
    let haunch = s_peak(hip, s_v(side * 0.62F, -0.42F, -0.66F), 2)
    out = vector_add(out, vector_scale(hip, 0.05F * haunch))
    let blade = s_peak(shoulder, s_v(side * 0.80F, 0.10F, 0.45F), 2)
    out = vector_add(out, vector_scale(shoulder, 0.040F * blade))
  }
  let brisket = s_peak(shoulder, s_v(0.0F, -0.72F, 0.69F), 2)
  out = vector_add(out, vector_scale(shoulder, 0.03F * brisket))
  let face = vector_normalize(vector_sub(point, s_v(0.0F, 1.60F, 1.40F)))
  let bridge = s_peak(face, s_v(0.0F, 0.42F, 0.91F), 2)
  let chin = s_peak(face, s_v(0.0F, -0.97F, -0.25F), 2)
  out = vector_add(
    out,
    vector_scale(face, 0.012F * bridge * bridge + 0.010F * chin * chin),
  )
  for side in [1.0F, -1.0F] {
    let jowl = s_peak(face, s_v(side * 0.62F, -0.62F, -0.48F), 2)
    let brow = s_peak(face, s_v(side * 0.35F, 0.85F, 0.30F), 2)
    let off = vector_sub(point, sle_eye_centre(side))
    let socket = 1.0F -
      s_sstep(
        0.034F,
        0.056F,
        (off.x * off.x + off.y * off.y + off.z * off.z).sqrt(),
      )
    out = vector_add(
      out,
      vector_scale(
        face,
        0.024F * jowl * jowl - 0.007F * socket + 0.010F * brow * brow,
      ),
    )
  }
  out
}

///|
fn sle_axon() -> SkinAxon {
  skin_axon(sle_axon_stations(), SLE_AXON_STEPS)
}

///|
// where the foot of the neck and the poll stand: the neck turns about the one
// and the head about the other, and the surface gives from one bone to the next
// along the line between them
fn sle_neck_foot() -> Vec3F {
  s_v(0.0F, 1.27F, 0.80F)
}

///|
fn sle_poll() -> Vec3F {
  s_v(0.0F, 1.786F, 1.196F)
}

///|
fn sle_neck_share(point : Vec3F) -> Float {
  let line = vector_sub(sle_poll(), sle_neck_foot())
  s_clamp01(s_dot(vector_sub(point, sle_neck_foot()), line) / s_dot(line, line))
}

///|
// the two bones a point of the body follows: the barrel behind the neck, the
// neck along its first half, the head from its foot whole
fn sle_body_weights(point : Vec3F) -> (Int32, Float, Int32) {
  let along = sle_neck_share(point)
  let head = s_sstep(0.55F, 0.95F, along)
  let neck = s_sstep(0.05F, 0.45F, along) - head
  let root = 1.0F - head - neck
  if head > neck && head > root {
    (SLE_B_HEAD, 0.0F, SLE_B_HEAD)
  } else if neck > root {
    (SLE_B_NECK, head / (neck + head), SLE_B_HEAD)
  } else {
    (SLE_B_ROOT, neck + head, SLE_B_NECK)
  }
}

///|
// the two bones a point of a leg follows: the barrel above, the upper bone
// from the shoulder or the hip, the lower from the knee or the hock
fn sle_leg_weights(
  upper : Int32,
  lower : Int32,
) -> (Vec3F) -> (Int32, Float, Int32) {
  fn(point : Vec3F) {
    let down = s_sstep(1.30F, 1.02F, point.y)
    let below = s_sstep(0.60F, 0.40F, point.y)
    let root = 1.0F - down
    let top = down - below
    if top > root {
      (upper, below / (top + below), lower)
    } else {
      (SLE_B_ROOT, down, upper)
    }
  }
}

///|
// what a sink holds as a skinned mesh: every vertex between the two bones
// `weights` names for its place, keeping the sink's uv. The sink has to have
// counted its indices
fn sle_bound(
  sink : MeshSink,
  weights : (Vec3F) -> (Int32, Float, Int32),
) -> FolkMesh {
  let mesh = folk_mesh_new()
  for v in 0..<(sink.cursor / 8) {
    let at = v * 8
    let x = float_get(sink.data, at)
    let y = float_get(sink.data, at + 1)
    let z = float_get(sink.data, at + 2)
    let (first, share, second) = weights(s_v(x, y, z))
    folk_vertex(
      mesh,
      x,
      y,
      z,
      float_get(sink.data, at + 3),
      float_get(sink.data, at + 4),
      float_get(sink.data, at + 5),
      0xFFFFFF,
      first,
      second,
      s_clamp01(share),
    )
    let top = mesh.vertices.length()
    mesh.vertices[top - 2] = float_get(sink.data, at + 6)
    mesh.vertices[top - 1] = float_get(sink.data, at + 7)
  }
  for index in sink.indices {
    mesh.indices.push(index)
  }
  mesh
}

///|
// a point of the axon's coat at ring share `b`, `a` round it as the coat reads
// it, `lift` proud of the skin: where the mane lies and the tack stands
fn sle_coat(axon : SkinAxon, b : Float, a : Float, lift : Float) -> Vec3F {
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
// the barrel's section at `z`: the height of its spine and the half height and
// half width of its section, read straight between two of its stations
fn sle_section(z : Float) -> (Float, Float, Float) {
  let stations = sle_axon_stations()
  let mut y = stations[9].0.y
  let mut tall = stations[9].1.x
  let mut wide = stations[9].1.y
  for index in 1..<10 {
    let (before, before_size) = stations[index - 1]
    let (after, after_size) = stations[index]
    if z <= after.z {
      let t = s_clamp01((z - before.z) / (after.z - before.z))
      y = before.y + (after.y - before.y) * t
      tall = before_size.x + (after_size.x - before_size.x) * t
      wide = before_size.y + (after_size.y - before_size.y) * t
      break
    }
  }
  (y, tall, wide)
}

///|
// a point of the barrel's skin at `z`, `angle` round it from the back line
// toward its left side, `lift` proud of it
fn sle_barrel(z : Float, angle : Float, lift : Float) -> Vec3F {
  let (y, tall, wide) = sle_section(z)
  s_v((wide + lift) * s_sin(angle), y + (tall + lift) * s_cos(angle), z)
}

///|
// the saddle: a closed pad on the blanket from the cantle to the pommel, thick
// over the back and thin at its skirts, its seat hollowed, both ends risen and
// pinched shut. `top` picks the seat for true and the underside for false
fn sle_saddle(z : Float, angle : Float, top : Bool) -> Vec3F {
  let end = (z + 0.04F) / 0.40F
  let edge = s_cos(angle)
  let thickness = (0.075F + 0.040F * end * end) * o_pow(edge, 1.6F) -
    0.012F * edge * (1.0F - s_abs(end))
  let pinch = s_sstep(0.86F, 1.0F, s_abs(end))
  let lift = if top { 0.004F + thickness * (1.0F - pinch) } else { 0.0F }
  let (y, tall, wide) = sle_section(z)
  s_v((wide + 0.016F) * s_sin(angle), y + (tall + 0.016F) * edge + lift, z)
}

///|
// a strap round the axon at ring share `b`, `radius` thick, standing `lift`
// proud of the coat round its whole ring
fn sle_strap_round(
  sink : MeshSink,
  axon : SkinAxon,
  b : Float,
  lift : Float,
  radius : Float,
  sides : Int32,
) -> Unit {
  let points : Array[Vec3F] = []
  for k in 0..<25 {
    points.push(sle_coat(axon, b, Float::from_int(k % 24) / 24.0F, lift))
  }
  let radii : Array[Float] = []
  for _index in 0..<25 {
    radii.push(radius)
  }
  s_hose(sink, points, radii, sides, rain_odin_path_uv(25, sides))
}

///|
// the eye looks out from the side of the head, a little forward and up: a
// horse's eyes sit high and well to the sides
fn sle_eye_frame(side : Float) -> EyeFrame {
  s_eye_frame(
    sle_eye_centre(side),
    s_v(side * 0.93F, 0.18F, 0.32F),
    s_v(0.0F, 1.0F, 0.0F),
  )
}

///|
// the texture of a lid's rows: its margin is the margin colour whole, the next
// row half of it and the rest lid
fn sle_lid_row_uv(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, SLE_SK_RAMP, SLE_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, SLE_SK_RAMP, SLE_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, SLE_SK_RAMP, SLE_RAMP_LID, 0.5F)
  }
}

///|
fn sle_lower_lid(beta : Float) -> Float {
  s_eye_margin(beta, 0.85F)
}

///|
// the eyeball's cap with the iris painted round its axis, the lower lid, and
// the upper lid's shell, open
fn sle_eye(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let eye = sle_eye_frame(side)
  s_eye_cap(sink, eye, 0.040F, 1.7453F, 7, 14, fn(alpha : Float, beta : Float) {
    skin_uv(
      plan,
      SLE_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
  s_eye_lid(
    sink,
    eye,
    sle_lower_lid,
    fn(beta : Float) -> Float { sle_lower_lid(beta) + 1.1F },
    2.9F,
    6.2831853F - 2.9F,
    0.042F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { sle_lid_row_uv(plan, j) },
  )
  s_eye_shell(
    sink,
    eye,
    0.0F,
    sle_lower_lid,
    1.75F,
    2.4F,
    2.9F,
    6.2831853F - 2.9F,
    0.043F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { sle_lid_row_uv(plan, j) },
  )
}

///|
fn sle_ear_base(side : Float) -> Vec3F {
  s_v(side * 0.052F, 1.885F, 1.145F)
}

///|
// an ear: a narrow leaf that stands up from the back corner of the poll and
// leans out and back, bowed away from its cup so the cup opens outward and
// forward
fn sle_ear(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let base = sle_ear_base(side)
  let top = s_v(side * 0.090F, 2.140F, 1.090F)
  let axis = vector_normalize(vector_sub(top, base))
  let reach = vector_sub(top, base)
  let opening = s_v(side * 0.75F, 0.25F, 0.6F)
  let cup = vector_normalize(
    vector_sub(opening, vector_scale(axis, s_dot(opening, axis))),
  )
  let across = vector_cross(cup, axis)
  let leaf = fn(s : Float) -> Float {
    0.012F * (1.0F - s) +
    0.042F * o_pow(s_sin(3.1415927F * s), 0.7F) * (1.0F - 0.12F * s) +
    0.001F
  }
  let centre = fn(s : Float) -> Vec3F {
    vector_add(
      vector_add(base, vector_scale(reach, s)),
      vector_scale(cup, -0.012F * s_sin(3.1415927F * s)),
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
        0.0045F + 0.004F * s_sin(3.1415927F * s),
        12,
        2,
      ),
    )
    backs.push(vector_sub(centre(s), vector_scale(axis, 0.012F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      SLE_SK_EAR,
      Float::from_int(i) / 8.0F,
      Float::from_int(j) / 12.0F,
    )
  })
}

///|
// the four pairs: two fore pairs under the chest, two hind pairs behind the
// flank, the outer of each a step further out and forward or back
fn sle_slots() -> Array[(Float, Float)] {
  [
    (-0.34F, 0.86F),
    (0.34F, 0.86F),
    (-0.19F, 0.42F),
    (0.19F, 0.42F),
    (-0.19F, -0.40F),
    (0.19F, -0.40F),
    (-0.34F, -0.84F),
    (0.34F, -0.84F),
  ]
}

///|
// A foreleg: from inside the chest, back to the elbow, forward to the knee and
// straight down a thin cannon to the fetlock and the coronet. A limb's first
// station is well inside the body and its last carries the hoof, so neither of
// its open ends shows
fn sle_foreleg(sink : MeshSink, plan : SkinPlan, x : Float, z : Float) -> Unit {
  let slim = if s_abs(x) < 0.25F { 0.9F } else { 1.0F }
  let at = fn(
    y : Float,
    dz : Float,
    radius : Float,
    inset : Float,
  ) -> (Vec3F, Float) {
    (s_v(x * inset, y, z + dz * slim), radius * slim)
  }
  skin_limb(
    sink,
    plan,
    [
      at(1.34F, -0.10F, 0.055F, 0.55F),
      at(1.22F, -0.07F, 0.090F, 0.82F),
      at(1.10F, -0.04F, 0.102F, 0.98F),
      at(0.98F, 0.0F, 0.088F, 1.0F),
      at(0.84F, -0.004F, 0.072F, 1.0F),
      at(0.66F, 0.0F, 0.056F, 1.0F),
      at(0.50F, 0.004F, 0.051F, 1.0F),
      at(0.42F, 0.0F, 0.041F, 1.0F),
      at(0.30F, -0.004F, 0.036F, 1.0F),
      at(0.20F, 0.008F, 0.045F, 1.0F),
      at(0.13F, 0.032F, 0.038F, 1.0F),
      at(0.095F, 0.046F, 0.045F, 1.0F),
    ],
    30,
    12,
    SLE_SK_LEG,
  )
}

///|
// A hindleg: a thigh that fills the haunch, forward to the stifle, back to the
// hock, which is the joint a horse stands on with its leg bent, and down a
// cannon to the fetlock and the coronet
fn sle_hindleg(sink : MeshSink, plan : SkinPlan, x : Float, z : Float) -> Unit {
  let slim = if s_abs(x) < 0.25F { 0.9F } else { 1.0F }
  let at = fn(
    y : Float,
    dz : Float,
    radius : Float,
    inset : Float,
  ) -> (Vec3F, Float) {
    (s_v(x * inset, y, z + dz * slim), radius * slim)
  }
  skin_limb(
    sink,
    plan,
    [
      at(1.36F, 0.04F, 0.060F, 0.5F),
      at(1.24F, 0.08F, 0.120F, 0.78F),
      at(1.10F, 0.13F, 0.130F, 0.96F),
      at(0.96F, 0.12F, 0.105F, 1.0F),
      at(0.80F, 0.06F, 0.080F, 1.0F),
      at(0.66F, -0.01F, 0.058F, 1.0F),
      at(0.56F, -0.04F, 0.053F, 1.0F),
      at(0.46F, -0.036F, 0.041F, 1.0F),
      at(0.32F, -0.022F, 0.036F, 1.0F),
      at(0.20F, -0.006F, 0.045F, 1.0F),
      at(0.13F, 0.022F, 0.038F, 1.0F),
      at(0.095F, 0.036F, 0.045F, 1.0F),
    ],
    32,
    12,
    SLE_SK_LEG,
  )
}

///|
// the hoof: a wall that slopes forward and stands wider on the ground than at
// the coronet, closed under
fn sle_hoof(sink : MeshSink, plan : SkinPlan, x : Float, z : Float) -> Unit {
  let slim = if s_abs(x) < 0.25F { 0.9F } else { 1.0F }
  let at = fn(y : Float, dz : Float, radius : Float) -> (Vec3F, Float) {
    (s_v(x, y, z + dz * slim), radius * slim)
  }
  skin_limb(
    sink,
    plan,
    [
      at(0.115F, 0.052F, 0.044F),
      at(0.085F, 0.060F, 0.054F),
      at(0.04F, 0.068F, 0.060F),
      at(0.0F, 0.072F, 0.061F),
      at(-0.004F, 0.072F, 0.036F),
      at(-0.006F, 0.072F, 0.0F),
    ],
    7,
    12,
    SLE_SK_HOOF,
  )
}

///|
// the feather of a draft horse: eleven locks that fall from the back of the
// fetlock, where its long hair grows, and hang over the sides and the back of
// the hoof to the ground; the front of the cannon stays clean
fn sle_feather(sink : MeshSink, plan : SkinPlan, x : Float, z : Float) -> Unit {
  for lock in 0..<11 {
    let angle = 3.1415927F + 3.1415927F * Float::from_int(lock) / 10.0F
    let out = s_v(s_cos(angle), 0.0F, s_sin(angle))
    let reach = 0.9F + rain_hash(lock, 1, 411) * 0.25F
    let sway = (rain_hash(lock, 5, 415) - 0.5F) * 0.014F
    let drop = rain_hash(lock, 3, 413) * 0.025F
    let at = fn(
      y : Float,
      dz : Float,
      outward : Float,
      radius : Float,
    ) -> (Vec3F, Float) {
      (
        vector_add(
          s_v(x + sway * y * 2.0F, y, z + dz),
          vector_scale(out, outward * reach),
        ),
        radius,
      )
    }
    skin_limb(
      sink,
      plan,
      [
        at(0.31F, 0.004F, 0.030F, 0.024F),
        at(0.20F, 0.012F, 0.050F, 0.023F),
        at(0.10F - drop * 0.4F, 0.020F, 0.070F, 0.018F),
        at(0.035F - drop, 0.026F, 0.082F, 0.010F),
        at(0.012F - drop, 0.030F, 0.086F, 0.0F),
      ],
      7,
      6,
      SLE_SK_HAIR,
    )
  }
}

///|
// the mane: locks that leave the crest of the neck from the withers to the
// poll, lie down its right side the way the neck's own coat runs, and hang a
// little under it; and the forelock, five locks from between the ears forward
// over the brow
fn sle_mane(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  // the ridge of hair along the crest, thickest over the middle of the neck
  let crest : Array[Vec3F] = []
  for k in 0..<20 {
    crest.push(
      sle_coat(axon, 0.355F + 0.335F * Float::from_int(k) / 19.0F, 0.5F, 0.0F),
    )
  }
  rain_odin_hose(
    sink,
    crest,
    26,
    fn(t : Float) -> Float { 0.010F + 0.014F * s_sin(t * 3.1415927F) },
    8,
  )
  for index in 0..<22 {
    let b = 0.365F + 0.315F * Float::from_int(index) / 21.0F
    let sweep = 1.70F + rain_hash(index, 2, 413) * 0.60F
    let stations : Array[(Vec3F, Float)] = []
    for k in 0..<=5 {
      let s = Float::from_int(k) / 5.0F
      let turn = 0.05F + sweep * s
      let radius = 0.026F * (1.0F - s * s) + 0.002F
      stations.push(
        (
          sle_coat(
            axon,
            b - 0.014F * s,
            0.5F - turn / 6.2831853F,
            radius * (0.55F + 0.3F * s),
          ),
          radius,
        ),
      )
    }
    skin_limb(sink, plan, stations, 8, 7, SLE_SK_HAIR)
  }
  for lock in -2..<=2 {
    let aside = Float::from_int(lock)
    let stations : Array[(Vec3F, Float)] = []
    for k in 0..<=4 {
      let s = Float::from_int(k) / 4.0F
      let radius = 0.021F * (1.0F - s * s * s)
      stations.push(
        (
          sle_coat(
            axon,
            0.697F + 0.048F * s,
            0.5F + aside * (0.010F + 0.040F * s),
            0.012F + 0.020F * s,
          ),
          radius,
        ),
      )
    }
    skin_limb(sink, plan, stations, 6, 7, SLE_SK_HAIR)
  }
}

///|
// the tail: a dock that leaves the rump, eight thick strands that fall from it
// together and spread as they go, and twenty-two locks over them, reaching the
// hocks
fn sle_tail(sink : MeshSink, plan : SkinPlan) -> Unit {
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.0F, 1.32F, -0.92F), 0.055F),
      (s_v(0.0F, 1.40F, -1.00F), 0.046F),
      (s_v(0.0F, 1.38F, -1.09F), 0.037F),
      (s_v(0.0F, 1.32F, -1.16F), 0.034F),
    ],
    7,
    10,
    SLE_SK_HAIR,
  )
  for strand in 0..<8 {
    let spread = Float::from_int(strand) / 7.0F - 0.5F
    let reach = 0.60F + rain_hash(strand, 3, 417) * 0.12F
    skin_limb(
      sink,
      plan,
      [
        (s_v(spread * 0.02F, 1.34F, -1.14F), 0.036F),
        (s_v(spread * 0.10F, 1.18F, -1.27F), 0.034F),
        (s_v(spread * 0.24F, 0.98F, -1.33F), 0.026F),
        (s_v(spread * 0.30F, 1.42F - reach * 0.7F, -1.34F), 0.014F),
        (s_v(spread * 0.32F, 1.42F - reach, -1.30F), 0.0F),
      ],
      8,
      8,
      SLE_SK_HAIR,
    )
  }
  for lock in 0..<22 {
    let spread = Float::from_int(lock) / 21.0F - 0.5F
    let reach = 0.58F + rain_hash(lock, 3, 417) * 0.20F
    let sway = (rain_hash(lock, 4, 419) - 0.5F) * 0.07F
    let side = rain_hash(lock, 7, 423) * 0.05F
    skin_limb(
      sink,
      plan,
      [
        (s_v(spread * 0.03F, 1.36F, -1.15F), 0.018F),
        (s_v(spread * 0.10F + side * 0.3F, 1.26F, -1.28F), 0.018F),
        (s_v(spread * 0.26F + side, 1.06F, -1.36F), 0.015F),
        (
          s_v(spread * 0.34F + side + sway, 1.42F - reach * 0.72F, -1.37F),
          0.010F,
        ),
        (s_v(spread * 0.36F + side + sway * 1.4F, 1.42F - reach, -1.32F), 0.0F),
      ],
      7,
      6,
      SLE_SK_HAIR,
    )
  }
}

///|
// one Sleipnir off the pipeline, unplaced: every part is written into a sink of
// its own and bound there. The barrel gives from its own bone to the neck's and
// the head's along the line of the neck; a leg follows the barrel, its upper
// bone and its lower bone by its height; a hoof, its feather, an ear and the
// tail each follow one bone whole
fn sle_skin(plan : SkinPlan) -> FolkMesh {
  let axon = sle_axon()
  let body = s_sink_new(150000, true)
  skin_axon_loft(body, plan, axon, SLE_SK_AXON, SLE_AXON_SIDES, sle_stroke)
  for side in [1.0F, -1.0F] {
    sle_eye(body, plan, side)
  }
  let skin = sle_bound(body, sle_body_weights)
  let hair = s_sink_new(120000, true)
  sle_mane(hair, plan, axon)
  folk_merge(skin, sle_bound(hair, sle_body_weights))
  for (side, slot) in [(1.0F, SLE_B_EAR_A), (-1.0F, SLE_B_EAR_B)] {
    let ear = s_sink_new(8000, true)
    sle_ear(ear, plan, side)
    folk_merge(skin, skin_bound(ear, slot, slot, fn(_point : Vec3F) { 0.0F }))
  }
  let slots = sle_slots()
  for index in 0..<slots.length() {
    let (x, z) = slots[index]
    let upper = SLE_B_LEG + index
    let lower = SLE_B_LEG + 8 + index
    let leg = s_sink_new(60000, true)
    if index < 4 {
      sle_foreleg(leg, plan, x, z)
    } else {
      sle_hindleg(leg, plan, x, z)
    }
    folk_merge(skin, sle_bound(leg, sle_leg_weights(upper, lower)))
    let foot = s_sink_new(80000, true)
    sle_hoof(foot, plan, x, z)
    sle_feather(foot, plan, x, z)
    folk_merge(
      skin,
      skin_bound(foot, lower, lower, fn(_point : Vec3F) { 0.0F }),
    )
  }
  let tail = s_sink_new(100000, true)
  sle_tail(tail, plan)
  folk_merge(
    skin,
    skin_bound(tail, SLE_B_TAIL, SLE_B_TAIL, fn(_point : Vec3F) { 0.0F }),
  )
  skin
}

///|
// rectangle in the atlas in pixels, y from the bottom: x, y, width, height
fn sle_skin_rect(region : Int32) -> (Int32, Int32, Int32, Int32) {
  if region == SLE_SK_AXON {
    (0, 0, 640, 512)
  } else if region == SLE_SK_LEG {
    (640, 256, 128, 256)
  } else if region == SLE_SK_HOOF {
    (896, 256, 64, 64)
  } else if region == SLE_SK_HAIR {
    (768, 256, 128, 256)
  } else if region == SLE_SK_EAR {
    (960, 256, 64, 128)
  } else if region == SLE_SK_EYE {
    (896, 384, 96, 96)
  } else {
    (640, 0, 64, 32)
  }
}

///|
// how much world the rectangle's a and b axes span, and how far relief 1 lifts.
// The axon's a rounds it and its b runs along it; on a leg, a lock and a hoof a
// runs along and b rounds
fn sle_skin_metric(region : Int32) -> (Float, Float, Float) {
  if region == SLE_SK_AXON {
    (2.4F, 3.3F, 0.0015F)
  } else if region == SLE_SK_LEG {
    (1.1F, 0.34F, 0.0015F)
  } else if region == SLE_SK_HOOF {
    (0.13F, 0.36F, 0.0008F)
  } else if region == SLE_SK_HAIR {
    (0.6F, 0.15F, 0.002F)
  } else if region == SLE_SK_EAR {
    (0.16F, 0.08F, 0.0015F)
  } else {
    (1.0F, 1.0F, 0.0F)
  }
}

///|
fn sle_skin_plan() -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = []
  let metrics : Array[(Float, Float, Float)] = []
  for region in 0..<SLE_SK_REGIONS {
    rects.push(sle_skin_rect(region))
    metrics.push(sle_skin_metric(region))
  }
  SkinPlan::{
    width: 1024,
    height: 512,
    inset: 3.0F,
    rects,
    metrics,
    colour: sle_skin_colour,
    relief: sle_skin_relief,
    rough: sle_skin_rough,
  }
}

///|
// how far a point of the axon's coat is from its underside, as a share of the
// half way round to its back or its bridge: 0 underneath, 0.5 on top. `a` rounds
// the axon from the underside
fn sle_side(a : Float) -> Float {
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
fn sle_axon_colour(a : Float, b : Float) -> Int32 {
  let back = 0.5F - 0.5F * s_cos(6.2831853F * a)
  let side = sle_side(a)
  let (shade, _) = skin_fur(a, b, 44, 3.0F, 401)
  let coat = s_mix_colour(SLE_FLANK, SLE_HIDE, s_sstep(0.3F, 0.8F, back))
  let mut colour = s_mix_colour(
    coat,
    SLE_BELLY,
    1.0F - s_sstep(0.04F, 0.22F, back),
  )
  // the dapples of a grey: faint lighter rings over the flanks and the barrel
  let dapple = s_value_noise(a * 9.0F, b * 14.0F, 8, 403)
  colour = s_mix_colour(
    colour,
    0x2A333D,
    s_sstep(0.60F, 0.80F, dapple) * s_bump(back, 0.42F, 0.26F) * 0.5F,
  )
  // the face a darker steel, a pale blaze down its bridge, a pale ring of
  // hairs round each eye, a soft dark muzzle with a mouth line and nostrils,
  // and a black nose
  let face = s_sstep(SLE_FACE - 0.02F, SLE_FACE + 0.02F, b)
  colour = s_mix_colour(colour, s_mix_colour(colour, 0x1B2128, 0.55F), face)
  let bridge = 2.0F * side
  let blaze = s_sstep(0.90F, 0.97F, bridge) *
    s_sstep(SLE_FACE - 0.03F, SLE_FACE + 0.02F, b) *
    (1.0F - s_sstep(SLE_MOUTH - 0.05F, SLE_MOUTH - 0.01F, b))
  colour = s_mix_colour(colour, 0x9AA3AC, blaze * 0.7F)
  let eye = ((side - SLE_EYE_AT) / 0.06F * ((side - SLE_EYE_AT) / 0.06F) +
  (b - SLE_EYE_ALONG) / 0.03F * ((b - SLE_EYE_ALONG) / 0.03F)).sqrt()
  let ring = 1.0F - s_sstep(0.8F, 1.3F, eye)
  colour = s_mix_colour(colour, 0x707882, ring * 0.35F)
  let muzzle = s_sstep(SLE_MOUTH - 0.05F, SLE_MOUTH + 0.02F, b) *
    (1.0F - s_sstep(0.25F, 0.4F, side))
  colour = s_mix_colour(colour, 0x15181C, muzzle * 0.85F)
  let aside = s_abs(side - 0.5F)
  let nostril = ((aside - 0.11F) / 0.06F * ((aside - 0.11F) / 0.06F) +
  (b - 0.865F) / 0.014F * ((b - 0.865F) / 0.014F)).sqrt()
  colour = s_mix_colour(colour, 0x07080A, 1.0F - s_sstep(0.8F, 1.1F, nostril))
  let mouth = (1.0F - s_sstep(0.004F, 0.012F, side)) *
    s_sstep(SLE_MOUTH - 0.006F, SLE_MOUTH, b) *
    (1.0F - s_sstep(SLE_MOUTH + 0.004F, SLE_MOUTH + 0.010F, b))
  colour = s_mix_colour(colour, 0x07080A, mouth)
  let nose = s_sstep(SLE_NOSE - 0.012F, SLE_NOSE + 0.008F, b)
  colour = s_mix_colour(colour, 0x0A0B0D, nose)
  skin_shade(colour, 1.0F + (shade - 1.0F) * (1.0F - nose) * (1.0F - muzzle))
}

///|
// the visible hemisphere of the eyeball projected onto a disc: a wide dark
// pupil, an amber iris with radial streaks, a rim, and one painted catchlight
fn sle_eye_radius(a : Float, b : Float) -> Float {
  2.0F * ((a - 0.5F) * (a - 0.5F) + (b - 0.5F) * (b - 0.5F)).sqrt()
}

///|
fn sle_eye_colour(a : Float, b : Float) -> Int32 {
  let hl = a - 0.405F
  let hv = b - 0.63F
  if hl * hl + hv * hv < 0.0032F {
    0xFFFFFF
  } else {
    let wide = (a - 0.5F) / 0.62F * ((a - 0.5F) / 0.62F) +
      (b - 0.5F) * (b - 0.5F)
    if wide < 0.09F {
      0x050403
    } else {
      let r = sle_eye_radius(a, b)
      if r < 0.74F {
        let angle = s_atan2(b - 0.5F, a - 0.5F)
        skin_shade(0x8A5E1E, 1.0F + 0.14F * s_sin(23.0F * angle + 1.0F))
      } else if r < 0.82F {
        0x14100A
      } else {
        0x1A1D22
      }
    }
  }
}

///|
fn sle_ramp_row(b : Float) -> Int32 {
  let row = (b * 16.5F).to_int()
  if row > 15 {
    15
  } else {
    row
  }
}

///|
fn sle_ramp_colour(row : Int32) -> Int32 {
  if row == SLE_RAMP_MARGIN {
    0x0A0C10
  } else if row == SLE_RAMP_LID {
    SLE_HIDE
  } else if row == SLE_RAMP_NOSE {
    0x0C0D10
  } else if row == SLE_RAMP_HOOF {
    0x262320
  } else {
    0x808080
  }
}

///|
fn sle_skin_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == SLE_SK_AXON {
    sle_axon_colour(a, b)
  } else if region == SLE_SK_LEG {
    // a runs down the leg: the hide of the barrel, darker toward the hoof. A
    // leg of its own colour read as a sleeve set on the body
    let (shade, _) = skin_fur(b, a, 12, 3.0F, 431)
    skin_shade(
      s_mix_colour(SLE_HIDE, 0x0E1115, s_sstep(0.55F, 0.95F, a)),
      shade,
    )
  } else if region == SLE_SK_HOOF {
    // b rounds the hoof: a band of lighter horn where the hair ends, and rings
    // of growth down it
    let band = s_sstep(0.0F, 0.06F, a) * (1.0F - s_sstep(0.12F, 0.22F, a))
    let ring = s_sin(a * 60.0F) * 0.08F
    skin_shade(
      s_mix_colour(0x242120, 0x5E544A, band),
      1.0F + ring * s_sstep(0.2F, 0.3F, a),
    )
  } else if region == SLE_SK_HAIR {
    // a runs down a lock: near-black with a cold sheen on its streaks
    let sheen = s_value_noise(a * 2.0F, b * 7.0F, 8, 433) - 0.5F
    s_mix_colour(
      skin_shade(0x0B0D11, 1.0F + 0.2F * sheen),
      0x2E3844,
      s_clamp01(0.5F + sheen) * 0.3F,
    )
  } else if region == SLE_SK_EYE {
    sle_eye_colour(a, b)
  } else if region == SLE_SK_EAR {
    // b rounds the leaf from its front edge: its cup faces a quarter round,
    // its back edge is at half and its back faces three quarters round
    let face = s_abs(4.0F * b - 1.0F)
    let cup = 1.0F - s_sstep(0.55F, 1.0F, face)
    let (shade, _) = skin_fur(b, a, 8, 0.6F, 435)
    let leaf = s_mix_colour(
      s_mix_colour(SLE_HIDE, 0x2E2A2C, cup * s_sstep(0.15F, 0.45F, a)),
      0x3A3E44,
      s_sstep(0.8F, 0.98F, a),
    )
    s_mix_colour(
      skin_shade(leaf, shade),
      0x08090B,
      cup * s_sstep(0.55F, 0.95F, a) * 0.6F,
    )
  } else if region == SLE_SK_RAMP {
    sle_ramp_colour(sle_ramp_row(b))
  } else {
    0x808080
  }
}

///|
fn sle_skin_relief(region : Int32, a : Float, b : Float) -> Float {
  if region == SLE_SK_AXON {
    skin_fur(a, b, 44, 3.0F, 401).1 * (1.0F - s_sstep(0.90F, 0.95F, b))
  } else if region == SLE_SK_LEG {
    skin_fur(b, a, 12, 3.0F, 431).1
  } else if region == SLE_SK_HAIR {
    skin_fur(a * 2.0F, b * 7.0F, 1, 1.0F, 437).1
  } else if region == SLE_SK_EAR {
    skin_fur(b, a, 8, 0.6F, 435).1
  } else if region == SLE_SK_HOOF {
    0.5F + 0.2F * (s_sin(a * 60.0F) * s_sstep(0.2F, 0.3F, a))
  } else {
    0.5F
  }
}

///|
fn sle_skin_rough(region : Int32, a : Float, b : Float) -> Float {
  if region == SLE_SK_EYE {
    if sle_eye_radius(a, b) < 0.74F {
      0.08F
    } else {
      0.8F
    }
  } else if region == SLE_SK_AXON {
    0.86F - 0.50F * s_sstep(SLE_NOSE - 0.10F, SLE_NOSE, b)
  } else if region == SLE_SK_HOOF {
    0.42F
  } else if region == SLE_SK_HAIR {
    0.62F
  } else if region == SLE_SK_RAMP {
    let row = sle_ramp_row(b)
    if row == SLE_RAMP_NOSE || row == SLE_RAMP_HOOF {
      0.4F
    } else {
      0.75F
    }
  } else {
    0.86F
  }
}

///|
// the maps on their own, for the tests and for looking at them
#export_name("sle_skin_debug")
pub fn sle_skin_debug(kind : Int32) -> JsValue {
  let plan = sle_skin_plan()
  if kind == 0 {
    to_js(skin_albedo(plan))
  } else if kind == 1 {
    to_js(skin_normal(plan))
  } else {
    to_js(skin_roughness(plan))
  }
}

///|
priv struct RainSleipnirRig {
  root : Int32
  body : Int32
  neck : Int32
  head : Int32
  tail : Int32
  legs : Array[Int32]
  knees : Array[Int32]
}

///|
fn sle_bone(
  state : AppState,
  parent : Int32,
  at : Vec3F,
  label : String,
) -> Int32 {
  let bone = s_spawn(state, "orb", at, Vec3F::one(), Vec3F::zero(), 0, label~)
  engine_do(state, "parent", [to_js(bone), to_js(parent)])
  engine_do(state, "opacityMode", [to_js(bone), to_js("hidden")])
  bone
}

///|
// Sleipnir on its bones under `root`: the mesh, the hidden bones in the order
// the skin names them, and the skin bound to them. A leg's upper bone stands at
// the shoulder or the hip a leg swings from and its lower bone at the knee or
// the hock
fn rain_sleipnir_bind(state : AppState, root : Int32) -> RainSleipnirRig {
  let plan = sle_skin_plan()
  let skin = sle_skin(plan)
  let mesh = folk_mesh_id(state, "rain-sleipnir", skin)
  let body = rain_mesh_part(
    state,
    root,
    mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "Horse_Sleipnir_Body",
  )
  skin_bind(state, plan, "rain-sleipnir-skin", body)
  s_mat(state, body, 0.0F, 0.8F, scatter=0.22F)
  let neck = sle_bone(state, root, sle_neck_foot(), "Horse_Sleipnir_Neck")
  let head = sle_bone(
    state,
    neck,
    vector_sub(sle_poll(), sle_neck_foot()),
    "Horse_Sleipnir_Head",
  )
  let tail = sle_bone(
    state,
    root,
    s_v(0.0F, 1.36F, -1.04F),
    "Horse_Sleipnir_Tail",
  )
  let bones : Array[JsValue] = [
    to_js(root),
    to_js(neck),
    to_js(head),
    to_js(tail),
  ]
  for (side, slot) in [(1.0F, SLE_B_EAR_A), (-1.0F, SLE_B_EAR_B)] {
    let bone = sle_bone(
      state,
      head,
      vector_sub(sle_ear_base(side), sle_poll()),
      if slot == SLE_B_EAR_A {
        "Horse_Sleipnir_Ear_L"
      } else {
        "Horse_Sleipnir_Ear_R"
      },
    )
    bones.push(to_js(bone))
  }
  let legs : Array[Int32] = []
  let knees : Array[Int32] = []
  let slots = sle_slots()
  for index in 0..<slots.length() {
    let (x, z) = slots[index]
    let joint = if index < 4 {
      s_v(0.0F, -0.66F, 0.004F)
    } else {
      s_v(0.0F, -0.60F, -0.04F)
    }
    let upper = sle_bone(state, root, s_v(x, 1.16F, z), "Horse_Sleipnir_Leg")
    let lower = sle_bone(state, upper, joint, "Horse_Sleipnir_Knee")
    legs.push(upper)
    knees.push(lower)
    bones.push(to_js(upper))
  }
  for lower in knees {
    bones.push(to_js(lower))
  }
  folk_skin(state, mesh, bones, skin)
  RainSleipnirRig::{ root, body, neck, head, tail, legs, knees, }
}
