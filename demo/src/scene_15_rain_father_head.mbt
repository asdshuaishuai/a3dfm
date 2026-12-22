///|
// The father's head on the sculpting pipeline, in the frame of his head's bone:
// y up its neck and z the way the rig faces (forward), written into a sink of
// its own and turned into place with the bone. The neck, the jaw and the skull
// are one axon read upward from the collar through a table of stations with
// its height carried forward; the nose, the brow, the sockets, the cheekbones,
// the hollow cheeks, the lips and the chin are strokes on it; each eye looks
// out of its socket under a lid; each ear is a leaf; and the hair is a cap
// over the scalp from the hairline to the nape, with locks swept back over it
const RAIN_F_H_STEPS : Int32 = 4

///|
const RAIN_F_H_SIDES : Int32 = 40

///|
// The axon's stations: where its spine passes at each height and the half depth
// and half width of its section there: up a neck round as a rope, out under the
// jaw, over a chin and a mouth, a nose bridge and eyes widest at the
// cheekbones, in over a brow and a forehead to the crown. Near the crown the
// sections shrink, so the top is round and not a cap
fn rain_father_head_stations() -> Array[(Vec3F, Vec3F)] {
  let stations : Array[(Vec3F, Vec3F)] = []
  for
    (at, size) in [
      (s_v(0.0F, -0.070F, 0.006F), s_v(0.050F, 0.050F, 0.0F)),
      (s_v(0.0F, -0.020F, 0.004F), s_v(0.049F, 0.049F, 0.0F)),
      (s_v(0.0F, 0.004F, 0.000F), s_v(0.052F, 0.054F, 0.0F)),
      (s_v(0.0F, 0.030F, -0.012F), s_v(0.070F, 0.060F, 0.0F)),
      (s_v(0.0F, 0.062F, -0.016F), s_v(0.075F, 0.064F, 0.0F)),
      (s_v(0.0F, 0.092F, -0.016F), s_v(0.077F, 0.067F, 0.0F)),
      (s_v(0.0F, 0.125F, -0.010F), s_v(0.077F, 0.070F, 0.0F)),
      (s_v(0.0F, 0.152F, -0.004F), s_v(0.075F, 0.070F, 0.0F)),
      (s_v(0.0F, 0.180F, 0.000F), s_v(0.071F, 0.068F, 0.0F)),
      (s_v(0.0F, 0.215F, 0.000F), s_v(0.059F, 0.058F, 0.0F)),
      (s_v(0.0F, 0.242F, 0.000F), s_v(0.036F, 0.036F, 0.0F)),
      (s_v(0.0F, 0.256F, 0.000F), s_v(0.000F, 0.000F, 0.0F)),
    ] {
    stations.push((at, size))
  }
  stations
}

///|
// where the axon's spine passes at height `y` and its share of the way from the
// collar to the crown, read straight between two stations
fn rain_father_level(y : Float) -> (Float, Float) {
  let stations = rain_father_head_stations()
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
fn rain_father_near(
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
// the wings of the nostrils; a brow stands over each socket, each eye sits in a
// press-in, the cheekbones stand out over hollow cheeks, the lips and the chin
// stand forward
fn rain_father_face(point : Vec3F) -> Vec3F {
  let (axis, _) = rain_father_level(point.y)
  let out = vector_normalize(s_v(point.x * 0.8F, 0.0F, point.z - axis))
  let mut lift = 0.0F
  let brow = 0.165F
  let tip = 0.104F
  let base = 0.088F
  let mut proud = 0.0F
  let mut half = 0.0F
  if point.y >= tip && point.y <= brow {
    proud = 0.022F * (brow - point.y) / (brow - tip)
    half = 0.010F + 0.005F * (brow - point.y) / (brow - tip)
  } else if point.y >= base && point.y < tip {
    proud = 0.022F * o_pow((point.y - base) / (tip - base), 0.6F)
    half = 0.015F + 0.009F * (tip - point.y) / (tip - base)
  }
  if proud > 0.0F {
    let lateral = 1.0F - point.x * point.x / (half * half)
    if lateral > 0.0F {
      lift += proud * o_pow(lateral, 0.7F)
    }
  }
  let face = s_sstep(-0.004F, 0.010F, point.y) *
    (1.0F - s_sstep(0.196F, 0.212F, point.y)) *
    s_sstep(0.008F, -0.012F, point.z - axis)
  if face > 0.0F {
    let across = s_abs(point.x)
    let side = if point.x >= 0.0F { 1.0F } else { -1.0F }
    let socket = rain_father_near(
      point,
      s_v(side * 0.031F, 0.125F, -0.072F),
      0.018F,
      0.032F,
    )
    let cheekbone = rain_father_near(
      point,
      s_v(side * 0.047F, 0.100F, -0.045F),
      0.018F,
      0.038F,
    )
    let hollow = rain_father_near(
      point,
      s_v(side * 0.050F, 0.066F, -0.040F),
      0.016F,
      0.034F,
    )
    let chin = rain_father_near(
      point,
      s_v(0.0F, 0.040F, -0.076F),
      0.014F,
      0.030F,
    )
    let upper_lip = rain_father_near(
      point,
      s_v(0.0F, 0.070F, -0.088F),
      0.014F,
      0.030F,
    )
    let lower_lip = rain_father_near(
      point,
      s_v(0.0F, 0.054F, -0.086F),
      0.014F,
      0.030F,
    )
    let mouth = s_bump(point.y, 0.062F, 0.0035F) *
      (1.0F - s_sstep(0.020F, 0.034F, across))
    let nostril = rain_father_near(
        point,
        s_v(0.0F, point.y, -0.080F),
        0.02F,
        0.04F,
      ) *
      (1.0F - s_sstep(0.014F, 0.024F, across)) *
      s_bump(point.y, 0.092F, 0.008F)
    lift += face *
      (
        0.0075F *
        s_bump(point.y, 0.152F, 0.014F) *
        (1.0F - s_sstep(0.040F, 0.066F, across)) -
        0.008F * socket +
        0.0045F * cheekbone -
        0.004F * hollow +
        0.006F * chin +
        0.0025F * upper_lip +
        0.0025F * lower_lip -
        0.0025F * mouth -
        0.004F * nostril
      )
  }
  let adams = rain_father_near(
    point,
    s_v(0.0F, -0.030F, -0.050F),
    0.010F,
    0.024F,
  )
  lift += 0.005F * adams * s_sstep(0.004F, -0.008F, point.z - axis)
  vector_add(point, vector_scale(out, lift))
}

///|
fn rain_father_head_axon() -> SkinAxon {
  skin_axon(
    rain_father_head_stations(),
    RAIN_F_H_STEPS,
    reference=s_v(0.0F, 0.0F, -1.0F),
  )
}

///|
// a point of the head's skin at height `y`, `a` round it as the coat reads it
// (the back of the head at 0, the face at 1/2), `lift` proud of it, before any
// stroke: where the hair grows
fn rain_father_crown(
  axon : SkinAxon,
  y : Float,
  a : Float,
  lift : Float,
) -> Vec3F {
  let (_, b) = rain_father_level(y)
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
// where the hair starts at `a` round the head: high on the forehead, lower at
// the temples, and at the nape behind
fn rain_father_hairline(a : Float) -> Float {
  let aside = s_abs(a - 0.5F)
  if aside <= 0.25F {
    0.150F + 0.028F * o_pow(1.0F - aside * 4.0F, 2.0F)
  } else {
    0.150F - 0.150F * o_pow((aside - 0.25F) * 4.0F, 1.5F)
  }
}

///|
// the hairline as a share of the way from the collar to the crown, for the coat
fn rain_father_hairline_share(a : Float) -> Float {
  rain_father_level(rain_father_hairline(a)).1
}

///|
// the eye looks out of the front of the face, a little to its own side
fn rain_father_eye(side : Float) -> EyeFrame {
  s_eye_frame(
    s_v(side * 0.031F, 0.125F, -0.075F),
    s_v(side * 0.22F, 0.03F, -0.97F),
    s_v(0.0F, 1.0F, 0.0F),
  )
}

///|
fn rain_father_lid(_beta : Float) -> Float {
  s_eye_margin(_beta, 0.82F)
}

///|
fn rain_father_eyes(sink : MeshSink, plan : SkinPlan) -> Unit {
  for side in [1.0F, -1.0F] {
    let eye = rain_father_eye(side)
    s_eye_cap(sink, eye, 0.0125F, 1.05F, 6, 14, fn(
      alpha : Float,
      beta : Float,
    ) {
      skin_uv(
        plan,
        RAIN_F_SK_EYE,
        0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
        0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
      )
    })
    s_eye_lid(
      sink,
      eye,
      rain_father_lid,
      fn(beta : Float) -> Float { rain_father_lid(beta) + 1.1F },
      2.9F,
      6.2831853F - 2.9F,
      0.0130F,
      10,
      6,
      fn(j : Int32) -> (Float, Float) {
        skin_uv(plan, RAIN_F_SK_SKIN, Float::from_int(j) / 12.0F, 0.5F)
      },
    )
    s_eye_shell(
      sink,
      eye,
      0.0F,
      rain_father_lid,
      1.75F,
      2.0F,
      2.9F,
      6.2831853F - 2.9F,
      0.0134F,
      10,
      6,
      fn(j : Int32) -> (Float, Float) {
        skin_uv(plan, RAIN_F_SK_SKIN, Float::from_int(j) / 12.0F, 0.5F)
      },
    )
  }
}

///|
// an ear: a narrow leaf that stands from the side of the head and leans back
fn rain_father_ear(sink : MeshSink, plan : SkinPlan, side : Float) -> Unit {
  let base = s_v(side * 0.069F, 0.135F, 0.004F)
  let top = s_v(side * 0.080F, 0.170F, 0.012F)
  let axis = vector_normalize(vector_sub(top, base))
  let reach = vector_sub(top, base)
  let opening = s_v(side * 0.9F, 0.1F, -0.4F)
  let cup = vector_normalize(
    vector_sub(opening, vector_scale(axis, s_dot(opening, axis))),
  )
  let across = vector_cross(cup, axis)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for k in 0..<=8 {
    let s = Float::from_int(k) / 8.0F
    let leaf = 0.004F * (1.0F - s) +
      0.016F * o_pow(s_sin(3.1415927F * s), 0.7F) * (1.0F - 0.12F * s) +
      0.0008F
    let centre = vector_add(
      vector_add(base, vector_scale(reach, s)),
      vector_scale(cup, -0.005F * s_sin(3.1415927F * s)),
    )
    rings.push(
      s_ring(
        centre,
        across,
        cup,
        leaf,
        0.0028F + 0.002F * s_sin(3.1415927F * s),
        10,
        2,
      ),
    )
    backs.push(vector_sub(centre, vector_scale(axis, 0.006F)))
  }
  skin_loft(sink, rings, backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      RAIN_F_SK_SKIN,
      Float::from_int(j) / 20.0F,
      Float::from_int(i) / 16.0F,
    )
  })
}

///|
// the hair: a cap over the scalp from the hairline to the nape, a little
// thicker toward the crown, and fifteen locks that lie on it and sweep back
// from the hairline, the front ones over the crown and down the back
fn rain_father_hair(sink : MeshSink, plan : SkinPlan, axon : SkinAxon) -> Unit {
  let cap : Array[Array[Vec3F]] = []
  let cap_backs : Array[Vec3F] = []
  for row in 0..<9 {
    let t = Float::from_int(row) / 8.0F
    let ring : Array[Vec3F] = []
    for column in 0..<33 {
      let a = Float::from_int(column) / 32.0F
      let start = rain_father_hairline(a)
      let lift = 0.012F * (1.0F - 0.45F * t) +
        0.002F * s_sin(a * 37.0F + t * 3.0F)
      ring.push(
        rain_father_crown(
          axon,
          start + (0.2525F - start) * t,
          a,
          if row == 8 {
            0.0F
          } else {
            lift
          },
        ),
      )
    }
    cap.push(ring)
    cap_backs.push(s_v(0.0F, 0.10F + 0.15F * t, 0.0F))
  }
  skin_loft(sink, cap, cap_backs, fn(i : Int32, j : Int32) {
    skin_uv(
      plan,
      RAIN_F_SK_HAIR,
      Float::from_int(j) / 32.0F,
      Float::from_int(i) / 8.0F,
    )
  })
  for lock in 0..<24 {
    let a = 0.05F + 0.90F * Float::from_int(lock) / 23.0F
    let aside = s_abs(a - 0.5F)
    let start = rain_father_hairline(a)
    let top = 0.248F - 0.014F * aside
    let path : Array[(Vec3F, Float)] = []
    for k in 0..<5 {
      let s = Float::from_int(k) / 4.0F
      path.push(
        (
          rain_father_crown(
            axon,
            start - 0.006F + (top - start + 0.006F) * s_sin(s * 1.5707963F),
            a,
            0.003F + 0.006F * s,
          ),
          0.0072F + 0.0022F * s_sin(s * 3.1415927F),
        ),
      )
    }
    if aside < 0.26F {
      let back = if a < 0.5F { 0.012F } else { 0.988F }
      for k in 1..<=3 {
        let s = Float::from_int(k) / 3.0F
        let y = top - (top - 0.070F) * s * s
        path.push(
          (
            rain_father_crown(axon, y, a + (back - a) * s, 0.009F),
            if k == 3 {
              0.0F
            } else {
              0.0088F - 0.0036F * s
            },
          ),
        )
      }
    } else {
      path[4] = (path[4].0, 0.0F)
    }
    let points : Array[Vec3F] = []
    let radii : Array[Float] = []
    for (point, radius) in path {
      points.push(point)
      radii.push(radius)
    }
    s_hose(sink, points, radii, 6, fn(i : Int32, j : Int32) {
      skin_uv(
        plan,
        RAIN_F_SK_HAIR,
        Float::from_int(j) / 6.0F,
        0.1F + Float::from_int(i) / 60.0F,
      )
    })
  }
}

///|
// what a sink holds, turned about `centre` by `rot` into another sink: the
// head is written in the frame of its bone and placed with it
fn rain_father_turn(
  into : MeshSink,
  from : MeshSink,
  centre : Vec3F,
  rot : MeshRot,
) -> Unit {
  let base = into.cursor / 8
  for v in 0..<(from.cursor / 8) {
    let at = v * 8
    let point = s_rot_apply(
      rot,
      s_v(
        float_get(from.data, at),
        float_get(from.data, at + 1),
        float_get(from.data, at + 2),
      ),
    )
    let normal = s_rot_apply(
      rot,
      s_v(
        float_get(from.data, at + 3),
        float_get(from.data, at + 4),
        float_get(from.data, at + 5),
      ),
    )
    s_sink_vertex(
      into,
      vector_add(centre, point),
      normal,
      float_get(from.data, at + 6),
      float_get(from.data, at + 7),
    )
  }
  if into.indexed {
    for index in from.indices {
      into.indices.push(index + base)
    }
  }
}

///|
// the father's head: the axon with its eyes and ears and its hair, turned into
// place on its bone
fn rain_father_head(
  sink : MeshSink,
  skin : RigSkin,
  centre : Vec3F,
  rot : MeshRot,
  plan : SkinPlan,
) -> Unit {
  let part = s_sink_new(40000, true)
  let axon = rain_father_head_axon()
  skin_axon_loft(
    part,
    plan,
    axon,
    RAIN_F_SK_FACE,
    RAIN_F_H_SIDES,
    rain_father_face,
  )
  rain_father_eyes(part, plan)
  for side in [1.0F, -1.0F] {
    rain_father_ear(part, plan, side)
  }
  rain_father_hair(part, plan, axon)
  rain_father_turn(sink, part, centre, rot)
  skin.run(part.cursor / 8, fn(_at : Int32) -> Unit { skin.one(RAIN_F_HEAD) })
}

///|
// A face on the head's share of the atlas, for either of them: `a` rounds the head from
// the back through the left cheek and the face (1/2) to the right cheek, `b` runs from the
// collar to the crown: shaded sockets under dark brows, lips, nostrils, stubble on the jaw
// and under the nose by `stubble`, and the scalp dark from the hairline up
fn rain_face_colour(
  a : Float,
  b : Float,
  skin~ : Int32,
  stubble~ : Float,
  hair~ : Int32,
) -> Int32 {
  let grain = s_value_noise(a * 30.0F, b * 50.0F, 8, 61) - 0.5F
  let mut colour = skin_shade(skin, 1.0F + 0.07F * grain)
  let aside = s_abs(a - 0.5F)
  let near = s_abs(aside - 0.073F)
  let socket = (1.0F - s_sstep(0.020F, 0.055F, near)) *
    (1.0F - s_sstep(0.012F, 0.040F, s_abs(b - 0.545F)))
  colour = s_mix_colour(colour, 0x8A6A58, 0.35F * socket)
  let brow = (1.0F - s_sstep(0.035F, 0.058F, near)) *
    (1.0F - s_sstep(0.006F, 0.014F, s_abs(b - 0.612F)))
  colour = s_mix_colour(colour, hair, brow)
  let lips = (1.0F - s_sstep(0.022F, 0.034F, aside)) *
    (1.0F - s_sstep(0.006F, 0.012F, s_abs(b - 0.364F)))
  colour = s_mix_colour(colour, 0x8E5A50, lips * 0.7F)
  let mouth = (1.0F - s_sstep(0.018F, 0.030F, aside)) *
    (1.0F - s_sstep(0.0012F, 0.0030F, s_abs(b - 0.360F)))
  colour = s_mix_colour(colour, 0x3A2420, mouth)
  let nostril = (1.0F - s_sstep(0.004F, 0.009F, s_abs(aside - 0.040F))) *
    (1.0F - s_sstep(0.0025F, 0.0060F, s_abs(b - 0.455F)))
  colour = s_mix_colour(colour, 0x2A1A16, nostril)
  let dots = s_sstep(0.50F, 0.80F, s_value_noise(a * 14.0F, b * 20.0F, 8, 63))
  let jaw = s_sstep(0.24F, 0.27F, b) *
    (1.0F - s_sstep(0.40F, 0.44F, b)) *
    (1.0F - s_sstep(0.16F, 0.20F, aside))
  let moustache = (1.0F - s_sstep(0.025F, 0.040F, aside)) *
    s_sstep(0.37F, 0.39F, b) *
    (1.0F - s_sstep(0.43F, 0.45F, b)) *
    0.7F
  colour = s_mix_colour(
    colour,
    0x4A403A,
    s_clamp01(jaw + moustache) * (0.22F + dots * 0.16F) * stubble,
  )
  let line = rain_father_hairline_share(a)
  colour = s_mix_colour(
    colour,
    s_mix_colour(hair, 0x4A3A30, 0.3F),
    s_sstep(line, line + 0.012F, b) * 0.92F,
  )
  colour
}

///|
// a hood down: the roll of it lying at the back of the collar, a tube of the lapel's cloth
// from one shoulder round the back of the neck to the other, sagging in the middle, on the
// chest's bone
fn rain_father_hood(
  sink : MeshSink,
  skin : RigSkin,
  chest : RigBone,
  plan : SkinPlan,
) -> Unit {
  let points : Array[Vec3F] = []
  let radii : Array[Float] = []
  for index in 0..<11 {
    let across = Float::from_int(index) / 5.0F - 1.0F
    let sag = 1.0F - across * across
    points.push(
      vector_add(
        chest.position,
        s_rot_apply(
          chest.rotation,
          s_v(across * 0.17F, 0.215F - 0.06F * sag, 0.105F + 0.06F * sag),
        ),
      ),
    )
    radii.push(0.030F + 0.028F * sag)
  }
  rain_father_hose(
    sink,
    skin,
    points,
    radii,
    10,
    RAIN_F_SK_LAPEL,
    plan,
    RAIN_F_CHEST,
  )
}
