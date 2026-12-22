///|
// The shadow assassins as figures of bricks (`brick_common`), twenty of one mould: a black
// figure in a pointed hood with pale eyes printed where the face would be, on a rig of eleven
// of the figure's bones (the hips, the chest, the head, an upper arm and a forearm each side, a
// thigh and a shin each side: a hand lies on its forearm and a foot on its shin), and a short
// steel blade in its right clip. One mesh in twenty copies, each on its own bones, all reading
// one atlas.

///|
// how far up its face an assassin's eyes sit
const RAIN_SHADOW_EYE : Float = 0.26

///|
// the colours of an assassin's parts: near-black throughout, the hood blacker than the limbs,
// the steel of its blade the one thing in them that takes a light
fn rain_shadow_colours() -> BrickColours {
  BrickColours::{
    skin: 0x1A1E26,
    hair: 0x0C0F14,
    torso: 0x12161D,
    hips: 0x0E1116,
    legs: 0x101318,
    boots: 0x0A0C10,
    arms: 0x12161D,
    hands: 0x0A0C10,
    coat: 0x0C0F14,
    trim: 0x5A6678,
  }
}

///|
// the face under the hood: no features but two pale eyes, wide apart, that hold a light of
// their own. The hood's edge stands 0.19 over the neck and the head is 0.43 tall, so the eyes
// sit low, a quarter of the way up
fn rain_shadow_face(a : Float, b : Float) -> Int32 {
  let skin = rain_shadow_colours().skin
  let mut colour = skin
  for side in [-1.0F, 1.0F] {
    let eye = brick_ellipse(
      a,
      b,
      0.5F + side * 0.16F,
      RAIN_SHADOW_EYE,
      0.05F,
      0.034F,
      0.25,
    )
    colour = s_mix_colour(colour, 0x9FE8F0, eye)
    if rain_shadow_core(a, b, side) {
      colour = 0xE4FBFF
    }
  }
  colour
}

///|
// the lit core of one eye, where the face is
fn rain_shadow_core(a : Float, b : Float, side : Float) -> Bool {
  brick_in_ellipse(a, b, 0.5F + side * 0.16F, RAIN_SHADOW_EYE, 0.03F, 0.02F)
}

///|
// what an assassin gives off of its own light: the cores of its two eyes, and nothing else —
// in the shadow of the hood they are the only thing on it that reads
fn rain_shadow_glow(region : Int32, a : Float, b : Float) -> Int32 {
  if region == BRICK_SK_FACE &&
    (rain_shadow_core(a, b, -1.0F) || rain_shadow_core(a, b, 1.0F)) {
    0xE4FBFF
  } else {
    -1
  }
}

///|
fn rain_shadow_plan() -> SkinPlan {
  brick_plan(BrickColours::atlas(rain_shadow_colours()), fn(
    region : Int32,
    a : Float,
    b : Float,
  ) -> Int32 {
    if region == BRICK_SK_FACE {
      rain_shadow_face(a, b)
    } else {
      -1
    }
  })
}

///|
// an assassin standing at rest, the placement its mesh is written on and its bones are bound
// in: the figure's own stance, the blade in its right clip reversed, lying back along its side
fn rain_shadow_stand() -> BrickPose {
  brick_pose(blade_r=s_v(0.0F, 0.0F, 1.0F))
}

///|
// the assassin's figure on that still skeleton, into a sink with its skin: the body of bricks,
// the hood over the head — pointed, coming down round the face to the chin and low at the back
// of the neck — and the blade through its clip
fn rain_shadow_figure(sink : MeshSink, skin : RigSkin) -> Unit {
  let rest = brick_world(rain_shadow_stand(), 1.0F)
  let plan = rain_shadow_plan()
  // seen from across the road in the rain: its round parts cut with two fifths of the sides, half
  // the figure's vertices and so of the frame's geometry for twenty of them
  brick_body(sink, skin, rest, plan, 1.0F, detail=0.4F)
  brick_wear(
    sink,
    skin,
    rest,
    plan,
    1.0F,
    BrickWear::{
      front: 0.19,
      side: 0.1,
      back: 0.035,
      top: 0.16,
      lean: 0.1,
      off: 0.05,
      teeth: 0,
      tooth: 0.0,
      grooves: 5,
      groove: 0.008,
    },
    BRICK_SK_HAIR,
    detail=0.5,
  )
  // the blade: a bar through the clip and a short steel blade out along its bar, both on the
  // hand's bone
  let hand = rest[BRICK_B_HAND_R]
  let along = s_rot_apply(hand.rotation, s_v(0.0F, -1.0F, 0.0F))
  let across = s_rot_apply(hand.rotation, s_v(1.0F, 0.0F, 0.0F))
  let grip = vector_add(hand.position, vector_scale(along, 0.11F))
  let turn = s_rot_mul(
    hand.rotation,
    rig_carry(s_v(0.0F, 1.0F, 0.0F), s_v(1.0F, 0.0F, 0.0F)),
  )
  let steel = brick_uv(plan, BRICK_SK_TRIM)
  let from = sink.cursor / 8
  brick_round(
    sink,
    vector_add(grip, vector_scale(across, -0.04F)),
    vector_add(grip, vector_scale(across, 0.1F)),
    0.019F,
    0.019F,
    sides=10,
    uv=steel,
  )
  brick_solid(
    sink,
    vector_add(grip, vector_scale(across, 0.09F)),
    turn,
    0.6F,
    (0.036F, 0.01F),
    (0.006F, 0.004F),
    fillet=0.004F,
    sides=10,
    power=3,
    rows=3,
    uv=steel,
  )
  skin.run(sink.cursor / 8 - from, fn(_at : Int32) { skin.one(BRICK_B_HAND_R) })
}

///|
// the body's geometry once: every assassin uploads the same vertices and binds its own skeleton
fn rain_shadow_body_geometry() -> (JsFloat32Array, JsArray, RigSkin) {
  let counting = s_sink_new(16384 * 8, true)
  rain_shadow_figure(counting, rig_skin_new(BRICK_STILL))
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  let skin = rig_skin_new(BRICK_STILL)
  rain_shadow_figure(sink, skin)
  (data, js_array_from(counting.indices), skin)
}

///|
// the eleven bones an assassin keeps of the figure's seventeen
let rain_shadow_bones : Array[Int32] = [
  BRICK_B_PELVIS,
  BRICK_B_CHEST,
  BRICK_B_HEAD,
  BRICK_B_ARM_L,
  BRICK_B_FORE_L,
  BRICK_B_ARM_R,
  BRICK_B_FORE_R,
  BRICK_B_THIGH_L,
  BRICK_B_SHIN_L,
  BRICK_B_THIGH_R,
  BRICK_B_SHIN_R,
]

///|
// what is driven on them: where the hips stand and how everything turns (the joints below the
// elbows and the knees keep their lengths, so they need no place of their own)
let rain_shadow_channels : Array[RigChannel] = [
  RigChannel::{ slot: BRICK_B_PELVIS, property: "position", },
  RigChannel::{ slot: BRICK_B_PELVIS, property: "rotation", },
  RigChannel::{ slot: BRICK_B_CHEST, property: "rotation", },
  RigChannel::{ slot: BRICK_B_HEAD, property: "rotation", },
  RigChannel::{ slot: BRICK_B_ARM_L, property: "rotation", },
  RigChannel::{ slot: BRICK_B_FORE_L, property: "rotation", },
  RigChannel::{ slot: BRICK_B_ARM_R, property: "rotation", },
  RigChannel::{ slot: BRICK_B_FORE_R, property: "rotation", },
  RigChannel::{ slot: BRICK_B_THIGH_L, property: "rotation", },
  RigChannel::{ slot: BRICK_B_SHIN_L, property: "rotation", },
  RigChannel::{ slot: BRICK_B_THIGH_R, property: "rotation", },
  RigChannel::{ slot: BRICK_B_SHIN_R, property: "rotation", },
]
