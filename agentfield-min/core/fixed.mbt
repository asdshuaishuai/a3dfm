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
pub fn sin_q(angle : Int32) -> Int32 {
  let mut a = angle % TAU
  if a > PI {
    a -= TAU
  } else if a < -PI {
    a += TAU
  }
  let a2 = mul(a, a)
  let a3 = mul(a2, a)
  let a5 = mul(a3, a2)
  let a7 = mul(a5, a2)
  a - div(a3, 6 * ONE) + div(a5, 120 * ONE) - div(a7, 5_040 * ONE)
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
