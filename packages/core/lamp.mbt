///|
pub const MAX_LAMPS : Int32 = 3

///|
pub struct Lamp {
  alive : Bool
  color : Int32
  intensity : Int32
}

///|
pub fn Lamp::empty() -> Lamp {
  Lamp::{ alive: false, color: 0xFFFFFF, intensity: ONE, }
}

///|
pub fn World::lamp(self : World, index : Int32) -> Lamp {
  self.lamps[index]
}

///|
pub fn Lamp::alive(self : Lamp) -> Bool {
  self.alive
}

///|
pub fn Lamp::color(self : Lamp) -> Int32 {
  self.color
}

///|
pub fn Lamp::intensity(self : Lamp) -> Int32 {
  self.intensity
}

///|
pub fn World::lamp_count(self : World) -> Int32 {
  let mut count = 0
  for lamp in self.lamps {
    if lamp.alive {
      count += 1
    }
  }
  count
}

///|
pub fn World::set_lamp(
  self : World,
  id : Int32,
  color : Int32,
  intensity : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if !valid_color(color) || intensity < 0 || intensity > 8 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if !self.lamps[index].alive && self.lamp_count() >= MAX_LAMPS {
    return self.fail(ERR_CAPACITY)
  }
  self.lamps[index] = Lamp::{ alive: true, color, intensity, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::clear_lamp(self : World, id : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 || !self.lamps[index].alive {
    return self.fail(ERR_NOT_FOUND)
  }
  self.lamps[index] = Lamp::empty()
  self.succeed()
  ERR_NONE
}

///|
pub fn World::lamp_hash(self : World) -> UInt64 {
  let mut hash = 0x7B1D3E9F52A6C80DUL
  for slot in 0..<self.capacity {
    let lamp = self.lamps[slot]
    if lamp.alive {
      for word in [self.entities[slot].id(), lamp.color, lamp.intensity] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
    }
  }
  hash
}

///|
test "lamps attach to entities, validate their inputs and guard deletion" {
  let world = World::new()
  world.reset(19U)
  let bulb = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 2 * ONE, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let plain = world.state_hash()
  assert_eq(world.lamp_count(), 0)
  assert_eq(world.set_lamp(99, 0xFFFFFF, ONE), ERR_NOT_FOUND)
  assert_eq(world.set_lamp(bulb, 0x1FFFFFF, ONE), ERR_INVALID_VALUE)
  assert_eq(world.set_lamp(bulb, -1, ONE), ERR_INVALID_VALUE)
  assert_eq(world.set_lamp(bulb, 0xFFFFFF, 9 * ONE), ERR_INVALID_VALUE)
  assert_eq(world.set_lamp(bulb, 0xFFFFFF, -1), ERR_INVALID_VALUE)
  assert_eq(world.lamp_count(), 0)
  assert_eq(world.state_hash(), plain)
  assert_eq(world.set_lamp(bulb, 0xFFD9A8, 3 * ONE / 2), ERR_NONE)
  assert_eq(world.lamp_count(), 1)
  assert_true(world.state_hash() != plain)
  assert_eq(world.lamp(world.find_index(bulb)).color(), 0xFFD9A8)
  assert_eq(world.lamp(world.find_index(bulb)).intensity(), 3 * ONE / 2)
  let others = [
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
  ]
  // the bulb already counts, so only two more fit
  assert_eq(world.set_lamp(others[0], 0xFFFFFF, ONE), ERR_NONE)
  assert_eq(world.set_lamp(others[1], 0xFFFFFF, ONE), ERR_NONE)
  assert_eq(world.lamp_count(), 3)
  assert_eq(world.set_lamp(others[2], 0xFFFFFF, ONE), ERR_CAPACITY)
  assert_eq(world.set_lamp(others[1], 0xFFFFFF, 2 * ONE), ERR_NONE)
  assert_eq(world.lamp_count(), 3)
  assert_eq(world.lamp(world.find_index(others[1])).intensity(), 2 * ONE)
  assert_eq(world.delete_entity(others[0]), ERR_BUSY)
  assert_eq(world.clear_lamp(others[0]), ERR_NONE)
  assert_eq(world.clear_lamp(others[0]), ERR_NOT_FOUND)
  assert_eq(world.delete_entity(others[0]), ERR_NONE)
  assert_eq(world.set_lamp(others[2], 0x8080FF, ONE / 2), ERR_NONE)
  let copy = world.copy()
  assert_eq(copy.lamp_count(), 3)
  assert_eq(copy.lamp_hash(), world.lamp_hash())
  world.reset(19U)
  assert_eq(world.lamp_count(), 0)
}
