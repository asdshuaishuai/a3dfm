///|
pub const MAX_ENTITIES : Int32 = 64

///|
pub const SHAPE_CUBE : Int32 = 0

///|
pub const SHAPE_ORB : Int32 = 1

///|
pub const SHAPE_TORUS : Int32 = 2

///|
pub const SHAPE_CYLINDER : Int32 = 3

///|
pub const SHAPE_MESH : Int32 = 4

///|
pub const PATTERN_SOLID : Int32 = 0

///|
pub const PATTERN_CHECKER : Int32 = 1

///|
pub const PATTERN_GRID : Int32 = 2

///|
pub const ERR_NONE : Int32 = 0

///|
pub const ERR_MALFORMED : Int32 = -1

///|
pub const ERR_UNKNOWN_COMMAND : Int32 = -2

///|
pub const ERR_CAPACITY : Int32 = -3

///|
pub const ERR_NOT_FOUND : Int32 = -4

///|
pub const ERR_INVALID_VALUE : Int32 = -5

///|
pub const ERR_CAMERA : Int32 = -6

///|
pub const ERR_BUSY : Int32 = -7

///|
pub struct Camera {
  position : Vec3
  target : Vec3
}

///|
pub struct Entity {
  id : Int32
  alive : Bool
  shape : Int32
  position : Vec3
  scale : Vec3
  rotation : Vec3
  color : Int32
  metallic : Int32
  roughness : Int32
  emissive : Int32
  opacity : Int32
  transmission : Int32
  absorption : Int32
  pattern : Int32
  pattern_scale : Int32
  clearcoat : Int32
  mesh_id : Int32
  texture_id : Int32
  normal_texture_id : Int32
  roughness_texture_id : Int32
  emissive_texture_id : Int32
  metallic_texture_id : Int32
  parent_id : Int32
  uv_scale_x : Int32
  uv_scale_y : Int32
  uv_offset_x : Int32
  uv_offset_y : Int32
}

///|
pub fn Entity::empty() -> Entity {
  Entity::{
    id: 0,
    alive: false,
    shape: SHAPE_CUBE,
    position: Vec3::zero(),
    scale: Vec3::{ x: ONE, y: ONE, z: ONE, },
    rotation: Vec3::zero(),
    color: 0xFFFFFF,
    metallic: 0,
    roughness: ONE / 2,
    emissive: 0,
    opacity: ONE,
    transmission: 0,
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
}

///|
pub struct World {
  mut entities : FixedArray[Entity]
  mut next_id : Int32
  mut seed : UInt32
  mut sequence : Int32
  mut camera : Camera
  mut light_position : Vec3
  mut light_color : Int32
  mut exposure : Int32
  mut ambient_color : Int32
  mut ambient_intensity : Int32
  mut ao_strength : Int32
  mut ao_radius : Int32
  mut bloom_strength : Int32
  mut bloom_threshold : Int32
  mut grade_saturation : Int32
  mut grade_contrast : Int32
  mut grade_vignette : Int32
  mut grade_lift : Int32
  mut grade_gamma : Int32
  mut grade_gain : Int32
  mut grade_tone : Int32
  mut last_spawned : Int32
  mut last_error : Int32
  mut query_id : Int32
}

///|
pub fn World::new() -> World {
  World::{
    entities: FixedArray::make(MAX_ENTITIES, Entity::empty()),
    next_id: 1,
    seed: 0U,
    sequence: 0,
    camera: Camera::{
      position: Vec3::{ x: 6 * ONE, y: 4 * ONE, z: 8 * ONE, },
      target: Vec3::zero(),
    },
    light_position: Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, },
    light_color: 0xFFF1D6,
    exposure: ONE,
    ambient_color: 0xFFFFFF,
    ambient_intensity: ONE,
    ao_strength: 0,
    ao_radius: ONE / 2,
    bloom_strength: 0,
    bloom_threshold: 3 * ONE / 4,
    grade_saturation: ONE,
    grade_contrast: ONE,
    grade_vignette: 0,
    grade_lift: 0,
    grade_gamma: ONE,
    grade_gain: ONE,
    grade_tone: 0,
    last_spawned: 0,
    last_error: ERR_NONE,
    query_id: 0,
  }
}

///|
pub fn World::reset(self : World, seed : UInt32) -> Unit {
  self.entities = FixedArray::make(MAX_ENTITIES, Entity::empty())
  self.next_id = 1
  self.seed = seed
  self.sequence = 0
  self.camera = Camera::{
    position: Vec3::{ x: 6 * ONE, y: 4 * ONE, z: 8 * ONE, },
    target: Vec3::zero(),
  }
  self.light_position = Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, }
  self.light_color = 0xFFF1D6
  self.exposure = ONE
  self.ambient_color = 0xFFFFFF
  self.ambient_intensity = ONE
  self.ao_strength = 0
  self.ao_radius = ONE / 2
  self.bloom_strength = 0
  self.bloom_threshold = 3 * ONE / 4
  self.grade_saturation = ONE
  self.grade_contrast = ONE
  self.grade_vignette = 0
  self.grade_lift = 0
  self.grade_gamma = ONE
  self.grade_gain = ONE
  self.grade_tone = 0
  self.last_spawned = 0
  self.last_error = ERR_NONE
  self.query_id = 0
}

///|
pub fn World::copy(self : World) -> World {
  let entities = FixedArray::make(MAX_ENTITIES, Entity::empty())
  for i in 0..<MAX_ENTITIES {
    entities[i] = self.entities[i]
  }
  World::{
    entities,
    next_id: self.next_id,
    seed: self.seed,
    sequence: self.sequence,
    camera: self.camera,
    light_position: self.light_position,
    light_color: self.light_color,
    exposure: self.exposure,
    ambient_color: self.ambient_color,
    ambient_intensity: self.ambient_intensity,
    ao_strength: self.ao_strength,
    ao_radius: self.ao_radius,
    bloom_strength: self.bloom_strength,
    bloom_threshold: self.bloom_threshold,
    grade_saturation: self.grade_saturation,
    grade_contrast: self.grade_contrast,
    grade_vignette: self.grade_vignette,
    grade_lift: self.grade_lift,
    grade_gamma: self.grade_gamma,
    grade_gain: self.grade_gain,
    grade_tone: self.grade_tone,
    last_spawned: self.last_spawned,
    last_error: self.last_error,
    query_id: self.query_id,
  }
}

///|
pub fn World::succeed(self : World) -> Unit {
  self.sequence += 1
  self.last_error = ERR_NONE
}

///|
pub fn World::fail(self : World, code : Int32) -> Int32 {
  self.last_error = code
  code
}

///|
pub fn World::last_error(self : World) -> Int32 {
  self.last_error
}

///|
pub fn World::sequence(self : World) -> Int32 {
  self.sequence
}

///|
pub fn World::seed(self : World) -> Int32 {
  self.seed.reinterpret_as_int()
}

///|
pub fn World::last_spawned(self : World) -> Int32 {
  self.last_spawned
}

///|
pub fn World::camera(self : World) -> Camera {
  self.camera
}

///|
pub fn Camera::position(self : Camera) -> Vec3 {
  self.position
}

///|
pub fn Camera::target(self : Camera) -> Vec3 {
  self.target
}

///|
pub fn World::light_position(self : World) -> Vec3 {
  self.light_position
}

///|
pub fn World::light_color(self : World) -> Int32 {
  self.light_color
}

///|
pub fn World::exposure(self : World) -> Int32 {
  self.exposure
}

///|
pub fn World::ambient_color(self : World) -> Int32 {
  self.ambient_color
}

///|
pub fn World::ambient_intensity(self : World) -> Int32 {
  self.ambient_intensity
}

///|
pub fn World::ao_strength(self : World) -> Int32 {
  self.ao_strength
}

///|
pub fn World::ao_radius(self : World) -> Int32 {
  self.ao_radius
}

///|
pub fn World::bloom_strength(self : World) -> Int32 {
  self.bloom_strength
}

///|
pub fn World::bloom_threshold(self : World) -> Int32 {
  self.bloom_threshold
}

///|
pub fn World::grade_saturation(self : World) -> Int32 {
  self.grade_saturation
}

///|
pub fn World::grade_contrast(self : World) -> Int32 {
  self.grade_contrast
}

///|
pub fn World::grade_vignette(self : World) -> Int32 {
  self.grade_vignette
}

///|
pub fn World::grade_lift(self : World) -> Int32 {
  self.grade_lift
}

///|
pub fn World::grade_gamma(self : World) -> Int32 {
  self.grade_gamma
}

///|
pub fn World::grade_gain(self : World) -> Int32 {
  self.grade_gain
}

///|
pub fn World::grade_tone(self : World) -> Int32 {
  self.grade_tone
}

///|
pub fn World::query_id(self : World) -> Int32 {
  self.query_id
}

///|
pub fn World::entity_count(self : World) -> Int32 {
  let mut count = 0
  for entity in self.entities {
    if entity.alive {
      count += 1
    }
  }
  count
}

///|
pub fn World::entity(self : World, index : Int32) -> Entity {
  self.entities[index]
}

///|
pub fn Entity::id(self : Entity) -> Int32 {
  self.id
}

///|
pub fn Entity::alive(self : Entity) -> Bool {
  self.alive
}

///|
pub fn Entity::shape(self : Entity) -> Int32 {
  self.shape
}

///|
pub fn Entity::position(self : Entity) -> Vec3 {
  self.position
}

///|
pub fn Entity::scale(self : Entity) -> Vec3 {
  self.scale
}

///|
pub fn Entity::rotation(self : Entity) -> Vec3 {
  self.rotation
}

///|
pub fn Entity::metallic(self : Entity) -> Int32 {
  self.metallic
}

///|
pub fn Entity::roughness(self : Entity) -> Int32 {
  self.roughness
}

///|
pub fn Entity::emissive(self : Entity) -> Int32 {
  self.emissive
}

///|
pub fn Entity::opacity(self : Entity) -> Int32 {
  self.opacity
}

///|
pub fn Entity::transmission(self : Entity) -> Int32 {
  self.transmission
}

///|
pub fn Entity::absorption(self : Entity) -> Int32 {
  self.absorption
}

///|
pub fn Entity::pattern(self : Entity) -> Int32 {
  self.pattern
}

///|
pub fn Entity::pattern_scale(self : Entity) -> Int32 {
  self.pattern_scale
}

///|
pub fn Entity::clearcoat(self : Entity) -> Int32 {
  self.clearcoat
}

///|
pub fn Entity::mesh_id(self : Entity) -> Int32 {
  self.mesh_id
}

///|
pub fn Entity::texture_id(self : Entity) -> Int32 {
  self.texture_id
}

///|
pub fn Entity::normal_texture_id(self : Entity) -> Int32 {
  self.normal_texture_id
}

///|
pub fn Entity::roughness_texture_id(self : Entity) -> Int32 {
  self.roughness_texture_id
}

///|
pub fn Entity::emissive_texture_id(self : Entity) -> Int32 {
  self.emissive_texture_id
}

///|
pub fn Entity::metallic_texture_id(self : Entity) -> Int32 {
  self.metallic_texture_id
}

///|
pub fn Entity::parent_id(self : Entity) -> Int32 {
  self.parent_id
}

///|
pub fn Entity::uv_scale_x(self : Entity) -> Int32 {
  self.uv_scale_x
}

///|
pub fn Entity::uv_scale_y(self : Entity) -> Int32 {
  self.uv_scale_y
}

///|
pub fn Entity::uv_offset_x(self : Entity) -> Int32 {
  self.uv_offset_x
}

///|
pub fn Entity::uv_offset_y(self : Entity) -> Int32 {
  self.uv_offset_y
}

///|
pub fn Entity::color(self : Entity) -> Int32 {
  self.color
}

///|
fn World::find_index(self : World, id : Int32) -> Int32 {
  for i in 0..<MAX_ENTITIES {
    let entity = self.entities[i]
    if entity.alive && entity.id == id {
      return i
    }
  }
  -1
}

///|
fn World::free_index(self : World) -> Int32 {
  for i in 0..<MAX_ENTITIES {
    if !self.entities[i].alive {
      return i
    }
  }
  -1
}

///|
fn valid_scale(scale : Vec3) -> Bool {
  scale.x > 0 &&
  scale.y > 0 &&
  scale.z > 0 &&
  scale.x <= 16 * ONE &&
  scale.y <= 16 * ONE &&
  scale.z <= 16 * ONE
}

///|
pub fn shape_triangles(shape : Int32) -> Int32 {
  match shape {
    SHAPE_ORB => 20
    SHAPE_TORUS => 768
    SHAPE_CYLINDER => 128
    _ => 12
  }
}

///|
pub fn World::spawn(
  self : World,
  shape : Int32,
  position : Vec3,
  scale : Vec3,
  rotation : Vec3,
  color : Int32,
) -> Int32 {
  if shape != SHAPE_CUBE &&
    shape != SHAPE_ORB &&
    shape != SHAPE_TORUS &&
    shape != SHAPE_CYLINDER &&
    shape != SHAPE_MESH {
    return self.fail(ERR_INVALID_VALUE)
  }
  if !position.valid() || !valid_scale(scale) {
    return self.fail(ERR_INVALID_VALUE)
  }
  let index = self.free_index()
  if index < 0 {
    return self.fail(ERR_CAPACITY)
  }
  let id = self.next_id
  self.next_id += 1
  self.entities[index] = Entity::{
    id,
    alive: true,
    shape,
    position,
    scale,
    rotation,
    color: color & 0xFFFFFF,
    metallic: 0,
    roughness: ONE / 2,
    emissive: 0,
    opacity: ONE,
    transmission: 0,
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
  self.last_spawned = id
  self.succeed()
  id
}

///|
pub fn World::spawn_mesh(
  self : World,
  mesh_id : Int32,
  position : Vec3,
  scale : Vec3,
  rotation : Vec3,
  color : Int32,
) -> Int32 {
  if mesh_id < 1 || !position.valid() || !valid_scale(scale) {
    return self.fail(ERR_INVALID_VALUE)
  }
  let index = self.free_index()
  if index < 0 {
    return self.fail(ERR_CAPACITY)
  }
  let id = self.next_id
  self.next_id += 1
  self.entities[index] = Entity::{
    id,
    alive: true,
    shape: SHAPE_MESH,
    position,
    scale,
    rotation,
    color: color & 0xFFFFFF,
    metallic: 0,
    roughness: ONE / 2,
    emissive: 0,
    opacity: ONE,
    transmission: 0,
    absorption: 0,
    pattern: PATTERN_SOLID,
    pattern_scale: ONE,
    clearcoat: 0,
    mesh_id,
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
  self.last_spawned = id
  self.succeed()
  id
}

///|
pub fn World::move_entity(self : World, id : Int32, position : Vec3) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if !position.valid() {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, position, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_scale(self : World, id : Int32, scale : Vec3) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if !valid_scale(scale) {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, scale, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_rotation(self : World, id : Int32, rotation : Vec3) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if !rotation.valid() {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, rotation, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_material(
  self : World,
  id : Int32,
  metallic : Int32,
  roughness : Int32,
  emissive : Int32,
  pattern : Int32,
  pattern_scale : Int32,
  clearcoat : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if metallic < 0 ||
    metallic > ONE ||
    roughness < 0 ||
    roughness > ONE ||
    emissive < 0 ||
    emissive > 4 * ONE ||
    pattern < PATTERN_SOLID ||
    pattern > PATTERN_GRID ||
    pattern_scale <= 0 ||
    pattern_scale > 16 * ONE ||
    clearcoat < 0 ||
    clearcoat > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{
    ..entity,
    metallic,
    roughness,
    emissive,
    pattern,
    pattern_scale,
    clearcoat,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_color(self : World, id : Int32, color : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, color: color & 0xFFFFFF, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_texture(
  self : World,
  id : Int32,
  texture_id : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if texture_id < 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_normal_texture(
  self : World,
  id : Int32,
  texture_id : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if texture_id < 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, normal_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_roughness_texture(
  self : World,
  id : Int32,
  texture_id : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if texture_id < 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, roughness_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_emissive_texture(
  self : World,
  id : Int32,
  texture_id : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if texture_id < 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, emissive_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_metallic_texture(
  self : World,
  id : Int32,
  texture_id : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if texture_id < 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, metallic_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_opacity(self : World, id : Int32, opacity : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if opacity < 0 || opacity > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, opacity, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_transmission(
  self : World,
  id : Int32,
  transmission : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if transmission < 0 || transmission > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, transmission, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_absorption(
  self : World,
  id : Int32,
  absorption : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if absorption < 0 || absorption > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, absorption, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_parent(self : World, id : Int32, parent_id : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 || (parent_id != 0 && self.find_index(parent_id) < 0) {
    return self.fail(ERR_NOT_FOUND)
  }
  if parent_id == id {
    return self.fail(ERR_INVALID_VALUE)
  }
  let mut ancestor = parent_id
  for _ in 0..<MAX_ENTITIES {
    if ancestor == id {
      return self.fail(ERR_INVALID_VALUE)
    }
    if ancestor == 0 {
      break
    }
    let ancestor_index = self.find_index(ancestor)
    if ancestor_index < 0 {
      return self.fail(ERR_NOT_FOUND)
    }
    ancestor = self.entities[ancestor_index].parent_id
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, parent_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::delete_entity(self : World, id : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if self.entities.any(fn(entity : Entity) -> Bool {
      entity.alive && entity.parent_id == id
    }) {
    return self.fail(ERR_BUSY)
  }
  self.entities[index] = Entity::empty()
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_uv_transform(
  self : World,
  id : Int32,
  scale_x : Int32,
  scale_y : Int32,
  offset_x : Int32,
  offset_y : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if scale_x <= 0 ||
    scale_x > 16 * ONE ||
    scale_y <= 0 ||
    scale_y > 16 * ONE ||
    offset_x < -16 * ONE ||
    offset_x > 16 * ONE ||
    offset_y < -16 * ONE ||
    offset_y > 16 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{
    ..entity,
    uv_scale_x: scale_x,
    uv_scale_y: scale_y,
    uv_offset_x: offset_x,
    uv_offset_y: offset_y,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_camera(self : World, position : Vec3, target : Vec3) -> Int32 {
  if !position.valid() ||
    !target.valid() ||
    position.sub(target).length_squared() == 0 {
    return self.fail(ERR_CAMERA)
  }
  self.camera = Camera::{ position, target, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_light(self : World, position : Vec3, color : Int32) -> Int32 {
  if !position.valid() {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.light_position = position
  self.light_color = color & 0xFFFFFF
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_environment(
  self : World,
  exposure : Int32,
  ambient_color : Int32,
  ambient_intensity : Int32,
  ao_strength : Int32,
  ao_radius : Int32,
  bloom_strength : Int32,
  bloom_threshold : Int32,
  grade_saturation : Int32,
  grade_contrast : Int32,
  grade_vignette : Int32,
  grade_lift : Int32,
  grade_gamma : Int32,
  grade_gain : Int32,
  grade_tone : Int32,
) -> Int32 {
  if exposure < ONE / 4 ||
    exposure > 4 * ONE ||
    ambient_intensity < 0 ||
    ambient_intensity > 2 * ONE ||
    ao_strength < 0 ||
    ao_strength > ONE ||
    ao_radius < 0 ||
    ao_radius > 4 * ONE ||
    bloom_strength < 0 ||
    bloom_strength > ONE ||
    bloom_threshold < 0 ||
    bloom_threshold > 4 * ONE ||
    grade_saturation < 0 ||
    grade_saturation > 2 * ONE ||
    grade_contrast < 0 ||
    grade_contrast > 2 * ONE ||
    grade_vignette < 0 ||
    grade_vignette > ONE ||
    grade_lift < -ONE / 2 ||
    grade_lift > ONE / 2 ||
    grade_gamma < ONE / 4 ||
    grade_gamma > 4 * ONE ||
    grade_gain < 0 ||
    grade_gain > 2 * ONE ||
    grade_tone < 0 ||
    grade_tone > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.exposure = exposure
  self.ambient_color = ambient_color & 0xFFFFFF
  self.ambient_intensity = ambient_intensity
  self.ao_strength = ao_strength
  self.ao_radius = ao_radius
  self.bloom_strength = bloom_strength
  self.bloom_threshold = bloom_threshold
  self.grade_saturation = grade_saturation
  self.grade_contrast = grade_contrast
  self.grade_vignette = grade_vignette
  self.grade_lift = grade_lift
  self.grade_gamma = grade_gamma
  self.grade_gain = grade_gain
  self.grade_tone = grade_tone
  self.succeed()
  ERR_NONE
}

///|
fn hash_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn hash_vec(hash : UInt64, value : Vec3) -> UInt64 {
  hash_u64(
    hash_u64(
      hash_u64(hash, value.x.reinterpret_as_uint().to_uint64()),
      value.y.reinterpret_as_uint().to_uint64(),
    ),
    value.z.reinterpret_as_uint().to_uint64(),
  )
}

///|
pub fn World::state_hash(self : World) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_u64(hash, self.seed.to_uint64())
  hash = hash_u64(hash, self.sequence.reinterpret_as_uint().to_uint64())
  hash = hash_vec(hash, self.camera.position)
  hash = hash_vec(hash, self.camera.target)
  hash = hash_vec(hash, self.light_position)
  hash = hash_u64(hash, self.light_color.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.exposure.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.ambient_color.reinterpret_as_uint().to_uint64())
  hash = hash_u64(
    hash,
    self.ambient_intensity.reinterpret_as_uint().to_uint64(),
  )
  hash = hash_u64(hash, self.ao_strength.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.ao_radius.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.bloom_strength.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.bloom_threshold.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_saturation.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_contrast.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_vignette.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_lift.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_gamma.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_gain.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.grade_tone.reinterpret_as_uint().to_uint64())
  for entity in self.entities {
    if entity.alive {
      hash = hash_u64(hash, entity.id.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.shape.reinterpret_as_uint().to_uint64())
      hash = hash_vec(hash, entity.position)
      hash = hash_vec(hash, entity.scale)
      hash = hash_vec(hash, entity.rotation)
      hash = hash_u64(hash, entity.color.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.metallic.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.roughness.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.emissive.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.opacity.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.transmission.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(hash, entity.absorption.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.pattern.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.pattern_scale.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(hash, entity.clearcoat.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.mesh_id.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.texture_id.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.normal_texture_id.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(
        hash,
        entity.roughness_texture_id.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(
        hash,
        entity.emissive_texture_id.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(
        hash,
        entity.metallic_texture_id.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(hash, entity.parent_id.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.uv_scale_x.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.uv_scale_y.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.uv_offset_x.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(
        hash,
        entity.uv_offset_y.reinterpret_as_uint().to_uint64(),
      )
    }
  }
  hash
}

///|
test "static world is deterministic and copyable" {
  let world = World::new()
  world.reset(7U)
  let id = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  assert_eq(id, 1)
  let _ = world.move_entity(id, Vec3::{ x: 2 * ONE, y: ONE, z: 0, })
  let hash = world.state_hash()
  let copy = world.copy()
  assert_eq(copy.state_hash(), hash)
  assert_eq(copy.entity_count(), 1)
}

///|
test "world rejects invalid mutations" {
  let world = World::new()
  assert_eq(world.move_entity(99, Vec3::zero()), ERR_NOT_FOUND)
  assert_eq(world.entity_count(), 0)
}
