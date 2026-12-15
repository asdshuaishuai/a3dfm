///|
// the chain an emitter on a child launches along: its place, its turn and the
// tracks of the birth tick, against what the frame a draw is placed in says

///|
fn near_launch(actual : Int32, expected : Int32, what : String) -> Unit {
  let gap = abs_int(actual - expected)
  if gap > ONE / 256 {
    abort(what + ": " + actual.to_string() + " against " + expected.to_string())
  }
}

///|
// the age of a particle at a tick: the emitter's own arithmetic, read again
fn launch_age(item : Int32, seed : Int32, tick : Int32) -> Int32 {
  (tick + mul_round(particle_rand(item, 0, seed), 30)) % 30
}

///|
fn launch_speed(item : Int32, seed : Int32) -> Int32 {
  mul_round(particle_rand(item, 4, seed) * 3 / 5 + 7 * ONE / 10, 2 * ONE)
}

///|
// whether the particle is alive at that age: its life is three quarters to
// the whole of thirty ticks
fn launch_alive(item : Int32, seed : Int32, age : Int32) -> Bool {
  age <= mul_round(particle_rand(item, 1, seed) / 4 + 3 * ONE / 4, 30)
}

///|
// a nozzle on a child: a cube two wide turned a right angle round, and the
// child a unit out along its x. Returns the slot of the child
fn launch_nozzle(world : World, seed : Int32) -> Int32 {
  let root = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 3 * ONE, y: ONE, z: 0, },
    Vec3::{ x: 2 * ONE, y: 2 * ONE, z: 2 * ONE, },
    Vec3::{ x: 0, y: PI / 2, z: 0, },
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(world.set_parent(child, root))
  ignore(
    world.set_emitter(
      child,
      8,
      2 * ONE,
      0,
      0,
      0,
      30,
      30,
      seed,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
  )
  world.find_index(child)
}

///|
test "an emitter on a child launches from where the chain stands, and its cone is turned by every turn of the chain" {
  let world = World::new()
  world.reset(3U)
  let slot = launch_nozzle(world, 5)
  let root = world.entities[slot].parent_id
  // a root launches as it always did: nothing is kept for it
  assert_true(world.launch_frames(world.find_index(root)) is None)
  // the child stands at its place against the root, stretched and turned by
  // it: (3, 1, 0) + a turn of a right angle round y that takes (2, 0, 0) to
  // (0, 0, -2). Before an evaluation and after one
  for evaluated in [false, true] {
    if evaluated {
      world.evaluate(0)
    }
    for tick in [0, 7, 19, 30, 41] {
      for item in 0..<8 {
        let age = launch_age(item, 5, tick)
        let (x, y, z, _) = world.particle(slot, item, tick)
        // one past its life a particle stands where it was born
        let travel = if launch_alive(item, 5, age) {
          mul_round(launch_speed(item, 5), age * ONE / TICK_RATE)
        } else {
          0
        }
        near_launch(x, 3 * ONE, "x at tick " + tick.to_string())
        near_launch(z, -2 * ONE, "z at tick " + tick.to_string())
        near_launch(y, ONE + travel, "y at tick " + tick.to_string())
      }
    }
  }
  // the yaw of the root turned the child's place round and left its axis
  // alone; a pitch turns the axis with it, and leaves the place on x
  assert_eq(
    world.set_rotation(root, Vec3::{ x: PI / 2, y: 0, z: 0, }),
    ERR_NONE,
  )
  world.evaluate(4)
  for item in 0..<8 {
    let age = launch_age(item, 5, 4)
    let (x, y, z, _) = world.particle(slot, item, 4)
    near_launch(x, 5 * ONE, "x under a pitched root")
    near_launch(y, ONE, "y under a pitched root")
    near_launch(
      z,
      if launch_alive(item, 5, age) {
        mul_round(launch_speed(item, 5), age * ONE / TICK_RATE)
      } else {
        0
      },
      "z under a pitched root",
    )
  }
}

///|
test "an emitter on a child launches from the pose of the birth tick: the place, the turn and the size its chain's tracks give it then" {
  let world = World::new()
  world.reset(5U)
  let root = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 3 * ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(world.set_parent(child, root))
  ignore(
    world.set_emitter(
      child,
      8,
      2 * ONE,
      0,
      0,
      0,
      30,
      30,
      9,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
  )
  let slot = world.find_index(child)
  let keys = fn(
    from : (Int32, Int32, Int32),
    to : (Int32, Int32, Int32),
  ) -> FixedArray[Int32] {
    FixedArray::makei(8, fn(index : Int32) -> Int32 {
      if index == 0 {
        0
      } else if index == 4 {
        30
      } else if index < 4 {
        [from.0, from.1, from.2][index - 1]
      } else {
        [to.0, to.1, to.2][index - 5]
      }
    })
  }
  // over thirty ticks the root slides four along x, pitches a right angle
  // round x and doubles its size along x: its size is what stretches the
  // child's place. The ticks before thirty are the ones read; the track holds
  // past its last key
  for
    track in [
      (1, TRACK_POSITION, keys((3 * ONE, ONE, 0), (7 * ONE, ONE, 0))),
      (2, TRACK_ROTATION, keys((0, 0, 0), (PI / 2, 0, 0))),
      (3, TRACK_SCALE, keys((ONE, ONE, ONE), (2 * ONE, ONE, ONE))),
    ] {
    assert_eq(
      world.set_track(
        track.0,
        root,
        track.1,
        TRACK_KEYS,
        TRACK_CLAMP,
        TRACK_LINEAR,
        0,
        120,
        0,
        false,
        track.2,
        2,
      ),
      ERR_NONE,
    )
  }
  world.evaluate(0)
  for tick in [0, 9, 17, 26, 29] {
    for item in 0..<8 {
      let age = launch_age(item, 9, tick)
      // a track holds its first key before it and its last past it
      let alive = launch_alive(item, 9, age)
      // one past its life a drop stands on the mouth of the tick read: the
      // chain as it stands then, and no flight
      let share = clamp(if alive { tick - age } else { tick }, 0, 30) * ONE / 30
      let travel = if alive {
        mul_round(launch_speed(item, 9), age * ONE / TICK_RATE)
      } else {
        0
      }
      let (x, y, z, _) = world.particle(slot, item, tick)
      // 3 + 4 s, and the child's unit stretched to 1 + s
      near_launch(x, 4 * ONE + 5 * share, "x at tick " + tick.to_string())
      // the cone's axis leaves +y for +z as the root pitches
      near_launch(
        y,
        ONE + mul_round(cos_q(mul(share, PI / 2)), travel),
        "y at tick " + tick.to_string(),
      )
      near_launch(
        z,
        mul_round(sin_q(mul(share, PI / 2)), travel),
        "z at tick " + tick.to_string(),
      )
    }
  }
  // a relative track of the chain adds to the pose it is applied to
  assert_eq(
    world.set_track(
      4,
      root,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      true,
      keys((ONE, 0, 0), (ONE, 0, 0)),
      2,
    ),
    ERR_NONE,
  )
  world.evaluate(12)
  let (x, _, _, _) = world.particle(slot, 0, 12)
  let born = clamp(12 - launch_age(0, 9, 12), 0, 30)
  near_launch(
    x,
    5 * ONE + 5 * (born * ONE / 30),
    "x with a relative track on the root",
  )
}

///|
test "a child's launch is in the frame of the anchor, off its chain it is a root again, and what a pass keeps gives the frames of the birth ticks again" {
  let world = World::new()
  world.reset(7U)
  let root = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 3 * ONE, y: ONE, z: -2 * ONE, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(world.set_parent(child, root))
  ignore(
    world.set_emitter(
      child,
      4,
      2 * ONE,
      0,
      0,
      0,
      30,
      30,
      11,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
  )
  let slot = world.find_index(child)
  world.evaluate(6)
  let (x, _, z, _) = world.particle(slot, 0, 6)
  assert_eq(x, 4 * ONE)
  assert_eq(z, -2 * ONE)
  // the anchor comes off the chain's place, as it does off a root's
  assert_eq(
    world.set_anchor(Vec3L::{ x: ONE.to_int64(), y: 0L, z: -ONE.to_int64(), }),
    ERR_NONE,
  )
  let (x, _, z, _) = world.particle(slot, 0, 6)
  assert_eq(x, 3 * ONE)
  assert_eq(z, -ONE)
  assert_eq(world.set_anchor(Vec3L::zero()), ERR_NONE)
  // with and without what a pass keeps
  let frames = world.launch_frames(slot)
  assert_false(frames is None)
  for item in 0..<4 {
    let plain = world.particle_flight(slot, item, 9)
    let kept = world.particle_flight_from(slot, item, 9, frames)
    // the second read is the frame the first left in the table
    let again = world.particle_flight_from(slot, item, 9, frames)
    assert_eq(
      [
        plain.origin.x,
        plain.origin.y,
        plain.origin.z,
        plain.direction.x,
        plain.direction.y,
        plain.direction.z,
        plain.speed,
        plain.seconds,
        plain.weight,
      ],
      [
        kept.origin.x,
        kept.origin.y,
        kept.origin.z,
        kept.direction.x,
        kept.direction.y,
        kept.direction.z,
        kept.speed,
        kept.seconds,
        kept.weight,
      ],
    )
    assert_eq(
      [
        again.origin.x,
        again.origin.y,
        again.origin.z,
        again.direction.x,
        again.direction.y,
        again.direction.z,
        again.speed,
        again.seconds,
        again.weight,
      ],
      [
        kept.origin.x,
        kept.origin.y,
        kept.origin.z,
        kept.direction.x,
        kept.direction.y,
        kept.direction.z,
        kept.speed,
        kept.seconds,
        kept.weight,
      ],
    )
  }
  // off the chain, the child is a root: its launch is its own place and yaw
  assert_eq(world.set_parent(child, 0), ERR_NONE)
  assert_true(world.launch_frames(slot) is None)
  let (x, _, _, _) = world.particle(slot, 0, 6)
  assert_eq(x, ONE)
  // and a root with an emitter is what it was, with and without a pass
  ignore(
    world.set_emitter(
      root,
      8,
      2 * ONE,
      ONE / 4,
      0,
      ONE,
      60,
      60,
      3,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
  )
  let root_slot = world.find_index(root)
  assert_true(world.launch_frames(root_slot) is None)
  for tick in [0, 13, 40, 59] {
    for item in 0..<8 {
      let flight = world.particle_flight(root_slot, item, tick)
      let from = world.particle_flight_from(root_slot, item, tick, None)
      assert_eq(
        [
          flight.origin.x,
          flight.origin.y,
          flight.origin.z,
          flight.direction.x,
          flight.direction.y,
          flight.direction.z,
          flight.speed,
          flight.seconds,
          flight.weight,
        ],
        [
          from.origin.x,
          from.origin.y,
          from.origin.z,
          from.direction.x,
          from.direction.y,
          from.direction.z,
          from.speed,
          from.seconds,
          from.weight,
        ],
      )
    }
  }
}

///|
test "a colliding emitter on a child is born where the chain stands, and the author hash follows the chain" {
  let world = World::new()
  world.reset(13U)
  let root = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 3 * ONE, y: ONE, z: 0, },
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::{ x: 0, y: 0, z: PI / 2, },
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(world.set_parent(child, root))
  ignore(
    world.set_emitter(
      child,
      4,
      2 * ONE,
      0,
      0,
      ONE,
      60,
      60,
      17,
      -16 * ONE,
      0,
      0,
      0,
      0,
      collide=1,
    ),
  )
  let slot = world.find_index(child)
  let before = world.sim_author_hash()
  assert_eq(
    world.move_entity(root, Vec3::{ x: 5 * ONE, y: ONE, z: 0, }),
    ERR_NONE,
  )
  assert_not_eq(world.sim_author_hash(), before)
  let moved = world.sim_author_hash()
  // the root's turn of a right angle round z carries the child's place,
  // (2, 1, 0) once the root's size along x has stretched it, to (-1, 2, 0)
  let evaluated = world.copy()
  evaluated.evaluate(0)
  let state = ParticleSimState::empty(evaluated.capacity)
  sim_spawn_slot(state, evaluated, slot, 0, 0)
  near_launch(state.px[0], 4 * ONE, "x born on the chain")
  near_launch(state.py[0], 3 * ONE, "y born on the chain")
  near_launch(state.pz[0], 0, "z born on the chain")
  // and turns the cone's axis with it: the child's +y is -x in the world
  let speed = launch_speed(0, 17)
  near_launch(state.vx[0], -speed, "the way the cone is sent: x")
  near_launch(state.vy[0], 0, "the way the cone is sent: y")
  near_launch(state.vz[0], 0, "the way the cone is sent: z")
  // a turn of the root, a size of the root and a track on the root are of the
  // chain too
  assert_eq(world.set_rotation(root, Vec3::{ x: 0, y: 0, z: 0, }), ERR_NONE)
  let turned = world.sim_author_hash()
  assert_not_eq(turned, moved)
  assert_eq(
    world.set_scale(root, Vec3::{ x: 3 * ONE, y: ONE, z: ONE, }),
    ERR_NONE,
  )
  let sized = world.sim_author_hash()
  assert_not_eq(sized, turned)
  let keys = FixedArray::make(8, 0)
  keys[4] = 90
  assert_eq(
    world.set_track(
      1,
      root,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      true,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_not_eq(world.sim_author_hash(), sized)
  // a collider alone does not reach up a chain: nothing hangs on it
  let plain = World::new()
  plain.reset(13U)
  let alone = plain.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  ignore(plain.set_collider(alone, COLLIDER_BOX, COLLIDER_STATIC))
  let hash = plain.sim_author_hash()
  ignore(plain.set_capacity(256))
  assert_eq(plain.sim_author_hash(), hash)
}
