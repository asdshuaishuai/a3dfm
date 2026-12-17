///|
// The closed form of a spring's step response in double precision: what the fixed-point
// envelope is judged against
fn spring_closed(omega : Double, zeta : Double, seconds : Double) -> Double {
  if zeta < 1.0 {
    let damped = omega * (1.0 - zeta * zeta).sqrt()
    1.0 -
    @math.exp(-zeta * omega * seconds) *
    (
      @math.cos(damped * seconds) +
      zeta * omega / damped * @math.sin(damped * seconds)
    )
  } else if zeta == 1.0 {
    1.0 - @math.exp(-omega * seconds) * (1.0 + omega * seconds)
  } else {
    // the two exponentials, each decaying: the hyperbolic form overflows long before
    // its product with the decay would be small
    let rate = omega * (zeta * zeta - 1.0).sqrt()
    let ratio = zeta * omega / rate
    let slow = @math.exp(-(zeta * omega - rate) * seconds)
    let fast = @math.exp(-(zeta * omega + rate) * seconds)
    1.0 - ((1.0 + ratio) * slow + (1.0 - ratio) * fast) / 2.0
  }
}

///|
// Every damping from critical on, against the equation: the envelope used to be the
// critically damped shape whatever zeta was, with the decay at zeta w but the bracket at w
test "a spring from critical damping on follows the closed form of its equation" {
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
  let mut worst = 0
  for
    zeta in [
      ONE,
      ONE + ONE / 65536,
      ONE + ONE / 256,
      ONE + ONE / 16,
      2 * ONE,
      5 * ONE / 2,
      3 * ONE,
      4 * ONE,
    ] {
    for omega in [ONE / 16, ONE, 8 * ONE, 48 * ONE, 64 * ONE] {
      let set = world.set_track(
        1,
        flap,
        TRACK_ROTATION,
        TRACK_SPRING,
        TRACK_CLAMP,
        TRACK_LINEAR,
        0,
        600,
        0,
        false,
        track_keys([0, 0, 0, 0, ONE, 0, omega, zeta]),
        2,
      )
      assert_eq(set, ERR_NONE)
      let w = omega.to_double() / 65536.0
      let z = zeta.to_double() / 65536.0
      let mut previous = 0
      for tick in 0..<=600 {
        world.evaluate(tick)
        let value = world.entities[slot].rotation().y
        let expected = spring_closed(w, z, tick.to_double() / 60.0)
        let target = (expected * 65536.0 + 0.5).to_int()
        let error = abs_int(value - target)
        if error > worst {
          worst = error
        }
        if z > 1.0 {
          // it climbs to the target one way and never past it; what is left of the way
          // may wobble by an eighth, which is the fixed-point decay's own error near
          // the asymptote
          let left = ONE - value
          let before = ONE - previous
          assert_true(left <= before + before / 8 + 2)
        }
        previous = value
      }
    }
  }
  // sixteen steps of the coordinate is 2.4e-4: the decay's own fixed-point error. The
  // grid reads twelve; the old envelope read 46 416 at zeta 2.5
  assert_true(worst <= ONE / 4096)
}

///|
test "an overdamped spring is slower than a critical one and speeds nothing up with damping" {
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
  let at = fn(zeta : Int32, tick : Int32) -> Int32 {
    ignore(
      world.set_track(
        1,
        flap,
        TRACK_ROTATION,
        TRACK_SPRING,
        TRACK_CLAMP,
        TRACK_LINEAR,
        0,
        240,
        0,
        false,
        track_keys([0, 0, 0, 0, ONE, 0, 4 * ONE, zeta]),
        2,
      ),
    )
    world.evaluate(tick)
    world.entities[slot].rotation().y
  }
  let critical = at(ONE, 20)
  let overdamped = at(5 * ONE / 2, 20)
  let more = at(4 * ONE, 20)
  assert_true(critical > overdamped)
  assert_true(overdamped > more)
  // the closed forms at a third of a second: 0.38494, 0.20833 and 0.14181
  assert_true(abs_int(critical - 25_227) < ONE / 512)
  assert_true(abs_int(overdamped - 13_653) < ONE / 512)
  assert_true(abs_int(more - 9_294) < ONE / 512)
}
