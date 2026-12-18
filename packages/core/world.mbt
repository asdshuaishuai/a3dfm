///|
pub const MAX_ENTITIES : Int32 = ENTITY_CAPACITY_TIER_4

///|
// the entity budgets a world can be given, smallest first. A world starts at
// the first and is raised by its author. MAX_ENTITIES is the largest, the most
// any world holds: it bounds what a command may ask for and is the size the
// linear memory is laid out for, and nothing loops to it
pub const ENTITY_CAPACITY_DEFAULT : Int32 = 64

///|
pub const ENTITY_CAPACITY_TIER_2 : Int32 = 256

///|
pub const ENTITY_CAPACITY_TIER_3 : Int32 = 1024

///|
pub const ENTITY_CAPACITY_TIER_4 : Int32 = 4096

///|
// the smallest budget that holds `count` entities, 0 when none does
pub fn entity_tier(count : Int32) -> Int32 {
  if count < 1 {
    0
  } else if count <= ENTITY_CAPACITY_DEFAULT {
    ENTITY_CAPACITY_DEFAULT
  } else if count <= ENTITY_CAPACITY_TIER_2 {
    ENTITY_CAPACITY_TIER_2
  } else if count <= ENTITY_CAPACITY_TIER_3 {
    ENTITY_CAPACITY_TIER_3
  } else if count <= ENTITY_CAPACITY_TIER_4 {
    ENTITY_CAPACITY_TIER_4
  } else {
    0
  }
}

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
pub const PATTERN_SLOPE : Int32 = 3

///|
pub const CAMERA_FOCAL : Int32 = 88_474

///|
pub const CAMERA_FOCAL_MIN : Int32 = ONE / 4

///|
pub const CAMERA_FOCAL_MAX : Int32 = 12 * ONE

///|
pub const IOR_MIN : Int32 = ONE

///|
pub const IOR_MAX : Int32 = ONE * 5 / 2

///|
pub const IOR_DEFAULT : Int32 = ONE + ONE / 2

///|
pub struct Camera {
  position : Vec3L
  target : Vec3L
  focal : Int32
}

///|
pub fn Camera::focal(self : Camera) -> Int32 {
  self.focal
}

///|
pub struct Entity {
  id : Int32
  alive : Bool
  shape : Int32
  position : Vec3L
  scale : Vec3
  rotation : Vec3
  color : Int32
  metallic : Int32
  roughness : Int32
  emissive : Int32
  opacity : Int32
  transmission : Int32
  ior : Int32
  specular : Int32
  opacity_mode : Int32
  ao_texture_id : Int32
  height_texture_id : Int32
  height_scale : Int32
  scatter : Int32
  shell_edge : Int32
  shell_rim : Int32
  line_width : Int32
  shading : Int32
  toon_softness : Int32
  outline_width : Int32
  outline_color : Int32
  anisotropy : Int32
  anisotropy_rotation : Int32
  light_ramp_texture_id : Int32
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
    position: Vec3L::zero(),
    scale: Vec3::{ x: ONE, y: ONE, z: ONE, },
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
}

///|
pub struct World {
  mut entities : FixedArray[Entity]
  // the entity budget: one of the four tiers, and the size of the eight
  // per-slot tables. No word of any hash names it
  mut capacity : Int32
  // the asset budget: the author's declaration of the mesh, texture, bone and
  // track limits this scene is built for. An evaluation and validation
  // parameter, never a word of any hash
  mut asset_budget : Int32
  // one past the last slot that holds an alive entity. Every pass over the
  // alive entities of a world counts to it and not to the capacity, so a
  // world with a large budget and few entities spends what a small one does
  mut used : Int32
  mut next_id : Int32
  // from an entity's id to its slot: an index and not state (entity_index.mbt)
  mut index : FixedArray[Int64]
  mut seed : UInt32
  mut sequence : Int32
  mut camera : Camera
  mut light_position : Vec3L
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
  mut sky_strength : Int32
  mut shadow_softness : Int32
  mut ssr_strength : Int32
  mut ambient_model : Int32
  mut lamp_shadows : Int32
  mut sky_background : Int32
  mut haze : Int32
  mut haze_distance : Int32
  mut star_field : Int32
  mut aperture : Int32
  mut focus : Int32
  mut auto_exposure : Int32
  // 0: texture bytes and hex colours are read as a pure gamma of 2.2, as they
  // always were; 1: as sRGB, the piecewise curve
  mut colour_space : Int32
  // 0: the BRDF as it always was; 1: the energy-conserving model, whose
  // split-sum table rides in the frame texture the sky table does
  mut brdf_model : Int32
  mut last_spawned : Int32
  mut last_error : Int32
  mut query_id : Int32
  mut tracks : FixedArray[Track]
  // the hash of the tracks, kept from the last time they were read after one
  // was set or cleared: a snapshot is hashed every tick and the keys never
  // change in between
  mut temporal : UInt64
  mut temporal_valid : Bool
  mut emitters : FixedArray[Emitter]
  mut colliders : FixedArray[Collider]
  mut lamps : FixedArray[Lamp]
  mut scatters : FixedArray[Scatter]
  mut space_time : SpaceTime
  mut celestial : Celestial
  mut launch : FixedArray[Vec3L]
  mut launch_turn : FixedArray[Vec3]
  mut launch_size : FixedArray[Vec3]
  // the origin of the frame the 32-bit integer math runs in: an evaluation
  // parameter and not state, because an integer translation changes no result
  mut anchor : Vec3L
  // the origin of the frame the derived quantities are written in (matrices,
  // picking, the findings): the emitter sets it to the render origin before
  // it evaluates them; zero is the frame of every scene near home
  mut launch_state : FixedArray[Int32]
  mut sim_state : ParticleSimState?
}

///|
pub fn World::new() -> World {
  World::{
    entities: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Entity::empty()),
    tracks: FixedArray::make(MAX_TRACKS, Track::empty()),
    temporal: 0UL,
    temporal_valid: false,
    emitters: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Emitter::empty()),
    colliders: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Collider::empty()),
    lamps: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Lamp::empty()),
    scatters: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Scatter::empty()),
    space_time: SpaceTime::empty(),
    celestial: Celestial::empty(),
    launch: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3L::zero()),
    launch_turn: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3::zero()),
    launch_size: FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3::zero()),
    anchor: Vec3L::zero(),
    launch_state: FixedArray::make(ENTITY_CAPACITY_DEFAULT, 0),
    sim_state: None,
    capacity: ENTITY_CAPACITY_DEFAULT,
    asset_budget: BUDGET_DEFAULT,
    used: 0,
    next_id: 1,
    index: FixedArray::make(index_size(ENTITY_CAPACITY_DEFAULT), 0L),
    seed: 0U,
    sequence: 0,
    camera: Camera::{
      position: Vec3L::{
        x: (6 * ONE).to_int64(),
        y: (4 * ONE).to_int64(),
        z: (8 * ONE).to_int64(),
      },
      target: Vec3L::zero(),
      focal: CAMERA_FOCAL,
    },
    light_position: Vec3L::{
      x: (-4 * ONE).to_int64(),
      y: (8 * ONE).to_int64(),
      z: (5 * ONE).to_int64(),
    },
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
    sky_strength: 0,
    shadow_softness: 0,
    ssr_strength: 0,
    ambient_model: 0,
    lamp_shadows: 0,
    sky_background: 0,
    haze: 0,
    haze_distance: 10 * ONE,
    star_field: 0,
    aperture: 0,
    focus: ONE,
    auto_exposure: 0,
    colour_space: 0,
    brdf_model: 0,
    last_spawned: 0,
    last_error: ERR_NONE,
    query_id: 0,
  }
}

///|
pub fn World::reset(self : World, seed : UInt32) -> Unit {
  self.entities = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Entity::empty())
  self.capacity = ENTITY_CAPACITY_DEFAULT
  self.asset_budget = BUDGET_DEFAULT
  self.used = 0
  self.next_id = 1
  self.index = FixedArray::make(index_size(ENTITY_CAPACITY_DEFAULT), 0L)
  self.seed = seed
  self.sequence = 0
  self.anchor = Vec3L::zero()
  self.camera = Camera::{
    position: Vec3L::{
      x: (6 * ONE).to_int64(),
      y: (4 * ONE).to_int64(),
      z: (8 * ONE).to_int64(),
    },
    target: Vec3L::zero(),
    focal: CAMERA_FOCAL,
  }
  self.light_position = Vec3L::{
    x: (-4 * ONE).to_int64(),
    y: (8 * ONE).to_int64(),
    z: (5 * ONE).to_int64(),
  }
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
  self.sky_strength = 0
  self.shadow_softness = 0
  self.ssr_strength = 0
  self.ambient_model = 0
  self.lamp_shadows = 0
  self.sky_background = 0
  self.haze = 0
  self.haze_distance = 10 * ONE
  self.star_field = 0
  self.aperture = 0
  self.focus = ONE
  self.auto_exposure = 0
  self.colour_space = 0
  self.brdf_model = 0
  self.last_spawned = 0
  self.last_error = ERR_NONE
  self.query_id = 0
  self.tracks = FixedArray::make(MAX_TRACKS, Track::empty())
  self.temporal_valid = false
  self.emitters = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Emitter::empty())
  self.colliders = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Collider::empty())
  self.lamps = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Lamp::empty())
  self.scatters = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Scatter::empty())
  self.space_time = SpaceTime::empty()
  self.celestial = Celestial::empty()
  self.launch = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3L::zero())
  self.launch_turn = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3::zero())
  self.launch_size = FixedArray::make(ENTITY_CAPACITY_DEFAULT, Vec3::zero())
  self.launch_state = FixedArray::make(ENTITY_CAPACITY_DEFAULT, 0)
  self.sim_state = None
}

///|
pub fn World::capacity(self : World) -> Int32 {
  self.capacity
}

///|
// one past the last slot that holds an alive entity: kept as entities come
// and go, the same as the scan below says
pub fn World::used(self : World) -> Int32 {
  self.used
}

///|
// one past the last slot that holds an alive entity: every alive entity of
// the world sits in a slot below it
pub fn World::used_slots(self : World) -> Int32 {
  let mut used = 0
  for index in 0..<self.capacity {
    if self.entities[index].alive {
      used = index + 1
    }
  }
  used
}

///|
fn[T] resized(source : FixedArray[T], size : Int32, blank : T) -> FixedArray[T] {
  let target = FixedArray::make(size, blank)
  let shared = if source.length() < size { source.length() } else { size }
  for i in 0..<shared {
    target[i] = source[i]
  }
  target
}

///|
// gives the world the smallest budget that holds `count` entities, as long
// as everything alive still fits in it: -5 when no tier holds `count`, or
// when a smaller one would cut off a slot that holds an alive entity (the
// slots are kept, so what matters is the last one in use and not how many
// are). The eight per-slot tables are carried into tables of the new size,
// slot for slot. Nothing derived from the slots survives a resize:
// the particle simulation starts again from its own tick 0
pub fn World::set_capacity(self : World, count : Int32) -> Int32 {
  let tier = entity_tier(count)
  if tier == 0 {
    return self.fail(ERR_INVALID_VALUE)
  }
  if tier == self.capacity {
    self.succeed()
    return ERR_NONE
  }
  if self.used > tier {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.entities = resized(self.entities, tier, Entity::empty())
  self.emitters = resized(self.emitters, tier, Emitter::empty())
  self.colliders = resized(self.colliders, tier, Collider::empty())
  self.lamps = resized(self.lamps, tier, Lamp::empty())
  self.scatters = resized(self.scatters, tier, Scatter::empty())
  self.launch = resized(self.launch, tier, Vec3L::zero())
  self.launch_turn = resized(self.launch_turn, tier, Vec3::zero())
  self.launch_size = resized(self.launch_size, tier, Vec3::zero())
  self.launch_state = resized(self.launch_state, tier, 0)
  self.capacity = tier
  self.index_rebuild()
  self.sim_state = None
  self.succeed()
  ERR_NONE
}

///|
pub fn World::copy(self : World) -> World {
  let entities = FixedArray::make(self.capacity, Entity::empty())
  for i in 0..<self.used {
    entities[i] = self.entities[i]
  }
  let index = self.index.copy()
  let tracks = FixedArray::make(MAX_TRACKS, Track::empty())
  for i in 0..<MAX_TRACKS {
    tracks[i] = self.tracks[i]
  }
  let emitters = FixedArray::make(self.capacity, Emitter::empty())
  for i in 0..<self.used {
    emitters[i] = self.emitters[i]
  }
  let colliders = FixedArray::make(self.capacity, Collider::empty())
  for i in 0..<self.used {
    colliders[i] = self.colliders[i]
  }
  let lamps = FixedArray::make(self.capacity, Lamp::empty())
  for i in 0..<self.used {
    lamps[i] = self.lamps[i]
  }
  let scatters = FixedArray::make(self.capacity, Scatter::empty())
  for i in 0..<self.used {
    scatters[i] = self.scatters[i]
  }
  let launch = FixedArray::make(self.capacity, Vec3L::zero())
  let launch_turn = FixedArray::make(self.capacity, Vec3::zero())
  let launch_size = FixedArray::make(self.capacity, Vec3::zero())
  for i in 0..<self.used {
    launch[i] = self.launch[i]
    launch_turn[i] = self.launch_turn[i]
    launch_size[i] = self.launch_size[i]
  }
  let launch_state = FixedArray::make(self.capacity, 0)
  for i in 0..<self.used {
    launch_state[i] = self.launch_state[i]
  }
  World::{
    entities,
    capacity: self.capacity,
    asset_budget: self.asset_budget,
    used: self.used,
    tracks,
    temporal: self.temporal,
    temporal_valid: self.temporal_valid,
    emitters,
    colliders,
    lamps,
    scatters,
    space_time: self.space_time,
    celestial: self.celestial,
    launch,
    launch_turn,
    launch_size,
    launch_state,
    sim_state: None,
    anchor: self.anchor,
    next_id: self.next_id,
    index,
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
    sky_strength: self.sky_strength,
    shadow_softness: self.shadow_softness,
    ssr_strength: self.ssr_strength,
    ambient_model: self.ambient_model,
    lamp_shadows: self.lamp_shadows,
    sky_background: self.sky_background,
    haze: self.haze,
    haze_distance: self.haze_distance,
    star_field: self.star_field,
    aperture: self.aperture,
    focus: self.focus,
    auto_exposure: self.auto_exposure,
    colour_space: self.colour_space,
    brdf_model: self.brdf_model,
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
pub fn Camera::position(self : Camera) -> Vec3L {
  self.position
}

///|
pub fn Camera::target(self : Camera) -> Vec3L {
  self.target
}

///|
// the anchor of the frame the 32-bit integer math runs in
pub fn World::anchor(self : World) -> Vec3L {
  self.anchor
}

///|
// whether a place lies inside the box the 32-bit frame covers around an origin
fn anchor_inside(place : Vec3L, origin : Vec3L) -> Bool {
  let limit = MAX_COORD.to_int64()
  track_abs(place.x - origin.x) <= limit &&
  track_abs(place.y - origin.y) <= limit &&
  track_abs(place.z - origin.z) <= limit
}

///|
// whether an entity is written in the anchor frame: it emits, it collides, or
// a field diffuses what it emits
pub fn World::needs_anchor(self : World, index : Int32) -> Bool {
  self.emitters[index].alive ||
  self.colliders[index].alive ||
  (
    self.scatters[index].alive() &&
    self.scatters[index].source() == SCATTER_SOURCE_EMITTER
  )
}

///|
// whether an entity and every place its position tracks can take it to lie
// inside the box around an origin of the 32-bit frame
pub fn World::near_anchor_from(
  self : World,
  index : Int32,
  origin : Vec3L,
) -> Bool {
  if !anchor_inside(self.entities[index].position(), origin) {
    return false
  }
  let id = self.entities[index].id()
  for track in self.tracks {
    if track.alive &&
      track.target == id &&
      !track_near_anchor(self, track, index, origin) {
      return false
    }
  }
  true
}

///|
pub fn World::near_anchor(self : World, index : Int32) -> Bool {
  self.near_anchor_from(index, self.anchor)
}

///|
// whether a box around an origin covers everything that is written in the
// frame of the anchor, so the anchor may stand there
pub fn World::anchor_reaches(self : World, origin : Vec3L) -> Bool {
  for index in 0..<self.used {
    if self.entities[index].alive() &&
      self.needs_anchor(index) &&
      !self.near_anchor_from(index, origin) {
      return false
    }
  }
  true
}

///|
// the anchor of the 32-bit frame: a world place that has to cover, with its
// box, everything written in that frame. It is an evaluation parameter, not a
// revision of the scene: it adds no word to any hash and does not advance the
// sequence, so moving it leaves every hash as it was
pub fn World::set_anchor(self : World, anchor : Vec3L) -> Int32 {
  if !anchor.valid() || !self.anchor_reaches(anchor) {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.anchor = anchor
  self.last_error = ERR_NONE
  ERR_NONE
}

///|
// a world axis snapped to the unit grid, halfway rounding up: the shift floors,
// so a negative axis lands on the grid line below it as a positive one does
fn snap_axis(value : Int64) -> Int64 {
  (value + 32_768L) >> 16 << 16
}

///|
// the render origin of a frame: while the camera stays inside the box the
// world origin covers, that origin; past it, the camera's position snapped to
// the unit grid. A function of the camera alone, so the same tick gives the
// same plan however it was reached, and the grid keeps the instance buffers
// of a slow camera from being rewritten every frame
pub fn World::render_origin(self : World) -> Vec3L {
  let at = self.camera.position
  let low = -MAX_COORD.to_int64()
  let high = MAX_COORD.to_int64()
  if at.x >= low &&
    at.x <= high &&
    at.y >= low &&
    at.y <= high &&
    at.z >= low &&
    at.z <= high {
    return Vec3L::zero()
  }
  Vec3L::{ x: snap_axis(at.x), y: snap_axis(at.y), z: snap_axis(at.z), }
}

///|
// a position in the render frame: the world position less the render origin,
// taken in an Int64 and only then narrowed, so a scene keeps its precision
// wherever in the world it stands
pub fn World::framed(self : World, position : Vec3L) -> Vec3 {
  position.offset(self.render_origin())
}

///|
pub fn World::entity_framed(self : World, index : Int32) -> Vec3 {
  self.framed(self.entities[index].position)
}

///|
pub fn World::camera_position_framed(self : World) -> Vec3 {
  self.framed(self.camera.position)
}

///|
pub fn World::camera_target_framed(self : World) -> Vec3 {
  self.framed(self.camera.target)
}

///|
pub fn World::light_position_framed(self : World) -> Vec3 {
  self.framed(self.light_position)
}

///|
// a world position in the anchor frame: exact while it is inside the 32-bit
// frame, held at its ends when it is farther
pub fn World::anchored(self : World, position : Vec3L) -> Vec3 {
  position.offset(self.anchor)
}

///|
// a position of the anchor frame back in the world frame
pub fn World::placed(self : World, position : Vec3) -> Vec3L {
  self.anchor.plus(position)
}

///|
pub fn World::entity_anchored(self : World, index : Int32) -> Vec3 {
  self.anchored(self.entities[index].position)
}

///|
pub fn World::camera_position_anchored(self : World) -> Vec3 {
  self.anchored(self.camera.position)
}

///|
pub fn World::camera_target_anchored(self : World) -> Vec3 {
  self.anchored(self.camera.target)
}

///|
pub fn World::light_position_anchored(self : World) -> Vec3 {
  self.anchored(self.light_position)
}

///|
pub fn World::light_position(self : World) -> Vec3L {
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
pub fn World::sky_strength(self : World) -> Int32 {
  self.sky_strength
}

///|
pub fn World::shadow_softness(self : World) -> Int32 {
  self.shadow_softness
}

///|
pub fn World::ssr_strength(self : World) -> Int32 {
  self.ssr_strength
}

///|
pub fn World::ambient_model(self : World) -> Int32 {
  self.ambient_model
}

///|
pub fn World::lamp_shadows(self : World) -> Int32 {
  self.lamp_shadows
}

///|
pub fn World::sky_background(self : World) -> Int32 {
  self.sky_background
}

///|
pub fn World::haze(self : World) -> Int32 {
  self.haze
}

///|
pub fn World::haze_distance(self : World) -> Int32 {
  self.haze_distance
}

///|
pub fn World::star_field(self : World) -> Int32 {
  self.star_field
}

///|
pub fn World::aperture(self : World) -> Int32 {
  self.aperture
}

///|
pub fn World::focus(self : World) -> Int32 {
  self.focus
}

///|
pub fn World::auto_exposure(self : World) -> Int32 {
  self.auto_exposure
}

///|
pub fn World::colour_space(self : World) -> Int32 {
  self.colour_space
}

///|
pub fn World::brdf_model(self : World) -> Int32 {
  self.brdf_model
}

///|
pub fn World::query_id(self : World) -> Int32 {
  self.query_id
}

///|
pub fn World::note_query(self : World, id : Int32) -> Unit {
  self.query_id = id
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
pub fn Entity::position(self : Entity) -> Vec3L {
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
pub fn Entity::ior(self : Entity) -> Int32 {
  self.ior
}

///|
pub fn Entity::specular(self : Entity) -> Int32 {
  self.specular
}

///|
pub fn Entity::opacity_mode(self : Entity) -> Int32 {
  self.opacity_mode
}

///|
pub fn Entity::ao_texture_id(self : Entity) -> Int32 {
  self.ao_texture_id
}

///|
pub fn Entity::height_texture_id(self : Entity) -> Int32 {
  self.height_texture_id
}

///|
pub fn Entity::height_scale(self : Entity) -> Int32 {
  self.height_scale
}

///|
pub fn Entity::scatter(self : Entity) -> Int32 {
  self.scatter
}

///|
pub fn Entity::shell_edge(self : Entity) -> Int32 {
  self.shell_edge
}

///|
pub fn Entity::shell_rim(self : Entity) -> Int32 {
  self.shell_rim
}

///|
pub fn Entity::line_width(self : Entity) -> Int32 {
  self.line_width
}

///|
pub fn Entity::shading(self : Entity) -> Int32 {
  self.shading
}

///|
pub fn Entity::toon_softness(self : Entity) -> Int32 {
  self.toon_softness
}

///|
pub fn Entity::outline_width(self : Entity) -> Int32 {
  self.outline_width
}

///|
pub fn Entity::outline_color(self : Entity) -> Int32 {
  self.outline_color
}

///|
pub fn Entity::anisotropy(self : Entity) -> Int32 {
  self.anisotropy
}

///|
pub fn Entity::anisotropy_rotation(self : Entity) -> Int32 {
  self.anisotropy_rotation
}

///|
pub fn Entity::light_ramp_texture_id(self : Entity) -> Int32 {
  self.light_ramp_texture_id
}

///|
pub const SHADING_PBR : Int32 = 0

///|
pub const SHADING_TOON : Int32 = 1

///|
pub const OPACITY_AUTO : Int32 = 0

///|
pub const OPACITY_OPAQUE : Int32 = 1

///|
pub const OPACITY_CUTOUT : Int32 = 2

///|
pub const OPACITY_ADDITIVE : Int32 = 3

///|
// not drawn at all: a pose that carries tracks, children, a lamp or a collider
pub const OPACITY_HIDDEN : Int32 = 4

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
pub fn World::index_of(self : World, id : Int32) -> Int32 {
  self.find_index(id)
}

///|
fn World::find_index(self : World, id : Int32) -> Int32 {
  if id > 0 {
    let mask = self.index.length() - 1
    let mut at = self.index_home(id)
    while self.index[at] != 0L {
      if index_id(self.index[at]) == id {
        let slot = index_slot(self.index[at])
        if slot < self.used &&
          self.entities[slot].alive &&
          self.entities[slot].id == id {
          return slot
        }
        break
      }
      at = (at + 1) & mask
    }
  }
  for i in 0..<self.used {
    let entity = self.entities[i]
    if entity.alive && entity.id == id {
      return i
    }
  }
  -1
}

///|
fn World::free_index(self : World) -> Int32 {
  for i in 0..<self.used {
    if !self.entities[i].alive {
      return i
    }
  }
  // every slot below the last alive one is taken: the one past them is the
  // first free one when the table has it
  if self.used < self.capacity {
    self.used
  } else {
    -1
  }
}

///|
fn valid_color(color : Int32) -> Bool {
  color >= 0 && color <= 0xFFFFFF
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
    SHAPE_ORB => 1280
    SHAPE_TORUS => 768
    SHAPE_CYLINDER => 128
    _ => 12
  }
}

///|
// placed in the anchor frame, the one every 32-bit quantity is written in
pub fn World::spawn(
  self : World,
  shape : Int32,
  position : Vec3,
  scale : Vec3,
  rotation : Vec3,
  color : Int32,
) -> Int32 {
  self.spawn_at(shape, self.placed(position), scale, rotation, color)
}

///|
// placed at a world position
pub fn World::spawn_at(
  self : World,
  shape : Int32,
  position : Vec3L,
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
  if !position.valid() ||
    !valid_scale(scale) ||
    !rotation.valid() ||
    !valid_color(color) {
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
  if index >= self.used {
    self.used = index + 1
  }
  self.index_put(id, index)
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
  self.spawn_mesh_at(mesh_id, self.placed(position), scale, rotation, color)
}

///|
pub fn World::spawn_mesh_at(
  self : World,
  mesh_id : Int32,
  position : Vec3L,
  scale : Vec3,
  rotation : Vec3,
  color : Int32,
) -> Int32 {
  if mesh_id < 1 ||
    !position.valid() ||
    !valid_scale(scale) ||
    !rotation.valid() ||
    !valid_color(color) {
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
  if index >= self.used {
    self.used = index + 1
  }
  self.index_put(id, index)
  self.last_spawned = id
  self.succeed()
  id
}

///|
pub fn World::move_entity(self : World, id : Int32, position : Vec3) -> Int32 {
  self.move_entity_at(id, self.placed(position))
}

///|
pub fn World::move_entity_at(
  self : World,
  id : Int32,
  position : Vec3L,
) -> Int32 {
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
  scatter~ : Int32 = 0,
  shading~ : Int32 = SHADING_PBR,
  toon_softness~ : Int32 = 0,
  anisotropy~ : Int32 = 0,
  anisotropy_rotation~ : Int32 = 0,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if scatter < 0 ||
    scatter > ONE ||
    toon_softness < 0 ||
    toon_softness > ONE ||
    anisotropy < 0 ||
    anisotropy > ONE ||
    anisotropy_rotation < -205_887 ||
    anisotropy_rotation > 205_887 {
    return self.fail(ERR_INVALID_VALUE)
  }
  if metallic < 0 ||
    metallic > ONE ||
    roughness < 0 ||
    roughness > ONE ||
    emissive < 0 ||
    emissive > 4 * ONE ||
    pattern < PATTERN_SOLID ||
    pattern > PATTERN_SLOPE ||
    pattern_scale <= 0 ||
    pattern_scale > 16 * ONE ||
    clearcoat < 0 ||
    clearcoat > ONE ||
    shading < SHADING_PBR ||
    shading > SHADING_TOON {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  let softness = if shading == SHADING_TOON { toon_softness } else { 0 }
  self.entities[index] = Entity::{
    ..entity,
    metallic,
    roughness,
    emissive,
    pattern,
    pattern_scale,
    clearcoat,
    scatter,
    shading,
    toon_softness: softness,
    anisotropy,
    anisotropy_rotation: if anisotropy > 0 {
      anisotropy_rotation
    } else {
      0
    },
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
  if !valid_color(color) {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, color, }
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
pub fn World::set_specular(self : World, id : Int32, specular : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if specular < 0 || specular > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, specular, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_ior(self : World, id : Int32, ior : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if ior < IOR_MIN || ior > IOR_MAX {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, ior, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_opacity_mode(self : World, id : Int32, mode : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if mode < OPACITY_AUTO || mode > OPACITY_HIDDEN {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, opacity_mode: mode, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_ao_texture(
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
  self.entities[index] = Entity::{ ..entity, ao_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_height_texture(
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
  self.entities[index] = Entity::{ ..entity, height_texture_id: texture_id, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_light_ramp(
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
  self.entities[index] = Entity::{
    ..entity,
    light_ramp_texture_id: texture_id,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_height_scale(
  self : World,
  id : Int32,
  scale : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if scale < 0 || scale > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, height_scale: scale, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_shell(
  self : World,
  id : Int32,
  edge : Int32,
  rim : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if edge < 0 || edge > 8 * ONE || rim < 0 || rim > 8 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, shell_edge: edge, shell_rim: rim, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_line_width(self : World, id : Int32, width : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if width < ONE / 2 || width > 32 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{ ..entity, line_width: width, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_outline(
  self : World,
  id : Int32,
  width : Int32,
  color : Int32,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if width < 0 || width > 32 * ONE || !valid_color(color) {
    return self.fail(ERR_INVALID_VALUE)
  }
  let entity = self.entities[index]
  self.entities[index] = Entity::{
    ..entity,
    outline_width: width,
    outline_color: if width > 0 {
      color
    } else {
      0
    },
  }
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
  for _ in 0..<self.capacity {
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
  if self.tracks.any(fn(track : Track) -> Bool {
      track.alive && track.target == id
    }) {
    return self.fail(ERR_BUSY)
  }
  if self.emitters[index].alive ||
    self.colliders[index].alive ||
    self.lamps[index].alive ||
    self.scatters[index].alive ||
    (self.space_time.alive && self.space_time.id == id) ||
    (self.celestial.alive && self.celestial.id == id) {
    return self.fail(ERR_BUSY)
  }
  self.entities[index] = Entity::empty()
  self.index_forget(id)
  // the range ends at the last slot still alive
  while self.used > 0 && !self.entities[self.used - 1].alive {
    self.used -= 1
  }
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
  self.set_camera_at(self.placed(position), self.placed(target))
}

///|
pub fn World::set_camera_at(
  self : World,
  position : Vec3L,
  target : Vec3L,
) -> Int32 {
  let apart = position.sub(target)
  if !position.valid() ||
    !target.valid() ||
    (apart.x == 0L && apart.y == 0L && apart.z == 0L) {
    return self.fail(ERR_CAMERA)
  }
  self.camera = Camera::{ position, target, focal: self.camera.focal, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_camera_focal(
  self : World,
  position : Vec3,
  target : Vec3,
  focal : Int32,
) -> Int32 {
  self.set_camera_focal_at(self.placed(position), self.placed(target), focal)
}

///|
pub fn World::set_camera_focal_at(
  self : World,
  position : Vec3L,
  target : Vec3L,
  focal : Int32,
) -> Int32 {
  let apart = position.sub(target)
  if focal < CAMERA_FOCAL_MIN || focal > CAMERA_FOCAL_MAX {
    return self.fail(ERR_INVALID_VALUE)
  }
  if !position.valid() ||
    !target.valid() ||
    (apart.x == 0L && apart.y == 0L && apart.z == 0L) {
    return self.fail(ERR_CAMERA)
  }
  self.camera = Camera::{ position, target, focal, }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::set_light(self : World, position : Vec3, color : Int32) -> Int32 {
  self.set_light_at(self.placed(position), color)
}

///|
pub fn World::set_light_at(
  self : World,
  position : Vec3L,
  color : Int32,
) -> Int32 {
  if !position.valid() || !valid_color(color) {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.light_position = position
  self.light_color = color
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
  sky_strength : Int32,
  shadow_softness : Int32,
  ssr_strength : Int32,
  ambient_model : Int32,
  lamp_shadows : Int32,
  sky_background : Int32,
  haze~ : Int32 = 0,
  haze_distance~ : Int32 = 10 * ONE,
  star_field~ : Int32 = 0,
  aperture~ : Int32 = 0,
  focus~ : Int32 = ONE,
  auto_exposure~ : Int32 = 0,
  colour_space~ : Int32 = 0,
  brdf_model~ : Int32 = 0,
) -> Int32 {
  if ssr_strength < 0 || ssr_strength > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if ambient_model < 0 || ambient_model > 2 {
    return self.fail(ERR_INVALID_VALUE)
  }
  if lamp_shadows < 0 || lamp_shadows > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if sky_background < 0 || sky_background > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if haze < 0 || haze > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if haze_distance < ONE / 4 || haze_distance > 64 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if star_field < 0 || star_field > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if aperture < 0 || aperture > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if focus < ONE / 4 || focus > 200 * ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if auto_exposure < 0 || auto_exposure > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if colour_space < 0 || colour_space > 1 {
    return self.fail(ERR_INVALID_VALUE)
  }
  if brdf_model < 0 || brdf_model > 1 {
    return self.fail(ERR_INVALID_VALUE)
  }
  if sky_strength < 0 || sky_strength > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if shadow_softness < 0 || shadow_softness > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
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
  self.sky_strength = sky_strength
  self.shadow_softness = shadow_softness
  self.ssr_strength = ssr_strength
  self.ambient_model = ambient_model
  self.lamp_shadows = lamp_shadows
  self.sky_background = sky_background
  self.haze = haze
  self.haze_distance = haze_distance
  self.star_field = star_field
  self.aperture = aperture
  self.focus = focus
  self.auto_exposure = auto_exposure
  self.colour_space = colour_space
  self.brdf_model = brdf_model
  self.succeed()
  ERR_NONE
}

///|
pub fn World::scalars_hash(self : World) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_u64(hash, self.seed.to_uint64())
  hash = hash_u64(hash, self.sequence.reinterpret_as_uint().to_uint64())
  hash = hash_vec_l(hash, self.camera.position)
  hash = hash_vec_l(hash, self.camera.target)
  hash = hash_vec_l(hash, self.light_position)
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
  if self.sky_strength > 0 {
    hash = hash_u64(hash, self.sky_strength.reinterpret_as_uint().to_uint64())
  }
  if self.shadow_softness > 0 {
    hash = hash_u64(
      hash,
      self.shadow_softness.reinterpret_as_uint().to_uint64(),
    )
  }
  if self.ssr_strength > 0 {
    hash = hash_u64(hash, self.ssr_strength.reinterpret_as_uint().to_uint64())
  }
  if self.ambient_model > 0 {
    hash = hash_u64(hash, self.ambient_model.reinterpret_as_uint().to_uint64())
  }
  if self.lamp_shadows > 0 {
    hash = hash_u64(hash, self.lamp_shadows.reinterpret_as_uint().to_uint64())
  }
  if self.sky_background > 0 {
    hash = hash_u64(hash, self.sky_background.reinterpret_as_uint().to_uint64())
  }
  if self.haze > 0 {
    hash = hash_u64(hash, self.haze.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, self.haze_distance.reinterpret_as_uint().to_uint64())
  }
  if self.star_field > 0 {
    hash = hash_u64(hash, self.star_field.reinterpret_as_uint().to_uint64())
  }
  if self.aperture > 0 {
    hash = hash_u64(hash, self.aperture.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, self.focus.reinterpret_as_uint().to_uint64())
  }
  if self.auto_exposure > 0 {
    hash = hash_u64(hash, self.auto_exposure.reinterpret_as_uint().to_uint64())
  }
  if self.colour_space > 0 {
    hash = hash_u64(hash, self.colour_space.reinterpret_as_uint().to_uint64())
  }
  if self.brdf_model > 0 {
    hash = hash_u64(hash, self.brdf_model.reinterpret_as_uint().to_uint64())
  }
  hash
}

///|
// the scalars of the world (scalars_hash), then its tables in the order they
// were always taken in
pub fn World::state_hash(self : World) -> UInt64 {
  let mut hash = self.scalars_hash()
  for entity in self.entities {
    if entity.alive {
      hash = hash_u64(hash, entity.id.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.shape.reinterpret_as_uint().to_uint64())
      hash = hash_vec_l(hash, entity.position)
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
      if entity.ior != IOR_DEFAULT {
        hash = hash_u64(hash, entity.ior.reinterpret_as_uint().to_uint64())
      }
      if entity.specular != ONE {
        hash = hash_u64(hash, entity.specular.reinterpret_as_uint().to_uint64())
      }
      if entity.opacity_mode > 0 {
        hash = hash_u64(
          hash,
          entity.opacity_mode.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.ao_texture_id > 0 {
        hash = hash_u64(
          hash,
          entity.ao_texture_id.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.height_texture_id > 0 {
        hash = hash_u64(
          hash,
          entity.height_texture_id.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.height_scale != 0 {
        hash = hash_u64(
          hash,
          entity.height_scale.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.scatter > 0 {
        hash = hash_u64(hash, entity.scatter.reinterpret_as_uint().to_uint64())
      }
      if entity.shell_edge > 0 || entity.shell_rim > 0 {
        hash = hash_u64(
          hash,
          entity.shell_edge.reinterpret_as_uint().to_uint64(),
        )
        hash = hash_u64(
          hash,
          entity.shell_rim.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.line_width != ONE {
        hash = hash_u64(
          hash,
          entity.line_width.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.shading != SHADING_PBR {
        hash = hash_u64(hash, entity.shading.reinterpret_as_uint().to_uint64())
        if entity.toon_softness != 0 {
          hash = hash_u64(
            hash,
            entity.toon_softness.reinterpret_as_uint().to_uint64(),
          )
        }
      }
      if entity.outline_width > 0 {
        hash = hash_u64(
          hash,
          entity.outline_width.reinterpret_as_uint().to_uint64(),
        )
        hash = hash_u64(
          hash,
          entity.outline_color.reinterpret_as_uint().to_uint64(),
        )
      }
      if entity.anisotropy > 0 {
        hash = hash_u64(
          hash,
          entity.anisotropy.reinterpret_as_uint().to_uint64(),
        )
        if entity.anisotropy_rotation != 0 {
          hash = hash_u64(
            hash,
            entity.anisotropy_rotation.reinterpret_as_uint().to_uint64(),
          )
        }
      }
      if entity.light_ramp_texture_id > 0 {
        hash = hash_u64(
          hash,
          entity.light_ramp_texture_id.reinterpret_as_uint().to_uint64(),
        )
      }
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
  let mut tracks = 0
  for track in self.tracks {
    if track.alive {
      tracks += 1
    }
  }
  if tracks > 0 {
    hash = hash_u64(hash, self.temporal_hash())
  }
  if self.emitter_count() > 0 {
    hash = hash_u64(hash, self.emitter_hash())
  }
  if self.collider_count() > 0 {
    hash = hash_u64(hash, self.collider_hash())
  }
  if self.lamp_count() > 0 {
    hash = hash_u64(hash, self.lamp_hash())
  }
  if self.scatter_count() > 0 {
    hash = hash_u64(hash, self.scatter_hash())
  }
  if self.space_time.alive || self.celestial.alive {
    hash = hash_u64(hash, self.structure_hash())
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
