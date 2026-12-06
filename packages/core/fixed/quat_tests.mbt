///|
// degrees as a Q16.16 angle, rounded to the nearest step
fn quat_degrees(angle : Double) -> Int32 {
  let steps = angle * 3.141592653589793 * 65536.0 / 180.0
  if steps >= 0.0 {
    (steps + 0.5).to_int()
  } else {
    -(-steps + 0.5).to_int()
  }
}

///|
// the cosine of the turn between two orientations, Q16.16
fn quat_turn(a : Quat, b : Quat) -> Int32 {
  ((quat_dot(a, b) + 32_768L) >> 16).to_int()
}

///|
// two angles in (-π, π] are the same turn when they are close, or when one
// sits just past π and the other just past -π
fn quat_near_turn(actual : Int32, expected : Int32, tolerance : Int32) -> Bool {
  let mut error = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  if error > PI {
    error = TAU - error
  }
  error <= tolerance
}

///|
fn quat_same(a : Quat, b : Quat, tolerance : Int32) -> Bool {
  near_q(a.w, b.w, tolerance) &&
  near_q(a.x, b.x, tolerance) &&
  near_q(a.y, b.y, tolerance) &&
  near_q(a.z, b.z, tolerance)
}

///|
test "inverse sine and the angle of a point come back from the fixed-point sine" {
  assert_true(near_q(asin_q(0), 0, 2))
  // the sine is flat at its ends: a step of it is three parts in a thousand of the angle
  assert_true(near_q(asin_q(ONE), PI / 2, 256))
  assert_true(near_q(asin_q(-ONE), -PI / 2, 256))
  assert_true(near_q(asin_q(ONE / 2), PI / 6, 4))
  // whatever goes in as a sine comes back out of the sine of it
  for step in 1..<64 {
    let ratio = step * ONE / 64
    assert_true(near_q(sin_q(asin_q(ratio)), ratio, 4))
    assert_true(near_q(sin_q(asin_q(-ratio)), -ratio, 4))
  }
  assert_true(atan2_q(0, 0) == 0)
  assert_true(near_q(atan2_q(0, ONE), 0, 1))
  assert_true(near_q(atan2_q(ONE, 0), PI / 2, 4))
  assert_true(near_q(atan2_q(0, -ONE), PI, 4))
  assert_true(near_q(atan2_q(-ONE, 0), -PI / 2, 4))
  assert_true(near_q(atan2_q(ONE, ONE), PI / 4, 4))
  assert_true(near_q(atan2_q(-ONE, -ONE), -3 * PI / 4, 4))
  assert_true(near_q(atan2_q(ONE, -ONE), 3 * PI / 4, 4))
  assert_true(near_q(atan2_q(-ONE, ONE), -PI / 4, 4))
  // and the size of the point does not matter
  assert_true(near_q(atan2_q(3 * ONE, 5 * ONE), atan2_q(6 * ONE, 10 * ONE), 1))
  assert_true(
    quat_near_turn(atan2_q(ONE / 16, -ONE / 8), atan2_q(4 * ONE, -8 * ONE), 4),
  )
  for step in 0..<72 {
    let expected = quat_degrees((step * 5 - 180).to_double())
    let sine = sin_q(expected)
    let cosine = cos_q(expected)
    assert_true(quat_near_turn(atan2_q(sine, cosine), expected, 6))
  }
}

///|
test "Euler angles go to a quaternion and come back, away from a half turn about x" {
  for pitch in [-88, -80, -45, -10, 0, 30, 79, 88] {
    for yaw in [-170, -90, -1, 0, 60, 180] {
      for roll in [-179, -120, 0, 45, 175] {
        let x = quat_degrees(pitch.to_double())
        let y = quat_degrees(yaw.to_double())
        let z = quat_degrees(roll.to_double())
        let q = quat_from_euler(x, y, z)
        // the quaternion has a reach of one
        let reach = quat_reach(q).to_int()
        assert_true(reach - ONE < ONE / 256 && ONE - reach < ONE / 256)
        let back = quat_to_euler(q)
        assert_true(near_q(back.x, x, ONE / 256))
        assert_true(quat_near_turn(back.y, y, ONE / 256))
        assert_true(quat_near_turn(back.z, z, ONE / 256))
      }
    }
  }
  // a point of the quaternion: the axis of a quarter turn about z times the sine of half of it
  let quarter = quat_from_euler(0, 0, PI / 2)
  assert_true(
    quat_same(quarter, Quat::{ w: 46_341, x: 0, y: 0, z: 46_341, }, 4),
  )
}

///|
test "at a half turn about x the yaw carries the roll, and the orientation is the same" {
  for sign in [1, -1] {
    for yaw in [-2.0, 0.0, 1.3] {
      for roll in [-1.1, 0.0, 2.4] {
        let half = sign * PI / 2
        let y = (yaw * 65536.0).to_int()
        let z = (roll * 65536.0).to_int()
        let q = quat_from_euler(half, y, z)
        let back = quat_to_euler(q)
        // the turn about x is the half one, to the flat end of the sine, and z reads zero
        assert_true(near_q(back.x, half, ONE / 128))
        assert_true(back.z == 0)
        // and the three that come back are the same rotation: the cosine of
        // the turn between the two quaternions is one
        let again = quat_from_euler(back.x, back.y, back.z)
        // a quaternion and its opposite name one rotation, so the cosine of
        // the turn is one or minus one
        let turn = quat_turn(q, again)
        assert_true(
          (turn - ONE).abs() < ONE / 256 || (turn + ONE).abs() < ONE / 256,
        )
      }
    }
  }
}

///|
test "the arc between two orientations is the short way, at one angular speed" {
  let start = quat_from_euler(0, 0, 0)
  // a turn of 350 degrees about z falls 10 short of a whole one, so the arc
  // between it and no turn runs the other way: halfway is 5 degrees back
  let nearly = quat_from_euler(0, 0, quat_degrees(350.0))
  let middle = quat_to_euler(quat_slerp(start, nearly, ONE / 2))
  assert_true(near_q(middle.x, 0, ONE / 256))
  assert_true(near_q(middle.y, 0, ONE / 256))
  assert_true(near_q(middle.z, quat_degrees(-5.0), ONE / 128))
  // halfway to a half turn about y is a quarter turn
  let half = quat_from_euler(0, PI, 0)
  let quarter = quat_to_euler(quat_slerp(start, half, ONE / 2))
  assert_true(near_q(quarter.y, PI / 2, ONE / 128))
  assert_true(near_q(quarter.x, 0, ONE / 256))
  assert_true(near_q(quarter.z, 0, ONE / 256))
  // two orientations nothing like each other: twelve steps of the arc turn
  // through the same angle each
  let from = Quat::{
    ..quat_from_euler(
      quat_degrees(20.0),
      quat_degrees(-70.0),
      quat_degrees(160.0),
    ),
  }
  let to = quat_from_euler(
    quat_degrees(-110.0),
    quat_degrees(40.0),
    quat_degrees(-30.0),
  )
  let mut smallest = 0.0F
  let mut largest = 0.0F
  let mut previous = from
  for step in 1..<=12 {
    let next = quat_slerp(from, to, step * ONE / 12)
    let reach = quat_reach(next).to_int()
    assert_true(reach - ONE < ONE / 128 && ONE - reach < ONE / 128)
    let cosine = quat_turn(previous, next)
    let turn = Float::from_double(
      @math.acos((cosine.to_double() / 65536.0).clamp(min=-1.0, max=1.0)),
    )
    if step == 1 || turn < smallest {
      smallest = turn
    }
    if turn > largest {
      largest = turn
    }
    previous = next
  }
  // every step within two per cent of every other
  assert_true(largest < smallest * 1.02F)
  // the ends are the ends: one quaternion or its opposite names each
  assert_true(
    (quat_turn(from, quat_slerp(from, to, 0)) - ONE).abs() < ONE / 256,
  )
  let far = quat_turn(to, quat_slerp(from, to, ONE))
  assert_true((far - ONE).abs() < ONE / 256 || (far + ONE).abs() < ONE / 256)
  // the whole arc is about what the two orientations are apart by: the
  // cosine of the turn from one end to the other is the same along both roads
  let apart = quat_turn(from, to)
  assert_true((apart + ONE).abs() > ONE / 8)
  // a step past the far end carries on, and the same call answers the same
  let once = quat_slerp(from, to, ONE / 3)
  let again = quat_slerp(from, to, ONE / 3)
  assert_true(
    once.w == again.w &&
    once.x == again.x &&
    once.y == again.y &&
    once.z == again.z,
  )
  let past = quat_slerp(from, to, 3 * ONE / 2)
  let reach = quat_reach(past).to_int()
  assert_true(reach - ONE < ONE / 128 && ONE - reach < ONE / 128)
  // nearly the same orientation: the straight line is taken, and it lands in the same place
  let beside = quat_slerp(from, quat_slerp(from, to, ONE / 64), ONE / 2)
  assert_true(quat_turn(from, beside) > ONE - ONE / 16)
}

///|
test "the quaternion is the rotation the engine's own matrix makes of the same three angles" {
  for pitch in [-70, -20, 0, 35, 88] {
    for yaw in [-170, -45, 0, 100, 180] {
      for roll in [-150, -30, 0, 60, 170] {
        let x = quat_degrees(pitch.to_double())
        let y = quat_degrees(yaw.to_double())
        let z = quat_degrees(roll.to_double())
        let q = quat_from_euler(x, y, z)
        let reference = rotation_matrix(
          x.to_double() / 65536.0,
          y.to_double() / 65536.0,
          z.to_double() / 65536.0,
        )
        // the rotation of a unit quaternion, as the three columns the engine
        // keeps: each within a part in five hundred of the matrix's
        let w = q.w.to_double() / 65536.0
        let qx = q.x.to_double() / 65536.0
        let qy = q.y.to_double() / 65536.0
        let qz = q.z.to_double() / 65536.0
        let made = [
          1.0 - 2.0 * (qy * qy + qz * qz),
          2.0 * (qx * qy + w * qz),
          2.0 * (qx * qz - w * qy),
          2.0 * (qx * qy - w * qz),
          1.0 - 2.0 * (qx * qx + qz * qz),
          2.0 * (qy * qz + w * qx),
          2.0 * (qx * qz + w * qy),
          2.0 * (qy * qz - w * qx),
          1.0 - 2.0 * (qx * qx + qy * qy),
        ]
        for index in 0..<9 {
          let error = (reference[index].to_double() - made[index]).abs()
          assert_true(error < 0.002)
        }
      }
    }
  }
}
