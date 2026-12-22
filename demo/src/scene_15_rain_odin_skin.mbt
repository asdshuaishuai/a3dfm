///|
// Odin as a figure of bricks (`brick_common`), a head taller than the men: a winged helmet over
// a long grey beard, black armour with gold on it, steel shoulder pieces and a cloak, seated on
// Sleipnir with a boot over each of its shoulders, the rein in his left clip and Gungnir in his
// right. His placement is a closed form of the tick: when the spear is drawn back and driven
// forward his chest and his arm carry it, not the spear alone.

///|
const ODN_SCALE : Float = 1.12F

///|
// the first of the seventeen tracks his skeleton is sampled into
const RAIN_ODIN_TRACK : Int32 = 354

///|
// the colours of Odin's parts: weathered skin, a grey beard, black armour, steel boots, gauntlets
// and helmet, a black cloak and gold wherever it is put on
fn rain_odin_colours() -> BrickColours {
  BrickColours::{
    skin: 0xD8B08E,
    hair: 0xB9BEC4,
    torso: 0x1C2430,
    hips: 0x1A1410,
    legs: 0x1C2430,
    boots: 0x3A4552,
    arms: 0x1C2430,
    hands: 0x3A4552,
    coat: 0x141A26,
    trim: 0xC0913E,
  }
}

///|
// his face: the left eye open under a heavy brow, the right one closed under a scar that runs
// down through it; the beard covers his mouth
fn rain_odin_face(a : Float, b : Float) -> Int32 {
  let skin = rain_odin_colours().skin
  let ink = 0x15110F
  let across = s_abs(a - 0.5F)
  let mut colour = skin
  let eye = brick_ellipse(a, b, 0.35F, 0.5F, 0.05F, 0.068F, 0.14F)
  colour = s_mix_colour(colour, ink, eye)
  let glint = brick_ellipse(a, b, 0.372F, 0.578F, 0.01F, 0.012F, 0.3F)
  colour = s_mix_colour(colour, 0xF2F2EE, glint * 0.9F)
  // the closed eye: a line where the lid meets, and the scar across it
  let shut = brick_line(s_abs(b - 0.552F), 0.007F, 0.016F) *
    (1.0F - s_sstep(0.085F, 0.11F, s_abs(a - 0.64F)))
  colour = s_mix_colour(colour, 0x5A3A2E, shut)
  let scar = brick_line(
      s_abs(a - (0.635F + (b - 0.56F) * 0.12F)),
      0.005F,
      0.011F,
    ) *
    s_sstep(0.4F, 0.44F, b) *
    (1.0F - s_sstep(0.68F, 0.72F, b))
  colour = s_mix_colour(colour, 0xEADCCB, scar)
  if across > 0.05F && across < 0.235F {
    let line = 0.664F + (across - 0.05F) * 0.2F
    let brow = brick_line(s_abs(b - line), 0.017F, 0.03F) *
      (1.0F - s_sstep(0.2F, 0.235F, across))
    colour = s_mix_colour(colour, 0xD8DCE0, brow)
  }
  // the lines of age over the brow
  let lines = brick_line(s_abs(b - 0.76F), 0.003F, 0.007F) +
    brick_line(s_abs(b - 0.795F), 0.003F, 0.007F)
  colour = s_mix_colour(
    colour,
    0xB08A6C,
    lines * 0.5F * (1.0F - s_sstep(0.14F, 0.2F, across)),
  )
  colour
}

///|
// what is printed on Odin: his face; gold bands and a gold boss down the front of his armour
// (three quarters round the torso); a gold buckle
fn rain_odin_print(region : Int32, a : Float, b : Float) -> Int32 {
  let gold = rain_odin_colours().trim
  if region == BRICK_SK_FACE {
    rain_odin_face(a, b)
  } else if region == BRICK_SK_TORSO {
    let band = brick_line(s_abs(b - 0.16F), 0.012F, 0.02F) +
      brick_line(s_abs(b - 0.74F), 0.01F, 0.017F)
    if band > 0.0F {
      s_mix_colour(rain_odin_colours().torso, gold, s_clamp01(band))
    } else if brick_in_ellipse(a, b, 0.75F, 0.47F, 0.05F, 0.13F) {
      gold
    } else {
      -1
    }
  } else if region == BRICK_SK_HIPS {
    let front = s_abs(a - 0.75F)
    if front < 0.03F && s_abs(b - 0.5F) < 0.28F {
      gold
    } else {
      -1
    }
  } else {
    -1
  }
}

///|
fn rain_odin_plan() -> SkinPlan {
  brick_plan(BrickColours::atlas(rain_odin_colours()), rain_odin_print)
}

///|
// Gungnir's tilt through the chapter, the way the page's track of the spear once carried it: at
// rest a hair forward, drawn back over 1860, driven home by 1980, and again for the throw at the
// leaping man
let rain_odin_thrust : Array[(Int32, Float)] = [
  (0, 0.06F),
  (1800, 0.06F),
  (1860, -0.32F),
  (1980, 0.48F),
  (2100, 0.06F),
  (2280, -0.24F),
  (2360, 0.52F),
  (2440, 0.12F),
  (2700, 0.06F),
  (2880, 0.06F),
]

///|
// Odin's placement in his root's frame, at the figure's own size: seated, the spear at rest
fn rain_odin_seat(nod : Float) -> BrickPose {
  brick_pose(
    hip=s_v(0.0F, 0.107F, 0.0F),
    lean=-0.02F + nod * 0.025F,
    head_pitch=0.14F,
    hand_l=s_v(-0.27F, 0.6F, -0.36F),
    hand_r=s_v(0.27F, 0.6F, -0.36F),
    blade_r=s_v(0.0F, 1.0F, 0.0F),
    foot_l=s_v(-0.375F, -0.2F, -0.25F),
    foot_r=s_v(0.375F, -0.2F, -0.25F),
    pole_l=s_v(-0.7F, 0.2F, 0.0F),
    pole_r=s_v(0.7F, 0.2F, 0.0F),
    knee_pole=s_v(0.0F, -0.1F, -1.0F),
  )
}

///|
fn rain_odin_pose(tick : Int32) -> BrickPose {
  let time = Float::from_int(tick)
  let nod = s_sin(time * 6.2831853F / 240.0F)
  let breath = s_sin(time * 6.2831853F / 210.0F)
  let seat = rain_odin_seat(nod)
  seat.hip = s_v(0.0F, 0.107F + breath * 0.004F, 0.0F)
  // drawn back: the chest turns to carry the right shoulder behind it, the spear tilted back
  let back = brick_pose(
    hip=s_v(0.0F, 0.1F, 0.02F),
    lean=0.06F + nod * 0.02F,
    twist=-0.35F,
    head_pitch=0.1F,
    hand_l=seat.hand_l,
    hand_r=s_v(0.32F, 0.62F, -0.14F),
    blade_r=s_v(-0.25F, 0.9F, 0.35F),
    foot_l=seat.foot_l,
    foot_r=seat.foot_r,
    pole_l=seat.pole_l,
    pole_r=seat.pole_r,
    knee_pole=seat.knee_pole,
  )
  // driven home: the chest turns the other way and leans in, the arm goes out with it
  let driven = brick_pose(
    hip=s_v(0.0F, 0.1F, -0.03F),
    lean=-0.2F + nod * 0.02F,
    twist=0.42F,
    head_pitch=0.2F,
    hand_l=seat.hand_l,
    hand_r=s_v(0.22F, 0.64F, -0.58F),
    blade_r=s_v(0.15F, 0.7F, -0.7F),
    foot_l=seat.foot_l,
    foot_r=seat.foot_r,
    pole_l=seat.pole_l,
    pole_r=seat.pole_r,
    knee_pole=seat.knee_pole,
  )
  let thrust = rain_key_at(rain_odin_thrust, tick)
  if thrust < 0.06F {
    brick_mix(back, seat, s_clamp01((thrust + 0.32F) / 0.38F))
  } else {
    brick_mix(seat, driven, s_clamp01((thrust - 0.06F) / 0.42F))
  }
}

///|
fn rain_odin_skeleton(tick : Int32) -> Array[RigBone] {
  brick_world(rain_odin_pose(tick), ODN_SCALE)
}

///|
// where a clip holds its bar, in the figure's frame, from the hand bone's place and turn
fn brick_grip(hand : RigBone, scale : Float) -> Vec3F {
  let along = s_rot_apply(hand.rotation, s_v(0.0F, -1.0F, 0.0F))
  vector_add(hand.position, vector_scale(along, 0.102F * scale))
}

///|
// the whole of Odin on his still skeleton, into a sink with its skin
fn rain_odin_figure(
  sink : MeshSink,
  skin : RigSkin,
  rest : Array[RigBone],
) -> Unit {
  let plan = rain_odin_plan()
  brick_body(sink, skin, rest, plan, ODN_SCALE)
  brick_helmet(sink, skin, rest, plan, ODN_SCALE, BRICK_SK_BOOTS, BRICK_SK_TRIM)
  brick_beard(sink, skin, rest, plan, ODN_SCALE, 0.34F, BRICK_SK_HAIR)
  brick_pauldron(
    sink,
    skin,
    rest,
    plan,
    ODN_SCALE,
    BRICK_B_ARM_L,
    BRICK_B_FORE_L,
    BRICK_SK_BOOTS,
  )
  brick_pauldron(
    sink,
    skin,
    rest,
    plan,
    ODN_SCALE,
    BRICK_B_ARM_R,
    BRICK_B_FORE_R,
    BRICK_SK_BOOTS,
  )
  brick_cape(sink, skin, rest, plan, ODN_SCALE, 0.95F, BRICK_SK_COAT)
}

///|
// Gungnir's shaft, through the clip at the origin and out along +x in the hand's frame
fn rain_odin_gungnir_shaft_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gungnir-shaft",
    fn(sink : MeshSink) {
      let flat = fn(_up : Float, _round : Float) -> (Float, Float) {
        (0.0F, 0.0F)
      }
      brick_round(
        sink,
        s_v(-0.62F, 0.0F, 0.0F),
        s_v(1.42F, 0.0F, 0.0F),
        0.02F,
        0.017F,
        sides=10,
        uv=flat,
      )
      brick_round(
        sink,
        s_v(0.07F, 0.0F, 0.0F),
        s_v(0.1F, 0.0F, 0.0F),
        0.027F,
        0.027F,
        sides=10,
        uv=flat,
      )
    },
    capacity=1024,
  )
}

///|
// its head: a leaf of gold
fn rain_odin_gungnir_head_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-gungnir-head",
    fn(sink : MeshSink) {
      let flat = fn(_up : Float, _round : Float) -> (Float, Float) {
        (0.0F, 0.0F)
      }
      brick_solid(
        sink,
        s_v(1.42F, 0.0F, 0.0F),
        rig_carry(s_v(0.0F, 1.0F, 0.0F), s_v(1.0F, 0.0F, 0.0F)),
        0.52F,
        (0.04F, 0.016F),
        (0.003F, 0.003F),
        fillet=0.006F,
        sides=12,
        power=3,
        rows=5,
        uv=flat,
      )
    },
    capacity=1024,
  )
}

///|
priv struct RainOdinBody {
  root : Int32
  head : Int32
  rein : Vec3F
  spear : Vec3F
  spear_prop : Int32
}

///|
// Odin on the figure's skeleton under the horse: his root on the saddle, the hidden bones where
// his rig places them, his one skinned mesh on them with its atlas, and Gungnir in his right
// clip. Answers where each clip holds what it holds, for the reins
fn rain_odin_bind(
  state : AppState,
  horse : Int32,
  seat : Vec3F,
) -> RainOdinBody {
  let root = rain_root(state, seat, "God_Odin")
  engine_do(state, "parent", [to_js(root), to_js(horse)])
  let rest = rain_odin_skeleton(0)
  let write = fn(sink : MeshSink, skin : RigSkin) -> Unit {
    rain_odin_figure(sink, skin, rest)
  }
  let counting = s_sink_new(32768 * 8, true)
  write(counting, rig_skin_new(BRICK_STILL))
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  let skin = rig_skin_new(BRICK_STILL)
  write(sink, skin)
  let mesh_id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
  let mesh = rain_mesh_part(
    state,
    root,
    mesh_id,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    "God_Odin_Body",
  )
  brick_skin(
    state,
    "rain-odin-skin",
    mesh,
    rain_odin_plan(),
    BrickColours::atlas(rain_odin_colours()),
  )
  s_mat(state, mesh, 0.0F, 0.4F, clearcoat=0.32F)
  engine_do(state, "specular", [to_js(mesh), to_js(0.5F)])
  let bones = brick_bind(
    state,
    root,
    mesh_id,
    skin,
    rain_odin_skeleton,
    RAIN_ODIN_TRACK,
    "God_Odin",
    RAIN_LOOP,
    step=3,
  )
  let hand = bones[BRICK_B_HAND_R]
  let spear = rain_mesh_part(
    state,
    hand,
    rain_odin_gungnir_shaft_mesh(state),
    s_v(0.0F, -0.102F * ODN_SCALE, 0.0F),
    s_v(ODN_SCALE, ODN_SCALE, ODN_SCALE),
    Vec3F::zero(),
    0x2E2420,
    "Prop_Gungnir",
  )
  s_mat(state, spear, 0.2F, 0.5F)
  let head = rain_mesh_part(
    state,
    spear,
    rain_odin_gungnir_head_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xC0913E,
    "Prop_Gungnir_Blade",
  )
  s_mat(state, head, 0.94F, 0.22F, emissive=0.12F)
  RainOdinBody::{
    root,
    head: bones[BRICK_B_HEAD],
    rein: brick_grip(rest[BRICK_B_HAND_L], ODN_SCALE),
    spear: brick_grip(rest[BRICK_B_HAND_R], ODN_SCALE),
    spear_prop: spear,
  }
}
