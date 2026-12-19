///|
fn track_keys(values : Array[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(values.length(), fn(index : Int32) { values[index] })
}

///|
fn wide_keys(values : Array[Int64]) -> FixedArray[Int64] {
  FixedArray::makei(values.length(), fn(index : Int32) { values[index] })
}

///|
fn position_at(world : World, tick : Int32) -> Vec3 {
  let copy = world.copy()
  copy.evaluate(tick)
  copy.entity_anchored(0)
}

///|
fn near_int(actual : Int32, expected : Int32, tolerance : Int32) -> Bool {
  abs_int(actual - expected) <= tolerance
}

///|
test "keyframe tracks interpolate on integer ticks and honour their loop mode" {
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(world.track_count(), 1)
  assert_eq(position_at(world, 0).x, 0)
  assert_eq(position_at(world, 30).x, ONE / 2)
  assert_eq(position_at(world, 60).x, ONE)
  assert_eq(position_at(world, 90).x, ONE)
  assert_eq(position_at(world, 5_000_000).x, ONE)
  assert_eq(world.entity(0).position().x, 0)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 90).x, ONE / 2)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_PINGPONG,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 90).x, ONE / 2)
  assert_eq(position_at(world, 120).x, 0)
  assert_eq(position_at(world, 150).x, ONE / 2)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      30,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 30).x, 0)
  assert_eq(position_at(world, 60).x, ONE / 2)
  assert_eq(position_at(world, 90).x, ONE)
}

///|
test "smooth tracks ease in and out between keys" {
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SMOOTH,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 15).x, 10_240)
  assert_eq(position_at(world, 30).x, 32_768)
  assert_eq(position_at(world, 45).x, 55_296)
  assert_eq(position_at(world, 60).x, ONE)
}

///|
test "orbit tracks follow an ellipse with a fixed period" {
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, ONE / 2, 0, ONE, 2 * ONE, 120, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let start = position_at(world, 0)
  let quarter = position_at(world, 30)
  let half = position_at(world, 60)
  assert_true(near_int(start.x, ONE, 16))
  assert_true(near_int(start.y, ONE / 2, 16))
  assert_true(near_int(start.z, 0, 16))
  assert_true(near_int(quarter.x, 0, 64))
  assert_true(near_int(quarter.z, 2 * ONE, 64))
  assert_true(near_int(half.x, -ONE, 16))
  assert_true(near_int(position_at(world, 120).x, start.x, 16))
  let turned = track_keys([0, ONE / 2, 0, ONE, 2 * ONE, 120, 0, PI / 2])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      turned,
      2,
    ),
    ERR_NONE,
  )
  let yawed = position_at(world, 0)
  assert_true(near_int(yawed.x, 0, 64))
  assert_true(near_int(yawed.z, ONE, 16))
  assert_true(near_int(position_at(world, 30).z, 2 * ONE, 64) == false)
}

///|
test "tracks bind stable ids and reject invalid input" {
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  let place = fn(
    id : Int32,
    target : Int32,
    property : Int32,
    kind : Int32,
    data : FixedArray[Int32],
    count : Int32,
  ) -> Int32 {
    world.set_track(
      id,
      target,
      property,
      kind,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      data,
      count,
    )
  }
  assert_eq(
    place(0, orb, TRACK_POSITION, TRACK_KEYS, keys, 2),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(MAX_TRACKS + 1, orb, TRACK_POSITION, TRACK_KEYS, keys, 2),
    ERR_INVALID_VALUE,
  )
  assert_eq(place(1, 99, TRACK_POSITION, TRACK_KEYS, keys, 2), ERR_NOT_FOUND)
  assert_eq(
    place(1, WORLD_TARGET, TRACK_SCALE, TRACK_KEYS, keys, 2),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(1, orb, TRACK_CAMERA_POSITION, TRACK_KEYS, keys, 2),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      track_keys([0, 0, 0, 0, 30, ONE, 0, 0, 30, ONE, 0, 0]),
      3,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      track_keys([0, 0, 0, 0, 90, ONE, 0, 0]),
      2,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(
      1,
      orb,
      TRACK_SCALE,
      TRACK_KEYS,
      track_keys([0, 0, ONE, ONE, 60, ONE, ONE, ONE]),
      2,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    place(
      1,
      orb,
      TRACK_OPACITY,
      TRACK_ORBIT,
      track_keys([0, 0, 0, ONE, 0, 60, 0, 0]),
      2,
    ),
    ERR_INVALID_VALUE,
  )
  // an absolute orbit may centre anywhere in the world, as long as what it
  // reaches stays inside it: a unit past the edge is refused, a unit inside
  // the edge is not
  let wide_orbit = fn(centre : Int64) -> FixedArray[Int64] {
    wide_keys([centre, 0L, 0L, ONE.to_int64(), 0L, 60L, 0L, 0L])
  }
  assert_eq(
    world.set_track_periodic_at(
      1,
      orb,
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      wide_orbit(MAX_WORLD),
      2,
      false,
      Vec3::zero(),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.track_count(), 0)
  assert_eq(
    world.set_track_periodic_at(
      1,
      orb,
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      wide_orbit(MAX_WORLD - ONE.to_int64()),
      2,
      false,
      Vec3::zero(),
    ),
    ERR_NONE,
  )
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(world.track_count(), 0)
  assert_eq(
    place(
      1,
      orb,
      TRACK_OPACITY,
      TRACK_KEYS,
      track_keys([0, ONE, 0, 0, 60, 0, 0, 0]),
      2,
    ),
    ERR_NONE,
  )
  assert_eq(world.delete_entity(orb), ERR_BUSY)
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(world.track_count(), 0)
  assert_eq(world.delete_entity(orb), ERR_NONE)
  assert_eq(world.clear_track(1), ERR_NOT_FOUND)
}

///|
test "evaluation is a pure function of the tick" {
  let plain = World::new()
  plain.reset(3U)
  let orb = plain.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let world = plain.copy()
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let authored = world.state_hash()
  let first = world.copy()
  first.evaluate(17)
  let second = world.copy()
  second.evaluate(17)
  assert_eq(first.snapshot_hash(17), second.snapshot_hash(17))
  assert_eq(world.snapshot_hash(17), world.snapshot_hash(17))
  let third = world.copy()
  third.evaluate(18)
  assert_true(first.snapshot_hash(17) != third.snapshot_hash(18))
  assert_true(world.state_hash() == authored)
  assert_true(world.entity(0).position().x == 0)
  assert_true(plain.state_hash() != world.state_hash())
}

///|
test "world tracks move the camera and the light" {
  let world = World::new()
  world.reset(2U)
  let orbit = track_keys([0, ONE, 0, 4 * ONE, 0, 240, 0, 0])
  assert_eq(
    world.set_track(
      1,
      WORLD_TARGET,
      TRACK_CAMERA_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      240,
      0,
      false,
      orbit,
      2,
    ),
    ERR_NONE,
  )
  let look = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      2,
      WORLD_TARGET,
      TRACK_CAMERA_TARGET,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      look,
      2,
    ),
    ERR_NONE,
  )
  let lamp = track_keys([0, -ONE, 2 * ONE, 0, 60, ONE, 2 * ONE, 0])
  assert_eq(
    world.set_track(
      3,
      WORLD_TARGET,
      TRACK_LIGHT_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      lamp,
      2,
    ),
    ERR_NONE,
  )
  let copy = world.copy()
  copy.evaluate(30)
  assert_true(near_int(copy.camera_position_anchored().x, 185_364, 64))
  assert_true(near_int(copy.camera_position_anchored().y, ONE, 16))
  assert_true(near_int(copy.camera_position_anchored().z, 0, 64))
  assert_true(near_int(copy.camera_target_anchored().x, ONE / 2, 16))
  assert_true(near_int(copy.light_position_anchored().x, 0, 16))
  assert_true(near_int(copy.light_position_anchored().y, 2 * ONE, 16))
  assert_eq(world.camera_position_anchored().x, 6 * ONE)
}

///|
test "track samples report value velocity and loop phase" {
  let world = World::new()
  world.reset(4U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      10,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let output = FixedArray::make(TRACK_SAMPLE_WORDS * 2, 0)
  assert_eq(world.track_samples(40, output), 1)
  assert_eq(output[0], 1)
  assert_eq(output[1], orb)
  assert_eq(output[2], TRACK_POSITION)
  // the value is a low and a high word per axis, then the velocity, the local
  // tick, the loop index and the relative flag
  assert_true(near_int(output[4], ONE / 2, 16))
  assert_eq(output[5], 0)
  assert_eq(output[6], 0)
  assert_true(near_int(output[10], ONE, 64))
  assert_eq(output[11], 0)
  assert_eq(output[13], 30)
  assert_eq(output[14], 0)
  assert_eq(output[15], 0)
  assert_eq(world.track_samples(100, output), 1)
  assert_eq(output[13], 30)
  assert_eq(output[14], 1)
  let scalar = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      2,
      orb,
      TRACK_OPACITY,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      scalar,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(world.track_samples(30, output), 2)
  assert_true(near_int(output[TRACK_SAMPLE_WORDS + 4], ONE / 2, 16))
  assert_eq(output[1], orb)
}

///|
test "spring tracks overshoot when underdamped and settle without overshoot when overdamped" {
  let world = World::new()
  world.reset(31U)
  let flap = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE / 4, y: ONE / 4, z: ONE / 4, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(flap)
  let spring = fn(id : Int32, keys : FixedArray[Int32]) -> Int32 {
    world.set_track(
      id,
      flap,
      TRACK_ROTATION,
      TRACK_SPRING,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      2,
    )
  }
  let under = track_keys([0, 0, 0, 0, ONE, 0, 16 * ONE, ONE / 2])
  assert_eq(
    spring(1, track_keys([0, 0, 0, 0, ONE, 0, 16 * ONE])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    spring(1, track_keys([0, 0, 0, 0, ONE, 0, 0, ONE / 2])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    spring(1, track_keys([0, 0, 0, 0, ONE, 0, 16 * ONE, 5 * ONE])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    spring(1, track_keys([0, 0, 0, 0, 40 * ONE, 0, 16 * ONE, ONE / 2])),
    ERR_INVALID_VALUE,
  )
  assert_eq(spring(1, under), ERR_NONE)
  world.evaluate(0)
  assert_eq(world.entities[slot].rotation().y, 0)
  let mut peak = 0
  for tick in 1..<=60 {
    world.evaluate(tick)
    let value = world.entities[slot].rotation().y
    if value > peak {
      peak = value
    }
  }
  assert_true(peak > ONE + ONE / 10 && peak < ONE + ONE / 4)
  world.evaluate(120)
  assert_true(abs_int(world.entities[slot].rotation().y - ONE) < ONE / 64)
  assert_eq(
    spring(1, track_keys([0, 0, 0, 0, ONE, 0, 16 * ONE, 2 * ONE])),
    ERR_NONE,
  )
  let mut previous = 0
  for tick in 1..<=60 {
    world.evaluate(tick)
    let value = world.entities[slot].rotation().y
    // fixed-point exp(−x) quantises to a 1 LSB stair near the asymptote
    assert_true(value + 2 >= previous && value <= ONE)
    previous = value
  }
  world.evaluate(120)
  assert_true(abs_int(world.entities[slot].rotation().y - ONE) < ONE / 64)
  world.evaluate(9)
  let once = world.entities[slot].rotation().y
  world.evaluate(40)
  world.evaluate(9)
  assert_eq(world.entities[slot].rotation().y, once)
  assert_eq(world.copy().snapshot_hash(9), world.snapshot_hash(9))
}

///|
test "noise tracks wander inside their amplitude, stay continuous and replay exactly" {
  let world = World::new()
  world.reset(32U)
  let mote = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(mote)
  let noise = fn(keys : FixedArray[Int32], count : Int32) -> Int32 {
    world.set_track(
      1,
      mote,
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      240,
      0,
      false,
      keys,
      count,
    )
  }
  let good = track_keys([0, 0, 0, ONE, ONE / 2, ONE / 4, ONE, 2, 7, 0, 0, 0])
  assert_eq(
    noise(track_keys([0, 0, 0, ONE, ONE / 2, ONE / 4]), 2),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    noise(track_keys([0, 0, 0, ONE, ONE / 2, ONE / 4, 0, 2, 7, 0, 0, 0]), 3),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    noise(track_keys([0, 0, 0, ONE, ONE / 2, ONE / 4, ONE, 0, 7, 0, 0, 0]), 3),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    noise(track_keys([0, 0, 0, ONE, ONE / 2, ONE / 4, ONE, 5, 7, 0, 0, 0]), 3),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    noise(track_keys([0, 0, 0, ONE, -ONE / 2, ONE / 4, ONE, 2, 7, 0, 0, 0]), 3),
    ERR_INVALID_VALUE,
  )
  assert_eq(noise(good, 3), ERR_NONE)
  world.evaluate(0)
  let mut previous = world.entity_anchored(slot)
  let mut travel = 0
  for tick in 1..<=120 {
    world.evaluate(tick)
    let value = world.entity_anchored(slot)
    assert_true(abs_int(value.x) <= 3 * ONE / 2 + ONE / 64)
    assert_true(abs_int(value.y) <= 3 * ONE / 4 + ONE / 64)
    assert_true(abs_int(value.z) <= 3 * ONE / 8 + ONE / 64)
    assert_true(abs_int(value.x - previous.x) <= ONE / 8)
    assert_true(abs_int(value.y - previous.y) <= ONE / 16)
    if tick > 0 && value.x != previous.x {
      travel += 1
    }
    previous = value
  }
  assert_true(travel > 100)
  world.evaluate(77)
  let once = world.entity_anchored(slot)
  world.evaluate(200)
  world.evaluate(77)
  assert_eq(world.entity_anchored(slot).x, once.x)
  assert_eq(world.entity_anchored(slot).z, once.z)
}

///|
test "material tracks animate roughness, transmission and colour inside their ranges" {
  let world = World::new()
  world.reset(33U)
  let pane = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 8, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(pane)
  let key = fn(
    id : Int32,
    property : Int32,
    keys : FixedArray[Int32],
  ) -> Int32 {
    world.set_track(
      id,
      pane,
      property,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    )
  }
  assert_eq(
    key(1, TRACK_ROUGHNESS, track_keys([0, 3 * ONE / 2, 0, 0, 60, ONE, 0, 0])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    key(1, TRACK_COLOR, track_keys([0, 0, 2 * ONE, 0, 60, ONE, 0, 0])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    key(1, TRACK_ROUGHNESS, track_keys([0, ONE / 10, 0, 0, 60, ONE, 0, 0])),
    ERR_NONE,
  )
  assert_eq(
    key(2, TRACK_TRANSMISSION, track_keys([0, 0, 0, 0, 60, ONE / 2, 0, 0])),
    ERR_NONE,
  )
  assert_eq(
    key(3, TRACK_COLOR, track_keys([0, ONE, 0, 0, 60, 0, 0, ONE])),
    ERR_NONE,
  )
  world.evaluate(0)
  assert_eq(world.entities[slot].roughness(), ONE / 10)
  assert_eq(world.entities[slot].transmission(), 0)
  assert_eq(world.entities[slot].color(), 0xFF0000)
  let start = world.snapshot_hash(0)
  world.evaluate(30)
  assert_true(
    abs_int(world.entities[slot].roughness() - 11 * ONE / 20) < ONE / 64,
  )
  assert_true(abs_int(world.entities[slot].transmission() - ONE / 4) < ONE / 64)
  assert_eq(world.entities[slot].color(), 0x800080)
  assert_true(world.snapshot_hash(30) != start)
  world.evaluate(60)
  assert_eq(world.entities[slot].roughness(), ONE)
  assert_eq(world.entities[slot].transmission(), ONE / 2)
  assert_eq(world.entities[slot].color(), 0x0000FF)
  world.evaluate(30)
  assert_eq(world.entities[slot].color(), 0x800080)
  assert_eq(world.copy().snapshot_hash(30), world.snapshot_hash(30))
}

///|
test "procedural tracks are validated over the whole range they can reach" {
  let world = World::new()
  world.reset(33U)
  let mote = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 10, y: ONE / 10, z: ONE / 10, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(mote)
  let track = fn(
    property : Int32,
    kind : Int32,
    keys : FixedArray[Int32],
    count : Int32,
  ) -> Int32 {
    world.set_track(
      1,
      mote,
      property,
      kind,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      count,
    )
  }
  // the base alone is in the world; the octaves on top of it leave it
  let outside = wide_keys([
    MAX_WORLD - ONE.to_int64() / 10,
    0L,
    0L,
    ONE.to_int64() / 10,
    0L,
    0L,
    ONE.to_int64(),
    4L,
    11L,
    0L,
    0L,
    0L,
  ])
  assert_eq(
    world.set_track_periodic_at(
      1,
      mote,
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      outside,
      3,
      false,
      Vec3::zero(),
    ),
    ERR_INVALID_VALUE,
  )
  let inside = track_keys([
    15 * ONE + 8 * ONE / 10,
    0,
    0,
    ONE / 10,
    0,
    0,
    ONE,
    4,
    11,
    0,
    0,
    0,
  ])
  assert_eq(track(TRACK_POSITION, TRACK_NOISE, inside, 3), ERR_NONE)
  for tick in 0..<=120 {
    world.evaluate(tick)
    assert_true(world.entity_anchored(slot).valid())
  }
  // a negative amplitude is the other way out
  let inverted = track_keys([0, 0, 0, -ONE, 0, 0, ONE, 1, 11, 0, 0, 0])
  assert_eq(track(TRACK_POSITION, TRACK_NOISE, inverted, 3), ERR_INVALID_VALUE)
  // a spring that would swing a scale through zero is refused; the same step
  // without overshoot is not
  let step = [
    2 * ONE - ONE / 10,
    2 * ONE - ONE / 10,
    2 * ONE - ONE / 10,
    ONE / 5,
    ONE / 5,
    ONE / 5,
  ]
  let ring = track_keys(step + [16 * ONE, ONE / 10])
  assert_eq(track(TRACK_SCALE, TRACK_SPRING, ring, 2), ERR_INVALID_VALUE)
  let settle = track_keys(step + [16 * ONE, ONE])
  assert_eq(track(TRACK_SCALE, TRACK_SPRING, settle, 2), ERR_NONE)
  for tick in 0..<=120 {
    world.evaluate(tick)
    assert_true(valid_scale(world.entities[slot].scale()))
  }
  assert_true(abs_int(world.entities[slot].scale().x - ONE / 5) < ONE / 32)
}

///|
test "noise tracks loop without a seam and repeat exactly" {
  let world = World::new()
  world.reset(34U)
  let mote = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(mote)
  let keys = track_keys([
    0,
    0,
    0,
    ONE / 2,
    ONE / 4,
    ONE / 8,
    3 * ONE / 2,
    3,
    5,
    0,
    0,
    0,
  ])
  assert_eq(
    world.set_track(
      1,
      mote,
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      3,
    ),
    ERR_NONE,
  )
  let value = fn(tick : Int32) -> Vec3 {
    world.evaluate(tick)
    world.entity_anchored(slot)
  }
  // the step across the seam is no larger than a step inside the loop
  let origin = value(0)
  let before = value(119)
  let after = value(120)
  assert_true(
    abs_int(after.x - before.x) <= ONE / 8 &&
    abs_int(after.y - before.y) <= ONE / 16 &&
    abs_int(after.z - before.z) <= ONE / 32,
  )
  assert_true(after.x == origin.x && after.y == origin.y && after.z == origin.z)
  // and every loop is the same loop
  for tick in [1, 37, 119, 200] {
    let first = value(tick)
    let again = value(tick + 120)
    assert_eq(first.x, again.x)
    assert_eq(first.y, again.y)
    assert_eq(first.z, again.z)
  }
}

///|
test "lamp intensity is a trackable property that needs a lamp" {
  let world = World::new()
  world.reset(35U)
  let bulb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 10, y: ONE / 10, z: ONE / 10, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let slot = world.find_index(bulb)
  let track = fn(id : Int32, keys : FixedArray[Int32]) -> Int32 {
    world.set_track(
      id,
      bulb,
      TRACK_LAMP_INTENSITY,
      TRACK_NOISE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      3,
    )
  }
  let steady = track_keys([2 * ONE, 0, 0, ONE, 0, 0, 4 * ONE, 2, 3, 0, 0, 0])
  assert_eq(track(1, steady), ERR_INVALID_VALUE)
  assert_eq(world.set_lamp(bulb, 0xFFFFFF, ONE), ERR_NONE)
  let negative = track_keys([0, 0, 0, ONE, 0, 0, 4 * ONE, 2, 3, 0, 0, 0])
  assert_eq(track(1, negative), ERR_INVALID_VALUE)
  let beyond = track_keys([2 * ONE, 0, 0, 3 * ONE, 0, 0, 4 * ONE, 2, 3, 0, 0, 0])
  assert_eq(track(1, beyond), ERR_INVALID_VALUE)
  assert_eq(track(1, steady), ERR_NONE)
  let mut lowest = 8 * ONE
  let mut highest = 0
  for tick in 0..<=60 {
    world.evaluate(tick)
    let intensity = world.lamp(slot).intensity()
    if intensity < lowest {
      lowest = intensity
    }
    if intensity > highest {
      highest = intensity
    }
  }
  // the octaves never leave the amplitude around the base
  assert_true(lowest >= ONE / 8 && highest <= 4 * ONE - ONE / 8)
  assert_true(highest - lowest > ONE)
  assert_eq(world.clear_lamp(bulb), ERR_NONE)
  world.evaluate(0)
  assert_false(world.lamp(slot).alive())
}

///|
test "relative tracks add to the absolute result and replay from a copy" {
  let world = World::new()
  world.reset(36U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 15 * ONE + ONE / 2, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  let slot = world.find_index(orb)
  let track = fn(
    id : Int32,
    property : Int32,
    relative : Bool,
    keys : FixedArray[Int32],
  ) -> Int32 {
    world.set_track(
      id,
      orb,
      property,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      relative,
      keys,
      2,
    )
  }
  let slide = track_keys([0, ONE, 0, 0, 60, ONE, 0, 0])
  // a relative offset rides on the authored value; the world has room for
  // the sum, where the 32-bit frame used to stop it at 16
  assert_eq(track(1, TRACK_POSITION, true, slide), ERR_NONE)
  let copy = world.copy()
  copy.evaluate(30)
  assert_eq(copy.entity_anchored(slot).x, 16 * ONE + ONE / 2)
  // an absolute track replaces it, and the relative one still adds afterwards
  assert_eq(
    track(
      1,
      TRACK_POSITION,
      false,
      track_keys([0, ONE, 0, 0, 60, 3 * ONE, 0, 0]),
    ),
    ERR_NONE,
  )
  assert_eq(
    track(
      2,
      TRACK_POSITION,
      true,
      track_keys([0, 0, ONE / 4, 0, 60, 0, ONE / 4, 0]),
    ),
    ERR_NONE,
  )
  // a negative offset is a valid thing to add to a scale
  let shrink = track_keys([0, -ONE / 2, 0, 0, 60, -ONE / 2, 0, 0])
  assert_eq(track(3, TRACK_SCALE, true, shrink), ERR_NONE)
  assert_eq(track(4, TRACK_SCALE, false, shrink), ERR_INVALID_VALUE)
  let copy = world.copy()
  copy.evaluate(30)
  let entity = copy.entities[slot]
  assert_eq(copy.entity_anchored(slot).x, 2 * ONE)
  assert_eq(copy.entity_anchored(slot).y, ONE / 4)
  assert_eq(entity.scale().x, ONE / 2)
  // the authored world is untouched and another copy answers the same
  assert_eq(world.entity_anchored(slot).x, 15 * ONE + ONE / 2)
  assert_eq(world.entities[slot].scale().x, ONE)
  let again = world.copy()
  again.evaluate(30)
  assert_eq(again.snapshot_hash(30), copy.snapshot_hash(30))
  // a sample reports the offset, flagged as relative
  let output = FixedArray::make(3 * TRACK_SAMPLE_WORDS, 0)
  assert_eq(world.track_samples(30, output), 3)
  assert_eq(output[TRACK_SAMPLE_WORDS + 6], ONE / 4)
  assert_eq(output[TRACK_SAMPLE_WORDS + 15], 1)
  assert_eq(output[15], 0)
  // the flag is part of the authored state
  let plain = world.copy()
  assert_eq(plain.clear_track(2), ERR_NONE)
  assert_eq(
    plain.set_track(
      2,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      track_keys([0, 0, ONE / 4, 0, 60, 0, ONE / 4, 0]),
      2,
    ),
    ERR_NONE,
  )
  assert_false(plain.state_hash() == world.state_hash())
}

///|
test "scatter parameters are trackable properties that need a field" {
  let world = World::new()
  world.reset(43U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  let slot = world.find_index(nozzle)
  assert_eq(
    world.set_emitter(nozzle, 32, 0, 0, 0, 0, 60, 60, 5, -16 * ONE, 0, 0, 0, 0),
    ERR_NONE,
  )
  let extent = Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, }
  let track = fn(
    id : Int32,
    property : Int32,
    keys : FixedArray[Int32],
  ) -> Int32 {
    world.set_track(
      id,
      nozzle,
      property,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    )
  }
  // nothing to drive until the field exists
  assert_eq(
    track(1, TRACK_SCATTER_DIFFUSIVITY, track_keys([0, 0, 0, 0, 60, ONE, 0, 0])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      4,
      ONE / 4,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  // every value the track reaches is checked when it is set
  assert_eq(
    track(
      1,
      TRACK_SCATTER_DIFFUSIVITY,
      track_keys([0, 3 * ONE, 0, 0, 60, ONE, 0, 0]),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    track(
      2,
      TRACK_SCATTER_ITERATIONS,
      track_keys([0, 0, 0, 0, 60, 65 * ONE, 0, 0]),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    track(1, TRACK_SCATTER_DIFFUSIVITY, track_keys([0, 0, 0, 0, 60, ONE, 0, 0])),
    ERR_NONE,
  )
  assert_eq(
    track(
      2,
      TRACK_SCATTER_ITERATIONS,
      track_keys([0, 0, 0, 0, 60, 64 * ONE, 0, 0]),
    ),
    ERR_NONE,
  )
  let data = FixedArray::make(512 * SCATTER_CHANNELS, 0.0F)
  let digests : Array[UInt64] = []
  for tick in [0, 15, 30, 45, 60] {
    world.evaluate(tick)
    let field = world.scatter(slot)
    // linear keys: the diffusivity follows the tick, the iteration count in whole steps
    assert_eq(field.diffusivity(), tick * ONE / 60)
    assert_eq(field.iterations(), tick * 64 / 60)
    assert_eq(world.scatter_field(slot, tick, data), 512)
    let mut digest = 0xcbf29ce484222325UL
    for value in data {
      digest = (digest ^ value.reinterpret_as_uint().to_uint64()) *
        1099511628211UL
    }
    assert_false(digests.contains(digest))
    digests.push(digest)
  }
  assert_eq(digests.length(), 5)
  // the same tick gives the same parameters and the same field
  world.evaluate(30)
  assert_eq(world.scatter(slot).diffusivity(), ONE / 2)
  assert_eq(world.scatter(slot).iterations(), 32)
  assert_eq(world.scatter_field(slot, 30, data), 512)
  let mut again = 0xcbf29ce484222325UL
  for value in data {
    again = (again ^ value.reinterpret_as_uint().to_uint64()) * 1099511628211UL
  }
  assert_eq(again, digests[2])
  // clearing the field leaves the track idle instead of failing
  assert_eq(world.clear_scatter(nozzle), ERR_NONE)
  world.evaluate(60)
  assert_false(world.scatter(slot).alive())
}

///|
fn rotation_at(world : World, index : Int32, tick : Int32) -> Vec3 {
  let copy = world.copy()
  copy.evaluate(tick)
  copy.entity(index).rotation()
}

///|
fn place_at(world : World, index : Int32, tick : Int32) -> Vec3 {
  let copy = world.copy()
  copy.evaluate(tick)
  copy.entity_anchored(index)
}

///|
fn snapshot_at(world : World, tick : Int32) -> UInt64 {
  let copy = world.copy()
  copy.evaluate(tick)
  copy.snapshot_hash(tick)
}

///|
test "angle tracks turn past one revolution and wrapped tracks come back round" {
  let world = World::new()
  world.reset(21U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let wheel = world.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  let wheel_slot = world.find_index(wheel)
  let none = Vec3::zero()
  // twenty-four turns in 720 ticks: 150.8 radians on one component, where an
  // ordinary rotation track stops at 16
  let spin = track_keys([0, 0, 0, 0, 720, 0, 0, 24 * TAU])
  let set = fn(
    id : Int32,
    target : Int32,
    property : Int32,
    kind : Int32,
    keys : FixedArray[Int32],
    count : Int32,
    angles : Bool,
    wrap : Vec3,
  ) -> Int32 {
    world.set_track_periodic(
      id,
      target,
      property,
      kind,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      false,
      keys,
      count,
      angles,
      wrap,
    )
  }
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, spin, 2, false, none),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, spin, 2, true, none),
    ERR_NONE,
  )
  assert_eq(rotation_at(world, wheel_slot, 0).z, 0)
  for turn in 1..<=23 {
    let tick = turn * 30
    // the interpolation fraction is Q16.16, so 150 radians over the track
    // resolve to about 0.002 radians: a two-thousandth of a turn
    assert_true(abs_int(rotation_at(world, wheel_slot, tick).z) <= 160)
    // half a turn further is the far side, which the interval may name as
    // pi less a hair or as -pi
    let half = rotation_at(world, wheel_slot, tick + 15).z
    assert_true(abs_int(abs_int(half) - PI) <= 160)
  }
  assert_eq(snapshot_at(world, 720), snapshot_at(world, 0))
  // an angle track is a different track from the same keys without the switch
  let plain = track_keys([0, 0, 0, 0, 720, 0, 0, TAU])
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, plain, 2, false, none),
    ERR_NONE,
  )
  let bare_hash = world.temporal_hash()
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, plain, 2, true, none),
    ERR_NONE,
  )
  assert_false(world.temporal_hash() == bare_hash)
  // a switch on the wrong property, or a period that is not one, is rejected
  // without touching the track
  let wrap = Vec3::{ x: 8 * ONE, y: 0, z: 0, }
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, plain, 2, false, wrap),
    ERR_INVALID_VALUE,
  )
  assert_true(world.tracks[0].angles)
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, plain, 2, true, Vec3::{
      x: 33 * ONE,
      y: 0,
      z: 0,
    }),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    set(1, wheel, TRACK_ROTATION, TRACK_KEYS, plain, 2, true, Vec3::{
      x: -ONE,
      y: 0,
      z: 0,
    }),
    ERR_INVALID_VALUE,
  )
  // the road: five periods of travel in one loop, brought back each time it
  // leaves half a period behind the origin
  let tile = world.spawn(SHAPE_CUBE, Vec3::zero(), unit, Vec3::zero(), 0x808080)
  let tile_slot = world.find_index(tile)
  let travel = track_keys([0, 0, 0, 0, 720, -20 * ONE, 0, 0])
  assert_eq(
    set(2, tile, TRACK_POSITION, TRACK_KEYS, travel, 2, true, none),
    ERR_INVALID_VALUE,
  )
  // a place past the edge of the world is refused, period or no period
  let beyond = wide_keys([
    0L,
    0L,
    0L,
    0L,
    720L,
    -(MAX_WORLD + ONE.to_int64()),
    0L,
    0L,
  ])
  assert_eq(
    world.set_track_periodic_at(
      2,
      tile,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      false,
      beyond,
      2,
      false,
      none,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_track_periodic_at(
      2,
      tile,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      false,
      beyond,
      2,
      false,
      wrap,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    set(2, tile, TRACK_POSITION, TRACK_KEYS, travel, 2, false, wrap),
    ERR_NONE,
  )
  assert_eq(place_at(world, tile_slot, 0).x, 0)
  assert_true(near_int(place_at(world, tile_slot, 72).x, -2 * ONE, 12))
  assert_true(near_int(place_at(world, tile_slot, 144).x, -4 * ONE, 12))
  assert_true(place_at(world, tile_slot, 143).x < -3 * ONE)
  assert_true(place_at(world, tile_slot, 145).x > 3 * ONE)
  assert_true(abs_int(place_at(world, tile_slot, 288).x) <= 12)
  // one and a half periods: a hair past the boundary, so it is already on the far side
  assert_true(
    abs_int(abs_int(place_at(world, tile_slot, 432).x) - 4 * ONE) <= 12,
  )
  assert_true(abs_int(place_at(world, tile_slot, 576).x) <= 12)
  assert_eq(snapshot_at(world, 720), snapshot_at(world, 0))
  let wrapped_hash = world.temporal_hash()
  assert_eq(
    set(2, tile, TRACK_POSITION, TRACK_KEYS, travel, 2, false, Vec3::{
      x: 4 * ONE,
      y: 0,
      z: 0,
    }),
    ERR_NONE,
  )
  assert_false(world.temporal_hash() == wrapped_hash)
  assert_eq(
    set(2, tile, TRACK_POSITION, TRACK_KEYS, travel, 2, false, wrap),
    ERR_NONE,
  )
  assert_true(world.temporal_hash() == wrapped_hash)
  // an absolute wrapped track starts from the authored position; a relative one
  // adds the same journey to wherever the entity already is
  let lane = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0x808080,
  )
  let lane_slot = world.find_index(lane)
  let lane_travel = track_keys([0, ONE, 0, 0, 720, -19 * ONE, 0, 0])
  assert_eq(
    world.set_track_periodic(
      3,
      lane,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      false,
      lane_travel,
      2,
      false,
      wrap,
    ),
    ERR_NONE,
  )
  assert_eq(place_at(world, lane_slot, 0).x, ONE)
  assert_true(near_int(place_at(world, lane_slot, 144).x, -3 * ONE, 12))
  assert_true(near_int(place_at(world, lane_slot, 288).x, ONE, 12))
  assert_eq(
    world.set_track_periodic(
      4,
      lane,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      true,
      travel,
      2,
      false,
      wrap,
    ),
    ERR_NONE,
  )
  // pass 1 adds the relative journey to the absolute result
  assert_eq(place_at(world, lane_slot, 0).x, ONE)
  assert_true(near_int(place_at(world, lane_slot, 144).x, -7 * ONE, 12))
  // each track's own rounding sits on the result, so two of them reach twenty
  assert_true(near_int(place_at(world, lane_slot, 288).x, ONE, 24))
  // half a period has to fit between the authored position and the edge of
  // the world: three units short of it, with half a period of four to go
  let far = world.spawn_at(
    SHAPE_CUBE,
    Vec3L::{ x: MAX_WORLD - 3 * ONE.to_int64(), y: 0L, z: 0L, },
    unit,
    Vec3::zero(),
    0x808080,
  )
  assert_eq(
    set(5, far, TRACK_POSITION, TRACK_KEYS, travel, 2, false, wrap),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    set(5, far, TRACK_POSITION, TRACK_KEYS, travel, 2, false, Vec3::{
      x: 4 * ONE,
      y: 0,
      z: 0,
    }),
    ERR_NONE,
  )
  // an absolute orbit may reach anywhere in the world; a relative one is an
  // offset, and may reach twice as far on a wrapped axis
  let wide = track_keys([0, 0, 0, 20 * ONE, 0, 720, 0, 0])
  let offset_orbit = fn(period : Vec3) -> Int32 {
    world.set_track_periodic(
      6,
      tile,
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      720,
      0,
      true,
      wide,
      2,
      false,
      period,
    )
  }
  assert_eq(offset_orbit(none), ERR_INVALID_VALUE)
  assert_eq(offset_orbit(wrap), ERR_NONE)
  let orbit_slot = world.find_index(tile)
  assert_eq(place_at(world, orbit_slot, 0).x, -4 * ONE)
  // and a noise track may wander through many turns only as an angle track
  let wander = track_keys([0, 0, 0, 100 * ONE, 0, 0, ONE, 1, 0, 0, 0, 0])
  assert_eq(
    set(6, wheel, TRACK_ROTATION, TRACK_NOISE, wander, 3, false, none),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    set(6, wheel, TRACK_ROTATION, TRACK_NOISE, wander, 3, true, none),
    ERR_NONE,
  )
  for tick in 0..<=120 {
    let value = rotation_at(world, wheel_slot, tick).x
    assert_true(value <= PI && value >= -PI)
  }
}

///|
test "a track of 1024 keys finds its segment by halving and reads it as a scan did" {
  let world = World::new()
  world.reset(1U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  // a key a tick, the last of the table: the track id and the key count are
  // both at their caps
  let count = MAX_TRACK_KEYS
  let keys = FixedArray::makei(count * 4, fn(index : Int32) -> Int32 {
    let within = index % 4
    let key = index / 4
    if within == 0 {
      key
    } else if within == 3 {
      key * ONE / (count - 1)
    } else {
      0
    }
  })
  assert_eq(
    world.set_track(
      MAX_TRACKS,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      count - 1,
      0,
      false,
      keys,
      count,
    ),
    ERR_NONE,
  )
  // every segment: the whole table is walked, so each halving lands somewhere else
  for tick in 0..<count {
    let expected = tick * ONE / (count - 1)
    assert_true(near_int(position_at(world, tick).z, expected, 1))
  }
  assert_eq(position_at(world, count + 500).z, ONE)
  // one key more is refused, and so is an id past the table
  let wider = FixedArray::makei((count + 1) * 4, fn(index : Int32) -> Int32 {
    if index < count * 4 {
      keys[index]
    } else if index == count * 4 {
      count
    } else if index == count * 4 + 3 {
      ONE
    } else {
      0
    }
  })
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      count,
      0,
      false,
      wider,
      count + 1,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_track(
      MAX_TRACKS + 1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      count - 1,
      0,
      false,
      keys,
      count,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.track_count(), 1)
  // an empty track holds no keys, and a set one exactly its own
  assert_eq(world.tracks[0].keys.length(), 0)
  assert_eq(world.tracks[MAX_TRACKS - 1].keys.length(), count * 4)
  assert_eq(world.clear_track(MAX_TRACKS), ERR_NONE)
  assert_eq(world.tracks[MAX_TRACKS - 1].keys.length(), 0)
}

///|
test "the hash of the tracks is kept from the last time they were read, and follows every way they change" {
  let world = World::new()
  world.reset(3U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = fn(reach : Int32) -> FixedArray[Int32] {
    FixedArray::makei(8, fn(index : Int32) -> Int32 {
      let within = index % 4
      if within == 0 {
        index / 4 * ONE
      } else if within == 3 {
        index / 4 * reach
      } else {
        0
      }
    })
  }
  let put = fn(table : World, id : Int32, reach : Int32) -> Int32 {
    table.set_track(
      id,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      ONE,
      0,
      false,
      keys(reach),
      2,
    )
  }
  // the state hash carries the sequence, so the table's own hash is compared
  let bare = world.temporal_hash()
  assert_eq(put(world, 1, ONE / 2), ERR_NONE)
  let half = world.temporal_hash()
  assert_not_eq(half, bare)
  // read again: the kept hash is the computed one
  assert_eq(world.temporal_hash(), half)
  let state = world.state_hash()
  assert_eq(world.state_hash(), state)
  // other keys, another id, one track fewer, none at all: each is another table
  assert_eq(put(world, 1, ONE), ERR_NONE)
  let whole = world.temporal_hash()
  assert_not_eq(whole, half)
  assert_eq(put(world, 2, ONE), ERR_NONE)
  assert_not_eq(world.temporal_hash(), whole)
  assert_eq(world.clear_track(2), ERR_NONE)
  assert_eq(world.temporal_hash(), whole)
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(world.temporal_hash(), bare)
  assert_eq(put(world, 1, ONE / 2), ERR_NONE)
  assert_eq(world.temporal_hash(), half)
  // a copy carries the hash of the table it was taken from, and keeps its own
  assert_eq(put(world, 1, ONE), ERR_NONE)
  let copy = world.copy()
  assert_eq(copy.temporal_hash(), whole)
  assert_eq(put(copy, 1, ONE / 2), ERR_NONE)
  assert_eq(copy.temporal_hash(), half)
  assert_eq(world.temporal_hash(), whole)
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(world.temporal_hash(), bare)
  world.reset(3U)
  assert_eq(world.temporal_hash(), bare)
  assert_eq(
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    orb,
  )
  assert_eq(put(world, 1, ONE), ERR_NONE)
  let fresh = World::new()
  fresh.reset(3U)
  let fresh_orb = fresh.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(fresh_orb, orb)
  assert_eq(put(fresh, 1, ONE), ERR_NONE)
  assert_eq(world.temporal_hash(), fresh.temporal_hash())
}

///|
test "the animated set is what the tracks point at and what hangs from it" {
  let world = World::new()
  world.reset(5U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let root = world.spawn(SHAPE_CUBE, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0xFFFFFF,
  )
  let leaf = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 2 * ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0xFFFFFF,
  )
  let twin = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: 0, z: ONE, },
    unit,
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.set_parent(child, root), ERR_NONE)
  assert_eq(world.set_parent(leaf, child), ERR_NONE)
  let none = world.frame_animated()
  assert_eq(none.length(), world.used())
  for index in 0..<none.length() {
    assert_false(none[index])
  }
  // a track set on the world is not an entity
  let orbit = track_keys([0, ONE, 0, 4 * ONE, 0, 240, 0, 0])
  assert_eq(
    world.set_track(
      1,
      WORLD_TARGET,
      TRACK_CAMERA_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      240,
      0,
      false,
      orbit,
      2,
    ),
    ERR_NONE,
  )
  assert_false(world.frame_animated()[world.index_of(root)])
  // what the track points at, its child and its child's child; not its twin
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      2,
      root,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let animated = world.frame_animated()
  assert_eq(animated.length(), world.used())
  assert_true(animated[world.index_of(root)])
  assert_true(animated[world.index_of(child)])
  assert_true(animated[world.index_of(leaf)])
  assert_false(animated[world.index_of(twin)])
  // the track gone, so is the motion
  assert_eq(world.clear_track(2), ERR_NONE)
  assert_false(world.frame_animated()[world.index_of(root)])
  assert_false(world.frame_animated()[world.index_of(leaf)])
  // a track on the leaf moves the leaf alone
  assert_eq(
    world.set_track(
      3,
      leaf,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let tip = world.frame_animated()
  assert_true(tip[world.index_of(leaf)])
  assert_false(tip[world.index_of(root)])
  assert_false(tip[world.index_of(child)])
  assert_false(tip[world.index_of(twin)])
}

///|
test "a track whose entity is gone animates nothing, and a ring of parents ends the walk" {
  let world = World::new()
  world.reset(6U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let first = world.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  let second = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0xFFFFFF,
  )
  let third = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 2 * ONE, y: 0, z: 0, },
    unit,
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      first,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let a = world.index_of(first)
  let b = world.index_of(second)
  let c = world.index_of(third)
  world.entities[a] = { ..world.entities[a], alive: false, }
  let gone = world.frame_animated()
  for index in 0..<gone.length() {
    assert_false(gone[index])
  }
  world.entities[a] = { ..world.entities[a], alive: true, }
  // a ring no command can make: each of the two is the other's parent
  world.entities[a] = { ..world.entities[a], parent_id: second, }
  world.entities[b] = { ..world.entities[b], parent_id: first, }
  let ring = world.frame_animated()
  assert_true(ring[a])
  assert_true(ring[b])
  assert_false(ring[c])
  // the same ring with a track elsewhere: the walk ends and the ring stays still
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(
    world.set_track(
      2,
      third,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let closed = world.frame_animated()
  assert_false(closed[a])
  assert_false(closed[b])
  assert_true(closed[c])
}

///|
test "hold and ease interpolation stay on their keys and meet at the seams" {
  let world = World::new()
  world.reset(2U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_HOLD,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 0).x, 0)
  assert_eq(position_at(world, 30).x, 0)
  assert_eq(position_at(world, 59).x, 0)
  assert_eq(position_at(world, 60).x, ONE)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_HOLD,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 60).x, 0)
  assert_eq(position_at(world, 90).x, 0)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_EASE,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 0).x, 0)
  assert_eq(position_at(world, 60).x, ONE)
  assert_eq(position_at(world, 30).x, ONE / 2)
  assert_eq(position_at(world, 15).x, track_ease(ONE / 4))
  assert_true(track_ease(ONE / 4) < track_smooth(ONE / 4))
}

///|
test "an oscillate track follows sine, repeats at the loop seam and is deterministic" {
  let world = World::new()
  world.reset(3U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, ONE, 0, 0, ONE, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_OSCILLATE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_true(near_int(position_at(world, 0).x, 0, 2))
  assert_true(near_int(position_at(world, 15).x, ONE, 2))
  assert_true(near_int(position_at(world, 45).x, -ONE, 2))
  assert_true(near_int(position_at(world, 60).x, 0, 2))
  let twin = world.copy()
  assert_eq(position_at(twin, 15).x, position_at(world, 15).x)
  let bad = track_keys([0, 0, 0, -ONE, 0, 0, ONE, 0])
  assert_eq(
    world.set_track(
      2,
      orb,
      TRACK_POSITION,
      TRACK_OSCILLATE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      bad,
      2,
    ),
    ERR_INVALID_VALUE,
  )

  // a loop holds a whole number of cycles: 100 ticks at 1 Hz hold one and two
  // thirds, so that loop is refused where 120 ticks at half a cycle a second
  // pass; a pingpong track turns back at its end instead of joining, so it
  // takes the odd length
  assert_eq(
    world.set_track(
      3,
      orb,
      TRACK_POSITION,
      TRACK_OSCILLATE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      100,
      0,
      false,
      keys,
      2,
    ),
    ERR_INVALID_VALUE,
  )
  let slow = track_keys([0, 0, 0, ONE, 0, 0, ONE / 2, 0])
  assert_eq(
    world.set_track(
      3,
      orb,
      TRACK_POSITION,
      TRACK_OSCILLATE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      slow,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      4,
      orb,
      TRACK_POSITION,
      TRACK_OSCILLATE,
      TRACK_PINGPONG,
      TRACK_LINEAR,
      0,
      100,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
}

///|
test "a rate track integrates per-second velocity over ticks and restarts at a loop" {
  let world = World::new()
  world.reset(4U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 0, ONE, 0, 0, 60, 2 * ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_RATE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      3,
    ),
    ERR_NONE,
  )
  assert_eq(world.tracks[0].kind, TRACK_RATE)
  assert_eq(world.tracks[0].key_count, 3)
  assert_eq(world.tracks[0].keys[5], ONE.to_int64())
  assert_eq(world.tracks[0].keys[8], 60L)
  assert_eq(track_value(world.tracks[0], 30).x.to_int(), ONE / 2)
  assert_eq(position_at(world, 0).x, 0)
  assert_true(near_int(position_at(world, 30).x, ONE / 2, 2))
  assert_true(near_int(position_at(world, 60).x, ONE, 2))
  assert_true(near_int(position_at(world, 90).x, 2 * ONE, 2))
  assert_true(near_int(position_at(world, 120).x, 3 * ONE, 2))
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_RATE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      3,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 60).x, 0)
  assert_true(near_int(position_at(world, 90).x, ONE / 2, 2))
  let bad = track_keys([0, 0, 0, 0, 0, ONE, 0, 0, 60, 100 * ONE, 0, 0])
  assert_eq(
    world.set_track(
      2,
      orb,
      TRACK_POSITION,
      TRACK_RATE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      bad,
      3,
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "a pattern track wraps its last key back to the first across the loop seam" {
  let world = World::new()
  world.reset(5U)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 30, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_PATTERN,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(position_at(world, 0).x, 0)
  assert_true(near_int(position_at(world, 15).x, ONE / 2, 2))
  assert_eq(position_at(world, 30).x, ONE)
  assert_true(near_int(position_at(world, 45).x, ONE / 2, 2))
  assert_eq(position_at(world, 60).x, 0)
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_PATTERN,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_PATTERN,
      TRACK_LOOP,
      TRACK_HOLD,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_INVALID_VALUE,
  )
  let ends = track_keys([0, 0, 0, 0, 60, ONE, 0, 0])
  assert_eq(
    world.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_PATTERN,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      ends,
      2,
    ),
    ERR_INVALID_VALUE,
  )
}

///|
// the value of a track at a tick, as the engine holds it
fn sample_at(world : World, id : Int32, tick : Int32) -> Vec3L {
  track_sample(world.track(id - 1), tick)
}

///|
// how far a track moves in one tick, over its three axes: the sum of the three
// absolute moves, which weighs every axis alike and needs no root
fn step_size(world : World, id : Int32, tick : Int32) -> Int64 {
  let ahead = sample_at(world, id, tick + 1)
  let behind = sample_at(world, id, tick)
  track_abs(ahead.x - behind.x) +
  track_abs(ahead.y - behind.y) +
  track_abs(ahead.z - behind.z)
}

///|
test "a spline through keys on one line, equally spaced, is the linear track to the bit" {
  let world = World::new()
  world.reset(35U)
  let bead = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let line = track_keys([
    0,
    0,
    ONE,
    2 * ONE,
    30,
    ONE / 4,
    0,
    5 * ONE / 2,
    60,
    ONE / 2,
    -ONE,
    3 * ONE,
    90,
    3 * ONE / 4,
    -2 * ONE,
    7 * ONE / 2,
    120,
    ONE,
    -3 * ONE,
    4 * ONE,
  ])
  assert_eq(
    world.set_track(
      1,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      line,
      5,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      2,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SPLINE,
      0,
      120,
      0,
      false,
      line,
      5,
    ),
    ERR_NONE,
  )
  for tick in 0..<=120 {
    let straight = sample_at(world, 1, tick)
    let curved = sample_at(world, 2, tick)
    assert_eq(curved.x, straight.x)
    assert_eq(curved.y, straight.y)
    assert_eq(curved.z, straight.z)
  }
  // a key off the line bends the segment before it and the one after, and only those
  let bent = track_keys([
    0,
    0,
    0,
    0,
    30,
    ONE,
    0,
    0,
    60,
    3 * ONE / 2,
    0,
    0,
    90,
    2 * ONE,
    0,
    0,
  ])
  assert_eq(
    world.set_track(
      3,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      90,
      0,
      false,
      bent,
      4,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      4,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SPLINE,
      0,
      90,
      0,
      false,
      bent,
      4,
    ),
    ERR_NONE,
  )
  let mut apart = 0
  for tick in 0..<=90 {
    let straight = sample_at(world, 3, tick).x
    let curved = sample_at(world, 4, tick).x
    if tick > 60 {
      assert_eq(curved, straight)
    }
    // and it stands off the line by a little, where the line turns at the second key
    assert_true(curved >= -ONE.to_int64() / 16)
    assert_true(curved <= 2L * ONE.to_int64() + ONE.to_int64() / 16)
    if curved != straight {
      apart += 1
    }
  }
  assert_true(apart >= 56)
}

///|
test "a spline leaves a key with the slope it arrived with, where the linear track stops dead" {
  let world = World::new()
  world.reset(36U)
  let bead = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let keys = track_keys([0, 0, 0, 0, 20, ONE, 0, 0, 40, ONE, 0, 0, 60, 0, 0, 0])
  assert_eq(
    world.set_track(
      1,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      4,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      2,
      bead,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SPLINE,
      0,
      60,
      0,
      false,
      keys,
      4,
    ),
    ERR_NONE,
  )
  let whole = ONE.to_int64()
  // the linear track arrives at the second key at a twentieth of a unit a tick...
  let line_in = sample_at(world, 1, 20).x - sample_at(world, 1, 19).x
  assert_true(line_in == whole / 20 || line_in == whole / 20 + 1L)
  // ...and leaves it standing still
  let line_out = sample_at(world, 1, 21).x - sample_at(world, 1, 20).x
  assert_eq(line_out, 0L)
  // the spline has slowed to half that slope by the key and keeps it through the key
  let curve_in = sample_at(world, 2, 20).x - sample_at(world, 2, 19).x
  let curve_out = sample_at(world, 2, 21).x - sample_at(world, 2, 20).x
  assert_true(track_abs(curve_in - whole / 40) < whole / 256)
  assert_true(track_abs(curve_out - whole / 40) < whole / 256)
  // the two sides of the key, a step apart, differ by a curvature's worth and
  // not by the slope: within an eighth of the jump the linear track makes there
  assert_true(
    track_abs(curve_out - curve_in) * 8 <= track_abs(line_in - line_out),
  )
  // the slope carries the curve past the key's value before it comes back
  let over = sample_at(world, 2, 30).x
  assert_true(over > ONE.to_int64() && over <= ONE.to_int64() + whole / 8 + 2L)
}

///|
test "a spline is for keys, a periodic noise is for a loop whose cycles are whole, and both are checked where they reach" {
  let world = World::new()
  world.reset(37U)
  let bead = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let noise = track_keys([
    0,
    0,
    0,
    ONE / 2,
    ONE / 4,
    ONE / 8,
    2 * ONE,
    2,
    5,
    0,
    0,
    0,
  ])
  assert_eq(
    world.set_track(
      1,
      bead,
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_LOOP,
      TRACK_SPLINE,
      0,
      120,
      0,
      false,
      noise,
      3,
    ),
    ERR_INVALID_VALUE,
  )
  // two cycles a second over two seconds: four cells of the lattice in a loop
  assert_eq(
    world.set_track(
      1,
      bead,
      TRACK_POSITION,
      TRACK_PERIODIC_NOISE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      noise,
      3,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_track(
      2,
      bead,
      TRACK_POSITION,
      TRACK_PERIODIC_NOISE,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      noise,
      3,
    ),
    ERR_INVALID_VALUE,
  )
  // a hundred ticks is a cycle and two thirds: the lattice would not come round
  assert_eq(
    world.set_track(
      2,
      bead,
      TRACK_POSITION,
      TRACK_PERIODIC_NOISE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      100,
      0,
      false,
      noise,
      3,
    ),
    ERR_INVALID_VALUE,
  )
  // the faded noise takes any length
  assert_eq(
    world.set_track(
      2,
      bead,
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      100,
      0,
      false,
      noise,
      3,
    ),
    ERR_NONE,
  )
  // a periodic noise repeats with its loop, to the bit
  for tick in [0, 1, 59, 119] {
    let first = sample_at(world, 1, tick)
    let again = sample_at(world, 1, tick + 120)
    assert_eq(first.x, again.x)
    assert_eq(first.y, again.y)
    assert_eq(first.z, again.z)
  }
  // a spline that would carry an opacity past one is refused, and one that
  // turns inside the range is taken
  let over = track_keys([0, 0, 0, 0, 20, ONE, 0, 0, 40, ONE, 0, 0, 60, 0, 0, 0])
  assert_eq(
    world.set_track(
      3,
      bead,
      TRACK_OPACITY,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SPLINE,
      0,
      60,
      0,
      false,
      over,
      4,
    ),
    ERR_INVALID_VALUE,
  )
  let inside = track_keys([
    0,
    0,
    0,
    0,
    20,
    4 * ONE / 5,
    0,
    0,
    40,
    4 * ONE / 5,
    0,
    0,
    60,
    0,
    0,
    0,
  ])
  assert_eq(
    world.set_track(
      3,
      bead,
      TRACK_OPACITY,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_SPLINE,
      0,
      60,
      0,
      false,
      inside,
      4,
    ),
    ERR_NONE,
  )
}

///|
test "a periodic noise keeps its pace where a faded one loses it: the root mean square step in the middle of a fade" {
  // sums of squares over thirty-two seeds, of the step a track takes: over the
  // first 54 ticks of the loop, where no fade has begun, and over ticks 81 to
  // 98, where the fade's weight runs from a quarter to three quarters
  let mut faded_first = 0.0
  let mut faded_middle = 0.0
  let mut round_first = 0.0
  let mut round_middle = 0.0
  for seed in 1..<=32 {
    let world = World::new()
    world.reset(seed.reinterpret_as_uint())
    let mote = world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
      Vec3::zero(),
      0xFFFFFF,
    )
    let noise = track_keys([
      0,
      0,
      0,
      ONE / 2,
      ONE / 4,
      ONE / 8,
      2 * ONE,
      2,
      seed,
      0,
      0,
      0,
    ])
    assert_eq(
      world.set_track(
        1,
        mote,
        TRACK_POSITION,
        TRACK_NOISE,
        TRACK_LOOP,
        TRACK_LINEAR,
        0,
        120,
        0,
        false,
        noise,
        3,
      ),
      ERR_NONE,
    )
    assert_eq(
      world.set_track(
        2,
        mote,
        TRACK_POSITION,
        TRACK_PERIODIC_NOISE,
        TRACK_LOOP,
        TRACK_LINEAR,
        0,
        120,
        0,
        false,
        noise,
        3,
      ),
      ERR_NONE,
    )
    let mut largest = 0L
    for tick in 0..<120 {
      let faded = step_size(world, 1, tick).to_double()
      let round = step_size(world, 2, tick).to_double()
      if tick < 54 {
        faded_first = faded_first + faded * faded
        round_first = round_first + round * round
      }
      if tick >= 81 && tick < 99 {
        faded_middle = faded_middle + faded * faded
        round_middle = round_middle + round * round
      }
      // the step over the seam is a step of the loop, not a jump
      if tick < 119 && round.to_int64() > largest {
        largest = round.to_int64()
      }
    }
    assert_true(step_size(world, 2, 119) <= largest)
  }
  let faded = (faded_middle / 18.0 / (faded_first / 54.0)).sqrt()
  let round = (round_middle / 18.0 / (round_first / 54.0)).sqrt()
  // the faded noise's two noises cancel each other's slopes in the middle of
  // the fade: 0.73 of its own pace. The periodic one has nothing to cancel:
  // within a fifth of its pace (0.93)
  assert_true(faded > 0.65 && faded < 0.8)
  assert_true(round > 0.8 && round < 1.2)
}
