///|
fn canonical_hex(world : World) -> String {
  Sha256::hex(world.canonical_sha256())
}

///|
fn canonical_scene() -> World {
  let world = World::new()
  world.reset(7U)
  let id = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  let _ = world.move_entity(id, Vec3::{ x: 2 * ONE, y: ONE, z: 0, })
  let _ = world.set_camera(
    Vec3::{ x: 4 * ONE, y: 3 * ONE, z: 6 * ONE, },
    Vec3::zero(),
  )
  world
}

///|
test "the canonical digest follows the commands, not the copy" {
  let world = canonical_scene()
  let digest = canonical_hex(world)
  assert_eq(digest.length(), 64)
  assert_eq(canonical_hex(world.copy()), digest)
  assert_eq(canonical_hex(canonical_scene()), digest)
  assert_eq(world.canonical_words()[0], CANONICAL_MAGIC)
  assert_eq(world.canonical_words()[1], CANONICAL_VERSION)
  let other = canonical_scene()
  other.reset(8U)
  assert_not_eq(canonical_hex(other), digest)
  let moved = canonical_scene()
  let _ = moved.move_entity(1, Vec3::{ x: 3 * ONE, y: ONE, z: 0, })
  assert_not_eq(canonical_hex(moved), digest)
}

///|
test "every table of the world reaches the canonical digest, and only changes do" {
  let world = World::new()
  world.reset(3U)
  let empty = canonical_hex(world)
  let id = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let spawned = canonical_hex(world)
  assert_not_eq(spawned, empty)
  // the same state read twice is the same stream
  assert_eq(canonical_hex(world), spawned)
  let keys : FixedArray[Int32] = FixedArray::makei(8, fn(
    index : Int32,
  ) -> Int32 {
    if index == 4 {
      60
    } else if index == 5 {
      ONE
    } else {
      0
    }
  })
  assert_eq(
    world.set_track(
      1,
      id,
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
  let tracked = canonical_hex(world)
  assert_not_eq(tracked, spawned)
  assert_eq(world.set_lamp(id, 0xFFAA00, 2 * ONE), ERR_NONE)
  let lit = canonical_hex(world)
  assert_not_eq(lit, tracked)
  assert_eq(world.set_collider(id, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
  let bounded = canonical_hex(world)
  assert_not_eq(bounded, lit)
  assert_eq(
    world.set_space_time(id, METRIC_SCHWARZSCHILD, ONE, 8 * ONE),
    ERR_NONE,
  )
  let bent = canonical_hex(world)
  assert_not_eq(bent, bounded)
  assert_eq(
    world.set_light(Vec3::{ x: ONE, y: 4 * ONE, z: 2 * ONE, }, 0xFFEEDD),
    ERR_NONE,
  )
  assert_not_eq(canonical_hex(world), bent)
  assert_eq(
    world.set_camera_focal(
      Vec3::{ x: 4 * ONE, y: 3 * ONE, z: 6 * ONE, },
      Vec3::zero(),
      2 * ONE,
    ),
    ERR_NONE,
  )
  assert_not_eq(canonical_hex(world), bent)
  // the digests move together: nothing here changed one without the other
  assert_eq(world.delete_entity(id), ERR_BUSY)
}
