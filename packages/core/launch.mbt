///|
// The frame an emitter on a child launches from. A root launches from its own
// pose and sends its cone round by its yaw, as it always did (`launch_pose`
// in time.mbt). An emitter that hangs on a parent launches from where the
// chain stands at the particle's birth tick: every entity of the chain at the
// pose of that tick, which is the pose the evaluation kept with what its
// tracks put on it then — the child's place against its parent, stretched and
// turned by the parent, and so on up to the root. Its cone is turned by every
// turn of the chain from its own to the root's: the yaw of a bone says nothing
// about where the bone points. All of it is Q16.16, as the launch of a root is

///|
// one entity of the chain and the tracks that move it: where each stands in
// the world's table, in the table's own order. The emitter's own size moves
// nothing, since a size stretches what hangs on an entity and not the entity
struct LaunchLink {
  index : Int32
  tracks : Array[Int32]
}

///|
const LAUNCH_TICKS : Int32 = 32

///|
// what a pass over the particles of an emitter keeps: its chain, and the
// frames worked out so far, by birth tick
pub struct LaunchFrames {
  links : Array[LaunchLink]
  held : FixedArray[Bool]
  ticks : FixedArray[Int32]
  places : FixedArray[Vec3]
  turns : FixedArray[Array[Vec3]]
}

///|
// how the cone of an emitter's own frame is turned into the frame of the
// anchor: by the yaw of a root, or by every turn of a chain from the emitter's
// own to the root's
priv enum LaunchTurn {
  Yaw(Int32)
  Chain(Array[Vec3])
}

///|
fn LaunchTurn::turned(self : LaunchTurn, direction : Vec3) -> Vec3 {
  match self {
    Yaw(yaw) => direction.rotate(Vec3::{ x: 0, y: yaw, z: 0, })
    Chain(turns) => {
      let mut turned = direction
      for turn in turns {
        turned = turned.rotate(turn)
      }
      turned
    }
  }
}

///|
// whether a track moves an entity in a chain: it places or turns it, and
// stretches what hangs on it when it is not the emitter itself
fn launch_moved(property : Int32, own : Bool) -> Bool {
  property == TRACK_POSITION ||
  property == TRACK_ROTATION ||
  (!own && property == TRACK_SCALE)
}

///|
// the slots of an emitter's chain, the emitter first and the root last. A
// parent that is gone ends the chain there, as it does for the frame a draw
// is placed in, and a chain too deep for the capacity ends with its own
// length. Empty for a root
fn World::launch_chain(self : World, index : Int32) -> Array[Int32] {
  let chain : Array[Int32] = []
  let mut at = index
  let mut depth = 0
  let mut walking = true
  while walking {
    chain.push(at)
    let parent = chain_parent(self, self.entities[at], depth)
    if parent < 0 {
      walking = false
    } else {
      at = parent
      depth += 1
    }
  }
  if chain.length() == 1 {
    return []
  }
  chain
}

///|
// what a pass over the particles of an emitter keeps: nothing for a root,
// whose launch is its own pose as it always was
pub fn World::launch_frames(self : World, index : Int32) -> LaunchFrames? {
  if self.entities[index].parent_id == 0 {
    return None
  }
  let slots = self.launch_chain(index)
  if slots.is_empty() {
    return None
  }
  let links : Array[LaunchLink] = []
  for own in slots {
    let id = self.entities[own].id()
    let tracks : Array[Int32] = []
    for slot in 0..<MAX_TRACKS {
      let track = self.tracks[slot]
      if track.alive &&
        track.target == id &&
        launch_moved(track.property, links.is_empty()) {
        tracks.push(slot)
      }
    }
    links.push(LaunchLink::{ index: own, tracks, })
  }
  Some(LaunchFrames::{
    links,
    held: FixedArray::make(LAUNCH_TICKS, false),
    ticks: FixedArray::make(LAUNCH_TICKS, 0),
    places: FixedArray::make(LAUNCH_TICKS, Vec3::zero()),
    turns: FixedArray::make(LAUNCH_TICKS, []),
  })
}

///|
// the pose an entity of the chain stands in at a tick against its parent: the
// pose the evaluation kept, with what its tracks put on it then. A world that
// was never evaluated falls back to the pose as it stands, as the launch of a
// root does
fn World::launch_posed(
  self : World,
  link : LaunchLink,
  tick : Int32,
) -> (Vec3L, Vec3, Vec3) {
  let index = link.index
  let entity = self.entities[index]
  if self.launch_state[index] == 0 {
    return (entity.position(), entity.rotation(), entity.scale())
  }
  let mut place = self.launch[index]
  let mut turn = self.launch_turn[index]
  let mut size = self.launch_size[index]
  for pass in 0..<2 {
    for slot in link.tracks {
      let track = self.tracks[slot]
      if track.relative != (pass == 1) {
        continue
      }
      let value = track_sample(track, tick)
      if track.property == TRACK_POSITION {
        place = track_place(place, value, track.relative)
      } else if track.property == TRACK_ROTATION {
        turn = track_combine(
          turn,
          value.to_vec(),
          track.relative,
          -MAX_COORD,
          MAX_COORD,
        )
      } else {
        size = track_combine(size, value.to_vec(), track.relative, 1, 16 * ONE)
      }
    }
  }
  (place, turn, size)
}

///|
// a place against an entity, in the frame of that entity's parent: stretched
// by the entity's size, then turned by its turn, the way a frame is placed.
// Wide, so that a chain of great sizes cannot overflow
fn chain_lift(place : Vec3L, size : Vec3, turn : Vec3) -> Vec3L {
  let x_axis = Vec3::{ x: ONE, y: 0, z: 0, }.rotate(turn)
  let y_axis = Vec3::{ x: 0, y: ONE, z: 0, }.rotate(turn)
  let z_axis = Vec3::{ x: 0, y: 0, z: ONE, }.rotate(turn)
  let wide = (size.x.to_int64() * place.x) >> 16
  let high = (size.y.to_int64() * place.y) >> 16
  let deep = (size.z.to_int64() * place.z) >> 16
  Vec3L::{
    x: (
      wide * x_axis.x.to_int64() +
      high * y_axis.x.to_int64() +
      deep * z_axis.x.to_int64()
    ) >>
    16,
    y: (
      wide * x_axis.y.to_int64() +
      high * y_axis.y.to_int64() +
      deep * z_axis.y.to_int64()
    ) >>
    16,
    z: (
      wide * x_axis.z.to_int64() +
      high * y_axis.z.to_int64() +
      deep * z_axis.z.to_int64()
    ) >>
    16,
  }
}

///|
// a chain read from the emitter up, with the pose of each of its entities
// against its parent: where the emitter stands in the root's frame, and the
// turns that carry a direction of its own frame there
fn chain_frame(poses : Array[(Vec3L, Vec3, Vec3)]) -> (Vec3L, Array[Vec3]) {
  let turns : Array[Vec3] = []
  let mut place = Vec3L::zero()
  for pose in poses {
    if turns.is_empty() {
      place = pose.0
    } else {
      place = pose.0.add(chain_lift(place, pose.2, pose.1))
    }
    turns.push(pose.1)
  }
  (place, turns)
}

///|
// the frame an emitter of the chain leaves from at a tick: worked out once
// for every particle that shares the birth tick
fn World::launch_frame(
  self : World,
  frames : LaunchFrames,
  tick : Int32,
) -> (Vec3, LaunchTurn) {
  let slot = tick & (LAUNCH_TICKS - 1)
  if frames.held[slot] && frames.ticks[slot] == tick {
    return (frames.places[slot], Chain(frames.turns[slot]))
  }
  let poses : Array[(Vec3L, Vec3, Vec3)] = []
  for link in frames.links {
    poses.push(self.launch_posed(link, tick))
  }
  let (place, turns) = chain_frame(poses)
  let anchored = self.anchored(place)
  frames.held[slot] = true
  frames.ticks[slot] = tick
  frames.places[slot] = anchored
  frames.turns[slot] = turns
  (anchored, Chain(turns))
}

///|
// where an emitter of the simulation stands in the world evaluated for the
// tick its particle is born, and how its cone is turned: a root as the
// analytic flight has it, an emitter on a chain where the chain stands
fn sim_launch(world : World, index : Int32) -> (Vec3, LaunchTurn) {
  let slots = world.launch_chain(index)
  if slots.is_empty() {
    return (world.entity_anchored(index), Yaw(world.entities[index].rotation.y))
  }
  let poses : Array[(Vec3L, Vec3, Vec3)] = []
  for slot in slots {
    let entity = world.entities[slot]
    poses.push((entity.position(), entity.rotation(), entity.scale()))
  }
  let (place, turns) = chain_frame(poses)
  (world.anchored(place), Chain(turns))
}

///|
// the slots of the entities that the emitters `matters` picks out hang on,
// each once: an emitter on a child is born where they stand and sent the way
// they are turned, so they are of what a hash that covers a launch reads
fn World::launch_above(self : World, matters : (Int32) -> Bool) -> Array[Int32] {
  let above : Array[Int32] = []
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    if entity.alive && self.emitters[slot].alive && matters(slot) {
      for at in self.launch_chain(slot) {
        if at != slot && !above.contains(at) {
          above.push(at)
        }
      }
    }
  }
  above
}

///|
// an entity of a chain as an author hash reads it: its place as it stands
// written, against its parent, and not in the frame of an anchor
fn hash_launch_above(hash : UInt64, entity : Entity) -> UInt64 {
  let mut mixed = hash_u64(hash, entity.id.reinterpret_as_uint().to_uint64())
  mixed = hash_u64(mixed, entity.parent_id.reinterpret_as_uint().to_uint64())
  mixed = hash_vec_l(mixed, entity.position())
  mixed = hash_vec(mixed, entity.scale)
  hash_vec(mixed, entity.rotation)
}
