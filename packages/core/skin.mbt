///|
// the palette slots the alive mesh entities of a world use: one per bone
pub fn palette_slots(world : World, meshes : MeshStore) -> Int32 {
  let mut total = 0
  for index in 0..<world.capacity {
    let entity = world.entities[index]
    if entity.alive && entity.shape() == SHAPE_MESH {
      match meshes.get(entity.mesh_id()) {
        Some(mesh) => total += mesh.bones().length()
        None => ()
      }
    }
  }
  total
}

///|
// the palette slots a frame writes: one per bone of every alive entity that
// is not hidden, whether the frame draws it or only carries it
pub fn World::frame_palette_slots(self : World, meshes : MeshStore) -> Int32 {
  let mut total = 0
  for index in 0..<self.capacity {
    let entity = self.entities[index]
    if entity.alive &&
      entity.opacity_mode() != OPACITY_HIDDEN &&
      entity.shape() == SHAPE_MESH {
      match meshes.get(entity.mesh_id()) {
        Some(mesh) => if mesh.is_skinned() { total += mesh.bones().length() }
        None => ()
      }
    }
  }
  total
}

///|
// the first bone of a skin that is not an alive entity of this world, 0 when
// they all are
pub fn missing_bone(world : World, bones : FixedArray[Int32]) -> Int32 {
  for bone in bones {
    if world.index_of(bone) < 0 {
      return bone
    }
  }
  0
}

///|
// whether an alive mesh entity of this world is skinned to `bone`
pub fn bone_in_use(world : World, meshes : MeshStore, bone : Int32) -> Bool {
  for index in 0..<world.capacity {
    let entity = world.entities[index]
    if entity.alive && entity.shape() == SHAPE_MESH {
      match meshes.get(entity.mesh_id()) {
        Some(mesh) =>
          for named in mesh.bones() {
            if named == bone {
              return true
            }
          }
        None => ()
      }
    }
  }
  false
}

///|
pub fn apply_set_colours(
  world : World,
  meshes : MeshStore,
  id : Int32,
  colours : FixedArray[Int32],
) -> Int32 {
  let code = meshes.set_colours(id, colours)
  if code < 0 {
    let _ = world.fail(code)
    code
  } else {
    world.succeed()
    id
  }
}

///|
// a skin names its bones by entity: every one has to exist when it is set
pub fn apply_set_skin(
  world : World,
  meshes : MeshStore,
  id : Int32,
  bones : FixedArray[Int32],
  skin : FixedArray[Int32],
) -> Int32 {
  let missing = missing_bone(world, bones)
  if missing != 0 {
    return world.fail(ERR_NOT_FOUND)
  }
  let code = meshes.set_skin(id, bones, skin)
  if code < 0 {
    let _ = world.fail(code)
    code
  } else {
    world.succeed()
    id
  }
}

///|
// one bone's skinning matrix in its root's space: where the bone is now
// against where it was authored, both taken relative to the root
pub fn bone_matrix(
  root_inverse : Mat4,
  bone : Mat4,
  root_authored : Mat4,
  bone_authored_inverse : Mat4,
) -> Mat4 {
  root_inverse
  .multiply(bone)
  .multiply(bone_authored_inverse.multiply(root_authored))
}

///|
// the palette of one skinned draw, a matrix per bone in skin order. A bone
// that is gone, and a bone whose pose cannot be inverted, leaves its vertices
// where they were authored
pub fn bone_palette(
  root : Int32,
  bones : FixedArray[Int32],
  index_of : (Int32) -> Int32,
  posed : FixedArray[Mat4],
  authored : FixedArray[Mat4],
) -> FixedArray[Mat4] {
  let identity = Mat4::identity()
  let palette = FixedArray::make(bones.length(), identity)
  let root_inverse = match posed[root].inverse() {
    Some(inverse) => inverse
    None => return palette
  }
  let root_authored = authored[root]
  for slot in 0..<bones.length() {
    let index = index_of(bones[slot])
    if index >= 0 {
      match authored[index].inverse() {
        Some(inverse) =>
          palette[slot] = bone_matrix(
            root_inverse,
            posed[index],
            root_authored,
            inverse,
          )
        None => ()
      }
    }
  }
  palette
}

///|
fn skin_near(a : Float, b : Float) -> Bool {
  let d = a - b
  d < 0.002F && d > -0.002F
}

///|
fn skin_test_world() -> World {
  let world = World::new()
  ignore(
    world.spawn(
      1,
      Vec3::{ x: 0, y: 0, z: 0, },
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::{ x: 0, y: 0, z: 0, },
      0xFFFFFF,
    ),
  )
  ignore(
    world.spawn(
      1,
      Vec3::{ x: ONE, y: 0, z: 0, },
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::{ x: 0, y: 0, z: 0, },
      0xFFFFFF,
    ),
  )
  world
}

///|
test "a bone at its authored pose leaves the skin rigid" {
  let world = skin_test_world()
  let matrices = world.world_matrices()
  let bones : FixedArray[Int32] = [2]
  let palette = bone_palette(
    0,
    bones,
    fn(id : Int32) -> Int32 { world.index_of(id) },
    matrices,
    matrices,
  )
  assert_eq(palette.length(), 1)
  let point = palette[0].transform_point([1.0F, 0.5F, -2.0F])
  assert_true(skin_near(point[0], 1.0F))
  assert_true(skin_near(point[1], 0.5F))
  assert_true(skin_near(point[2], -2.0F))
}

///|
test "a moved root carries the skin and a moved bone turns its part" {
  let authored = skin_test_world()
  let posed = authored.copy()
  ignore(posed.move_entity(2, Vec3::{ x: ONE, y: ONE, z: 0, }))
  ignore(posed.set_rotation(2, Vec3::{ x: 0, y: PI / 2, z: 0, }))
  let authored_matrices = authored.world_matrices()
  let posed_matrices = posed.world_matrices()
  let bones : FixedArray[Int32] = [2]
  let palette = bone_palette(
    0,
    bones,
    fn(id : Int32) -> Int32 { posed.index_of(id) },
    posed_matrices,
    authored_matrices,
  )
  let point = palette[0].transform_point([1.0F, 0.0F, 0.0F])
  // the bone sits a unit along x and turns a quarter about y: a point on the
  // bone's axis lands where the bone's own offset puts it
  assert_true(skin_near(point[0], 1.0F))
  assert_true(skin_near(point[1], 1.0F))
  assert_true(skin_near(point[2], 0.0F))
  let direction = palette[0].transform_direction([1.0F, 0.0F, 0.0F])
  assert_true(skin_near(direction[0], 0.0F))
  assert_true(skin_near(direction[1], 0.0F))
  assert_true(skin_near(direction[2], -1.0F))
}

///|
test "a skin names entities that exist and keeps them busy" {
  let world = skin_test_world()
  let store = MeshStore::new()
  let vertices = FixedArray::make(8 * 3, 0.0F)
  let indices : FixedArray[UInt32] = [0U, 1U, 2U]
  let id = store.insert(vertices, indices)
  let gone : FixedArray[Int32] = [9]
  let skin : FixedArray[Int32] = [0, 255, 0, 255, 0, 255]
  assert_eq(apply_set_skin(world, store, id, gone, skin), ERR_NOT_FOUND)
  let bones : FixedArray[Int32] = [2, 1]
  assert_eq(apply_set_skin(world, store, id, bones, skin), id)
  assert_eq(palette_slots(world, store), 0)
  assert_true(bone_in_use(world, store, 1) == false)
  ignore(
    world.spawn_mesh(
      id,
      Vec3::{ x: 0, y: 0, z: 0, },
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::{ x: 0, y: 0, z: 0, },
      0xFFFFFF,
    ),
  )
  assert_eq(palette_slots(world, store), 2)
  assert_true(bone_in_use(world, store, 1))
  assert_eq(missing_bone(world, bones), 0)
  assert_eq(
    apply_set_colours(world, store, id, FixedArray::make(3, 0xFF0000FF)),
    id,
  )
  assert_eq(store.get(id).unwrap().colours().length(), 3)
  assert_eq(apply_set_colours(world, store, id, FixedArray::make(0, 0)), id)
  assert_eq(store.get(id).unwrap().colours().length(), 0)
  assert_eq(MAX_PALETTE_SLOTS, MAX_PALETTES * MAX_SKIN_BONES)
}
