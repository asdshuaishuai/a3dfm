///|
// `count` small cubes packed on a 16 × 16 × 16 grid a unit apart, each a
// shade of its own; the id of the last one
fn capacity_fill(world : World, count : Int32) -> Int32 {
  let mut last = 0
  for i in 0..<count {
    let x = (i % 16 - 8) * ONE
    let y = (i / 16 % 16 - 8) * ONE
    let z = (i / 256 - 8) * ONE
    last = world.spawn_at(
      SHAPE_CUBE,
      Vec3L::{ x: x.to_int64(), y: y.to_int64(), z: z.to_int64(), },
      Vec3::{ x: ONE / 4, y: ONE / 4, z: ONE / 4, },
      Vec3::zero(),
      0x404040 + i,
    )
  }
  last
}

///|
test "capacity: a world starts at the first tier, and a budget rounds up to the tier that holds it" {
  let world = World::new()
  assert_eq(world.capacity(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(world.entities.length(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(world.emitters.length(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(MAX_ENTITIES, ENTITY_CAPACITY_TIER_4)
  assert_eq(MAX_ENTITIES, 4096)
  assert_eq(entity_tier(1), 64)
  assert_eq(entity_tier(64), 64)
  assert_eq(entity_tier(65), 256)
  assert_eq(entity_tier(256), 256)
  assert_eq(entity_tier(257), 1024)
  assert_eq(entity_tier(1024), 1024)
  assert_eq(entity_tier(1025), 4096)
  assert_eq(entity_tier(4096), 4096)
  assert_eq(entity_tier(4097), 0)
  assert_eq(entity_tier(0), 0)
  assert_eq(entity_tier(-1), 0)
  // and is full at its own size, as it always was
  assert_eq(
    capacity_fill(world, ENTITY_CAPACITY_DEFAULT),
    ENTITY_CAPACITY_DEFAULT,
  )
  assert_eq(
    world.spawn_at(
      SHAPE_CUBE,
      Vec3L::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    ERR_CAPACITY,
  )
  assert_eq(world.capacity(), ENTITY_CAPACITY_DEFAULT)
}

///|
test "capacity: a raised table holds what the first tier could not, and keeps every entity in its slot" {
  let world = World::new()
  assert_eq(capacity_fill(world, 60), 60)
  assert_eq(world.set_capacity(200), ERR_NONE)
  assert_eq(world.capacity(), 256)
  assert_eq(world.entities.length(), 256)
  assert_eq(world.emitters.length(), 256)
  assert_eq(world.lamps.length(), 256)
  assert_eq(world.launch_state.length(), 256)
  // the first sixty keep their slots and everything they carry
  for id in 1..<=60 {
    assert_eq(world.index_of(id), id - 1)
  }
  // the thirty-second entity carries a lamp and a collider across the resize
  let kept = world.entities[31]
  assert_eq(kept.color(), 0x404040 + 31)
  assert_eq(capacity_fill(world, 196), 256)
  assert_eq(world.used_slots(), 256)
  assert_eq(
    world.spawn_at(
      SHAPE_CUBE,
      Vec3L::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    ERR_CAPACITY,
  )
  assert_eq(world.set_capacity(1000), ERR_NONE)
  assert_eq(world.capacity(), 1024)
  let last = capacity_fill(world, 1)
  assert_eq(last, 257)
  assert_eq(world.index_of(last), 256)
}

///|
test "capacity: no hash names the budget, so one content hashes alike at every tier" {
  let raised = World::new()
  let kept = World::new()
  let early = World::new()
  assert_eq(capacity_fill(raised, 10), 10)
  assert_eq(raised.set_capacity(256), ERR_NONE)
  assert_eq(capacity_fill(kept, 10), 10)
  // a budget inside the current tier changes nothing, and still is a command
  assert_eq(kept.set_capacity(ENTITY_CAPACITY_DEFAULT), ERR_NONE)
  assert_eq(kept.capacity(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(early.set_capacity(1024), ERR_NONE)
  assert_eq(capacity_fill(early, 10), 10)
  assert_eq(raised.sequence(), kept.sequence())
  assert_eq(raised.sequence(), early.sequence())
  assert_eq(raised.state_hash(), kept.state_hash())
  assert_eq(raised.state_hash(), early.state_hash())
  // and every table that is sized by the budget hashes the same empty way
  assert_eq(raised.lamp_hash(), kept.lamp_hash())
  assert_eq(raised.collider_hash(), kept.collider_hash())
  assert_eq(raised.scatter_hash(), kept.scatter_hash())
  assert_eq(raised.emitter_hash(), kept.emitter_hash())
}

///|
test "capacity: a budget that would cut off an alive entity is refused, and touches nothing" {
  let world = World::new()
  assert_eq(world.set_capacity(200), ERR_NONE)
  assert_eq(capacity_fill(world, 100), 100)
  let before = world.state_hash()
  let sequence = world.sequence()
  assert_eq(world.set_capacity(64), ERR_INVALID_VALUE)
  assert_eq(world.capacity(), 256)
  assert_eq(world.last_error(), ERR_INVALID_VALUE)
  assert_eq(world.sequence(), sequence)
  assert_eq(world.state_hash(), before)
  assert_eq(world.set_capacity(0), ERR_INVALID_VALUE)
  assert_eq(world.set_capacity(4097), ERR_INVALID_VALUE)
  // a budget inside the current tier asks for nothing new
  assert_eq(world.set_capacity(256), ERR_NONE)
  assert_eq(world.capacity(), 256)
  assert_eq(world.entities.length(), 256)
  // thirty-six empty slots at the bottom do not help: the slots are kept, so
  // the last entity in use decides
  for id in 1..<=36 {
    assert_eq(world.delete_entity(id), ERR_NONE)
  }
  assert_eq(world.used_slots(), 100)
  assert_eq(world.set_capacity(64), ERR_INVALID_VALUE)
  assert_eq(world.capacity(), 256)
  for id in 65..<=100 {
    assert_eq(world.delete_entity(id), ERR_NONE)
  }
  assert_eq(world.used_slots(), 64)
  assert_eq(world.set_capacity(64), ERR_NONE)
  assert_eq(world.capacity(), 64)
  assert_eq(world.entities.length(), 64)
  for id in 37..<=64 {
    assert_eq(world.index_of(id), id - 1)
  }
  // the slot that is past the table now is free again, and the next one
  // takes the lowest empty slot
  assert_eq(capacity_fill(world, 1), 101)
  assert_eq(world.index_of(101), 0)
}

///|
test "capacity: a copy carries the budget and its tables, and a reset returns to the first tier" {
  let world = World::new()
  assert_eq(world.set_capacity(1024), ERR_NONE)
  assert_eq(capacity_fill(world, 70), 70)
  let copy = world.copy()
  assert_eq(copy.capacity(), 1024)
  assert_eq(copy.entities.length(), 1024)
  assert_eq(copy.launch.length(), 1024)
  assert_eq(copy.index_of(70), 69)
  assert_eq(copy.state_hash(), world.state_hash())
  copy.reset(7U)
  assert_eq(copy.capacity(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(copy.entities.length(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(copy.emitters.length(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(copy.launch_state.length(), ENTITY_CAPACITY_DEFAULT)
  assert_eq(copy.index_of(1), -1)
  assert_eq(copy.used_slots(), 0)
}

///|
test "capacity: the last slot of the largest tier evaluates, draws and simulates like any other" {
  let world = World::new()
  assert_eq(world.set_capacity(4096), ERR_NONE)
  assert_eq(capacity_fill(world, 4096), 4096)
  assert_eq(world.used_slots(), 4096)
  let evaluated = world.copy()
  evaluated.evaluate(30)
  assert_eq(evaluated.launch_state.length(), 4096)
  assert_eq(evaluated.launch_state[4095], 1)
  let matrices = evaluated.world_matrices()
  assert_eq(matrices.length(), 4096)
  // the last cube stands at (7, 7, 7)
  assert_true(view_near(matrices[4095].values[12], 7.0F, 0.0001F))
  assert_true(view_near(matrices[4095].values[13], 7.0F, 0.0001F))
  assert_true(view_near(matrices[4095].values[14], 7.0F, 0.0001F))
  let (places, _written) = evaluated.frame_places(
    evaluated.render_origin(),
    FixedArray::makei(4096, fn(_ : Int32) {
      Mat4::{ values: FixedArray::make(16, 0.0F), }
    }),
  )
  let view = evaluated.frame_view(
    places,
    FRAME_WIDTH,
    FRAME_HEIGHT,
    None,
    ShadowFit::new(4096),
  )
  // sorted by places as by matrices: the last tier's frame draws the same 4096
  let matters = evaluated.frame_matters_at(places, view, None)
  let by_matrices = evaluated.frame_matters(matrices, view, None)
  for index in 0..<4096 {
    assert_eq(matters[index], by_matrices[index])
  }
  assert_eq(matters.length(), 4096)
  let mut drawn = 0
  for index in 0..<4096 {
    if matters[index] {
      drawn += 1
    }
  }
  assert_true(drawn > 0 && drawn < 4096)
  // with nothing declared, the rules have nothing to report
  let output = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
  assert_eq(evaluated.physics_report(30, matrices, None, output), 0)
  // a colliding emitter on the last entity runs in a simulation state whose
  // per-slot table covers its slot
  assert_eq(
    evaluated.set_emitter(
      4096,
      4,
      ONE,
      0,
      0,
      10 * ONE,
      600,
      600,
      7,
      -16 * ONE,
      0,
      1,
      0,
      0,
      collide=1,
    ),
    ERR_NONE,
  )
  let cache = SimCache::new()
  for tick in [0, 1, 10, 60] {
    let sim = match cache.evaluate(evaluated, tick, MAX_SIM_STEPS_PER_CALL) {
      Ok(state) => state
      Err(code) => abort("sim failed at tick \{tick}: \{code}")
    }
    assert_eq(sim.tick, tick)
    assert_eq(sim.slot_offset.length(), 4096)
    assert_eq(sim.slot_offset[4095], 0)
  }
  // an ordinary emitter on it hashes by its slot like any other
  assert_eq(evaluated.particle_hash(30), evaluated.particle_hash(30))
  assert_not_eq(evaluated.particle_hash(30), evaluated.particle_hash(31))
}

///|
fn capacity_bytes(count : Int32) -> FixedArray[Byte] {
  let bytes = FixedArray::make(WORLD_BUDGET_BYTES, b'\x00')
  bytes[0] = CMD_WORLD_BUDGET.to_byte()
  bytes[1] = (count & 0xFF).to_byte()
  bytes[2] = ((count >> 8) & 0xFF).to_byte()
  bytes[3] = ((count >> 16) & 0xFF).to_byte()
  bytes[4] = ((count >> 24) & 0xFF).to_byte()
  bytes
}

///|
test "capacity: the budget travels as a command of its own, and reaches the world it is applied to" {
  let world = World::new()
  let decoded = decode(capacity_bytes(300))
  assert_true(decoded is Ok(Command::WorldBudget(300)))
  let code = match decoded {
    Ok(command) => apply(world, command)
    Err(_) => ERR_MALFORMED
  }
  assert_eq(code, ERR_NONE)
  assert_eq(world.capacity(), 1024)
  // a count nothing holds is refused, and a table that ends early or runs
  // long is malformed
  assert_eq(apply(world, Command::WorldBudget(0)), ERR_INVALID_VALUE)
  let short = FixedArray::makei(WORLD_BUDGET_BYTES - 1, fn(i : Int32) -> Byte {
    capacity_bytes(64)[i]
  })
  assert_true(decode(short) is Err(ERR_MALFORMED))
  let long = FixedArray::makei(WORLD_BUDGET_BYTES + 1, fn(i : Int32) -> Byte {
    if i < WORLD_BUDGET_BYTES {
      capacity_bytes(64)[i]
    } else {
      b'\x00'
    }
  })
  assert_true(decode(long) is Err(ERR_MALFORMED))
  // a staged copy takes the budget and the published world does not
  let staged = world.copy()
  assert_eq(apply(staged, Command::WorldBudget(4096)), ERR_NONE)
  assert_eq(staged.capacity(), 4096)
  assert_eq(world.capacity(), 1024)
}

///|
// the kept range and a scan of the whole table must say the same, and nothing
// alive may sit past its end
fn capacity_check(world : World) -> Unit raise {
  assert_eq(world.used(), world.used_slots())
  for index in world.used()..<world.capacity() {
    assert_false(world.entities[index].alive)
  }
}

///|
test "capacity: the slots in use end one past the last alive one, through spawns, deletes, copies, resizes and a reset" {
  let world = World::new()
  assert_eq(world.used(), 0)
  let first = capacity_fill(world, 5)
  assert_eq(first, 5)
  assert_eq(world.used(), 5)
  // the last one gone: the range shrinks with it; one lower gone: it does not
  assert_eq(world.delete_entity(5), ERR_NONE)
  assert_eq(world.used(), 4)
  assert_eq(world.delete_entity(2), ERR_NONE)
  assert_eq(world.used(), 4)
  assert_eq(capacity_fill(world, 1), 6)
  // the lowest free slot is taken first, so the range does not grow
  assert_eq(world.index_of(6), 1)
  assert_eq(world.used(), 4)
  assert_eq(capacity_fill(world, 1), 7)
  assert_eq(world.index_of(7), 4)
  assert_eq(world.used(), 5)
  capacity_check(world)
  // a deterministic walk of spawns, deletes, copies and resizes
  let mut step = 12345
  for round in 0..<600 {
    step = ((step.to_int64() * 1_103_515_245L + 12_345L) % 2_147_483_647L).to_int()
    let alive = world.entity_count()
    if step % 3 == 0 && alive > 0 {
      // the (step mod alive)-th entity in id order
      let wanted = step % alive
      let mut seen = 0
      let mut target = 0
      for index in 0..<world.used() {
        if world.entities[index].alive {
          if seen == wanted {
            target = world.entities[index].id()
          }
          seen += 1
        }
      }
      assert_eq(world.delete_entity(target), ERR_NONE)
    } else if alive == world.capacity() {
      if world.capacity() < 4096 {
        assert_eq(world.set_capacity(world.capacity() * 4), ERR_NONE)
      }
    } else {
      ignore(capacity_fill(world, 1))
    }
    if step % 97 == 0 && world.used() > 1 {
      // the smallest budget that holds what is in use
      assert_eq(world.set_capacity(world.used()), ERR_NONE)
    }
    capacity_check(world)
    let copy = world.copy()
    capacity_check(copy)
    copy.evaluate(round)
    capacity_check(copy)
    assert_eq(copy.used(), world.used())
  }
  // everything gone, the range is empty again
  for index in 0..<world.used() {
    if world.entities[index].alive {
      assert_eq(world.delete_entity(world.entities[index].id()), ERR_NONE)
    }
  }
  assert_eq(world.used(), 0)
  capacity_check(world)
  ignore(capacity_fill(world, 3))
  world.reset(5U)
  assert_eq(world.used(), 0)
  capacity_check(world)
}
