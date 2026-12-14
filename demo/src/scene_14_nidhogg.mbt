///|
// Níðhöggr, the dragon that gnaws the root of the ash over Hvergelmir: a
// lindworm after the Norse stones — a long body in black scales, two forelegs,
// no wings — with a crocodile's skull, horns that sweep back, and spines from
// its back up its neck. Its hide and its horn are two meshes on the same bones

const YGG_HORN_COLOUR : Int32 = 0xB3A78C

///|
// the dragon's hide: scales over most of the map and, across a band, the plates
// of a belly. A scale is a teardrop that points down the map, its free end
// lifted over the row behind it
fn ygg_scale_relief(u : Float, v : Float) -> Float {
  // the map's scales run once round the hide where `o_once` leaves the band
  // off (its band landed on the belly): a scale is a sixty-fourth of the map
  let across = u * 64.0F
  let along = v * 24.0F
  let row = along.floor()
  let shift = if row % 2.0F == 1.0F { 0.5F } else { 0.0F }
  let dome = fn(r : Float, other : Bool) -> Float {
    let b = along - r - 0.5F
    if b < -0.56F {
      return 0.0F
    }
    let stagger = if other { 1.0F - shift } else { shift }
    let raw = across + stagger
    let a = raw - raw.floor() - 0.5F
    let wide = 0.25F + 0.42F * (b + 0.5F)
    let d = a / wide * (a / wide) + (b + 0.1F) * (b + 0.1F) * 3.6F
    let rise = 1.0F - d
    if rise > 0.0F {
      rise * (0.82F + 0.36F * (b + 0.5F))
    } else {
      0.0F
    }
  }
  let mut height = city_max(
    dome(row, false),
    city_max(dome(row - 1.0F, true), dome(row + 1.0F, true)),
  )
  height = height + (o_fbm(u, v, 24.0F, 7.0F, 2) - 0.5F) * 0.06F
  // the band is where each turn of the map is (it runs twice round the hide),
  // so `o_once` can land it on the belly the one time
  let turn = skin_frac(u)
  let band = s_smooth((turn - 0.38F) / 0.02F) *
    (1.0F - s_smooth((turn - 0.6F) / 0.02F))
  let rest = along - row
  // a plate rises steeply behind the one before it and runs on flat: a step,
  // not a wave, so the belly reads as armour and not as a smooth pipe
  let plate = 0.36F + 0.44F * s_sstep(0.0F, 0.24F, rest)
  height * (1.0F - band) + plate * band
}

///|
// black scales with a blue sheen that differs from one to the next, and grey
// plates on the belly
fn ygg_scale_detail(u : Float, v : Float) -> Float {
  (o_fbm(u, v, 128.0F, 29.0F, 2) - 0.5F) * 0.08F
}

///|
fn ygg_scale_shade(
  u : Float,
  v : Float,
  h : Float,
  _sky : Float,
  _bend : Float,
  _across : Float,
  _upward : Float,
) -> (Int32, Int32, Int32, Int32) {
  let grain = o_fbm(u, v, 48.0F, 13.0F, 2) - 0.5F
  if skin_frac(u) > 0.395F && skin_frac(u) < 0.605F {
    // and the step down from each plate to the next is a dark line
    let along = v * 24.0F
    let seam = s_sstep(0.0F, 0.1F, along - along.floor())
    let tone = (0.135F + h * 0.1F + grain * 0.03F) * (0.45F + 0.55F * seam)
    (o_byte(tone + 0.008F), o_byte(tone), o_byte(tone + 0.024F), 255)
  } else {
    let tint = o_hash(
      (v * 24.0F).floor().to_int(),
      (u * 64.0F).floor().to_int(),
      5,
    )
    (
      o_byte(0.075F + h * 0.05F + grain * 0.02F + tint * 0.01F),
      o_byte(0.074F + h * 0.048F + grain * 0.02F + tint * 0.005F),
      o_byte(0.1F + h * 0.06F + grain * 0.02F + tint * 0.025F),
      255,
    )
  }
}

///|
// a scale is polished where it stands proud and dull at its edge; the plates
// of the belly are duller still
fn ygg_scale_dry(
  u : Float,
  _v : Float,
  h : Float,
  sky : Float,
  _bend : Float,
  _across : Float,
  _upward : Float,
) -> Float {
  if skin_frac(u) > 0.395F && skin_frac(u) < 0.605F {
    0.46F
  } else {
    0.3F +
    (1.0F - city_max(city_min(h, 1.0F), 0.0F)) * 0.3F +
    (1.0F - city_max(city_min(sky, 1.0F), 0.0F)) * 0.2F
  }
}

///|
// the radius of a loft at `share` of the way along, from one given at each of
// its points
fn ygg_along(values : Array[Float], share : Float) -> Float {
  let scaled = city_max(city_min(share, 1.0F), 0.0F) *
    Float::from_int(values.length() - 1)
  let whole = scaled.floor().to_int()
  let index = if whole > values.length() - 2 {
    values.length() - 2
  } else {
    whole
  }
  values[index] +
  (values[index + 1] - values[index]) * (scaled - Float::from_int(index))
}

///|
// a spike, a horn or a tooth: a loft from `points` that thins from `foot` to a
// point, on the bones `first` then `second`
fn ygg_spike(
  mesh : FolkMesh,
  points : Array[Vec3F],
  count : Int32,
  foot : Float,
  sides : Int32,
  colour : Int32,
  first : Int32,
  second : Int32,
  share : Float,
  flat~ : Float = 1.0F,
) -> Unit {
  let joints = o_path(points, count)
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  let firsts : Array[Int32] = []
  let seconds : Array[Int32] = []
  let shares : Array[Float] = []
  for index in 0..<count {
    let t = Float::from_int(index) / Float::from_int(count - 1)
    let reach = foot * o_pow(1.0F - t, 1.2F) + 0.003F
    wides.push(reach)
    highs.push(reach * flat)
    firsts.push(first)
    seconds.push(second)
    shares.push(share)
  }
  let stations = o_stations(joints, wides, highs, firsts, seconds, shares)
  o_skin(mesh, stations, sides, 1.0F, tint=fn(_at : Int32) -> Int32 { colour })
}

///|

///|
// the way the dragon's head points: up out of the well it stands in, a little
// toward the trunk, so that its snout meets the root's underside where the
// root arcs over the water, and its throat, its open jaw and the steam it
// rises through are what a camera at its flank sees. (It leaned over the root
// and bit down into it before 2026-12-15: the telling has it gnawing from
// below, Gylfaginning 15 and Grímnismál 35)
fn ygg_dragon_ahead() -> Vec3F {
  o_norm(s_v(-0.28F, 0.92F, 0.28F))
}

///|
// The joints of the dragon's spine from the tip of its tail to the foot of its
// skull, and what each of them follows: the body lies on the ground it runs
// over, and the neck rises from it to the root at `gnaw`
fn ygg_dragon_spine(
  gnaw : Vec3F,
) -> (Array[Vec3F], Array[Float], Array[Int32], Array[Int32], Array[Float]) {
  let forward = ygg_dragon_ahead()
  let neck = o_sub(o_add(gnaw, s_v(0.0F, 0.06F, 0.0F)), o_scale(forward, 1.86F))
  let marks = [
    (2.6F, -9.6F, 0.03F),
    (4.6F, -6.8F, 0.2F),
    (7.8F, -5.4F, 0.36F),
    (10.0F, -2.4F, 0.5F),
    (10.1F, 1.2F, 0.6F),
    (7.9F, 4.0F, 0.66F),
  ]
  let control : Array[Vec3F] = []
  let reaches : Array[Float] = []
  for mark in marks {
    let (x, z, reach) = mark
    control.push(s_v(x, ygg_height(x, z) + reach * 0.82F, z))
    reaches.push(reach)
  }
  // the neck rises to the head along the line the head looks along: the body
  // lies in the bowl of the well, and the last of it stands in its water
  let foot = o_sub(neck, o_scale(forward, 1.7F))
  let standing = s_v(foot.x, ygg_height(foot.x, foot.z) + 0.66F * 0.82F, foot.z)
  control.push(standing)
  reaches.push(0.66F)
  control.push(o_sub(neck, o_scale(forward, 1.1F)))
  reaches.push(0.56F)
  control.push(o_sub(neck, o_scale(forward, 0.45F)))
  reaches.push(0.46F)
  control.push(neck)
  reaches.push(0.42F)
  let count = 193
  let joints = o_path(control, count)
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  let firsts : Array[Int32] = []
  let seconds : Array[Int32] = []
  let shares : Array[Float] = []
  // a bone at every fourth joint; the last five lean more and more on the skull's
  for joint in 0..<count {
    let reach = ygg_along(
      reaches,
      Float::from_int(joint) / Float::from_int(count - 1),
    )
    wides.push(reach)
    highs.push(reach * 0.94F)
    if joint >= 184 {
      firsts.push(25)
      seconds.push(26)
      shares.push(Float::from_int(joint - 182) / 10.0F)
    } else {
      let whole = if joint / 8 > 24 { 24 } else { joint / 8 }
      firsts.push(1 + whole)
      let next = if whole + 1 > 24 { 24 } else { whole + 1 }
      seconds.push(1 + next)
      shares.push(folk_smoothstep((Float::from_int(joint % 8) - 2.0F) / 4.0F))
    }
  }
  (joints, wides, firsts, seconds, shares)
}

///|
// Níðhöggr's gnawing. A bout is five bites and a tear; the loop holds six
// bouts, and the bite creeps along the root over them and comes back
const YGG_GNAW_BOUT : Float = 240.0F

///|
// how far each bout moves the bite along the root, as a turn of the skull
const YGG_GNAW_CREEP : Float = 0.022F

///|
let ygg_gnaw_aims : Array[Float] = [0.0F, 1.0F, 2.0F, 3.0F, 1.0F, 0.0F]

///|
// how the head's nod and turn are shared out: the skull takes `YGG_SKULL_SHARE`
// of each and the bones of the neck the rest, from the one at the seam down,
// each a few ticks later than the one above it, as a rope is dragged by its
// end. Every bone of the spine turns all that stands beyond it on the chain,
// whose root is the tip of the tail, so what adds up to a whole turn of the
// head is the sum down the neck and the skull
const YGG_SKULL_SHARE : Float = 0.45F

///|
let ygg_neck_share : Array[Float] = [
  0.2F, 0.14F, 0.1F, 0.06F, 0.03F, 0.012F, 0.005F, 0.003F,
]

///|
let ygg_neck_delay : Array[Int32] = [0, 3, 7, 12, 18, 25, 32, 40]

///|
// a vector turned about the upright, as a bone is by the y of its track
fn ygg_turn_up(turn : Float, v : Vec3F) -> Vec3F {
  s_v(
    v.x * s_cos(turn) + v.z * s_sin(turn),
    v.y,
    0.0F - v.x * s_sin(turn) + v.z * s_cos(turn),
  )
}

///|
// the tail's flick, its first three bones: the fourth turns back through their
// sum and is moved by `ygg_tail_held`, so that the tail wags and nothing beyond
// it stirs. The chain is read from the tip: each bone turns all beyond it
// about its own joint, so the fourth's joint lands where the three turns carry
// it; the place that brings it back to where it stood is read through the
// third bone's turn, the second's and the first's, because its place is given
// in the frame of the third. (The first version moved it by the first-order
// sum of the three turns in the world's own axes, which is the frame of none
// of its fathers, and the body rode the flick a quarter of a unit.)
fn ygg_tail_held(joints : Array[Vec3F], flicks : Array[Float]) -> Vec3F {
  let back = fn(turn : Float, v : Vec3F) -> Vec3F {
    ygg_turn_up(0.0F - turn, v)
  }
  let step1 = o_sub(joints[8], joints[0])
  let step2 = o_sub(joints[16], joints[8])
  let step3 = o_sub(joints[24], joints[16])
  let a = o_sub(back(flicks[0], o_sub(joints[24], joints[0])), step1)
  let b = o_sub(back(flicks[1], a), step2)
  o_sub(back(flicks[2], b), step3)
}

///|
// where a tick falls in the gnawing: the bout of the loop and how far into it
fn ygg_gnaw_phase(tick : Float) -> (Float, Float) {
  let whole = Float::from_int(YGG_LOOP)
  let turned = tick - (tick / whole).floor() * whole
  let bout = (turned / YGG_GNAW_BOUT).floor()
  (bout % (whole / YGG_GNAW_BOUT), turned - bout * YGG_GNAW_BOUT)
}

///|
// The gnawing at a tick: the gape of the jaw, the nod of the skull (positive,
// the snout off the root: down while the head stood over the root, and back
// now that it stands under it) and its turn (toward the head's own side, along
// the root). A reptile opens its mouth slowly and shuts it fast, so a bite is
// a slow gape, a hold and a snap; the work is done as the teeth meet, the
// skull pressed into the bark and sheared across it, to one side and the other
// by turns. The bout ends in a tear: the mouth wide, the head pulled off the
// root and wrenched toward its own side with what it holds; then the head
// settles a little further along the root
fn ygg_gnaw(tick : Float) -> (Float, Float, Float) {
  let (order, within) = ygg_gnaw_phase(tick)
  let here = ygg_gnaw_aims[order.to_int()]
  let next = ygg_gnaw_aims[((order + 1.0F) % 6.0F).to_int()]
  let aim = YGG_GNAW_CREEP *
    (here + (next - here) * s_sstep(208.0F, 238.0F, within))
  if within < 150.0F {
    let bite = (within / 30.0F).floor()
    let share = (within - bite * 30.0F) / 30.0F
    let gape = s_sstep(0.0F, 0.4F, share) * (1.0F - s_sstep(0.5F, 0.63F, share))
    let side = if bite % 2.0F == 0.0F { 1.0F } else { -1.0F }
    (
      0.16F * gape,
      0.0F - (0.01F + 0.024F * s_bump(share, 0.735F, 0.22F)),
      aim + 0.03F * side * s_bump(share, 0.775F, 0.225F),
    )
  } else {
    let wrenched = s_sstep(166.0F, 191.0F, within) *
      (1.0F - s_sstep(205.0F, 234.0F, within))
    let wide = if within < 195.0F {
      s_sstep(150.0F, 168.0F, within) * (1.0F - s_sstep(181.0F, 195.0F, within))
    } else {
      0.0F
    }
    let slack = if within >= 195.0F {
      s_bump(within, 210.5F, 13.5F)
    } else {
      0.0F
    }
    (
      0.34F * wide + 0.05F * slack,
      -0.01F + 0.1F * wrenched,
      aim + 0.26F * wrenched,
    )
  }
}

///|
fn ygg_dragon(state : AppState, root : Array[Vec3F], gnaw : Vec3F) -> Unit {
  ignore(root)
  let forward = ygg_dragon_ahead()
  let neck = o_sub(o_add(gnaw, s_v(0.0F, 0.06F, 0.0F)), o_scale(forward, 1.86F))
  let world_up = s_v(0.0F, 1.0F, 0.0F)
  let count = 193
  let (joints, wides, firsts, seconds, shares) = ygg_dragon_spine(gnaw)
  let highs = wides.map(fn(reach : Float) -> Float { reach * 0.94F })
  let stations = o_stations(
    joints,
    wides,
    highs,
    firsts,
    seconds,
    shares,
    level=true,
  )
  let hide = folk_mesh_new()
  o_relief_skin(
    hide,
    stations,
    56,
    1.5F,
    tint=fn(_at : Int32) -> Int32 { 0xFFFFFF },
    around=2.0F,
    relief=ygg_scale_relief,
    depth=0.016F,
    // the map runs twice round the dragon: its band of belly plates is landed
    // once, on the belly, and no second time along its back
    belly=-1.5707963F,
    band=NID_HIDE_BAND,
    lie=NID_HIDE_LIE,
  )
  let horn = folk_mesh_new()
  // spines from a third of the way along the body up to the skull
  let mut joint = 60
  while joint < 184 {
    let station = stations[joint]
    let rise = 0.05F +
      0.24F * s_smooth((Float::from_int(joint) * 0.5F - 56.0F) / 34.0F)
    let base = o_add(station.at, o_scale(station.up, station.high - 0.04F))
    ygg_spike(
      horn,
      [
        base,
        o_add(
          o_add(base, o_scale(station.up, rise * 0.6F)),
          o_scale(station.along, 0.0F - rise * 0.12F),
        ),
        o_add(
          o_add(base, o_scale(station.up, rise)),
          o_scale(station.along, 0.0F - rise * 0.5F),
        ),
      ],
      5,
      0.034F + rise * 0.14F,
      7,
      YGG_HORN_COLOUR,
      station.first,
      station.second,
      station.share,
    )
    joint += 6
  }
  // the head's own frame, across and up: the head itself is set on further
  // down, on the sculpting pipeline, once its bones are there
  let aside = o_norm(o_cross(world_up, forward))
  // the forelegs: shoulder, elbow and wrist, a hand of three fingers with claws
  let chest = joints[120]
  let facing = o_norm(o_sub(joints[122], joints[118]))
  let left = o_norm(o_cross(world_up, facing))
  let legs : Array[(Int32, Vec3F, Vec3F, Vec3F)] = []
  for side in [-1.0F, 1.0F] {
    let shoulder = o_add(
      o_add(chest, o_scale(left, side * 0.36F)),
      s_v(0.0F, 0.05F, 0.0F),
    )
    let elbow = o_add(
      o_add(chest, o_scale(left, side * 0.74F)),
      o_add(o_scale(facing, -0.18F), s_v(0.0F, -0.3F, 0.0F)),
    )
    let wrist = o_add(
      o_add(chest, o_scale(left, side * 0.52F)),
      o_scale(facing, 0.26F),
    )
    let wrist = s_v(wrist.x, ygg_height(wrist.x, wrist.z) + 0.11F, wrist.z)
    let slots = if side < 0.0F { (28, 29, 30) } else { (31, 32, 33) }
    let (upper, lower, hand) = slots
    legs.push((upper, shoulder, elbow, wrist))
    ygg_leg_loft(hide, [shoulder, elbow, wrist], 13, 12, upper, lower, hand)
    for finger in 0..<3 {
      let turn = (Float::from_int(finger) - 1.0F) * 0.38F
      let way = o_add(
        o_scale(facing, s_cos(turn)),
        o_scale(left, side * s_sin(turn)),
      )
      let tip = o_add(wrist, o_scale(way, 0.5F))
      let tip = s_v(tip.x, ygg_height(tip.x, tip.z) + 0.03F, tip.z)
      ignore(
        o_limb(
          hide,
          [wrist, o_lerp(wrist, tip, 0.5F), tip],
          5,
          fn(t : Float) -> Float { 0.05F * (1.0F - t) + 0.028F },
          8,
          0.6F,
          slot=hand,
          tint=fn(_share : Float) -> Int32 { 0xFFFFFF },
        ),
      )
      ygg_spike(
        horn,
        [tip, o_add(o_add(tip, o_scale(way, 0.13F)), s_v(0.0F, -0.02F, 0.0F))],
        4,
        0.024F,
        6,
        YGG_HORN_COLOUR,
        hand,
        0,
        0.0F,
      )
    }
  }
  let hide_mesh = folk_mesh_id(state, "ygg-nidhogg", hide)
  ygg_cavity(state, hide_mesh, hide, 0.5F)
  let horn_mesh = folk_mesh_id(state, "ygg-nidhogg-horn", horn)
  let body = s_spawn_mesh(
    state,
    hide_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="nidhogg",
  )
  let scales = ygg_maps(
    state, "ygg-scale", ygg_scale_relief, ygg_scale_detail, 0.012F, ygg_scale_shade,
    ygg_scale_dry,
  )
  ygg_wear(state, body, scales, 0.1F, clearcoat=0.25F)
  let crown = s_spawn_mesh(
    state,
    horn_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    YGG_HORN_COLOUR,
    label="nidhogg-horn",
  )
  s_mat(state, crown, 0.05F, 0.45F, clearcoat=0.2F)
  // the bones: the spine, the skull, the jaw, and the three of each foreleg
  let bones : Array[JsValue] = [to_js(body)]
  let hinge = nid_hinge(nid_head(stations[count - 1], forward))
  for slot in 1..<=33 {
    let (bone_at, above) = ygg_dragon_bone_place(
      slot, joints, neck, hinge, legs,
    )
    let parent_id = if above == 0 { body } else { from_js(bones[above]) }
    let parent_at = ygg_dragon_bone_at(above, joints, neck, hinge, legs)
    let bone = ygg_bone(
      state,
      parent_id,
      o_sub(bone_at, parent_at),
      "dragon-bone",
    )
    bones.push(to_js(bone))
  }
  folk_skin(state, hide_mesh, bones, hide)
  folk_skin(state, horn_mesh, bones, horn)
  // the head: the skull, the jaw, the teeth, the horns and the eyes on the
  // sculpting pipeline, on the bone of the skull and the bone of the jaw
  nid_head_set(state, stations[count - 1], forward, bones)
  // The tracks. The body lies still on the ground it was laid over: a bone
  // of the spine turns all that stands beyond it on the chain, whose root is
  // the tip of the tail, so nothing turns below the neck but the tail's flick,
  // and that is closed again by the fourth bone, turned back through the sum
  // of the flick and moved by what the flick carried it, so the body does not
  // move. The head does the work (the gnawing above): the neck takes its share
  // of the skull's nod and turn, bending about the line across its own way
  // and the head's side, so a steep part of it bends and does not twist; a
  // swallow runs down the throat after every tear
  let turns : Array[Array[JsValue]] = []
  for _slot in 0..<27 {
    turns.push([])
  }
  let held : Array[JsValue] = []
  let mut tick = 0
  while tick <= YGG_LOOP {
    let t = Float::from_int(tick)
    let (order, within) = ygg_gnaw_phase(t)
    let light = if order % 2.0F == 0.0F { 1.0F } else { 0.45F }
    let mut sum = 0.0F
    let flicks : Array[Float] = []
    for bone in 0..<25 {
      let joint = bone * 8
      let after = if joint + 1 < count { joint + 1 } else { count - 1 }
      let way = o_norm(
        o_sub(joints[after], joints[if joint > 0 { joint - 1 } else { 0 }]),
      )
      let (aside_here, _) = o_level(way)
      let mut yaw = 0.0F
      let mut nod = 0.0F
      let mut turn = Vec3F::zero()
      if bone < 3 {
        // the tail flicks toward its tip at every other tear: the wave sets out
        // from its root and reaches the tip a fifth of a second on, and the tip
        // travels furthest
        let flick = (1.0F - Float::from_int(bone) / 3.0F) *
          0.3F *
          light *
          s_bump(within, 194.0F - Float::from_int(bone) * 6.0F, 20.0F)
        yaw = flick
        sum += flick
        flicks.push(flick)
      } else if bone == 3 {
        yaw = 0.0F - sum
        let kept = ygg_tail_held(joints, flicks)
        held.push(s_key4(t, kept.x, kept.y, kept.z))
      } else if bone >= 17 {
        let reach = 24 - bone
        let share = ygg_neck_share[reach]
        let (_, late_nod, late_turn) = ygg_gnaw(
          t - Float::from_int(ygg_neck_delay[reach]),
        )
        nod += share * late_nod +
          0.035F * s_bump(within, 204.0F + Float::from_int(reach) * 6.0F, 8.0F)
        turn = o_scale(o_norm(o_cross(way, aside_here)), share * late_turn)
      }
      turns[bone].push(
        s_key4(
          t,
          nod * aside_here.x + turn.x,
          yaw + turn.y,
          nod * aside_here.z + turn.z,
        ),
      )
    }
    let (gape, nod, turn) = ygg_gnaw(t)
    // the skull nods about its own side and turns about its crown, which is
    // the upright for a head that looks along the horizon
    let crown = o_norm(o_cross(forward, aside))
    let turned = o_add(
      o_scale(aside, YGG_SKULL_SHARE * nod),
      o_scale(crown, YGG_SKULL_SHARE * turn),
    )
    turns[25].push(s_key4(t, turned.x, turned.y, turned.z))
    turns[26].push(s_key4(t, gape * aside.x, 0.0F, gape * aside.z))
    tick += 2
  }
  s_track_keys(
    state,
    127,
    from_js(bones[4]),
    "position",
    "loop",
    "linear",
    YGG_LOOP,
    held,
    relative=true,
  )
  for slot in 1..<=25 {
    s_track_keys(
      state,
      99 + slot,
      from_js(bones[slot]),
      "rotation",
      "loop",
      "linear",
      YGG_LOOP,
      turns[slot - 1],
    )
  }
  s_track_keys(
    state,
    125,
    from_js(bones[26]),
    "rotation",
    "loop",
    "linear",
    YGG_LOOP,
    turns[25],
  )
  s_track_keys(
    state,
    126,
    from_js(bones[27]),
    "rotation",
    "loop",
    "linear",
    YGG_LOOP,
    turns[26],
  )
  // the chips let go at every tear: a burst of bark from under the teeth,
  // out and down into the well
  let chips = s_spawn(
    state,
    "cube",
    o_sub(gnaw, s_v(0.0F, 0.1F, 0.0F)),
    s_v(0.022F, 0.009F, 0.015F),
    s_v(0.3F, 0.7F, 0.9F),
    0x3E3020,
    label="nidhogg-chips",
  )
  s_mat(state, chips, 0.0F, 0.9F)
  let bite = js_object_new()
  js_set(bite, "target", to_js(chips))
  js_set(bite, "count", to_js(12))
  js_set(bite, "speed", to_js(1.5F))
  js_set(bite, "spread", to_js(0.7F))
  js_set(bite, "tilt", to_js(0.35F))
  js_set(bite, "gravity", to_js(5.0F))
  js_set(bite, "life", to_js(72))
  js_set(bite, "period", to_js(240))
  js_set(bite, "seed", to_js(5))
  js_set(bite, "floor", to_js(ygg_height(gnaw.x, gnaw.z) - 0.02F))
  js_set(bite, "burst", to_js(5))
  js_set(bite, "phase", to_js(191))
  engine_do(state, "emitter", [to_js(bite)])
}

///|
// a foreleg from its shoulder through its elbow to its wrist: the skin round
// the elbow and the wrist gives from one bone to the next
fn ygg_leg_loft(
  mesh : FolkMesh,
  points : Array[Vec3F],
  count : Int32,
  sides : Int32,
  upper : Int32,
  lower : Int32,
  hand : Int32,
) -> Unit {
  let joints = o_path(points, count)
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  let firsts : Array[Int32] = []
  let seconds : Array[Int32] = []
  let shares : Array[Float] = []
  for index in 0..<count {
    let t = Float::from_int(index) / Float::from_int(count - 1)
    wides.push(0.2F * (1.0F - t) + 0.1F)
    highs.push(0.2F * (1.0F - t) + 0.1F)
    if t < 0.45F {
      firsts.push(upper)
      seconds.push(lower)
      shares.push(folk_smoothstep((t - 0.35F) / 0.2F))
    } else {
      firsts.push(lower)
      seconds.push(hand)
      shares.push(folk_smoothstep((t - 0.8F) / 0.18F))
    }
  }
  let stations = o_stations(joints, wides, highs, firsts, seconds, shares)
  o_skin(mesh, stations, sides, 0.8F, tint=fn(_at : Int32) -> Int32 { 0xFFFFFF })
}

///|
// where each bone of the dragon rests in the world, and which bone it hangs
// from; the legs are listed by their first bone
fn ygg_dragon_bone_place(
  slot : Int32,
  joints : Array[Vec3F],
  neck : Vec3F,
  hinge : Vec3F,
  legs : Array[(Int32, Vec3F, Vec3F, Vec3F)],
) -> (Vec3F, Int32) {
  if slot == 26 {
    return (neck, 25)
  }
  if slot == 27 {
    return (hinge, 26)
  }
  if slot >= 28 {
    for leg in legs {
      let (first, shoulder, elbow, wrist) = leg
      if slot == first {
        return (shoulder, 16)
      }
      if slot == first + 1 {
        return (elbow, first)
      }
      if slot == first + 2 {
        return (wrist, first + 1)
      }
    }
  }
  (joints[(slot - 1) * 8], if slot == 1 { 0 } else { slot - 1 })
}

///|
fn ygg_dragon_bone_at(
  slot : Int32,
  joints : Array[Vec3F],
  neck : Vec3F,
  hinge : Vec3F,
  legs : Array[(Int32, Vec3F, Vec3F, Vec3F)],
) -> Vec3F {
  if slot == 0 {
    Vec3F::zero()
  } else {
    ygg_dragon_bone_place(slot, joints, neck, hinge, legs).0
  }
}
