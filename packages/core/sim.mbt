///|
pub const SIM_VERSION : Int32 = 1

///|
pub const MAX_CHECKPOINTS : Int32 = 32

///|
pub const MAX_SIM_STEPS_PER_CALL : Int32 = 3_600

///|
// what a tick with a field that carries costs on top of the particles, in the
// particle steps the budget counts (one is about 2.4 us in Node on the machine
// these were taken on): a floor for the tick whatever the field's size, and,
// per 16^3 cells, what its splat, its kept part and its readout pass over the
// grid and each of its operator steps at the weight of its operator. Measured
// (tmp/gates-57/carry-cost.mjs): 0.06 ms a tick at 8^3 and 0.10 ms at 16^3
// with no operator step; a step 0.06 / 0.13 / 0.39 ms at 16^3 and an eighth of
// that at 8^3 for the three operators, with a lone colliding particle at
// 0.0024 ms a step (0.0026 on a second reading). The weights are those
// readings in particle steps, rounded: isotropic and advect up, anisotropic
// to the first reading
pub const SIM_CARRY_FLOOR : Int32 = 24

///|
pub const SIM_CARRY_CELLS : Int32 = 19

///|
pub const SIM_STEP_ISOTROPIC : Int32 = 28

///|
pub const SIM_STEP_ANISOTROPIC : Int32 = 55

///|
pub const SIM_STEP_ADVECT : Int32 = 165

///|
pub const SIM_FLAG_ALIVE : Int32 = 1

///|
pub const SIM_FLAG_SLEEPING : Int32 = 2

///|
pub const SIM_FLAG_COLLIDED : Int32 = 4

///|
pub struct ParticleSimState {
  mut tick : Int32
  mut count : Int32
  // the digest of the state, and whether a step has moved it since it was
  // last taken: a field's bits are the dear part of it, so it is taken where
  // it is read (a checkpoint, the end of a run of steps), not after every step
  mut digest_bits : UInt64
  mut digest_stale : Bool
  mut author_hash : UInt64
  slot_offset : FixedArray[Int32]
  px : FixedArray[Int32]
  py : FixedArray[Int32]
  pz : FixedArray[Int32]
  vx : FixedArray[Int32]
  vy : FixedArray[Int32]
  vz : FixedArray[Int32]
  age : FixedArray[Int32]
  life : FixedArray[Int32]
  flags : FixedArray[Int32]
  emitter_slot : FixedArray[Int32]
  item_index : FixedArray[Int32]
  // the fields that carry their content across ticks, in the order of their
  // slots: derived like the particles, copied into a checkpoint and hashed
  // into the digest with them
  fields : Array[ScatterState]
}

///|
pub struct SimCheckpoint {
  tick : Int32
  digest : UInt64
  state : ParticleSimState
}

///|
pub struct SimCache {
  mut author_hash : UInt64
  mut has_current : Bool
  mut current : ParticleSimState
  mut checkpoints : Array[SimCheckpoint]
  mut last_steps : Int32
  // the two worlds the steps evaluate on, kept from one step to the next:
  // the tick a step steps from and the tick it steps to (World::restore_into)
  mut before : World?
  mut after : World?
  // the arrays the fields that carry work in, kept from one call to the next
  mut works : Array[ScatterWork]
}

///|
pub fn ParticleSimState::empty(capacity : Int32) -> ParticleSimState {
  ParticleSimState::{
    tick: 0,
    count: 0,
    digest_bits: 0UL,
    digest_stale: false,
    author_hash: 0UL,
    slot_offset: FixedArray::make(capacity, -1),
    px: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    py: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    pz: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    vx: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    vy: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    vz: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    age: FixedArray::make(MAX_PARTICLE_TOTAL, -1),
    life: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    flags: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    emitter_slot: FixedArray::make(MAX_PARTICLE_TOTAL, -1),
    item_index: FixedArray::make(MAX_PARTICLE_TOTAL, 0),
    fields: [],
  }
}

///|

///|
pub fn ParticleSimState::digest(self : ParticleSimState) -> UInt64 {
  if self.digest_stale {
    self.digest_bits = self.compute_digest()
    self.digest_stale = false
  }
  self.digest_bits
}

///|
pub fn ParticleSimState::copy(self : ParticleSimState) -> ParticleSimState {
  let slot_offset = FixedArray::makei(self.slot_offset.length(), fn(
    i : Int32,
  ) -> Int32 {
    self.slot_offset[i]
  })
  let fields : Array[ScatterState] = []
  for state in self.fields {
    fields.push(state.copy())
  }
  let count = self.count
  let px = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let py = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let pz = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let vx = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let vy = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let vz = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let age = FixedArray::make(MAX_PARTICLE_TOTAL, -1)
  let life = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let flags = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  let emitter_slot = FixedArray::make(MAX_PARTICLE_TOTAL, -1)
  let item_index = FixedArray::make(MAX_PARTICLE_TOTAL, 0)
  for i in 0..<count {
    px[i] = self.px[i]
    py[i] = self.py[i]
    pz[i] = self.pz[i]
    vx[i] = self.vx[i]
    vy[i] = self.vy[i]
    vz[i] = self.vz[i]
    age[i] = self.age[i]
    life[i] = self.life[i]
    flags[i] = self.flags[i]
    emitter_slot[i] = self.emitter_slot[i]
    item_index[i] = self.item_index[i]
  }
  ParticleSimState::{
    tick: self.tick,
    count,
    // the digest travels as it stands: taken if it was taken, due again if not
    digest_bits: self.digest_bits,
    digest_stale: self.digest_stale,
    author_hash: self.author_hash,
    slot_offset,
    px,
    py,
    pz,
    vx,
    vy,
    vz,
    age,
    life,
    flags,
    emitter_slot,
    item_index,
    fields,
  }
}

///|
pub fn ParticleSimState::compute_digest(self : ParticleSimState) -> UInt64 {
  let mut hash = 14_695_981_039_346_656_037UL
  hash = hash_u64(hash, SIM_VERSION.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.tick.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.count.reinterpret_as_uint().to_uint64())
  for i in 0..<self.count {
    for
      word in [
        self.emitter_slot[i],
        self.item_index[i],
        self.px[i],
        self.py[i],
        self.pz[i],
        self.vx[i],
        self.vy[i],
        self.vz[i],
        self.age[i],
        self.flags[i],
      ] {
      hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
    }
  }
  // a field's bits are the state as much as a particle's words are
  for state in self.fields {
    hash = state.digest(hash)
  }
  hash
}

///|
pub fn SimCache::new() -> SimCache {
  SimCache::{
    author_hash: 0UL,
    has_current: false,
    current: ParticleSimState::empty(ENTITY_CAPACITY_DEFAULT),
    checkpoints: [],
    last_steps: 0,
    before: None,
    after: None,
    works: [],
  }
}

///|
pub fn SimCache::clear(self : SimCache) -> Unit {
  self.author_hash = 0UL
  self.has_current = false
  self.checkpoints = []
  self.last_steps = 0
}

///|
pub fn SimCache::checkpoint_count(self : SimCache) -> Int32 {
  self.checkpoints.length()
}

///|
pub fn SimCache::last_steps(self : SimCache) -> Int32 {
  self.last_steps
}

///|
pub fn SimCache::current_tick(self : SimCache) -> Int32 {
  if self.has_current {
    self.current.tick
  } else {
    0
  }
}

///|
pub fn SimCache::current_digest(self : SimCache) -> UInt64 {
  if self.has_current {
    self.current.digest()
  } else {
    0UL
  }
}

///|
pub fn SimCache::author(self : SimCache) -> UInt64 {
  self.author_hash
}

///|
pub fn SimCache::ready(self : SimCache) -> Bool {
  self.has_current
}

///|
pub fn SimCache::adopt(self : SimCache, other : SimCache) -> Unit {
  self.author_hash = other.author_hash
  self.has_current = other.has_current
  self.current = other.current.copy()
  self.checkpoints = other.checkpoints
  self.last_steps = other.last_steps
}

///|
pub fn World::has_colliding_emitters(self : World) -> Bool {
  for slot in 0..<self.used {
    if self.entities[slot].alive &&
      self.emitters[slot].alive &&
      self.emitters[slot].collide {
      return true
    }
  }
  false
}

///|
pub fn World::attach_sim(self : World, state : ParticleSimState?) -> Unit {
  self.sim_state = state
}

///|
pub fn World::sim_digest(self : World) -> UInt64 {
  match self.sim_state {
    Some(sim) => sim.digest()
    None => 0UL
  }
}

///|
pub fn World::sim_author_hash(self : World) -> UInt64 {
  let mut hash = 0x51A07E3D91C4B271UL
  hash = hash_u64(hash, SIM_VERSION.reinterpret_as_uint().to_uint64())
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    if !entity.alive {
      continue
    }
    let emitter = self.emitters[slot]
    let collider = self.colliders[slot]
    let relevant = (emitter.alive && emitter.collide) || collider.alive
    if !relevant {
      continue
    }
    hash = hash_u64(hash, entity.id.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, entity.shape.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, entity.parent_id.reinterpret_as_uint().to_uint64())
    hash = hash_vec(hash, self.entity_anchored(slot))
    hash = hash_vec(hash, entity.scale)
    hash = hash_vec(hash, entity.rotation)
    if emitter.alive && emitter.collide {
      for
        word in [
          emitter.count,
          emitter.speed,
          emitter.spread,
          emitter.tilt,
          emitter.gravity,
          emitter.life,
          emitter.period,
          emitter.seed,
          emitter.floor,
          emitter.trail,
          emitter.burst,
          emitter.stretch,
          emitter.phase,
          emitter.restitution,
          emitter.friction,
          emitter.drag,
          emitter.settle_speed,
        ] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
    }
    if collider.alive {
      hash = hash_u64(hash, collider.kind.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, collider.flags.reinterpret_as_uint().to_uint64())
    }
  }
  // the entities the emitters of the simulation hang on: an emitter on a
  // child is born where they stand and sent the way they are turned
  let above = self.launch_above(fn(slot : Int32) -> Bool {
    self.emitters[slot].alive && self.emitters[slot].collide
  })
  for at in above {
    hash = hash_launch_above(hash, self.entities[at])
  }
  for track in self.tracks {
    if !track.alive {
      continue
    }
    let target_slot = self.find_index(track.target)
    if target_slot < 0 {
      continue
    }
    let affects = (
        self.emitters[target_slot].alive && self.emitters[target_slot].collide
      ) ||
      self.colliders[target_slot].alive ||
      above.contains(target_slot)
    if !affects {
      continue
    }
    for
      word in [
        track.id,
        track.target,
        track.property,
        track.kind,
        track.mode,
        track.interp,
        track.start,
        track.length,
        track.offset,
        if track.relative {
          1
        } else {
          0
        },
        track.key_count,
      ] {
      hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
    }
    if track.angles || track_wraps(track.wrap) {
      hash = hash_u64(
        hash,
        (if track.angles { 1 } else { 0 }).reinterpret_as_uint().to_uint64(),
      )
      hash = hash_vec(hash, track.wrap)
    }
    for k in 0..<(track.key_count * 4) {
      hash = hash_axis(hash, track.keys[k])
    }
  }
  if self.continuing_fields() > 0 {
    hash = self.field_author_hash(hash)
  }
  hash
}

///|
// what the ticks of a field that carries depend on beyond the colliders and
// their tracks: every emitter, with the place, the pose and the colour its
// samples take; every carried field's own configuration; and every track,
// since one may drive an emitter's pose, its colour, a field's steps or its
// diffusivity. A place is hashed where it is in the world, not in the frame of
// the anchor, so moving the anchor leaves it alone. The camera, the light and
// what the other entities look like leave the cache alone
fn World::field_author_hash(self : World, hash : UInt64) -> UInt64 {
  let mut mixed = hash
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    let emitter = self.emitters[slot]
    let scatter = self.scatters[slot]
    if !entity.alive {
      continue
    }
    if emitter.alive {
      mixed = hash_u64(mixed, entity.id.reinterpret_as_uint().to_uint64())
      mixed = hash_u64(
        mixed,
        entity.parent_id.reinterpret_as_uint().to_uint64(),
      )
      mixed = hash_vec_l(mixed, entity.position())
      mixed = hash_vec(mixed, entity.scale)
      mixed = hash_vec(mixed, entity.rotation)
      mixed = hash_u64(mixed, entity.color().reinterpret_as_uint().to_uint64())
    }
    if scatter.continues() {
      for
        word in [
          entity.id(),
          scatter.resolution(),
          scatter.iterations(),
          scatter.diffusivity(),
          scatter.centre.x,
          scatter.centre.y,
          scatter.centre.z,
          scatter.half_extent.x,
          scatter.half_extent.y,
          scatter.half_extent.z,
          scatter.operator(),
          scatter.carry(),
        ] {
        mixed = hash_u64(mixed, word.reinterpret_as_uint().to_uint64())
      }
    }
  }
  mixed = hash_u64(mixed, self.emitter_hash())
  // the entities the emitters hang on: the place and the way their samples
  // take are of the chain
  let above = self.launch_above(fn(slot : Int32) -> Bool {
    self.emitters[slot].alive
  })
  for at in above {
    mixed = hash_launch_above(mixed, self.entities[at])
  }
  for track in self.tracks {
    if !track.alive {
      continue
    }
    for
      word in [
        track.id,
        track.target,
        track.property,
        track.kind,
        track.mode,
        track.interp,
        track.start,
        track.length,
        track.offset,
        if track.relative {
          1
        } else {
          0
        },
        track.key_count,
      ] {
      mixed = hash_u64(mixed, word.reinterpret_as_uint().to_uint64())
    }
    if track.angles || track_wraps(track.wrap) {
      mixed = hash_u64(
        mixed,
        (if track.angles { 1 } else { 0 }).reinterpret_as_uint().to_uint64(),
      )
      mixed = hash_vec(mixed, track.wrap)
    }
    for k in 0..<(track.key_count * 4) {
      mixed = hash_axis(mixed, track.keys[k])
    }
  }
  mixed
}

///|
// what one tick of a run of steps costs, in the particle steps the budget is
// counted in: one for the particles, and for every field that carries its
// floor and its operator steps, those scaled by the number of its cells
pub fn World::sim_step_weight(self : World) -> Int32 {
  let mut weight = 1
  for slot in 0..<self.used {
    let scatter = self.scatters[slot]
    if scatter.continues() {
      let cells = scatter.resolution() *
        scatter.resolution() *
        scatter.resolution()
      let per_step = if scatter.operator() == SCATTER_ADVECT {
        SIM_STEP_ADVECT
      } else if scatter.operator() == SCATTER_ANISOTROPIC {
        SIM_STEP_ANISOTROPIC
      } else {
        SIM_STEP_ISOTROPIC
      }
      let per_cell = SIM_CARRY_CELLS + scatter.iterations() * per_step
      let scaled = per_cell * cells / 4096
      weight += SIM_CARRY_FLOOR + (if scaled < 1 { 1 } else { scaled })
    }
  }
  weight
}

///|
fn sim_birth_mod(emitter : Emitter, item : Int32, tick : Int32) -> Int32 {
  let window = if emitter.burst > 0 { emitter.burst } else { emitter.period }
  let mut birth = mul_round(particle_rand(item, 0, emitter.seed), window)
  if emitter.burst > 0 {
    birth = emitter.period - emitter.phase - birth
  }
  ((tick + birth) % emitter.period + emitter.period) % emitter.period
}

///|
fn sim_spawn_slot(
  state : ParticleSimState,
  evaluated : World,
  slot : Int32,
  item : Int32,
  cursor : Int32,
) -> Unit {
  let emitter = evaluated.emitters[slot]
  let (at, turn) = sim_launch(evaluated, slot)
  let seed = emitter.seed
  let life = mul_round(
    particle_rand(item, 1, seed) / 4 + 3 * ONE / 4,
    emitter.life,
  )
  let cos_rho = ONE -
    mul_round(particle_rand(item, 2, seed), ONE - cos_q(emitter.spread))
  let sine_product = (ONE - cos_rho).to_int64() * (ONE + cos_rho).to_int64()
  let sin_rho = isqrt(sine_product).to_int()
  let phi = mul_round(particle_rand(item, 3, seed), TAU)
  let ring = mul_round(cos_q(phi), sin_rho)
  let ring_z = mul_round(sin_q(phi), sin_rho)
  let axis_x = sin_q(emitter.tilt)
  let axis_y = cos_q(emitter.tilt)
  let axis_ring = mul_round(axis_y, ring)
  let axis_side = mul_round(axis_x, ring)
  let direction = turn.turned(Vec3::{
    x: mul_round(axis_x, cos_rho) + axis_ring,
    y: mul_round(axis_y, cos_rho) - axis_side,
    z: ring_z,
  })
  let speed = mul_round(
    particle_rand(item, 4, seed) * 3 / 5 + 7 * ONE / 10,
    emitter.speed,
  )
  state.px[cursor] = at.x
  state.py[cursor] = at.y
  state.pz[cursor] = at.z
  state.vx[cursor] = mul_round(direction.x, speed)
  state.vy[cursor] = mul_round(direction.y, speed)
  state.vz[cursor] = mul_round(direction.z, speed)
  state.age[cursor] = 0
  state.life[cursor] = if life < 1 { 1 } else { life }
  state.flags[cursor] = SIM_FLAG_ALIVE
}

///|
fn sim_init(authored : World, author_hash : UInt64) -> ParticleSimState {
  let state = ParticleSimState::empty(authored.capacity)
  state.tick = 0
  state.author_hash = author_hash
  let evaluated = authored.copy()
  evaluated.evaluate(0)
  let mut cursor = 0
  for slot in 0..<authored.used {
    let entity = authored.entities[slot]
    let emitter = authored.emitters[slot]
    if !entity.alive || !emitter.alive || !emitter.collide {
      continue
    }
    state.slot_offset[slot] = cursor
    for item in 0..<emitter.count {
      if cursor >= MAX_PARTICLE_TOTAL {
        break
      }
      state.emitter_slot[cursor] = slot
      state.item_index[cursor] = item
      if sim_birth_mod(emitter, item, 0) == 0 {
        sim_spawn_slot(state, evaluated, slot, item, cursor)
      }
      cursor += 1
    }
  }
  state.count = cursor
  // a field that carries starts from nothing and takes the first tick's samples
  for slot in 0..<authored.used {
    let scatter = authored.scatters[slot]
    if scatter.continues() {
      let cells = scatter.resolution * scatter.resolution * scatter.resolution
      let field = ScatterState::empty(authored.entities[slot].id(), slot, cells)
      let work = scatter_work(cells)
      // the particles of this tick are the ones just spawned, for a colliding emitter
      evaluated.attach_sim(Some(state))
      evaluated.scatter_carry(slot, 0, None, field, work)
      state.fields.push(field)
    }
  }
  // the fields' bits are in it now
  state.digest_bits = state.compute_digest()
  state
}

///|
fn sim_dot(a : Vec3, b : Vec3) -> Int32 {
  let sum = a.x.to_int64() * b.x.to_int64() +
    a.y.to_int64() * b.y.to_int64() +
    a.z.to_int64() * b.z.to_int64()
  (sum >> 16).to_int()
}

///|
fn sim_len2_q(v : Vec3) -> Int64 {
  (
    v.x.to_int64() * v.x.to_int64() +
    v.y.to_int64() * v.y.to_int64() +
    v.z.to_int64() * v.z.to_int64()
  ) >>
  16
}

///|
fn sim_resolve_contact(
  state : ParticleSimState,
  cursor : Int32,
  emitter : Emitter,
  is_static : Bool,
  normal : Vec3,
  collider_vel : Vec3,
) -> Unit {
  let vr = Vec3::{
    x: state.vx[cursor] - collider_vel.x,
    y: state.vy[cursor] - collider_vel.y,
    z: state.vz[cursor] - collider_vel.z,
  }
  let vn = sim_dot(vr, normal)
  if vn >= 0 {
    return
  }
  let vnx = mul_round(normal.x, vn)
  let vny = mul_round(normal.y, vn)
  let vnz = mul_round(normal.z, vn)
  let vtx = vr.x - vnx
  let vty = vr.y - vny
  let vtz = vr.z - vnz
  let keep_t = ONE - emitter.friction
  let bounce = -emitter.restitution
  let rx = mul_round(vtx, keep_t) + mul_round(vnx, bounce)
  let ry = mul_round(vty, keep_t) + mul_round(vny, bounce)
  let rz = mul_round(vtz, keep_t) + mul_round(vnz, bounce)
  state.vx[cursor] = rx + collider_vel.x
  state.vy[cursor] = ry + collider_vel.y
  state.vz[cursor] = rz + collider_vel.z
  state.flags[cursor] = state.flags[cursor] | SIM_FLAG_COLLIDED
  if is_static && normal.y > ONE / 2 {
    let rel_speed2 = sim_len2_q(Vec3::{ x: rx, y: ry, z: rz, })
    let limit2 = (
        emitter.settle_speed.to_int64() * emitter.settle_speed.to_int64()
      ) >>
      16
    if rel_speed2 <= limit2 {
      state.vx[cursor] = 0
      state.vy[cursor] = 0
      state.vz[cursor] = 0
      state.flags[cursor] = state.flags[cursor] | SIM_FLAG_SLEEPING
    }
  }
}

///|
fn sim_collide_one(
  state : ParticleSimState,
  cursor : Int32,
  emitter : Emitter,
  collider : Collider,
  entity : Entity,
  position : Vec3,
  collider_vel : Vec3,
) -> Bool {
  let rel = Vec3::{
    x: state.px[cursor] - position.x,
    y: state.py[cursor] - position.y,
    z: state.pz[cursor] - position.z,
  }
  if collider.kind == COLLIDER_SPHERE {
    let mut r = entity.scale.x
    if entity.scale.y > r {
      r = entity.scale.y
    }
    if entity.scale.z > r {
      r = entity.scale.z
    }
    let dist2 = rel.x.to_int64() * rel.x.to_int64() +
      rel.y.to_int64() * rel.y.to_int64() +
      rel.z.to_int64() * rel.z.to_int64()
    let r2 = r.to_int64() * r.to_int64()
    if dist2 >= r2 {
      return false
    }
    let dist = isqrt(dist2).to_int()
    let normal = if dist > 0 {
      Vec3::{ x: div(rel.x, dist), y: div(rel.y, dist), z: div(rel.z, dist), }
    } else {
      Vec3::{ x: 0, y: ONE, z: 0, }
    }
    state.px[cursor] = position.x + mul_round(normal.x, r)
    state.py[cursor] = position.y + mul_round(normal.y, r)
    state.pz[cursor] = position.z + mul_round(normal.z, r)
    sim_resolve_contact(
      state,
      cursor,
      emitter,
      collider.is_static(),
      normal,
      collider_vel,
    )
    return true
  }
  if collider.kind == COLLIDER_BOX {
    let local_p = rel.inverse_rotate(entity.rotation)
    let hx = entity.scale.x
    let hy = entity.scale.y
    let hz = entity.scale.z
    let ax = if local_p.x < 0 { -local_p.x } else { local_p.x }
    let ay = if local_p.y < 0 { -local_p.y } else { local_p.y }
    let az = if local_p.z < 0 { -local_p.z } else { local_p.z }
    if ax >= hx || ay >= hy || az >= hz {
      return false
    }
    let pen_x = hx - ax
    let pen_y = hy - ay
    let pen_z = hz - az
    let mut lx = local_p.x
    let mut ly = local_p.y
    let mut lz = local_p.z
    let local_n = if pen_y <= pen_x && pen_y <= pen_z {
      if local_p.y >= 0 {
        ly = hy
        Vec3::{ x: 0, y: ONE, z: 0, }
      } else {
        ly = -hy
        Vec3::{ x: 0, y: -ONE, z: 0, }
      }
    } else if pen_x <= pen_z {
      if local_p.x >= 0 {
        lx = hx
        Vec3::{ x: ONE, y: 0, z: 0, }
      } else {
        lx = -hx
        Vec3::{ x: -ONE, y: 0, z: 0, }
      }
    } else if local_p.z >= 0 {
      lz = hz
      Vec3::{ x: 0, y: 0, z: ONE, }
    } else {
      lz = -hz
      Vec3::{ x: 0, y: 0, z: -ONE, }
    }
    let world_p = Vec3::{ x: lx, y: ly, z: lz, }.rotate(entity.rotation)
    let world_n = local_n.rotate(entity.rotation)
    state.px[cursor] = position.x + world_p.x
    state.py[cursor] = position.y + world_p.y
    state.pz[cursor] = position.z + world_p.z
    sim_resolve_contact(
      state,
      cursor,
      emitter,
      collider.is_static(),
      world_n,
      collider_vel,
    )
    return true
  }
  false
}

///|
fn sim_supported(px : Int32, py : Int32, pz : Int32, evaluated : World) -> Bool {
  let probe_y = py - ONE / 32
  for slot in 0..<evaluated.used {
    let collider = evaluated.colliders[slot]
    let entity = evaluated.entities[slot]
    if !collider.alive || !entity.alive || !collider.is_static() {
      continue
    }
    let at = evaluated.entity_anchored(slot)
    let rel = Vec3::{ x: px - at.x, y: probe_y - at.y, z: pz - at.z, }
    if collider.kind == COLLIDER_SPHERE {
      let mut r = entity.scale.x
      if entity.scale.y > r {
        r = entity.scale.y
      }
      if entity.scale.z > r {
        r = entity.scale.z
      }
      let dist2 = rel.x.to_int64() * rel.x.to_int64() +
        rel.y.to_int64() * rel.y.to_int64() +
        rel.z.to_int64() * rel.z.to_int64()
      if dist2 <= r.to_int64() * r.to_int64() {
        return true
      }
    } else if collider.kind == COLLIDER_BOX {
      let local_p = rel.inverse_rotate(entity.rotation)
      let ax = if local_p.x < 0 { -local_p.x } else { local_p.x }
      let ay = if local_p.y < 0 { -local_p.y } else { local_p.y }
      let az = if local_p.z < 0 { -local_p.z } else { local_p.z }
      if ax <= entity.scale.x && ay <= entity.scale.y && az <= entity.scale.z {
        return true
      }
    }
  }
  false
}

///|
fn sim_step(
  state : ParticleSimState,
  authored : World,
  previous : World,
  current : World,
  next_tick : Int32,
  works : Array[ScatterWork],
) -> Unit {
  let collider_slots : Array[Int32] = []
  let collider_vels : Array[Vec3] = []
  for slot in 0..<current.used {
    if current.entities[slot].alive && current.colliders[slot].alive {
      collider_slots.push(slot)
      let vel = if current.colliders[slot].is_static() {
        Vec3::zero()
      } else {
        let now = current.entity_anchored(slot)
        let before = previous.entity_anchored(slot)
        Vec3::{
          x: (now.x - before.x) * TICK_RATE,
          y: (now.y - before.y) * TICK_RATE,
          z: (now.z - before.z) * TICK_RATE,
        }
      }
      collider_vels.push(vel)
    }
  }
  for cursor in 0..<state.count {
    let slot = state.emitter_slot[cursor]
    let item = state.item_index[cursor]
    let emitter = authored.emitters[slot]
    if sim_birth_mod(emitter, item, next_tick) == 0 {
      sim_spawn_slot(state, current, slot, item, cursor)
    } else if (state.flags[cursor] & SIM_FLAG_ALIVE) != 0 {
      state.age[cursor] += 1
      if state.age[cursor] > state.life[cursor] {
        state.flags[cursor] = 0
        state.age[cursor] = -1
        continue
      }
    } else {
      continue
    }
    if (state.flags[cursor] & SIM_FLAG_SLEEPING) != 0 {
      let mut hit_dynamic = false
      for c_index in 0..<collider_slots.length() {
        let c_slot = collider_slots[c_index]
        if !current.colliders[c_slot].is_static() {
          if sim_collide_one(
              state,
              cursor,
              emitter,
              current.colliders[c_slot],
              current.entities[c_slot],
              current.entity_anchored(c_slot),
              collider_vels[c_index],
            ) {
            hit_dynamic = true
          }
        }
      }
      if hit_dynamic ||
        !sim_supported(
          state.px[cursor],
          state.py[cursor],
          state.pz[cursor],
          current,
        ) {
        state.flags[cursor] = state.flags[cursor] & -3
      } else {
        continue
      }
    }
    let gravity_step = emitter.gravity / TICK_RATE
    state.vy[cursor] = state.vy[cursor] - gravity_step
    if emitter.drag > 0 {
      let denom = TICK_RATE.to_int64() * ONE.to_int64()
      state.vx[cursor] = state.vx[cursor] -
        (state.vx[cursor].to_int64() * emitter.drag.to_int64() / denom).to_int()
      state.vy[cursor] = state.vy[cursor] -
        (state.vy[cursor].to_int64() * emitter.drag.to_int64() / denom).to_int()
      state.vz[cursor] = state.vz[cursor] -
        (state.vz[cursor].to_int64() * emitter.drag.to_int64() / denom).to_int()
    }
    state.px[cursor] = state.px[cursor] + state.vx[cursor] / TICK_RATE
    state.py[cursor] = state.py[cursor] + state.vy[cursor] / TICK_RATE
    state.pz[cursor] = state.pz[cursor] + state.vz[cursor] / TICK_RATE
    for _ in 0..<2 {
      let mut any_hit = false
      for c_index in 0..<collider_slots.length() {
        let c_slot = collider_slots[c_index]
        if sim_collide_one(
            state,
            cursor,
            emitter,
            current.colliders[c_slot],
            current.entities[c_slot],
            current.entity_anchored(c_slot),
            collider_vels[c_index],
          ) {
          any_hit = true
        }
      }
      if !any_hit {
        break
      }
    }
    if state.py[cursor] < emitter.floor ||
      state.px[cursor] < -MAX_COORD ||
      state.px[cursor] > MAX_COORD ||
      state.py[cursor] < -MAX_COORD ||
      state.py[cursor] > MAX_COORD ||
      state.pz[cursor] < -MAX_COORD ||
      state.pz[cursor] > MAX_COORD {
      state.flags[cursor] = 0
      state.age[cursor] = -1
    }
  }
  // the fields that carry take the tick's samples after the particles of the
  // tick are where they are: a colliding emitter's field reads its simulation
  if state.fields.length() > 0 {
    current.attach_sim(Some(state))
    for index in 0..<state.fields.length() {
      let field = state.fields[index]
      current.scatter_carry(
        field.slot,
        next_tick,
        Some(field),
        field,
        works[index],
      )
    }
  }
  state.tick = next_tick
  state.digest_stale = true
}

///|
// the arrays a run of steps works in for the fields that carry, one per field
fn sim_works(cache : SimCache, state : ParticleSimState) -> Array[ScatterWork] {
  // the grids are kept from one call to the next: a tick writes every cell of
  // them before it reads one, wherever it steps from. They are made again when
  // the fields are not the same ones (another count, another resolution)
  let held = cache.works
  let mut fits = held.length() == state.fields.length()
  if fits {
    for index in 0..<held.length() {
      if held[index].source.density.length() != state.fields[index].cells {
        fits = false
      }
    }
  }
  if fits {
    return held
  }
  let works : Array[ScatterWork] = []
  for field in state.fields {
    works.push(scatter_work(field.cells))
  }
  cache.works = works
  works
}

///|
fn sim_spacing(distance : Int32) -> Int32 {
  if distance <= 60 {
    10
  } else if distance <= 300 {
    30
  } else if distance <= 1_800 {
    150
  } else {
    600
  }
}

///|
fn sim_maybe_checkpoint(cache : SimCache, state : ParticleSimState) -> Unit {
  if state.tick <= 0 || state.tick % 10 != 0 {
    return
  }
  for entry in cache.checkpoints {
    if entry.tick == state.tick {
      return
    }
  }
  let head = state.tick
  if cache.checkpoints.length() >= MAX_CHECKPOINTS {
    let mut victim = -1
    let mut tightest = 2_147_483_647
    for i in 0..<cache.checkpoints.length() {
      let cp_tick = cache.checkpoints[i].tick
      let dist = head - cp_tick
      let want = sim_spacing(dist)
      let prev_tick = if i > 0 { cache.checkpoints[i - 1].tick } else { 0 }
      let next_tick = if i + 1 < cache.checkpoints.length() {
        cache.checkpoints[i + 1].tick
      } else {
        head
      }
      let span = next_tick - prev_tick
      let slack = span - want
      if slack < tightest {
        tightest = slack
        victim = i
      }
    }
    if victim >= 0 {
      ignore(cache.checkpoints.remove(victim))
    }
  }
  let snap = state.copy()
  let checkpoint = SimCheckpoint::{
    tick: snap.tick,
    digest: snap.digest(),
    state: snap,
  }
  let mut insert_at = cache.checkpoints.length()
  for i in 0..<cache.checkpoints.length() {
    if cache.checkpoints[i].tick > checkpoint.tick {
      insert_at = i
      break
    }
  }
  cache.checkpoints.insert(insert_at, checkpoint)
}

///|
fn sim_find_start(
  cache : SimCache,
  authored : World,
  author_hash : UInt64,
  target_tick : Int32,
) -> ParticleSimState {
  if cache.has_current && cache.current.tick <= target_tick {
    // the head itself: the run steps on it in place, and the cache takes a copy
    // of where it ends. A refused run returns before it steps
    return cache.current
  }
  let mut best_index = -1
  let mut best_tick = -1
  for i in 0..<cache.checkpoints.length() {
    let cp = cache.checkpoints[i]
    if cp.tick <= target_tick && cp.tick > best_tick {
      if cp.state.compute_digest() == cp.digest {
        best_tick = cp.tick
        best_index = i
      }
    }
  }
  if best_index >= 0 {
    cache.checkpoints[best_index].state.copy()
  } else {
    sim_init(authored, author_hash)
  }
}

///|
// the two worlds the next step evaluates on: `before` at `tick`, the tick it
// steps from, and `after` at the next one. They are kept from step to step:
// the world the last step stepped to is the one this one steps from, and the
// other is put back from the authored world where a tick can reach it
// (`World::restore_into`) and evaluated. The first step of a run (`whole`)
// puts both back whole, since the authored world may be another one than at
// the last run
fn SimCache::sim_worlds(
  self : SimCache,
  authored : World,
  tick : Int32,
  whole : Bool,
) -> Unit {
  if whole {
    match self.before {
      None => self.before = Some(authored.copy())
      Some(_) => ()
    }
    match self.after {
      None => self.after = Some(authored.copy())
      Some(_) => ()
    }
  }
  // the world the last step stepped to is the one this one steps from
  let held = self.before
  self.before = self.after
  self.after = held
  if whole {
    let before = self.before.unwrap()
    ignore(authored.restore_into(before, true))
    before.evaluate_kept(tick, true)
  }
  let after = self.after.unwrap()
  let whole = authored.restore_into(after, whole)
  // the state a step attaches to this world is the one of that step: the next
  // step attaches its own before its fields read the particles
  after.attach_sim(None)
  after.evaluate_kept(tick + 1, whole)
}

///|
pub fn SimCache::evaluate(
  self : SimCache,
  authored : World,
  target_tick : Int32,
  budget : Int32,
) -> Result[ParticleSimState, Int32] {
  if target_tick < 0 || target_tick > MAX_TICK {
    return Err(ERR_INVALID_VALUE)
  }
  let author_hash = authored.sim_author_hash()
  if !self.has_current || self.author_hash != author_hash {
    self.author_hash = author_hash
    self.checkpoints = []
    self.current = sim_init(authored, author_hash)
    self.has_current = true
  }
  if self.current.tick == target_tick {
    self.last_steps = 0
    return Ok(self.current.copy())
  }
  let state = sim_find_start(self, authored, author_hash, target_tick)
  let needed = target_tick - state.tick
  // a tick costs what the fields that carry make it cost, in particle steps
  if needed.to_int64() * authored.sim_step_weight().to_int64() >
    budget.to_int64() {
    self.last_steps = 0
    return Err(ERR_SIM_BUDGET)
  }
  let works = sim_works(self, state)
  // the worlds a step evaluates on are kept from step to step (sim_worlds):
  // each step needs the colliders evaluated at the tick it steps from and at
  // the one it steps to, and a step makes no copy of the world
  let start = state.tick
  let mut stepped = 0
  for _ in 0..<needed {
    ignore(self.sim_worlds(authored, start + stepped, stepped == 0))
    let previous = self.before.unwrap()
    let current = self.after.unwrap()
    sim_step(state, authored, previous, current, start + stepped + 1, works)
    sim_maybe_checkpoint(self, state)
    stepped += 1
  }
  self.current = state.copy()
  self.has_current = true
  self.last_steps = needed
  Ok(state)
}

///|
pub fn SimCache::warm(
  self : SimCache,
  authored : World,
  target_tick : Int32,
  budget : Int32,
) -> (Int32, Int32, Bool) {
  let limit = if budget < 1 {
    1
  } else if budget > MAX_SIM_STEPS_PER_CALL {
    MAX_SIM_STEPS_PER_CALL
  } else {
    budget
  }
  let author_hash = authored.sim_author_hash()
  if !self.has_current || self.author_hash != author_hash {
    self.author_hash = author_hash
    self.checkpoints = []
    self.current = sim_init(authored, author_hash)
    self.has_current = true
  }
  let state = sim_find_start(self, authored, author_hash, target_tick)
  let remaining = target_tick - state.tick
  if remaining <= 0 {
    self.current = state.copy()
    self.last_steps = 0
    return (state.tick, 0, true)
  }
  // the budget is in particle steps, and a tick with a field that carries costs more than one
  let weight = authored.sim_step_weight().to_int64()
  let steps = if remaining.to_int64() * weight > limit.to_int64() {
    let afforded = limit.to_int64() / weight
    if afforded < 1 {
      1
    } else {
      afforded.to_int()
    }
  } else {
    remaining
  }
  let works = sim_works(self, state)
  let start = state.tick
  let mut stepped = 0
  for _ in 0..<steps {
    ignore(self.sim_worlds(authored, start + stepped, stepped == 0))
    let previous = self.before.unwrap()
    let current = self.after.unwrap()
    sim_step(state, authored, previous, current, start + stepped + 1, works)
    sim_maybe_checkpoint(self, state)
    stepped += 1
  }
  self.current = state.copy()
  self.has_current = true
  self.last_steps = steps
  (state.tick, steps, state.tick >= target_tick)
}

///|
fn sim_particle_state(
  sim : ParticleSimState,
  slot : Int32,
  item : Int32,
  tick : Int32,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32) {
  let base = sim.slot_offset[slot]
  if base < 0 {
    return (0, 0, 0, 0, 0, 0, 0)
  }
  let cursor = base + item
  if cursor < 0 || cursor >= sim.count {
    return (0, 0, 0, 0, 0, 0, 0)
  }
  if (sim.flags[cursor] & SIM_FLAG_ALIVE) == 0 {
    return (0, 0, 0, 0, 0, 0, 0)
  }
  let age = sim.age[cursor]
  let life = sim.life[cursor]
  let fade = mul_round(age * ONE / life, age * ONE / life)
  let weight = ONE - mul_round(fade, 7 * ONE / 10)
  let lag = sim.tick - tick
  if lag > 0 {
    if lag > age {
      return (0, 0, 0, 0, 0, 0, 0)
    }
    let px = sim.px[cursor] - sim.vx[cursor] * lag / TICK_RATE
    let py = sim.py[cursor] - sim.vy[cursor] * lag / TICK_RATE
    let pz = sim.pz[cursor] - sim.vz[cursor] * lag / TICK_RATE
    return (px, py, pz, weight, sim.vx[cursor], sim.vy[cursor], sim.vz[cursor])
  }
  (
    sim.px[cursor],
    sim.py[cursor],
    sim.pz[cursor],
    weight,
    sim.vx[cursor],
    sim.vy[cursor],
    sim.vz[cursor],
  )
}
