///|
pub(all) struct Mat4 {
  values : FixedArray[Float]
}

///|
pub fn Mat4::identity() -> Mat4 {
  Mat4::{
    values: (
      [
        1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F,
        0.0F, 0.0F, 1.0F,
      ] : FixedArray[Float]),
  }
}

///|
fn fixed_float(value : Int32) -> Float {
  Float::from_int(value) / Float::from_int(ONE)
}

///|
pub fn turn_cos(angle : Double) -> Double {
  if angle == 0.0 {
    1.0
  } else {
    @math.cos(angle)
  }
}

///|
pub fn turn_sin(angle : Double) -> Double {
  if angle == 0.0 {
    0.0
  } else {
    @math.sin(angle)
  }
}

///|
fn rotation_matrix(rx : Double, ry : Double, rz : Double) -> FixedArray[Float] {
  let cx = Float::from_double(turn_cos(rx))
  let sx = Float::from_double(turn_sin(rx))
  let cy = Float::from_double(turn_cos(ry))
  let sy = Float::from_double(turn_sin(ry))
  let cz = Float::from_double(turn_cos(rz))
  let sz = Float::from_double(turn_sin(rz))
  (
    [
      cy * cz + sy * sx * sz,
      cx * sz,
      -sy * cz + cy * sx * sz,
      -(cy * sz - sy * sx * cz),
      cx * cz,
      sy * sz + cy * sx * cz,
      sy * cx,
      -sx,
      cy * cx,
    ] : FixedArray[Float])
}

///|
fn trs_matrix(
  rotation : FixedArray[Float],
  scale_x : Float,
  scale_y : Float,
  scale_z : Float,
  px : Float,
  py : Float,
  pz : Float,
) -> Mat4 {
  let values = FixedArray::make(16, 0.0F)
  for row in 0..<3 {
    values[row] = rotation[row] * scale_x
    values[4 + row] = rotation[3 + row] * scale_y
    values[8 + row] = rotation[6 + row] * scale_z
  }
  values[12] = px
  values[13] = py
  values[14] = pz
  values[15] = 1.0F
  Mat4::{ values, }
}

///|
pub fn Mat4::from_trs_q(position : Vec3, scale : Vec3, rotation : Vec3) -> Mat4 {
  let rot = rotation_matrix(
    Float::from_int(rotation.x).to_double() / 65_536.0,
    Float::from_int(rotation.y).to_double() / 65_536.0,
    Float::from_int(rotation.z).to_double() / 65_536.0,
  )
  trs_matrix(
    rot,
    fixed_float(scale.x),
    fixed_float(scale.y),
    fixed_float(scale.z),
    fixed_float(position.x),
    fixed_float(position.y),
    fixed_float(position.z),
  )
}

///|
pub fn Mat4::compose(
  position : (Float, Float, Float),
  scale : (Float, Float, Float),
  rotation : (Float, Float, Float),
) -> Mat4 {
  trs_matrix(
    rotation_matrix(
      rotation.0.to_double(),
      rotation.1.to_double(),
      rotation.2.to_double(),
    ),
    scale.0,
    scale.1,
    scale.2,
    position.0,
    position.1,
    position.2,
  )
}

///|
pub fn Mat4::multiply(self : Mat4, other : Mat4) -> Mat4 {
  let output = FixedArray::make(16, 0.0F)
  for column in 0..<4 {
    for row in 0..<4 {
      let mut value = 0.0F
      for index in 0..<4 {
        value += self.values[index * 4 + row] * other.values[column * 4 + index]
      }
      output[column * 4 + row] = value
    }
  }
  Mat4::{ values: output, }
}

///|
pub fn Mat4::transform_point(self : Mat4, point : Array[Float]) -> Array[Float] {
  let x = point[0]
  let y = point[1]
  let z = point[2]
  [
    self.values[0] * x +
    self.values[4] * y +
    self.values[8] * z +
    self.values[12],
    self.values[1] * x +
    self.values[5] * y +
    self.values[9] * z +
    self.values[13],
    self.values[2] * x +
    self.values[6] * y +
    self.values[10] * z +
    self.values[14],
  ]
}

///|
pub fn Mat4::transform_direction(
  self : Mat4,
  direction : Array[Float],
) -> Array[Float] {
  let x = direction[0]
  let y = direction[1]
  let z = direction[2]
  [
    self.values[0] * x + self.values[4] * y + self.values[8] * z,
    self.values[1] * x + self.values[5] * y + self.values[9] * z,
    self.values[2] * x + self.values[6] * y + self.values[10] * z,
  ]
}

///|
pub fn Mat4::inverse(self : Mat4) -> Mat4? {
  let a = self.values[0]
  let b = self.values[4]
  let c = self.values[8]
  let d = self.values[1]
  let e = self.values[5]
  let f = self.values[9]
  let g = self.values[2]
  let h = self.values[6]
  let i = self.values[10]
  let determinant = a * (e * i - f * h) -
    b * (d * i - f * g) +
    c * (d * h - e * g)
  if determinant > -0.0000001 && determinant < 0.0000001 {
    return None
  }
  let inverse = 1.0F / determinant
  let r00 = (e * i - f * h) * inverse
  let r01 = (c * h - b * i) * inverse
  let r02 = (b * f - c * e) * inverse
  let r10 = (f * g - d * i) * inverse
  let r11 = (a * i - c * g) * inverse
  let r12 = (c * d - a * f) * inverse
  let r20 = (d * h - e * g) * inverse
  let r21 = (b * g - a * h) * inverse
  let r22 = (a * e - b * d) * inverse
  let x = self.values[12]
  let y = self.values[13]
  let z = self.values[14]
  Some(Mat4::{
    values: (
      [
        r00,
        r10,
        r20,
        0.0F,
        r01,
        r11,
        r21,
        0.0F,
        r02,
        r12,
        r22,
        0.0F,
        -(r00 * x + r01 * y + r02 * z),
        -(r10 * x + r11 * y + r12 * z),
        -(r20 * x + r21 * y + r22 * z),
        1.0F,
      ] : FixedArray[Float]),
  })
}

///|
pub fn Mat4::normal_matrix(self : Mat4) -> FixedArray[Float] {
  let inverse = match self.inverse() {
    Some(matrix) => matrix
    None => Mat4::identity()
  }
  (
    [
      inverse.values[0],
      inverse.values[4],
      inverse.values[8],
      inverse.values[1],
      inverse.values[5],
      inverse.values[9],
      inverse.values[2],
      inverse.values[6],
      inverse.values[10],
    ] : FixedArray[Float])
}
