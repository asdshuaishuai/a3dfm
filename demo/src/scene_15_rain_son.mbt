///|
// The son on his father's skeleton: the same body geometry at nine tenths, a skin of his own
// (a slate jacket, black hair, a face without stubble) and a closed-form pose of his own —
// waiting by the open door, two strides into the car, then at the wheel.
const RAIN_SON_TRACK : Int32 = 72

///|
const RAIN_SON_SCALE : Float = 0.9F

///|
// the son's colours over the father's regions: a lighter slate for the coat, so beside his
// father he does not read as the same silhouette twice; the rest is the father's weave
fn rain_son_colour(region : Int32, a : Float, b : Float) -> Int32 {
  if region == RAIN_F_SK_COAT {
    let warp = s_sin(226.1947F * a)
    let weft = s_sin(452.3893F * b)
    let twill = s_sin(188.4956F * (a + b * 0.5F))
    let wear = s_value_noise(a, b, 8, 241)
    let damp = s_value_noise(a, b, 4, 246)
    skin_shade(
      0x46535F,
      0.98F +
      0.050F * (wear - 0.5F) -
      0.060F * damp +
      0.020F * warp +
      0.012F * weft +
      0.010F * twill,
    )
  } else if region == RAIN_F_SK_HAIR {
    let strand = s_sin(289.0265F * a + 7.0F * s_sin(b * 12.5664F))
    let sheen = s_value_noise(a, b, 8, 259)
    s_mix_colour(
      skin_shade(0x14161A, 0.94F + 0.08F * strand),
      0x3E3A34,
      s_clamp01(0.22F + 0.30F * strand + 0.16F * (sheen - 0.5F)),
    )
  } else if region == RAIN_F_SK_FACE {
    rain_face_colour(a, b, skin=0xC9A08A, stubble=0.0F, hair=0x14161A)
  } else {
    rain_father_skin_colour(region, a, b)
  }
}

///|
fn rain_son_skin_plan() -> SkinPlan {
  let base = rain_father_skin_plan()
  SkinPlan::{
    width: base.width,
    height: base.height,
    inset: base.inset,
    rects: base.rects,
    metrics: base.metrics,
    colour: rain_son_colour,
    relief: base.relief,
    rough: base.rough,
  }
}

///|
fn rain_son_label(slot : Int32) -> String {
  let names = [
    "Char_ChuZihang_Pelvis", "Char_ChuZihang_Spine", "Char_ChuZihang_Chest", "Char_ChuZihang_Head",
    "Char_ChuZihang_UpperArm_L", "Char_ChuZihang_Forearm_L", "Char_ChuZihang_Hand_L",
    "Char_ChuZihang_UpperArm_R", "Char_ChuZihang_Forearm_R", "Char_ChuZihang_Hand_R",
    "Char_ChuZihang_Thigh_L", "Char_ChuZihang_Shin_L", "Char_ChuZihang_Foot_L", "Char_ChuZihang_Thigh_R",
    "Char_ChuZihang_Shin_R", "Char_ChuZihang_Foot_R",
  ]
  names[slot - 1]
}

///|
// the son's pose in his root's frame, in the father's units. His root hangs off the car, 0.55
// over the road, and slides from the open door to the seat (track 130); so his ankles wait
// 0.49 below it and his pelvis sits a hand above it. He waits, runs two strides in as the
// root slides, sits at the wheel, and turns to his father through the driver's window while
// the blade comes out.
fn rain_son_pose(tick : Int32) -> RainFatherPose {
  let time = Float::from_int(tick)
  let breathe = s_sin(time * 6.2831853F / 150.0F)
  let wait = rain_father_pose(
    hip=s_v(0.0F, 0.349F + breathe * 0.004F, 0.0F),
    head_yaw=s_sin(time * 6.2831853F / 420.0F) * 0.22F,
    hand_l=s_v(-0.27F, 0.21F, 0.07F),
    hand_r=s_v(0.27F, 0.21F, 0.07F),
    foot_l=s_v(-0.14F, -0.491F, 0.03F),
    foot_r=s_v(0.14F, -0.491F, 0.03F),
    pole_l=s_v(-0.6F, 0.6F, 0.2F),
    pole_r=s_v(0.6F, 0.6F, 0.2F),
  )
  let stride_a = rain_father_pose(
    hip=s_v(0.0F, 0.37F, 0.0F),
    lean=0.20F,
    hand_l=s_v(-0.24F, 0.52F, -0.28F),
    hand_r=s_v(0.26F, 0.26F, 0.24F),
    foot_l=s_v(-0.14F, -0.42F, 0.30F),
    foot_r=s_v(0.14F, -0.30F, -0.34F),
    pole_l=s_v(-0.6F, 0.8F, 0.4F),
    pole_r=s_v(0.6F, 0.8F, 0.4F),
    knee_pole=s_v(0.0F, 0.30F, -1.0F),
  )
  let stride_b = rain_father_pose(
    hip=s_v(0.0F, 0.37F, 0.0F),
    lean=0.20F,
    hand_l=s_v(-0.26F, 0.26F, 0.24F),
    hand_r=s_v(0.24F, 0.52F, -0.28F),
    foot_l=s_v(-0.14F, -0.30F, -0.34F),
    foot_r=s_v(0.14F, -0.42F, 0.30F),
    pole_l=s_v(-0.6F, 0.8F, 0.4F),
    pole_r=s_v(0.6F, 0.8F, 0.4F),
    knee_pole=s_v(0.0F, 0.30F, -1.0F),
  )
  let mut twist = 0.0F
  let mut head_yaw = 0.0F
  let mut head_pitch = 0.0F
  if tick >= 700 && tick < 1080 {
    let turn = s_bump(time, 890.0F, 190.0F)
    twist = 0.55F * turn
    head_yaw = 0.85F * turn
    head_pitch = -0.08F * turn
  } else if tick >= 2540 && tick < 2720 {
    let turn = s_bump(time, 2630.0F, 90.0F)
    twist = -0.40F * turn
    head_yaw = -0.70F * turn
  }
  let sit = rain_father_pose(
    hip=s_v(0.0F, 0.02F, 0.02F),
    lean=0.14F + breathe * 0.01F,
    twist~,
    head_yaw~,
    head_pitch~,
    hand_l=s_v(-0.17F, 0.42F, -0.52F),
    hand_r=s_v(0.17F, 0.42F, -0.52F),
    foot_l=s_v(-0.15F, -0.42F, -0.40F),
    foot_r=s_v(0.15F, -0.42F, -0.40F),
    pole_l=s_v(-0.6F, 0.0F, 0.1F),
    pole_r=s_v(0.6F, 0.0F, 0.1F),
    knee_pole=s_v(0.0F, -0.3F, -1.0F),
  )
  if tick < 590 {
    wait
  } else if tick < 625 {
    rain_father_mix(wait, stride_a, s_smooth((time - 590.0F) / 35.0F))
  } else if tick < 645 {
    rain_father_mix(stride_a, stride_b, s_smooth((time - 625.0F) / 20.0F))
  } else if tick < 668 {
    rain_father_mix(stride_b, sit, s_smooth((time - 645.0F) / 23.0F))
  } else {
    sit
  }
}

///|
fn rain_son_world(tick : Int32) -> Array[RigBone] {
  rain_body_world(rain_son_pose(tick), RAIN_SON_SCALE)
}

///|
fn rain_son_build(state : AppState, car : Int32) -> Int32 {
  let root = rain_root(state, s_v(-0.30F, 0.55F, 0.10F), "Char_ChuZihang")
  engine_do(state, "parent", [to_js(root), to_js(car)])
  // the body is written in the father's still stance, tick 0 of his own frame; the son's copy is
  // carried into his: scaled like his skeleton, and moved until the pelvis of his rest stance
  // (tick 0 of his frame, a hand above his root) lies where the still pelvis does. Until
  // 2026-12-22 the copy went up as it was written — full size, its feet at the root, 0.55 over
  // the road — and the son stood in the air beside the car, hidden by it in every shot
  let still = rain_father_world(RAIN_F_STILL)
  let rest = rain_son_world(0)
  let shift = s_v(
    rest[RAIN_F_PELVIS].position.x -
    RAIN_SON_SCALE * still[RAIN_F_PELVIS].position.x,
    rest[RAIN_F_PELVIS].position.y -
    RAIN_SON_SCALE * still[RAIN_F_PELVIS].position.y,
    rest[RAIN_F_PELVIS].position.z -
    RAIN_SON_SCALE * still[RAIN_F_PELVIS].position.z,
  )
  let (mesh_id, skin) = rain_body_mesh(
    state,
    "rain-son-body",
    hood=true,
    scale=RAIN_SON_SCALE,
    shift~,
  )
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
  skin_bind(state, rain_son_skin_plan(), "rain-son-skin", mesh)
  s_mat(state, mesh, 0.04F, 0.74F)
  engine_do(state, "specular", [to_js(mesh), to_js(0.60F)])
  ignore(
    rain_body_bind_sampled(
      state,
      root,
      mesh_id,
      skin,
      rain_son_world,
      RAIN_SON_TRACK,
      rain_son_label,
    ),
  )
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
    s_v(-0.30F, 0.92F, -0.42F),
    Vec3F::one(),
    s_v(1.5707963F, 0.0F, 0.0F),
    0x10151C,
    "Car_SteeringWheel",
  )
  s_mat(state, wheel, 0.15F, 0.58F)
  root
}
