///|
// The shadow assassins: twenty figures of bricks (`scene_15_rain_shadows_skin`) that come on
// over the road with the rush, hold round the case and in a line set apart while the father
// keeps the domain over them, and break apart when it closes. Each is its own root on the
// road, turned to its mark, that rises out of the ground as its body fades in and is flung
// back as it goes; its limbs are the closed form of the tick, its feet planted where its
// strides land.

///|
priv struct RainShadowRig {
  root : Int32
  mesh : Int32
}

///|
// the stretches of the chapter's track table that no other part of the rain holds, taken in
// order: sixteen an assassin (its root's place, turn and size, its body's opacity, then its
// twelve channels)
let rain_shadow_track_ranges : Array[(Int32, Int32)] = [
  (3, 1),
  (15, 5),
  (51, 1),
  (61, 1),
  (64, 6),
  (98, 2),
  (129, 1),
  (138, 4),
  (144, 200),
  (379, 121),
]

///|
fn rain_shadow_track_id(n : Int32) -> Int32 {
  let mut left = n
  for (first, count) in rain_shadow_track_ranges {
    if left < count {
      return first + left
    }
    left -= count
  }
  abort("rain: the assassins' tracks run past the table's free ids")
}

///|
// an assassin's strides through its rush, and where it then sets its feet: in its root's
// frame at the tick each lands. Four strides land every thirty ticks from 380, a foot ahead
// of the root by half the road it covers in a stride and never further than a leg reaches;
// then the left foot and the right are brought to where its hold puts them
fn rain_shadow_steps(index : Int32) -> Array[BrickStep] {
  let start = rain_shadow_start(index)
  let target = rain_shadow_target(index)
  let travel = rig_length(vector_sub(target, start))
  let reach = travel / 12.0F + 0.1F
  let ahead = if reach < 0.42F { reach } else { 0.42F }
  let steps : Array[BrickStep] = []
  for stride in 0..<4 {
    let side = if stride % 2 == 0 { -1 } else { 1 }
    steps.push(BrickStep::{
      tick: 380 + stride * 30,
      side,
      at: s_v(
        Float::from_int(side) * BRICK_STANCE,
        BRICK_ANKLE,
        -ahead - 0.05F * Float::from_int(stride % 2),
      ),
      swing: 22,
    })
  }
  let line = index >= 10
  steps.push(BrickStep::{
    tick: 488,
    side: -1,
    at: if line {
      s_v(-BRICK_STANCE, BRICK_ANKLE, 0.0F)
    } else {
      s_v(-BRICK_STANCE, BRICK_ANKLE, -0.36F)
    },
    swing: 16,
  })
  steps.push(BrickStep::{
    tick: 506,
    side: 1,
    at: if line {
      s_v(BRICK_STANCE, BRICK_ANKLE, 0.0F)
    } else {
      s_v(BRICK_STANCE, BRICK_ANKLE, 0.14F)
    },
    swing: 16,
  })
  steps
}

///|
// an assassin's placement in its root's frame at the figure's own size, its root on the road
// and turned to its mark: at rest until it comes on; through its rush leaned far forward, its
// arms reaching, its head up and its hip rising with each stride; then crouched over the case
// with a leg forward and its arms gathered in front of it, or standing in the line with its
// arms down and its head going over the road; so held while the domain has them; and thrown
// back with everything flung out as it breaks apart
fn rain_shadow_pose(index : Int32, tick : Int32) -> BrickPose {
  let time = Float::from_int(tick)
  let line = index >= 10
  let own = Float::from_int(index)
  // the domain holds them still from 1260: the sway stops there and stays where it stopped
  let held = if tick > 1260 { 1260 } else { tick }
  let sway = s_sin(own * 0.71F + Float::from_int(held) * 0.026F)
  let hold = if line {
    brick_pose(
      lean=-0.08F + sway * 0.02F,
      head_yaw=s_sin(own * 0.37F + Float::from_int(held) * 0.011F) * 0.55F,
      head_pitch=0.05F,
    )
  } else {
    brick_pose(
      hip=s_v(0.0F, 0.36F, 0.02F),
      lean=-0.45F + sway * 0.03F,
      twist=sway * 0.05F,
      head_pitch=0.5F,
      hand_l=s_v(-0.12F, 0.62F, -0.34F),
      hand_r=s_v(0.14F, 0.6F, -0.32F),
      pole_l=s_v(-0.5F, 0.3F, 0.3F),
      pole_r=s_v(0.5F, 0.3F, 0.3F),
      foot_l=s_v(-BRICK_STANCE, BRICK_ANKLE, -0.36F),
      foot_r=s_v(BRICK_STANCE, BRICK_ANKLE, 0.14F),
    )
  }
  let phase = Float::from_int(((tick - 380) % 30 + 30) % 30) / 30.0F
  let rush = brick_pose(
    hip=s_v(0.0F, 0.72F + 0.07F * s_sin(3.1415927F * phase), 0.0F),
    lean=-0.55F,
    head_pitch=0.45F,
    hand_l=s_v(-0.2F, 0.8F, -0.42F),
    hand_r=s_v(0.24F, 0.86F, -0.36F),
    pole_l=s_v(-0.9F, 0.7F, 0.35F),
    pole_r=s_v(0.9F, 0.7F, 0.35F),
  )
  // drawn back as the domain closes on it
  let thrown = brick_pose(
    hip=s_v(0.0F, 0.78F, 0.04F),
    lean=0.35F,
    head_pitch=-0.25F,
    hand_l=s_v(-0.5F, 1.05F, -0.2F),
    hand_r=s_v(0.5F, 1.05F, -0.2F),
    pole_l=s_v(-0.9F, 0.9F, 0.3F),
    pole_r=s_v(0.9F, 0.9F, 0.3F),
  )
  // flung away: every limb thrown out, the face turned up
  let flung = brick_pose(
    lean=0.7F,
    roll=0.25F,
    twist=0.3F,
    head_pitch=-0.45F,
    head_roll=0.3F,
    hand_l=s_v(-0.62F, 1.2F, 0.2F),
    hand_r=s_v(0.6F, 1.05F, 0.3F),
    foot_l=s_v(-0.28F, 0.34F, -0.34F),
    foot_r=s_v(0.3F, 0.26F, 0.3F),
    pole_l=s_v(-0.9F, 1.2F, 0.5F),
    pole_r=s_v(0.9F, 1.2F, 0.5F),
  )
  let stand = rain_shadow_stand()
  if tick < 345 {
    stand
  } else if tick < 380 {
    brick_mix(stand, rush, s_smooth((time - 345.0F) / 35.0F))
  } else if tick < 480 {
    rush
  } else if tick < 506 {
    brick_mix(rush, hold, s_smooth((time - 480.0F) / 26.0F))
  } else if tick < 1800 {
    hold
  } else if tick < 1860 {
    brick_mix(hold, thrown, s_smooth((time - 1800.0F) / 60.0F))
  } else {
    brick_mix(thrown, flung, s_smooth((time - 1860.0F) / 120.0F))
  }
}

///|
// an assassin's skeleton at a tick, in its root's frame: its placement with its feet planted
// where its strides land, from the fling on its own feet in the air
fn rain_shadow_skeleton(index : Int32, tick : Int32) -> Array[RigBone] {
  let pose = rain_shadow_pose(index, tick)
  brick_planted(
    pose,
    tick,
    fn(at : Int32) -> BrickPose { rain_shadow_pose(index, at) },
    fn(_tick : Int32) -> Vec3F { Vec3F::zero() },
    fn(_tick : Int32) -> Float { 0.0F },
    rain_shadow_steps(index),
    [(1800, RAIN_LOOP)],
  )
  brick_world(pose, 1.0F)
}

///|
fn rain_shadows_build(state : AppState) -> Array[RainShadowRig] {
  let (data, indices, skin) = rain_shadow_body_geometry()
  let shadows : Array[RainShadowRig] = []
  for index in 0..<20 {
    let key = if index < 10 { "0\{index}" } else { "\{index}" }
    let mesh_id = js_int(
      call_engine(state, "uploadMesh", [to_js(data), to_js(indices)]),
      "id",
    )
    let root = rain_root(
      state,
      rain_shadow_start(index),
      "FX_ShadowAssassin_\{key}",
    )
    let mesh = rain_mesh_part(
      state,
      root,
      mesh_id,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFFFFF,
      "FX_ShadowAssassin_\{key}_Body",
    )
    brick_skin(
      state,
      "rain-shadow-skin",
      mesh,
      rain_shadow_plan(),
      BrickColours::atlas(rain_shadow_colours()),
      glow=rain_shadow_glow,
    )
    let metallic = 0.32F + rain_hash(index, 7, 643) * 0.1F
    let roughness = 0.5F + rain_hash(index, 8, 647) * 0.08F
    let clearcoat = 0.46F + rain_hash(index, 9, 653) * 0.14F
    // the material's emission lets the eyes' map through and nothing else: the map is black
    // off the eyes
    s_mat(state, mesh, metallic, roughness, emissive=1.6F, clearcoat~)
    let ids : Array[Int32] = []
    for channel in 0..<rain_shadow_channels.length() {
      ids.push(rain_shadow_track_id(index * 16 + 4 + channel))
    }
    ignore(
      brick_bind(
        state,
        root,
        mesh_id,
        skin,
        fn(tick : Int32) -> Array[RigBone] { rain_shadow_skeleton(index, tick) },
        0,
        "FX_ShadowAssassin_\{key}",
        RAIN_LOOP,
        step=6,
        cut=rain_shadow_bones,
        channels=rain_shadow_channels,
        ids~,
      ),
    )
    shadows.push(RainShadowRig::{ root, mesh, })
  }
  shadows
}

///|
fn rain_shadow_target(index : Int32) -> Vec3F {
  if index < 10 {
    let angle = 6.2831853F * Float::from_int(index) / 10.0F
    let radius = 0.75F + rain_hash(index, 4, 631) * 0.75F
    return s_v(
      -2.2F + s_cos(angle) * radius,
      0.0F,
      -4.5F + s_sin(angle) * radius,
    )
  }
  let lane = Float::from_int(index - 10)
  s_v(-3.4F + lane * 0.74F, 0.0F, -1.4F - rain_hash(index, 5, 637) * 3.2F)
}

///|
fn rain_shadow_start(index : Int32) -> Vec3F {
  let side = if index < 10 { -1.0F } else { 1.0F }
  s_v(
    side * (2.4F + rain_hash(index, 1, 611) * 2.0F),
    0.0F,
    -7.0F - rain_hash(index, 2, 613) * 3.5F,
  )
}

///|
// each assassin's root travels, turns and swells out of the road, and its body fades in;
// on its plateau the body is whole (1), because below 1 it blends and the renderer keeps back
// faces: the far walls of its blocks would show through its near ones
fn rain_shadows_animate(
  state : AppState,
  shadows : Array[RainShadowRig],
) -> Unit {
  for index in 0..<shadows.length() {
    let rig = shadows[index]
    let start = rain_shadow_start(index)
    let target = rain_shadow_target(index)
    // a figure of bricks faces -z before it is turned
    let yaw = s_atan2(start.x - target.x, start.z - target.z)
    let side = if index < 10 { -1.0F } else { 1.0F }
    let scale = 0.86F + rain_hash(index, 6, 641) * 0.24F
    let delta = vector_sub(target, s_v(0.0F, 0.0F, -3.5F))
    let distance = rig_length(delta)
    let scatter = if distance > 0.001F {
      vector_scale(delta, 1.0F / distance)
    } else {
      s_v(side, 0.0F, 0.0F)
    }
    let track = index * 16
    s_track_keys(
      state,
      rain_shadow_track_id(track),
      rig.root,
      "position",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, start.x, start.y, start.z),
        s_key4(300.0F, start.x, start.y, start.z),
        s_key4(480.0F, target.x, target.y, target.z),
        s_key4(1260.0F, target.x, target.y, target.z),
        s_key4(1800.0F, target.x, target.y, target.z),
        s_key4(
          1860.0F,
          target.x + scatter.x * 0.18F,
          0.05F,
          target.z + scatter.z * 0.18F,
        ),
        s_key4(
          1920.0F,
          target.x + scatter.x * 1.25F,
          0.38F,
          target.z + scatter.z * 1.25F,
        ),
        s_key4(
          1980.0F,
          target.x + scatter.x * 2.60F,
          1.15F,
          target.z + scatter.z * 2.60F,
        ),
        s_key4(
          Float::from_int(RAIN_LOOP),
          target.x + scatter.x * 2.60F,
          1.15F,
          target.z + scatter.z * 2.60F,
        ),
      ],
    )
    s_track_keys(
      state,
      rain_shadow_track_id(track + 1),
      rig.root,
      "rotation",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, yaw, 0.0F),
        s_key4(480.0F, 0.0F, yaw, 0.0F),
        s_key4(1800.0F, 0.0F, yaw, 0.0F),
        s_key4(1920.0F, 0.35F, yaw + side * 1.1F, side * 0.25F),
        s_key4(1980.0F, 0.85F, yaw + side * 2.2F, side * 0.55F),
        s_key4(
          Float::from_int(RAIN_LOOP),
          0.85F,
          yaw + side * 2.2F,
          side * 0.55F,
        ),
      ],
      angles=true,
    )
    s_track_keys(
      state,
      rain_shadow_track_id(track + 2),
      rig.root,
      "scale",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.001F, 0.001F, 0.001F),
        s_key4(360.0F, 0.001F, 0.001F, 0.001F),
        s_key4(480.0F, scale, scale, scale),
        s_key4(1800.0F, scale, scale, scale),
        s_key4(1860.0F, scale * 1.06F, scale * 1.06F, scale * 1.06F),
        s_key4(1920.0F, scale * 0.90F, scale * 0.90F, scale * 0.90F),
        s_key4(1980.0F, 0.001F, 0.001F, 0.001F),
        s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
      ],
    )
    s_track_keys(
      state,
      rain_shadow_track_id(track + 3),
      rig.mesh,
      "opacity",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, 0.0F, 0.0F),
        s_key4(360.0F, 0.0F, 0.0F, 0.0F),
        s_key4(480.0F, 1.0F, 0.0F, 0.0F),
        s_key4(1800.0F, 1.0F, 0.0F, 0.0F),
        s_key4(1860.0F, 0.72F, 0.0F, 0.0F),
        s_key4(1920.0F, 0.34F, 0.0F, 0.0F),
        s_key4(1980.0F, 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
      ],
    )
  }
}
