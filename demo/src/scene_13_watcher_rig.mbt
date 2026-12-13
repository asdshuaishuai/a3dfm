///|
// a child's pose from its parent's: it sits where the rest pose has it, carried
// by the parent's turn, and adds a turn of its own
fn watcher_fork(
  world : Array[RigBone],
  slot : Int32,
  rest : Array[Vec3F],
  turn : MeshRot,
) -> Unit {
  let above = world[watcher_parent(slot)]
  world[slot].position = vector_add(
    above.position,
    s_rot_apply(
      above.rotation,
      vector_sub(rest[slot], rest[watcher_parent(slot)]),
    ),
  )
  world[slot].rotation = s_rot_mul(above.rotation, turn)
}

///|
// a limb solved between its root and where it reaches: the joint lies toward
// `pole`, and each bone turns from the direction the rest pose gives it to the
// direction it has now, so the rest pose is the pose unchanged
fn watcher_reach(
  world : Array[RigBone],
  rest : Array[Vec3F],
  root : Int32,
  joint : Int32,
  end : Int32,
  target : Vec3F,
  pole : Vec3F,
) -> Unit {
  let (found, _) = rig_two_bone(
    world[root].position,
    target,
    rig_length(vector_sub(rest[joint], rest[root])),
    rig_length(vector_sub(rest[end], rest[joint])),
    pole,
  )
  world[joint].position = found
  world[end].position = target
  world[joint].rotation = s_rot_mul(
    rig_carry(
      vector_sub(rest[joint], rest[root]),
      vector_sub(found, world[root].position),
    ),
    world[root].rotation,
  )
  world[end].rotation = s_rot_mul(
    rig_carry(vector_sub(rest[end], rest[joint]), vector_sub(target, found)),
    world[joint].rotation,
  )
}

///|
// The pose at a tick, every bone's place and turn in the figure's frame. The
// weight shifts from one leg to the other once a loop with the feet planted,
// the chest breathes, the head looks up and along the sky, the left hand
// rises toward a star in the first half of the loop, the right hand carries
// the lantern, and the skirt and the hair follow a beat late
fn watcher_pose(tick : Int32) -> Array[RigBone] {
  let rest = watcher_rest()
  let world : Array[RigBone] = []
  for slot in 0..<W_BONES {
    let bone = rig_bone_new()
    bone.position = rest[slot]
    world.push(bone)
  }
  let wave = 6.2831853F * Float::from_int(tick) / Float::from_int(W_LOOP)
  let sway = s_sin(wave)
  let breathe = s_sin(3.0F * wave)
  let pelvis = world[W_PELVIS]
  pelvis.position = Vec3F::{
    x: 0.014F * sway,
    y: 0.9F - 0.004F * (1.0F - s_cos(2.0F * wave)),
    z: 0.0F,
  }
  pelvis.rotation = s_rot_mul(
    s_rot_axis(2, 0.03F * sway),
    s_rot_axis(1, 0.05F * s_sin(wave - 0.4F)),
  )
  watcher_fork(world, W_SPINE, rest, s_rot_axis(0, 0.012F * breathe))
  watcher_fork(
    world,
    W_CHEST,
    rest,
    s_rot_mul(
      s_rot_axis(0, 0.014F * s_sin(3.0F * wave + 0.7F)),
      s_rot_axis(1, -0.04F * s_sin(wave - 0.4F)),
    ),
  )
  watcher_fork(world, W_NECK, rest, s_rot_axis(0, -0.02F))
  // the watcher looks up along the sky: a slow scan that turns back
  let nod = -(0.17F + 0.07F * s_sin(2.0F * wave + 0.3F))
  let scan = 0.36F * s_sin(wave - 0.6F)
  watcher_fork(
    world,
    W_HEAD,
    rest,
    s_rot_mul(
      s_rot_mul(s_rot_axis(0, nod), s_rot_axis(1, scan)),
      s_rot_axis(2, 0.05F * s_sin(wave + 0.9F)),
    ),
  )
  // the legs: the hips ride on the pelvis, the feet stay where they are
  for leg in [(W_HIP_L, W_KNEE_L, W_ANKLE_L), (W_HIP_R, W_KNEE_R, W_ANKLE_R)] {
    let (hip, knee, ankle) = leg
    watcher_fork(world, hip, rest, s_rot_identity())
    watcher_reach(
      world,
      rest,
      hip,
      knee,
      ankle,
      rest[ankle],
      vector_add(world[hip].position, s_v(0.0F, 0.0F, 1.0F)),
    )
    // the boot stays flat on the floor whatever the shin does
    world[ankle].rotation = s_rot_identity()
  }
  // the arms: the left hand rises toward the sky in the first half of the
  // loop, the right one hangs with the lantern and swings a little
  for
    side in [
      (W_SHOULDER_L, W_ELBOW_L, W_HAND_L, 1.0F),
      (W_SHOULDER_R, W_ELBOW_R, W_HAND_R, -1.0F),
    ] {
    let (shoulder, elbow, hand, sign) = side
    watcher_fork(world, shoulder, rest, s_rot_identity())
    let carried = vector_add(rest[hand], Vec3F::{
      x: 0.013F * sway + sign * 0.004F * s_sin(2.0F * wave + 1.0F),
      y: 0.0F,
      z: 0.009F * s_sin(2.0F * wave + 1.0F),
    })
    let lift = s_smooth(s_clamp01(s_sin(wave) * 1.7F))
    let target = if sign > 0.0F {
      s_lerp(carried, Vec3F::{ x: 0.3F, y: 1.5F, z: 0.14F, }, lift)
    } else {
      carried
    }
    watcher_reach(
      world,
      rest,
      shoulder,
      elbow,
      hand,
      target,
      vector_add(world[shoulder].position, s_v(sign * 0.5F, -0.2F, -0.6F)),
    )
  }
  // the skirt swings against the hips a beat late, the hair against the head
  watcher_fork(
    world,
    W_SKIRT_F,
    rest,
    s_rot_mul(
      s_rot_axis(0, 0.05F * s_sin(wave - 1.3F)),
      s_rot_axis(2, -0.04F * sway),
    ),
  )
  watcher_fork(
    world,
    W_SKIRT_L,
    rest,
    s_rot_mul(
      s_rot_axis(2, 0.07F * s_sin(wave - 1.4F)),
      s_rot_axis(0, 0.03F * s_sin(wave - 1.3F)),
    ),
  )
  watcher_fork(
    world,
    W_SKIRT_R,
    rest,
    s_rot_mul(
      s_rot_axis(2, -0.07F * s_sin(wave - 1.4F)),
      s_rot_axis(0, 0.03F * s_sin(wave - 1.3F)),
    ),
  )
  watcher_fork(
    world,
    W_HAIR,
    rest,
    s_rot_mul(
      s_rot_axis(0, 0.02F + 0.035F * s_sin(3.0F * wave - 1.6F)),
      s_rot_axis(1, -0.3F * scan),
    ),
  )
  watcher_fork(world, W_HAIR_L, rest, s_rot_axis(2, 0.03F * s_sin(wave - 1.1F)))
  watcher_fork(
    world,
    W_HAIR_R,
    rest,
    s_rot_axis(2, -0.03F * s_sin(wave - 1.1F)),
  )
  watcher_fork(
    world,
    W_HAIR_END,
    rest,
    s_rot_mul(
      s_rot_axis(0, 0.045F * s_sin(3.0F * wave - 2.4F)),
      s_rot_axis(1, -0.25F * scan),
    ),
  )
  world
}

///|
// the skeleton's tracks: a bone's turn each, and the pelvis's place
fn watcher_channels() -> Array[RigChannel] {
  let channels : Array[RigChannel] = []
  for slot in 1..<W_BONES {
    channels.push(RigChannel::{ slot, property: "rotation", })
  }
  channels.push(RigChannel::{ slot: W_PELVIS, property: "position", })
  channels
}

///|
// the ids the skeleton's tracks take: the bones from 1, then the camera, its
// target, the lantern's light and the blink. A track replaces whatever holds its
// id: the blink sat on the camera target's 31 and was replaced before it played
const W_RIG_TRACK : Int32 = 1

///|
const W_CAMERA_TRACK : Int32 = 30

///|
const W_CAMERA_TARGET_TRACK : Int32 = 31

///|
const W_BLINK_TRACK : Int32 = 33

///|
const W_LANTERN_TRACK : Int32 = 32

///|
// one mesh of the figure on the skeleton: its bones, and the shares its
// vertices were given
fn watcher_skin_call(
  state : AppState,
  mesh_id : Int32,
  entity : Int32,
  base : Int32,
  skin : RigSkin,
) -> Unit {
  let bones : Array[JsValue] = [to_js(entity)]
  for slot in 1..<W_BONES {
    bones.push(to_js(base + slot))
  }
  let indices : Array[JsValue] = []
  for value in skin.indices {
    indices.push(to_js(value))
  }
  let weights : Array[JsValue] = []
  for value in skin.weights {
    weights.push(to_js(value))
  }
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(config, "indices", to_js(js_array_from(indices)))
  js_set(config, "weights", to_js(js_array_from(weights)))
  ignore(call_engine(state, "skin", [to_js(mesh_id), to_js(config)]))
}

///|
// the blink: the face is drawn twice in the atlas, a sheet's 3/8 apart, and
// the head's texture moves from one to the other for four ticks at a time.
// The move takes one tick, so no frame is drawn between the two faces
fn watcher_blink_keys() -> Array[JsValue] {
  let keys : Array[JsValue] = []
  let shut = 0.375F
  keys.push(s_key4(0.0F, 0.0F, 0.0F, 0.0F))
  for at in [130, 395, 610, 860] {
    let tick = Float::from_int(at)
    keys.push(s_key4(tick, 0.0F, 0.0F, 0.0F))
    keys.push(s_key4(tick + 1.0F, 0.0F, shut, 0.0F))
    keys.push(s_key4(tick + 5.0F, 0.0F, shut, 0.0F))
    keys.push(s_key4(tick + 6.0F, 0.0F, 0.0F, 0.0F))
  }
  keys.push(s_key4(Float::from_int(W_LOOP), 0.0F, 0.0F, 0.0F))
  keys
}
