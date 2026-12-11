///|
// A skeleton for the page layer, knowing no scene: bones as hidden entities in
// a chain, a closed-form pose baked into tracks with a key a tick, the weights
// that bind one mesh to them, and a two-link limb's joint. A scene says where
// every bone stands at a tick and which vertices follow which bone; this file
// hands that to the engine in the one order every chapter shares.

///|
// a bone's place and turn in the world at a tick, with the stretch it carries
priv struct RigBone {
  mut position : Vec3F
  mut rotation : MeshRot
  sx : Float
  mut sy : Float
  sz : Float
}

///|
fn rig_bone_new() -> RigBone {
  RigBone::{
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
fn rig_rot_unit(axis : Vec3F, angle : Float) -> MeshRot {
  let c0 = s_rot_about_axis(axis, s_v(1.0F, 0.0F, 0.0F), angle)
  let c1 = s_rot_about_axis(axis, s_v(0.0F, 1.0F, 0.0F), angle)
  let c2 = s_rot_about_axis(axis, s_v(0.0F, 0.0F, 1.0F), angle)
  MeshRot::{
    ax: c0.x,
    ay: c1.x,
    az: c2.x,
    bx: c0.y,
    by: c1.y,
    bz: c2.y,
    cx: c0.z,
    cy: c1.z,
    cz: c2.z,
  }
}

///|
// the transpose of a rotation, which is its inverse
fn rig_rot_turned(r : MeshRot) -> MeshRot {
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
fn rig_rot_frame(x : Vec3F, y : Vec3F, z : Vec3F) -> MeshRot {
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
// the angles the engine turns an entity by, Z then X then Y, for a rotation
// the page holds as a matrix
fn rig_euler(r : MeshRot) -> Vec3F {
  let mut sine = -r.bz
  if sine > 1.0F {
    sine = 1.0F
  } else if sine < -1.0F {
    sine = -1.0F
  }
  s_v(s_asin(sine), s_atan2(r.az, r.cz), s_atan2(r.bx, r.by))
}

///|
// the joint of a two-link limb reaching from `root` for `target`: the first
// link `upper` long and the second `lower`. The joint lies in the plane of the
// reach and of `pole`, a point it bends toward. A target out of reach
// straightens the limb, and the second answer says whether it was reached
fn rig_two_bone(
  root : Vec3F,
  target : Vec3F,
  upper : Float,
  lower : Float,
  pole : Vec3F,
) -> (Vec3F, Bool) {
  let reach = vector_sub(target, root)
  let mut direction = reach
  if rig_length(reach) < 1.0e-6F {
    direction = s_v(0.0F, -1.0F, 0.0F)
  }
  let along_reach = vector_normalize(direction)
  let mut distance = rig_length(reach)
  let shortest = (upper - lower).abs() + 1.0e-4F
  let reached = distance <= upper + lower && distance >= shortest
  if distance > upper + lower {
    distance = upper + lower - 1.0e-4F
  } else if distance < shortest {
    distance = shortest
  }
  let along = (upper * upper - lower * lower + distance * distance) /
    (2.0F * distance)
  let mut squared = upper * upper - along * along
  if squared < 0.0F {
    squared = 0.0F
  }
  let toward = vector_sub(pole, root)
  let mut sideways = vector_sub(
    toward,
    vector_scale(along_reach, s_dot(toward, along_reach)),
  )
  if rig_length(sideways) < 1.0e-6F {
    // the pole on the line of the reach: any direction across it
    sideways = vector_cross(along_reach, s_v(0.0F, 0.0F, 1.0F))
    if rig_length(sideways) < 1.0e-6F {
      sideways = vector_cross(along_reach, s_v(1.0F, 0.0F, 0.0F))
    }
  }
  let across = vector_normalize(sideways)
  (
    vector_add(
      vector_add(root, vector_scale(along_reach, along)),
      vector_scale(across, squared.sqrt()),
    ),
    reached,
  )
}

///|
fn rig_length(v : Vec3F) -> Float {
  (v.x * v.x + v.y * v.y + v.z * v.z).sqrt()
}

///|
// the rotation that carries the direction `from` to the direction `to`: the
// shortest turn, about their cross product. Neither has to be unit, since the
// axis is scaled to one and the angle is taken from a sine and a cosine that
// carry a length alike. Vectors one way turn nothing. A vector turned clean
// round has no shortest way, so it goes half way about the world axis it lies
// least along: a turn about itself would leave it where it was
fn rig_carry(from : Vec3F, to : Vec3F) -> MeshRot {
  let start = vector_normalize(from)
  let axis = vector_cross(start, to)
  let sine = rig_length(axis)
  let cosine = s_dot(start, to)
  if sine < 1.0e-6F {
    if cosine > 0.0F {
      s_rot_identity()
    } else {
      let across = if s_abs(start.x) < 0.9F {
        s_v(1.0F, 0.0F, 0.0F)
      } else if s_abs(start.y) < 0.9F {
        s_v(0.0F, 1.0F, 0.0F)
      } else {
        s_v(0.0F, 0.0F, 1.0F)
      }
      rig_rot_unit(vector_normalize(vector_cross(start, across)), 3.1415927F)
    }
  } else {
    rig_rot_unit(vector_scale(axis, 1.0F / sine), s_atan2(sine, cosine))
  }
}

///|
// a bone's pose in its parent's frame, the way the engine takes a child
priv struct RigLocal {
  position : Vec3F
  rotation : MeshRot
}

///|
// slot 0 is the still one, the mesh's own entity: every bone with that parent
// hangs off it
fn rig_local(
  world : Array[RigBone],
  slot : Int32,
  parent : (Int32) -> Int32,
) -> RigLocal {
  let bone = world[slot]
  let above = world[parent(slot)]
  let offset = vector_sub(bone.position, above.position)
  let scaled = s_v(
    offset.x / above.sx,
    offset.y / above.sy,
    offset.z / above.sz,
  )
  let turned = s_rot_apply(rig_rot_turned(above.rotation), scaled)
  RigLocal::{
    position: turned,
    rotation: s_rot_mul(rig_rot_turned(above.rotation), bone.rotation),
  }
}

///|
// what the skeleton tells the engine every tick: a bone's place, its turn or
// its stretch. A track a tick of the loop carries the pose exactly where the
// engine evaluates, on integer ticks
priv struct RigChannel {
  slot : Int32
  property : String
}

///|
// the value one channel reads off a bone's pose in its parent's frame
fn rig_channel_value(
  in_parent : RigLocal,
  bone : RigBone,
  property : String,
) -> Vec3F {
  if property == "position" {
    in_parent.position
  } else if property == "rotation" {
    rig_euler(in_parent.rotation)
  } else {
    s_v(bone.sx, bone.sy, bone.sz)
  }
}

///|
// a skin as it is filled: four slots a vertex and the share of each. A slot
// named with no share carries nothing, so `still`, the one every vertex that
// moves with nobody names, costs nothing
priv struct RigSkin {
  still : Int32
  indices : Array[Int32]
  weights : Array[Float]
}

///|
fn rig_skin_new(still : Int32) -> RigSkin {
  RigSkin::{ still, indices: [], weights: [], }
}

///|
// the vertices of a run of `count`, in the order the mesh is written
fn RigSkin::run(
  _self : RigSkin,
  count : Int32,
  value : (Int32) -> Unit,
) -> Unit {
  for at in 0..<count {
    value(at)
  }
}

///|
fn RigSkin::one(self : RigSkin, slot : Int32) -> Unit {
  self.indices.push(slot)
  self.indices.push(self.still)
  self.indices.push(self.still)
  self.indices.push(self.still)
  self.weights.push(1.0F)
  self.weights.push(0.0F)
  self.weights.push(0.0F)
  self.weights.push(0.0F)
}

///|
// a vertex between two bones: `share` of the first, the rest of the other
fn RigSkin::share(
  self : RigSkin,
  first : Int32,
  share : Float,
  second : Int32,
) -> Unit {
  self.indices.push(first)
  self.indices.push(second)
  self.indices.push(self.still)
  self.indices.push(self.still)
  self.weights.push(share)
  self.weights.push(1.0F - share)
  self.weights.push(0.0F)
  self.weights.push(0.0F)
}

///|
// what a scene hands the rig: the mesh's own entity as slot 0, how many slots
// there are, each bone's parent and label, the channels the engine is told,
// the closed-form pose, the first track id the skeleton takes and the skin
priv struct RigSpec {
  root : Int32
  mesh_id : Int32
  bones : Int32
  parent : (Int32) -> Int32
  label : (Int32) -> String
  channels : Array[RigChannel]
  world : (Int32) -> Array[RigBone]
  first_track : Int32
  loop_ticks : Int32
  skin : RigSkin
}

///|
// the page's rig as the engine's typed skeleton: bones, parents and labels,
// no joint limits yet. The declaration is authoring input and stays out of
// every hash, so declaring it changes no frame; it makes skeletonReport and
// the later bind switch possible without moving the page's own weights.
fn rig_declare_skeleton(
  state : AppState,
  spec : RigSpec,
  bones : Array[JsValue],
) -> Unit {
  let entries : Array[JsValue] = []
  for slot in 0..<bones.length() {
    let entry = js_object_new()
    js_set(entry, "id", bones[slot])
    let parent_slot = if slot == 0 { 0 } else { (spec.parent)(slot) }
    js_set(
      entry,
      "parent",
      if slot == 0 {
        to_js(0)
      } else if parent_slot == 0 {
        to_js(spec.root)
      } else {
        bones[parent_slot]
      },
    )
    js_set(
      entry,
      "name",
      to_js(if slot == 0 { "root" } else { (spec.label)(slot) }),
    )
    js_set(entry, "part", to_js("other"))
    entries.push(to_js(entry))
  }
  let config = js_object_new()
  js_set(config, "target", to_js(spec.root))
  js_set(config, "bones", to_js(js_array_from(entries)))
  ignore(call_engine(state, "skeleton", [to_js(config)]))
}

///|
// Binds a mesh to its skeleton: the bones as hidden entities in a chain, a
// track a channel with a key over the whole loop, and the skin
fn rig_bind(state : AppState, spec : RigSpec) -> Unit {
  let world = (spec.world)(0)
  let bones : Array[JsValue] = [to_js(spec.root)]
  for slot in 1..<spec.bones {
    let in_parent = rig_local(world, slot, spec.parent)
    let bone = world[slot]
    let id = s_spawn(
      state,
      "orb",
      in_parent.position,
      s_v(bone.sx, bone.sy, bone.sz),
      rig_euler(in_parent.rotation),
      0,
      label=(spec.label)(slot),
    )
    let parent = (spec.parent)(slot)
    engine_do(state, "parent", [
      to_js(id),
      to_js(if parent == 0 { spec.root } else { from_js(bones[parent]) }),
    ])
    engine_do(state, "opacityMode", [to_js(id), to_js("hidden")])
    bones.push(to_js(id))
  }
  rig_declare_skeleton(state, spec, bones)
  // every channel's keys over the loop, the last tick a loop on from the first
  let keys : Array[Array[Vec3F]] = []
  for _index in spec.channels {
    keys.push([])
  }
  for tick in 0..<=spec.loop_ticks {
    let posed = (spec.world)(tick)
    for index in 0..<spec.channels.length() {
      let channel = spec.channels[index]
      keys[index].push(
        rig_channel_value(
          rig_local(posed, channel.slot, spec.parent),
          posed[channel.slot],
          channel.property,
        ),
      )
    }
  }
  for index in 0..<spec.channels.length() {
    let channel = spec.channels[index]
    let listed : Array[JsValue] = []
    for tick in 0..<=spec.loop_ticks {
      let value = keys[index][tick]
      listed.push(s_key4(Float::from_int(tick), value.x, value.y, value.z))
    }
    s_track_keys(
      state,
      spec.first_track + index,
      from_js(bones[channel.slot]),
      channel.property,
      "loop",
      "linear",
      spec.loop_ticks,
      listed,
    )
  }
  // the skin: every vertex's bones and their shares
  let config = js_object_new()
  js_set(config, "bones", to_js(js_array_from(bones)))
  js_set(
    config,
    "indices",
    to_js(
      js_array_from(
        spec.skin.indices.map(fn(value : Int32) -> JsValue { to_js(value) }),
      ),
    ),
  )
  js_set(
    config,
    "weights",
    to_js(
      js_array_from(
        spec.skin.weights.map(fn(value : Float) -> JsValue { to_js(value) }),
      ),
    ),
  )
  ignore(call_engine(state, "skin", [to_js(spec.mesh_id), to_js(config)]))
}

///|
fn rig_numbers(r : MeshRot) -> Array[JsValue] {
  [
    to_js(r.ax),
    to_js(r.ay),
    to_js(r.az),
    to_js(r.bx),
    to_js(r.by),
    to_js(r.bz),
    to_js(r.cx),
    to_js(r.cy),
    to_js(r.cz),
  ]
}

///|
// two rotations for the tests, as the nine numbers the struct holds: one built
// from three axes and one about a unit axis
#export_name("rig_debug_frame")
pub fn rig_debug_frame(x : JsValue, y : JsValue, z : JsValue) -> JsValue {
  to_js(
    js_array_from(
      rig_numbers(rig_rot_frame(js_vec3(x), js_vec3(y), js_vec3(z))),
    ),
  )
}

///|
#export_name("rig_debug_unit")
pub fn rig_debug_unit(axis : JsValue, angle : Float) -> JsValue {
  to_js(js_array_from(rig_numbers(rig_rot_unit(js_vec3(axis), angle))))
}

///|
// the two-link limb on its own, for the tests: its joint and whether the
// target was reached
#export_name("rig_debug_two_bone")
pub fn rig_debug_two_bone(
  root : JsValue,
  target : JsValue,
  upper : Float,
  lower : Float,
  pole : JsValue,
) -> JsValue {
  let (joint, reached) = rig_two_bone(
    js_vec3(root),
    js_vec3(target),
    upper,
    lower,
    js_vec3(pole),
  )
  let out = js_object_new()
  js_set(
    out,
    "joint",
    to_js(js_array_from([to_js(joint.x), to_js(joint.y), to_js(joint.z)])),
  )
  js_set(out, "reached", to_js(reached))
  to_js(out)
}

///|
// the turn that carries one unit vector to another, as the nine numbers the
// struct holds, for the tests
#export_name("rig_debug_carry")
pub fn rig_debug_carry(from : JsValue, to : JsValue) -> JsValue {
  to_js(
    js_array_from(
      rig_numbers(rig_carry(js_vec3(from), vector_normalize(js_vec3(to)))),
    ),
  )
}
