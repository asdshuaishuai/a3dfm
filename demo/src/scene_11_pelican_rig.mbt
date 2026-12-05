///|
// The pelican on the engine's skeleton. The page writes the mesh once, in its
// tick-0 pose, and binds it to hidden bone entities; from then on the pose is
// time structure: every bone rides tracks whose keys are the closed-form pose
// at each tick of the loop, so the engine renders any tick without the page,
// and a seek is just another tick. The mesh is never written again.

///|
// A bone is an entity, and a chapter holds 64: with the chapter's own 42, the
// twenty-one here leave one. So every part has the fewest bones that keep its
// look, and what they cost is written down piece by piece in
// `pel_rig_weights`: what one rigid bone cannot follow of a closed form is
// where the next bone would go.

///|
// the skin's slots, in order. Slot 0 is the bird itself, the still one: what
// is bound to it (the fingers round the handlebar) stays where the bike is
const PEL_B_STILL : Int32 = 0

///|
const PEL_B_BODY : Int32 = 1

///|
const PEL_B_HEAD : Int32 = 2

///|
const PEL_B_JAW : Int32 = 3

///|
const PEL_B_TAIL : Int32 = 4

///|
// three bones down the neck: on the rings its spline's second and third
// control points lie, and on the thirteenth ring, where the tube turns after
// the head less than the head itself does. The tube is shared between the
// body, these and the head
const PEL_B_NECK_A : Int32 = 5

///|
const PEL_B_NECK_B : Int32 = 6

///|
const PEL_B_NECK_C : Int32 = 7

///|
const PEL_NECK_RING_A : Int32 = 5

///|
const PEL_NECK_RING_B : Int32 = 10

///|
const PEL_NECK_RING_C : Int32 = 13

///|
// an upper lid is one rigid shell turned about the line from corner to corner
const PEL_B_LID_R : Int32 = 8

///|
const PEL_B_LID_L : Int32 = 9

///|
const PEL_B_THIGH_R : Int32 = 10

///|
const PEL_B_SHIN_R : Int32 = 11

///|
const PEL_B_FOOT_R : Int32 = 12

///|
const PEL_B_THIGH_L : Int32 = 13

///|
const PEL_B_SHIN_L : Int32 = 14

///|
const PEL_B_FOOT_L : Int32 = 15

///|
// each tail of the neckerchief turns on three bones, at the first, the middle
// and the last third of its twelve stations
const PEL_B_SCARF : Int32 = 16

///|
const PEL_BONES : Int32 = 22

///|
// the first track id the skeleton takes, above every id the chapter already uses
const PEL_RIG_TRACK : Int32 = 55

///|
// where the fan of the tail turns, in the body's rest frame: the middle of
// the arc its nine roots lie on
const PEL_TAIL_X : Float = -0.583F

///|
const PEL_TAIL_Y : Float = 1.40F

///|
priv struct PelBone {
  mut position : Vec3F
  mut rotation : MeshRot
  sx : Float
  mut sy : Float
  sz : Float
}

///|
priv struct PelRig {
  mesh_id : Int32
  vertices : Int32
  starts : Array[Int32]
}

///|
fn pel_bone_new() -> PelBone {
  PelBone::{
    position: Vec3F::zero(),
    rotation: s_rot_identity(),
    sx: 1.0F,
    sy: 1.0F,
    sz: 1.0F,
  }
}

///|
// a rotation about an arbitrary unit axis, Rodrigues' form, as the columns of
// the matrix that carries the axes to their turned places
fn pel_rot_unit(axis : Vec3F, angle : Float) -> MeshRot {
  let c0 = pel_rot_vec(axis, s_v(1.0F, 0.0F, 0.0F), angle)
  let c1 = pel_rot_vec(axis, s_v(0.0F, 1.0F, 0.0F), angle)
  let c2 = pel_rot_vec(axis, s_v(0.0F, 0.0F, 1.0F), angle)
  MeshRot::{
    ax: c0.x,
    ay: c1.x,
    az: c2.x,
    bx: c0.y,
    by: c1.y,
    bz: c2.y,
    cx: c0.z,
    cy: c1.y,
    cz: c2.z,
  }
}

///|
// the transpose of a rotation, which is its inverse
fn pel_rot_turned(r : MeshRot) -> MeshRot {
  MeshRot::{
    ax: r.ax,
    ay: r.bx,
    az: r.cx,
    bx: r.ay,
    by: r.by,
    bz: r.cy,
    cx: r.az,
    cy: r.bz,
    cz: r.cz,
  }
}

///|
// three orthogonal directions as the rotation that carries the axes to them
fn pel_rot_frame(x : Vec3F, y : Vec3F, z : Vec3F) -> MeshRot {
  MeshRot::{
    ax: x.x,
    ay: y.x,
    az: z.x,
    bx: x.y,
    by: y.y,
    bz: z.y,
    cx: x.z,
    cy: y.z,
    cz: z.z,
  }
}

///|
fn pel_asin(value : Float) -> Float {
  Float::from_double(@math.asin(value.to_double()))
}

///|
// the angles the engine turns an entity by, Z then X then Y, for a rotation
// the page holds as a matrix
fn pel_euler(r : MeshRot) -> Vec3F {
  let mut sine = -r.bz
  if sine > 1.0F {
    sine = 1.0F
  } else if sine < -1.0F {
    sine = -1.0F
  }
  s_v(pel_asin(sine), pel_atan2(r.az, r.cz), pel_atan2(r.bx, r.by))
}

///|
// the direction the lids turn about, in the head's own frame: level with the
// eye's axis, from corner to corner
fn pel_lid_axis(side : Float) -> Vec3F {
  let axis = s_v(PEL_EYE_AXIS_X, PEL_EYE_AXIS_Y, PEL_EYE_AXIS_Z * side)
  let up = vector_normalize(
    vector_sub(s_v(0.0F, 1.0F, 0.0F), vector_scale(axis, axis.y)),
  )
  vector_normalize(vector_cross(up, axis))
}

///|
// the frame of one tail of the neckerchief at point `j`: along, across and
// through the cloth, as the ribbon is built
fn pel_scarf_bone_frame(
  points : Array[Vec3F],
  ribbon_a : Array[Vec3F],
  ribbon_b : Array[Vec3F],
  clock : PelScarf,
  which : Int32,
  j : Int32,
) -> MeshRot {
  let s = Float::from_int(j) / 11.0F
  let across = pel_scarf_across(
    ribbon_a,
    ribbon_b,
    j,
    pel_scarf_twist(clock, which, s),
  )
  let thick = pel_scarf_thick(points, across, j)
  let before = points[if j > 0 { j - 1 } else { 0 }]
  let after = points[if j < 11 { j + 1 } else { 11 }]
  pel_rot_frame(vector_normalize(vector_sub(after, before)), across, thick)
}

///|
// the neck's frame at a ring as a rotation: across, round and along the spline
fn pel_neck_frame(neck : PelNeck, ring : Int32) -> MeshRot {
  let across = neck.axis_a[ring]
  let round = neck.axis_b[ring]
  pel_rot_frame(across, round, vector_normalize(vector_cross(across, round)))
}

///|
// the head's centre in the tick-0 pose, where a bone that carries the head
// rigidly is bound
let pel_head_bind : Vec3F = pel_bird_pose(0).head_rest

///|
// the frames the neck bones turn from, in the tick-0 pose
let pel_neck_rest : Array[MeshRot] = {
  let neck = pel_neck_frames(pel_bird_pose(0))
  [
    pel_neck_frame(neck, PEL_NECK_RING_A),
    pel_neck_frame(neck, PEL_NECK_RING_B),
    pel_neck_frame(neck, PEL_NECK_RING_C),
  ]
}

///|
// the stations each bone of a scarf tail stands at, and the frames the tails
// turn from, in the tick-0 pose
let pel_scarf_station : Array[Int32] = [1, 5, 9]

///|
let pel_scarf_rest : Array[MeshRot] = {
  let pose = pel_bird_pose(0)
  let neck = pel_neck_frames(pose)
  let knot = pel_scarf_knot(neck)
  let back = vector_scale(neck.axis_a[4], -1.0F)
  let start = vector_add(knot, vector_scale(back, 0.012F))
  let clock = pel_scarf_clock(pose)
  let frames : Array[MeshRot] = []
  for which in 0..<2 {
    let points = pel_scarf_points(clock, start, which)
    let (ribbon_a, ribbon_b) = s_frames(points, s_v(0.0F, 1.0F, 0.0F))
    for station in pel_scarf_station {
      frames.push(
        pel_scarf_bone_frame(points, ribbon_a, ribbon_b, clock, which, station),
      )
    }
  }
  frames
}

///|
// every bone's place and turn in the world at a tick: the same closed-form
// pose the mesh is written from, so at tick 0 every bone is where it was bound
fn pel_rig_world(tick : Int32) -> Array[PelBone] {
  let bones : Array[PelBone] = []
  for _index in 0..<PEL_BONES {
    bones.push(pel_bone_new())
  }
  let pose = pel_bird_pose(tick)
  let neck = pel_neck_frames(pose)
  // the body turns about the hips and rides the twice-per-revolution lift
  let body = bones[PEL_B_BODY]
  body.position = s_v(-0.12F, 1.03F + pose.lift, 0.0F)
  body.rotation = pose.body
  // the head turns about its own centre, which rides on the body and breathes
  // a little. The mesh is written round the centre it has at that tick, so a
  // bone that has to carry it rigidly stands where the centre it had at tick 0
  // has been carried to
  let head = bones[PEL_B_HEAD]
  head.position = vector_add(
    pel_pose_place(pose, pose.head_rest),
    s_rot_apply(pose.head, vector_sub(pel_head_bind, pose.head_rest)),
  )
  head.rotation = pose.head
  // the lower jaw is the front of the pouch: it swings down about the beak's
  // root, and the bag stretches from the same root, so the bone carries the
  // stretch as its scale
  let pitch = pel_atan2(-0.0998F, 0.9950F)
  let jaw = bones[PEL_B_JAW]
  jaw.position = pel_pose_head(pose, s_v(0.552F, 2.030F, 0.0F))
  jaw.rotation = s_rot_mul(pose.head, s_rot_axis(2, pitch - 0.5F * pose.jaw))
  jaw.sy = pose.pouch
  // the tail wags about the root of its fan
  let tail = bones[PEL_B_TAIL]
  tail.position = pel_pose_place(pose, s_v(PEL_TAIL_X, PEL_TAIL_Y, 0.0F))
  tail.rotation = s_rot_mul(pose.body, s_rot_axis(1, pose.tail_yaw))
  // three bones stand on the neck's fifth, tenth and thirteenth rings and
  // turn with the frames the spline gives them there
  for
    (slot, ring) in [
      (PEL_B_NECK_A, PEL_NECK_RING_A),
      (PEL_B_NECK_B, PEL_NECK_RING_B),
      (PEL_B_NECK_C, PEL_NECK_RING_C),
    ] {
    let bone = bones[slot]
    bone.position = neck.spine[ring]
    bone.rotation = s_rot_mul(
      pel_neck_frame(neck, ring),
      pel_rot_turned(pel_neck_rest[slot - PEL_B_NECK_A]),
    )
  }
  // the upper lids: a shell each, turned about the line from corner to corner
  for side in [1.0F, -1.0F] {
    let eye = pel_bird_eye_frame(pose, side)
    let lid = bones[if side > 0.0F { PEL_B_LID_R } else { PEL_B_LID_L }]
    lid.position = eye.centre
    lid.rotation = s_rot_mul(
      pose.head,
      pel_rot_unit(pel_lid_axis(side), PEL_EYE_SWEEP * pose.lid),
    )
  }
  // the legs from the inverse kinematics: the hips stay where they are, the
  // foot goes where the ankle goes and stays level, rolling a little
  for side in [1.0F, -1.0F] {
    let phase = if side > 0.0F { 0.0F } else { 3.1415927F }
    let phi = -12.566371F * pose.time / 180.0F + phase
    let (thigh, shin) = pel_leg_angles(phi)
    let right = side > 0.0F
    let thigh_bone = bones[if right { PEL_B_THIGH_R } else { PEL_B_THIGH_L }]
    thigh_bone.position = s_v(-0.14F, 1.0F, 0.11F * side)
    thigh_bone.rotation = s_rot_axis(2, thigh)
    let knee = s_v(
      -0.14F + 0.46F * s_sin(thigh),
      1.0F - 0.46F * s_cos(thigh),
      0.11F * side,
    )
    let shin_bone = bones[if right { PEL_B_SHIN_R } else { PEL_B_SHIN_L }]
    shin_bone.position = knee
    shin_bone.rotation = s_rot_axis(2, shin)
    // the foot turns about the hub the web is laid out round, a little in
    // front of and below the ankle
    let foot = bones[if right { PEL_B_FOOT_R } else { PEL_B_FOOT_L }]
    foot.position = s_v(
      knee.x + 0.44F * s_sin(shin) + 0.012F,
      knee.y - 0.44F * s_cos(shin) - 0.032F,
      0.125F * side,
    )
    foot.rotation = s_rot_axis(2, 0.04F * s_sin(phi - 0.6F) - 0.02F)
  }
  // the two tails of the neckerchief stream from the knot in the world's own
  // axes: each bone turns from the frame its station had at tick 0
  let knot = pel_scarf_knot(neck)
  let back = vector_scale(neck.axis_a[4], -1.0F)
  let start = vector_add(knot, vector_scale(back, 0.012F))
  let clock = pel_scarf_clock(pose)
  for which in 0..<2 {
    let points = pel_scarf_points(clock, start, which)
    let (ribbon_a, ribbon_b) = s_frames(points, s_v(0.0F, 1.0F, 0.0F))
    for k in 0..<3 {
      let station = pel_scarf_station[k]
      let bone = bones[PEL_B_SCARF + which * 3 + k]
      bone.position = points[station]
      bone.rotation = s_rot_mul(
        pel_scarf_bone_frame(points, ribbon_a, ribbon_b, clock, which, station),
        pel_rot_turned(pel_scarf_rest[which * 3 + k]),
      )
    }
  }
  bones
}

///|
// the slot each bone hangs under: 0 is the bird itself. What turns with the
// body or the head is its child, so one track carries a bone's own motion
// alone; the legs, the neck bones and the neckerchief are placed in the
// world's own axes
fn pel_bone_parent(slot : Int32) -> Int32 {
  if slot == PEL_B_BODY ||
    slot == PEL_B_NECK_A ||
    slot == PEL_B_NECK_B ||
    slot == PEL_B_NECK_C ||
    slot == PEL_B_THIGH_R ||
    slot == PEL_B_THIGH_L ||
    slot == PEL_B_FOOT_R ||
    slot == PEL_B_FOOT_L ||
    slot >= PEL_B_SCARF {
    0
  } else if slot == PEL_B_HEAD || slot == PEL_B_TAIL {
    PEL_B_BODY
  } else if slot == PEL_B_JAW || slot == PEL_B_LID_R || slot == PEL_B_LID_L {
    PEL_B_HEAD
  } else {
    slot - 1
  }
}

///|
priv struct PelLocal {
  position : Vec3F
  rotation : MeshRot
}

///|
// a bone's pose in its parent's frame, the way the engine takes a child's
fn pel_rig_local(world : Array[PelBone], slot : Int32) -> PelLocal {
  let bone = world[slot]
  let parent = world[pel_bone_parent(slot)]
  let offset = vector_sub(bone.position, parent.position)
  let scaled = s_v(
    offset.x / parent.sx,
    offset.y / parent.sy,
    offset.z / parent.sz,
  )
  let turned = s_rot_apply(pel_rot_turned(parent.rotation), scaled)
  PelLocal::{
    position: turned,
    rotation: s_rot_mul(pel_rot_turned(parent.rotation), bone.rotation),
  }
}

///|
fn pel_bone_label(slot : Int32) -> String {
  let names = [
    "pelican-body", "pelican-head", "pelican-jaw", "pelican-tail", "pelican-neck-a",
    "pelican-neck-b", "pelican-neck-c", "pelican-lid-r", "pelican-lid-l", "pelican-thigh-r",
    "pelican-shin-r", "pelican-foot-r", "pelican-thigh-l", "pelican-shin-l", "pelican-foot-l",
    "pelican-scarf-a-0", "pelican-scarf-a-1", "pelican-scarf-a-2", "pelican-scarf-b-0",
    "pelican-scarf-b-1", "pelican-scarf-b-2",
  ]
  names[slot - 1]
}

///|
// what the skeleton tells the engine every tick: a bone's place, its turn or
// its stretch. A track a tick of the loop carries the pose exactly where the
// engine evaluates, on integer ticks
priv struct PelChannel {
  slot : Int32
  property : String
}

///|
fn pel_rig_channels() -> Array[PelChannel] {
  let list : Array[PelChannel] = []
  let add = fn(slot : Int32, property : String) -> Unit {
    list.push(PelChannel::{ slot, property, })
  }
  add(PEL_B_BODY, "position")
  add(PEL_B_BODY, "rotation")
  add(PEL_B_HEAD, "position")
  add(PEL_B_HEAD, "rotation")
  add(PEL_B_JAW, "rotation")
  add(PEL_B_JAW, "scale")
  add(PEL_B_TAIL, "rotation")
  for
    slot in [PEL_B_NECK_A, PEL_B_NECK_B, PEL_B_NECK_C, PEL_B_LID_R, PEL_B_LID_L] {
    if slot < PEL_B_LID_R {
      add(slot, "position")
    }
    add(slot, "rotation")
  }
  for base in [PEL_B_THIGH_R, PEL_B_THIGH_L] {
    add(base, "rotation")
    add(base + 1, "rotation")
    add(base + 2, "position")
    add(base + 2, "rotation")
  }
  for slot in PEL_B_SCARF..<PEL_BONES {
    add(slot, "position")
    add(slot, "rotation")
  }
  list
}

///|
// the value one channel reads off a bone's pose in its parent's frame
fn pel_channel_value(
  in_parent : PelLocal,
  bone : PelBone,
  property : String,
) -> Vec3F {
  if property == "position" {
    in_parent.position
  } else if property == "rotation" {
    pel_euler(in_parent.rotation)
  } else {
    s_v(bone.sx, bone.sy, bone.sz)
  }
}

///|
// Uploads the bird once, in its tick-0 pose, and keeps where each piece of the
// vertex order begins
fn pel_rig_build(state : AppState) -> PelRig {
  let counting = s_sink_new(9000 * 8, true)
  let starts : Array[Int32] = []
  pel_bird_walk(counting, 0, fn(_piece : Int32, start : Int32) -> Unit {
    starts.push(start)
  })
  let mesh_id = s_sink_upload(state, "pelican-bird", fn(
    sink : MeshSink,
  ) -> Unit {
    pel_bird_write(sink, 0)
  })
  PelRig::{ mesh_id, vertices: counting.cursor / 8, starts, }
}

///|
// Binds the bird to its skeleton: the bones as hidden entities in a chain,
// their tracks over the whole loop, and the skin
fn pel_rig_bind(state : AppState, rig : PelRig, bird : Int32) -> Unit {
  let world = pel_rig_world(0)
  let bones : Array[JsValue] = [to_js(bird)]
  for slot in 1..<PEL_BONES {
    let in_parent = pel_rig_local(world, slot)
    let bone = world[slot]
    let id = s_spawn(
      state,
      "orb",
      in_parent.position,
      s_v(bone.sx, bone.sy, bone.sz),
      pel_euler(in_parent.rotation),
      0,
      label=pel_bone_label(slot),
    )
    let parent = pel_bone_parent(slot)
    engine_do(state, "parent", [
      to_js(id),
      to_js(if parent == 0 { bird } else { from_js(bones[parent]) }),
    ])
    engine_do(state, "opacityMode", [to_js(id), to_js("hidden")])
    bones.push(to_js(id))
  }
  // every channel's keys over the loop, the last tick a loop on from the first
  let channels = pel_rig_channels()
  let keys : Array[Array[Vec3F]] = []
  for _index in channels {
    keys.push([])
  }
  for tick in 0..<=PEL_LOOP {
    let posed = pel_rig_world(tick)
    for index in 0..<channels.length() {
      let channel = channels[index]
      keys[index].push(
        pel_channel_value(
          pel_rig_local(posed, channel.slot),
          posed[channel.slot],
          channel.property,
        ),
      )
    }
  }
  for index in 0..<channels.length() {
    let channel = channels[index]
    let listed : Array[JsValue] = []
    for tick in 0..<=PEL_LOOP {
      let value = keys[index][tick]
      listed.push(s_key4(Float::from_int(tick), value.x, value.y, value.z))
    }
    s_track_keys(
      state,
      PEL_RIG_TRACK + index,
      from_js(bones[channel.slot]),
      channel.property,
      "loop",
      "linear",
      PEL_LOOP,
      listed,
    )
  }
  // the skin: every vertex's bones and their shares
  let (indices, weights) = pel_rig_weights(rig.starts)
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(
    config,
    "indices",
    to_js(
      js_array_from(indices.map(fn(value : Int32) -> JsValue { to_js(value) })),
    ),
  )
  js_set(
    config,
    "weights",
    to_js(
      js_array_from(weights.map(fn(value : Float) -> JsValue { to_js(value) })),
    ),
  )
  ignore(call_engine(state, "skin", [to_js(rig.mesh_id), to_js(config)]))
}

///|
// every vertex's bones and shares: four slots a vertex, the still bird the
// one a zero share names. A vertex on one bone is written before the next
// piece begins, in the order the mesh is written
fn pel_rig_weights(starts : Array[Int32]) -> (Array[Int32], Array[Float]) {
  let indices : Array[Int32] = []
  let weights : Array[Float] = []
  let put = fn(
    one : Int32,
    share : Float,
    other : Int32,
    rest : Float,
  ) -> Unit {
    indices.push(one)
    indices.push(other)
    indices.push(PEL_B_STILL)
    indices.push(PEL_B_STILL)
    weights.push(share)
    weights.push(rest)
    weights.push(0.0F)
    weights.push(0.0F)
  }
  let one = fn(slot : Int32) -> Unit { put(slot, 1.0F, PEL_B_STILL, 0.0F) }
  // over `count` vertices, `value` saying which bones the vertex at `at` takes
  let run = fn(count : Int32, value : (Int32) -> Unit) -> Unit {
    for at in 0..<count {
      value(at)
    }
  }
  let piece = fn(which : Int32) -> Int32 { starts[which + 1] - starts[which] }
  // the body, the feathers and the arm: one bone each
  run(piece(0), fn(_at : Int32) -> Unit { one(PEL_B_BODY) })
  // the neck follows the head more the further it is from the chest: 16 rings
  // of 18, shared between the body, the three neck bones and the head, a ring
  // between its two nearest of them. Its first ring is the body's and its
  // last two are under the skin of the head
  run(piece(1), fn(at : Int32) -> Unit {
    let ring = at / 18
    if ring <= PEL_NECK_RING_A {
      let share = Float::from_int(ring) / 5.0F
      put(PEL_B_BODY, 1.0F - share, PEL_B_NECK_A, share)
    } else if ring <= PEL_NECK_RING_B {
      let share = Float::from_int(ring - PEL_NECK_RING_A) / 5.0F
      put(PEL_B_NECK_A, 1.0F - share, PEL_B_NECK_B, share)
    } else if ring <= PEL_NECK_RING_C {
      let share = Float::from_int(ring - PEL_NECK_RING_B) / 3.0F
      put(PEL_B_NECK_B, 1.0F - share, PEL_B_NECK_C, share)
    } else {
      let share = Float::from_int(ring - PEL_NECK_RING_C) / 2.0F
      put(PEL_B_NECK_C, 1.0F - share, PEL_B_HEAD, share)
    }
  })
  run(piece(2) + piece(3), fn(_at : Int32) -> Unit { one(PEL_B_HEAD) })
  for (which, lid) in [(4, PEL_B_LID_R), (5, PEL_B_LID_L)] {
    // the eyeball (126 vertices) and the lower lid (77) stay with the head;
    // the upper lid's shell (77) turns on its own bone
    run(piece(which), fn(at : Int32) -> Unit {
      if at < 203 {
        one(PEL_B_HEAD)
      } else {
        one(lid)
      }
    })
  }
  run(piece(6), fn(_at : Int32) -> Unit { one(PEL_B_HEAD) })
  // the bag is 33 rings of 13 and the floor of the mouth 33 of 3: the front
  // of the bag swings with the jaw and stretches after it, the throat end
  // stays. The floor's two edges are the bag's lips and swing with them; its
  // middle column is the beak's lower edge and never moves
  run(piece(7), fn(at : Int32) -> Unit {
    let (ring, column) = if at < 429 {
      (at / 13, at % 13)
    } else {
      ((at - 429) / 3, (at - 429) % 3)
    }
    if at >= 429 && column == 1 {
      one(PEL_B_HEAD)
    } else {
      let swing = s_sstep(0.12F, 0.4F, Float::from_int(ring) / 32.0F)
      put(PEL_B_JAW, swing, PEL_B_HEAD, 1.0F - swing)
    }
  })
  // the band and the knot sit on the neck's fourth ring and follow it; each
  // tail is 12 stations of 4 on three bones standing at the first, the middle
  // and the last third, a station next to a joint blending its two bones
  run(piece(8), fn(at : Int32) -> Unit {
    if at < 222 {
      put(PEL_B_BODY, 0.2F, PEL_B_NECK_A, 0.8F)
    } else {
      let which = (at - 222) / 48
      let station = (at - 222) % 48 / 4
      let first = PEL_B_SCARF + which * 3
      if station < 3 {
        one(first)
      } else if station == 3 {
        put(first, 0.5F, first + 1, 0.5F)
      } else if station < 7 {
        one(first + 1)
      } else if station == 7 {
        put(first + 1, 0.5F, first + 2, 0.5F)
      } else {
        one(first + 2)
      }
    }
  })
  // nine feathers of five stations of three: each roots on the body and wags at its tip
  run(piece(9), fn(at : Int32) -> Unit {
    let out = Float::from_int(at % 15 / 3) / 4.0F
    put(PEL_B_BODY, 1.0F - out, PEL_B_TAIL, out)
  })
  // a wing and its leg, the right pair then the left. The feathers and the
  // arm turn with the body and the fingers round the handlebar stay with the
  // bike. Of a leg the thigh tube (72 vertices) is the thigh's; below the knee
  // the ball and the shin's tube (60 each) follow the shin; the ankle's tube
  // (24) is laid out in the world's own axes like the webbed foot (34), so
  // both stay on the foot's bone
  for
    (wing, leg, thigh, shin, foot) in [
      (10, 11, PEL_B_THIGH_R, PEL_B_SHIN_R, PEL_B_FOOT_R),
      (12, 13, PEL_B_THIGH_L, PEL_B_SHIN_L, PEL_B_FOOT_L),
    ] {
    run(488, fn(_at : Int32) -> Unit { one(PEL_B_BODY) })
    run(piece(wing) - 488, fn(_at : Int32) -> Unit { one(PEL_B_STILL) })
    run(72, fn(_at : Int32) -> Unit { one(thigh) })
    run(120, fn(_at : Int32) -> Unit { one(shin) })
    run(piece(leg) - 192, fn(_at : Int32) -> Unit { one(foot) })
  }
  (indices, weights)
}
