///|
// The red squirrel, made the way the pelican was: every part a surface through
// rings by `s_loft`, reading its own rectangle of one skin, and written in a
// rest frame of its own (ahead, up, right) whose origin is the middle of its
// hold on the bark: the soles of its four paws lie 0.085 under it, so set the
// 0.17 off the bark the chapter gives it at twice its size, its feet are on
// the bark and its back out from it, its head down the trunk and its tail
// curling up over its back. A red squirrel after the field guides: a compact
// body, a wedge of a head with a pointed muzzle, dark eyes set well to the
// sides, small ears with tufts, short forelegs and folded hindlegs, and the
// tail a thick plume furred all round.
//
// Its body is one surface, the axon: a table of stations read from the rump's
// pole to the nose, each where the spine passes and how tall and how wide the
// section is there, run through as splines and lofted. The head is not a part
// set on the neck but the front of that surface, and what makes a head of it —
// the muzzle, the cheeks, a socket round each eye under a brow, the chin and
// the nose's pad — are strokes on it, each a swell or a press-in that falls to
// nothing outside its own reach. The first squirrel had an egg, a tube and a
// cone set end to end, and the bare model showed every seam of them.

///|
// the rings read between two stations of the axon, and the points round each
const SQU_AXON_STEPS : Int32 = 4

///|
const SQU_AXON_SIDES : Int32 = 36

///|
// the rings and the points round each of the tail's plume
const SQU_TAIL_RINGS : Int32 = 41

///|
const SQU_TAIL_SIDES : Int32 = 20

///|
// the eye looks out along an axis 25 degrees forward from the side of the head
// and 13 up. Its eyeball is large and sits deep, its centre this far out from
// the head's, so what shows of it is a shallow dome: an eyeball of half the
// size set level with the face showed a whole hemisphere and read as a marble
// stuck on the cheek
const SQU_EYE_AXIS_X : Float = 0.42F

///|
const SQU_EYE_AXIS_Y : Float = 0.22F

///|
const SQU_EYE_AXIS_Z : Float = 0.88F

///|
const SQU_EYE_OUT : Float = 0.052F

///|
// the lids meet at the corners, level with the axis of the eye, and the lower
// lid's margin opens this far below it at the bottom
const SQU_EYE_UNDER : Float = 0.87F

///|
// how far the upper lid turns from open to shut: it opens as far above the
// axis as the lower lid's margin lies below it, so the eye is round
const SQU_EYE_SWEEP : Float = 1.74F

///|
// how far the upper lid's shell reaches back from its margin: shut, it covers
// the whole opening
const SQU_EYE_REACH : Float = 2.4F

///|
// where each lid's band begins before the eye's far corner: its azimuth runs
// from here past both corners to the matching end
const SQU_EYE_CORNER : Float = 2.9F

///|
fn squ_head_centre() -> Vec3F {
  s_v(0.285F, 0.075F, 0.0F)
}

///|
fn squ_hip_centre() -> Vec3F {
  s_v(-0.12F, 0.05F, 0.0F)
}

///|
// The axon's stations: where its spine passes and the half height and the half
// width of its section, read like a table off a squirrel's side and front
// views. From the rump's pole down the barrel of the body, in at the chest,
// through a short neck to a skull rounder than it is long, and out along a
// wedge of a muzzle to the nose. The back arches over the hips and slopes down
// to the neck, the crown of the head between the two heights; the belly clears
// the bark by a finger's width, so the feet stand free of its outline. Near
// each pole the sections shrink as a sphere's would, so the ends are round and
// not caps
fn squ_axon_stations() -> Array[(Vec3F, Vec3F)] {
  let spine : Array[Vec3F] = []
  let girth : Array[Vec3F] = []
  for
    (at, size) in [
      (s_v(-0.25F, 0.05F, 0.0F), s_v(0.0F, 0.0F, 0.0F)),
      (s_v(-0.238F, 0.05F, 0.0F), s_v(0.05F, 0.046F, 0.0F)),
      (s_v(-0.212F, 0.05F, 0.0F), s_v(0.086F, 0.08F, 0.0F)),
      (s_v(-0.165F, 0.052F, 0.0F), s_v(0.112F, 0.1F, 0.0F)),
      (s_v(-0.09F, 0.055F, 0.0F), s_v(0.124F, 0.106F, 0.0F)),
      (s_v(0.0F, 0.055F, 0.0F), s_v(0.12F, 0.102F, 0.0F)),
      (s_v(0.085F, 0.052F, 0.0F), s_v(0.102F, 0.09F, 0.0F)),
      (s_v(0.15F, 0.05F, 0.0F), s_v(0.08F, 0.072F, 0.0F)),
      (s_v(0.19F, 0.058F, 0.0F), s_v(0.062F, 0.059F, 0.0F)),
      (s_v(0.23F, 0.07F, 0.0F), s_v(0.066F, 0.061F, 0.0F)),
      (s_v(0.27F, 0.076F, 0.0F), s_v(0.073F, 0.068F, 0.0F)),
      (s_v(0.305F, 0.076F, 0.0F), s_v(0.07F, 0.064F, 0.0F)),
      (s_v(0.34F, 0.068F, 0.0F), s_v(0.046F, 0.036F, 0.0F)),
      (s_v(0.368F, 0.062F, 0.0F), s_v(0.028F, 0.021F, 0.0F)),
      (s_v(0.385F, 0.059F, 0.0F), s_v(0.014F, 0.011F, 0.0F)),
      (s_v(0.393F, 0.058F, 0.0F), s_v(0.0F, 0.0F, 0.0F)),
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
// The strokes, on the axon's own surface. A swell or a press-in is a share of
// a direction's own reach: it is whole where the surface faces that way and
// falls smoothly to nothing before it turns aside, so strokes blend into the
// form and never leave a seam. The haunches are the thighs: each hip swells
// low, back and out, and the shin leaves that swell. On the head the muzzle
// stands forward and gathers to the nose, the cheeks fill out below and behind
// each eye, the eye sits in a press-in that reaches as far as its lids, and a
// brow stands over it
fn squ_axon_stroke(point : Vec3F) -> Vec3F {
  let mut out = point
  let hip = vector_normalize(vector_sub(point, squ_hip_centre()))
  for side in [1.0F, -1.0F] {
    let swell = s_peak(hip, s_v(-0.5F, -0.42F, side * 0.76F), 2)
    out = vector_add(out, vector_scale(hip, 0.052F * swell))
  }
  let face = vector_normalize(vector_sub(point, squ_head_centre()))
  let muzzle = s_peak(face, s_v(1.0F, -0.2F, 0.0F), 3)
  let chin = s_peak(face, s_v(0.8F, -0.6F, 0.0F), 3)
  let pad = s_peak(face, s_v(1.0F, 0.05F, 0.0F), 3)
  out = vector_add(
    out,
    vector_scale(
      face,
      0.024F * muzzle * muzzle + 0.012F * chin * chin + 0.01F * pad * pad * pad,
    ),
  )
  for side in [1.0F, -1.0F] {
    let cheek = s_peak(face, s_v(0.38F, -0.7F, side * 0.6F), 2)
    let brow = s_peak(face, s_v(0.3F, 0.9F, side * 0.3F), 2)
    // the socket: a press-in a little wider than the lids, measured from the
    // eye's centre, so it never reaches the muzzle or the neck. Wide and deep,
    // it was a saucer the eyeball stood on
    let off = vector_sub(point, squ_eye_centre(side))
    let socket = 1.0F -
      s_sstep(
        0.022F,
        0.034F,
        (off.x * off.x + off.y * off.y + off.z * off.z).sqrt(),
      )
    out = vector_add(
      out,
      vector_scale(face, 0.024F * cheek - 0.009F * socket + 0.014F * brow),
    )
  }
  out
}

///|
// the squirrel's axon, and its coat at a point of it after the strokes
fn squ_axon() -> SkinAxon {
  skin_axon(squ_axon_stations(), SQU_AXON_STEPS)
}

///|
fn squ_axon_rest(axon : SkinAxon, a : Float, b : Float) -> Vec3F {
  squ_axon_stroke(skin_axon_base(axon, a, b))
}

///|
fn squ_axon_normal_rest(axon : SkinAxon, a : Float, b : Float) -> Vec3F {
  skin_axon_normal(axon, squ_axon_stroke, a, b)
}

///|
fn squ_animal_axon(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  skin_axon_loft(sink, plan, axon, SQU_SK_AXON, SQU_AXON_SIDES, squ_axon_stroke)
}

///|
// The eye looks out along an axis 25 degrees round from the nose and 13 up: a
// squirrel's eyes sit well to the sides of its head
fn squ_eye_frame(side : Float) -> EyeFrame {
  let rest = s_v(SQU_EYE_AXIS_X, SQU_EYE_AXIS_Y, SQU_EYE_AXIS_Z * side)
  s_eye_frame(squ_eye_centre(side), rest, s_v(0.0F, 1.0F, 0.0F))
}

///|
fn squ_eye_centre(side : Float) -> Vec3F {
  vector_add(
    squ_head_centre(),
    vector_scale(
      s_v(SQU_EYE_AXIS_X, SQU_EYE_AXIS_Y, SQU_EYE_AXIS_Z * side),
      SQU_EYE_OUT,
    ),
  )
}

///|
fn squ_eye_lower(beta : Float) -> Float {
  s_eye_margin(beta, SQU_EYE_UNDER)
}

///|
// the texture of a lid's rows: its margin is the margin colour whole, the next
// row half of it and the rest lid
fn squ_lid_row_uv(plan : SkinPlan, j : Int32) -> (Float, Float) {
  if j == 0 {
    skin_ramp_uv(plan, SQU_SK_RAMP, SQU_RAMP_MARGIN, 0.5F)
  } else if j == 1 {
    skin_ramp_uv(plan, SQU_SK_RAMP, SQU_RAMP_LID, 1.0F)
  } else {
    skin_ramp_uv(plan, SQU_SK_RAMP, SQU_RAMP_LID, 0.5F)
  }
}

///|
// the eyeball's cap with the iris painted round its axis, the lower lid, and
// the upper lid's shell, which `lid` 1 shuts over the whole opening. Both lids
// run a little past the corners of the eye, so their open ends lie under each
// other and under the face: stopped at the corners, each end showed as a dark
// tick
fn squ_animal_eye(
  sink : MeshSink,
  plan : SkinPlan,
  side : Float,
  lid : Float,
) -> Unit {
  let eye = squ_eye_frame(side)
  s_eye_cap(sink, eye, 0.028F, 1.7453F, 7, 14, fn(alpha : Float, beta : Float) {
    skin_uv(
      plan,
      SQU_SK_EYE,
      0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
      0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
    )
  })
  s_eye_lid(
    sink,
    eye,
    squ_eye_lower,
    fn(beta : Float) -> Float { squ_eye_lower(beta) + 1.1F },
    SQU_EYE_CORNER,
    6.2831853F - SQU_EYE_CORNER,
    0.03F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { squ_lid_row_uv(plan, j) },
  )
  s_eye_shell(
    sink,
    eye,
    lid,
    squ_eye_lower,
    SQU_EYE_SWEEP,
    SQU_EYE_REACH,
    SQU_EYE_CORNER,
    6.2831853F - SQU_EYE_CORNER,
    0.031F,
    10,
    6,
    fn(j : Int32) -> (Float, Float) { squ_lid_row_uv(plan, j) },
  )
}

///|
// a tuft of fur as solid geometry, a four-sided spike: a diamond at its root,
// a smaller one past half way and a point, bent a little to one side by its
// seed. A card cut to a shape would have cast the shadow of its whole
// rectangle, the shadow pass having no test of the texture's alpha
fn squ_spike(
  sink : MeshSink,
  plan : SkinPlan,
  root : Vec3F,
  direction : Vec3F,
  reach : Float,
  half : Float,
  across : Vec3F,
  seed : Int32,
) -> Unit {
  let along = vector_normalize(direction)
  let across = vector_normalize(
    vector_sub(across, vector_scale(along, s_dot(across, along))),
  )
  let flat = vector_cross(along, across)
  let bend = (city_hash(Float::from_int(seed), 1.0F, 5.0F) - 0.5F) *
    reach *
    0.4F
  let middle = vector_add(
    vector_add(root, vector_scale(along, reach * 0.52F)),
    vector_scale(flat, bend * 0.4F),
  )
  let end = vector_add(
    vector_add(root, vector_scale(along, reach)),
    vector_scale(flat, bend),
  )
  let diamond = fn(centre : Vec3F, size : Float) -> Array[Vec3F] {
    [
      vector_add(centre, vector_scale(across, size)),
      vector_add(centre, vector_scale(flat, size * 0.6F)),
      vector_sub(centre, vector_scale(across, size)),
      vector_sub(centre, vector_scale(flat, size * 0.6F)),
    ]
  }
  let rings : Array[Array[Vec3F]] = [
    diamond(root, half),
    diamond(middle, half * 0.55F),
    [end, end, end, end],
  ]
  skin_loft(sink, rings, [root, middle, middle], fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      SQU_SK_TUFT,
      Float::from_int(i) / 2.0F,
      Float::from_int(j) / 4.0F,
    )
  })
}

///|
// an ear: a narrow leaf that stands up off the top of the skull and leans
// back, bowed away from its cup so the cup opens outward and a little forward,
// its rim rust and its cup dark; and tufts of hair off its back edge, the
// highest the longest
fn squ_animal_ear(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let base = s_v(0.262F, 0.131F, side * 0.03F)
  let top = s_v(0.238F, 0.193F, side * 0.042F)
  let axis = vector_normalize(vector_sub(top, base))
  let reach = vector_sub(top, base)
  let cup = vector_normalize(
    vector_sub(
      s_v(0.2F, 0.0F, side),
      vector_scale(axis, s_dot(s_v(0.2F, 0.0F, side), axis)),
    ),
  )
  let across = vector_cross(cup, axis)
  let leaf = fn(s : Float) -> Float {
    0.009F * (1.0F - s) +
    0.024F * o_pow(s_sin(3.1415927F * s), 0.7F) * (1.0F - 0.25F * s) +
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
        0.0035F + 0.004F * s_sin(3.1415927F * s),
        12,
        2,
      ),
    )
    backs.push(vector_sub(centre(s), vector_scale(axis, 0.01F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      SQU_SK_EAR,
      Float::from_int(i) / 8.0F,
      Float::from_int(j) / 12.0F,
    )
  })
  // `across` is the cup crossed into the ear's axis, so it runs to the back
  // edge of the right ear and the front edge of the left. The tufts root in
  // the back edge and at the tip and sweep on along the ear, past its tip: the
  // brush a red squirrel's ear ends in. Rooted inside the cup they lay across
  // it and tore it; long and few, they read as spines
  let back = vector_scale(across, side)
  let length = s_dot(reach, reach).sqrt()
  for k in 0..<6 {
    let s = 0.4F + 0.11F * Float::from_int(k)
    let seed = 40 + k + (if side > 0.0F { 0 } else { 20 })
    let root = vector_add(
      centre(s),
      vector_scale(back, leaf(s) * 0.82F - 0.0015F),
    )
    let sweep = 0.3F + 0.25F * city_hash(Float::from_int(seed), 2.0F, 3.0F)
    squ_spike(
      sink,
      plan,
      root,
      vector_normalize(
        vector_add(
          vector_add(vector_scale(axis, 1.0F), vector_scale(back, sweep)),
          vector_scale(
            cup,
            0.12F * city_hash(Float::from_int(seed), 3.0F, 5.0F),
          ),
        ),
      ),
      (1.0F - s) * length * 1.25F +
      0.012F +
      0.014F * city_hash(Float::from_int(seed), 4.0F, 7.0F),
      0.0018F,
      cup,
      seed,
    )
  }
  for k in 0..<6 {
    let seed = 60 + k + (if side > 0.0F { 0 } else { 20 })
    let root = vector_add(
      centre(0.94F),
      vector_scale(across, (Float::from_int(k) - 2.5F) * 0.0022F),
    )
    squ_spike(
      sink,
      plan,
      root,
      vector_normalize(
        vector_add(
          vector_add(
            vector_scale(axis, 1.0F),
            vector_scale(back, 0.1F * Float::from_int(k) - 0.25F),
          ),
          vector_scale(
            cup,
            0.1F + 0.25F * city_hash(Float::from_int(seed), 3.0F, 5.0F),
          ),
        ),
      ),
      0.014F + 0.016F * city_hash(Float::from_int(seed), 4.0F, 7.0F),
      0.002F,
      cup,
      seed,
    )
  }
}

///|
// The forelegs come out of the chest down the bark to a small paw and three
// toes. A hindleg's thigh is the haunch, which is the axon's own swell: what
// is drawn of the leg is the shin that leaves the haunch's lower front, runs
// back down the flank, and a long foot forward along the bark to four toes.
// The soles lie on the bark, 0.085 under the origin. A limb's first station is
// well inside the body and its last is near a point, so neither of its open
// ends shows: a tube whose first ring reached out through the body's surface
// read as a sleeve cut off flat. The first squirrel also had a thigh for a
// tube set on the flank, and from every bearing it read as a sleeve stuck on
// the body
fn squ_animal_foreleg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let s = side
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.1F, 0.012F, s * 0.04F), 0.026F),
      (s_v(0.104F, -0.03F, s * 0.075F), 0.025F),
      (s_v(0.133F, -0.056F, s * 0.086F), 0.021F),
      (s_v(0.165F, -0.066F, s * 0.086F), 0.018F),
    ],
    11,
    10,
    SQU_SK_FORELEG,
  )
  skin_limb(
    sink,
    plan,
    [
      (s_v(0.165F, -0.066F, s * 0.086F), 0.018F),
      (s_v(0.195F, -0.067F, s * 0.085F), 0.02F),
      (s_v(0.222F, -0.069F, s * 0.084F), 0.015F),
      (s_v(0.236F, -0.07F, s * 0.084F), 0.005F),
    ],
    9,
    8,
    SQU_SK_PAW,
  )
  for k in 0..<3 {
    let fan = Float::from_int(k) - 1.0F
    let root = s_v(0.218F, -0.074F, s * (0.084F + fan * 0.008F))
    skin_limb(
      sink,
      plan,
      [
        (root, 0.0085F),
        (vector_add(root, s_v(0.016F, -0.001F, s * fan * 0.005F)), 0.006F),
        (vector_add(root, s_v(0.03F, -0.002F, s * fan * 0.009F)), 0.0035F),
      ],
      5,
      5,
      SQU_SK_TOE,
    )
  }
}

///|
// the hind leg of one side: a thigh that leaves the haunch, a shin back down
// the flank and a long foot forward along the bark
fn squ_animal_hindleg(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let s = side
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.075F, -0.012F, s * 0.055F), 0.03F),
      (s_v(-0.14F, -0.045F, s * 0.1F), 0.028F),
      (s_v(-0.186F, -0.056F, s * 0.1F), 0.022F),
      (s_v(-0.198F, -0.064F, s * 0.102F), 0.016F),
      (s_v(-0.184F, -0.068F, s * 0.105F), 0.008F),
    ],
    15,
    10,
    SQU_SK_HINDLEG,
  )
  // the foot starts inside the shin, rounds the heel and runs forward; the
  // shin's last rings curve round the heel into the foot, so the corner of the
  // heel is one rounded mass and neither tube ends in the open
  skin_limb(
    sink,
    plan,
    [
      (s_v(-0.168F, -0.05F, s * 0.1F), 0.016F),
      (s_v(-0.192F, -0.061F, s * 0.103F), 0.018F),
      (s_v(-0.165F, -0.066F, s * 0.108F), 0.021F),
      (s_v(-0.115F, -0.067F, s * 0.11F), 0.02F),
      (s_v(-0.07F, -0.068F, s * 0.108F), 0.015F),
      (s_v(-0.052F, -0.07F, s * 0.107F), 0.005F),
    ],
    13,
    8,
    SQU_SK_PAW,
    a_from=0.3F,
  )
  for k in 0..<4 {
    let fan = Float::from_int(k) - 1.5F
    let root = s_v(-0.074F, -0.074F, s * (0.108F + fan * 0.0075F))
    skin_limb(
      sink,
      plan,
      [
        (root, 0.0085F),
        (vector_add(root, s_v(0.017F, -0.001F, s * fan * 0.004F)), 0.006F),
        (vector_add(root, s_v(0.032F, -0.002F, s * fan * 0.007F)), 0.0035F),
      ],
      5,
      5,
      SQU_SK_TOE,
    )
  }
}

///|
// the tail: a thick plume that leaves the rump, rises behind the back and
// curls forward over it. Its own surface is ruffled into clumps of fur, eight
// round it, leaning toward its tip as they run along it: the radius swells
// and sinks by a quarter, so the silhouette is broken without a card, and
// spikes rooted in the surface carry it on. A smooth plume read as a
// croissant. A row of tufts down the squirrel's back breaks that outline too

///|
// the line the plume runs along, from the rump up and forward over the back
fn squ_tail_spine() -> Array[Vec3F] {
  s_spline(
    [
      s_v(-0.19F, 0.09F, 0.0F),
      s_v(-0.31F, 0.135F, 0.0F),
      s_v(-0.4F, 0.27F, 0.0F),
      s_v(-0.41F, 0.44F, 0.0F),
      s_v(-0.34F, 0.58F, 0.0F),
      s_v(-0.22F, 0.65F, 0.0F),
    ],
    SQU_TAIL_RINGS,
  )
}

///|
// how far along the plume a point of it is: the ring its surface stands nearest
fn squ_tail_share(point : Vec3F) -> Float {
  let spine = squ_tail_spine()
  let mut best = 0
  let mut least = 1.0e9F
  for i in 0..<spine.length() {
    let reach = o_length(o_sub(point, spine[i]))
    if reach < least {
      least = reach
      best = i
    }
  }
  Float::from_int(best) / Float::from_int(SQU_TAIL_RINGS - 1)
}

///|
// `back` takes the tufts that stand down the squirrel's back: they belong to
// the body and not to the plume
fn squ_animal_tail(
  sink : MeshSink,
  plan : SkinPlan,
  axon : SkinAxon,
  back~ : MeshSink,
) -> Unit {
  let spine = squ_tail_spine()
  let radius = fn(s : Float) -> Float {
    0.002F +
    0.1F * o_pow(s_sin(3.1415927F * s), 0.7F) +
    0.02F * o_pow(1.0F - s, 3.0F)
  }
  let (axis_a, axis_b) = s_frames(spine, s_v(0.0F, 0.0F, 1.0F))
  let last = SQU_TAIL_RINGS - 1
  // a point of the plume's surface at ring `i`, `b` of the way round it
  let coat = fn(i : Int32, b : Float) -> Vec3F {
    let theta = 6.2831853F * b
    let radial = vector_add(
      vector_scale(axis_a[i], s_cos(theta)),
      vector_scale(axis_b[i], s_sin(theta)),
    )
    let share = Float::from_int(i) / Float::from_int(last)
    // the clumps are whole in number round the tail and lean by whole cells,
    // so the coat meets itself where it wraps
    let clump = s_value_noise(b, share * 0.5F - 0.25F * b, 8, 311) - 0.5F
    let ruffle = 1.0F + 0.5F * clump * s_sin(3.1415927F * share)
    vector_add(spine[i], vector_scale(radial, radius(share) * ruffle))
  }
  let rings : Array[Array[Vec3F]] = []
  for i in 0..<=last {
    let ring : Array[Vec3F] = []
    for j in 0..<SQU_TAIL_SIDES {
      ring.push(coat(i, Float::from_int(j) / Float::from_int(SQU_TAIL_SIDES)))
    }
    rings.push(ring)
  }
  skin_loft(sink, rings, spine, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      SQU_SK_TAIL,
      Float::from_int(i) / Float::from_int(last),
      Float::from_int(j) / Float::from_int(SQU_TAIL_SIDES),
    )
  })
  for i in 1..<last {
    let tangent = vector_normalize(vector_sub(spine[i + 1], spine[i - 1]))
    let turn = city_hash(Float::from_int(i), 1.0F, 9.0F)
    let share = Float::from_int(i) / Float::from_int(last)
    for k in 0..<6 {
      let b = Float::from_int(k) / 6.0F + turn / 6.0F
      let theta = 6.2831853F * b
      let radial = vector_normalize(
        vector_add(
          vector_scale(axis_a[i], s_cos(theta)),
          vector_scale(axis_b[i], s_sin(theta)),
        ),
      )
      let reach = (
          0.016F +
          0.016F * city_hash(Float::from_int(i), Float::from_int(k), 3.0F)
        ) *
        (1.0F - 0.45F * s_sstep(0.75F, 1.0F, share))
      squ_spike(
        sink,
        plan,
        vector_sub(coat(i, b), vector_scale(radial, 0.004F)),
        vector_normalize(vector_add(radial, vector_scale(tangent, 0.6F))),
        reach,
        0.0042F,
        vector_normalize(vector_cross(tangent, radial)),
        i * 8 + k,
      )
    }
  }
  for k in 0..<12 {
    let b = 0.1F + 0.38F * Float::from_int(k) / 11.0F
    let a = 0.5F + (city_hash(Float::from_int(k), 2.0F, 11.0F) - 0.5F) * 0.3F
    let normal = squ_axon_normal_rest(axon, a, b)
    let root = vector_sub(
      squ_axon_rest(axon, a, b),
      vector_scale(normal, 0.004F),
    )
    squ_spike(
      back,
      plan,
      root,
      vector_normalize(
        vector_add(vector_scale(normal, 0.6F), s_v(-1.0F, 0.1F, 0.0F)),
      ),
      0.016F + 0.012F * city_hash(Float::from_int(k), 3.0F, 13.0F),
      0.0042F,
      s_v(0.0F, 0.0F, 1.0F),
      200 + k,
    )
  }
}

///|
// The squirrel's bones, in the order its skin names them: the animal itself,
// which is the root, the head, the root of the plume and its middle, and a
// foreleg and a hindleg on either side (`side` +1 and -1 of the rest frame)
const SQU_B_ROOT : Int32 = 0

///|
const SQU_B_HEAD : Int32 = 1

///|
const SQU_B_PLUME : Int32 = 2

///|
const SQU_B_TIP : Int32 = 3

///|
const SQU_B_FORE_A : Int32 = 4

///|
const SQU_B_FORE_B : Int32 = 5

///|
const SQU_B_HIND_A : Int32 = 6

///|
const SQU_B_HIND_B : Int32 = 7

///|
// one whole squirrel, twice its size, on its bones: every part is written into
// a sink of its own and bound there. A leg follows its bone whole, turning
// about its shoulder or its hip, and its first ring is inside the body, so
// the turn does not open it. The body gives from its own bone to the head's
// over the neck and the plume from its root's bone to its middle's. Returns
// the animal
fn squ_animal_bound(
  state : AppState,
  plan : SkinPlan,
) -> (Int32, Array[JsValue]) {
  let axon = squ_axon()
  let body = s_sink_new(60000, true)
  squ_animal_axon(body, plan, axon)
  for side in [1.0F, -1.0F] {
    squ_animal_eye(body, plan, side, 0.0F)
    squ_animal_ear(body, plan, side)
  }
  let plume = s_sink_new(120000, true)
  squ_animal_tail(plume, plan, axon, back=body)
  let fore_a = s_sink_new(40000, true)
  squ_animal_foreleg(fore_a, plan, 1.0F)
  let fore_b = s_sink_new(40000, true)
  squ_animal_foreleg(fore_b, plan, -1.0F)
  let hind_a = s_sink_new(40000, true)
  squ_animal_hindleg(hind_a, plan, 1.0F)
  let hind_b = s_sink_new(40000, true)
  squ_animal_hindleg(hind_b, plan, -1.0F)
  let skin = skin_bound(body, SQU_B_ROOT, SQU_B_HEAD, fn(point : Vec3F) {
    s_sstep(0.135F, 0.215F, point.x)
  })
  folk_merge(
    skin,
    skin_bound(plume, SQU_B_PLUME, SQU_B_TIP, fn(point : Vec3F) {
      s_sstep(0.3F, 0.55F, squ_tail_share(point))
    }),
  )
  for
    (part, slot) in [
      (fore_a, SQU_B_FORE_A),
      (fore_b, SQU_B_FORE_B),
      (hind_a, SQU_B_HIND_A),
      (hind_b, SQU_B_HIND_B),
    ] {
    folk_merge(skin, skin_bound(part, slot, slot, fn(_point : Vec3F) { 0.0F }))
  }
  let mesh = folk_mesh_id(state, "ygg-squirrel", skin)
  let squirrel = s_spawn_mesh(
    state,
    mesh,
    Vec3F::zero(),
    s_v(2.0F, 2.0F, 2.0F),
    Vec3F::zero(),
    0xFFFFFF,
    label="ratatoskr",
  )
  s_mat(state, squirrel, 0.0F, 0.85F, scatter=0.25F)
  skin_bind(state, plan, "ygg-squirrel-skin", squirrel)
  let spine = squ_tail_spine()
  let bones : Array[JsValue] = [to_js(squirrel)]
  for
    (slot, at) in [
      (SQU_B_HEAD, s_v(0.185F, 0.052F, 0.0F)),
      (SQU_B_PLUME, spine[0]),
      (SQU_B_TIP, spine[16]),
      (SQU_B_FORE_A, s_v(0.1F, 0.012F, 0.04F)),
      (SQU_B_FORE_B, s_v(0.1F, 0.012F, -0.04F)),
      (SQU_B_HIND_A, s_v(-0.075F, -0.012F, 0.055F)),
      (SQU_B_HIND_B, s_v(-0.075F, -0.012F, -0.055F)),
    ] {
    ignore(slot)
    let bone = ygg_bone(state, squirrel, at, "squirrel-bone")
    bones.push(to_js(bone))
  }
  folk_skin(state, mesh, bones, skin)
  (squirrel, bones)
}
