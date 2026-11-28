///|
pub struct Vec3 {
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
  let r00 = mul(cy, cz)
  let r01 = -mul(cy, sz)
  let r02 = sy
  let r10 = mul(mul(sx, sy), cz) + mul(cx, sz)
  let r11 = -mul(mul(sx, sy), sz) + mul(cx, cz)
  let r12 = -mul(sx, cy)
  let r20 = mul(mul(cx, sy), cz) - mul(sx, sz)
  let r21 = mul(mul(cx, sy), sz) + mul(sx, cz)
  let r22 = mul(cx, cy)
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
  assert_true(rotated.x < 100 && rotated.z > ONE - 100)
  let restored = rotated.inverse_rotate(Vec3::{ x: 0, y: PI / 2, z: 0, })
  assert_true(restored.x > ONE - 100 && restored.y < 100 && restored.z < 100)
}
