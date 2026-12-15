///|
pub const MAX_PARTICLES : Int32 = 256

///|
pub const MAX_PARTICLE_TOTAL : Int32 = 1_024

///|
pub struct Emitter {
  alive : Bool
  count : Int32
  speed : Int32
  spread : Int32
  tilt : Int32
  gravity : Int32
  life : Int32
  period : Int32
  seed : Int32
  floor : Int32
  trail : Int32
  burst : Int32
  stretch : Int32
  phase : Int32
  collide : Bool
  restitution : Int32
  friction : Int32
  drag : Int32
  settle_speed : Int32
}

///|
pub const MAX_PARTICLE_TRAIL : Int32 = 3

///|
pub fn Emitter::stretch(self : Emitter) -> Int32 {
  self.stretch
}

///|
pub fn Emitter::collide(self : Emitter) -> Bool {
  self.collide
}

///|
pub fn Emitter::empty() -> Emitter {
  Emitter::{
    alive: false,
    count: 0,
    speed: 0,
    spread: 0,
    tilt: 0,
    gravity: 0,
    life: 0,
    period: 0,
    seed: 0,
    floor: -16 * ONE,
    trail: 0,
    burst: 0,
    stretch: 0,
    phase: 0,
    collide: false,
    restitution: ONE / 4,
    friction: ONE / 4,
    drag: 0,
    settle_speed: ONE / 16,
  }
}

///|
pub fn World::emitter(self : World, index : Int32) -> Emitter {
  self.emitters[index]
}

///|
pub fn Emitter::alive(self : Emitter) -> Bool {
  self.alive
}

///|
pub fn Emitter::count(self : Emitter) -> Int32 {
  self.count
}

///|
pub fn Emitter::trail(self : Emitter) -> Int32 {
  self.trail
}

///|
pub fn World::emitter_count(self : World) -> Int32 {
  let mut count = 0
  for emitter in self.emitters {
    if emitter.alive {
      count += 1
    }
  }
  count
}

///|
pub fn World::particle_total(self : World) -> Int32 {
  let mut total = 0
  for emitter in self.emitters {
    if emitter.alive {
      total += emitter.count
    }
  }
  total
}

///|
pub fn World::set_emitter(
  self : World,
  id : Int32,
  count : Int32,
  speed : Int32,
  spread : Int32,
  tilt : Int32,
  gravity : Int32,
  life : Int32,
  period : Int32,
  seed : Int32,
  floor : Int32,
  trail : Int32,
  burst : Int32,
  stretch : Int32,
  phase : Int32,
  collide~ : Int32 = 0,
  restitution~ : Int32 = ONE / 4,
  friction~ : Int32 = ONE / 4,
  drag~ : Int32 = 0,
  settle_speed~ : Int32 = ONE / 16,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  // the particles fly in the anchor frame: what emits has to stand inside its box
  if !self.near_anchor(index) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if trail < 0 || trail > MAX_PARTICLE_TRAIL {
    return self.fail(ERR_INVALID_VALUE)
  }
  if stretch < 0 || stretch > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if collide < 0 ||
    collide > 1 ||
    restitution < 0 ||
    restitution > ONE ||
    friction < 0 ||
    friction > ONE ||
    drag < 0 ||
    drag > 4 * ONE ||
    settle_speed < 0 ||
    settle_speed > 2 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if floor < -MAX_COORD || floor > MAX_COORD {
    return self.fail(ERR_INVALID_VALUE)
  }
  if count < 1 ||
    count > MAX_PARTICLES ||
    speed < 0 ||
    speed > 16 * ONE ||
    spread < 0 ||
    spread > PI ||
    tilt < -PI ||
    tilt > PI ||
    gravity < 0 ||
    gravity > 64 * ONE ||
    life < 1 ||
    life > MAX_TICK ||
    period < life ||
    period > MAX_TICK ||
    burst < 0 ||
    burst > period ||
    phase < 0 ||
    phase >= period {
    return self.fail(ERR_INVALID_VALUE)
  }
  let mut total = count
  for slot in 0..<self.used {
    if slot != index && self.emitters[slot].alive {
      total += self.emitters[slot].count
    }
  }
  if total > MAX_PARTICLE_TOTAL {
    return self.fail(ERR_CAPACITY)
  }
  self.emitters[index] = Emitter::{
    alive: true,
    count,
    speed,
    spread,
    tilt,
    gravity,
    life,
    period,
    seed,
    floor,
    trail,
    burst,
    stretch,
    phase,
    collide: collide == 1,
    restitution,
    friction,
    drag,
    settle_speed,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::clear_emitter(self : World, id : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 || !self.emitters[index].alive {
    return self.fail(ERR_NOT_FOUND)
  }
  if self.scatters[index].alive {
    return self.fail(ERR_BUSY)
  }
  self.emitters[index] = Emitter::empty()
  self.succeed()
  ERR_NONE
}

///|
fn particle_rand(index : Int32, stream : Int32, seed : Int32) -> Int32 {
  noise_hash(index + 1, stream + 11, seed) & 0xFFFF
}

///|
pub struct ParticleFlight {
  origin : Vec3
  direction : Vec3
  speed : Int32
  seconds : Int32
  gravity : Int32
  weight : Int32
}

///|
pub fn World::particle_flight(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
) -> ParticleFlight {
  self.particle_flight_from(index, item, tick, self.launch_frames(index))
}

///|
// The flight of a particle. A root launches from its own pose of the birth
// tick as it always did. An emitter on a chain launches from where the chain
// stands then, which is what `frames` keeps for the particles of a pass
// (`launch.mbt`); it is None for a root, which keeps nothing, and nothing of
// what a root does is another thing
pub fn World::particle_flight_from(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
  frames : LaunchFrames?,
) -> ParticleFlight {
  let emitter = self.emitters[index]
  let dead = fn(origin : Vec3) -> ParticleFlight {
    ParticleFlight::{
      origin,
      direction: Vec3::zero(),
      speed: 0,
      seconds: 0,
      gravity: 0,
      weight: 0,
    }
  }
  let seed = emitter.seed
  let window = if emitter.burst > 0 { emitter.burst } else { emitter.period }
  let mut birth = mul_round(particle_rand(item, 0, seed), window)
  if emitter.burst > 0 {
    birth = emitter.period - emitter.phase - birth
  }
  let age = ((tick + birth) % emitter.period + emitter.period) % emitter.period
  let life = mul_round(
    particle_rand(item, 1, seed) / 4 + 3 * ONE / 4,
    emitter.life,
  )
  // the frame an emitter on a chain leaves from is that of the birth tick. A
  // particle past its life draws nothing: it stands on the mouth as it is at
  // the tick read, the one frame every such particle of the emitter shares,
  // and so the one worked out for them all
  let (origin, turn) = match frames {
    Some(held) =>
      self.launch_frame(held, if age > life { tick } else { tick - age })
    None => {
      let (origin, launch) = self.launch_pose(index, tick - age)
      (origin, Yaw(launch.y))
    }
  }
  if age > life {
    return dead(origin)
  }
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
  let seconds = age * ONE / TICK_RATE
  let fade = mul_round(age * ONE / life, age * ONE / life)
  let travel = mul_round(speed, seconds)
  let fall = mul_round(emitter.gravity, mul_round(seconds, seconds)) / 2
  if origin.y + mul_round(direction.y, travel) - fall < emitter.floor {
    return dead(origin)
  }
  ParticleFlight::{
    origin,
    direction,
    speed,
    seconds,
    gravity: emitter.gravity,
    weight: ONE - mul_round(fade, 7 * ONE / 10),
  }
}

///|
pub fn World::particle(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
) -> (Int32, Int32, Int32, Int32) {
  let (x, y, z, weight, _, _, _) = self.particle_state_from(
    index,
    item,
    tick,
    self.launch_frames(index),
  )
  (x, y, z, weight)
}

///|
// a particle as `particle` gives it, with what a pass over the emitter's
// particles keeps (`particle_flight_from`)
pub fn World::particle_from(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
  frames : LaunchFrames?,
) -> (Int32, Int32, Int32, Int32) {
  let (x, y, z, weight, _, _, _) = self.particle_state_from(
    index, item, tick, frames,
  )
  (x, y, z, weight)
}

///|
pub fn World::particle_state(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32) {
  self.particle_state_from(index, item, tick, self.launch_frames(index))
}

///|
pub fn World::particle_state_from(
  self : World,
  index : Int32,
  item : Int32,
  tick : Int32,
  frames : LaunchFrames?,
) -> (Int32, Int32, Int32, Int32, Int32, Int32, Int32) {
  let emitter = self.emitters[index]
  if emitter.collide {
    match self.sim_state {
      Some(sim) => return sim_particle_state(sim, index, item, tick)
      None => ()
    }
  }
  let flight = self.particle_flight_from(index, item, tick, frames)
  let travel = mul_round(flight.speed, flight.seconds)
  let fall = mul_round(
      flight.gravity,
      mul_round(flight.seconds, flight.seconds),
    ) /
    2
  let drag = mul_round(flight.gravity, flight.seconds)
  (
    flight.origin.x + mul_round(flight.direction.x, travel),
    flight.origin.y + mul_round(flight.direction.y, travel) - fall,
    flight.origin.z + mul_round(flight.direction.z, travel),
    flight.weight,
    mul_round(flight.direction.x, flight.speed),
    mul_round(flight.direction.y, flight.speed) - drag,
    mul_round(flight.direction.z, flight.speed),
  )
}

///|
pub fn World::emitter_hash(self : World) -> UInt64 {
  let mut hash = 0x9E3779B97F4A7C15UL
  for slot in 0..<self.used {
    let emitter = self.emitters[slot]
    if emitter.alive {
      for
        word in [
          self.entities[slot].id(),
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
        ] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
      if emitter.collide {
        for
          word in [
            1,
            emitter.restitution,
            emitter.friction,
            emitter.drag,
            emitter.settle_speed,
          ] {
          hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
        }
      }
    }
  }
  hash
}

///|
pub fn World::particle_hash(self : World, tick : Int32) -> UInt64 {
  let mut hash = self.emitter_hash()
  for slot in 0..<self.used {
    if !self.emitters[slot].alive {
      continue
    }
    let frames = self.launch_frames(slot)
    for item in 0..<self.emitters[slot].count {
      let (x, y, z, scale) = self.particle_from(slot, item, tick, frames)
      hash = hash_u64(hash, x.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, y.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, z.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, scale.reinterpret_as_uint().to_uint64())
    }
  }
  hash
}

///|
test "emitters spray deterministic ballistic particles inside their cone" {
  let world = World::new()
  world.reset(8U)
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 2 * ONE, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(drop)
  let plain = world.state_hash()
  assert_eq(
    world.set_emitter(
      99,
      8,
      ONE,
      PI / 6,
      0,
      4 * ONE,
      60,
      120,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NOT_FOUND,
  )
  assert_eq(
    world.set_emitter(
      drop,
      0,
      ONE,
      PI / 6,
      0,
      4 * ONE,
      60,
      120,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(
      drop,
      8,
      ONE,
      PI / 6,
      0,
      4 * ONE,
      60,
      30,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(
      drop,
      MAX_PARTICLES + 1,
      ONE,
      0,
      0,
      0,
      60,
      120,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(
      drop,
      64,
      2 * ONE,
      PI / 6,
      0,
      4 * ONE,
      60,
      120,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.emitter_count(), 1)
  assert_eq(world.particle_total(), 64)
  assert_true(world.state_hash() != plain)
  for item in 0..<64 {
    let (x, y, z, scale) = world.particle(slot, item, 40)
    assert_true(x >= ONE - 12 * ONE && x <= ONE + 12 * ONE)
    assert_true(z >= -12 * ONE && z <= 12 * ONE)
    assert_true(y >= ONE && y <= 5 * ONE)
    assert_true(scale == 0 || (scale >= 3 * ONE / 10 && scale <= ONE))
    let (again_x, again_y, _, again_scale) = world.particle(slot, item, 40)
    assert_true(again_x == x && again_y == y && again_scale == scale)
  }
  assert_eq(
    world.set_emitter(drop, 64, 0, 0, 0, 0, 60, 120, 5, -16 * ONE, 0, 0, 0, 0),
    ERR_NONE,
  )
  for item in 0..<64 {
    let (x, y, z, scale) = world.particle(slot, item, 40)
    assert_eq(x, ONE)
    assert_eq(z, 0)
    assert_true(y == 2 * ONE)
    assert_true(scale == 0 || (scale >= 3 * ONE / 10 && scale <= ONE))
  }
  let (dead_x, dead_y, dead_z, dead_scale) = world.particle(slot, 0, 119)
  assert_eq(dead_x, ONE)
  assert_eq(dead_y, 2 * ONE)
  assert_eq(dead_z, 0)
  assert_true(dead_scale >= 0)
  let hash = world.particle_hash(40)
  let copy = world.copy()
  assert_eq(copy.particle_hash(40), hash)
  assert_true(world.particle_hash(41) != hash)
  assert_eq(world.snapshot_hash(40), copy.snapshot_hash(40))
  assert_eq(world.delete_entity(drop), ERR_BUSY)
  assert_eq(world.clear_emitter(drop), ERR_NONE)
  assert_eq(world.emitter_count(), 0)
  assert_eq(world.clear_emitter(drop), ERR_NOT_FOUND)
  assert_eq(world.delete_entity(drop), ERR_NONE)
}

///|
test "cone angle, tilt and gravity shape the spray" {
  let world = World::new()
  world.reset(9U)
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(drop)
  assert_eq(
    world.set_emitter(
      drop,
      96,
      2 * ONE,
      PI / 6,
      0,
      0,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let limit = cos_q(PI / 6) - ONE / 64
  for item in 0..<96 {
    let (x, y, z, _) = world.particle(slot, item, 20)
    let length = isqrt(
      x.to_int64() * x.to_int64() +
      y.to_int64() * y.to_int64() +
      z.to_int64() * z.to_int64(),
    )
    if length > 0 {
      let vertical = y.to_int64() * ONE.to_int64() / length
      assert_true(vertical >= limit.to_int64())
    }
  }
  assert_eq(
    world.set_emitter(
      drop,
      96,
      2 * ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  for item in 0..<96 {
    let (x, y, z, _) = world.particle(slot, item, 30)
    assert_true(x >= 0)
    assert_true(abs_int(y) <= 2)
    assert_eq(z, 0)
  }
  assert_eq(
    world.set_emitter(
      drop,
      96,
      2 * ONE,
      0,
      0,
      0,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let lifted = FixedArray::make(96, 0)
  for item in 0..<96 {
    let (_, lifted_y, _, _) = world.particle(slot, item, 30)
    lifted[item] = lifted_y
  }
  assert_eq(
    world.set_emitter(
      drop,
      96,
      2 * ONE,
      0,
      0,
      8 * ONE,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let mut pulled = 0
  for item in 0..<96 {
    let (fall_x, fall_y, _, _) = world.particle(slot, item, 30)
    assert_eq(fall_x, 0)
    assert_true(fall_y <= lifted[item])
    if fall_y < lifted[item] - ONE / 2 {
      pulled += 1
    }
  }
  assert_true(pulled > 24)
  let yawed = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::{ x: 0, y: PI / 2, z: 0, },
    0xFFFFFF,
  )
  let yaw_slot = world.find_index(yawed)
  assert_eq(
    world.set_emitter(
      yawed,
      32,
      2 * ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  for item in 0..<32 {
    let (x, _, z, _) = world.particle(yaw_slot, item, 30)
    assert_true(x == 0 || abs_int(x) <= ONE / 256)
    assert_true(z <= 0)
  }
  for index in 0..<4 {
    let extra = world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
      Vec3::zero(),
      0xFFFFFF,
    )
    assert_eq(
      world.set_emitter(
        extra,
        MAX_PARTICLES,
        ONE,
        0,
        0,
        0,
        60,
        60,
        3,
        -16 * ONE,
        0,
        0,
        0,
        0,
      ),
      if index < 3 {
        ERR_NONE
      } else {
        ERR_CAPACITY
      },
    )
  }
  assert_eq(world.particle_total(), 896)
}

///|
test "droplets vanish once they fall below the emitter floor" {
  let world = World::new()
  world.reset(2U)
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(drop)
  assert_eq(
    world.set_emitter(
      drop,
      32,
      ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      17 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(
      drop,
      32,
      ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      ONE / 2,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  for item in 0..<32 {
    let (_, y, _, scale) = world.particle(slot, item, 30)
    assert_true(scale == 0)
    assert_true(y == 0)
  }
  assert_eq(
    world.set_emitter(drop, 32, ONE, 0, PI / 2, 0, 60, 60, 3, -ONE, 0, 0, 0, 0),
    ERR_NONE,
  )
  let mut alive = 0
  for item in 0..<32 {
    let (_, _, _, scale) = world.particle(slot, item, 30)
    if scale > 0 {
      alive += 1
    }
  }
  assert_true(alive > 20)
}

///|
test "particle trails sample earlier ticks with shrinking ghosts" {
  let world = World::new()
  world.reset(4U)
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(drop)
  assert_eq(
    world.set_emitter(
      drop,
      16,
      2 * ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      -16 * ONE,
      9,
      0,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(
      drop,
      16,
      2 * ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      -16 * ONE,
      2,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.emitter(slot).trail(), 2)
  let mut checked = 0
  for item in 0..<16 {
    let (now_x, _, _, now_scale) = world.particle(slot, item, 40)
    let (back_x, _, _, back_scale) = world.particle(slot, item, 38)
    if now_scale > 0 && back_scale > 0 {
      checked += 1
      assert_true(now_x >= back_x)
      assert_true(now_scale <= back_scale)
    }
  }
  assert_true(checked > 4)
}

///|
test "particles launch from the pose their emitter had when they were born" {
  let world = World::new()
  world.reset(37U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(nozzle)
  assert_eq(
    world.set_emitter(
      nozzle,
      8,
      ONE,
      0,
      PI / 2,
      0,
      60,
      60,
      3,
      -4 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      1,
      nozzle,
      TRACK_ROTATION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      track_keys([0, 0, 0, 0, 60, 0, PI / 2, 0]),
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      2,
      nozzle,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      track_keys([0, 0, 0, 0, 60, 2 * ONE, 0, 0]),
      2,
    ),
    ERR_NONE,
  )
  let copy = world.copy()
  copy.evaluate(30)
  let mut alive = 0
  let mut earlier = 0
  for item in 0..<8 {
    let (x, y, z, alpha) = copy.particle(slot, item, 30)
    if alpha == 0 {
      continue
    }
    alive += 1
    let age = (30 + mul_round(particle_rand(item, 0, 3), 60)) % 60
    let born = clamp(30 - age, 0, 60)
    let fraction = born * ONE / 60
    let origin = Vec3::{ x: mul_round(fraction, 2 * ONE), y: 0, z: 0, }
    let launch = Vec3::{ x: ONE, y: 0, z: 0, }.rotate(Vec3::{
      x: 0,
      y: mul_round(fraction, PI / 2),
      z: 0,
    })
    let speed = mul_round(particle_rand(item, 4, 3) * 3 / 5 + 7 * ONE / 10, ONE)
    let travel = mul_round(speed, age * ONE / TICK_RATE)
    let reach = abs_int(x - origin.x - mul_round(launch.x, travel)) +
      abs_int(z - origin.z - mul_round(launch.z, travel))
    assert_true(reach < ONE / 256)
    assert_true(abs_int(y) < ONE / 256)
    if born != 30 {
      earlier += 1
    }
  }
  assert_true(alive >= 2)
  // a jet from a turning, moving nozzle is not one rigid ray
  assert_true(earlier > 0)
  // a world that was never evaluated still launches from the current pose
  let (x, _, z, _) = world.particle(slot, 0, 30)
  assert_eq(z, 0)
  assert_true(x > 0)
}
