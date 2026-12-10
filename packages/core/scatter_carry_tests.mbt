///|
// a nozzle with eight particles that sit where they are born and live long,
// and a field over it that carries `carry` of itself from one tick to the next
fn carry_world(
  carry : Int32,
  iterations : Int32,
  operator : Int32,
  seed : UInt32,
) -> (World, Int32) raise {
  let world = World::new()
  world.reset(seed)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: ONE / 2, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  assert_eq(
    world.set_emitter(
      nozzle,
      8,
      0,
      0,
      0,
      0,
      3600,
      3600,
      5,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      iterations,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      operator,
      0,
      0,
      carry~,
    ),
    ERR_NONE,
  )
  (world, world.find_index(nozzle))
}

///|
// a floor, and above it a nozzle that lets all its particles go at its first
// tick and lets them fall: on the closed form, or through the simulation when
// `collide` is set, with a field that carries
fn carry_falling_world(collide : Int32, carry : Int32) -> (World, Int32) raise {
  let world = World::new()
  world.reset(1U)
  let floor = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 0, y: -ONE / 2, z: 0, },
    Vec3::{ x: 4 * ONE, y: ONE / 2, z: 4 * ONE, },
    Vec3::zero(),
    0x808080,
  )
  ignore(world.set_collider(floor, COLLIDER_BOX, COLLIDER_STATIC))
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: 2 * ONE, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_emitter(
      drop,
      8,
      0,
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
      collide~,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_scatter(
      drop,
      8,
      0,
      ONE / 2,
      Vec3::{ x: 0, y: ONE, z: 0, },
      Vec3::{ x: 3 * ONE, y: 3 * ONE, z: 3 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
      carry~,
    ),
    ERR_NONE,
  )
  (world, world.find_index(drop))
}

///|
fn carry_state(
  cache : SimCache,
  world : World,
  tick : Int32,
) -> ParticleSimState {
  match cache.evaluate(world, tick, MAX_SIM_STEPS_PER_CALL) {
    Ok(state) => state
    Err(code) => abort("the cache refused tick \{tick}: \{code}")
  }
}

///|
// to a tick that one call's budget does not reach from where the cache stands:
// warming takes it in the slices its budget affords
fn carry_reach(cache : SimCache, world : World, tick : Int32) -> Unit raise {
  let mut reached = 0
  let mut done = false
  while !done {
    let (at, _, finished) = cache.warm(world, tick, MAX_SIM_STEPS_PER_CALL)
    reached = at
    done = finished
  }
  assert_eq(reached, tick)
}

///|
fn carry_read(
  world : World,
  slot : Int32,
  state : ParticleSimState,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let view = world.copy()
  view.attach_sim(Some(state))
  view.scatter_field(slot, tick, field)
}

///|
fn carry_plain(
  world : World,
  slot : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let view = world.copy()
  view.evaluate(tick)
  view.scatter_field(slot, tick, field)
}

///|
fn carry_centroid_y(field : FixedArray[Float], cells : Int32) -> Float {
  let n = 8
  let mut mass = 0.0F
  let mut moment = 0.0F
  for cell in 0..<cells {
    let density = field[cell * SCATTER_CHANNELS]
    // the box runs from y = -2 to 4; a cell is counted at its centre
    // a cell is (z * n + y) * n + x
    let row = cell / n % n
    let y = -2.0F + (Float::from_int(row) + 0.5F) * 0.75F
    mass += density
    moment += density * y
  }
  if mass > 0.0F {
    moment / mass
  } else {
    0.0F
  }
}

///|
test "a field that carries is the tick's samples and the part of the tick before it keeps, against the closed form" {
  let cells = 8 * 8 * 8
  let field = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let plain_field = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  for carry in [ONE / 2, 3 * ONE / 4] {
    for iterations in [0, 4] {
      let (world, slot) = carry_world(carry, iterations, SCATTER_ISOTROPIC, 1U)
      let (plain, plain_slot) = carry_world(
        0,
        iterations,
        SCATTER_ISOTROPIC,
        1U,
      )
      let cache = SimCache::new()
      let keep = Float::from_int(carry) / 65536.0F
      let expected = Array::make(cells, 0.0F)
      let mut expected_mass = 0.0F
      for tick in 0..<=120 {
        let state = carry_state(cache, world, tick)
        assert_eq(state.fields.length(), 1)
        assert_eq(carry_read(world, slot, state, tick, field), cells)
        assert_eq(carry_plain(plain, plain_slot, tick, plain_field), cells)
        let mut mass = 0.0F
        let mut plain_mass = 0.0F
        for cell in 0..<cells {
          // the operator spreads a cell's content, so cell by cell the
          // recurrence holds only where it does not run
          if iterations == 0 {
            expected[cell] = (1.0F - keep) *
              plain_field[cell * SCATTER_CHANNELS] +
              keep * expected[cell]
            let difference = field[cell * SCATTER_CHANNELS] - expected[cell]
            assert_true(difference.abs() <= 0.00001F * (1.0F + expected[cell]))
          }
          mass += field[cell * SCATTER_CHANNELS]
          plain_mass += plain_field[cell * SCATTER_CHANNELS]
        }
        // the isotropic operator keeps what it is given, so the mass follows
        // the recurrence with it or without it
        expected_mass = (1.0F - keep) * plain_mass + keep * expected_mass
        let difference = mass - expected_mass
        assert_true(difference.abs() <= 0.001F * (1.0F + expected_mass))
      }
      assert_true(expected_mass > 0.0F)
    }
  }
}

///|
test "a carried field walks and seeks to the same bits on two caches and two worlds" {
  let (world, _) = carry_world(3 * ONE / 4, 2, SCATTER_ISOTROPIC, 3U)
  let walker = SimCache::new()
  let mut walked : ParticleSimState? = None
  for tick in 0..<=137 {
    walked = Some(carry_state(walker, world, tick))
  }
  let jumper = SimCache::new()
  // a tick with a field that carries costs more than one particle step, so
  // 200 of them do not fit one call: refused, and the cache stays where it was
  assert_eq(
    match jumper.evaluate(world, 200, MAX_SIM_STEPS_PER_CALL) {
      Ok(_) => ERR_NONE
      Err(code) => code
    },
    ERR_SIM_BUDGET,
  )
  assert_eq(jumper.current_tick(), 0)
  carry_reach(jumper, world, 200)
  let sought = carry_state(jumper, world, 137)
  // back from the checkpoint nearest below, never from the start
  assert_eq(jumper.last_steps(), 7)
  let walked = walked.unwrap()
  assert_eq(sought.digest(), walked.digest())
  assert_eq(sought.fields.length(), 1)
  assert_eq(walked.fields.length(), 1)
  for channel in 0..<SCATTER_STATE_CHANNELS {
    for cell in 0..<512 {
      assert_eq(
        sought.fields[0].channels[channel][cell].reinterpret_as_int(),
        walked.fields[0].channels[channel][cell].reinterpret_as_int(),
      )
    }
  }
  // the digest is the field's bits: a tick apart they differ
  assert_not_eq(carry_state(jumper, world, 136).digest(), sought.digest())
  let (other, _) = carry_world(3 * ONE / 4, 2, SCATTER_ISOTROPIC, 3U)
  let third = SimCache::new()
  for tick in 0..<=137 {
    ignore(carry_state(third, other, tick))
  }
  assert_eq(third.current_digest(), walked.digest())
}

///|
test "a carried field's cache keeps what the field does not read: the camera, the light and other entities" {
  let (world, slot) = carry_world(ONE / 2, 1, SCATTER_ADVECT, 1U)
  let nozzle = world.entities[slot].id()
  let cache = SimCache::new()
  ignore(carry_state(cache, world, 12))
  assert_eq(cache.checkpoint_count(), 1)
  let author = cache.author()
  ignore(
    world.set_camera(
      Vec3::{ x: 5 * ONE, y: 4 * ONE, z: 6 * ONE, },
      Vec3::zero(),
    ),
  )
  ignore(
    world.set_light(Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, }, 0xFFF1D6),
  )
  let bystander = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 6 * ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x123456,
  )
  ignore(world.set_color(bystander, 0x654321))
  assert_eq(world.sim_author_hash(), author)
  ignore(carry_state(cache, world, 13))
  assert_eq(cache.checkpoint_count(), 1)
  // the emitter's colour is in every sample
  ignore(world.set_color(nozzle, 0x00FF00))
  let recoloured = world.sim_author_hash()
  assert_not_eq(recoloured, author)
  ignore(carry_state(cache, world, 8))
  assert_eq(cache.checkpoint_count(), 0)
  // so is where the emitter stands
  ignore(world.move_entity(nozzle, Vec3::{ x: ONE / 4, y: ONE / 2, z: 0, }))
  let moved = world.sim_author_hash()
  assert_not_eq(moved, recoloured)
  // and the field's own configuration
  ignore(
    world.set_scatter(
      nozzle,
      8,
      3,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ADVECT,
      0,
      0,
      carry=ONE / 2,
    ),
  )
  let restated = world.sim_author_hash()
  assert_not_eq(restated, moved)
  ignore(
    world.set_scatter(
      nozzle,
      8,
      1,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ADVECT,
      0,
      0,
      carry=ONE / 4,
    ),
  )
  assert_not_eq(world.sim_author_hash(), restated)
  // and a track, which may drive any of it
  let keys : FixedArray[Int32] = FixedArray::makei(8, fn(i : Int32) {
    if i == 4 {
      60
    } else {
      0
    }
  })
  assert_eq(
    world.set_track(
      1,
      nozzle,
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
  assert_not_eq(world.sim_author_hash(), restated)
}

///|
test "a tick with a carried field costs what its operator steps cost, and the budget counts it" {
  let (small, _) = carry_world(ONE / 2, 4, SCATTER_ANISOTROPIC, 1U)
  // what the field passes over and its steps, by the share of 16^3 cells it has
  assert_eq(
    small.sim_step_weight(),
    1 +
    SIM_CARRY_FLOOR +
    (SIM_CARRY_CELLS + 4 * SIM_STEP_ANISOTROPIC) * 512 / 4096,
  )
  let (world, slot) = carry_world(ONE / 2, 2, SCATTER_ADVECT, 1U)
  let nozzle = world.entities[slot].id()
  ignore(
    world.set_scatter(
      nozzle,
      16,
      2,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ADVECT,
      0,
      0,
      carry=ONE / 2,
    ),
  )
  assert_eq(
    world.sim_step_weight(),
    1 + SIM_CARRY_FLOOR + SIM_CARRY_CELLS + 2 * SIM_STEP_ADVECT,
  )
  let weight = world.sim_step_weight()
  let cache = SimCache::new()
  let full = MAX_SIM_STEPS_PER_CALL / weight
  // as many ticks as the budget affords whole go through in one call
  ignore(carry_state(cache, world, full))
  assert_eq(cache.last_steps(), full)
  // one more from the start is over the budget, and a refused call leaves the
  // cache where it was
  let fresh = SimCache::new()
  assert_eq(
    match fresh.evaluate(world, full + 1, MAX_SIM_STEPS_PER_CALL) {
      Ok(_) => ERR_NONE
      Err(code) => code
    },
    ERR_SIM_BUDGET,
  )
  assert_eq(fresh.current_tick(), 0)
  assert_eq(fresh.last_steps(), 0)
  // warming takes the ticks its budget affords (here one call's worth of the
  // two it is asked for), and one tick at the least
  let (reached, steps, done) = cache.warm(
    world,
    full * 3,
    MAX_SIM_STEPS_PER_CALL,
  )
  assert_eq(steps, full)
  assert_eq(reached, full * 2)
  assert_false(done)
  let (reached, single, done) = cache.warm(world, reached + 5, 1)
  assert_eq(single, 1)
  assert_eq(reached, full * 2 + 1)
  assert_false(done)
}

///|
test "a carried field takes its samples from the simulation when its emitter collides, and its first tick is that tick's samples times what it does not keep" {
  let cells = 8 * 8 * 8
  let field = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let plain_field = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let (world, slot) = carry_falling_world(1, 3 * ONE / 4)
  // the same colliding emitter without the carry: its field is the tick's
  // samples, read from the same simulation (the closed form is already going
  // round at tick 0 where the simulation starts empty, so it is no reference)
  let (plain, plain_slot) = carry_falling_world(1, 0)
  let cache = SimCache::new()
  let plain_cache = SimCache::new()
  let keep = Float::from_int(3 * ONE / 4) / 65536.0F
  let first = carry_state(cache, world, 0)
  assert_eq(carry_read(world, slot, first, 0, field), cells)
  let plain_first = carry_state(plain_cache, plain, 0)
  assert_eq(carry_read(plain, plain_slot, plain_first, 0, plain_field), cells)
  for cell in 0..<cells {
    let expected = (1.0F - keep) * plain_field[cell * SCATTER_CHANNELS]
    let difference = field[cell * SCATTER_CHANNELS] - expected
    assert_true(difference.abs() <= 0.00001F * (1.0F + expected))
  }
  // the particles fall and come to rest on the floor, and the field follows
  // them down: there is nothing left of the tick's samples but what fell
  let early = carry_state(cache, world, 10)
  ignore(carry_read(world, slot, early, 10, field))
  let high = carry_centroid_y(field, cells)
  carry_reach(cache, world, 300)
  let late = carry_state(cache, world, 300)
  ignore(carry_read(world, slot, late, 300, field))
  let low = carry_centroid_y(field, cells)
  assert_true(low < high - 0.5F)
  assert_true(low > -0.2F)
}

///|
test "a field that does not carry is still a function of the tick alone and holds no state" {
  let (world, slot) = carry_world(0, 2, SCATTER_ISOTROPIC, 1U)
  let nozzle = world.entities[slot].id()
  assert_false(world.sim_needed())
  assert_eq(world.continuing_fields(), 0)
  let hash = world.scatter_hash()
  ignore(
    world.set_scatter(
      nozzle,
      8,
      2,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
      carry=0,
    ),
  )
  // the share joins the state hash only where there is one
  assert_eq(world.scatter_hash(), hash)
  ignore(
    world.set_scatter(
      nozzle,
      8,
      2,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
      carry=ONE / 2,
    ),
  )
  let carried = world.scatter_hash()
  assert_not_eq(carried, hash)
  assert_true(world.sim_needed())
  // nothing may keep all of itself, nor owe any
  for carry in [ONE, -1] {
    assert_eq(
      world.set_scatter(
        nozzle,
        8,
        2,
        ONE / 2,
        Vec3::zero(),
        Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
        ONE,
        ONE,
        SCATTER_ISOTROPIC,
        0,
        0,
        carry~,
      ),
      ERR_INVALID_VALUE,
    )
  }
  // and a recipe has nothing to carry
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      2,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
      source=SCATTER_SOURCE_NOISE,
      carry=ONE / 2,
    ),
    ERR_INVALID_VALUE,
  )
  // a rejected command leaves the field as it was
  assert_eq(world.scatter_hash(), carried)
  // and with no share again it is a function of the tick alone
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      2,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
      carry=0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter_hash(), hash)
  assert_false(world.sim_needed())
  let cells = 8 * 8 * 8
  let field = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  assert_eq(carry_plain(world, slot, 400, field), cells)
  let mut peak = 0.0F
  for cell in 0..<cells {
    if field[cell * SCATTER_CHANNELS] > peak {
      peak = field[cell * SCATTER_CHANNELS]
    }
  }
  assert_true(peak > 0.0F)
}
