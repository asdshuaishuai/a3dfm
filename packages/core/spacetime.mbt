///|
pub const METRIC_SCHWARZSCHILD : Int32 = 0

///|
pub const MIN_STRUCTURE_RADIUS : Int32 = ONE / 16

///|
pub const MAX_STRUCTURE_RADIUS : Int32 = 2 * ONE

///|
pub const MAX_STRUCTURE_EXTENT : Int32 = 2 * MAX_COORD

///|
pub const CELESTIAL_ACCRETION_DISK : Int32 = 0

///|
pub const MIN_DISK_INNER : Int32 = 3 * ONE / 2

///|
pub const MAX_DISK_INNER : Int32 = 8 * ONE

///|
pub const MIN_DISK_OUTER : Int32 = 2 * ONE

///|
pub const MAX_DISK_OUTER : Int32 = 16 * ONE

///|
pub const MIN_CELESTIAL_TEMPERATURE : Int32 = 1000

///|
pub const MAX_CELESTIAL_TEMPERATURE : Int32 = 40_000

///|
// a region of the world whose geometry is not flat. A ray is integrated through
// it instead of drawn straight, and one that never comes back is all a black hole is
pub struct SpaceTime {
  alive : Bool
  id : Int32
  metric : Int32
  radius : Int32
  extent : Int32
}

///|
// matter inside a structure that follows the physics of its kind of celestial body:
// an accretion disk is a thin Keplerian flow of emitting plasma
pub struct Celestial {
  alive : Bool
  id : Int32
  kind : Int32
  inner : Int32
  outer : Int32
  temperature : Int32
  brightness : Int32
  time_scale : Int32
  loop_ticks : Int32
  turbulence : Int32
}

///|
pub fn SpaceTime::empty() -> SpaceTime {
  SpaceTime::{ alive: false, id: 0, metric: 0, radius: 0, extent: 0, }
}

///|
pub fn Celestial::empty() -> Celestial {
  Celestial::{
    alive: false,
    id: 0,
    kind: 0,
    inner: 0,
    outer: 0,
    temperature: 0,
    brightness: 0,
    time_scale: 0,
    loop_ticks: 0,
    turbulence: 0,
  }
}

///|
pub fn World::space_time(self : World) -> SpaceTime {
  self.space_time
}

///|
pub fn SpaceTime::alive(self : SpaceTime) -> Bool {
  self.alive
}

///|
pub fn SpaceTime::id(self : SpaceTime) -> Int32 {
  self.id
}

///|
pub fn SpaceTime::metric(self : SpaceTime) -> Int32 {
  self.metric
}

///|
pub fn SpaceTime::radius(self : SpaceTime) -> Int32 {
  self.radius
}

///|
pub fn SpaceTime::extent(self : SpaceTime) -> Int32 {
  self.extent
}

///|
pub fn World::celestial(self : World) -> Celestial {
  self.celestial
}

///|
pub fn Celestial::alive(self : Celestial) -> Bool {
  self.alive
}

///|
pub fn Celestial::id(self : Celestial) -> Int32 {
  self.id
}

///|
pub fn Celestial::kind(self : Celestial) -> Int32 {
  self.kind
}

///|
pub fn Celestial::inner(self : Celestial) -> Int32 {
  self.inner
}

///|
pub fn Celestial::outer(self : Celestial) -> Int32 {
  self.outer
}

///|
pub fn Celestial::temperature(self : Celestial) -> Int32 {
  self.temperature
}

///|
pub fn Celestial::brightness(self : Celestial) -> Int32 {
  self.brightness
}

///|
pub fn Celestial::time_scale(self : Celestial) -> Int32 {
  self.time_scale
}

///|
pub fn Celestial::loop_ticks(self : Celestial) -> Int32 {
  self.loop_ticks
}

///|
pub fn Celestial::turbulence(self : Celestial) -> Int32 {
  self.turbulence
}

///|
pub fn World::set_space_time(
  self : World,
  id : Int32,
  metric : Int32,
  radius : Int32,
  extent : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  // matter stays with the structure it is in: move the structure and the matter
  // has to be cleared first
  if self.celestial.alive && self.celestial.id != id {
    return self.fail(ERR_BUSY)
  }
  if metric != METRIC_SCHWARZSCHILD ||
    radius < MIN_STRUCTURE_RADIUS ||
    radius > MAX_STRUCTURE_RADIUS ||
    extent < 4 * radius ||
    extent > MAX_STRUCTURE_EXTENT {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.space_time = SpaceTime::{ alive: true, id, metric, radius, extent, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::space_time_index(self : World) -> Int32 {
  if self.space_time.alive {
    self.find_index(self.space_time.id)
  } else {
    -1
  }
}

///|
pub fn World::space_time_model(self : World) -> Mat4? {
  let index = self.space_time_index()
  if index < 0 {
    None
  } else {
    Some(self.world_matrix(index))
  }
}

///|
pub fn World::clear_space_time(self : World, id : Int32) -> Int32 {
  if !self.space_time.alive || self.space_time.id != id {
    return self.fail(ERR_NOT_FOUND)
  }
  if self.celestial.alive {
    return self.fail(ERR_BUSY)
  }
  self.space_time = SpaceTime::empty()
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_celestial(
  self : World,
  id : Int32,
  kind : Int32,
  inner : Int32,
  outer : Int32,
  temperature : Int32,
  brightness : Int32,
  time_scale : Int32,
  loop_ticks : Int32,
  turbulence : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  // matter is only ever met along a ray that a structure bent: a celestial body
  // sits on the carrier of the one structure
  if !self.space_time.alive || self.space_time.id != id {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind != CELESTIAL_ACCRETION_DISK ||
    inner < MIN_DISK_INNER ||
    inner > MAX_DISK_INNER ||
    outer < MIN_DISK_OUTER ||
    outer > MAX_DISK_OUTER ||
    outer < inner ||
    temperature < MIN_CELESTIAL_TEMPERATURE ||
    temperature > MAX_CELESTIAL_TEMPERATURE ||
    brightness < 0 ||
    brightness > 16 * ONE ||
    time_scale < 0 ||
    time_scale > 64 * ONE ||
    loop_ticks < 0 ||
    loop_ticks > MAX_TICK ||
    turbulence < 0 ||
    turbulence > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.celestial = Celestial::{
    alive: true,
    id,
    kind,
    inner,
    outer,
    temperature,
    brightness,
    time_scale,
    loop_ticks,
    turbulence,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::celestial_index(self : World) -> Int32 {
  if self.celestial.alive {
    self.find_index(self.celestial.id)
  } else {
    -1
  }
}

///|
pub fn World::celestial_model(self : World) -> Mat4? {
  let index = self.celestial_index()
  if index < 0 {
    None
  } else {
    Some(self.world_matrix(index))
  }
}

///|
pub fn World::clear_celestial(self : World, id : Int32) -> Int32 {
  if !self.celestial.alive || self.celestial.id != id {
    return self.fail(ERR_NOT_FOUND)
  }
  self.celestial = Celestial::empty()
  self.succeed()
  ERR_NONE
}

///|
pub fn World::structure_hash(self : World) -> UInt64 {
  let mut hash = 0x5A1B0C7E3D9F4268UL
  if self.space_time.alive {
    let structure = self.space_time
    for
      word in [
        structure.id,
        structure.metric,
        structure.radius,
        structure.extent,
      ] {
      hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
    }
  }
  if self.celestial.alive {
    let matter = self.celestial
    for
      word in [
        matter.id,
        matter.kind,
        matter.inner,
        matter.outer,
        matter.temperature,
        matter.brightness,
        matter.time_scale,
        matter.loop_ticks,
        matter.turbulence,
      ] {
      hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
    }
  }
  hash
}

///|
test "a structure attaches to an entity, validates its inputs and guards deletion" {
  let world = World::new()
  world.reset(23U)
  let host = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x000000,
  )
  let plain = world.state_hash()
  assert_false(world.space_time().alive())
  assert_eq(world.clear_space_time(host), ERR_NOT_FOUND)
  assert_eq(
    world.set_space_time(99, METRIC_SCHWARZSCHILD, ONE, 8 * ONE),
    ERR_NOT_FOUND,
  )
  assert_eq(world.state_hash(), plain)
  // without a structure there is nothing to bend a ray, so matter has nowhere to be met
  assert_eq(
    world.set_celestial(
      host,
      CELESTIAL_ACCRETION_DISK,
      3 * ONE,
      9 * ONE,
      5500,
      ONE,
      ONE,
      0,
      ONE,
    ),
    ERR_INVALID_VALUE,
  )
  let structure = fn(metric : Int32, radius : Int32, extent : Int32) -> Int32 {
    world.set_space_time(host, metric, radius, extent)
  }
  assert_eq(structure(1, ONE, 8 * ONE), ERR_INVALID_VALUE)
  assert_eq(structure(METRIC_SCHWARZSCHILD, 0, 8 * ONE), ERR_INVALID_VALUE)
  assert_eq(
    structure(METRIC_SCHWARZSCHILD, MAX_STRUCTURE_RADIUS + 1, 8 * ONE),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    structure(METRIC_SCHWARZSCHILD, ONE, 4 * ONE - 1),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    structure(METRIC_SCHWARZSCHILD, ONE, MAX_STRUCTURE_EXTENT + 1),
    ERR_INVALID_VALUE,
  )
  assert_false(world.space_time().alive())
  assert_eq(world.state_hash(), plain)
  // a bare structure is a lens with nothing in it
  assert_eq(structure(METRIC_SCHWARZSCHILD, ONE, 8 * ONE), ERR_NONE)
  assert_true(world.space_time().alive())
  assert_false(world.celestial().alive())
  assert_true(world.state_hash() != plain)
  assert_eq(world.space_time().id(), host)
  assert_eq(world.space_time().radius(), ONE)
  assert_eq(world.space_time().extent(), 8 * ONE)
  let bare = world.state_hash()
  let probe = fn(bad : FixedArray[Int32]) -> Int32 {
    world.set_celestial(
      host,
      bad[0],
      bad[1],
      bad[2],
      bad[3],
      bad[4],
      bad[5],
      bad[6],
      bad[7],
    )
  }
  let good = [
    CELESTIAL_ACCRETION_DISK,
    3 * ONE,
    9 * ONE,
    5500,
    ONE,
    ONE,
    0,
    ONE,
  ]
  let low = [
    -1,
    MIN_DISK_INNER - 1,
    MIN_DISK_OUTER - 1,
    MIN_CELESTIAL_TEMPERATURE - 1,
    -1,
    -1,
    -1,
    -1,
  ]
  let high = [
    1,
    MAX_DISK_INNER + 1,
    MAX_DISK_OUTER + 1,
    MAX_CELESTIAL_TEMPERATURE + 1,
    17 * ONE,
    65 * ONE,
    MAX_TICK + 1,
    2 * ONE,
  ]
  for part in 0..<8 {
    let below = FixedArray::makei(8, fn(index : Int32) -> Int32 { good[index] })
    let above = FixedArray::makei(8, fn(index : Int32) -> Int32 { good[index] })
    below[part] = low[part]
    above[part] = high[part]
    assert_eq(probe(below), ERR_INVALID_VALUE)
    assert_eq(probe(above), ERR_INVALID_VALUE)
    assert_false(world.celestial().alive())
    assert_eq(world.state_hash(), bare)
  }
  let outside = FixedArray::makei(8, fn(index : Int32) -> Int32 { good[index] })
  outside[1] = 4 * ONE
  outside[2] = 3 * ONE
  assert_eq(probe(outside), ERR_INVALID_VALUE)
  outside[2] = 2 * ONE
  assert_eq(probe(outside), ERR_INVALID_VALUE)
  outside[2] = 4 * ONE
  assert_eq(probe(outside), ERR_NONE)
  assert_eq(world.clear_space_time(host), ERR_BUSY)
  assert_eq(world.delete_entity(host), ERR_BUSY)
  // matter has to leave with its structure, and the structure cannot move out from
  // under matter that is still there
  let other = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0,
  )
  assert_eq(
    world.set_space_time(other, METRIC_SCHWARZSCHILD, ONE, 8 * ONE),
    ERR_BUSY,
  )
  assert_eq(world.clear_celestial(host + 1), ERR_NOT_FOUND)
  assert_eq(world.clear_celestial(host), ERR_NONE)
  assert_eq(world.clear_celestial(host), ERR_NOT_FOUND)
  assert_eq(world.clear_space_time(host), ERR_NONE)
  assert_eq(world.clear_space_time(host), ERR_NOT_FOUND)
  assert_eq(world.structure_hash(), World::new().structure_hash())
  assert_eq(world.delete_entity(host), ERR_NONE)
  world.reset(23U)
  assert_false(world.space_time().alive())
  assert_false(world.celestial().alive())
}

///|
test "a structure replaces the one before it, matter replaces the matter before it, and both keep the extreme ends of their ranges" {
  let world = World::new()
  world.reset(29U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let first = world.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0)
  let second = world.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0)
  assert_eq(
    world.set_space_time(
      first,
      METRIC_SCHWARZSCHILD,
      MIN_STRUCTURE_RADIUS,
      MAX_STRUCTURE_EXTENT,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_celestial(
      first,
      CELESTIAL_ACCRETION_DISK,
      MIN_DISK_INNER,
      MIN_DISK_OUTER,
      MIN_CELESTIAL_TEMPERATURE,
      0,
      0,
      0,
      ONE,
    ),
    ERR_NONE,
  )
  let with_first = world.state_hash()
  // matter on another carrier is refused while the structure sits on the first
  assert_eq(
    world.set_celestial(
      second,
      CELESTIAL_ACCRETION_DISK,
      3 * ONE,
      9 * ONE,
      5500,
      ONE,
      ONE,
      0,
      ONE,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.clear_celestial(first), ERR_NONE)
  assert_eq(
    world.set_space_time(
      second,
      METRIC_SCHWARZSCHILD,
      MAX_STRUCTURE_RADIUS,
      MAX_STRUCTURE_EXTENT,
    ),
    ERR_NONE,
  )
  assert_eq(world.space_time().id(), second)
  assert_eq(world.delete_entity(first), ERR_NONE)
  assert_true(world.state_hash() != with_first)
  assert_eq(
    world.set_celestial(
      second,
      CELESTIAL_ACCRETION_DISK,
      MAX_DISK_INNER,
      MAX_DISK_OUTER,
      MAX_CELESTIAL_TEMPERATURE,
      16 * ONE,
      64 * ONE,
      MAX_TICK,
      ONE,
    ),
    ERR_NONE,
  )
  assert_eq(world.celestial().temperature(), MAX_CELESTIAL_TEMPERATURE)
  let copy = world.copy()
  assert_eq(copy.structure_hash(), world.structure_hash())
  assert_eq(copy.celestial().outer(), MAX_DISK_OUTER)
  assert_eq(world.delete_entity(second), ERR_BUSY)
  assert_eq(world.clear_celestial(second), ERR_NONE)
  assert_eq(world.clear_space_time(second), ERR_NONE)
  assert_eq(world.delete_entity(second), ERR_NONE)
}
