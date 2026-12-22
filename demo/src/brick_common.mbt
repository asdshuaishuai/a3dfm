///|
// A figure built the way a construction toy's minifigure is, for the page layer: a few solid
// parts, each one piece of plastic on one bone — a block of hips, a wedge of a torso, a
// cylinder for a head with its face printed, legs and arms in two hinged parts, clip hands —
// and the hair, helmets, beards, hoods, cloaks and coats as parts clipped on over them.
// Nothing is sculpted: a part is a rounded box, a cylinder or a swept clip, and a figure reads
// by its silhouette, its proportions and its colour. This file holds what every such figure
// shares: its proportions, the pose a figure is placed in and the skeleton that comes of it,
// the atlas its parts are coloured from, the solid parts every piece is cut of, and the bind
// that hands a figure to the engine. The parts a figure is assembled of are in `brick_parts`.
// The frame is the rig's: standing on y 0 facing -z, its left at -x.

///|
// the joints of the figure, in metres: the ankle a hand over the ground, the knee, the hip
// joints under the block of the hips, and the bones up from the pelvis — the waist, the chest
// and the neck the head turns on
const BRICK_ANKLE : Float = 0.13F

///|
const BRICK_KNEE : Float = 0.45F

///|
const BRICK_HIP : Float = 0.74F

///|
const BRICK_PELVIS : Float = 0.80F

///|
const BRICK_SPINE : Float = 0.12F

///|
const BRICK_CHEST : Float = 0.26F

///|
const BRICK_NECK : Float = 0.24F

///|
const BRICK_SHOULDER_X : Float = 0.335F

///|
const BRICK_SHOULDER_Y : Float = 0.12F

///|
const BRICK_UPPER_ARM : Float = 0.25F

///|
const BRICK_FOREARM : Float = 0.23F

///|
const BRICK_THIGH : Float = 0.29F

///|
const BRICK_SHIN : Float = 0.32F

///|
const BRICK_STANCE : Float = 0.125F

///|
// the slots of the figure's skeleton: 0 the still one, then pelvis, waist, chest, neck and head
// up the middle, an upper arm, a forearm and a hand each side, a thigh, a shin and a foot
const BRICK_STILL : Int32 = 0

///|
const BRICK_B_PELVIS : Int32 = 1

///|
const BRICK_B_SPINE : Int32 = 2

///|
const BRICK_B_CHEST : Int32 = 3

///|
const BRICK_B_HEAD : Int32 = 4

///|
const BRICK_B_ARM_L : Int32 = 5

///|
const BRICK_B_FORE_L : Int32 = 6

///|
const BRICK_B_HAND_L : Int32 = 7

///|
const BRICK_B_ARM_R : Int32 = 8

///|
const BRICK_B_FORE_R : Int32 = 9

///|
const BRICK_B_HAND_R : Int32 = 10

///|
const BRICK_B_THIGH_L : Int32 = 11

///|
const BRICK_B_SHIN_L : Int32 = 12

///|
const BRICK_B_FOOT_L : Int32 = 13

///|
const BRICK_B_THIGH_R : Int32 = 14

///|
const BRICK_B_SHIN_R : Int32 = 15

///|
const BRICK_B_FOOT_R : Int32 = 16

///|
const BRICK_B_BONES : Int32 = 17

///|
// where a figure is placed: the point its pelvis turns about and how the body stands on it
// (yawed, leaning, rolled, twisted at the chest), where the head is turned, and where the two
// hands and the two feet reach to, in the figure's own frame and its own size. The elbows and
// knees bend toward their poles. Each hand's clip opens toward its facing, and each foot stands
// with its own heading and pitch: a foot planted on the road keeps both while the body turns
priv struct BrickPose {
  mut hip : Vec3F
  yaw : Float
  lean : Float
  roll : Float
  twist : Float
  head_yaw : Float
  head_pitch : Float
  head_roll : Float
  hand_l : Vec3F
  hand_r : Vec3F
  face_l : Vec3F
  face_r : Vec3F
  blade_l : Vec3F
  blade_r : Vec3F
  mut foot_l : Vec3F
  mut foot_r : Vec3F
  mut foot_l_yaw : Float
  mut foot_r_yaw : Float
  mut foot_l_pitch : Float
  mut foot_r_pitch : Float
  pole_l : Vec3F
  pole_r : Vec3F
  knee_pole : Vec3F
}

///|
// a foot's heading passed as this takes the body's yaw instead
const BRICK_BODY_YAW : Float = 1000000.0F

///|
fn brick_pose(
  hip~ : Vec3F = s_v(0.0F, BRICK_PELVIS, 0.0F),
  yaw~ : Float = 0.0F,
  lean~ : Float = 0.0F,
  roll~ : Float = 0.0F,
  twist~ : Float = 0.0F,
  head_yaw~ : Float = 0.0F,
  head_pitch~ : Float = 0.0F,
  head_roll~ : Float = 0.0F,
  hand_l~ : Vec3F = s_v(-0.37F, 0.84F, 0.0F),
  hand_r~ : Vec3F = s_v(0.37F, 0.84F, 0.0F),
  face_l~ : Vec3F = s_v(0.0F, 0.0F, -1.0F),
  face_r~ : Vec3F = s_v(0.0F, 0.0F, -1.0F),
  blade_l~ : Vec3F = Vec3F::zero(),
  blade_r~ : Vec3F = Vec3F::zero(),
  foot_l~ : Vec3F = s_v(-BRICK_STANCE, BRICK_ANKLE, 0.0F),
  foot_r~ : Vec3F = s_v(BRICK_STANCE, BRICK_ANKLE, 0.0F),
  foot_l_yaw~ : Float = BRICK_BODY_YAW,
  foot_r_yaw~ : Float = BRICK_BODY_YAW,
  foot_l_pitch~ : Float = 0.0F,
  foot_r_pitch~ : Float = 0.0F,
  pole_l~ : Vec3F = s_v(-0.80F, 1.05F, 0.30F),
  pole_r~ : Vec3F = s_v(0.80F, 1.05F, 0.30F),
  knee_pole~ : Vec3F = s_v(0.0F, BRICK_KNEE, -1.0F),
) -> BrickPose {
  BrickPose::{
    hip,
    yaw,
    lean,
    roll,
    twist,
    head_yaw,
    head_pitch,
    head_roll,
    hand_l,
    hand_r,
    face_l,
    face_r,
    blade_l,
    blade_r,
    foot_l,
    foot_r,
    foot_l_yaw: if foot_l_yaw >= BRICK_BODY_YAW {
      yaw
    } else {
      foot_l_yaw
    },
    foot_r_yaw: if foot_r_yaw >= BRICK_BODY_YAW {
      yaw
    } else {
      foot_r_yaw
    },
    foot_l_pitch,
    foot_r_pitch,
    pole_l,
    pole_r,
    knee_pole,
  }
}

///|
// the way between two placements: every point and every angle straight across
fn brick_mix(a : BrickPose, b : BrickPose, t : Float) -> BrickPose {
  brick_pose(
    hip=s_lerp(a.hip, b.hip, t),
    yaw=a.yaw + (b.yaw - a.yaw) * t,
    lean=a.lean + (b.lean - a.lean) * t,
    roll=a.roll + (b.roll - a.roll) * t,
    twist=a.twist + (b.twist - a.twist) * t,
    head_yaw=a.head_yaw + (b.head_yaw - a.head_yaw) * t,
    head_pitch=a.head_pitch + (b.head_pitch - a.head_pitch) * t,
    head_roll=a.head_roll + (b.head_roll - a.head_roll) * t,
    hand_l=s_lerp(a.hand_l, b.hand_l, t),
    hand_r=s_lerp(a.hand_r, b.hand_r, t),
    face_l=s_lerp(a.face_l, b.face_l, t),
    face_r=s_lerp(a.face_r, b.face_r, t),
    blade_l=s_lerp(a.blade_l, b.blade_l, t),
    blade_r=s_lerp(a.blade_r, b.blade_r, t),
    foot_l=s_lerp(a.foot_l, b.foot_l, t),
    foot_r=s_lerp(a.foot_r, b.foot_r, t),
    foot_l_yaw=a.foot_l_yaw + (b.foot_l_yaw - a.foot_l_yaw) * t,
    foot_r_yaw=a.foot_r_yaw + (b.foot_r_yaw - a.foot_r_yaw) * t,
    foot_l_pitch=a.foot_l_pitch + (b.foot_l_pitch - a.foot_l_pitch) * t,
    foot_r_pitch=a.foot_r_pitch + (b.foot_r_pitch - a.foot_r_pitch) * t,
    pole_l=s_lerp(a.pole_l, b.pole_l, t),
    pole_r=s_lerp(a.pole_r, b.pole_r, t),
    knee_pole=s_lerp(a.knee_pole, b.knee_pole, t),
  )
}

///|
// the skeleton from a placement, in the figure's root's frame: the figure's lengths times
// `scale` (a smaller figure is the same placement at less of it). The pelvis stands at the hip
// and turns with the body, brought down as far as a foot out to the side or ahead of its hip
// joint needs (a leg of bricks is straight at rest, so a stride would otherwise leave its foot
// short of the ground); the waist takes a third of the lean, the chest the rest and the twist;
// the head adds its own turn on top. A hand reaches as far as the arm allows and the elbow
// bends toward its pole; a foot the same with the knee. The hand turns on the forearm until its
// clip opens the way it is told, and the foot stands with its own heading and pitch
fn brick_world(pose : BrickPose, scale : Float) -> Array[RigBone] {
  let bones : Array[RigBone] = []
  for _index in 0..<BRICK_B_BONES {
    bones.push(rig_bone_new())
  }
  let body = s_rot_mul(
    s_rot_mul(s_rot_axis(1, pose.yaw), s_rot_axis(0, pose.lean)),
    s_rot_axis(2, pose.roll),
  )
  let spine = s_rot_mul(body, s_rot_axis(0, pose.lean * 0.35F))
  let chest = s_rot_mul(
    spine,
    s_rot_mul(s_rot_axis(1, pose.twist), s_rot_axis(2, -pose.roll * 0.20F)),
  )
  let head = s_rot_mul(
    chest,
    s_rot_mul(
      s_rot_mul(s_rot_axis(1, pose.head_yaw), s_rot_axis(0, pose.head_pitch)),
      s_rot_axis(2, pose.head_roll),
    ),
  )
  // how far the hip has to come down for a foot to be reached: over the ground the leg covers
  // the height it has left after the distance out to the foot
  let span = (BRICK_THIGH + BRICK_SHIN) * scale
  let mut drop = 0.0F
  for (side, step) in [(-1.0F, pose.foot_l), (1.0F, pose.foot_r)] {
    let joint = vector_add(
      vector_scale(pose.hip, scale),
      s_rot_apply(
        body,
        s_v(
          side * BRICK_STANCE * scale,
          (BRICK_HIP - BRICK_PELVIS) * scale,
          0.0F,
        ),
      ),
    )
    let ankle = vector_scale(step, scale)
    let out = s_v(ankle.x - joint.x, 0.0F, ankle.z - joint.z)
    let reach = span * span - s_dot(out, out)
    let covers = if reach > 0.0F { reach.sqrt() } else { 0.0F }
    let mut over = joint.y - (ankle.y + covers)
    // a crouch, not a sit: a foot further out than that stays short of the ground
    if over > 0.28F * scale {
      over = 0.28F * scale
    }
    if over > drop {
      drop = over
    }
  }
  let pelvis = bones[BRICK_B_PELVIS]
  pelvis.position = s_v(
    pose.hip.x * scale,
    pose.hip.y * scale - drop,
    pose.hip.z * scale,
  )
  pelvis.rotation = body
  let spine_bone = bones[BRICK_B_SPINE]
  spine_bone.position = vector_add(
    pelvis.position,
    s_rot_apply(body, s_v(0.0F, BRICK_SPINE * scale, 0.0F)),
  )
  spine_bone.rotation = spine
  let chest_bone = bones[BRICK_B_CHEST]
  chest_bone.position = vector_add(
    spine_bone.position,
    s_rot_apply(spine, s_v(0.0F, BRICK_CHEST * scale, 0.0F)),
  )
  chest_bone.rotation = chest
  let head_bone = bones[BRICK_B_HEAD]
  head_bone.position = vector_add(
    chest_bone.position,
    s_rot_apply(chest, s_v(0.0F, BRICK_NECK * scale, 0.0F)),
  )
  head_bone.rotation = head
  for
    (side, arm, fore, hand, reach, facing, blade, pole) in [
      (
        -1.0F,
        BRICK_B_ARM_L,
        BRICK_B_FORE_L,
        BRICK_B_HAND_L,
        pose.hand_l,
        pose.face_l,
        pose.blade_l,
        pose.pole_l,
      ),
      (
        1.0F,
        BRICK_B_ARM_R,
        BRICK_B_FORE_R,
        BRICK_B_HAND_R,
        pose.hand_r,
        pose.face_r,
        pose.blade_r,
        pose.pole_r,
      ),
    ] {
    let shoulder = vector_add(
      chest_bone.position,
      s_rot_apply(
        chest,
        s_v(side * BRICK_SHOULDER_X * scale, BRICK_SHOULDER_Y * scale, 0.0F),
      ),
    )
    let authored = vector_scale(reach, scale)
    let span = (BRICK_UPPER_ARM + BRICK_FOREARM) * scale * 0.998F
    let delta = vector_sub(authored, shoulder)
    let distance = rig_length(delta)
    let wrist = if distance > span && distance > 1.0e-6F {
      vector_add(shoulder, vector_scale(delta, span / distance))
    } else {
      authored
    }
    let (elbow, _) = rig_two_bone(
      shoulder,
      wrist,
      BRICK_UPPER_ARM * scale,
      BRICK_FOREARM * scale,
      vector_scale(pole, scale),
    )
    let upper = bones[arm]
    upper.position = shoulder
    upper.rotation = rig_carry(
      s_v(0.0F, -1.0F, 0.0F),
      vector_sub(elbow, shoulder),
    )
    let along = vector_normalize(vector_sub(wrist, elbow))
    let lower = bones[fore]
    lower.position = elbow
    lower.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(wrist, elbow))
    // the turn of the hand on the forearm: the clip opens toward the facing, less whatever part
    // of it lies along the forearm, which a turn about the forearm cannot reach. A blade it is
    // told to point instead names the way: the clip opens so that the bar it holds, which lies
    // across the forearm and the opening, carries the blade that way
    let told = if rig_length(blade) > 1.0e-6F {
      let wanted = vector_sub(blade, vector_scale(along, s_dot(blade, along)))
      vector_normalize(vector_cross(wanted, along))
    } else {
      facing
    }
    let across = vector_sub(told, vector_scale(along, s_dot(told, along)))
    let inside = if rig_length(across) > 1.0e-6F {
      vector_normalize(s_rot_apply(rig_rot_turned(lower.rotation), across))
    } else {
      s_v(0.0F, 0.0F, -1.0F)
    }
    let hand_bone = bones[hand]
    hand_bone.position = wrist
    hand_bone.rotation = s_rot_mul(
      lower.rotation,
      rig_carry(s_v(0.0F, 0.0F, -1.0F), inside),
    )
  }
  for
    (side, thigh, shin, foot, step, heading, pitch) in [
      (
        -1.0F,
        BRICK_B_THIGH_L,
        BRICK_B_SHIN_L,
        BRICK_B_FOOT_L,
        pose.foot_l,
        pose.foot_l_yaw,
        pose.foot_l_pitch,
      ),
      (
        1.0F,
        BRICK_B_THIGH_R,
        BRICK_B_SHIN_R,
        BRICK_B_FOOT_R,
        pose.foot_r,
        pose.foot_r_yaw,
        pose.foot_r_pitch,
      ),
    ] {
    let hip = vector_add(
      pelvis.position,
      s_rot_apply(
        body,
        s_v(
          side * BRICK_STANCE * scale,
          (BRICK_HIP - BRICK_PELVIS) * scale,
          0.0F,
        ),
      ),
    )
    let authored = vector_scale(step, scale)
    let span = (BRICK_THIGH + BRICK_SHIN) * scale * 0.998F
    let delta = vector_sub(authored, hip)
    let distance = rig_length(delta)
    let ankle = if distance > span && distance > 1.0e-6F {
      vector_add(hip, vector_scale(delta, span / distance))
    } else {
      authored
    }
    let (knee, _) = rig_two_bone(
      hip,
      ankle,
      BRICK_THIGH * scale,
      BRICK_SHIN * scale,
      vector_scale(pose.knee_pole, scale),
    )
    let upper = bones[thigh]
    upper.position = hip
    upper.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(knee, hip))
    let lower = bones[shin]
    lower.position = knee
    lower.rotation = rig_carry(s_v(0.0F, -1.0F, 0.0F), vector_sub(ankle, knee))
    let foot_bone = bones[foot]
    foot_bone.position = ankle
    foot_bone.rotation = s_rot_mul(s_rot_axis(1, heading), s_rot_axis(0, pitch))
  }
  bones
}

///|
// the bone above each bone of the full rig: the pelvis under the root, and the legs hung off
// the pelvis (their hip joints are the hips' own, so the legs go where the hips go, as in a
// figure of bricks)
fn brick_parent(slot : Int32) -> Int32 {
  if slot == BRICK_B_PELVIS {
    0
  } else if slot == BRICK_B_SPINE ||
    slot == BRICK_B_THIGH_L ||
    slot == BRICK_B_THIGH_R {
    BRICK_B_PELVIS
  } else if slot == BRICK_B_CHEST {
    BRICK_B_SPINE
  } else if slot == BRICK_B_HEAD ||
    slot == BRICK_B_ARM_L ||
    slot == BRICK_B_ARM_R {
    BRICK_B_CHEST
  } else if slot == BRICK_B_FORE_L {
    BRICK_B_ARM_L
  } else if slot == BRICK_B_FORE_R {
    BRICK_B_ARM_R
  } else if slot == BRICK_B_HAND_L {
    BRICK_B_FORE_L
  } else if slot == BRICK_B_HAND_R {
    BRICK_B_FORE_R
  } else if slot == BRICK_B_SHIN_L {
    BRICK_B_THIGH_L
  } else if slot == BRICK_B_SHIN_R {
    BRICK_B_THIGH_R
  } else {
    slot - 1
  }
}

///|
// what the engine is told of the figure every tick: where the pelvis stands and turns, how
// every other bone turns, and where the joints below the elbows and the knees lie
fn brick_channels() -> Array[RigChannel] {
  let list : Array[RigChannel] = []
  let add = fn(slot : Int32, property : String) -> Unit {
    list.push(RigChannel::{ slot, property, })
  }
  add(BRICK_B_PELVIS, "position")
  add(BRICK_B_PELVIS, "rotation")
  add(BRICK_B_SPINE, "rotation")
  add(BRICK_B_CHEST, "rotation")
  add(BRICK_B_HEAD, "rotation")
  for
    (arm, fore, hand) in [
      (BRICK_B_ARM_L, BRICK_B_FORE_L, BRICK_B_HAND_L),
      (BRICK_B_ARM_R, BRICK_B_FORE_R, BRICK_B_HAND_R),
    ] {
    add(arm, "rotation")
    add(fore, "position")
    add(fore, "rotation")
    add(hand, "position")
    add(hand, "rotation")
  }
  for
    (thigh, shin, foot) in [
      (BRICK_B_THIGH_L, BRICK_B_SHIN_L, BRICK_B_FOOT_L),
      (BRICK_B_THIGH_R, BRICK_B_SHIN_R, BRICK_B_FOOT_R),
    ] {
    add(thigh, "rotation")
    add(shin, "position")
    add(shin, "rotation")
    add(foot, "position")
    add(foot, "rotation")
  }
  list
}

///|
// the names of a figure's bones: its prefix and the part each bone is, the names a page's
// tracks, a test and a shot all reach a bone by
fn brick_labels(prefix : String) -> (Int32) -> String {
  let names = [
    "Pelvis", "Spine", "Chest", "Head", "UpperArm_L", "Forearm_L", "Hand_L", "UpperArm_R",
    "Forearm_R", "Hand_R", "Thigh_L", "Shin_L", "Foot_L", "Thigh_R", "Shin_R", "Foot_R",
  ]
  fn(slot : Int32) -> String { "\{prefix}_\{names[slot - 1]}" }
}

///|
// a figure handed to the engine: the hidden bones spawned in a chain under its root at the
// places its still placement puts them, the skeleton declared, every channel of its closed
// form sampled into a track of its own, a key every `step` ticks with the last tick a loop on
// from the first, and the skin bound. `cut` keeps some of the bones only (default all): each
// then carries the parts above it that have no bone of their own (a hand on its forearm, a
// foot on its shin, the waist on the hips), the skin reads on the kept bones and `channels`
// names what is driven among them; `ids` names the track of every channel in turn (default
// the first track and on). The ids of root and bones are what it answers
fn brick_bind(
  state : AppState,
  root : Int32,
  mesh_id : Int32,
  skin : RigSkin,
  world : (Int32) -> Array[RigBone],
  first_track : Int32,
  prefix : String,
  loop_ticks : Int32,
  step~ : Int32 = 3,
  cut~ : Array[Int32] = [],
  channels~ : Array[RigChannel] = [],
  ids~ : Array[Int32] = [],
) -> Array[Int32] {
  let kept : Array[Int32] = []
  if cut.length() == 0 {
    for slot in 1..<BRICK_B_BONES {
      kept.push(slot)
    }
  } else {
    for slot in cut {
      kept.push(slot)
    }
  }
  // whether a slot of the full rig is a bone of this rig
  let keeps = fn(slot : Int32) -> Bool {
    let mut found = false
    for place in 0..<kept.length() {
      if kept[place] == slot {
        found = true
      }
    }
    found
  }
  // the place in the palette of the bone a slot of the full rig lies on: its own when it is
  // kept, else the nearest kept bone above it, else the root's 0
  let bone_of = fn(slot : Int32) -> Int32 {
    let mut at = slot
    while at > 0 && !keeps(at) {
      at = brick_parent(at)
    }
    let mut found = 0
    for place in 0..<kept.length() {
      if kept[place] == at {
        found = place + 1
      }
    }
    found
  }
  // the slot of the full rig the bone above a slot lies on, 0 for the root
  let above = fn(slot : Int32) -> Int32 {
    let up = bone_of(brick_parent(slot))
    if up == 0 {
      0
    } else {
      kept[up - 1]
    }
  }
  let driven : Array[RigChannel] = []
  for
    channel in (if channels.length() > 0 { channels } else { brick_channels() }) {
    if keeps(channel.slot) {
      driven.push(channel)
    }
  }
  let label = brick_labels(prefix)
  let spec = RigSpec::{
    root,
    mesh_id,
    bones: kept.length() + 1,
    parent: fn(slot : Int32) -> Int32 {
      if slot == 0 {
        0
      } else {
        bone_of(brick_parent(kept[slot - 1]))
      }
    },
    label: fn(slot : Int32) -> String { label(kept[slot - 1]) },
    channels: driven,
    world,
    first_track,
    loop_ticks,
    skin,
  }
  let rest = world(0)
  let bones : Array[JsValue] = [to_js(root)]
  for slot in kept {
    let in_parent = rig_local(rest, slot, above)
    let bone = rest[slot]
    let id = s_spawn(
      state,
      "orb",
      in_parent.position,
      s_v(bone.sx, bone.sy, bone.sz),
      rig_euler(in_parent.rotation),
      0,
      label=label(slot),
    )
    let parent = above(slot)
    engine_do(state, "parent", [
      to_js(id),
      to_js(if parent == 0 { root } else { from_js(bones[bone_of(parent)]) }),
    ])
    engine_do(state, "opacityMode", [to_js(id), to_js("hidden")])
    bones.push(to_js(id))
  }
  rig_declare_skeleton(state, spec, bones)
  let keys : Array[Array[Vec3F]] = []
  for _index in driven {
    keys.push([])
  }
  let mut tick = 0
  while tick <= loop_ticks {
    let posed = world(tick)
    for index in 0..<driven.length() {
      let channel = driven[index]
      keys[index].push(
        rig_channel_value(
          rig_local(posed, channel.slot, above),
          posed[channel.slot],
          channel.property,
        ),
      )
    }
    tick += step
  }
  for index in 0..<driven.length() {
    let channel = driven[index]
    let listed : Array[JsValue] = []
    for key in 0..<keys[index].length() {
      let value = keys[index][key]
      listed.push(
        s_key4(Float::from_int(key * step), value.x, value.y, value.z),
      )
    }
    s_track_keys(
      state,
      if ids.length() > 0 {
        ids[index]
      } else {
        first_track + index
      },
      from_js(bones[bone_of(channel.slot)]),
      channel.property,
      "loop",
      "linear",
      loop_ticks,
      listed,
    )
  }
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(
    config,
    "indices",
    to_js(
      js_array_from(
        skin.indices.map(fn(slot : Int32) -> JsValue {
          to_js(if slot > 0 { bone_of(slot) } else { slot })
        }),
      ),
    ),
  )
  js_set(
    config,
    "weights",
    to_js(
      js_array_from(
        skin.weights.map(fn(value : Float) -> JsValue { to_js(value) }),
      ),
    ),
  )
  ignore(call_engine(state, "skin", [to_js(mesh_id), to_js(config)]))
  bones.map(fn(value : JsValue) -> Int32 { from_js(value) })
}

///|
// the regions of a figure's atlas, in order: the print of the face over the front of the head,
// plain skin, hair, the print over the torso, the hips, the legs, the boots, the arms, the
// hands, the print down a coat and a trim
const BRICK_SK_FACE : Int32 = 0

///|
const BRICK_SK_HEAD : Int32 = 1

///|
const BRICK_SK_HAIR : Int32 = 2

///|
const BRICK_SK_TORSO : Int32 = 3

///|
const BRICK_SK_HIPS : Int32 = 4

///|
const BRICK_SK_LEGS : Int32 = 5

///|
const BRICK_SK_BOOTS : Int32 = 6

///|
const BRICK_SK_ARMS : Int32 = 7

///|
const BRICK_SK_HANDS : Int32 = 8

///|
const BRICK_SK_COAT : Int32 = 9

///|
const BRICK_SK_TRIM : Int32 = 10

///|
// a figure's atlas, 512 by 512: four prints (the face, the torso, the coat and the buckle over
// the hips) each standing clear of the others, and seven plain parts packed together. Every
// region is one colour, `colours[region]`, with the faint weave moulded plastic has; `print`
// draws over a print region at its (a, b) — a half way across, 0 at the bottom — and gives -1
// where it leaves the colour alone. A figure is bound with its albedo alone (`brick_skin`): a
// print is ink on a smooth part, and the roughness is the material's
fn brick_plan(
  colours : Array[Int32],
  print : (Int32, Float, Float) -> Int32,
) -> SkinPlan {
  let rects : Array[(Int32, Int32, Int32, Int32)] = [
    (0, 352, 224, 128),
    (256, 0, 64, 64),
    (320, 0, 64, 64),
    (288, 352, 224, 128),
    (384, 0, 64, 64),
    (448, 0, 64, 64),
    (256, 64, 64, 64),
    (320, 64, 64, 64),
    (384, 64, 64, 64),
    (0, 128, 256, 192),
    (448, 64, 64, 64),
  ]
  SkinPlan::{
    width: 512,
    height: 512,
    inset: 2.0F,
    rects,
    metrics: rects.map(fn(_rect : (Int32, Int32, Int32, Int32)) {
      (0.2F, 0.2F, 0.0F)
    }),
    colour: fn(region : Int32, a : Float, b : Float) -> Int32 {
      let over = print(region, a, b)
      skin_shade(
        if over < 0 {
          colours[region]
        } else {
          over
        },
        1.0F + 0.018F * (s_value_noise(a * 9.0F, b * 9.0F, 8, 911) - 0.5F),
      )
    },
    relief: fn(_region : Int32, _a : Float, _b : Float) -> Float { 0.5F },
    rough: fn(_region : Int32, _a : Float, _b : Float) -> Float { 0.5F },
  }
}

///|
// the texture coordinates of a region of a plan: over a print, `a` rounds the part and `b` runs
// up it; over a plain part one texel in its middle, so that however small the part is drawn its
// colour is its own and not a blur of its neighbours'
fn brick_uv(
  plan : SkinPlan,
  region : Int32,
) -> (Float, Float) -> (Float, Float) {
  let printed = region == BRICK_SK_FACE ||
    region == BRICK_SK_TORSO ||
    region == BRICK_SK_HIPS ||
    region == BRICK_SK_COAT
  fn(up : Float, round : Float) -> (Float, Float) {
    if printed {
      skin_uv(plan, region, round, up)
    } else {
      skin_uv(plan, region, 0.5, 0.5)
    }
  }
}

///|
// the albedo of a figure's atlas: every texel of a region as its painters say, and every texel
// between the regions the plain colour of the region nearest it, so that where a print is drawn
// small and its texels blur together, what blurs into its edge is its own colour
fn brick_albedo(plan : SkinPlan, colours : Array[Int32]) -> JsUint8Array {
  let data = js_u8_array_new(plan.width * plan.height * 4)
  let mut at = 0
  for y in 0..<plan.height {
    for x in 0..<plan.width {
      let mut found = -1
      for region in 0..<plan.rects.length() {
        let (rx, ry, rw, rh) = plan.rects[region]
        if x >= rx && x < rx + rw && y >= ry && y < ry + rh {
          found = region
          break
        }
      }
      let colour = if found >= 0 {
        let (a, b) = skin_local(plan, found, x, y)
        (plan.colour)(found, a, b)
      } else {
        // the nearest region by the distance to its rectangle
        let mut best = 1.0e30F
        let mut nearest = 0
        for region in 0..<plan.rects.length() {
          let (rx, ry, rw, rh) = plan.rects[region]
          let dx = if x < rx {
            Float::from_int(rx - x)
          } else if x >= rx + rw {
            Float::from_int(x - rx - rw + 1)
          } else {
            0.0F
          }
          let dy = if y < ry {
            Float::from_int(ry - y)
          } else if y >= ry + rh {
            Float::from_int(y - ry - rh + 1)
          } else {
            0.0F
          }
          let distance = dx * dx + dy * dy
          if distance < best {
            best = distance
            nearest = region
          }
        }
        colours[nearest]
      }
      u8_set(data, at, colour >> 16)
      u8_set(data, at + 1, colour >> 8)
      u8_set(data, at + 2, colour)
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// what a figure of bricks gives off of its own light, an atlas beside its albedo: black
// everywhere but where `glow` names a colour (an assassin's eyes, in the shadow of its hood)
fn brick_glow(
  plan : SkinPlan,
  glow : (Int32, Float, Float) -> Int32,
) -> JsUint8Array {
  let data = js_u8_array_new(plan.width * plan.height * 4)
  for region in 0..<plan.rects.length() {
    let (rx, ry, rw, rh) = plan.rects[region]
    for y in ry..<(ry + rh) {
      for x in rx..<(rx + rw) {
        let (a, b) = skin_local(plan, region, x, y)
        let colour = glow(region, a, b)
        if colour >= 0 {
          let at = (y * plan.width + x) * 4
          u8_set(data, at, colour >> 16)
          u8_set(data, at + 1, colour >> 8)
          u8_set(data, at + 2, colour)
          u8_set(data, at + 3, 255)
        }
      }
    }
  }
  data
}

///|
// a figure's skin on a mesh: its albedo, and nothing over it — no relief, the roughness the
// material's — and, where `glow` lights a texel, an emissive map of just that
fn brick_skin(
  state : AppState,
  key : String,
  entity : Int32,
  plan : SkinPlan,
  colours : Array[Int32],
  glow~ : (Int32, Float, Float) -> Int32 = fn(
    _region : Int32,
    _a : Float,
    _b : Float,
  ) {
    -1
  },
) -> Unit {
  let albedo = s_upload_bytes_cached(
    state,
    key,
    plan.width,
    plan.height,
    @core.TEXTURE_WRAP_CLAMP,
    fn() { brick_albedo(plan, colours) },
  )
  engine_do(state, "texture", [to_js(entity), to_js(albedo)])
  let lit = brick_glow(plan, glow)
  let mut any = false
  for at in 0..<(plan.width * plan.height * 4) {
    if u8_get(lit, at) > 0 {
      any = true
    }
  }
  if any {
    let emissive = s_upload_bytes_cached(
      state,
      key + "-glow",
      plan.width,
      plan.height,
      @core.TEXTURE_WRAP_CLAMP,
      fn() { brick_glow(plan, glow) },
    )
    engine_do(state, "emissiveTexture", [to_js(entity), to_js(emissive)])
  }
}

///|
// one ring of a rounded rectangle: an ellipse for power 2, a brick with rounded edges for 4
// to 6; `across` and `deep` are its axes and `half` and `depth` its half sizes less `shrink`
fn brick_ring(
  centre : Vec3F,
  across : Vec3F,
  deep : Vec3F,
  half : Float,
  depth : Float,
  shrink : Float,
  sides : Int32,
  power : Int32,
) -> Array[Vec3F] {
  let points : Array[Vec3F] = []
  let a = if half > shrink { half - shrink } else { 0.0F }
  let d = if depth > shrink { depth - shrink } else { 0.0F }
  let ease = 2.0F / Float::from_int(power)
  for j in 0..<sides {
    let theta = 6.2831853F * Float::from_int(j) / Float::from_int(sides)
    let c = s_cos(theta)
    let s = s_sin(theta)
    let ca = (if c < 0.0F { -1.0F } else { 1.0F }) * o_pow(s_abs(c), ease)
    let sa = (if s < 0.0F { -1.0F } else { 1.0F }) * o_pow(s_abs(s), ease)
    points.push(
      vector_add(
        centre,
        vector_add(vector_scale(across, a * ca), vector_scale(deep, d * sa)),
      ),
    )
  }
  points
}

///|
// the rings a solid part is cut at, as the share of the way up each lies and how far in its
// edges are there: a fillet at each capped end (a quarter circle over the first and last of
// `fillet`), then the straight part in `rows` even steps
fn brick_levels(
  height : Float,
  fillet : Float,
  cap_low : Bool,
  cap_high : Bool,
  rows : Int32,
) -> Array[(Float, Float)] {
  let levels : Array[(Float, Float)] = []
  let edge = if fillet * 2.0F < height { fillet } else { height * 0.49F }
  let low = if cap_low { edge } else { 0.0F }
  let high = if cap_high { height - edge } else { height }
  if cap_low {
    for k in 0..<5 {
      let beta = 1.5707963F * Float::from_int(k) / 4.0F
      levels.push(
        (edge * (1.0F - s_cos(beta)) / height, edge * (1.0F - s_sin(beta))),
      )
    }
  }
  for k in 0..<=rows {
    if k > 0 || !cap_low {
      levels.push(
        (
          (low + (high - low) * Float::from_int(k) / Float::from_int(rows)) /
          height,
          0.0F,
        ),
      )
    }
  }
  if cap_high {
    for k in 0..<5 {
      let beta = 1.5707963F * Float::from_int(4 - k) / 4.0F
      levels.push(
        (
          (height - edge * (1.0F - s_cos(beta))) / height,
          edge * (1.0F - s_sin(beta)),
        ),
      )
    }
  }
  levels
}

///|
// a solid part: a rounded rectangle — a cylinder when its two halves are alike — swept from
// `base` up `height` along the frame's y, its half sizes across and deep changing from `low`
// to `high`, its vertical edges rounded by its power and its two ends filleted by `fillet`.
// The frame is the part's place and turn in the figure. `uv` takes the share up the part and
// the share round it
fn brick_solid(
  sink : MeshSink,
  base : Vec3F,
  rot : MeshRot,
  height : Float,
  low : (Float, Float),
  high : (Float, Float),
  fillet~ : Float = 0.02F,
  sides~ : Int32 = 24,
  power~ : Int32 = 5,
  cap_low~ : Bool = true,
  cap_high~ : Bool = true,
  rows~ : Int32 = 1,
  uv~ : (Float, Float) -> (Float, Float),
) -> Unit {
  let up = s_rot_apply(rot, s_v(0.0F, 1.0F, 0.0F))
  let across = s_rot_apply(rot, s_v(1.0F, 0.0F, 0.0F))
  let deep = s_rot_apply(rot, s_v(0.0F, 0.0F, 1.0F))
  let levels = brick_levels(height, fillet, cap_low, cap_high, rows)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let shares : Array[Float] = []
  // each capped end closes on its middle, a fan over the face the fillet leaves
  if cap_low {
    let pole : Array[Vec3F] = []
    for _j in 0..<sides {
      pole.push(base)
    }
    rings.push(pole)
    backs.push(base)
    shares.push(0.0F)
  }
  for (share, shrink) in levels {
    let centre = vector_add(base, vector_scale(up, share * height))
    let (half, depth) = (
      low.0 + (high.0 - low.0) * share,
      low.1 + (high.1 - low.1) * share,
    )
    rings.push(
      brick_ring(centre, across, deep, half, depth, shrink, sides, power),
    )
    backs.push(centre)
    shares.push(share)
  }
  if cap_high {
    let top = vector_add(base, vector_scale(up, height))
    let pole : Array[Vec3F] = []
    for _j in 0..<sides {
      pole.push(top)
    }
    rings.push(pole)
    backs.push(top)
    shares.push(1.0F)
  }
  s_loft(
    sink,
    rings,
    backs,
    true,
    fn(i : Int32, j : Int32) -> (Float, Float) {
      uv(shares[i], Float::from_int(j) / Float::from_int(sides))
    },
    wrap_uv=true,
  )
}

///|
// a limb's part from one joint to the next: round at both ends, so it turns on them without a
// gap, `wide` across where it starts and `narrow` where it ends
fn brick_round(
  sink : MeshSink,
  from : Vec3F,
  to : Vec3F,
  wide : Float,
  narrow : Float,
  sides~ : Int32 = 16,
  uv~ : (Float, Float) -> (Float, Float),
) -> Unit {
  let axis = vector_sub(to, from)
  let length = rig_length(axis)
  let along = vector_scale(axis, 1.0F / length)
  let reference = if s_abs(along.y) < 0.9F {
    s_v(0.0F, 1.0F, 0.0F)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  let across = vector_normalize(
    vector_sub(reference, vector_scale(along, s_dot(reference, along))),
  )
  let deep = vector_normalize(vector_cross(along, across))
  // how far along the axis each ring lies from `from`, and its radius
  let levels : Array[(Float, Float)] = []
  for k in 0..<=4 {
    let beta = 1.5707963F * Float::from_int(k) / 4.0F
    levels.push((-wide * s_cos(beta), wide * s_sin(beta)))
  }
  for k in 1..<4 {
    levels.push(
      (
        length * Float::from_int(k) / 4.0F,
        wide + (narrow - wide) * Float::from_int(k) / 4.0F,
      ),
    )
  }
  for k in 0..<=4 {
    let beta = 1.5707963F * Float::from_int(k) / 4.0F
    levels.push((length + narrow * s_sin(beta), narrow * s_cos(beta)))
  }
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let shares : Array[Float] = []
  for (offset, radius) in levels {
    let centre = vector_add(from, vector_scale(along, offset))
    let ring : Array[Vec3F] = []
    for j in 0..<sides {
      let theta = 6.2831853F * Float::from_int(j) / Float::from_int(sides)
      ring.push(
        vector_add(
          centre,
          vector_add(
            vector_scale(across, radius * s_cos(theta)),
            vector_scale(deep, radius * s_sin(theta)),
          ),
        ),
      )
    }
    rings.push(ring)
    backs.push(centre)
    shares.push((offset + wide) / (length + wide + narrow))
  }
  s_loft(
    sink,
    rings,
    backs,
    true,
    fn(i : Int32, j : Int32) -> (Float, Float) {
      uv(shares[i], Float::from_int(j) / Float::from_int(sides))
    },
    wrap_uv=true,
  )
}

///|
// the hand: a stud down the forearm from the wrist and a clip that closes on a bar across it,
// its opening toward `facing`. It answers the point the bar passes through and the direction
// the bar lies along, for whatever the hand holds
fn brick_hand(
  sink : MeshSink,
  wrist : Vec3F,
  along : Vec3F,
  facing : Vec3F,
  uv~ : (Float, Float) -> (Float, Float),
  stud~ : Float = 0.034F,
  clip~ : Float = 0.060F,
  bar~ : Float = 0.034F,
  sides~ : Int32 = 12,
) -> (Vec3F, Vec3F) {
  let across = vector_normalize(vector_cross(along, facing))
  let reach = 0.050F
  brick_round(
    sink,
    wrist,
    vector_add(wrist, vector_scale(along, reach + clip * 0.25F)),
    stud,
    stud,
    sides~,
    uv~,
  )
  let centre = vector_add(wrist, vector_scale(along, reach + clip))
  let points : Array[Vec3F] = []
  let radii : Array[Float] = []
  let steps = 18
  for k in 0..<=steps {
    // from a quarter past the forearm, round the back of the clip and the side away from the
    // opening, to a quarter short of it on the other side
    let psi = 2.1817F + 4.7124F * Float::from_int(k) / Float::from_int(steps)
    points.push(
      vector_add(
        centre,
        vector_add(
          vector_scale(along, clip * s_cos(psi)),
          vector_scale(facing, clip * s_sin(psi)),
        ),
      ),
    )
    radii.push(if k == 0 || k == steps { 0.0F } else { bar })
  }
  s_hose(sink, points, radii, sides, fn(i : Int32, j : Int32) {
    uv(
      Float::from_int(i) / Float::from_int(steps),
      Float::from_int(j) / Float::from_int(sides),
    )
  })
  (centre, across)
}

///|
// whether a point of a print lies within an ellipse of it
fn brick_in_ellipse(
  a : Float,
  b : Float,
  centre_a : Float,
  centre_b : Float,
  half_a : Float,
  half_b : Float,
) -> Bool {
  let x = (a - centre_a) / half_a
  let y = (b - centre_b) / half_b
  x * x + y * y <= 1.0F
}

///|
// the share of an ellipse's edge a point of a print lies within, whole inside and gone by
// `soft` beyond it
fn brick_ellipse(
  a : Float,
  b : Float,
  centre_a : Float,
  centre_b : Float,
  half_a : Float,
  half_b : Float,
  soft : Float,
) -> Float {
  let x = (a - centre_a) / half_a
  let y = (b - centre_b) / half_b
  1.0F - s_sstep(1.0F, 1.0F + soft, (x * x + y * y).sqrt())
}

///|
// a line of a print through a band: whole within `thin` of its centre and gone by `wide`
fn brick_line(distance : Float, thin : Float, wide : Float) -> Float {
  1.0F - s_sstep(thin, wide, distance)
}

///|
// a foot put down on the ground: the tick it lands, which foot (-1 the left, 1 the right), where
// its ankle lands in its figure's root's frame at that tick (an ankle's height over the ground:
// a lower point is out of the leg's reach, and the foot then hangs short of it and slides), and
// how many ticks the step takes to get there
priv struct BrickStep {
  tick : Int32
  side : Int32
  at : Vec3F
  swing : Int32
}

///|
// a placement with its feet planted step by step instead of carried with its root, changed in
// place. A foot that has landed stays on its point of the ground while the root moves over it
// (`root_at`, turned by `yaw_at`), keeping the heading it landed with, until its next step: then,
// over the step's `swing` ticks, it leaves off its heel and comes down on the other heel's toe.
// Before a foot's first step it stands where the placement at tick 0 puts it. A toe is turned
// out by a twelfth of a turn. Between the ticks of a span in `air` the feet are the placement's
// own, as in a leap
fn brick_planted(
  pose : BrickPose,
  tick : Int32,
  pose_at : (Int32) -> BrickPose,
  root_at : (Int32) -> Vec3F,
  yaw_at : (Int32) -> Float,
  steps : Array[BrickStep],
  air : Array[(Int32, Int32)],
) -> Unit {
  for (from, to) in air {
    if tick > from && tick < to {
      return
    }
  }
  let back = s_rot_axis(1, -yaw_at(tick))
  let here = root_at(tick)
  for side in [-1, 1] {
    // where the foot stands in the world, how it is headed and how it is pitched: at first
    // where the placement at tick 0 puts it
    let start = if side < 0 { pose.foot_l } else { pose.foot_r }
    let mut point = vector_add(
      root_at(0),
      s_rot_apply(s_rot_axis(1, yaw_at(0)), start),
    )
    let mut heading = yaw_at(0) + pose_at(0).yaw - Float::from_int(side) * 0.21F
    let mut pitch = 0.0F
    let out = fn(at : Int32, place : Vec3F) -> Vec3F {
      vector_add(root_at(at), s_rot_apply(s_rot_axis(1, yaw_at(at)), place))
    }
    let aimed = fn(at : Int32) -> Float {
      yaw_at(at) + pose_at(at).yaw - Float::from_int(side) * 0.21F
    }
    for step in steps {
      if step.side != side {
        continue
      }
      if step.tick <= tick {
        point = out(step.tick, step.at)
        heading = aimed(step.tick)
      } else {
        let lift = step.tick - step.swing
        if tick >= lift {
          let u = Float::from_int(tick - lift) / Float::from_int(step.swing)
          let along = s_smooth(u)
          point = vector_add(
            s_lerp(point, out(step.tick, step.at), along),
            s_v(0.0F, 0.11F * 4.0F * u * (1.0F - u), 0.0F),
          )
          heading = heading + (aimed(step.tick) - heading) * along
          pitch = if u < 0.5F {
            -0.55F * s_sin(3.1415927F * u / 0.5F)
          } else {
            0.34F * s_sin(3.1415927F * (u - 0.5F) / 0.5F)
          }
        }
        break
      }
    }
    let place = s_rot_apply(back, vector_sub(point, here))
    if side < 0 {
      pose.foot_l = place
      pose.foot_l_yaw = heading - yaw_at(tick)
      pose.foot_l_pitch = pitch
    } else {
      pose.foot_r = place
      pose.foot_r_yaw = heading - yaw_at(tick)
      pose.foot_r_pitch = pitch
    }
  }
}

///|
// the figure settling as its feet come down: the hip sinks a little under each landing and
// comes back, and leans a hand's width toward the foot that has just landed
fn brick_settle(
  pose : BrickPose,
  tick : Int32,
  steps : Array[BrickStep],
) -> Unit {
  let time = Float::from_int(tick)
  for step in steps {
    let under = s_bump(time, Float::from_int(step.tick + 7), 16.0F)
    pose.hip = s_v(
      pose.hip.x + Float::from_int(step.side) * 0.022F * under,
      pose.hip.y - 0.014F * under,
      pose.hip.z,
    )
  }
}
