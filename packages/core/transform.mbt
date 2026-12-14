///|
// the matrix of one entity about its own place, in the render frame of an
// origin: what places a root is its world position less that origin, narrowed
// only after the difference. A child's place is against its parent, which
// already stands in the frame of the origin, so none comes off it: the parent
// of a chain is the one entity the origin is taken from
fn matrix_from(entity : Entity, origin : Vec3L) -> Mat4 {
  Mat4::from_trs_q(
    entity.position.offset(origin),
    entity.scale,
    entity.rotation,
  )
}

///|
// the slot of the entity a chain goes up to next, or none when the entity is
// where the chain starts: no parent, a parent that is gone, or a chain too
// deep for the capacity
fn chain_parent(world : World, entity : Entity, depth : Int32) -> Int32 {
  if entity.parent_id == 0 || depth >= world.capacity {
    return -1
  }
  world.find_index(entity.parent_id)
}

///|
pub fn placed_matrix(position : Vec3, scale : Vec3, rotation : Vec3) -> Mat4 {
  Mat4::from_trs_q(position, scale, rotation)
}

///|
fn evaluate_world(
  world : World,
  index : Int32,
  depth : Int32,
  origin : Vec3L,
) -> Mat4 {
  let entity = world.entities[index]
  let parent_index = chain_parent(world, entity, depth)
  if parent_index < 0 {
    return matrix_from(entity, origin)
  }
  let local_matrix = matrix_from(entity, Vec3L::zero())
  evaluate_world(world, parent_index, depth + 1, origin).multiply(local_matrix)
}

///|
pub fn World::world_matrix(self : World, index : Int32) -> Mat4 {
  evaluate_world(self, index, 0, self.render_origin())
}

///|
fn evaluate_into(
  world : World,
  index : Int32,
  depth : Int32,
  matrices : FixedArray[Mat4],
  done : FixedArray[Bool],
  origin : Vec3L,
) -> Mat4 {
  if done[index] {
    return matrices[index]
  }
  let entity = world.entities[index]
  let parent_index = chain_parent(world, entity, depth)
  let matrix = if parent_index < 0 {
    matrix_from(entity, origin)
  } else {
    evaluate_into(world, parent_index, depth + 1, matrices, done, origin).multiply(
      matrix_from(entity, Vec3L::zero()),
    )
  }
  matrices[index] = matrix
  done[index] = true
  matrix
}

///|
// every entity's matrix in the render frame of an origin
pub fn World::world_matrices_from(
  self : World,
  origin : Vec3L,
) -> FixedArray[Mat4] {
  let identity = Mat4::identity()
  let matrices = FixedArray::make(self.used, identity)
  let done = FixedArray::make(self.used, false)
  for index in 0..<self.used {
    if self.entities[index].alive && !done[index] {
      ignore(evaluate_into(self, index, 0, matrices, done, origin))
    }
  }
  matrices
}

///|
pub fn World::world_matrices(self : World) -> FixedArray[Mat4] {
  self.world_matrices_from(self.render_origin())
}

///|
fn write_evaluate(
  world : World,
  index : Int32,
  depth : Int32,
  matrices : FixedArray[Mat4],
  done : FixedArray[Bool],
  origin : Vec3L,
) -> Mat4 {
  if done[index] {
    return matrices[index]
  }
  let entity = world.entities[index]
  let parent_index = chain_parent(world, entity, depth)
  write_trs_q(
    matrices[index].values,
    if parent_index < 0 {
      entity.position.offset(origin)
    } else {
      entity.position.offset(Vec3L::zero())
    },
    entity.scale,
    entity.rotation,
  )
  let placed = matrices[index]
  if parent_index >= 0 {
    let product = write_evaluate(
      world,
      parent_index,
      depth + 1,
      matrices,
      done,
      origin,
    ).multiply(placed)
    for offset in 0..<16 {
      placed.values[offset] = product.values[offset]
    }
  }
  done[index] = true
  placed
}

///|
// every entity's matrix in the render frame of an origin, written into
// matrices the caller keeps, one per slot with sixteen floats of its own: what
// world_matrices_from gives, without an array per entity. A slot is left as it
// was when nothing alive sits in it
pub fn World::write_world_matrices(
  self : World,
  origin : Vec3L,
  matrices : FixedArray[Mat4],
) -> Unit {
  let done = FixedArray::make(self.used, false)
  for index in 0..<self.used {
    if self.entities[index].alive && !done[index] {
      ignore(write_evaluate(self, index, 0, matrices, done, origin))
    }
  }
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
        let values = placed_matrix(Vec3::zero(), entity.scale, entity.rotation).values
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
  let plain = placed_matrix(Vec3::zero(), unit.scale, unit.rotation).values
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

///|
test "matrices written into kept floats are the matrices made anew, slot by slot" {
  let world = World::new()
  let parent = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::{ x: 0, y: 0, z: PI / 2, },
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: 3 * ONE, z: ONE, },
    Vec3::{ x: PI / 4, y: 0, z: 0, },
    0xFFFFFF,
  )
  let alone = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: -ONE, y: 2 * ONE, z: ONE, },
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
    Vec3::{ x: 0, y: PI / 6, z: 0, },
    0xFFFFFF,
  )
  ignore(world.set_parent(child, parent))
  assert_eq(world.delete_entity(alone), ERR_NONE)
  let made = world.world_matrices()
  // slots the frame wrote before, with other numbers in them: every live slot is overwritten
  let kept = FixedArray::makei(made.length(), fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 7.0F), }
  })
  world.write_world_matrices(world.render_origin(), kept)
  for index in 0..<made.length() {
    if world.entities[index].alive {
      for offset in 0..<16 {
        assert_eq(
          kept[index].values[offset].reinterpret_as_int(),
          made[index].values[offset].reinterpret_as_int(),
        )
      }
    }
  }
  let child_index = world.find_index(child)
  let point = kept[child_index].transform_point([1.0F, 0.0F, 0.0F])
  let expected = made[child_index].transform_point([1.0F, 0.0F, 0.0F])
  for axis in 0..<3 {
    assert_eq(
      point[axis].reinterpret_as_int(),
      expected[axis].reinterpret_as_int(),
    )
  }
}
