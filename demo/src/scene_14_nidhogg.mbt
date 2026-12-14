///|
// Níðhöggr, the dragon that gnaws the root of the ash over Hvergelmir: a
// lindworm after the Norse stones — a long body in black scales, two forelegs,
// no wings — with a crocodile's skull, horns that sweep back, and spines from
// its back up its neck. Its hide and its horn are two meshes on the same bones

const YGG_HORN_COLOUR : Int32 = 0xC9BCA0

///|
// the dragon's hide: scales over most of the map and, across a band, the plates
// of a belly. A scale is a teardrop that points down the map, its free end
// lifted over the row behind it
fn ygg_scale_relief(u : Float, v : Float) -> Float {
  let across = u * 32.0F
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
  let band = s_smooth((u - 0.38F) / 0.02F) *
    (1.0F - s_smooth((u - 0.6F) / 0.02F))
  let rest = along - row
  let plate = 0.45F + 0.35F * o_pow(s_sin(rest * 3.1415927F), 0.7F)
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
  if u > 0.395F && u < 0.605F {
    let tone = (0.2F + h * 0.13F + grain * 0.03F) * 255.0F
    (
      o_byte(tone / 255.0F + 0.01F),
      o_byte(tone / 255.0F),
      o_byte(tone / 255.0F + 0.03F),
      255,
    )
  } else {
    let tint = o_hash(
      (v * 24.0F).floor().to_int(),
      (u * 32.0F).floor().to_int(),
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
  if u > 0.395F && u < 0.605F {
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
// The joints of the dragon's spine from the tip of its tail to the foot of its
// skull, and what each of them follows: the body lies on the ground it runs
// over, and the neck rises from it to lean over the root at `gnaw`
fn ygg_dragon_spine(
  gnaw : Vec3F,
) -> (Array[Vec3F], Array[Float], Array[Int32], Array[Int32], Array[Float]) {
  // the head leans over the root and down into it
  let forward = o_norm(s_v(-1.0F, -0.3F, 0.28F))
  let neck = o_sub(o_add(gnaw, s_v(0.0F, 0.06F, 0.0F)), o_scale(forward, 1.86F))
  let back = o_norm(s_v(0.0F - forward.x, 0.0F, 0.0F - forward.z)) // the body from the tip of its tail in the mist to the foot of its neck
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
  let foot = o_add(neck, o_scale(back, 2.0F))
  let standing = s_v(foot.x, ygg_height(foot.x, foot.z) + 0.66F * 0.82F, foot.z)
  control.push(standing)
  reaches.push(0.66F)
  control.push(o_add(neck, o_add(o_scale(back, 1.1F), s_v(0.0F, 0.5F, 0.0F))))
  reaches.push(0.56F)
  control.push(o_add(neck, o_add(o_scale(back, 0.4F), s_v(0.0F, 0.22F, 0.0F))))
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
fn ygg_dragon(state : AppState, root : Array[Vec3F], gnaw : Vec3F) -> Unit {
  ignore(root)
  let forward = o_norm(s_v(-1.0F, -0.3F, 0.28F))
  let neck = o_sub(o_add(gnaw, s_v(0.0F, 0.06F, 0.0F)), o_scale(forward, 1.86F))
  let world_up = s_v(0.0F, 1.0F, 0.0F)
  let count = 193
  let (joints, wides, firsts, seconds, shares) = ygg_dragon_spine(gnaw)
  let highs = wides.map(fn(reach : Float) -> Float { reach * 0.94F })
  let stations = o_stations(joints, wides, highs, firsts, seconds, shares)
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
  )
  let belly : Array[OrganicStation] = []
  for index in 6..<count {
    belly.push(stations[index])
  }
  o_band(
    hide,
    belly,
    -1.5707963F,
    0.72F,
    6,
    0xFFFFFF,
    1.5F,
    u0=0.39F,
    u1=0.61F,
    lift=1.015F,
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
  // the skull, the brow and the lower jaw in the head's own frame
  let aside = o_norm(o_cross(world_up, forward))
  let upward = o_cross(forward, aside)
  let skull_at = fn(along_x : Float, up_y : Float, side_z : Float) -> Vec3F {
    o_add(
      neck,
      o_add(
        o_add(o_scale(forward, along_x), o_scale(upward, up_y)),
        o_scale(aside, side_z),
      ),
    )
  }
  let skull = [
    (-0.3F, 0.0F, 0.38F, 0.34F),
    (-0.05F, 0.01F, 0.46F, 0.4F),
    (0.22F, 0.03F, 0.48F, 0.38F),
    (0.45F, 0.01F, 0.4F, 0.3F),
    (0.7F, -0.01F, 0.32F, 0.235F),
    (0.98F, -0.02F, 0.27F, 0.2F),
    (1.26F, -0.025F, 0.235F, 0.17F),
    (1.5F, -0.02F, 0.2F, 0.15F),
    (1.68F, -0.01F, 0.15F, 0.11F),
    (1.8F, 0.0F, 0.07F, 0.05F),
    (1.86F, 0.0F, 0.012F, 0.012F),
  ]
  ygg_section_loft(hide, skull_at, skull, 1, 26, 0.9F, boxy=0.15F)
  let jaw = [
    (0.1F, -0.24F, 0.36F, 0.09F),
    (0.45F, -0.25F, 0.31F, 0.08F),
    (0.8F, -0.25F, 0.26F, 0.07F),
    (1.15F, -0.245F, 0.215F, 0.06F),
    (1.45F, -0.235F, 0.165F, 0.05F),
    (1.66F, -0.225F, 0.1F, 0.035F),
    (1.76F, -0.22F, 0.02F, 0.015F),
  ]
  ygg_section_loft(hide, skull_at, jaw, 1, 27, 0.7F, boxy=0.1F)
  for side in [1.0F, -1.0F] {
    // the brow over each eye
    ignore(
      o_limb(
        hide,
        [
          skull_at(0.12F, 0.2F, side * 0.3F),
          skull_at(0.38F, 0.25F, side * 0.38F),
          skull_at(0.6F, 0.18F, side * 0.32F),
        ],
        7,
        fn(t : Float) -> Float { 0.04F + 0.035F * s_sin(t * 3.1415927F) },
        8,
        0.9F,
        slot=26,
        tint=fn(_share : Float) -> Int32 { 0xFFFFFF },
      ),
    )
    // teeth along the lip and up from the jaw
    for tooth in 0..<9 {
      let share = Float::from_int(tooth) / 8.0F
      let along_x = 0.5F + share * 1.2F
      let drop = 0.19F - share * 0.06F
      let length = 0.07F +
        0.08F *
        s_sin(share * 3.1415927F) *
        (if tooth == 0 || tooth == 8 { 1.0F } else { 0.45F })
      let wide = 0.34F - share * 0.15F
      ygg_spike(
        horn,
        [
          skull_at(along_x, 0.0F - drop + 0.02F, side * wide),
          skull_at(
            along_x + 0.012F,
            0.0F - drop - length,
            side * (wide - 0.004F),
          ),
        ],
        3,
        0.022F,
        6,
        YGG_HORN_COLOUR,
        26,
        0,
        0.0F,
      )
      ygg_spike(
        horn,
        [
          skull_at(along_x - 0.06F, -0.17F, side * (wide - 0.05F)),
          skull_at(
            along_x - 0.05F,
            -0.17F + length * 0.6F,
            side * (wide - 0.055F),
          ),
        ],
        3,
        0.018F,
        6,
        YGG_HORN_COLOUR,
        27,
        0,
        0.0F,
      )
    }
    // the horns: a long pair that sweeps back over the neck and a short one below
    ignore(
      o_limb(
        horn,
        [
          skull_at(-0.08F, 0.3F, side * 0.24F),
          skull_at(-0.42F, 0.5F, side * 0.4F),
          skull_at(-0.82F, 0.64F, side * 0.55F),
          skull_at(-1.2F, 0.62F, side * 0.7F),
          skull_at(-1.5F, 0.45F, side * 0.82F),
          skull_at(-1.66F, 0.22F, side * 0.9F),
        ],
        14,
        fn(t : Float) -> Float { 0.082F * o_pow(1.0F - t, 0.9F) + 0.008F },
        10,
        1.0F,
        slot=26,
        tint=fn(_share : Float) -> Int32 { YGG_HORN_COLOUR },
      ),
    )
    ignore(
      o_limb(
        horn,
        [
          skull_at(0.02F, 0.22F, side * 0.4F),
          skull_at(-0.28F, 0.3F, side * 0.58F),
          skull_at(-0.52F, 0.28F, side * 0.7F),
        ],
        7,
        fn(t : Float) -> Float { 0.044F * o_pow(1.0F - t, 1.1F) + 0.006F },
        8,
        0.6F,
        slot=26,
        tint=fn(_share : Float) -> Int32 { YGG_HORN_COLOUR },
      ),
    )
    // two spikes that sweep back from the cheek
    for spike in 0..<2 {
      let along_x = 0.0F - Float::from_int(spike) * 0.22F
      ignore(
        o_limb(
          horn,
          [
            skull_at(along_x, -0.02F, side * 0.4F),
            skull_at(along_x - 0.14F, 0.03F, side * 0.55F),
            skull_at(along_x - 0.32F, 0.1F, side * 0.66F),
          ],
          5,
          fn(t : Float) -> Float { 0.036F * (1.0F - t) + 0.004F },
          7,
          0.5F,
          slot=26,
          tint=fn(_share : Float) -> Int32 { YGG_HORN_COLOUR },
        ),
      )
    }
  }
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
  let hinge = skull_at(0.18F, -0.22F, 0.0F)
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
  // the eyes: embers with a slit, and the nostrils, hung on the skull's bone
  let skull_id : Int32 = from_js(bones[26])
  for side in [1.0F, -1.0F] {
    let eye_at = skull_at(0.36F, 0.13F, side * 0.47F)
    let outward = o_norm(
      o_add(
        o_add(o_scale(aside, side), o_scale(forward, 0.35F)),
        o_scale(upward, 0.2F),
      ),
    )
    let eye = s_spawn_mesh(
      state,
      s_build_sphere(state, 0.5F, 24, 14),
      o_sub(eye_at, neck),
      s_v(0.075F, 0.075F, 0.075F),
      Vec3F::zero(),
      0xFF8A1E,
      label="nidhogg-eye",
    )
    s_mat(state, eye, 0.0F, 0.12F, emissive=2.0F)
    engine_do(state, "parent", [to_js(eye), to_js(skull_id)])
    let slit = s_spawn(
      state,
      "orb",
      o_sub(o_add(eye_at, o_scale(outward, 0.068F)), neck),
      s_v(0.009F, 0.05F, 0.009F),
      Vec3F::zero(),
      0x050505,
      label="nidhogg-slit",
    )
    s_mat(state, slit, 0.0F, 0.2F)
    engine_do(state, "parent", [to_js(slit), to_js(skull_id)])
    let nostril = s_spawn(
      state,
      "orb",
      o_sub(skull_at(1.56F, 0.07F, side * 0.1F), neck),
      s_v(0.024F, 0.02F, 0.024F),
      Vec3F::zero(),
      0x060608,
      label="nidhogg-nostril",
    )
    s_mat(state, nostril, 0.0F, 0.5F)
    engine_do(state, "parent", [to_js(nostril), to_js(skull_id)])
  }
  // the tracks: a wave down the spine, a gnawing skull, a jaw that opens
  let turns : Array[Array[JsValue]] = []
  for _slot in 0..<27 {
    turns.push([])
  }
  let mut tick = 0
  while tick <= YGG_LOOP {
    let t = Float::from_int(tick)
    for bone in 0..<25 {
      let joint = bone * 8
      let after = if joint + 1 < count { joint + 1 } else { count - 1 }
      let way = o_norm(
        o_sub(joints[after], joints[if joint > 0 { joint - 1 } else { 0 }]),
      )
      let (aside_here, _) = o_level(way)
      let swell = 1.0F + Float::from_int(24 - bone) / 24.0F * 0.7F
      let yaw = 0.028F *
        swell *
        s_sin(t * 0.01309F - Float::from_int(bone) * 0.55F)
      let pitch = 0.007F * s_sin(t * 0.00436F + Float::from_int(bone) * 0.2F)
      turns[bone].push(
        s_key4(t, pitch * aside_here.x, yaw, pitch * aside_here.z),
      )
    }
    let gnawing = 0.06F * s_sin(t * 0.21F) * (0.5F + 0.5F * s_sin(t * 0.013F))
    let look = 0.2F * s_sin(t * 0.0043F + 2.0F) * s_sin(t * 0.0043F + 2.0F)
    turns[25].push(
      s_key4(
        t,
        gnawing * aside.x + look * 0.3F * upward.x,
        look,
        gnawing * aside.z + look * 0.3F * upward.z,
      ),
    )
    let open = city_max(s_sin(t * 0.021F), 0.0F)
    let open = open * open * open * open * open * open * 0.32F + 0.03F
    turns[26].push(s_key4(t, open * aside.x, 0.0F, open * aside.z))
    tick += 8
  }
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
}

///|
// a loft whose sections are given one by one along the head's frame: how far
// forward, how high, and its two half-widths
fn ygg_section_loft(
  mesh : FolkMesh,
  frame : (Float, Float, Float) -> Vec3F,
  sections : Array[(Float, Float, Float, Float)],
  repeat : Float,
  slot : Int32,
  around : Float,
  boxy~ : Float = 0.0F,
) -> Unit {
  let points : Array[Vec3F] = []
  let wides : Array[Float] = []
  let highs : Array[Float] = []
  for section in sections {
    let (along_x, up_y, wide, high) = section
    points.push(frame(along_x, up_y, 0.0F))
    wides.push(wide)
    highs.push(high)
  }
  let count = sections.length()
  let rings = count * 2 - 1
  let joints = o_path(points, rings)
  let stretch : Array[Float] = []
  let lift : Array[Float] = []
  for index in 0..<rings {
    stretch.push(
      ygg_along(wides, Float::from_int(index) / Float::from_int(rings - 1)),
    )
    lift.push(
      ygg_along(highs, Float::from_int(index) / Float::from_int(rings - 1)),
    )
  }
  let (firsts, seconds, shares) = o_rigid(rings)
  for index in 0..<rings {
    firsts[index] = slot
    seconds[index] = slot
  }
  let stations = o_stations(joints, stretch, lift, firsts, seconds, shares)
  o_skin(
    mesh,
    stations,
    24,
    repeat,
    tint=fn(_at : Int32) -> Int32 { 0xFFFFFF },
    around~,
    boxy~,
  )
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
