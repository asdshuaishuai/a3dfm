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
fn turn_cos(angle : Double) -> Double {
  if angle == 0.0 {
    1.0
  } else {
    @math.cos(angle)
  }
}

///|
fn turn_sin(angle : Double) -> Double {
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
pub fn Mat4::from_entity(entity : Entity) -> Mat4 {
  let rotation = rotation_matrix(
    Float::from_int(entity.rotation.x).to_double() / 65_536.0,
    Float::from_int(entity.rotation.y).to_double() / 65_536.0,
    Float::from_int(entity.rotation.z).to_double() / 65_536.0,
  )
  trs_matrix(
    rotation,
    fixed_float(entity.scale.x),
    fixed_float(entity.scale.y),
    fixed_float(entity.scale.z),
    fixed_float(entity.position.x),
    fixed_float(entity.position.y),
    fixed_float(entity.position.z),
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
fn evaluate_into(
  world : World,
  index : Int32,
  depth : Int32,
  matrices : FixedArray[Mat4],
  done : FixedArray[Bool],
) -> Mat4 {
  if done[index] {
    return matrices[index]
  }
  let entity = world.entities[index]
  let local_matrix = Mat4::from_entity(entity)
  let matrix = if entity.parent_id == 0 || depth >= MAX_ENTITIES {
    local_matrix
  } else {
    let parent_index = world.find_index(entity.parent_id)
    if parent_index < 0 {
      local_matrix
    } else {
      evaluate_into(world, parent_index, depth + 1, matrices, done).multiply(
        local_matrix,
      )
    }
  }
  matrices[index] = matrix
  done[index] = true
  matrix
}

///|
pub fn World::world_matrices(self : World) -> FixedArray[Mat4] {
  let identity = Mat4::identity()
  let matrices = FixedArray::make(MAX_ENTITIES, identity)
  let done = FixedArray::make(MAX_ENTITIES, false)
  for index in 0..<MAX_ENTITIES {
    if self.entities[index].alive && !done[index] {
      ignore(evaluate_into(self, index, 0, matrices, done))
    }
  }
  matrices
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

///|
test "entity rotation matrices are orthonormal for every angle combination" {
  let angles = [0, 0x6000, -0x9000, 0x12400]
  let base = Entity::empty()
  let mut worst = 0.0F
  for rx in angles {
    for ry in angles {
      for rz in angles {
        let entity = Entity::{
          ..base,
          alive: true,
          rotation: Vec3::{ x: rx, y: ry, z: rz, },
          scale: Vec3::{ x: ONE, y: ONE, z: ONE, },
        }
        let values = Mat4::from_entity(entity).values
        let column = fn(index : Int32) -> (Float, Float, Float) {
          (values[index * 4], values[index * 4 + 1], values[index * 4 + 2])
        }
        let (a0, a1, a2) = column(0)
        let (b0, b1, b2) = column(1)
        let (c0, c1, c2) = column(2)
        let determinant = a0 * (b1 * c2 - b2 * c1) -
          b0 * (a1 * c2 - a2 * c1) +
          c0 * (a1 * b2 - a2 * b1)
        for
          error in [
            a0 * b0 + a1 * b1 + a2 * b2,
            a0 * c0 + a1 * c1 + a2 * c2,
            b0 * c0 + b1 * c1 + b2 * c2,
            determinant - 1.0F,
          ] {
          let magnitude = if error < 0.0F { -error } else { error }
          if magnitude > worst {
            worst = magnitude
          }
        }
      }
    }
  }
  assert_true(worst < 0.00001F)
  let unit = Entity::{
    ..base,
    alive: true,
    scale: Vec3::{ x: ONE, y: ONE, z: ONE, },
  }
  let plain = Mat4::from_entity(unit).values
  assert_eq(plain[0].reinterpret_as_uint(), 1.0F.reinterpret_as_uint())
  assert_eq(plain[5].reinterpret_as_uint(), 1.0F.reinterpret_as_uint())
  assert_eq(plain[10].reinterpret_as_uint(), 1.0F.reinterpret_as_uint())
  assert_eq(plain[15].reinterpret_as_uint(), 1.0F.reinterpret_as_uint())
  // The two off-diagonal zeros keep the sign they always had: installation
  // hashes cover the raw float bits.
  assert_eq(plain[4].reinterpret_as_uint(), 2_147_483_648U)
  assert_eq(plain[9].reinterpret_as_uint(), 2_147_483_648U)
  for index in [1, 2, 3, 6, 7, 8, 11, 12, 13, 14] {
    assert_eq(plain[index].reinterpret_as_uint(), 0U)
  }
}

///|
test "zero angle shortcuts and batched matrices are bit identical" {
  assert_eq(
    Float::from_double(turn_cos(0.0)).reinterpret_as_int(),
    Float::from_double(@math.cos(0.0)).reinterpret_as_int(),
  )
  assert_eq(
    Float::from_double(turn_sin(0.0)).reinterpret_as_int(),
    Float::from_double(@math.sin(0.0)).reinterpret_as_int(),
  )
  assert_eq(
    Float::from_double(turn_cos(0.4)).reinterpret_as_int(),
    Float::from_double(@math.cos(0.4)).reinterpret_as_int(),
  )
  let world = World::new()
  world.reset(5U)
  let ids : Array[Int32] = []
  let half = fixed(0.5F)
  for index in 0..<24 {
    let quarter = fixed(0.25F)
    ids.push(
      world.spawn(
        SHAPE_CUBE,
        Vec3::{ x: fixed(Float::from_int(index)) / 10, y: fixed(0.5F), z: 0, },
        Vec3::{ x: quarter * (index % 4 + 1), y: ONE, z: half, },
        if index % 2 == 0 {
          Vec3::zero()
        } else {
          Vec3::{ x: fixed(0.3F), y: quarter * index, z: 0, }
        },
        0xFFFFFF,
      ),
    )
  }
  for index in 1..<ids.length() {
    assert_eq(world.set_parent(ids[index], ids[(index - 1) / 2]), ERR_NONE)
  }
  let matrices = world.world_matrices()
  for index in 0..<ids.length() {
    let slot = world.find_index(ids[index])
    let single = world.world_matrix(slot)
    let batched = matrices[slot]
    for column in 0..<16 {
      assert_eq(
        batched.values[column].reinterpret_as_int(),
        single.values[column].reinterpret_as_int(),
      )
    }
  }
}

///|
test "normal matrices rotate normals the same way as the model rotates points" {
  let world = World::new()
  let cube = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: fixed(0.4F), y: fixed(0.2F), z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::{ x: fixed(0.3F), y: fixed(0.7F), z: fixed(0.2F), },
    0xFFFFFF,
  )
  let matrix = world.world_matrix(world.find_index(cube))
  let normal = matrix.normal_matrix()
  let origin = matrix.transform_point([0.0F, 0.0F, 0.0F])
  let up = matrix.transform_point([0.0F, 1.0F, 0.0F])
  let moved = [up[0] - origin[0], up[1] - origin[1], up[2] - origin[2]]
  assert_true((normal[3] - moved[0]).abs() < 0.00001F)
  assert_true((normal[4] - moved[1]).abs() < 0.00001F)
  assert_true((normal[5] - moved[2]).abs() < 0.00001F)
}
