///|
pub const PHYS_OVERLAP : Int32 = 1

///|
pub const PHYS_FLOATING : Int32 = 2

///|
pub const PHYS_EMITTER_INSIDE : Int32 = 3

///|
pub const PHYS_TELEPORT : Int32 = 4

///|
pub const PHYS_OUT_OF_BOUNDS : Int32 = 5

///|
pub const PHYS_WORDS : Int32 = 6

///|
pub const MAX_PHYSICS_FINDINGS : Int32 = 128

///|
pub const PHYSICS_TOLERANCE : Int32 = 1_311

///|
pub const PHYSICS_SPEED_LIMIT : Int32 = 786_432

///|
pub const COLLIDER_NONE : Int32 = 0

///|
pub const COLLIDER_BOX : Int32 = 1

///|
pub const COLLIDER_SPHERE : Int32 = 2

///|
pub const COLLIDER_STATIC : Int32 = 1

///|
pub struct Collider {
  alive : Bool
  kind : Int32
  flags : Int32
}

///|
pub fn Collider::empty() -> Collider {
  Collider::{ alive: false, kind: 0, flags: 0, }
}

///|
pub fn Collider::alive(self : Collider) -> Bool {
  self.alive
}

///|
pub fn Collider::kind(self : Collider) -> Int32 {
  self.kind
}

///|
pub fn Collider::is_static(self : Collider) -> Bool {
  (self.flags & COLLIDER_STATIC) != 0
}

///|
pub fn World::collider_count(self : World) -> Int32 {
  let mut count = 0
  for collider in self.colliders {
    if collider.alive {
      count += 1
    }
  }
  count
}

///|
pub fn World::set_collider(
  self : World,
  id : Int32,
  kind : Int32,
  flags : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if kind < COLLIDER_NONE ||
    kind > COLLIDER_SPHERE ||
    flags < 0 ||
    flags > COLLIDER_STATIC {
    return self.fail(ERR_INVALID_VALUE)
  }
  // the rules run in the anchor frame: what collides has to stand inside its box
  if kind != COLLIDER_NONE && !self.near_anchor(index) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == COLLIDER_NONE {
    self.colliders[index] = Collider::empty()
  } else {
    self.colliders[index] = Collider::{ alive: true, kind, flags, }
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::collider_hash(self : World) -> UInt64 {
  let mut hash = 0xC2B2AE3D27D4EB4FUL
  for slot in 0..<self.capacity {
    let collider = self.colliders[slot]
    if collider.alive {
      for word in [self.entities[slot].id(), collider.kind, collider.flags] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
    }
  }
  hash
}

///|
fn larger(first : Float, second : Float) -> Float {
  if first > second {
    first
  } else {
    second
  }
}

///|
fn local_half_extents(
  entity : Entity,
  meshes : MeshStore?,
  axis : Int32,
) -> Float {
  if entity.shape == SHAPE_MESH {
    return match meshes {
      Some(store) =>
        match store.get(entity.mesh_id) {
          Some(mesh) => {
            let bounds = mesh.bounds()
            match axis {
              0 => larger(bounds.min_x.abs(), bounds.max_x.abs())
              1 => larger(bounds.min_y.abs(), bounds.max_y.abs())
              _ => larger(bounds.min_z.abs(), bounds.max_z.abs())
            }
          }
          None => 0.0F
        }
      None => 0.5F
    }
  }
  if entity.shape == SHAPE_TORUS && axis == 1 {
    0.25F
  } else {
    1.0F
  }
}

///|
fn mesh_center_offset(
  entity : Entity,
  meshes : MeshStore?,
  axis : Int32,
) -> Float {
  if entity.shape != SHAPE_MESH {
    return 0.0F
  }
  match meshes {
    Some(store) =>
      match store.get(entity.mesh_id) {
        Some(mesh) => {
          let bounds = mesh.bounds()
          match axis {
            0 => (bounds.min_x + bounds.max_x) / 2.0F
            1 => (bounds.min_y + bounds.max_y) / 2.0F
            _ => (bounds.min_z + bounds.max_z) / 2.0F
          }
        }
        None => 0.0F
      }
    None => 0.0F
  }
}

///|
pub fn World::entity_bounds(
  self : World,
  index : Int32,
  matrices : FixedArray[Mat4],
  meshes : MeshStore?,
) -> Array[Float] {
  let entity = self.entities[index]
  let matrix = matrices[index]
  let half_x = local_half_extents(entity, meshes, 0)
  let half_y = local_half_extents(entity, meshes, 1)
  let half_z = local_half_extents(entity, meshes, 2)
  let offset_x = mesh_center_offset(entity, meshes, 0)
  let offset_y = mesh_center_offset(entity, meshes, 1)
  let offset_z = mesh_center_offset(entity, meshes, 2)
  let mut min_x = 1.0e30F
  let mut min_y = 1.0e30F
  let mut min_z = 1.0e30F
  let mut max_x = -1.0e30F
  let mut max_y = -1.0e30F
  let mut max_z = -1.0e30F
  for corner in 0..<8 {
    let point = matrix.transform_point([
      offset_x + (if (corner & 1) == 0 { -half_x } else { half_x }),
      offset_y + (if (corner & 2) == 0 { -half_y } else { half_y }),
      offset_z + (if (corner & 4) == 0 { -half_z } else { half_z }),
    ])
    if point[0] < min_x {
      min_x = point[0]
    }
    if point[0] > max_x {
      max_x = point[0]
    }
    if point[1] < min_y {
      min_y = point[1]
    }
    if point[1] > max_y {
      max_y = point[1]
    }
    if point[2] < min_z {
      min_z = point[2]
    }
    if point[2] > max_z {
      max_z = point[2]
    }
  }
  [min_x, min_y, min_z, max_x, max_y, max_z]
}

///|
fn bounds_overlap(
  first : Array[Float],
  second : Array[Float],
  axis : Int32,
) -> Float {
  let low = if first[axis] > second[axis] { first[axis] } else { second[axis] }
  let high = if first[axis + 3] < second[axis + 3] {
    first[axis + 3]
  } else {
    second[axis + 3]
  }
  high - low
}

///|
fn sphere_radius(bounds : Array[Float]) -> Float {
  let width = bounds[3] - bounds[0]
  let height = bounds[4] - bounds[1]
  let depth = bounds[5] - bounds[2]
  let smallest = if width < height { width } else { height }
  let smallest = if smallest < depth { smallest } else { depth }
  smallest / 2.0F
}

///|
fn penetration(
  first : Array[Float],
  first_kind : Int32,
  second : Array[Float],
  second_kind : Int32,
) -> Float {
  let box_depth = {
    let mut shallowest = 1.0e30F
    for axis in 0..<3 {
      let overlap = bounds_overlap(first, second, axis)
      if overlap <= 0.0F {
        shallowest = 0.0F
        break
      }
      if overlap < shallowest {
        shallowest = overlap
      }
    }
    shallowest
  }
  if first_kind == COLLIDER_BOX && second_kind == COLLIDER_BOX {
    return box_depth
  }
  if first_kind == COLLIDER_SPHERE && second_kind == COLLIDER_SPHERE {
    let dx = (first[0] + first[3] - second[0] - second[3]) / 2.0F
    let dy = (first[1] + first[4] - second[1] - second[4]) / 2.0F
    let dz = (first[2] + first[5] - second[2] - second[5]) / 2.0F
    return sphere_radius(first) +
      sphere_radius(second) -
      (dx * dx + dy * dy + dz * dz).sqrt()
  }
  if first_kind == COLLIDER_SPHERE {
    return sphere_radius(first) - box_distance(first, second)
  }
  sphere_radius(second) - box_distance(second, first)
}

///|
fn box_distance(sphere : Array[Float], box : Array[Float]) -> Float {
  let cx = (sphere[0] + sphere[3]) / 2.0F
  let cy = (sphere[1] + sphere[4]) / 2.0F
  let cz = (sphere[2] + sphere[5]) / 2.0F
  let dx = if cx < box[0] {
    box[0] - cx
  } else if cx > box[3] {
    cx - box[3]
  } else {
    0.0F
  }
  let dy = if cy < box[1] {
    box[1] - cy
  } else if cy > box[4] {
    cy - box[4]
  } else {
    0.0F
  }
  let dz = if cz < box[2] {
    box[2] - cz
  } else if cz > box[5] {
    cz - box[5]
  } else {
    0.0F
  }
  (dx * dx + dy * dy + dz * dz).sqrt()
}

///|
fn contains_point(
  bounds : Array[Float],
  kind : Int32,
  x : Float,
  y : Float,
  z : Float,
) -> Bool {
  if kind == COLLIDER_SPHERE {
    let cx = (bounds[0] + bounds[3]) / 2.0F
    let cy = (bounds[1] + bounds[4]) / 2.0F
    let cz = (bounds[2] + bounds[5]) / 2.0F
    let dx = cx - x
    let dy = cy - y
    let dz = cz - z
    return (dx * dx + dy * dy + dz * dz).sqrt() <= sphere_radius(bounds)
  }
  x >= bounds[0] &&
  x <= bounds[3] &&
  y >= bounds[1] &&
  y <= bounds[4] &&
  z >= bounds[2] &&
  z <= bounds[5]
}

///|
fn push_finding(
  output : FixedArray[Int32],
  count : Int32,
  rule : Int32,
  first : Int32,
  second : Int32,
  depth : Float,
  value : Float,
) -> Int32 {
  if count >= MAX_PHYSICS_FINDINGS {
    return count
  }
  let base = count * PHYS_WORDS
  output[base] = rule
  output[base + 1] = first
  output[base + 2] = second
  output[base + 3] = (depth * 65_536.0F).to_int()
  output[base + 4] = (value * 65_536.0F).to_int()
  output[base + 5] = 0
  count + 1
}

///|
pub fn World::physics_report(
  self : World,
  tick : Int32,
  matrices : FixedArray[Mat4],
  meshes : MeshStore?,
  output : FixedArray[Int32],
) -> Int32 {
  let mut count = 0
  let tolerance = Float::from_int(PHYSICS_TOLERANCE) / 65_536.0F
  let solids = FixedArray::make(self.capacity, false)
  let bounds : Array[Array[Float]] = []
  for slot in 0..<self.capacity {
    if self.entities[slot].alive() && self.colliders[slot].alive {
      solids[slot] = true
    }
    bounds.push(
      if solids[slot] {
        self.entity_bounds(slot, matrices, meshes)
      } else {
        []
      },
    )
  }
  for first in 0..<self.capacity {
    if !solids[first] {
      continue
    }
    let first_bounds = bounds[first]
    let limit = Float::from_int(MAX_COORD) / 65_536.0F
    if first_bounds[0] < -limit ||
      first_bounds[1] < -limit ||
      first_bounds[2] < -limit ||
      first_bounds[3] > limit ||
      first_bounds[4] > limit ||
      first_bounds[5] > limit {
      count = push_finding(
        output,
        count,
        PHYS_OUT_OF_BOUNDS,
        self.entities[first].id(),
        0,
        0.0F,
        0.0F,
      )
    }
    for second in (first + 1)..<self.capacity {
      if !solids[second] {
        continue
      }
      let depth = penetration(
        first_bounds,
        self.colliders[first].kind,
        bounds[second],
        self.colliders[second].kind,
      )
      if depth > tolerance {
        count = push_finding(
          output,
          count,
          PHYS_OVERLAP,
          self.entities[first].id(),
          self.entities[second].id(),
          depth,
          0.0F,
        )
      }
    }
    if self.colliders[first].is_static() {
      continue
    }
    let bottom = first_bounds[1]
    let mut gap = bottom
    for support in 0..<self.capacity {
      if !solids[support] || support == first {
        continue
      }
      let under = bounds[support]
      let overlaps_x = bounds_overlap(first_bounds, under, 0) > 0.0F
      let overlaps_z = bounds_overlap(first_bounds, under, 2) > 0.0F
      if overlaps_x && overlaps_z && under[4] <= bottom + tolerance {
        let candidate = bottom - under[4]
        if candidate < gap {
          gap = candidate
        }
      }
    }
    if gap > tolerance {
      count = push_finding(
        output,
        count,
        PHYS_FLOATING,
        self.entities[first].id(),
        0,
        gap,
        0.0F,
      )
    }
    if bottom < -tolerance {
      count = push_finding(
        output,
        count,
        PHYS_OUT_OF_BOUNDS,
        self.entities[first].id(),
        0,
        -bottom,
        0.0F,
      )
    }
  }
  for source in 0..<self.capacity {
    if !self.entities[source].alive() || !self.emitters[source].alive {
      continue
    }
    let origin = self.entity_anchored(source)
    let x = Float::from_int(origin.x) / 65_536.0F
    let y = Float::from_int(origin.y) / 65_536.0F
    let z = Float::from_int(origin.z) / 65_536.0F
    for solid in 0..<self.capacity {
      if !solids[solid] || solid == source {
        continue
      }
      if contains_point(bounds[solid], self.colliders[solid].kind, x, y, z) {
        count = push_finding(
          output,
          count,
          PHYS_EMITTER_INSIDE,
          self.entities[source].id(),
          self.entities[solid].id(),
          0.0F,
          0.0F,
        )
      }
    }
  }
  if tick >= 0 && tick < MAX_TICK {
    let limit = Float::from_int(PHYSICS_SPEED_LIMIT) / 65_536.0F
    for track in self.tracks {
      if !track.alive || track.target == WORLD_TARGET {
        continue
      }
      if track.property != TRACK_POSITION && track.property != TRACK_ROTATION {
        continue
      }
      let from = track_sample(track, tick).to_vec()
      let to = track_sample(track, tick + 1).to_vec()
      let step = fn(ahead : Int32, behind : Int32) -> Int32 {
        if track.angles {
          track_wrap_angle(ahead - behind)
        } else {
          ahead - behind
        }
      }
      let dx = Float::from_int(step(to.x, from.x)) / 65_536.0F
      let dy = Float::from_int(step(to.y, from.y)) / 65_536.0F
      let dz = Float::from_int(step(to.z, from.z)) / 65_536.0F
      let speed = (dx * dx + dy * dy + dz * dz).sqrt() *
        Float::from_int(TICK_RATE)
      if speed > limit {
        count = push_finding(
          output,
          count,
          PHYS_TELEPORT,
          track.target,
          track.id,
          0.0F,
          speed,
        )
      }
    }
  }
  count
}

///|
test "physics findings cover overlap, floating, burial, teleporting and bounds" {
  let world = World::new()
  world.reset(6U)
  let ground = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: 8 * ONE, y: ONE / 4, z: 8 * ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let resting = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 5 * ONE / 4, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let floating = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: -ONE, y: 2 * ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let sunk = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 3 * ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.set_collider(99, COLLIDER_BOX, 0), ERR_NOT_FOUND)
  assert_eq(world.set_collider(ground, 3, 0), ERR_INVALID_VALUE)
  assert_eq(world.set_collider(ground, 1, 2), ERR_INVALID_VALUE)
  assert_eq(world.collider_count(), 0)
  assert_eq(world.set_collider(ground, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
  assert_eq(world.set_collider(resting, COLLIDER_BOX, 0), ERR_NONE)
  assert_eq(world.set_collider(floating, COLLIDER_BOX, 0), ERR_NONE)
  assert_eq(world.set_collider(sunk, COLLIDER_BOX, 0), ERR_NONE)
  assert_eq(world.collider_count(), 4)
  let output = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
  // the rules run where the colliders were written: the anchor frame
  let matrices = world.world_matrices_from(world.anchor())
  let count = world.physics_report(0, matrices, None, output)
  let rules = FixedArray::make(MAX_PHYSICS_FINDINGS, 0)
  for index in 0..<count {
    rules[output[index * PHYS_WORDS]] += 1
  }
  assert_eq(rules[PHYS_OVERLAP], 1)
  assert_eq(rules[PHYS_FLOATING], 1)
  assert_eq(rules[PHYS_OUT_OF_BOUNDS], 1)
  assert_eq(rules[PHYS_EMITTER_INSIDE], 0)
  assert_eq(rules[PHYS_TELEPORT], 0)
  for index in 0..<count {
    if output[index * PHYS_WORDS] == PHYS_FLOATING {
      assert_eq(output[index * PHYS_WORDS + 1], floating)
      assert_true(
        abs_int(output[index * PHYS_WORDS + 3] - 3 * ONE / 4) < ONE / 64,
      )
    }
  }
  assert_eq(world.delete_entity(ground), ERR_BUSY)
  assert_eq(world.set_collider(sunk, COLLIDER_NONE, 0), ERR_NONE)
  assert_eq(world.delete_entity(sunk), ERR_NONE)
  let buried = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: 5 * ONE / 4, z: 0, },
    Vec3::{ x: ONE / 64, y: ONE / 64, z: ONE / 64, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_emitter(
      buried,
      8,
      ONE,
      0,
      0,
      ONE,
      30,
      30,
      1,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let after = world.physics_report(0, matrices, None, output)
  let mut buried_found = false
  for index in 0..<after {
    if output[index * PHYS_WORDS] == PHYS_EMITTER_INSIDE &&
      output[index * PHYS_WORDS + 1] == buried {
      buried_found = true
    }
  }
  assert_true(buried_found)
  let jumper = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_track(
      1,
      jumper,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      10,
      0,
      false,
      track_keys([0, 0, 0, 0, 10, 8 * ONE, 0, 0]),
      2,
    ),
    ERR_NONE,
  )
  let jumping = world.physics_report(3, matrices, None, output)
  let mut teleport_found = false
  for index in 0..<jumping {
    if output[index * PHYS_WORDS] == PHYS_TELEPORT {
      teleport_found = true
      assert_eq(output[index * PHYS_WORDS + 2], 1)
      assert_true(output[index * PHYS_WORDS + 4] > PHYSICS_SPEED_LIMIT)
    }
  }
  assert_true(teleport_found)
  let copy = world.copy()
  let twin = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
  let copy_count = copy.physics_report(
    3,
    copy.world_matrices_from(copy.anchor()),
    None,
    twin,
  )
  assert_eq(copy_count, jumping)
  for index in 0..<(jumping * PHYS_WORDS) {
    assert_eq(twin[index], output[index])
  }
}

///|
test "sphere colliders measure curved penetration" {
  let world = World::new()
  world.reset(7U)
  let ball = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let wall = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: 5 * ONE / 4, y: 0, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(world.set_collider(ball, COLLIDER_SPHERE, 0), ERR_NONE)
  assert_eq(world.set_collider(wall, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
  let output = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
  // the rules run where the colliders were written: the anchor frame
  let matrices = world.world_matrices_from(world.anchor())
  let count = world.physics_report(0, matrices, None, output)
  assert_eq(count, 2)
  let mut overlap = 0
  for index in 0..<count {
    if output[index * PHYS_WORDS] == PHYS_OVERLAP {
      overlap = output[index * PHYS_WORDS + 3]
    }
  }
  assert_true(abs_int(overlap - ONE / 4) < ONE / 256)
}
