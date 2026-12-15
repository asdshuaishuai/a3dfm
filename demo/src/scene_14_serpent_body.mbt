///|
// The serpent, the sixth creature on the sculpting pipeline, after the hart.
// It is not modelled straight and then posed: each serpent is written lying
// where it lies, on the bole of the ash or along the top of one of its limbs,
// so its body is a path in the world and its rings are cut across that path.
//
// A serpent climbs a bole the way a rat snake does, in a long S up the bark,
// and when it basks the hinder seven tenths of its body lie still while the
// forebody is raised off the bark, off the top of its S, and the head turns
// about. So the body runs along its carrier — the bole's surface, or a limb's
// — in two humps to either side of its bearing, and the forebody leaves the
// carrier there and rises along it, away from the bark.
//
// The path runs `SERP_RINGS` steps from the tail to the snout, each sample
// where the spine passes, which way its back faces, and how wide and how tall
// its section is there. The rings are lofts through the samples, the
// belly at the start of each ring, so the coat reads round from the belly. The
// hinder part is the root's own; the forebody gives from the root to a bone
// where it leaves the bark, from that bone to the next, and from the next to
// the head's bone; the tongue is a bone of its own, which a scale track
// flicks.

///|
// samples along the path, the tail's the first and the snout's the last
const SERP_RINGS : Int32 = 96

///|
const SERP_SIDES : Int32 = 14

///|
// where the body leaves its carrier: the share of the way from the tail
const SERP_LIFT : Float = 0.72F

///|
// the belly stands this far off the bark the carrier is drawn with, whose
// relief stands proud of it
const SERP_OFF_BARK : Float = 0.055F

///|
// how far the body swings to either side of its bearing: along a bole in
// metres around it, along a limb across its top
const SERP_SWING_BOLE : Float = 0.5F

///|
const SERP_SWING_LIMB : Float = 0.09F

///|
// where the four bones stand on the path: the neck where it leaves the bark,
// the neck's second bone, the head's bone, and the tongue at the snout
const SERP_B_NECK : Float = 0.72F

///|
const SERP_B_NECK_2 : Float = 0.84F

///|
const SERP_B_HEAD : Float = 0.9F

///|
const SERP_B_ROOT : Int32 = 0

///|
const SERP_B_NECK_A : Int32 = 1

///|
const SERP_B_NECK_B : Int32 = 2

///|
const SERP_B_HEAD_BONE : Int32 = 3

///|
const SERP_B_TONGUE : Int32 = 4

///|
priv struct SerpPlace {
  index : Int32
  // on the bole of the ash, or along the top of a limb of its crown
  bole : Bool
  limb : Int32
  // the height on the bole, or the share along the limb, where the tail lies
  from : Float
  // how far the body runs along the carrier before the forebody leaves it
  rise : Float
  // the bearing round the carrier the body's humps lie to either side of
  turn : Float
  // which way the first hump swings
  side : Float
}

///|
priv struct SerpPath {
  points : Array[Vec3F]
  // from the belly out through the back at each sample
  outward : Array[Vec3F]
  wide : Array[Float]
  tall : Array[Float]
}

///|
// the bole's axis at a height: its marks as the trunk is drawn
fn serp_bole_axis(height : Float) -> Vec3F {
  s_v(
    hrt_line(height, [
      (-0.5F, 0.25F),
      (3.0F, -0.12F),
      (7.0F, 0.15F),
      (11.0F, -0.18F),
      (14.5F, 0.08F),
    ]),
    height,
    hrt_line(height, [
      (-0.5F, -2.2F),
      (3.0F, -2.0F),
      (7.0F, -1.9F),
      (11.0F, -2.1F),
      (14.5F, -2.0F),
    ]),
  )
}

///|
// the surface a serpent lies on: where its spine passes at `along`, the way
// it runs there, its radius, and an upright off it (the radial at the
// serpent's bearing on the bole, the top of a limb)
fn serp_carrier(
  place : SerpPlace,
  limbs : Array[Array[Vec3F]],
  along : Float,
) -> (Vec3F, Vec3F, Float, Vec3F) {
  if place.bole {
    (
      serp_bole_axis(along),
      s_v(0.0F, 1.0F, 0.0F),
      ygg_trunk_radius(along),
      s_v(s_cos(place.turn), 0.0F, s_sin(place.turn)),
    )
  } else {
    let points = limbs[place.limb]
    let e = 0.004F
    let tangent = o_norm(
      o_sub(o_spline(points, along + e), o_spline(points, along - e)),
    )
    let lift = s_v(0.0F, 1.0F, 0.0F)
    (
      o_spline(points, along),
      tangent,
      ygg_limb_radius(along),
      o_norm(o_sub(lift, o_scale(tangent, o_dot(lift, tangent)))),
    )
  }
}

///|
// how wide and how tall the section is, as a share of the way from the tail
// to the snout: a taper to the tail's tip, fullest two fifths along, a neck,
// and a head wider than the neck that rounds to a blunt snout
fn serp_section(share : Float) -> (Float, Float) {
  let marks : Array[(Float, Float)] = [
    (0.0F, 0.004F),
    (0.03F, 0.022F),
    (0.08F, 0.042F),
    (0.2F, 0.066F),
    (0.4F, 0.078F),
    (0.58F, 0.074F),
    (0.7F, 0.064F),
    (0.78F, 0.054F),
    (0.86F, 0.05F),
    (0.9F, 0.058F),
    (0.925F, 0.076F),
    (0.95F, 0.084F),
    (0.975F, 0.08F),
    (0.992F, 0.058F),
    (1.0F, 0.026F),
  ]
  let heights : Array[(Float, Float)] = [
    (0.0F, 0.003F),
    (0.03F, 0.018F),
    (0.08F, 0.034F),
    (0.2F, 0.05F),
    (0.4F, 0.058F),
    (0.58F, 0.055F),
    (0.7F, 0.048F),
    (0.78F, 0.042F),
    (0.86F, 0.04F),
    (0.9F, 0.045F),
    (0.925F, 0.049F),
    (0.95F, 0.052F),
    (0.975F, 0.05F),
    (0.992F, 0.04F),
    (1.0F, 0.022F),
  ]
  (hrt_line(share, marks), hrt_line(share, heights))
}

///|
// which way the serpent's back faces at a point of its body, `across` being
// how far round the carrier it has swung from its bearing there
fn serp_facing(
  place : SerpPlace,
  limbs : Array[Array[Vec3F]],
  along : Float,
  across : Float,
) -> (Vec3F, Vec3F, Float, Vec3F) {
  let (centre, tangent, radius, top) = serp_carrier(place, limbs, along)
  let bearing = (if place.bole { 0.0F } else { place.turn }) + across / radius
  let side = o_cross(tangent, top)
  (
    centre,
    tangent,
    radius,
    o_norm(o_add(o_scale(top, s_cos(bearing)), o_scale(side, s_sin(bearing)))),
  )
}

///|
// the serpent's path where it lies: the body in two humps to either side of
// its bearing along its carrier, which end straight along the carrier, since
// a hump ends where its swing has run out; then the forebody rising along the
// carrier and away from the bark, its back turning from away from the bark to
// upward as it rises
fn serp_path(place : SerpPlace, limbs : Array[Array[Vec3F]]) -> SerpPath {
  let points : Array[Vec3F] = []
  let outward : Array[Vec3F] = []
  let wide : Array[Float] = []
  let tall : Array[Float] = []
  let swing = if place.bole { SERP_SWING_BOLE } else { SERP_SWING_LIMB }
  let last = Float::from_int(SERP_RINGS)
  let lift = s_v(0.0F, 1.0F, 0.0F)
  // where the body leaves the carrier
  let (end_at, end_along, end_radius, end_facing) = serp_facing(
    place,
    limbs,
    place.from + place.rise,
    -swing * place.side,
  )
  let (_, end_height) = serp_section(SERP_LIFT)
  let end_point = o_add(
    end_at,
    o_scale(end_facing, end_radius + end_height + SERP_OFF_BARK),
  )
  for index in 0..<=SERP_RINGS {
    let share = Float::from_int(index) / last
    let (width, height) = serp_section(share)
    let (here, back) = if share <= SERP_LIFT {
      let (centre, _, radius, facing) = serp_facing(
        place,
        limbs,
        place.from + place.rise * (share / SERP_LIFT),
        swing * s_cos(3.0F * 3.1415927F * share / SERP_LIFT) * place.side,
      )
      (o_add(centre, o_scale(facing, radius + height + SERP_OFF_BARK)), facing)
    } else {
      let over = (share - SERP_LIFT) / (1.0F - SERP_LIFT)
      let turn = if place.bole { 1.0F } else { 0.0F }
      (
        o_add(
          end_point,
          o_add(
            o_scale(end_along, 1.15F * over),
            o_scale(end_facing, 0.62F * over * over),
          ),
        ),
        o_norm(
          o_lerp(end_facing, lift, 0.65F * s_sstep(0.0F, 1.0F, over) * turn),
        ),
      )
    }
    points.push(here)
    outward.push(back)
    wide.push(width)
    tall.push(height)
  }
  SerpPath::{ points, outward, wide, tall, }
}

///|
// the frames along the path: the tangent at each sample, the way the back
// faces made square to it, and the axis across the belly
fn serp_frames(path : SerpPath) -> (Array[Vec3F], Array[Vec3F], Array[Vec3F]) {
  let tangents : Array[Vec3F] = []
  let backs : Array[Vec3F] = []
  let sides : Array[Vec3F] = []
  let last = path.points.length() - 1
  for index in 0..<=last {
    let before = path.points[if index == 0 { 0 } else { index - 1 }]
    let after = path.points[if index == last { last } else { index + 1 }]
    let tangent = vector_normalize(vector_sub(after, before))
    let facing = path.outward[index]
    let back = vector_normalize(
      vector_sub(facing, vector_scale(tangent, s_dot(facing, tangent))),
    )
    tangents.push(tangent)
    backs.push(back)
    sides.push(vector_cross(tangent, back))
  }
  (tangents, backs, sides)
}

///|
// how far along the path a point lies, as a share of the way from the tail
fn serp_along(path : SerpPath, point : Vec3F) -> Float {
  let mut best = 0.0F
  let mut least = 1.0e9F
  for index in 0..<path.points.length() {
    let gap = vector_sub(point, path.points[index])
    let reach = s_dot(gap, gap)
    if reach < least {
      least = reach
      best = Float::from_int(index) / Float::from_int(SERP_RINGS)
    }
  }
  best
}

///|
// one ring of the body: the belly at its start, so `a` reads round from the
// belly through one side and the back to the other side
fn serp_ring(
  at : Vec3F,
  back : Vec3F,
  side : Vec3F,
  width : Float,
  height : Float,
  shrink : Float,
) -> Array[Vec3F] {
  s_ring(
    at,
    vector_scale(back, -1.0F),
    side,
    height * shrink,
    width * shrink,
    SERP_SIDES,
    2,
  )
}

///|
// the body's coat under a loft that starts `from` samples along the path: `a`
// rounds the ring from the belly and `b` runs from the tail to the snout, so
// the ring past the snout's tip reads the snout
fn serp_body_uv(
  plan : SkinPlan,
  from : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  fn(i : Int32, j : Int32) {
    let along = from + i
    skin_uv(
      plan,
      SERP_SK_BODY,
      Float::from_int(j) / Float::from_int(SERP_SIDES),
      if along >= SERP_RINGS {
        1.0F
      } else {
        Float::from_int(along) / Float::from_int(SERP_RINGS)
      },
    )
  }
}

///|
// the body written as three lofts that share their rings where they meet, each
// into a sink of its own so each can be bound to its own pair of bones
fn serp_animal_body(
  sinks : Array[MeshSink],
  plan : SkinPlan,
  path : SerpPath,
) -> Unit {
  let (tangents, backs, sides) = serp_frames(path)
  let rings : Array[Array[Vec3F]] = []
  for index in 0..<=SERP_RINGS {
    rings.push(
      serp_ring(
        path.points[index],
        backs[index],
        sides[index],
        path.wide[index],
        path.tall[index],
        1.0F,
      ),
    )
  }
  // the snout closes on a last ring a little past its tip
  let tip = SERP_RINGS
  rings.push(
    serp_ring(
      vector_add(path.points[tip], vector_scale(tangents[tip], 0.02F)),
      backs[tip],
      sides[tip],
      path.wide[tip],
      path.tall[tip],
      0.12F,
    ),
  )
  let first = (SERP_LIFT + 0.06F) * Float::from_int(SERP_RINGS)
  let second = (SERP_LIFT + 0.16F) * Float::from_int(SERP_RINGS)
  let bounds = [0, first.to_int(), second.to_int(), SERP_RINGS + 1]
  for part in 0..<3 {
    let from = bounds[part]
    let to = bounds[part + 1]
    let run : Array[Array[Vec3F]] = []
    let centres : Array[Vec3F] = []
    for index in from..<=to {
      run.push(rings[index])
      centres.push(
        path.points[if index > SERP_RINGS { SERP_RINGS } else { index }],
      )
    }
    let uv = serp_body_uv(plan, from)
    skin_loft(sinks[part], run, centres, uv)
  }
}

///|
// the eyes, on the sides of the head and a little forward and up
fn serp_animal_eyes(sink : MeshSink, plan : SkinPlan, path : SerpPath) -> Unit {
  let (tangents, backs, sides) = serp_frames(path)
  let at = (0.945F * Float::from_int(SERP_RINGS)).to_int()
  for side in [1.0F, -1.0F] {
    let centre = vector_add(
      vector_add(
        path.points[at],
        vector_scale(sides[at], 0.72F * path.wide[at] * side),
      ),
      vector_scale(backs[at], 0.3F * path.tall[at]),
    )
    let axis = vector_normalize(
      vector_add(
        vector_add(
          vector_scale(sides[at], 0.85F * side),
          vector_scale(tangents[at], 0.35F),
        ),
        vector_scale(backs[at], 0.3F),
      ),
    )
    let eye = s_eye_frame(centre, axis, backs[at])
    s_eye_cap(sink, eye, 0.016, 1.9F, 7, 14, fn(alpha : Float, beta : Float) {
      skin_uv(
        plan,
        SERP_SK_EYE,
        0.5F + 0.5F * s_sin(alpha) * s_cos(beta),
        0.5F + 0.5F * s_sin(alpha) * s_sin(beta),
      )
    })
  }
}

///|
// the tongue: two prongs from the snout, a bone of their own, which a scale
// track flicks out of the mouth and back
fn serp_animal_tongue(
  sink : MeshSink,
  plan : SkinPlan,
  path : SerpPath,
) -> Unit {
  let (tangents, _, sides) = serp_frames(path)
  let tip = SERP_RINGS
  let snout = path.points[tip]
  for side in [1.0F, -1.0F] {
    skin_limb(
      sink,
      plan,
      [
        (vector_sub(snout, vector_scale(tangents[tip], 0.01F)), 0.0055F),
        (
          vector_add(
            vector_add(snout, vector_scale(tangents[tip], 0.12F)),
            vector_scale(sides[tip], 0.012F * side),
          ),
          0.0045F,
        ),
        (
          vector_add(
            vector_add(snout, vector_scale(tangents[tip], 0.2F)),
            vector_scale(sides[tip], 0.034F * side),
          ),
          0.0015F,
        ),
      ],
      5,
      7,
      SERP_SK_TONGUE,
    )
  }
}

///|
// one serpent off the pipeline, unplaced: every part is written into a sink
// of its own and bound there, in the world's coordinates, where it lies
fn serp_animal_skin(
  plan : SkinPlan,
  place : SerpPlace,
  limbs : Array[Array[Vec3F]],
) -> (FolkMesh, SerpPath) {
  let path = serp_path(place, limbs)
  let body = s_sink_new(40000, true)
  let neck = s_sink_new(12000, true)
  let head = s_sink_new(16000, true)
  serp_animal_body([body, neck, head], plan, path)
  serp_animal_eyes(head, plan, path)
  let tongue = s_sink_new(3000, true)
  serp_animal_tongue(tongue, plan, path)
  let skin = skin_bound(body, SERP_B_ROOT, SERP_B_NECK_A, fn(point : Vec3F) {
    s_sstep(0.62F, 0.74F, serp_along(path, point))
  })
  folk_merge(
    skin,
    skin_bound(neck, SERP_B_NECK_A, SERP_B_NECK_B, fn(point : Vec3F) {
      s_sstep(0.78F, 0.88F, serp_along(path, point))
    }),
  )
  folk_merge(
    skin,
    skin_bound(head, SERP_B_NECK_B, SERP_B_HEAD_BONE, fn(point : Vec3F) {
      s_sstep(0.88F, 0.92F, serp_along(path, point))
    }),
  )
  folk_merge(
    skin,
    skin_bound(tongue, SERP_B_TONGUE, SERP_B_TONGUE, fn(_point : Vec3F) { 0.0F }),
  )
  (skin, path)
}

///|
// one serpent on its bones, where it lies: `parent`, when it has one, is the
// bone the wind turns its limb on, which stands at the limb's foot, and the
// serpent is placed against it; its bones stand where the path passes. (The
// first version set the serpent at its tail's place as well, and every serpent
// stood a tail's reach from where it was written.) Returns the serpent, its
// bones and its path
fn serp_animal_bound(
  state : AppState,
  plan : SkinPlan,
  place : SerpPlace,
  limbs : Array[Array[Vec3F]],
  parent~ : Int32 = 0,
) -> (Int32, Array[JsValue], SerpPath) {
  let (skin, path) = serp_animal_skin(plan, place, limbs)
  let mesh = folk_mesh_id(state, "ygg-serpent-\{place.index}", skin)
  // the serpent is written where it lies, so it stands at the world's origin,
  // or against the foot of its limb when it hangs on that limb's wind bone
  let at = if parent > 0 {
    o_scale(limbs[place.limb][0], -1.0F)
  } else {
    Vec3F::zero()
  }
  let serpent = s_spawn_mesh(
    state,
    mesh,
    at,
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="serpent",
  )
  if parent > 0 {
    engine_do(state, "parent", [to_js(serpent), to_js(parent)])
  }
  s_mat(state, serpent, 0.0F, 0.6F, clearcoat=0.22F, scatter=0.1F)
  skin_bind(state, plan, "ygg-serpent-skin", serpent)
  // the bones are a chain: each turns about its own place and carries the
  // next with it, so the head follows the neck and the tongue the head. (The
  // first version hung them all off the serpent itself: the head turned away
  // from its neck, and the tongue stayed where the snout had been.)
  let neck = (SERP_B_NECK * Float::from_int(SERP_RINGS)).to_int()
  let second = (SERP_B_NECK_2 * Float::from_int(SERP_RINGS)).to_int()
  let skull = (SERP_B_HEAD * Float::from_int(SERP_RINGS)).to_int()
  let bones : Array[JsValue] = [to_js(serpent)]
  let neck_a = ygg_bone(state, serpent, path.points[neck], "serpent-bone")
  bones.push(to_js(neck_a))
  let neck_b = ygg_bone(
    state,
    neck_a,
    vector_sub(path.points[second], path.points[neck]),
    "serpent-bone",
  )
  bones.push(to_js(neck_b))
  let head = ygg_bone(
    state,
    neck_b,
    vector_sub(path.points[skull], path.points[second]),
    "serpent-bone",
  )
  bones.push(to_js(head))
  let tongue = ygg_bone(
    state,
    head,
    vector_sub(path.points[SERP_RINGS], path.points[skull]),
    "serpent-bone",
  )
  bones.push(to_js(tongue))
  folk_skin(state, mesh, bones, skin)
  (serpent, bones, path)
}
