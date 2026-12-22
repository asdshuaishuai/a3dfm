///|
// The son as a figure of bricks (`brick_common`) at nine tenths of his father: black hair in
// spikes, a young face without a stubble, a teal jacket with a hood rolled at its collar, and his
// own two hands bare. His root hangs off the car, 0.55 over the road. He waits by the open door
// facing it, hops in as the root slides to the seat and lands in it, leaned
// to the wheel; turns to his father through the driver's window while the blade comes out, and
// forward again to drive.
const RAIN_SON_TRACK : Int32 = 72

///|
const RAIN_SON_SCALE : Float = 0.9F

///|
// how far his root is over the road
const RAIN_SON_ROOT_Y : Float = 0.55F

///|
// the colours of the son's parts
fn rain_son_colours() -> BrickColours {
  BrickColours::{
    skin: 0xE8C09A,
    hair: 0x14161A,
    torso: 0x2F5560,
    hips: 0x1E2430,
    legs: 0x252A36,
    boots: 0x15171B,
    arms: 0x2F5560,
    hands: 0xE8C09A,
    coat: 0x2F5560,
    trim: 0x3E7A86,
  }
}

///|
// his face: wide black eyes with a glint, thin brows, a small mouth a little open
fn rain_son_face(a : Float, b : Float) -> Int32 {
  let skin = rain_son_colours().skin
  let ink = 0x15110F
  let across = s_abs(a - 0.5F)
  let mut colour = skin
  for side in [-1.0F, 1.0F] {
    let eye = brick_ellipse(
      a,
      b,
      0.5F + side * 0.15F,
      0.5F,
      0.054F,
      0.076F,
      0.14F,
    )
    colour = s_mix_colour(colour, ink, eye)
    let glint = brick_ellipse(
      a,
      b,
      0.5F + side * 0.13F,
      0.525F,
      0.014F,
      0.018F,
      0.3F,
    )
    colour = s_mix_colour(colour, 0xF2F2EE, glint * 0.9F)
  }
  if across > 0.05F && across < 0.21F {
    let line = 0.625F + (across - 0.05F) * 0.12F
    let brow = brick_line(s_abs(b - line), 0.008F, 0.016F) *
      (1.0F - s_sstep(0.18F, 0.21F, across))
    colour = s_mix_colour(colour, 0x1C1714, brow * 0.9F)
  }
  let mouth = brick_ellipse(a, b, 0.5F, 0.248F, 0.048F, 0.026F, 0.2F)
  colour = s_mix_colour(colour, 0x3A201C, mouth)
  colour
}

///|
// what is printed on the son: his face; the zip and the pocket of his jacket down the front of
// the torso (three quarters round it)
fn rain_son_print(region : Int32, a : Float, b : Float) -> Int32 {
  if region == BRICK_SK_FACE {
    rain_son_face(a, b)
  } else if region == BRICK_SK_TORSO {
    let front = s_abs(a - 0.75F)
    if front < 0.006F && b > 0.08F && b < 0.9F {
      rain_son_colours().trim
    } else if s_abs(b - 0.34F) < 0.006F && front > 0.05F && front < 0.13F {
      rain_son_colours().trim
    } else {
      -1
    }
  } else {
    -1
  }
}

///|
fn rain_son_plan() -> SkinPlan {
  brick_plan(BrickColours::atlas(rain_son_colours()), rain_son_print)
}

///|
// where his root hangs under the car through the chapter, in the car's frame: waiting by the
// open door, then slid to the seat
let rain_son_path : Array[(Int32, Float, Float, Float)] = [
  (0, -1.6F, 0.0F, 0.1F),
  (600, -1.6F, 0.0F, 0.1F),
  (630, -1.2F, 0.0F, 0.1F),
  (660, -0.3F, 0.0F, 0.1F),
  (2880, -0.3F, 0.0F, 0.1F),
]

///|
// the two boots coming down in the footwell as he lands in the seat, once the root has come
// to rest under it
let rain_son_steps : Array[BrickStep] = [
  BrickStep::{ tick: 660, side: -1, at: s_v(-0.14F, -0.333F, -0.5F), swing: 1, },
  BrickStep::{ tick: 660, side: 1, at: s_v(0.14F, -0.333F, -0.5F), swing: 1, },
]

///|
// through his hop in, from leaving the road to landing in the seat, his feet are the
// placement's own
let rain_son_air : Array[(Int32, Int32)] = [(604, 660)]

///|
fn rain_son_root_at(tick : Int32) -> Vec3F {
  rain_key_vec(rain_son_path, tick)
}

///|
// the son's placement in his root's frame at his own size: the road is 0.55 under the root. He
// stands by the open door facing it (+x, his left toward -z), his hands at his sides; hops in
// as the root slides to the seat, his boots coming up under him; and sits at the wheel, leaned
// to it, both hands on the rim, a boot in the footwell each side, rocked by the car's starts
// and stops
fn rain_son_pose(tick : Int32) -> BrickPose {
  let time = Float::from_int(tick)
  let breathe = s_sin(time * 6.2831853F / 150.0F)
  let road = -RAIN_SON_ROOT_Y / RAIN_SON_SCALE
  let facing = -1.5707963F
  let wait = brick_pose(
    hip=s_v(0.0F, road + BRICK_PELVIS + breathe * 0.004F, 0.0F),
    yaw=facing,
    head_yaw=s_sin(time * 6.2831853F / 420.0F) * 0.22F,
    hand_l=s_v(0.0F, road + 0.84F, -0.37F),
    hand_r=s_v(0.0F, road + 0.84F, 0.37F),
    foot_l=s_v(0.0F, road + BRICK_ANKLE, -BRICK_STANCE),
    foot_r=s_v(0.0F, road + BRICK_ANKLE, BRICK_STANCE),
    pole_l=s_v(-0.3F, road + 1.05F, -0.8F),
    pole_r=s_v(0.3F, road + 1.05F, 0.8F),
  )
  let hop = brick_pose(
    hip=s_v(0.0F, road + BRICK_PELVIS + 0.06F, 0.0F),
    yaw=facing,
    lean=-0.18F,
    head_pitch=0.1F,
    hand_l=s_v(0.1F, road + 0.62F, -0.36F),
    hand_r=s_v(0.12F, road + 0.6F, 0.36F),
    foot_l=s_v(0.16F, road + 0.32F, -BRICK_STANCE),
    foot_r=s_v(0.2F, road + 0.3F, BRICK_STANCE),
    pole_l=s_v(-0.3F, road + 0.9F, -0.8F),
    pole_r=s_v(0.3F, road + 0.9F, 0.8F),
  )
  // at the wheel
  let rock = s_bump(time, 2712.0F, 14.0F) - s_bump(time, 2826.0F, 14.0F)
  let mut twist = 0.0F
  let mut head_yaw = 0.0F
  let mut head_pitch = 0.0F
  if tick >= 700 && tick < 1080 {
    let turn = s_bump(time, 890.0F, 190.0F)
    twist = 0.4F * turn
    head_yaw = 0.85F * turn
    head_pitch = -0.08F * turn
  } else if tick >= 2540 && tick < 2720 {
    let turn = s_bump(time, 2630.0F, 90.0F)
    twist = -0.3F * turn
    head_yaw = -0.7F * turn
  }
  let sit = brick_pose(
    hip=s_v(0.0F, -0.167F, 0.02F),
    lean=-0.3F + breathe * 0.01F + rock * 0.12F,
    twist~,
    head_yaw~,
    head_pitch~,
    hand_l=s_v(-0.125F, 0.42F, -0.4F),
    hand_r=s_v(0.125F, 0.42F, -0.4F),
    foot_l=s_v(-0.14F, -0.333F, -0.5F),
    foot_r=s_v(0.14F, -0.333F, -0.5F),
    pole_l=s_v(-0.6F, 0.1F, 0.1F),
    pole_r=s_v(0.6F, 0.1F, 0.1F),
    knee_pole=s_v(0.0F, -0.3F, -1.0F),
  )
  if tick < 598 {
    wait
  } else if tick < 612 {
    brick_mix(wait, hop, s_smooth((time - 598.0F) / 14.0F))
  } else if tick < 640 {
    hop
  } else {
    brick_mix(hop, sit, s_smooth((time - 640.0F) / 20.0F))
  }
}

///|
fn rain_son_skeleton(tick : Int32) -> Array[RigBone] {
  let pose = rain_son_pose(tick)
  brick_settle(pose, tick, rain_son_steps)
  brick_planted(
    pose,
    tick,
    rain_son_pose,
    // the root's way in the figure's own size, the units a placement is written in
    fn(at : Int32) -> Vec3F {
      vector_scale(rain_son_root_at(at), 1.0F / RAIN_SON_SCALE)
    },
    fn(_tick : Int32) -> Float { 0.0F },
    rain_son_steps,
    rain_son_air,
  )
  brick_world(pose, RAIN_SON_SCALE)
}

///|
// what he wears over the figure: spiked hair and the hood of his jacket rolled at its collar
fn rain_son_dress(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
  plan : SkinPlan,
) -> Unit {
  let s = RAIN_SON_SCALE
  brick_wear(
    sink,
    skin,
    rest,
    plan,
    s,
    BrickWear::{
      front: 0.352F,
      side: 0.238F,
      back: 0.075F,
      top: 0.1F,
      lean: 0.03F,
      off: 0.016F,
      teeth: 4,
      tooth: 0.055F,
      grooves: 9,
      groove: 0.008F,
    },
    BRICK_SK_HAIR,
  )
  let neck = rest[BRICK_B_HEAD].position
  let from = sink.cursor / 8
  brick_band(
    sink,
    s_v(neck.x, neck.y - 0.055F * s, neck.z),
    0.2F * s,
    0.1F * s,
    0.12F * s,
    sides=40,
    uv=brick_uv(plan, BRICK_SK_COAT),
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_CHEST) })
}

///|
// his body mesh under a cache key, written on his own still skeleton at his own size
fn rain_son_body_mesh(state : AppState) -> (Int32, RigSkin) {
  let rest = rain_son_skeleton(0)
  let plan = rain_son_plan()
  let write = fn(sink : MeshSink, skin : RigSkin) -> Unit {
    brick_body(sink, skin, rest, plan, RAIN_SON_SCALE)
    rain_son_dress(sink, skin, rest, plan)
  }
  let cached = js_get(to_js(state.mesh_cache), "rain-son-body")
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    let skin = rig_skin_new(BRICK_STILL)
    write(s_sink_new(1024 * 8, true), skin)
    return (from_js(cached), skin)
  }
  let counting = s_sink_new(32768 * 8, true)
  write(counting, rig_skin_new(BRICK_STILL))
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  let skin = rig_skin_new(BRICK_STILL)
  write(sink, skin)
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
  js_set(state.mesh_cache, "rain-son-body", to_js(id))
  (id, skin)
}

///|
fn rain_son_build(state : AppState, car : Int32) -> Int32 {
  let root = rain_root(
    state,
    s_v(-0.3F, RAIN_SON_ROOT_Y, 0.1F),
    "Char_ChuZihang",
  )
  engine_do(state, "parent", [to_js(root), to_js(car)])
  let (mesh_id, skin) = rain_son_body_mesh(state)
  let mesh = rain_mesh_part(
    state,
    root,
    mesh_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "Char_ChuZihang_Body",
  )
  brick_skin(
    state,
    "rain-son-skin",
    mesh,
    rain_son_plan(),
    BrickColours::atlas(rain_son_colours()),
  )
  s_mat(state, mesh, 0.0F, 0.4F, clearcoat=0.32F)
  engine_do(state, "specular", [to_js(mesh), to_js(0.5F)])
  ignore(
    brick_bind(
      state,
      root,
      mesh_id,
      skin,
      rain_son_skeleton,
      RAIN_SON_TRACK,
      "Char_ChuZihang",
      RAIN_LOOP,
      step=3,
    ),
  )
  // the wheel, close enough for a figure's short arms: he leans to it
  let wheel_mesh = s_mesh(
    state,
    "rain-car-steering-wheel",
    s_merge_spec([
      s_merge_part(
        s_build_torus(state, 0.16F, 0.018F, 18, 6),
        Vec3F::zero(),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.28F, 0.025F, 0.025F),
        Vec3F::zero(),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.025F, 0.025F, 0.28F),
        Vec3F::zero(),
        Vec3F::one(),
      ),
    ]),
  )
  let wheel = rain_mesh_part(
    state,
    car,
    wheel_mesh,
    s_v(-0.3F, 0.8F, -0.3F),
    Vec3F::one(),
    s_v(1.2F, 0.0F, 0.0F),
    0x10151C,
    "Car_SteeringWheel",
  )
  s_mat(state, wheel, 0.15F, 0.58F)
  root
}
