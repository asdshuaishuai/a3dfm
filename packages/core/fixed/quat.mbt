///|
// the inverse sine of a Q16.16 ratio in [-1, 1], in [-π/2, π/2]: the angle
// whose fixed-point sine is the ratio, found by halving the interval. It
// depends on sin_q alone and on no floating-point function of the host
pub fn asin_q(ratio : Int32) -> Int32 {
  let mut low = -PI / 2
  let mut high = PI / 2
  for _ in 0..<19 {
    let middle = (low + high) / 2
    if sin_q(middle) < ratio {
      low = middle
    } else {
      high = middle
    }
  }
  (low + high) / 2
}

///|
// a turn in [-π/2, π/2] from its sine and its cosine: taken from the smaller
// of the two, where the fixed-point sine still slopes and a step of it is a
// step of the angle. At its ends the sine is flat, and an angle there read
// from it alone would be off by three parts in a thousand
fn asin_turn(sine : Int32, cosine : Int32) -> Int32 {
  let cosine = clamp(cosine, 0, ONE)
  if sine < 0 {
    if -sine > cosine {
      asin_q(cosine) - PI / 2
    } else {
      asin_q(sine)
    }
  } else if sine > cosine {
    PI / 2 - asin_q(cosine)
  } else {
    asin_q(sine)
  }
}

///|
// a part over the reach of the point it belongs to, Q16.16
fn over_reach(part : Int32, reach : Int64) -> Int32 {
  if reach == 0 {
    0
  } else {
    clamp((((part.to_int64() << 16) + reach / 2) / reach).to_int(), -ONE, ONE)
  }
}

///|
// the angle of the point (along, side) away from the axis `along`, counted
// towards `side`, in (-π, π]. The sine of its turn from the axis is the side
// over the point's reach, and a point behind the origin is turned the long
// way round
pub fn atan2_q(side : Int32, along : Int32) -> Int32 {
  if side == 0 && along == 0 {
    return 0
  }
  let reach = isqrt(
    side.to_int64() * side.to_int64() + along.to_int64() * along.to_int64(),
  )
  let cosine = if along < 0 { -along } else { along }
  let turn = asin_turn(over_reach(side, reach), over_reach(cosine, reach))
  if along >= 0 {
    turn
  } else if side >= 0 {
    PI - turn
  } else {
    -PI - turn
  }
}

///|
// a rotation as a unit quaternion, Q16.16 a component: w the cosine of half
// the angle, x, y and z the axis times the sine of it
pub struct Quat {
  w : Int32
  x : Int32
  y : Int32
  z : Int32
}

///|
fn quat_narrow(sum : Int64) -> Int32 {
  ((sum + 32_768L) >> 16).to_int()
}

///|
// the rotation of `a` followed by the rotation `b` has the product a * b
fn quat_mul(a : Quat, b : Quat) -> Quat {
  let aw = a.w.to_int64()
  let ax = a.x.to_int64()
  let ay = a.y.to_int64()
  let az = a.z.to_int64()
  let bw = b.w.to_int64()
  let bx = b.x.to_int64()
  let by = b.y.to_int64()
  let bz = b.z.to_int64()
  Quat::{
    w: quat_narrow(aw * bw - ax * bx - ay * by - az * bz),
    x: quat_narrow(aw * bx + ax * bw + ay * bz - az * by),
    y: quat_narrow(aw * by - ax * bz + ay * bw + az * bx),
    z: quat_narrow(aw * bz + ax * by - ay * bx + az * bw),
  }
}

///|
// the reach of a quaternion: the square root of its four squares, Q16.16
fn quat_reach(q : Quat) -> Int64 {
  isqrt(
    q.w.to_int64() * q.w.to_int64() +
    q.x.to_int64() * q.x.to_int64() +
    q.y.to_int64() * q.y.to_int64() +
    q.z.to_int64() * q.z.to_int64(),
  )
}

///|
fn quat_scaled(q : Quat, reach : Int64) -> Quat {
  let scale = fn(component : Int32) -> Int32 {
    (((component.to_int64() << 16) + reach / 2) / reach).to_int()
  }
  Quat::{ w: scale(q.w), x: scale(q.x), y: scale(q.y), z: scale(q.z), }
}

///|
// the same rotation with a reach of one
fn quat_unit(q : Quat) -> Quat {
  let reach = quat_reach(q)
  if reach == 0 {
    q
  } else {
    quat_scaled(q, reach)
  }
}

///|
fn quat_dot(a : Quat, b : Quat) -> Int64 {
  a.w.to_int64() * b.w.to_int64() +
  a.x.to_int64() * b.x.to_int64() +
  a.y.to_int64() * b.y.to_int64() +
  a.z.to_int64() * b.z.to_int64()
}

///|
fn quat_opposite(q : Quat) -> Quat {
  Quat::{ w: -q.w, x: -q.x, y: -q.y, z: -q.z, }
}

///|
// the orientation of three Euler angles in the order the engine applies
// them: z first, then x, then y, so the rotation is Ry * Rx * Rz and the
// quaternion the product qy * qx * qz
pub fn quat_from_euler(x : Int32, y : Int32, z : Int32) -> Quat {
  let qx = Quat::{ w: cos_q(x >> 1), x: sin_q(x >> 1), y: 0, z: 0, }
  let qy = Quat::{ w: cos_q(y >> 1), x: 0, y: sin_q(y >> 1), z: 0, }
  let qz = Quat::{ w: cos_q(z >> 1), x: 0, y: 0, z: sin_q(z >> 1), }
  quat_unit(quat_mul(quat_mul(qy, qx), qz))
}

///|
// the smallest cosine of the turn about x for which the other two angles can
// still be told apart (one sixty-fourth): below it a half turn about x folds
// them into one, and y carries the two while z reads zero
const QUAT_GIMBAL : Int64 = 1_024L

///|
// the Euler angles of a rotation, each in (-π, π], for a quaternion of reach
// one: the turn about x from the row that holds only its sine, then the other
// two from the pairs that share its cosine
pub fn quat_to_euler(q : Quat) -> Vec3 {
  let xx = mul_round(q.x, q.x)
  let yy = mul_round(q.y, q.y)
  let zz = mul_round(q.z, q.z)
  let m00 = ONE - 2 * yy - 2 * zz
  let m02 = 2 * (mul_round(q.x, q.z) + mul_round(q.w, q.y))
  let m10 = 2 * (mul_round(q.x, q.y) + mul_round(q.w, q.z))
  let m11 = ONE - 2 * xx - 2 * zz
  let m12 = 2 * (mul_round(q.y, q.z) - mul_round(q.w, q.x))
  let m20 = 2 * (mul_round(q.x, q.z) - mul_round(q.w, q.y))
  let m22 = ONE - 2 * xx - 2 * yy
  // the sine of the turn about x is -m12 and its cosine is the reach of the
  // two words that hold it times the sine and the cosine of z
  let turn = clamp(-m12, -ONE, ONE)
  let cosine_x = isqrt(
    m10.to_int64() * m10.to_int64() + m11.to_int64() * m11.to_int64(),
  )
  let x = asin_turn(turn, cosine_x.to_int())
  if cosine_x >= QUAT_GIMBAL {
    Vec3::{ x, y: atan2_q(m02, m22), z: atan2_q(m10, m11), }
  } else {
    // cos(y - z) is m00 and sin(y - z) is -m20 for a half turn about x
    Vec3::{ x, y: atan2_q(-m20, m00), z: 0, }
  }
}

///|
// the turn between two orientations is small enough for the straight line
// through them to be the arc, to well under a step in any component
const QUAT_STRAIGHT : Int64 = 256L

///|
// `fraction` of the way from one orientation to the other along the shortest
// arc: the two quaternions name one turn between them, and a fraction of it
// is the same fraction of each end's distance from it. Quaternion and arc
// alike come from the fixed-point sine, so the result is the same on every
// host. A fraction outside [0, 1] carries on past the far end
pub fn quat_slerp(from : Quat, to : Quat, fraction : Int32) -> Quat {
  // a quaternion and its opposite are one orientation: the one on the short
  // side of the first is the one taken
  let mut other = to
  let mut product = quat_dot(from, to)
  if product < 0L {
    other = quat_opposite(other)
    product = -product
  }
  let cosine = clamp(quat_narrow(product), 0, ONE)
  // sin of the whole turn from cos of it, and sin of half the turn likewise
  let sine = isqrt((ONE - cosine).to_int64() * (cosine + ONE).to_int64())
  if sine < QUAT_STRAIGHT {
    let blend = fn(a : Int32, b : Int32) -> Int32 {
      a + mul_round(fraction, b - a)
    }
    return quat_unit(Quat::{
      w: blend(from.w, other.w),
      x: blend(from.x, other.x),
      y: blend(from.y, other.y),
      z: blend(from.z, other.z),
    })
  }
  let half = isqrt(((ONE - cosine).to_int64() << 16) / 2L)
  let turn = 2 * asin_q(clamp(half.to_int(), 0, ONE))
  let share = fn(part : Int32) -> Int32 {
    let sine_of = sin_q(part).to_int64()
    (((sine_of << 16) + sine / 2) / sine).to_int()
  }
  let weight_from = share(mul_round(ONE - fraction, turn))
  let weight_to = share(mul_round(fraction, turn))
  let reach = fn(a : Int32, b : Int32) -> Int64 {
    a.to_int64() * weight_from.to_int64() + b.to_int64() * weight_to.to_int64()
  }
  quat_unit(Quat::{
    w: quat_narrow(reach(from.w, other.w)),
    x: quat_narrow(reach(from.x, other.x)),
    y: quat_narrow(reach(from.y, other.y)),
    z: quat_narrow(reach(from.z, other.z)),
  })
}
