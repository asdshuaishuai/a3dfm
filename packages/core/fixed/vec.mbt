///|
pub(all) struct Vec3 {
  x : Int32
  y : Int32
  z : Int32
}

///|
pub fn Vec3::zero() -> Vec3 {
  Vec3::{ x: 0, y: 0, z: 0, }
}

///|
pub fn Vec3::add(self : Vec3, other : Vec3) -> Vec3 {
  Vec3::{ x: self.x + other.x, y: self.y + other.y, z: self.z + other.z, }
}

///|
pub fn Vec3::sub(self : Vec3, other : Vec3) -> Vec3 {
  Vec3::{ x: self.x - other.x, y: self.y - other.y, z: self.z - other.z, }
}

///|
pub fn Vec3::scale(self : Vec3, factor : Int32) -> Vec3 {
  Vec3::{
    x: mul(self.x, factor),
    y: mul(self.y, factor),
    z: mul(self.z, factor),
  }
}

///|
pub fn Vec3::dot(self : Vec3, other : Vec3) -> Int32 {
  mul(self.x, other.x) + mul(self.y, other.y) + mul(self.z, other.z)
}

///|
pub fn Vec3::cross(self : Vec3, other : Vec3) -> Vec3 {
  Vec3::{
    x: mul(self.y, other.z) - mul(self.z, other.y),
    y: mul(self.z, other.x) - mul(self.x, other.z),
    z: mul(self.x, other.y) - mul(self.y, other.x),
  }
}

///|
pub fn Vec3::rotate(self : Vec3, rotation : Vec3) -> Vec3 {
  let cx = cos_q(rotation.x)
  let sx = sin_q(rotation.x)
  let cy = cos_q(rotation.y)
  let sy = sin_q(rotation.y)
  let cz = cos_q(rotation.z)
  let sz = sin_q(rotation.z)
  let r00 = mul(cy, cz) + mul(mul(sy, sx), sz)
  let r01 = -(mul(cy, sz) - mul(mul(sy, sx), cz))
  let r02 = mul(sy, cx)
  let r10 = mul(cx, sz)
  let r11 = mul(cx, cz)
  let r12 = -sx
  let r20 = -mul(sy, cz) + mul(mul(cy, sx), sz)
  let r21 = mul(sy, sz) + mul(mul(cy, sx), cz)
  let r22 = mul(cy, cx)
  Vec3::{
    x: mul(self.x, r00) + mul(self.y, r01) + mul(self.z, r02),
    y: mul(self.x, r10) + mul(self.y, r11) + mul(self.z, r12),
    z: mul(self.x, r20) + mul(self.y, r21) + mul(self.z, r22),
  }
}

///|
pub fn Vec3::inverse_rotate(self : Vec3, rotation : Vec3) -> Vec3 {
  let x_axis = Vec3::{ x: ONE, y: 0, z: 0, }.rotate(rotation)
  let y_axis = Vec3::{ x: 0, y: ONE, z: 0, }.rotate(rotation)
  let z_axis = Vec3::{ x: 0, y: 0, z: ONE, }.rotate(rotation)
  Vec3::{ x: self.dot(x_axis), y: self.dot(y_axis), z: self.dot(z_axis), }
}

///|
pub fn Vec3::length_squared(self : Vec3) -> Int32 {
  mul(self.x, self.x) + mul(self.y, self.y) + mul(self.z, self.z)
}

///|
pub fn Vec3::normalize(self : Vec3) -> Vec3 {
  let length = isqrt(self.length_squared().to_int64() * ONE.to_int64()).to_int()
  if length == 0 {
    Vec3::zero()
  } else {
    Vec3::{
      x: div(self.x, length),
      y: div(self.y, length),
      z: div(self.z, length),
    }
  }
}

///|
pub fn Vec3::valid(self : Vec3) -> Bool {
  self.x >= -MAX_COORD &&
  self.x <= MAX_COORD &&
  self.y >= -MAX_COORD &&
  self.y <= MAX_COORD &&
  self.z >= -MAX_COORD &&
  self.z <= MAX_COORD
}

///|
// a position in the world frame: Q16.16 in an Int64 per axis, so that the world
// spans what the 32-bit frame cannot hold while the scale stays the one every
// command and every hash already uses
pub(all) struct Vec3L {
  x : Int64
  y : Int64
  z : Int64
}

///|
pub fn Vec3L::zero() -> Vec3L {
  Vec3L::{ x: 0L, y: 0L, z: 0L, }
}

///|
pub fn Vec3L::from_vec(value : Vec3) -> Vec3L {
  Vec3L::{
    x: value.x.to_int64(),
    y: value.y.to_int64(),
    z: value.z.to_int64(),
  }
}

///|
// exact while every axis is inside the 32-bit frame
pub fn Vec3L::to_vec(self : Vec3L) -> Vec3 {
  Vec3::{ x: self.x.to_int(), y: self.y.to_int(), z: self.z.to_int(), }
}

///|
pub const MAX_WORLD : Int64 = 0x0000_4000_0000_0000L

///|
// inside the world: as far as a track's blend of two positions can go without
// the product of their difference and a Q16.16 fraction leaving an Int64
pub fn Vec3L::valid(self : Vec3L) -> Bool {
  let low = -MAX_WORLD
  let high = MAX_WORLD
  self.x >= low &&
  self.x <= high &&
  self.y >= low &&
  self.y <= high &&
  self.z >= low &&
  self.z <= high
}

///|
// every axis inside an Int32
pub fn Vec3L::narrow(self : Vec3L) -> Bool {
  let low = -2_147_483_648L
  let high = 2_147_483_647L
  self.x > low &&
  self.x <= high &&
  self.y > low &&
  self.y <= high &&
  self.z > low &&
  self.z <= high
}

///|
pub fn Vec3L::add(self : Vec3L, other : Vec3L) -> Vec3L {
  Vec3L::{ x: self.x + other.x, y: self.y + other.y, z: self.z + other.z, }
}

///|
pub fn Vec3L::sub(self : Vec3L, other : Vec3L) -> Vec3L {
  Vec3L::{ x: self.x - other.x, y: self.y - other.y, z: self.z - other.z, }
}

///|
pub fn Vec3L::plus(self : Vec3L, offset : Vec3) -> Vec3L {
  Vec3L::{
    x: self.x + offset.x.to_int64(),
    y: self.y + offset.y.to_int64(),
    z: self.z + offset.z.to_int64(),
  }
}

///|
// the distance to an origin, held at the ends of the 32-bit frame when it is
// farther than that
pub fn Vec3L::offset(self : Vec3L, origin : Vec3L) -> Vec3 {
  Vec3::{
    x: span(self.x - origin.x),
    y: span(self.y - origin.y),
    z: span(self.z - origin.z),
  }
}

///|
fn span(value : Int64) -> Int32 {
  if value < -2_147_483_648L {
    -2_147_483_648
  } else if value > 2_147_483_647L {
    2_147_483_647
  } else {
    value.to_int()
  }
}

///|
test "vector math" {
  let x = Vec3::{ x: ONE, y: 0, z: 0, }
  let y = Vec3::{ x: 0, y: ONE, z: 0, }
  assert_eq(x.dot(y), 0)
  assert_eq(x.cross(y).z, ONE)
  assert_eq(Vec3::{ x: 3 * ONE, y: 4 * ONE, z: 0, }.normalize().x, 3 * ONE / 5)
  let rotated = Vec3::{ x: ONE, y: 0, z: 0, }.rotate(Vec3::{
    x: 0,
    y: PI / 2,
    z: 0,
  })
  assert_true(rotated.x < 100 && rotated.x > -100 && rotated.z < -ONE + 100)
  let restored = rotated.inverse_rotate(Vec3::{ x: 0, y: PI / 2, z: 0, })
  assert_true(restored.x > ONE - 100 && restored.y < 100 && restored.z < 100)
}

///|
pub fn abs_int(value : Int32) -> Int32 {
  if value < 0 {
    -value
  } else {
    value
  }
}

///|
test "combined rotations keep basis vectors orthonormal" {
  let angles = [0, 0x6000, -0x9000, 0x12400]
  let basis = [
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: 0, y: ONE, z: 0, },
    Vec3::{ x: 0, y: 0, z: ONE, },
  ]
  for rx in angles {
    for ry in angles {
      for rz in angles {
        let rotation = Vec3::{ x: rx, y: ry, z: rz, }
        for axis in basis {
          let turned = axis.rotate(rotation)
          assert_true(abs_int(turned.length_squared() - ONE) < 16)
          let back = turned.inverse_rotate(rotation)
          assert_true(abs_int(back.x - axis.x) < 16)
          assert_true(abs_int(back.y - axis.y) < 16)
          assert_true(abs_int(back.z - axis.z) < 16)
        }
        let first = basis[0].rotate(rotation)
        let second = basis[1].rotate(rotation)
        let third = basis[2].rotate(rotation)
        assert_true(abs_int(first.dot(second)) < 16)
        assert_true(abs_int(first.dot(third)) < 16)
        assert_true(abs_int(second.dot(third)) < 16)
      }
    }
  }
}

///|
test "a world position is the 32-bit one widened, and hashes as the same three words" {
  let base = [
    0,
    ONE,
    -3 * ONE / 2,
    MAX_COORD,
    -MAX_COORD,
    0x1234_5678,
    -0x1234_5678,
  ]
  for x in base {
    for y in base {
      let small = Vec3::{ x, y, z: -x - y, }
      let wide = Vec3L::from_vec(small)
      let back = wide.to_vec()
      assert_true(back.x == small.x && back.y == small.y && back.z == small.z)
      assert_eq(hash_vec_l(0UL, wide), hash_vec(0UL, small))
      assert_true(wide.valid())
    }
  }
}

///|
fn same(a : Vec3, b : Vec3) -> Bool {
  a.x == b.x && a.y == b.y && a.z == b.z
}

///|
test "a world position beyond the 32-bit frame stays exact, clamps only in the 32-bit frame and hashes apart from its neighbours" {
  let far = Vec3L::{
    x: 1_000_000L * 65_536L,
    y: -2_000_000L * 65_536L,
    z: 3_000_000L * 65_536L,
  }
  assert_false(far.narrow())
  assert_true(far.valid())
  let moved = far.plus(Vec3::{ x: ONE, y: 0, z: 0, })
  assert_true(same(moved.offset(far), Vec3::{ x: ONE, y: 0, z: 0, }))
  let origin = far.sub(Vec3L::from_vec(Vec3::{ x: 3 * ONE, y: -ONE, z: 0, }))
  assert_true(same(far.offset(origin), Vec3::{ x: 3 * ONE, y: -ONE, z: 0, }))
  let near = Vec3L::from_vec(Vec3::{ x: 3 * ONE, y: -ONE, z: 0, })
  assert_true(
    same(near.add(near).offset(Vec3L::zero()), Vec3::{
      x: 6 * ONE,
      y: -2 * ONE,
      z: 0,
    }),
  )
  assert_true(
    same(far.offset(Vec3L::zero()), Vec3::{
      x: 2_147_483_647,
      y: -2_147_483_648,
      z: 2_147_483_647,
    }),
  )
  assert_not_eq(hash_vec_l(0UL, far), hash_vec_l(0UL, moved))
  assert_not_eq(
    hash_vec_l(0UL, far),
    hash_vec_l(0UL, Vec3L::{ x: far.x + 4_294_967_296L, y: far.y, z: far.z, }),
  )
  assert_eq(hash_vec_l(0UL, far.plus(Vec3::zero())), hash_vec_l(0UL, far))
  assert_true(
    same(
      Vec3L::{ x: -2_147_483_648L, y: 2_147_483_647L, z: 0L, }.offset(
        Vec3L::zero(),
      ),
      Vec3::{ x: -2_147_483_648, y: 2_147_483_647, z: 0, },
    ),
  )
}

///|
test "the least Int32 is a wide axis: it never passes for the marker" {
  let edge = Vec3L::{ x: -2_147_483_648L, y: 0L, z: 0L, }
  assert_false(edge.narrow())
  assert_not_eq(hash_vec_l(0UL, edge), hash_vec_l(0UL, Vec3L::zero()))
  assert_not_eq(
    hash_vec_l(0UL, edge),
    hash_vec_l(0UL, Vec3L::{
      x: -2_147_483_648L * 4_294_967_296L,
      y: 0L,
      z: 0L,
    }),
  )
}
