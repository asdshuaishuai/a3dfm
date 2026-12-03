///|
pub const ONE : Int32 = 65_536

///|
pub const PI : Int32 = 205_887

///|
pub const TAU : Int32 = 411_775

///|
pub const MAX_COORD : Int32 = 1_048_576

///|
pub fn mul(a : Int32, b : Int32) -> Int32 {
  ((a.to_int64() * b.to_int64()) >> 16).to_int()
}

///|
pub fn div(a : Int32, b : Int32) -> Int32 {
  if b == 0 {
    0
  } else {
    let value = (a.to_int64() << 16) / b.to_int64()
    if value > 2_147_483_647L {
      2_147_483_647
    } else if value < -2_147_483_648L {
      -2_147_483_648
    } else {
      value.to_int()
    }
  }
}

///|
pub fn clamp(value : Int32, low : Int32, high : Int32) -> Int32 {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
pub fn isqrt(value : Int64) -> Int64 {
  if value <= 0 {
    0
  } else {
    let mut x = value
    let mut y = (x + 1) / 2
    while y < x {
      x = y
      y = (x + value / x) / 2
    }
    x
  }
}

///|
pub fn mul_round(a : Int32, b : Int32) -> Int32 {
  ((a.to_int64() * b.to_int64() + 32_768L) >> 16).to_int()
}

///|
fn sin_core(a : Int32) -> Int32 {
  let a2 = mul_round(a, a)
  let a4 = mul_round(a2, a2)
  let a6 = mul_round(a4, a2)
  let series = ONE -
    mul_round(a2, ONE / 6) +
    mul_round(a4, ONE / 120) -
    mul_round(a6, ONE / 5_040)
  mul_round(a, series)
}

///|
fn cos_core(a : Int32) -> Int32 {
  let a2 = mul_round(a, a)
  let a4 = mul_round(a2, a2)
  let a6 = mul_round(a4, a2)
  ONE -
  mul_round(a2, ONE / 2) +
  mul_round(a4, ONE / 24) -
  mul_round(a6, ONE / 720)
}

///|
pub fn sin_q(angle : Int32) -> Int32 {
  let mut a = angle % TAU
  if a > PI {
    a -= TAU
  } else if a < -PI {
    a += TAU
  }
  let half = PI / 2
  let quarter = PI / 4
  if a > quarter {
    if a > 3 * quarter {
      sin_core(PI - a)
    } else {
      cos_core(half - a)
    }
  } else if a < -quarter {
    if a < -3 * quarter {
      sin_core(-PI - a)
    } else {
      -cos_core(a + half)
    }
  } else {
    sin_core(a)
  }
}

///|
pub fn cos_q(angle : Int32) -> Int32 {
  sin_q(angle + PI / 2)
}

///|
test "fixed point arithmetic" {
  assert_eq(mul(ONE, ONE), ONE)
  assert_eq(mul(ONE / 2, 4 * ONE), 2 * ONE)
  assert_eq(div(3 * ONE, 2 * ONE), 3 * ONE / 2)
  assert_eq(div(768 * ONE, 480 * ONE), 104_857)
  assert_eq(isqrt(4), 2)
}

///|
fn near_q(actual : Int32, expected : Int32, tolerance : Int32) -> Bool {
  let error = if actual > expected {
    actual - expected
  } else {
    expected - actual
  }
  error <= tolerance
}

///|
test "fixed point trigonometry stays within two steps of the exact values" {
  assert_true(near_q(sin_q(0), 0, 1))
  assert_true(near_q(cos_q(0), ONE, 1))
  assert_true(near_q(sin_q(PI / 6), ONE / 2, 2))
  assert_true(near_q(cos_q(PI / 3), ONE / 2, 2))
  assert_true(near_q(sin_q(PI / 4), 46_341, 2))
  assert_true(near_q(sin_q(PI / 2), ONE, 2))
  assert_true(near_q(cos_q(PI / 2), 0, 2))
  assert_true(near_q(cos_q(PI), -ONE, 2))
  assert_true(near_q(sin_q(PI), 0, 2))
  assert_true(near_q(sin_q(-PI / 2), -ONE, 2))
  assert_true(near_q(sin_q(3 * PI / 4), 46_341, 2))
  assert_true(near_q(sin_q(-3 * PI / 4), -46_341, 2))
  assert_true(near_q(cos_q(5 * PI / 4), -46_341, 2))
  assert_true(near_q(sin_q(TAU + PI / 2), ONE, 2))
  assert_true(near_q(sin_q(2 * TAU - PI / 6), -ONE / 2, 2))
  assert_true(near_q(cos_q(7 * PI / 4), 46_341, 2))
}
