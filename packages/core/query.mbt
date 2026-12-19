///|
const FAR : Int32 = 100 * ONE

///|
pub fn World::query(
  self : World,
  pixel_x : Int32,
  pixel_y : Int32,
  width : Int32,
  height : Int32,
) -> Int32 {
  query_world(self, None, pixel_x, pixel_y, width, height)
}

///|
pub fn World::query_meshes(
  self : World,
  meshes : MeshStore,
  pixel_x : Int32,
  pixel_y : Int32,
  width : Int32,
  height : Int32,
) -> Int32 {
  query_world(self, Some(meshes), pixel_x, pixel_y, width, height)
}

///|
fn query_world(
  world : World,
  meshes : MeshStore?,
  pixel_x : Int32,
  pixel_y : Int32,
  width : Int32,
  height : Int32,
) -> Int32 {
  if width <= 0 ||
    height <= 0 ||
    pixel_x < 0 ||
    pixel_x >= width ||
    pixel_y < 0 ||
    pixel_y >= height {
    world.query_id = 0
    return 0
  }
  let camera = world.camera
  // the ray and the entities meet in the frame the derived quantities are
  // written in
  let origin_at = world.camera_position_framed()
  let forward = world.camera_target_framed().sub(origin_at).normalize()
  let right = forward.cross(Vec3::{ x: 0, y: ONE, z: 0, }).normalize()
  let up = right.cross(forward)
  let ndc_x = (2 * pixel_x - width) * ONE / width
  let ndc_y = (height - 2 * pixel_y) * ONE / height
  let aspect = width * ONE / height
  let focal = camera.focal()
  let direction = forward
    .add(right.scale(mul(ndc_x, div(aspect, focal))))
    .add(up.scale(mul(ndc_y, div(ONE, focal))))
    .normalize()
  let world_origin = [
    Float::from_int(origin_at.x) / Float::from_int(ONE),
    Float::from_int(origin_at.y) / Float::from_int(ONE),
    Float::from_int(origin_at.z) / Float::from_int(ONE),
  ]
  let world_direction = [
    Float::from_int(direction.x) / Float::from_int(ONE),
    Float::from_int(direction.y) / Float::from_int(ONE),
    Float::from_int(direction.z) / Float::from_int(ONE),
  ]
  let mut nearest = FAR
  let mut found = 0
  for index in 0..<world.used {
    let entity = world.entities[index]
    if entity.alive {
      let model = world.world_matrix(index)
      let inverse = match model.inverse() {
        Some(matrix) => matrix
        None => continue
      }
      let local_origin = inverse.transform_point(world_origin)
      let local_direction = inverse.transform_direction(world_direction)
      let hit = if entity.shape == SHAPE_CUBE {
        query_box_affine(model, world_origin, local_origin, local_direction)
      } else if entity.shape == SHAPE_MESH {
        match meshes {
          Some(store) =>
            query_mesh(
              store,
              model,
              world_origin,
              local_origin,
              local_direction,
              entity.mesh_id,
            )
          None =>
            query_sphere_affine(
              model, world_origin, local_origin, local_direction, 1.0F,
            )
        }
      } else {
        let radius = if entity.shape == SHAPE_CYLINDER { 1.5F } else { 1.0F }
        query_sphere_affine(
          model, world_origin, local_origin, local_direction, radius,
        )
      }
      if hit > 0 && hit < nearest {
        nearest = hit
        found = entity.id
      }
    }
  }
  world.query_id = found
  found
}

///|
fn world_distance(
  model : Mat4,
  origin : Array[Float],
  local_hit : Array[Float],
) -> Int32 {
  let hit = model.transform_point(local_hit)
  let dx = hit[0] - origin[0]
  let dy = hit[1] - origin[1]
  let dz = hit[2] - origin[2]
  ((dx * dx + dy * dy + dz * dz).sqrt() * Float::from_int(ONE)).to_int()
}

///|
fn query_box_affine(
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
) -> Int32 {
  let mut near = 0.0F
  let mut far = 100.0F
  for axis in 0..<3 {
    if local_direction[axis] > -0.000001F && local_direction[axis] < 0.000001F {
      if local_origin[axis] < -1.0F || local_origin[axis] > 1.0F {
        return 0
      }
    } else {
      let mut first = (-1.0F - local_origin[axis]) / local_direction[axis]
      let mut second = (1.0F - local_origin[axis]) / local_direction[axis]
      if first > second {
        let swap = first
        first = second
        second = swap
      }
      if first > near {
        near = first
      }
      if second < far {
        far = second
      }
      if near > far {
        return 0
      }
    }
  }
  if near <= 0.0F {
    return 0
  }
  world_distance(model, world_origin, [
    local_origin[0] + local_direction[0] * near,
    local_origin[1] + local_direction[1] * near,
    local_origin[2] + local_direction[2] * near,
  ])
}

///|
fn query_sphere_affine(
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
  radius : Float,
) -> Int32 {
  let a = float_dot(local_direction, local_direction)
  let b = float_dot(local_origin, local_direction)
  let c = float_dot(local_origin, local_origin) - radius * radius
  let discriminant = b * b - a * c
  if discriminant < 0.0F || a < 0.000001F {
    return 0
  }
  let root = discriminant.sqrt()
  let near = (-b - root) / a
  let far = (-b + root) / a
  let distance = if near > 0.0F {
    near
  } else if far > 0.0F {
    far
  } else {
    return 0
  }
  world_distance(model, world_origin, [
    local_origin[0] + local_direction[0] * distance,
    local_origin[1] + local_direction[1] * distance,
    local_origin[2] + local_direction[2] * distance,
  ])
}

///|
fn float_dot(a : Array[Float], b : Array[Float]) -> Float {
  a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

///|
// A box is grown by this before a ray is tested against it, a leaf's and the
// root's alike: the intersection takes a ray that passes within a rounding of an
// edge, so a hit can lie this little outside the box of what it hit. Only the
// ray's forward half counts (a hit has to be ahead of the camera)
const QUERY_MARGIN : Float = 0.0001F

///|
// How far past the nearest hit so far a triangle is still read. A hit's distance
// is its parameter along the ray by one fixed length, the ray's direction being
// one length in the world, so a triangle this far past the nearest one is further
// by sixty-five fixed points at least, however the distance rounds; and every
// triangle nearer than that is read and judged, as a walk over every triangle
// reads and judges it. A tighter limit would let two triangles within a rounding
// of one another be picked differently from that walk
const PICK_SLACK : Float = 0.001F

///|
// The nearest the ray comes to a triangle of the mesh, as the world's fixed
// points; 0 when it meets none. The root of the tree over the mesh's triangles is
// the mesh's box and says first whether the ray reaches the mesh at all, and a
// triangle is tested by the intersection the bake uses: a ray on an edge two
// triangles share meets one of them
fn query_mesh(
  store : MeshStore,
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
  mesh_id : Int32,
) -> Int32 {
  match store.get(mesh_id) {
    Some(mesh) =>
      match store.tree(mesh_id) {
        Some(tree) =>
          query_tree(
            mesh, tree, model, world_origin, local_origin, local_direction,
          ).0
        None => 0
      }
    None => 0
  }
}

///|
// The nearest the ray comes to a triangle through the tree over them, which is
// the one a walk over every triangle gives, and how many triangles it read to
// find it. A node is read while its box begins no further along the ray than the
// nearest hit so far by PICK_SLACK, the child whose box the ray enters first
// comes off the stack before the other, and a triangle past the limit is not
// tested. A hit that counts moves the limit; one that rounds to nothing does
// not, because a surface behind it may still be what is picked
fn query_tree(
  mesh : Mesh,
  tree : MeshTree,
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
) -> (Int32, Int32) {
  let bvh = tree.bvh
  let stack = tree.stack
  let mut read = 0
  let origin_x = local_origin[0]
  let origin_y = local_origin[1]
  let origin_z = local_origin[2]
  let direction_x = local_direction[0]
  let direction_y = local_direction[1]
  let direction_z = local_direction[2]
  let vertices = mesh.vertices
  let indices = mesh.indices
  let hit = RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
  let mut nearest = FAR
  let mut limit = 1.0e30F
  let (root_near, root_far) = bvh.entry(
    0,
    local_origin,
    local_direction,
    QUERY_MARGIN,
  )
  stack[0] = 0.0F
  stack[1] = root_near
  stack[2] = root_far
  let mut top = 0
  while top >= 0 {
    let node = stack[top * 3].to_int()
    let near_t = stack[top * 3 + 1]
    let far_t = stack[top * 3 + 2]
    top -= 1
    // a box the ray misses, or that begins further along than anything worth reading
    if near_t > far_t || near_t > limit {
      continue
    }
    if bvh.splits(node) {
      // the tree is never deeper than BAKE_STACK and a walk holds a place per
      // level and one more; the stack has twice that
      if top + 2 >= stack.length() / 3 {
        abort("a pick's walk over the tree of a mesh ran out of stack")
      }
      let (left, right) = bvh.children(node)
      let (left_near, left_far) = bvh.entry(
        left,
        local_origin,
        local_direction,
        QUERY_MARGIN,
      )
      let (right_near, right_far) = bvh.entry(
        right,
        local_origin,
        local_direction,
        QUERY_MARGIN,
      )
      // the child whose box the ray enters first goes on last, so it comes off first
      top += 1
      if left_near <= right_near {
        stack[top * 3] = Float::from_int(right)
        stack[top * 3 + 1] = right_near
        stack[top * 3 + 2] = right_far
        top += 1
        stack[top * 3] = Float::from_int(left)
        stack[top * 3 + 1] = left_near
        stack[top * 3 + 2] = left_far
      } else {
        stack[top * 3] = Float::from_int(left)
        stack[top * 3 + 1] = left_near
        stack[top * 3 + 2] = left_far
        top += 1
        stack[top * 3] = Float::from_int(right)
        stack[top * 3 + 1] = right_near
        stack[top * 3 + 2] = right_far
      }
      continue
    }
    let (first, count) = bvh.triangles(node)
    for item in 0..<count {
      read += 1
      let cursor = bvh.triangle(first + item) * 3
      let a = indices[cursor].reinterpret_as_int() * MESH_VERTEX_FLOATS
      let b = indices[cursor + 1].reinterpret_as_int() * MESH_VERTEX_FLOATS
      let c = indices[cursor + 2].reinterpret_as_int() * MESH_VERTEX_FLOATS
      if ray_triangle(
          hit,
          origin_x,
          origin_y,
          origin_z,
          direction_x,
          direction_y,
          direction_z,
          vertices[a],
          vertices[a + 1],
          vertices[a + 2],
          vertices[b],
          vertices[b + 1],
          vertices[b + 2],
          vertices[c],
          vertices[c + 1],
          vertices[c + 2],
          0.0F,
          limit,
          0.0F,
        ) {
        let hit_distance = world_distance(model, world_origin, [
          hit.x,
          hit.y,
          hit.z,
        ])
        if hit_distance > 0 && hit_distance < nearest {
          nearest = hit_distance
          let reach = hit.t + PICK_SLACK
          if reach < limit {
            limit = reach
          }
        }
      }
    }
  }
  let found = if nearest == FAR { 0 } else { nearest }
  (found, read)
}

///|
fn query_box(
  origin : Vec3,
  direction : Vec3,
  entity : Entity,
  position : Vec3,
) -> Int32 {
  let local_origin = origin.sub(position).inverse_rotate(entity.rotation)
  let local_direction = direction.inverse_rotate(entity.rotation)
  let origin_axis = [
    div(local_origin.x, entity.scale.x),
    div(local_origin.y, entity.scale.y),
    div(local_origin.z, entity.scale.z),
  ]
  let direction_axis = [
    div(local_direction.x, entity.scale.x),
    div(local_direction.y, entity.scale.y),
    div(local_direction.z, entity.scale.z),
  ]
  let mut near = 0
  let mut far = FAR
  for axis in 0..<3 {
    if direction_axis[axis] == 0 {
      if origin_axis[axis] < -ONE || origin_axis[axis] > ONE {
        return 0
      }
    } else {
      let mut first = div(-ONE - origin_axis[axis], direction_axis[axis])
      let mut second = div(ONE - origin_axis[axis], direction_axis[axis])
      if first > second {
        let swap = first
        first = second
        second = swap
      }
      if first > near {
        near = first
      }
      if second < far {
        far = second
      }
      if near > far {
        return 0
      }
    }
  }
  if near > 0 {
    near
  } else {
    0
  }
}

///|
test "center ray hits an orb" {
  let world = World::new()
  world.reset(1U)
  let id = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.query(384, 240, 768, 480), id)
  assert_eq(world.query_id(), id)
  // the selection a caller set is put back as it was, without another query
  world.note_query(0)
  assert_eq(world.query_id(), 0)
  assert_eq(world.query(384, 240, 768, 480), id)
  world.note_query(0)
  assert_eq(world.query_id(), 0)
  // and it is not part of the state: the same state hashes the same either way
  let plain = world.state_hash()
  world.note_query(id)
  assert_eq(world.state_hash(), plain)
}

///|
test "rotated box query uses local bounds" {
  let entity = Entity::{
    id: 1,
    alive: true,
    shape: SHAPE_CUBE,
    position: Vec3L::zero(),
    scale: Vec3::{ x: 4 * ONE, y: ONE, z: ONE, },
    rotation: Vec3::{ x: 0, y: PI / 2, z: 0, },
    color: 0xFFFFFF,
    metallic: 0,
    roughness: ONE / 2,
    emissive: 0,
    opacity: ONE,
    transmission: 0,
    ior: IOR_DEFAULT,
    specular: ONE,
    opacity_mode: 0,
    ao_texture_id: 0,
    height_texture_id: 0,
    height_scale: 0,
    scatter: 0,
    shell_edge: 0,
    shell_rim: 0,
    line_width: ONE,
    shading: SHADING_PBR,
    toon_softness: 0,
    outline_width: 0,
    outline_color: 0,
    anisotropy: 0,
    anisotropy_rotation: 0,
    light_ramp_texture_id: 0,
    absorption: 0,
    pattern: PATTERN_SOLID,
    pattern_scale: ONE,
    clearcoat: 0,
    mesh_id: 0,
    texture_id: 0,
    normal_texture_id: 0,
    roughness_texture_id: 0,
    emissive_texture_id: 0,
    metallic_texture_id: 0,
    parent_id: 0,
    uv_scale_x: ONE,
    uv_scale_y: ONE,
    uv_offset_x: 0,
    uv_offset_y: 0,
  }
  assert_true(
    query_box(
      Vec3::{ x: 0, y: 0, z: 10 * ONE, },
      Vec3::{ x: 0, y: 0, z: -ONE, },
      entity,
      Vec3::zero(),
    ) >
    0,
  )
  assert_eq(
    query_box(
      Vec3::{ x: 10 * ONE, y: 3 * ONE, z: 0, },
      Vec3::{ x: -ONE, y: 0, z: 0, },
      entity,
      Vec3::zero(),
    ),
    0,
  )
}

///|
test "center ray hits analytic torus and cylinder bounds" {
  let world = World::new()
  world.reset(1U)
  let torus = world.spawn(
    SHAPE_TORUS,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.query(384, 240, 768, 480), torus)
  let _ = world.delete_entity(torus)
  let cylinder = world.spawn(
    SHAPE_CYLINDER,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.query(384, 240, 768, 480), cylinder)
}

///|
test "custom mesh query intersects triangles instead of bounds" {
  let store = MeshStore::new()
  let vertices = (
    [
      -1.0F,
      -1.0F,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
      0.0F,
      1.0F,
      -1.0F,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      1.0F,
      0.0F,
      0.0F,
      1.0F,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      0.5F,
      1.0F,
    ] : FixedArray[Float])
  let mesh_id = store.upload(vertices, ([0U, 1U, 2U] : FixedArray[UInt32]))
  let world = World::new()
  world.reset(1U)
  let id = world.spawn_mesh(
    mesh_id,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.query_meshes(store, 384, 240, 768, 480), id)
  assert_eq(world.query_meshes(store, 700, 20, 768, 480), 0)
}

///|
test "affine box query accepts off-center rays" {
  let model = Mat4::identity()
  assert_true(
    query_box_affine(model, [0.0F, 0.0F, 6.0F], [0.0F, 0.0F, 6.0F], [
      0.1F,
      0.0F,
      -1.0F,
    ]) >
    0,
  )
  let entity = Entity::{
    id: 1,
    alive: true,
    shape: SHAPE_CUBE,
    position: Vec3L::zero(),
    scale: Vec3::{ x: 2 * ONE, y: 2 * ONE, z: 2 * ONE, },
    rotation: Vec3::zero(),
    color: 0xFFFFFF,
    metallic: 0,
    roughness: ONE / 2,
    emissive: 0,
    opacity: ONE,
    transmission: 0,
    ior: IOR_DEFAULT,
    specular: ONE,
    opacity_mode: 0,
    ao_texture_id: 0,
    height_texture_id: 0,
    height_scale: 0,
    scatter: 0,
    shell_edge: 0,
    shell_rim: 0,
    line_width: ONE,
    shading: SHADING_PBR,
    toon_softness: 0,
    outline_width: 0,
    outline_color: 0,
    anisotropy: 0,
    anisotropy_rotation: 0,
    light_ramp_texture_id: 0,
    absorption: 0,
    pattern: PATTERN_SOLID,
    pattern_scale: ONE,
    clearcoat: 0,
    mesh_id: 0,
    texture_id: 0,
    normal_texture_id: 0,
    roughness_texture_id: 0,
    emissive_texture_id: 0,
    metallic_texture_id: 0,
    parent_id: 0,
    uv_scale_x: ONE,
    uv_scale_y: ONE,
    uv_offset_x: 0,
    uv_offset_y: 0,
  }
  let scaled = placed_matrix(Vec3::zero(), entity.scale, entity.rotation)
  let inverse = match scaled.inverse() {
    Some(value) => value
    None => abort("singular scale matrix")
  }
  assert_true(
    query_box_affine(
      scaled,
      [0.0F, 0.0F, 6.0F],
      inverse.transform_point([0.0F, 0.0F, 6.0F]),
      inverse.transform_direction([0.1F, 0.0F, -1.0F]),
    ) >
    0,
  )
}

///|
test "world query accepts off-center cube rays" {
  let world = World::new()
  world.reset(1U)
  let id = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: 2 * ONE, y: 2 * ONE, z: 2 * ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_camera(Vec3::{ x: 0, y: 0, z: 6 * ONE, }, Vec3::zero()),
    ERR_NONE,
  )
  assert_eq(world.query(416, 240, 768, 480), id)
}

///|
test "hierarchy query uses evaluated world transforms" {
  let world = World::new()
  world.reset(1U)
  let parent = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 2 * ONE, y: 0, z: 0, },
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  assert_eq(
    world.set_camera(Vec3::{ x: 3 * ONE, y: 0, z: 6 * ONE, }, Vec3::{
      x: 3 * ONE,
      y: 0,
      z: 0,
    }),
    ERR_NONE,
  )
  assert_eq(world.query(384, 240, 768, 480), child)
}

///|
test "ray query validates viewport coordinates" {
  let world = World::new()
  assert_eq(world.query(-1, 0, 768, 480), 0)
  assert_eq(world.query(768, 240, 768, 480), 0)
}

///|
test "camera focal narrows the view and drives picking" {
  let world = World::new()
  let eye = Vec3::{ x: 0, y: 0, z: 10 * ONE, }
  let origin = Vec3::zero()
  assert_eq(world.set_camera(eye, origin), ERR_NONE)
  let orb = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 5 * ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.camera().focal(), CAMERA_FOCAL)
  assert_eq(world.query(546, 240, 768, 480), orb)
  assert_eq(world.set_camera_focal(eye, origin, 5 * CAMERA_FOCAL), ERR_NONE)
  assert_eq(world.camera().focal(), 5 * CAMERA_FOCAL)
  assert_eq(world.query(546, 240, 768, 480), 0)
  assert_eq(world.set_camera(eye, origin), ERR_NONE)
  assert_eq(world.camera().focal(), 5 * CAMERA_FOCAL)
  assert_eq(world.set_camera_focal(eye, origin, 0), ERR_INVALID_VALUE)
  assert_eq(
    world.set_camera_focal(eye, origin, CAMERA_FOCAL_MAX + 1),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.set_camera_focal(eye, origin, CAMERA_FOCAL_MAX), ERR_NONE)
  world.reset(1U)
  assert_eq(world.camera().focal(), CAMERA_FOCAL)
}
