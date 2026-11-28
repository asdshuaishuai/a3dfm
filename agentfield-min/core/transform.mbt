///|
pub struct Mat4 {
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
pub fn Mat4::from_entity(entity : Entity) -> Mat4 {
  let rx = Float::from_int(entity.rotation.x).to_double() / 65_536.0
  let ry = Float::from_int(entity.rotation.y).to_double() / 65_536.0
  let rz = Float::from_int(entity.rotation.z).to_double() / 65_536.0
  let cx = Float::from_double(@math.cos(rx))
  let sx = Float::from_double(@math.sin(rx))
  let cy = Float::from_double(@math.cos(ry))
  let sy = Float::from_double(@math.sin(ry))
  let cz = Float::from_double(@math.cos(rz))
  let sz = Float::from_double(@math.sin(rz))
  let r00 = cy * cz
  let r01 = -cy * sz
  let r02 = sy
  let r10 = sx * sy * cz + cx * sz
  let r11 = -sx * sy * sz + cx * cz
  let r12 = -sx * cy
  let r20 = cx * sy * cz - sx * sz
  let r21 = cx * sy * sz + sx * cz
  let r22 = cx * cy
  let scale_x = fixed_float(entity.scale.x)
  let scale_y = fixed_float(entity.scale.y)
  let scale_z = fixed_float(entity.scale.z)
  Mat4::{
    values: (
      [
        r00 * scale_x,
        r10 * scale_x,
        r20 * scale_x,
        0.0F,
        r01 * scale_y,
        r11 * scale_y,
        r21 * scale_y,
        0.0F,
        r02 * scale_z,
        r12 * scale_z,
        r22 * scale_z,
        0.0F,
        fixed_float(entity.position.x),
        fixed_float(entity.position.y),
        fixed_float(entity.position.z),
        1.0F,
      ] : FixedArray[Float]),
  }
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
      inverse.values[1],
      inverse.values[2],
      inverse.values[4],
      inverse.values[5],
      inverse.values[6],
      inverse.values[8],
      inverse.values[9],
      inverse.values[10],
    ] : FixedArray[Float])
}

///|
fn evaluate_world(world : World, index : Int32, depth : Int32) -> Mat4 {
  let entity = world.entities[index]
  let local_matrix = Mat4::from_entity(entity)
  if entity.parent_id == 0 || depth >= MAX_ENTITIES {
    return local_matrix
  }
  let parent_index = world.find_index(entity.parent_id)
  if parent_index < 0 {
    return local_matrix
  }
  evaluate_world(world, parent_index, depth + 1).multiply(local_matrix)
}

///|
pub fn World::world_matrix(self : World, index : Int32) -> Mat4 {
  evaluate_world(self, index, 0)
}

///|
pub fn World::inverse_world_matrix(self : World, index : Int32) -> Mat4? {
  self.world_matrix(index).inverse()
}

///|
test "affine matrices preserve hierarchy shear and inverse transforms" {
  let world = World::new()
  let parent = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::{ x: 0, y: 0, z: PI / 2, },
    0xFFFFFF,
  )
  let child_index = world.find_index(child)
  let local_point = world
    .world_matrix(child_index)
    .transform_point([1.0F, 0.0F, 0.0F])
  assert_true(local_point[0] > 0.99F && local_point[0] < 1.01F)
  assert_true(local_point[1] > 0.99F && local_point[1] < 1.01F)
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  let matrix = world.world_matrix(child_index)
  let point = matrix.transform_point([1.0F, 0.0F, 0.0F])
  assert_true(point[0] > 2.99F && point[0] < 3.01F)
  assert_true(point[1] > 0.99F && point[1] < 1.01F)
  let inverse = match matrix.inverse() {
    Some(value) => value
    None => abort("singular hierarchy matrix")
  }
  let restored = inverse.transform_point(point)
  assert_true(restored[0] > 0.99F && restored[0] < 1.01F)
  assert_true(restored[1] > -0.01F && restored[1] < 0.01F)
  assert_eq(world.set_parent(parent, child), ERR_INVALID_VALUE)
  assert_eq(world.delete_entity(parent), ERR_BUSY)
  assert_eq(world.set_parent(child, 0), ERR_NONE)
  assert_eq(world.delete_entity(parent), ERR_NONE)
}
