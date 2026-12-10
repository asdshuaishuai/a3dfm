///|
fn sim_drop_world(
  restitution : Int32,
  friction : Int32,
  tilt : Int32,
  speed : Int32,
) -> (World, Int32) raise {
  let world = World::new()
  world.reset(1U)
  let floor = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 0, y: -ONE / 2, z: 0, },
    Vec3::{ x: 4 * ONE, y: ONE / 2, z: 4 * ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(world.set_collider(floor, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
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
      1,
      speed,
      0,
      tilt,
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
      restitution~,
      friction~,
      drag=0,
      settle_speed=ONE / 8,
    ),
    ERR_NONE,
  )
  (world, world.find_index(drop))
}

///|
test "colliding particles bounce to e^2 height, damp tangentially, and settle without penetrating" {
  let (world, slot) = sim_drop_world(ONE / 2, ONE / 4, 0, 0)
  let cache = SimCache::new()
  let mut bounced = false
  let mut peak_after_bounce = 0
  let mut settled = false
  let mut settled_y = 0
  for t in 0..<=360 {
    let sim = match cache.evaluate(world, t, MAX_SIM_STEPS_PER_CALL) {
      Ok(state) => state
      Err(code) => abort("sim failed at tick \{t}: \{code}")
    }
    let idx = sim.slot_offset[slot]
    assert_true(idx >= 0)
    assert_true((sim.flags[idx] & SIM_FLAG_ALIVE) != 0)
    assert_true(sim.py[idx] >= 0)
    if (sim.flags[idx] & SIM_FLAG_COLLIDED) != 0 {
      bounced = true
      if sim.py[idx] > peak_after_bounce {
        peak_after_bounce = sim.py[idx]
      }
    }
    if (sim.flags[idx] & SIM_FLAG_SLEEPING) != 0 {
      if !settled {
        settled = true
        settled_y = sim.py[idx]
      } else {
        assert_eq(sim.py[idx], settled_y)
        assert_eq(sim.vy[idx], 0)
      }
    }
  }
  assert_true(bounced)
  assert_true(settled)
  let expected_peak = ONE / 2
  let diff = if peak_after_bounce > expected_peak {
    peak_after_bounce - expected_peak
  } else {
    expected_peak - peak_after_bounce
  }
  assert_true(diff < ONE / 8)
  let (slanted, s_slot) = sim_drop_world(ONE / 2, ONE / 2, PI / 2, 2 * ONE)
  let s_cache = SimCache::new()
  let before_hit = match s_cache.evaluate(slanted, 10, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("slanted before hit")
  }
  let s_idx = before_hit.slot_offset[s_slot]
  let vx_before = before_hit.vx[s_idx]
  assert_true(vx_before > ONE)
  let after_hit = match s_cache.evaluate(slanted, 50, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("slanted after hit")
  }
  assert_true((after_hit.flags[s_idx] & SIM_FLAG_COLLIDED) != 0)
  assert_true(after_hit.vx[s_idx] < vx_before * 3 / 4)
}

///|
test "stateful simulation is cross-engine deterministic and checkpoint seek matches replay from zero" {
  let (first, slot) = sim_drop_world(ONE / 2, ONE / 4, PI / 6, ONE)
  let (second, _) = sim_drop_world(ONE / 2, ONE / 4, PI / 6, ONE)
  let cache_a = SimCache::new()
  let cache_b = SimCache::new()
  let direct = match cache_a.evaluate(first, 240, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("direct 240 failed")
  }
  let _ = match cache_b.evaluate(second, 500, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("advance 500 failed")
  }
  assert_true(cache_b.checkpoint_count() > 0)
  assert_true(cache_b.checkpoint_count() <= MAX_CHECKPOINTS)
  let rewound = match cache_b.evaluate(second, 240, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("rewind 240 failed")
  }
  assert_eq(rewound.digest(), direct.digest())
  let idx = direct.slot_offset[slot]
  assert_eq(rewound.px[idx], direct.px[idx])
  assert_eq(rewound.py[idx], direct.py[idx])
  assert_eq(rewound.pz[idx], direct.pz[idx])
  assert_eq(rewound.vx[idx], direct.vx[idx])
  assert_eq(rewound.vy[idx], direct.vy[idx])
  assert_eq(rewound.vz[idx], direct.vz[idx])
  assert_true(cache_b.last_steps() < 240)
}

///|
test "physics author hash isolates rendering edits and budget protects long jumps" {
  let (world, slot) = sim_drop_world(ONE / 2, ONE / 4, 0, 0)
  let cache = SimCache::new()
  let at60 = match cache.evaluate(world, 60, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("at60 failed")
  }
  assert_eq(cache.last_steps(), 60)
  let hash_before = world.sim_author_hash()
  ignore(
    world.set_camera(
      Vec3::{ x: 2 * ONE, y: 3 * ONE, z: 5 * ONE, },
      Vec3::zero(),
    ),
  )
  ignore(world.set_light(Vec3::{ x: ONE, y: 6 * ONE, z: 2 * ONE, }, 0xFFEECC))
  ignore(world.set_color(world.entity(slot).id(), 0x112233))
  assert_eq(world.sim_author_hash(), hash_before)
  let again = match cache.evaluate(world, 60, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("again failed")
  }
  assert_eq(cache.last_steps(), 0)
  assert_eq(again.digest(), at60.digest())
  let blocked = match cache.evaluate(world, 5000, 100) {
    Err(code) => code
    Ok(_) => abort("budget should reject 4940 steps")
  }
  assert_eq(blocked, ERR_SIM_BUDGET)
  let (r1, s1, d1) = cache.warm(world, 180, 50)
  assert_eq(r1, 110)
  assert_eq(s1, 50)
  assert_true(!d1)
  let (r2, _, d2) = cache.warm(world, 180, 100)
  assert_eq(r2, 180)
  assert_true(d2)
  let fresh = SimCache::new()
  let ref180 = match fresh.evaluate(world, 180, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("ref180 failed")
  }
  let warmed = match cache.evaluate(world, 180, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("warmed failed")
  }
  assert_eq(warmed.digest(), ref180.digest())
  assert_eq(cache.last_steps(), 0)
}

///|
test "sphere colliders deflect particles and non-colliding emitters keep exact legacy hashes" {
  let world = World::new()
  world.reset(2U)
  let ball = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(
    world.set_collider(ball, COLLIDER_SPHERE, COLLIDER_STATIC),
    ERR_NONE,
  )
  let drop = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE / 2, y: 2 * ONE, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_emitter(
      drop,
      1,
      0,
      0,
      0,
      10 * ONE,
      200,
      200,
      3,
      -16 * ONE,
      0,
      1,
      0,
      0,
      collide=1,
      restitution=ONE / 2,
      friction=0,
    ),
    ERR_NONE,
  )
  let cache = SimCache::new()
  let after = match cache.evaluate(world, 45, MAX_SIM_STEPS_PER_CALL) {
    Ok(s) => s
    Err(_) => abort("sphere collide failed")
  }
  let idx = after.slot_offset[world.find_index(drop)]
  assert_true((after.flags[idx] & SIM_FLAG_COLLIDED) != 0)
  assert_true(after.vx[idx] > 0)
  let plain_a = World::new()
  plain_a.reset(5U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let e_a = plain_a.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  assert_eq(
    plain_a.set_emitter(
      e_a,
      8,
      ONE,
      ONE / 4,
      0,
      5 * ONE,
      60,
      60,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let plain_b = World::new()
  plain_b.reset(5U)
  let e_b = plain_b.spawn(SHAPE_ORB, Vec3::zero(), unit, Vec3::zero(), 0xFFFFFF)
  assert_eq(
    plain_b.set_emitter(
      e_b,
      8,
      ONE,
      ONE / 4,
      0,
      5 * ONE,
      60,
      60,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
      collide=0,
      restitution=ONE,
      friction=ONE,
      drag=2 * ONE,
    ),
    ERR_NONE,
  )
  assert_eq(plain_a.state_hash(), plain_b.state_hash())
  assert_true(!plain_a.has_colliding_emitters())
}
