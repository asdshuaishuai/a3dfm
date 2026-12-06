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
// a Q16.16 word as the Float the evaluated frame is computed in
pub fn fixed_float(value : Int32) -> Float {
  Float::from_int(value) / Float::from_int(ONE)
}

///|
// a Q16.16 angle as the radians the trigonometry of the host takes
fn angle(value : Int32) -> Double {
  Float::from_int(value).to_double() / 65_536.0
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
// the matrix of a translation, a rotation and a scale, all in Q16.16, written
// into sixteen floats the caller keeps: what from_trs_q gives, without two
// arrays a call. The frame path writes every entity's matrix once a frame, into
// its own
pub fn write_trs_q(
  values : FixedArray[Float],
  position : Vec3,
  scale : Vec3,
  rotation : Vec3,
) -> Unit {
  let cx = Float::from_double(turn_cos(angle(rotation.x)))
  let sx = Float::from_double(turn_sin(angle(rotation.x)))
  let cy = Float::from_double(turn_cos(angle(rotation.y)))
  let sy = Float::from_double(turn_sin(angle(rotation.y)))
  let cz = Float::from_double(turn_cos(angle(rotation.z)))
  let sz = Float::from_double(turn_sin(angle(rotation.z)))
  let r0 = cy * cz + sy * sx * sz
  let r1 = cx * sz
  let r2 = -sy * cz + cy * sx * sz
  let r3 = -(cy * sz - sy * sx * cz)
  let r4 = cx * cz
  let r5 = sy * sz + cy * sx * cz
  let r6 = sy * cx
  let r7 = -sx
  let r8 = cy * cx
  let scale_x = fixed_float(scale.x)
  let scale_y = fixed_float(scale.y)
  let scale_z = fixed_float(scale.z)
  values[0] = r0 * scale_x
  values[1] = r1 * scale_x
  values[2] = r2 * scale_x
  values[4] = r3 * scale_y
  values[5] = r4 * scale_y
  values[6] = r5 * scale_y
  values[8] = r6 * scale_z
  values[9] = r7 * scale_z
  values[10] = r8 * scale_z
  values[12] = fixed_float(position.x)
  values[13] = fixed_float(position.y)
  values[14] = fixed_float(position.z)
  values[15] = 1.0F
  values[3] = 0.0F
  values[7] = 0.0F
  values[11] = 0.0F
}

///|
pub fn Mat4::from_trs_q(position : Vec3, scale : Vec3, rotation : Vec3) -> Mat4 {
  let values = FixedArray::make(16, 0.0F)
  write_trs_q(values, position, scale, rotation)
  Mat4::{ values, }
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
// the normal matrix, the inverse transpose of the upper left three by three,
// written into nine floats the caller keeps. A singular matrix gives the
// identity, as inverse() has no answer for it
pub fn Mat4::normal_matrix_into(self : Mat4, out : FixedArray[Float]) -> Unit {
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
    for index in 0..<9 {
      out[index] = 0.0F
    }
    out[0] = 1.0F
    out[4] = 1.0F
    out[8] = 1.0F
  } else {
    let inverse = 1.0F / determinant
    out[0] = (e * i - f * h) * inverse
    out[1] = (c * h - b * i) * inverse
    out[2] = (b * f - c * e) * inverse
    out[3] = (f * g - d * i) * inverse
    out[4] = (a * i - c * g) * inverse
    out[5] = (c * d - a * f) * inverse
    out[6] = (d * h - e * g) * inverse
    out[7] = (b * g - a * h) * inverse
    out[8] = (a * e - b * d) * inverse
  }
}

///|
pub fn Mat4::normal_matrix(self : Mat4) -> FixedArray[Float] {
  let out = FixedArray::make(9, 0.0F)
  self.normal_matrix_into(out)
  out
}
