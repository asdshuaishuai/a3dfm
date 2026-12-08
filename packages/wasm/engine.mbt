///|
pub const PROTOCOL_VERSION : Int32 = @core.PROTOCOL_VERSION

///|
pub const PLAN_VERSION : Int32 = @core.PLAN_VERSION

///|
pub const FRAME_WIDTH : Int32 = @core.FRAME_WIDTH

///|
pub const FRAME_HEIGHT : Int32 = @core.FRAME_HEIGHT

///|
pub const MAX_FRAME_WIDTH : Int32 = @core.MAX_FRAME_WIDTH

///|
pub const MAX_FRAME_HEIGHT : Int32 = @core.MAX_FRAME_HEIGHT

///|
pub const MAX_COMMAND_BYTES : Int32 = @core.MAX_COMMAND_BYTES

///|
const INPUT_ADDRESS : Int32 = @core.INPUT_ADDRESS

///|
const PLAN_ADDRESS : Int32 = @core.PLAN_ADDRESS

///|
const INSTALL_ADDRESS : Int32 = @core.INSTALL_ADDRESS

///|
const INSTALL_STRUCTURE : Int32 = @core.INSTALL_STRUCTURE

///|
const REQUEST_STRUCTURE : Int32 = @core.REQUEST_STRUCTURE

///|
const OBSERVE_ADDRESS : Int32 = @core.OBSERVE_ADDRESS

///|
const REQUEST_HEADER_WORDS : Int32 = @core.REQUEST_HEADER_WORDS

///|
const INSTALL_HEADER_WORDS : Int32 = @core.INSTALL_HEADER_WORDS

///|
const ENTITY_WORDS : Int32 = @core.ENTITY_WORDS

///|
const PLAN_RECORD_WORDS : Int32 = @core.PLAN_RECORD_WORDS

///|
const PLAN_MAGIC : Int32 = @core.PLAN_MAGIC

///|
const INSTALL_MAGIC : Int32 = @core.INSTALL_MAGIC

///|
const ML_INPUT_ADDRESS : Int32 = @core.ML_INPUT_ADDRESS

///|
const ML_OUTPUT_ADDRESS : Int32 = @core.ML_OUTPUT_ADDRESS

///|
const ML_REFERENCE_ADDRESS : Int32 = @core.ML_REFERENCE_ADDRESS

///|
const ML_CHECKPOINT_ADDRESS : Int32 = @core.ML_CHECKPOINT_ADDRESS

///|
const MESH_INPUT_ADDRESS : Int32 = @core.MESH_INPUT_ADDRESS

///|
const TEXTURE_INPUT_ADDRESS : Int32 = @core.TEXTURE_INPUT_ADDRESS

///|
const MODEL_INPUT_ADDRESS : Int32 = @core.MODEL_INPUT_ADDRESS

///|
const BONE_ADDRESS : Int32 = @core.BONE_ADDRESS

///|
const MESH_HEADER_BYTES : Int32 = @core.MESH_HEADER_BYTES

///|
const MAX_DIFFUSION_VALUES : Int32 = @core.MAX_DIFFUSION_VALUES

///|
extern "wasm" fn memory_load_u8(address : Int32) -> Int32 =
  #|(func (param i32) (result i32) local.get 0 i32.load8_u)

///|
extern "wasm" fn memory_store_u8(address : Int32, value : Int32) -> Unit =
  #|(func (param i32 i32) local.get 0 local.get 1 i32.store8)

///|
extern "wasm" fn memory_store_i32(address : Int32, value : Int32) -> Unit =
  #|(func (param i32 i32) local.get 0 local.get 1 i32.store)

///|
extern "wasm" fn memory_load_f32(address : Int32) -> Float =
  #|(func (param i32) (result f32) local.get 0 f32.load)

///|
extern "wasm" fn memory_load_u32(address : Int32) -> UInt32 =
  #|(func (param i32) (result i32) local.get 0 i32.load)

///|
extern "wasm" fn memory_store_f32(address : Int32, value : Float) -> Unit =
  #|(func (param i32 f32) local.get 0 local.get 1 f32.store)

///|
fn host_metric(field : Int32, value : Int32) -> Unit = "agentfield" "metric"

///|
// one word of a record, at the byte the record begins. A plain function over
// an address worked out once per record, not a closure over where the record
// sits: the frame path writes sixty-seven words per entity, and a closure was
// made per call
fn put_at(at : Int32, offset : Int32, value : Int32) -> Unit {
  memory_store_i32(at + offset * 4, value)
}

///|
// an entity's position is three pairs of words. In an observation and an
// installation it is the world position, an Int64 per axis as its low and high
// word; in a plan it is that position less the render origin, as the f32 of a
// Q16.16 followed by a zero
fn write_entity_at(
  base : Int32,
  cursor : Int32,
  entity : @core.Entity,
  model : @core.Mat4?,
  normal_matrix : FixedArray[Float]?,
  bone_base : Int32,
  world_position~ : Bool,
  origin~ : @core.Vec3L,
) -> Unit {
  let record = base + cursor * 4
  let position = entity.position()
  let scale = entity.scale()
  let rotation = entity.rotation()
  put_at(record, @core.ENT_ID, entity.id())
  put_at(record, @core.ENT_SHAPE, entity.shape())
  if world_position {
    put_at(record, @core.ENT_POS_X, place_low(position.x))
    put_at(record, @core.ENT_POS_X_HI, place_high(position.x))
    put_at(record, @core.ENT_POS_Y, place_low(position.y))
    put_at(record, @core.ENT_POS_Y_HI, place_high(position.y))
    put_at(record, @core.ENT_POS_Z, place_low(position.z))
    put_at(record, @core.ENT_POS_Z_HI, place_high(position.z))
  } else {
    let at = position.offset(origin)
    put_at(record, @core.ENT_POS_X, f32_bits_q(at.x))
    put_at(record, @core.ENT_POS_X_HI, 0)
    put_at(record, @core.ENT_POS_Y, f32_bits_q(at.y))
    put_at(record, @core.ENT_POS_Y_HI, 0)
    put_at(record, @core.ENT_POS_Z, f32_bits_q(at.z))
    put_at(record, @core.ENT_POS_Z_HI, 0)
  }
  put_at(record, @core.ENT_SCALE_X, f32_bits_q(scale.x))
  put_at(record, @core.ENT_SCALE_Y, f32_bits_q(scale.y))
  put_at(record, @core.ENT_SCALE_Z, f32_bits_q(scale.z))
  put_at(record, @core.ENT_ROT_X, f32_bits_q(rotation.x))
  put_at(record, @core.ENT_ROT_Y, f32_bits_q(rotation.y))
  put_at(record, @core.ENT_ROT_Z, f32_bits_q(rotation.z))
  put_at(record, @core.ENT_COLOR, entity.color())
  put_at(record, @core.ENT_METALLIC, f32_bits_q(entity.metallic()))
  put_at(record, @core.ENT_ROUGHNESS, f32_bits_q(entity.roughness()))
  put_at(record, @core.ENT_EMISSIVE, f32_bits_q(entity.emissive()))
  put_at(record, @core.ENT_PATTERN, entity.pattern())
  put_at(record, @core.ENT_PATTERN_SCALE, f32_bits_q(entity.pattern_scale()))
  put_at(record, @core.ENT_CLEARCOAT, f32_bits_q(entity.clearcoat()))
  put_at(record, @core.ENT_MESH_ID, entity.mesh_id())
  put_at(record, @core.ENT_TEX_COLOR, entity.texture_id())
  put_at(record, @core.ENT_TEX_NORMAL, entity.normal_texture_id())
  put_at(record, @core.ENT_TEX_ROUGHNESS, entity.roughness_texture_id())
  put_at(record, @core.ENT_TEX_EMISSIVE, entity.emissive_texture_id())
  put_at(record, @core.ENT_PARENT_ID, entity.parent_id())
  match model {
    Some(matrix) =>
      for index in 0..<16 {
        put_at(
          record,
          @core.ENT_MODEL + index,
          matrix.values[index].reinterpret_as_int(),
        )
      }
    None =>
      for index in 0..<16 {
        put_at(record, @core.ENT_MODEL + index, 0)
      }
  }
  match normal_matrix {
    Some(matrix) =>
      for index in 0..<9 {
        put_at(
          record,
          @core.ENT_NORMAL_MATRIX + index,
          matrix[index].reinterpret_as_int(),
        )
      }
    None =>
      for index in 0..<9 {
        put_at(record, @core.ENT_NORMAL_MATRIX + index, 0)
      }
  }
  put_at(record, @core.ENT_UV_SCALE_X, entity.uv_scale_x())
  put_at(record, @core.ENT_UV_SCALE_Y, entity.uv_scale_y())
  put_at(record, @core.ENT_UV_OFFSET_X, entity.uv_offset_x())
  put_at(record, @core.ENT_UV_OFFSET_Y, entity.uv_offset_y())
  put_at(record, @core.ENT_TEX_METALLIC, entity.metallic_texture_id())
  put_at(record, @core.ENT_OPACITY, f32_bits_q(entity.opacity()))
  put_at(record, @core.ENT_TRANSMISSION, f32_bits_q(entity.transmission()))
  put_at(record, @core.ENT_ABSORPTION, f32_bits_q(entity.absorption()))
  put_at(record, @core.ENT_SPECULAR, f32_bits_q(entity.specular()))
  put_at(record, @core.ENT_OPACITY_MODE, entity.opacity_mode())
  put_at(record, @core.ENT_TEX_AO, entity.ao_texture_id())
  put_at(record, @core.ENT_TEX_HEIGHT, entity.height_texture_id())
  put_at(record, @core.ENT_HEIGHT_SCALE, f32_bits_q(entity.height_scale()))
  put_at(record, @core.ENT_SCATTER, f32_bits_q(entity.scatter()))
  put_at(record, @core.ENT_BONE_BASE, bone_base)
  put_at(record, @core.ENT_SHELL_EDGE, f32_bits_q(entity.shell_edge()))
  put_at(record, @core.ENT_SHELL_RIM, f32_bits_q(entity.shell_rim()))
  put_at(record, @core.ENT_LINE_WIDTH, f32_bits_q(entity.line_width()))
}

///|
// what the frame before wrote of the entities that stand still (V2 work
// package 3.3, follow-up): where each one's record lies in the plan, the two
// words it added to the plan hash, and the hash of the mesh it draws. A frame
// keeps a record while no change reached an entity, no texture was put up or
// taken down, the frame is laid out from the same origin, no track can move
// the entity and the mesh it draws is the same; anything else is written
// whole, as every record was before. Nothing here is made per entity per
// frame
priv struct FrameCache {
  // the entity epoch and the texture counter the kept records were written
  // under, the render origin of those frames, and whether the plan holds any
  mut epoch : Int32
  mut textures : Int32
  mut origin : @core.Vec3L
  mut valid : Bool
  // the track epoch the animated set was read under, and the slots it covers
  mut tracks : Int32
  mut used : Int32
  // per slot: where the record stands in the plan (-1 none), the two words it
  // added to the plan hash and the hash of the mesh it draws (0 for a shape)
  at : FixedArray[Int32]
  lo : FixedArray[Int32]
  hi : FixedArray[Int32]
  mesh_lo : FixedArray[Int32]
  mesh_hi : FixedArray[Int32]
  // the slots a tick can change the record of
  mut animated : FixedArray[Bool]
  // what each slot added to the snapshot hash the last time it was hashed,
  // and the entity epoch that was under (Plan 62)
  snap : FixedArray[UInt64]
  mut snap_epoch : Int32
}

///|
priv struct Runtime {
  mut world : @core.World
  mut candidate : @core.World?
  mut plan_length : Int32
  mut plan_hash : UInt64
  mut install_length : Int32
  mut install_hash : UInt64
  mut install_revision : Int32
  // the install is a function of authored state alone, so it is kept from one
  // frame to the next while nothing that feeds it changed. What says whether
  // it did: the command counter (every command, and every change of which
  // world is active), the active world's own sequence and staged flag, and
  // the two stores' own counters
  mut install_valid : Bool
  mut install_epoch : Int32
  mut install_sequence : Int32
  mut install_staged : Int32
  mut install_meshes : Int32
  mut install_textures : Int32
  mut authored_changes : Int32
  // the epochs a frame's cache is keyed on: entity_changes counts every change
  // that may reach an entity (a command that touches one, a mesh built, a
  // revision begun, published or dropped), track_changes the ones that may
  // change which entities a tick moves
  mut entity_changes : Int32
  mut track_changes : Int32
  frame_cache : FrameCache
  mut cache_on : Bool
  mut fit_on : Bool
  mut frame_kept : Int32
  // the world the frame evaluates on, kept from the frame before
  // (frame_world): the entity epoch it was last put back whole under, and how
  // the last frame put it back, 2 a new copy, 1 whole, 0 where a tick can write
  mut frame_world : @core.World?
  mut world_on : Bool
  mut world_epoch : Int32
  mut world_restored : Int32
  // where the frame lays out the record of every entity it draws, per slot
  plan_offsets : FixedArray[Int32]
  mut diffusion_network : @core.DiffusionNetwork
  mut diffusion_loss : Float
  mut diffusion_initial_loss : Float
  mut diffusion_best_loss : Float
  mut diffusion_final_loss : Float
  mut last_built : Int32
  mut tick : Int32
  mut frame_width : Int32
  mut frame_height : Int32
  mut particle_length : Int32
  mut scatter_length : Int32
  mut palette_length : Int32
  staged_meshes : Array[@core.Mesh]
  staged_released_meshes : Array[@core.Mesh]
  staged_released_textures : Array[@core.Texture]
  mut staged_mesh_live : Int32
  mut staged_texture_live : Int32
  staged_mesh_holes : FixedArray[Bool]
  staged_texture_holes : FixedArray[Bool]
  // the frame's matrices and normal matrices: one per entity slot, each with
  // floats of its own, written afresh every frame and never made per entity
  mut plan_matrices : FixedArray[@core.Mat4]
  mut plan_normals : FixedArray[FixedArray[Float]]
  mut shadow_fit : @core.ShadowFit
  mut evaluated_snapshot : UInt64
  mut evaluated_length : Int32
  noise_seeds : FixedArray[Int32]
  noise_textures : FixedArray[FixedArray[Byte]]
  mut noise_next : Int32
  mut sky_table_length : Int32
  mut sky_table_key : UInt64
  sky : @core.SkyTable
  meshes : @core.MeshStore
  textures : @core.TextureStore
  mut staged_mesh_count : Int32
  mut staged_texture_count : Int32
  sim_cache : @core.SimCache
  staged_sim_cache : @core.SimCache
}

///|
let runtime : Runtime = Runtime::{
  world: @core.World::new(),
  candidate: None,
  plan_length: 0,
  plan_hash: 0UL,
  install_length: 0,
  install_hash: 0UL,
  install_revision: 0,
  install_valid: false,
  install_epoch: 0,
  install_sequence: -1,
  install_staged: -1,
  install_meshes: -1,
  install_textures: -1,
  authored_changes: 0,
  entity_changes: 0,
  track_changes: 0,
  frame_cache: FrameCache::{
    epoch: 0,
    textures: 0,
    origin: @core.Vec3L::zero(),
    valid: false,
    tracks: 0,
    used: 0,
    at: FixedArray::make(@core.MAX_ENTITIES, -1),
    lo: FixedArray::make(@core.MAX_ENTITIES, 0),
    hi: FixedArray::make(@core.MAX_ENTITIES, 0),
    mesh_lo: FixedArray::make(@core.MAX_ENTITIES, 0),
    mesh_hi: FixedArray::make(@core.MAX_ENTITIES, 0),
    animated: FixedArray::make(@core.MAX_ENTITIES, false),
    snap: FixedArray::make(@core.MAX_ENTITIES, 0UL),
    snap_epoch: -1,
  },
  cache_on: true,
  fit_on: true,
  frame_kept: 0,
  frame_world: None,
  world_on: true,
  world_epoch: -1,
  world_restored: 2,
  plan_offsets: FixedArray::make(@core.MAX_ENTITIES, 0),
  diffusion_network: @core.DiffusionNetwork::new(1U),
  diffusion_loss: 0.0F,
  diffusion_initial_loss: 0.0F,
  diffusion_best_loss: 0.0F,
  diffusion_final_loss: 0.0F,
  last_built: 0,
  tick: 0,
  frame_width: FRAME_WIDTH,
  frame_height: FRAME_HEIGHT,
  particle_length: 0,
  scatter_length: 0,
  palette_length: 0,
  staged_meshes: [],
  staged_released_meshes: [],
  staged_released_textures: [],
  staged_mesh_live: 0,
  staged_texture_live: 0,
  staged_mesh_holes: FixedArray::make(@core.MAX_MESHES, false),
  staged_texture_holes: FixedArray::make(@core.MAX_TEXTURES, false),
  plan_matrices: FixedArray::make(0, @core.Mat4::identity()),
  plan_normals: FixedArray::make(0, FixedArray::make(9, 0.0F)),
  shadow_fit: @core.ShadowFit::new(0),
  evaluated_snapshot: 0UL,
  evaluated_length: 0,
  noise_seeds: FixedArray::make(@core.NOISE_SLOTS, -1),
  noise_textures: FixedArray::make(
    @core.NOISE_SLOTS,
    FixedArray::make(0, (0).to_byte()),
  ),
  noise_next: 0,
  sky_table_length: 0,
  sky_table_key: 0,
  sky: @core.SkyTable::new(),
  meshes: @core.MeshStore::new(),
  textures: @core.TextureStore::new(),
  staged_mesh_count: 0,
  staged_texture_count: 0,
  sim_cache: @core.SimCache::new(),
  staged_sim_cache: @core.SimCache::new(),
}

///|
// a change that may reach the entity in any slot: every kept record of the
// frame before is dropped. A texture is counted by its store, and a mesh is
// not counted at all: a kept record remembers the hash of the mesh it draws
// and is compared where it is drawn (record_stands)
fn touch_entities() -> Unit {
  runtime.entity_changes += 1
  runtime.track_changes += 1
}

///|
fn active_sim_cache() -> @core.SimCache {
  if staged() {
    runtime.staged_sim_cache
  } else {
    runtime.sim_cache
  }
}

///|
fn hash_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn f32_bits_q(value : Int32) -> Int32 {
  (Float::from_int(value) * 0.0000152587890625F).reinterpret_as_int()
}

///|
fn hash_i32(hash : UInt64, value : Int32) -> UInt64 {
  hash_u64(hash, value.reinterpret_as_uint().to_uint64())
}

///|
// a world position axis on the install and plan hashes: inside an Int32 it is
// the f32 word it always was; wider, a word no narrow axis spells (the bits of
// a negative zero, which a scaled integer never yields), then its two words
fn hash_place(hash : UInt64, value : Int64) -> UInt64 {
  if value > -2_147_483_648L && value <= 2_147_483_647L {
    hash_i32(hash, f32_bits_q(value.to_int()))
  } else {
    let marked = hash_i32(hash, -2_147_483_648)
    hash_i32(hash_i32(marked, place_low(value)), place_high(value))
  }
}

///|
// the low and the high word of a world position axis
fn place_low(value : Int64) -> Int32 {
  (value & 0xFFFF_FFFFL).to_int()
}

///|
fn place_high(value : Int64) -> Int32 {
  ((value >> 32) & 0xFFFF_FFFFL).to_int()
}

///|
// a difference taken in an Int64, held at the ends of the 32-bit frame when it
// is farther than that
fn shift_word(value : Int64) -> Int32 {
  if value < -2_147_483_648L {
    -2_147_483_648
  } else if value > 2_147_483_647L {
    2_147_483_647
  } else {
    value.to_int()
  }
}

///|
fn place_is_zero(place : @core.Vec3L) -> Bool {
  place.x == 0L && place.y == 0L && place.z == 0L
}

///|
fn hash_float_array(hash : UInt64, values : FixedArray[Float]) -> UInt64 {
  let mut result = hash
  for value in values {
    result = hash_i32(result, value.reinterpret_as_int())
  }
  result
}

///|
fn hash_lo(hash : UInt64) -> Int32 {
  (hash.reinterpret_as_int64() & 0xFFFF_FFFFL).to_int()
}

///|
fn hash_hi(hash : UInt64) -> Int32 {
  ((hash.reinterpret_as_int64() >> 32) & 0xFFFF_FFFFL).to_int()
}

///|
fn write_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(PLAN_ADDRESS + index * 4, value)
}

///|
fn load_word(index : Int32) -> Int32 {
  memory_load_u32(PLAN_ADDRESS + index * 4).reinterpret_as_int()
}

///|
// one word into the low half of a pair: the bijection the bridge's grouping
// has always mixed a key through, spelled here with the same constants
fn mix_low(low : Int32, value : Int32) -> Int32 {
  let mut x = low ^ value
  x = x ^ (x >> 16)
  x = x * 0x7FEB352D
  x = x ^ (x >> 15)
  x = x * 0x746CA68B
  x ^ (x >> 16)
}

///|
// the words of a record that decide how its draw is shaded besides its shape
// or its mesh, in the order the bridge's grouping has always mixed them in;
// the uv transform follows them, as the floats its Q16.16 words name
let key_fields : FixedArray[Int32] = [
  @core.ENT_TEX_COLOR,
  @core.ENT_TEX_NORMAL,
  @core.ENT_TEX_ROUGHNESS,
  @core.ENT_TEX_EMISSIVE,
  @core.ENT_TEX_METALLIC,
  @core.ENT_TEX_AO,
  @core.ENT_TEX_HEIGHT,
  @core.ENT_BONE_BASE,
  @core.ENT_COLOR,
  @core.ENT_METALLIC,
  @core.ENT_ROUGHNESS,
  @core.ENT_EMISSIVE,
  @core.ENT_OPACITY,
  @core.ENT_TRANSMISSION,
  @core.ENT_ABSORPTION,
  @core.ENT_PATTERN,
  @core.ENT_PATTERN_SCALE,
  @core.ENT_CLEARCOAT,
  @core.ENT_SPECULAR,
  @core.ENT_OPACITY_MODE,
  @core.ENT_HEIGHT_SCALE,
  @core.ENT_SCATTER,
  @core.ENT_SHELL_EDGE,
  @core.ENT_SHELL_RIM,
  @core.ENT_LINE_WIDTH,
]

///|
let key_places : FixedArray[Int32] = [
  @core.ENT_UV_SCALE_X,
  @core.ENT_UV_SCALE_Y,
  @core.ENT_UV_OFFSET_X,
  @core.ENT_UV_OFFSET_Y,
]

///|
// the key of an instanced group, mixed from a record as it stands in the
// plan (plan_group_key in the bridge, with its constants). A built-in shape
// never shares a key with a mesh
fn record_key(record : Int32) -> (Int32, Int32) {
  let shape = load_word(record + @core.ENT_SHAPE)
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  let first = if shape == @core.SHAPE_MESH {
    load_word(record + @core.ENT_MESH_ID)
  } else {
    shape - 1000
  }
  lo = mix_low(lo, first)
  hi = hi * 0x1E3779B1 + first
  for field in key_fields {
    let word = load_word(record + field)
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  for field in key_places {
    let word = f32_bits_q(load_word(record + field))
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  (lo, hi)
}

///|
// what became of a draw's matrices: its sixteen model floats and nine
// normal-matrix floats, mixed into two words as the bridge mixed them
fn record_matrix_key(record : Int32) -> (Int32, Int32) {
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  for index in 0..<25 {
    let word = load_word(record + @core.ENT_MODEL + index)
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  (lo, hi)
}

///|
// the four words a plan's record carries after an entity's own: written once,
// with the record, and kept with it from frame to frame while the entity
// stands still
fn write_record_keys(record : Int32) -> Unit {
  let (lo, hi) = record_key(record)
  let (matrix_lo, matrix_hi) = record_matrix_key(record)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_KEY_LO) * 4, lo)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_KEY_HI) * 4, hi)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_MATRIX_LO) * 4, matrix_lo)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_MATRIX_HI) * 4, matrix_hi)
}

///|
// a record from where the frame before left it to where this frame lays it
// out. The words go up when the record moves down and down when it moves up,
// so a record may overlap where it came from
fn move_record(from : Int32, to : Int32) -> Unit {
  if to < from {
    for offset in 0..<PLAN_RECORD_WORDS {
      memory_store_i32(
        PLAN_ADDRESS + (to + offset) * 4,
        load_word(from + offset),
      )
    }
  } else {
    let mut offset = PLAN_RECORD_WORDS - 1
    while offset >= 0 {
      memory_store_i32(
        PLAN_ADDRESS + (to + offset) * 4,
        load_word(from + offset),
      )
      offset -= 1
    }
  }
}

///|
// the structure and the matter in it as words: eight for the structure, carried by
// its entity's model, twelve for the matter, carried by its own
fn structure_words(
  structure : @core.SpaceTime,
  model : @core.Mat4,
  matter : @core.Celestial,
  matter_model : @core.Mat4,
) -> FixedArray[Int32] {
  let words = FixedArray::make(@core.STRUCTURE_WORDS, 0)
  if structure.alive() {
    words[0] = structure.id()
    words[1] = (model.values[12] * 65536.0F).to_int()
    words[2] = (model.values[13] * 65536.0F).to_int()
    words[3] = (model.values[14] * 65536.0F).to_int()
    words[4] = structure.radius()
    words[5] = structure.extent()
    words[6] = structure.metric()
  }
  if matter.alive() {
    let base = @core.SPACE_TIME_WORDS
    let mut axis_x = matter_model.values[4]
    let mut axis_y = matter_model.values[5]
    let mut axis_z = matter_model.values[6]
    let length = (axis_x * axis_x + axis_y * axis_y + axis_z * axis_z).sqrt()
    if length > 0.000001F {
      axis_x = axis_x / length
      axis_y = axis_y / length
      axis_z = axis_z / length
    } else {
      axis_y = 1.0F
    }
    words[base] = matter.id()
    words[base + 1] = (axis_x * 65536.0F).to_int()
    words[base + 2] = (axis_y * 65536.0F).to_int()
    words[base + 3] = (axis_z * 65536.0F).to_int()
    words[base + 4] = matter.inner()
    words[base + 5] = matter.outer()
    words[base + 6] = matter.temperature()
    words[base + 7] = matter.brightness()
    words[base + 8] = matter.time_scale()
    words[base + 9] = matter.loop_ticks()
    words[base + 10] = matter.turbulence()
    words[base + 11] = matter.kind()
  }
  words
}

///|
fn world_structure_words(
  world : @core.World,
  model : (Int32) -> @core.Mat4,
) -> FixedArray[Int32] {
  let matter_index = world.celestial_index()
  let at = fn(index : Int32) -> @core.Mat4 {
    if index < 0 {
      @core.Mat4::identity()
    } else {
      model(index)
    }
  }
  structure_words(
    world.space_time(),
    at(world.space_time_index()),
    world.celestial(),
    at(matter_index),
  )
}

///|
fn lamp_slots(world : @core.World) -> FixedArray[Int32] {
  let count = world.lamp_count()
  let slots = FixedArray::make(count, 0)
  let mut found = 0
  for slot in 0..<world.used() {
    if found < count && world.lamp(slot).alive() {
      slots[found] = slot
      found += 1
    }
  }
  slots
}

///|
fn staged() -> Bool {
  match runtime.candidate {
    Some(_) => true
    None => false
  }
}

///|
// the slots that are free when a revision starts: a rolled-back revision leaves
// them free again, whatever it put into them
fn remember_holes() -> Unit {
  for index in 0..<@core.MAX_MESHES {
    runtime.staged_mesh_holes[index] = runtime.meshes.get(index + 1) is None
  }
  for index in 0..<@core.MAX_TEXTURES {
    runtime.staged_texture_holes[index] = runtime.textures.get(index + 1)
      is None
  }
}

///|
// a mesh as it is before the revision releases it, once per revision
fn stage_release_mesh(id : Int32) -> Unit {
  if staged() {
    match runtime.meshes.get(id) {
      Some(mesh) => {
        let mut known = false
        for saved in runtime.staged_released_meshes {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_released_meshes.push(mesh)
        }
      }
      None => ()
    }
  }
}

///|
fn stage_release_texture(id : Int32) -> Unit {
  if staged() {
    match runtime.textures.get(id) {
      Some(texture) => {
        let mut known = false
        for saved in runtime.staged_released_textures {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_released_textures.push(texture)
        }
      }
      None => ()
    }
  }
}

///|
// remember a mesh as it is before the revision changes it, once per revision
fn stage_mesh(id : Int32) -> Unit {
  if staged() {
    match runtime.meshes.get(id) {
      Some(mesh) => {
        let mut known = false
        for saved in runtime.staged_meshes {
          if saved.id == id {
            known = true
          }
        }
        if !known {
          runtime.staged_meshes.push(mesh)
        }
      }
      None => ()
    }
  }
}

///|
// the frame's per-slot buffers follow the entity budget, and only upwards: a
// smaller budget keeps the slots it had
fn frame_slots(capacity : Int32) -> Unit {
  if runtime.plan_matrices.length() < capacity {
    runtime.plan_matrices = FixedArray::makei(capacity, fn(_ : Int32) {
      @core.Mat4::{ values: FixedArray::make(16, 0.0F), }
    })
    runtime.plan_normals = FixedArray::makei(capacity, fn(_ : Int32) {
      FixedArray::make(9, 0.0F)
    })
  }
  if runtime.shadow_fit.radii.length() < capacity {
    runtime.shadow_fit = @core.ShadowFit::new(capacity)
  }
}

///|
fn active_world() -> @core.World {
  match runtime.candidate {
    Some(world) => world
    None => runtime.world
  }
}

///|
// one skinned draw's palette: a matrix per bone, written at its run of slots
fn emit_palette(
  world : @core.World,
  authored : FixedArray[@core.Mat4],
  posed : FixedArray[@core.Mat4],
  root : Int32,
  mesh : @core.Mesh,
  base : Int32,
) -> Int32 {
  let palette = @core.bone_palette(
    root,
    mesh.bones(),
    fn(id : Int32) -> Int32 { world.index_of(id) },
    posed,
    authored,
  )
  let count = palette.length()
  for slot in 0..<count {
    let address = BONE_ADDRESS + (base + slot) * 64
    for word in 0..<16 {
      memory_store_f32(address + word * 4, palette[slot].values[word])
    }
  }
  count
}

///|
fn active_copy() -> @core.World {
  match runtime.candidate {
    Some(world) => world.copy()
    None => runtime.world.copy()
  }
}

///|
fn record_failure(code : Int32) -> Int32 {
  match runtime.candidate {
    Some(world) => {
      let _ = world.fail(code)
      runtime.candidate = Some(world)
      code
    }
    None => runtime.world.fail(code)
  }
}

///|
#export_name("protocol_version")
pub fn protocol_version() -> Int32 {
  PROTOCOL_VERSION
}

///|
#export_name("plan_version")
pub fn plan_version() -> Int32 {
  PLAN_VERSION
}

///|
fn frame_size_valid(width : Int32, height : Int32) -> Bool {
  width >= @core.MIN_FRAME &&
  width <= MAX_FRAME_WIDTH &&
  height >= @core.MIN_FRAME &&
  height <= MAX_FRAME_HEIGHT &&
  width % 4 == 0 &&
  height % 4 == 0
}

///|
#export_name("frame_width")
pub fn frame_width() -> Int32 {
  runtime.frame_width
}

///|
#export_name("frame_height")
pub fn frame_height() -> Int32 {
  runtime.frame_height
}

///|
#export_name("plan_address")
pub fn plan_address() -> Int32 {
  PLAN_ADDRESS
}

///|
#export_name("plan_length")
pub fn plan_length() -> Int32 {
  runtime.plan_length
}

///|
#export_name("install_address")
pub fn install_address() -> Int32 {
  INSTALL_ADDRESS
}

///|
#export_name("install_length")
pub fn install_length() -> Int32 {
  runtime.install_length
}

///|
#export_name("begin_revision")
pub fn begin_revision() -> Int32 {
  match runtime.candidate {
    Some(_) => @core.ERR_BUSY
    None => {
      runtime.authored_changes += 1
      touch_entities()
      runtime.candidate = Some(runtime.world.copy())
      runtime.staged_mesh_count = runtime.meshes.count()
      runtime.staged_texture_count = runtime.textures.count()
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.staged_mesh_live = runtime.meshes.live()
      runtime.staged_texture_live = runtime.textures.live()
      remember_holes()
      runtime.staged_sim_cache.clear()
      @core.ERR_NONE
    }
  }
}

///|
#export_name("commit_revision")
pub fn commit_revision() -> Int32 {
  match runtime.candidate {
    Some(world) => {
      let next_author = world.sim_author_hash()
      runtime.world = world
      runtime.candidate = None
      if runtime.sim_cache.author() != next_author {
        if runtime.staged_sim_cache.ready() &&
          runtime.staged_sim_cache.author() == next_author {
          runtime.sim_cache.adopt(runtime.staged_sim_cache)
        } else {
          runtime.sim_cache.clear()
        }
      }
      runtime.staged_sim_cache.clear()
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.plan_length = 0
      runtime.plan_hash = 0UL
      runtime.install_length = 0
      runtime.install_hash = 0UL
      runtime.install_revision = 0
      runtime.authored_changes += 1
      // the world is another one now, whatever the sequence says
      touch_entities()
      runtime.install_valid = false
      @core.ERR_NONE
    }
    None => @core.ERR_NOT_FOUND
  }
}

///|
#export_name("rollback_revision")
pub fn rollback_revision() -> Int32 {
  match runtime.candidate {
    Some(_) => {
      runtime.candidate = None
      runtime.authored_changes += 1
      // the frame before may have been the revision's: its records say of a
      // world that is gone
      touch_entities()
      runtime.install_valid = false
      let had_resources = runtime.meshes.live() != runtime.staged_mesh_live ||
        runtime.textures.live() != runtime.staged_texture_live ||
        runtime.staged_meshes.length() > 0
      // what the revision put into a slot that was free goes, then what it added on top
      for index in 0..<@core.MAX_MESHES {
        if runtime.staged_mesh_holes[index] {
          runtime.meshes.forget(index + 1)
        }
      }
      for index in 0..<@core.MAX_TEXTURES {
        if runtime.staged_texture_holes[index] {
          runtime.textures.forget(index + 1)
        }
      }
      runtime.meshes.truncate(runtime.staged_mesh_count)
      runtime.textures.truncate(runtime.staged_texture_count)
      // one the revision released is back in its slot, as it was right before
      for mesh in runtime.staged_released_meshes {
        runtime.meshes.restore(mesh)
      }
      for texture in runtime.staged_released_textures {
        runtime.textures.restore(texture)
      }
      // then a mesh the revision baked, coloured or skinned goes back to what it
      // was at the start, which wins when the revision did both
      for mesh in runtime.staged_meshes {
        runtime.meshes.restore(mesh)
      }
      runtime.staged_meshes.clear()
      runtime.staged_released_meshes.clear()
      runtime.staged_released_textures.clear()
      runtime.staged_sim_cache.clear()
      if had_resources {
        runtime.install_revision = 0
      }
      @core.ERR_NONE
    }
    None => @core.ERR_NOT_FOUND
  }
}

///|
#export_name("apply")
pub fn apply(length : Int32) -> Int32 {
  // counted before anything is read: a refused command costs a re-emission
  // and never a stale one
  runtime.authored_changes += 1
  if length < 1 || length > MAX_COMMAND_BYTES {
    return record_failure(@core.ERR_MALFORMED)
  }
  let input : FixedArray[Byte] = FixedArray::make(length, b'\x00')
  for i in 0..<length {
    input[i] = memory_load_u8(INPUT_ADDRESS + i).to_byte()
  }
  if input[0].to_int() == @core.CMD_MESH_BUILD {
    return apply_mesh_build(input)
  }
  let candidate = active_copy()
  match @core.decode(input) {
    Err(code) => record_failure(code)
    Ok(command) => {
      if command.touches_entities() {
        runtime.entity_changes += 1
        match command {
          @core.Command::Track(_)
          | @core.Command::TrackClear(_)
          | @core.Command::Reset(_) => runtime.track_changes += 1
          _ => ()
        }
      }
      let code = match command {
        @core.Command::SpawnMesh(mesh_id, _, _, _, _) =>
          match runtime.meshes.get(mesh_id) {
            None => @core.ERR_NOT_FOUND
            Some(mesh) =>
              // a skin names entities: they have to exist when its mesh is drawn
              if @core.missing_bone(candidate, mesh.bones()) != 0 {
                @core.ERR_NOT_FOUND
              } else {
                @core.apply(candidate, command)
              }
          }
        @core.Command::Delete(id) =>
          if @core.bone_in_use(candidate, runtime.meshes, id) ||
            @core.bone_in_use(runtime.world, runtime.meshes, id) {
            @core.ERR_BUSY
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::Texture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::NormalTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::RoughnessTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::EmissiveTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::MetallicTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::AoTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::HeightTexture(_, texture_id) =>
          if texture_id > 0 && runtime.textures.get(texture_id) is None {
            @core.ERR_NOT_FOUND
          } else {
            @core.apply(candidate, command)
          }
        @core.Command::Reset(_) => {
          runtime.tick = 0
          active_sim_cache().clear()
          let code = @core.apply(candidate, command)
          // the world a reset leaves has none of the entities a skin names:
          // every skin goes with the world it was bound to. Remembered first,
          // so a revision that is dropped brings them back
          if code == @core.ERR_NONE {
            for id in 1..<=runtime.meshes.count() {
              match runtime.meshes.get(id) {
                Some(mesh) => if mesh.is_skinned() { stage_mesh(id) }
                None => ()
              }
            }
            ignore(runtime.meshes.clear_skins())
          }
          code
        }
        @core.Command::Anchor(_) => {
          // the cached particle states are written in the anchor's own frame
          active_sim_cache().clear()
          @core.apply(candidate, command)
        }
        @core.Command::Frame(width, height) =>
          if frame_size_valid(width, height) {
            runtime.frame_width = width
            runtime.frame_height = height
            @core.apply(candidate, command)
          } else {
            @core.ERR_INVALID_VALUE
          }
        _ => @core.apply(candidate, command)
      }
      if code < 0 {
        record_failure(code)
      } else {
        match runtime.candidate {
          Some(_) => runtime.candidate = Some(candidate)
          None => runtime.world = candidate
        }
        code
      }
    }
  }
}

///|
fn emit_observation(world : @core.World, is_staged : Bool) -> Unit {
  let state_hash = world.state_hash()
  host_metric(@core.METRIC_PROTOCOL, PROTOCOL_VERSION)
  host_metric(@core.METRIC_SEQUENCE, world.sequence())
  host_metric(@core.METRIC_SEED, world.seed())
  host_metric(@core.METRIC_STATE_HASH_LO, hash_lo(state_hash))
  host_metric(@core.METRIC_STATE_HASH_HI, hash_hi(state_hash))
  host_metric(@core.METRIC_ENTITY_COUNT, world.entity_count())
  host_metric(@core.METRIC_ENTITY_CAPACITY, world.capacity())
  host_metric(@core.METRIC_LAST_SPAWNED, world.last_spawned())
  host_metric(@core.METRIC_LAST_ERROR, world.last_error())
  host_metric(@core.METRIC_PLAN_HASH_LO, hash_lo(runtime.plan_hash))
  host_metric(@core.METRIC_PLAN_HASH_HI, hash_hi(runtime.plan_hash))
  host_metric(@core.METRIC_PLAN_LENGTH, runtime.plan_length)
  host_metric(@core.METRIC_QUERY_ID, world.query_id())
  let camera = world.camera()
  host_metric(@core.METRIC_CAMERA_X, camera.position().x.to_int())
  host_metric(@core.METRIC_CAMERA_Y, camera.position().y.to_int())
  host_metric(@core.METRIC_CAMERA_Z, camera.position().z.to_int())
  host_metric(@core.METRIC_TARGET_X, camera.target().x.to_int())
  host_metric(@core.METRIC_TARGET_Y, camera.target().y.to_int())
  host_metric(@core.METRIC_TARGET_Z, camera.target().z.to_int())
  host_metric(@core.METRIC_CAMERA_X_HI, place_high(camera.position().x))
  host_metric(@core.METRIC_CAMERA_Y_HI, place_high(camera.position().y))
  host_metric(@core.METRIC_CAMERA_Z_HI, place_high(camera.position().z))
  host_metric(@core.METRIC_TARGET_X_HI, place_high(camera.target().x))
  host_metric(@core.METRIC_TARGET_Y_HI, place_high(camera.target().y))
  host_metric(@core.METRIC_TARGET_Z_HI, place_high(camera.target().z))
  host_metric(@core.METRIC_ANCHOR_X_LO, place_low(world.anchor().x))
  host_metric(@core.METRIC_ANCHOR_X_HI, place_high(world.anchor().x))
  host_metric(@core.METRIC_ANCHOR_Y_LO, place_low(world.anchor().y))
  host_metric(@core.METRIC_ANCHOR_Y_HI, place_high(world.anchor().y))
  host_metric(@core.METRIC_ANCHOR_Z_LO, place_low(world.anchor().z))
  host_metric(@core.METRIC_ANCHOR_Z_HI, place_high(world.anchor().z))
  host_metric(@core.METRIC_FRAME_WIDTH, runtime.frame_width)
  host_metric(@core.METRIC_FRAME_HEIGHT, runtime.frame_height)
  host_metric(@core.METRIC_STAGED, if is_staged { 1 } else { 0 })
  host_metric(@core.METRIC_INSTALL_HASH_LO, hash_lo(runtime.install_hash))
  host_metric(@core.METRIC_INSTALL_HASH_HI, hash_hi(runtime.install_hash))
  host_metric(@core.METRIC_INSTALL_REVISION, runtime.install_revision)
  host_metric(@core.METRIC_EXPOSURE, world.exposure())
  host_metric(@core.METRIC_AMBIENT_COLOR, world.ambient_color())
  host_metric(@core.METRIC_AMBIENT_INTENSITY, world.ambient_intensity())
  host_metric(@core.METRIC_AO_STRENGTH, world.ao_strength())
  host_metric(@core.METRIC_AO_RADIUS, world.ao_radius())
  host_metric(@core.METRIC_BLOOM_STRENGTH, world.bloom_strength())
  host_metric(@core.METRIC_BLOOM_THRESHOLD, world.bloom_threshold())
  host_metric(@core.METRIC_GRADE_SATURATION, world.grade_saturation())
  host_metric(@core.METRIC_GRADE_CONTRAST, world.grade_contrast())
  host_metric(@core.METRIC_GRADE_VIGNETTE, world.grade_vignette())
  host_metric(@core.METRIC_GRADE_LIFT, world.grade_lift())
  host_metric(@core.METRIC_GRADE_GAMMA, world.grade_gamma())
  host_metric(@core.METRIC_GRADE_GAIN, world.grade_gain())
  host_metric(@core.METRIC_GRADE_TONE, world.grade_tone())
  host_metric(@core.METRIC_LAST_BUILT_MESH, runtime.last_built)
  host_metric(@core.METRIC_CAMERA_FOCAL, camera.focal())
  host_metric(@core.METRIC_TICK, runtime.tick)
  host_metric(@core.METRIC_TRACK_COUNT, world.track_count())
  host_metric(@core.METRIC_SKY_STRENGTH, world.sky_strength())
  host_metric(@core.METRIC_SHADOW_SOFTNESS, world.shadow_softness())
  host_metric(@core.METRIC_LAMP_COUNT, world.lamp_count())
  host_metric(@core.METRIC_SSR_STRENGTH, world.ssr_strength())
  host_metric(@core.METRIC_SCATTER_COUNT, world.scatter_count())
  host_metric(@core.METRIC_AMBIENT_MODEL, world.ambient_model())
  host_metric(@core.METRIC_LAMP_SHADOWS, world.lamp_shadows())
  host_metric(@core.METRIC_SKY_BACKGROUND, world.sky_background())
  host_metric(@core.METRIC_APERTURE, world.aperture())
  host_metric(@core.METRIC_FOCUS, world.focus())
  host_metric(@core.METRIC_AUTO_EXPOSURE, world.auto_exposure())
  host_metric(@core.METRIC_HAZE, world.haze())
  host_metric(@core.METRIC_HAZE_DISTANCE, world.haze_distance())
  host_metric(@core.METRIC_STAR_FIELD, world.star_field())
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    world.world_matrix(index)
  })
  for offset in 0..<@core.STRUCTURE_WORDS {
    host_metric(@core.METRIC_SPACE_TIME + offset, structure[offset])
  }
  let sim_cache = if is_staged {
    runtime.staged_sim_cache
  } else {
    runtime.sim_cache
  }
  let sim_active = world.has_colliding_emitters()
  let sim_digest = if sim_active { sim_cache.current_digest() } else { 0UL }
  host_metric(@core.METRIC_SIM_ACTIVE, if sim_active { 1 } else { 0 })
  host_metric(
    @core.METRIC_SIM_TICK,
    if sim_active {
      sim_cache.current_tick()
    } else {
      0
    },
  )
  host_metric(
    @core.METRIC_SIM_CHECKPOINTS,
    if sim_active {
      sim_cache.checkpoint_count()
    } else {
      0
    },
  )
  host_metric(
    @core.METRIC_SIM_STEPS_LAST,
    if sim_active {
      sim_cache.last_steps()
    } else {
      0
    },
  )
  host_metric(@core.METRIC_SIM_DIGEST_LO, hash_lo(sim_digest))
  host_metric(@core.METRIC_SIM_DIGEST_HI, hash_hi(sim_digest))
  let mut cursor = 0
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      write_entity_at(
        OBSERVE_ADDRESS,
        cursor,
        entity,
        None,
        None,
        -1,
        world_position=true,
        origin=@core.Vec3L::zero(),
      )
      cursor += ENTITY_WORDS
    }
  }
}

///|
#export_name("observe_address")
pub fn observe_address() -> Int32 {
  OBSERVE_ADDRESS
}

///|
#export_name("observe")
pub fn observe() -> Int32 {
  emit_observation(runtime.world, false)
  0
}

///|
#export_name("observe_active")
pub fn observe_active() -> Int32 {
  emit_observation(active_world(), staged())
  0
}

///|
// every alive entity the way a tick evaluates it, in the record format of a
// plan and with its matrices, written into the observation region: the
// evaluated readout for whoever reads the whole evaluated world (the compact
// observation, and the completion of what a plan left out). On demand — no
// frame calls it. The readout's snapshot hash is what says whether it is the
// world a given plan was made for
#export_name("observe_evaluated")
pub fn observe_evaluated(tick : Int32) -> Int32 {
  let world = match read_evaluated(tick) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  let origin = world.render_origin()
  let matrices = world.world_matrices_from(origin)
  let mut cursor = 0
  for i in 0..<world.used {
    let entity = world.entity(i)
    if entity.alive() {
      let model = matrices[i]
      write_entity_at(
        OBSERVE_ADDRESS,
        cursor,
        entity,
        Some(model),
        Some(model.normal_matrix()),
        -1,
        world_position=false,
        origin~,
      )
      cursor += ENTITY_WORDS
    }
  }
  runtime.evaluated_snapshot = world.snapshot_hash(tick)
  runtime.evaluated_length = cursor * 4
  0
}

///|
#export_name("evaluated_snapshot_lo")
pub fn evaluated_snapshot_lo() -> Int32 {
  hash_lo(runtime.evaluated_snapshot)
}

///|
#export_name("evaluated_snapshot_hi")
pub fn evaluated_snapshot_hi() -> Int32 {
  hash_hi(runtime.evaluated_snapshot)
}

///|
#export_name("evaluated_length")
pub fn evaluated_length() -> Int32 {
  runtime.evaluated_length
}

///|
#export_name("query")
pub fn query(pixel_x : Int32, pixel_y : Int32) -> Int32 {
  let world = evaluated_copy(runtime.tick)
  let id = world.query_meshes(
    runtime.meshes,
    pixel_x,
    pixel_y,
    runtime.frame_width,
    runtime.frame_height,
  )
  match runtime.candidate {
    Some(candidate) => candidate.note_query(world.query_id())
    None => runtime.world.note_query(world.query_id())
  }
  id
}

///|
// the selection a run of picking probes leaves behind is put back: the
// improvement loop samples the frame without an entity ending up selected
#export_name("note_query")
pub fn note_query(id : Int32) -> Int32 {
  match runtime.candidate {
    Some(candidate) => candidate.note_query(id)
    None => runtime.world.note_query(id)
  }
  0
}

///|
fn evaluated_copy(tick : Int32) -> @core.World {
  let world = active_copy()
  world.evaluate(tick)
  world
}

///|
// the world the frame evaluates on. It is kept from the frame before and put
// back from the active world where that changed: whole when an entity may have
// changed, which is the count the frame cache is keyed on (every command but
// the camera, its focal length, the key light, the environment, the frame's
// size and a ping; a reset and a revision included), and otherwise only what a
// tick can write (World::restore_into). Switched off (`world_cache`), it is a
// fresh copy every frame, as it was
fn frame_world() -> (@core.World, Bool) {
  let active = active_world()
  if !runtime.world_on {
    runtime.world_restored = 2
    return (active.copy(), true)
  }
  match runtime.frame_world {
    Some(kept) =>
      if runtime.world_epoch == runtime.entity_changes {
        let whole = active.restore_into(kept, false)
        runtime.world_restored = if whole { 1 } else { 0 }
        return (kept, whole)
      }
    None => ()
  }
  let fresh = active.copy()
  runtime.frame_world = Some(fresh)
  runtime.world_epoch = runtime.entity_changes
  runtime.world_restored = 1
  (fresh, true)
}

///|
// a copy of the authored world for a readout (the evaluated readout, a field
// sampled on demand), made afresh: the simulation is stepped on it before the
// tracks are evaluated on it, since evaluation is not idempotent and the
// simulation must read the authored poses. A frame takes the kept one instead
fn read_evaluated(tick : Int32) -> Result[@core.World, Int32] {
  let world = active_copy()
  let mut stepped : @core.ParticleSimState? = None
  if world.has_colliding_emitters() {
    match
      active_sim_cache().evaluate(world, tick, @core.MAX_SIM_STEPS_PER_CALL) {
      Ok(sim) => stepped = Some(sim)
      Err(code) => return Err(code)
    }
  }
  world.evaluate(tick)
  world.attach_sim(stepped)
  Ok(world)
}

///|
fn frame_evaluated(tick : Int32) -> Result[@core.World, Int32] {
  // the world of this frame is the kept one, put back from the authored world
  // where a tick can write: the simulation is stepped on it before the tracks
  // are evaluated on it, since evaluation is not idempotent and the simulation
  // must read the authored poses
  let (world, fresh) = frame_world()
  let mut stepped : @core.ParticleSimState? = None
  if world.has_colliding_emitters() {
    match
      active_sim_cache().evaluate(world, tick, @core.MAX_SIM_STEPS_PER_CALL) {
      Ok(sim) => stepped = Some(sim)
      Err(code) => return Err(code)
    }
  }
  world.evaluate_kept(tick, fresh)
  world.attach_sim(stepped)
  Ok(world)
}

///|
#export_name("warm_simulation")
pub fn warm_simulation(target_tick : Int32, budget : Int32) -> Int32 {
  if target_tick < 0 || target_tick > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let authored = active_world()
  if !authored.has_colliding_emitters() {
    return target_tick
  }
  let (reached, _, _) = active_sim_cache().warm(authored, target_tick, budget)
  reached
}

///|
#export_name("sim_active")
pub fn sim_active() -> Int32 {
  if active_world().has_colliding_emitters() {
    1
  } else {
    0
  }
}

///|
#export_name("sim_checkpoints")
pub fn sim_checkpoints() -> Int32 {
  active_sim_cache().checkpoint_count()
}

///|
#export_name("sim_last_steps")
pub fn sim_last_steps() -> Int32 {
  active_sim_cache().last_steps()
}

///|
#export_name("sim_digest_lo")
pub fn sim_digest_lo() -> Int32 {
  hash_lo(active_sim_cache().current_digest())
}

///|
#export_name("sim_digest_hi")
pub fn sim_digest_hi() -> Int32 {
  hash_hi(active_sim_cache().current_digest())
}

///|
#export_name("tick")
pub fn tick() -> Int32 {
  runtime.tick
}

///|
#export_name("revision")
pub fn revision() -> Int32 {
  match runtime.candidate {
    Some(world) => 2 * world.sequence() + 1
    None => 2 * runtime.world.sequence()
  }
}

///|
#export_name("tick_rate")
pub fn tick_rate() -> Int32 {
  @core.TICK_RATE
}

///|
#export_name("render_at")
pub fn render_at(tick : Int32) -> Int32 {
  if tick < 0 || tick > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let previous = runtime.tick
  runtime.tick = tick
  let code = render()
  if code < 0 {
    runtime.tick = previous
  }
  code
}

///|
const TIME_MAGIC : Int32 = @core.TIME_MAGIC

///|
const TIME_VERSION : Int32 = 2

///|
const TIME_ADDRESS : Int32 = @core.TIME_ADDRESS

///|
fn write_time_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(TIME_ADDRESS + index * 4, value)
}

///|
#export_name("time_address")
pub fn time_address() -> Int32 {
  TIME_ADDRESS
}

///|
const PARTICLE_MAGIC : Int32 = @core.PARTICLE_MAGIC

///|
const PARTICLE_VERSION : Int32 = 1

///|
const PARTICLE_ADDRESS : Int32 = @core.PARTICLE_ADDRESS

///|
const PARTICLE_CAPACITY : Int32 = 5 +
  2 * @core.MAX_ENTITIES +
  4 * @core.MAX_PARTICLE_TOTAL * @core.PARTICLE_FLOATS

///|
#export_name("particles_address")
pub fn particles_address() -> Int32 {
  PARTICLE_ADDRESS
}

///|
#export_name("particles_length")
pub fn particles_length() -> Int32 {
  runtime.particle_length
}

///|
const PHYSICS_MAGIC : Int32 = @core.PHYSICS_MAGIC

///|
const PHYSICS_ADDRESS : Int32 = @core.PHYSICS_ADDRESS

///|
#export_name("physics_address")
pub fn physics_address() -> Int32 {
  PHYSICS_ADDRESS
}

///|
#export_name("physics_report")
pub fn physics_report(tick : Int32) -> Int32 {
  let moment = if tick < 0 { runtime.tick } else { tick }
  let world = evaluated_copy(moment)
  let matrices = world.world_matrices_from(world.anchor())
  let output = FixedArray::make(
    @core.MAX_PHYSICS_FINDINGS * @core.PHYS_WORDS,
    0,
  )
  let count = world.physics_report(
    moment,
    matrices,
    Some(runtime.meshes),
    output,
  )
  memory_store_i32(PHYSICS_ADDRESS, PHYSICS_MAGIC)
  memory_store_i32(PHYSICS_ADDRESS + 4, 1)
  memory_store_i32(PHYSICS_ADDRESS + 8, count)
  for index in 0..<(count * @core.PHYS_WORDS) {
    memory_store_i32(PHYSICS_ADDRESS + 12 + index * 4, output[index])
  }
  (3 + count * @core.PHYS_WORDS) * 4
}

///|
const SCATTER_MAGIC : Int32 = @core.SCATTER_MAGIC

///|
const SCATTER_ADDRESS : Int32 = @core.SCATTER_ADDRESS

///|
#export_name("noise_address")
pub fn noise_address() -> Int32 {
  @core.NOISE_ADDRESS
}

///|
#export_name("scatter_address")
pub fn scatter_address() -> Int32 {
  SCATTER_ADDRESS
}

///|
fn scatter_slots(world : @core.World) -> FixedArray[Int32] {
  let count = world.scatter_count()
  let slots = FixedArray::make(count, 0)
  let mut found = 0
  for slot in 0..<world.used() {
    if found < count && world.scatter(slot).alive() {
      slots[found] = slot
      found += 1
    }
  }
  slots
}

///|

///|
fn noise_slot_address(slot : Int32) -> Int32 {
  @core.NOISE_ADDRESS + slot * @core.NOISE_SLOT_STRIDE
}

///|
fn emit_noise(seed : Int32) -> Int32 {
  let seeds = runtime.noise_seeds
  let mut slot = -1
  for index in 0..<@core.NOISE_SLOTS {
    if seeds[index] == seed {
      slot = index
    }
  }
  if slot < 0 {
    slot = runtime.noise_next % @core.NOISE_SLOTS
    runtime.noise_next += 1
    let texture = @core.build_noise_texture(@core.NOISE_SIDE, seed)
    runtime.noise_textures[slot] = texture
    seeds[slot] = seed
    let key = @core.noise_texture_hash(@core.NOISE_SIDE, seed)
    let base = noise_slot_address(slot)
    memory_store_i32(base, @core.NOISE_MAGIC)
    memory_store_i32(base + 4, seed)
    memory_store_i32(base + 8, hash_lo(key))
    memory_store_i32(base + 12, hash_hi(key))
    for index in 0..<(@core.NOISE_SLOT_BYTES / 4) {
      let word = texture[index * 4].to_int() |
        (texture[index * 4 + 1].to_int() << 8) |
        (texture[index * 4 + 2].to_int() << 16) |
        (texture[index * 4 + 3].to_int() << 24)
      memory_store_i32(base + 16 + index * 4, word)
    }
  }
  slot
}

///|
fn emit_scatter(world : @core.World, moment : Int32, sampling : Bool) -> UInt64 {
  let slots = scatter_slots(world)
  runtime.scatter_length = 0
  let mut hash = 0x8F3C2A71D54B9E60UL
  if slots.length() == 0 {
    return hash
  }
  let side = @core.MAX_SCATTER_RESOLUTION
  let field = FixedArray::make(
    side * side * side * @core.SCATTER_CHANNELS,
    0.0F,
  )
  memory_store_i32(SCATTER_ADDRESS, SCATTER_MAGIC)
  // the field boxes are written in the render frame; the origin they are
  // relative to rides in the header, so a reader finds the world place again
  let origin = world.render_origin()
  memory_store_i32(SCATTER_ADDRESS + 4, 6)
  memory_store_i32(SCATTER_ADDRESS + 8, moment)
  memory_store_i32(SCATTER_ADDRESS + 12, slots.length())
  memory_store_i32(SCATTER_ADDRESS + 16, place_low(origin.x))
  memory_store_i32(SCATTER_ADDRESS + 20, place_high(origin.x))
  memory_store_i32(SCATTER_ADDRESS + 24, place_low(origin.y))
  memory_store_i32(SCATTER_ADDRESS + 28, place_high(origin.y))
  memory_store_i32(SCATTER_ADDRESS + 32, place_low(origin.z))
  memory_store_i32(SCATTER_ADDRESS + 36, place_high(origin.z))
  let mut cursor = SCATTER_ADDRESS + 40
  for slot in slots {
    let scatter = world.scatter(slot)
    let entity = world.entity(slot)
    let centre = scatter.centre()
    let extent = scatter.half_extent()
    let anchor = world.anchor()
    let frame_x = shift_word(anchor.x + centre.x.to_int64() - origin.x)
    let frame_y = shift_word(anchor.y + centre.y.to_int64() - origin.y)
    let frame_z = shift_word(anchor.z + centre.z.to_int64() - origin.z)
    let noise = scatter.source() == @core.SCATTER_SOURCE_NOISE
    let noise_slot = if noise { emit_noise(scatter.noise_seed()) } else { -1 }
    let cells = if noise && !sampling {
      0
    } else if noise {
      world.scatter_sample(
        slot,
        moment,
        field,
        runtime.noise_textures[noise_slot],
      )
    } else {
      world.scatter_field(slot, moment, field)
    }
    let words = cells * @core.SCATTER_CHANNELS
    let mut field_hash = 0xcbf29ce484222325UL
    let mut peak = 0.0F
    for index in 0..<words {
      let value = field[index]
      field_hash = hash_i32(field_hash, value.reinterpret_as_int())
      if index % @core.SCATTER_CHANNELS == 0 && value > peak {
        peak = value
      }
    }
    let noise_key = if noise {
      @core.noise_texture_hash(@core.NOISE_SIDE, scatter.noise_seed())
    } else {
      0UL
    }
    hash = hash_i32(hash, entity.id())
    if noise {
      hash = hash_i32(hash, hash_lo(noise_key))
      hash = hash_i32(hash, hash_hi(noise_key))
    } else {
      hash = hash_i32(hash, hash_lo(field_hash))
      hash = hash_i32(hash, hash_hi(field_hash))
    }
    let header = [
      entity.id(),
      scatter.resolution(),
      scatter.iterations(),
      scatter.diffusivity(),
      frame_x,
      frame_y,
      frame_z,
      extent.x,
      extent.y,
      extent.z,
      cells,
      hash_lo(field_hash),
      hash_hi(field_hash),
      (peak * 65536.0F).to_int(),
      scatter.extinction(),
      scatter.emission(),
      scatter.operator(),
      scatter.anisotropy(),
      scatter.light_steps(),
      scatter.edge_fade(),
      scatter.source(),
      scatter.noise_octaves(),
      scatter.noise_frequency(),
      scatter.noise_seed(),
      scatter.coverage(),
      scatter.detail(),
      scatter.warp(),
      scatter.base_feather(),
      scatter.density(),
      hash_lo(noise_key),
      hash_hi(noise_key),
      scatter.scatter_octaves(),
      scatter.powder(),
      scatter.ambient_gradient(),
      entity.uv_offset_x(),
      entity.uv_offset_y(),
      entity.color(),
      scatter.normal_shading(),
      scatter.rim(),
      scatter.receive_shadow(),
      scatter.cast_shadow(),
    ]
    for index in 0..<@core.SCATTER_HEADER_WORDS {
      memory_store_i32(cursor + index * 4, header[index])
    }
    cursor += @core.SCATTER_HEADER_WORDS * 4
    for index in 0..<words {
      memory_store_i32(cursor + index * 4, field[index].reinterpret_as_int())
    }
    cursor += words * 4
  }
  runtime.scatter_length = cursor - SCATTER_ADDRESS
  hash
}

///|
#export_name("scatter_evaluate")
pub fn scatter_evaluate(tick : Int32) -> Int32 {
  let moment = if tick < 0 { runtime.tick } else { tick }
  if moment > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let world = match read_evaluated(moment) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  ignore(emit_scatter(world, moment, true))
  runtime.scatter_length
}

///|
#export_name("scatter_length")
pub fn scatter_length() -> Int32 {
  runtime.scatter_length
}

///|
#export_name("ambient_model")
pub fn ambient_model() -> Int32 {
  match runtime.candidate {
    Some(world) => world.ambient_model()
    None => runtime.world.ambient_model()
  }
}

///|
#export_name("lamp_shadows")
pub fn lamp_shadows() -> Int32 {
  match runtime.candidate {
    Some(world) => world.lamp_shadows()
    None => runtime.world.lamp_shadows()
  }
}

///|
#export_name("sky_background")
pub fn sky_background() -> Int32 {
  match runtime.candidate {
    Some(world) => world.sky_background()
    None => runtime.world.sky_background()
  }
}

///|
#export_name("aperture")
pub fn aperture() -> Int32 {
  match runtime.candidate {
    Some(world) => world.aperture()
    None => runtime.world.aperture()
  }
}

///|
#export_name("focus")
pub fn focus() -> Int32 {
  match runtime.candidate {
    Some(world) => world.focus()
    None => runtime.world.focus()
  }
}

///|
#export_name("auto_exposure")
pub fn auto_exposure() -> Int32 {
  match runtime.candidate {
    Some(world) => world.auto_exposure()
    None => runtime.world.auto_exposure()
  }
}

///|
// the entity budget of the world commands reach: one of the four tiers
#export_name("entity_capacity")
pub fn entity_capacity() -> Int32 {
  active_world().capacity()
}

///|
// one past the last slot of that world that holds an alive entity
#export_name("entity_slots_used")
pub fn entity_slots_used() -> Int32 {
  active_world().used()
}

///|
#export_name("haze")
pub fn haze() -> Int32 {
  match runtime.candidate {
    Some(world) => world.haze()
    None => runtime.world.haze()
  }
}

///|
#export_name("haze_distance")
pub fn haze_distance() -> Int32 {
  match runtime.candidate {
    Some(world) => world.haze_distance()
    None => runtime.world.haze_distance()
  }
}

///|
#export_name("star_field")
pub fn star_field() -> Int32 {
  match runtime.candidate {
    Some(world) => world.star_field()
    None => runtime.world.star_field()
  }
}

///|
const SKY_TABLE_MAGIC : Int32 = @core.SKY_TABLE_MAGIC

///|
const SKY_TABLE_ADDRESS : Int32 = @core.SKY_TABLE_ADDRESS

///|
fn emit_sky_table(world : @core.World) -> Unit {
  if world.ambient_model() == 0 {
    runtime.sky_table_length = 0
    return
  }
  let colour = world.ambient_color()
  let light_colour = world.light_color()
  // the table is indexed by the light's azimuth as the camera sees it: where
  // the light stands relative to the camera, which is the same wherever the
  // scene is placed. Both are render-frame positions, so their difference is
  // too
  let light = world.light_position_framed()
  let camera = world.camera_position_framed()
  let view = @core.Vec3::{
    x: light.x - camera.x,
    y: light.y - camera.y,
    z: light.z - camera.z,
  }
  let dome = Float::from_int(world.sky_strength()) / 65536.0F
  let mut key = 0x51E1A7C3D90B4F62UL
  let mut key_words = [colour, world.ambient_intensity(), world.sky_strength()]
  if dome > 0.0F {
    key_words = [
      colour,
      world.ambient_intensity(),
      world.sky_strength(),
      light_colour,
      view.x.to_int(),
      view.y.to_int(),
      view.z.to_int(),
    ]
  }
  for word in key_words {
    key = hash_i32(key, word)
  }
  if key == runtime.sky_table_key && runtime.sky_table_length > 0 {
    return
  }
  runtime.sky_table_key = key
  runtime.sky_table_length = 0
  runtime.sky.emit(
    colour,
    world.ambient_intensity(),
    world.sky_strength(),
    light_colour,
    view.x.to_int(),
    view.y.to_int(),
    view.z.to_int(),
  )
  let cells = @core.SKY_CELLS
  memory_store_i32(SKY_TABLE_ADDRESS, SKY_TABLE_MAGIC)
  memory_store_i32(SKY_TABLE_ADDRESS + 4, 1)
  memory_store_i32(SKY_TABLE_ADDRESS + 8, @core.SKY_COLUMNS + 1)
  memory_store_i32(SKY_TABLE_ADDRESS + 12, @core.SKY_ROWS)
  memory_store_i32(
    SKY_TABLE_ADDRESS + 16,
    (runtime.sky.peak() * 65536.0F).to_int(),
  )
  memory_store_i32(SKY_TABLE_ADDRESS + 20, cells)
  for index in 0..<(cells * 3) {
    memory_store_i32(
      SKY_TABLE_ADDRESS + 24 + index * 4,
      runtime.sky.value(index).reinterpret_as_int(),
    )
  }
  runtime.sky_table_length = (6 + cells * 3) * 4
}

///|
#export_name("sky_table_address")
pub fn sky_table_address() -> Int32 {
  SKY_TABLE_ADDRESS
}

///|
#export_name("sky_table_length")
pub fn sky_table_length() -> Int32 {
  runtime.sky_table_length
}

///|
fn write_particle_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(PARTICLE_ADDRESS + index * 4, value)
}

///|
fn write_particle_matrix(
  cursor : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  size : Float,
) -> Int32 {
  let mut column = cursor
  for
    value in [
      size, 0.0F, 0.0F, 0.0F, 0.0F, size, 0.0F, 0.0F, 0.0F, 0.0F, size, 0.0F,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  for value in [x, y, z] {
    write_particle_word(column, f32_bits_q(value))
    column += 1
  }
  write_particle_word(column, 1.0F.reinterpret_as_int())
  column += 1
  let inverse = if size > 0.0F { 1.0F / size } else { 1.0F }
  for value in [inverse, 0.0F, 0.0F, 0.0F, inverse, 0.0F, 0.0F, 0.0F, inverse] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  column
}

///|
fn write_particle_oriented(
  cursor : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  across : Float,
  along : Float,
  dx : Float,
  dy : Float,
  dz : Float,
) -> Int32 {
  let squared = 1.0F - dy * dy
  let sine = (if squared > 0.0F { squared } else { 0.0F }).sqrt()
  let (ux, uz) = if sine < 0.0001F {
    (0.0F, 0.0F)
  } else {
    (dz / sine, -dx / sine)
  }
  let cosine = dy
  let rest = 1.0F - cosine
  let r00 = cosine + rest * ux * ux
  let r01 = -sine * uz
  let r02 = rest * ux * uz
  let r10 = sine * uz
  let r12 = -sine * ux
  let r20 = rest * ux * uz
  let r21 = sine * ux
  let r22 = cosine + rest * uz * uz
  let mut column = cursor
  for
    value in [
      r00 * across,
      r10 * across,
      r20 * across,
      0.0F,
      r01 * along,
      cosine * along,
      r21 * along,
      0.0F,
      r02 * across,
      r12 * across,
      r22 * across,
      0.0F,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  for value in [x, y, z] {
    write_particle_word(column, f32_bits_q(value))
    column += 1
  }
  write_particle_word(column, 1.0F.reinterpret_as_int())
  column += 1
  let inverse = if across > 0.0F { 1.0F / across } else { 1.0F }
  let inverse_along = if along > 0.0F { 1.0F / along } else { 1.0F }
  for
    value in [
      r00 * inverse,
      r10 * inverse,
      r20 * inverse,
      r01 * inverse_along,
      cosine * inverse_along,
      r21 * inverse_along,
      r02 * inverse,
      r12 * inverse,
      r22 * inverse,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  column
}

///|
fn entity_triangles(entity : @core.Entity) -> Int32 {
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => if mesh.is_lines() { 0 } else { mesh.index_count() / 3 }
      None => 0
    }
  } else {
    @core.shape_triangles(entity.shape())
  }
}

///|
fn emit_particles(world : @core.World, tick : Int32) -> Int32 {
  runtime.particle_length = 0
  let mut systems = 0
  for slot in 0..<world.used() {
    if world.entities[slot].alive() && world.emitter(slot).alive() {
      systems += 1
    }
  }
  if systems == 0 {
    return 0
  }
  // the particles fly in the anchor frame and the plan is written in the
  // render frame: the way from one origin to the other moves them across
  let anchor = world.anchor()
  let origin = world.render_origin()
  let shift = (anchor.x - origin.x, anchor.y - origin.y, anchor.z - origin.z)
  let framed = fn(x : Int32, y : Int32, z : Int32) -> (Int32, Int32, Int32) {
    (
      shift_word(shift.0 + x.to_int64()),
      shift_word(shift.1 + y.to_int64()),
      shift_word(shift.2 + z.to_int64()),
    )
  }
  write_particle_word(0, PARTICLE_MAGIC)
  write_particle_word(1, PARTICLE_VERSION)
  write_particle_word(2, tick)
  write_particle_word(3, systems)
  let mut system = 0
  let mut cursor = 5 + 2 * systems
  let mut written = 0
  let mut total = 0
  let mut triangles = 0
  for slot in 0..<world.used() {
    let entity = world.entities[slot]
    let emitter = world.emitter(slot)
    if !entity.alive() || !emitter.alive() {
      continue
    }
    let layers = emitter.trail() + 1
    let before = written
    write_particle_word(5 + system, entity.id())
    system += 1
    let scale = Float::from_int(entity.scale().x) * 0.0000152587890625F
    let stretch = Float::from_int(emitter.stretch()) * 0.0000152587890625F
    let per = entity_triangles(entity)
    for item in 0..<emitter.count() {
      if cursor + layers * 25 > PARTICLE_CAPACITY {
        break
      }
      for layer in 0..<layers {
        let moment = tick - layer
        let (raw_x, raw_y, raw_z, fade) = world.particle(
          slot,
          item,
          if moment < 0 {
            0
          } else {
            moment
          },
        )
        let (x, y, z) = framed(raw_x, raw_y, raw_z)
        let ghost = Float::from_int(layer)
        let size = scale *
          Float::from_int(fade) *
          0.0000152587890625F *
          (1.0F - ghost * 0.28F)
        if stretch > 0.0F && fade > 0 {
          let (raw_px, raw_py, raw_pz, _) = world.particle(
            slot,
            item,
            if moment < 1 {
              0
            } else {
              moment - 1
            },
          )
          let (px, py, pz) = framed(raw_px, raw_py, raw_pz)
          let dx = Float::from_int(x - px) * 0.0000152587890625F
          let dy = Float::from_int(y - py) * 0.0000152587890625F
          let dz = Float::from_int(z - pz) * 0.0000152587890625F
          let step = (dx * dx + dy * dy + dz * dz).sqrt()
          if step > 0.00001F {
            let speed = step * 60.0F
            let drive = speed / 1.6F
            let elongation = 1.0F +
              stretch * 1.8F * (if drive < 1.0F { drive } else { 1.0F })
            let across = size / elongation.sqrt()
            cursor = write_particle_oriented(
              cursor,
              x,
              y,
              z,
              across,
              size * elongation,
              dx / step,
              dy / step,
              dz / step,
            )
            written += 1
          } else {
            cursor = write_particle_matrix(cursor, x, y, z, size)
            written += 1
          }
        } else {
          cursor = write_particle_matrix(cursor, x, y, z, size)
          written += 1
        }
      }
    }
    write_particle_word(5 + systems + system - 1, written - before)
    total += written - before
    triangles += (written - before) * per
  }
  write_particle_word(4, total)
  runtime.particle_length = cursor * 4
  triangles
}

///|
#export_name("track_samples")
pub fn track_samples(tick : Int32) -> Int32 {
  if tick < 0 {
    return @core.ERR_INVALID_VALUE
  }
  let world = active_world()
  let output = FixedArray::make(@core.MAX_TRACKS * @core.TRACK_SAMPLE_WORDS, 0)
  let count = world.track_samples(tick, output)
  write_time_word(0, TIME_MAGIC)
  write_time_word(1, TIME_VERSION)
  write_time_word(2, tick)
  write_time_word(3, count)
  for index in 0..<(count * @core.TRACK_SAMPLE_WORDS) {
    write_time_word(4 + index, output[index])
  }
  (4 + count * @core.TRACK_SAMPLE_WORDS) * 4
}

///|
fn write_install_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(INSTALL_ADDRESS + index * 4, value)
}

///|
#export_name("install")
pub fn install() -> Int32 {
  let _ = emit_install()
  0
}

///|
fn emit_install() -> UInt64 {
  // read in place: nothing here changes the world, so it is not copied
  let world = active_world()
  let is_staged = staged()
  let staged_word = if is_staged { 1 } else { 0 }
  let meshes = runtime.meshes.changes()
  let textures = runtime.textures.changes()
  let epoch = runtime.authored_changes
  if runtime.install_valid &&
    runtime.install_epoch == epoch &&
    runtime.install_sequence == world.sequence() &&
    runtime.install_staged == staged_word &&
    runtime.install_meshes == meshes &&
    runtime.install_textures == textures {
    return runtime.install_hash
  }
  let light = world.light_position()
  let mut count = 0
  let mut triangles = 0
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, 1)
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_place(hash, light.x)
  hash = hash_place(hash, light.y)
  hash = hash_place(hash, light.z)
  hash = hash_i32(hash, world.light_color())
  let lamps = lamp_slots(world)
  hash = hash_i32(hash, lamps.length())
  for slot in lamps {
    let lamp = world.lamps[slot]
    hash = hash_i32(hash, world.entities[slot].id())
    hash = hash_i32(hash, lamp.color)
    hash = hash_i32(hash, lamp.intensity)
  }
  hash = hash_i32(hash, world.exposure())
  hash = hash_i32(hash, world.ambient_color())
  hash = hash_i32(hash, world.ambient_intensity())
  hash = hash_i32(hash, world.ao_strength())
  hash = hash_i32(hash, world.ao_radius())
  hash = hash_i32(hash, world.bloom_strength())
  hash = hash_i32(hash, world.bloom_threshold())
  hash = hash_i32(hash, world.grade_saturation())
  hash = hash_i32(hash, world.grade_contrast())
  hash = hash_i32(hash, world.grade_vignette())
  hash = hash_i32(hash, world.grade_lift())
  hash = hash_i32(hash, world.grade_gamma())
  hash = hash_i32(hash, world.grade_gain())
  hash = hash_i32(hash, world.grade_tone())
  if world.sky_strength() > 0 {
    hash = hash_i32(hash, world.sky_strength())
  }
  if world.shadow_softness() > 0 {
    hash = hash_i32(hash, world.shadow_softness())
  }
  if world.ssr_strength() > 0 {
    hash = hash_i32(hash, world.ssr_strength())
  }
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      hash = hash_i32(hash, entity.id())
      hash = hash_i32(hash, entity.shape())
      hash = hash_place(hash, position.x)
      hash = hash_place(hash, position.y)
      hash = hash_place(hash, position.z)
      hash = hash_i32(hash, f32_bits_q(scale.x))
      hash = hash_i32(hash, f32_bits_q(scale.y))
      hash = hash_i32(hash, f32_bits_q(scale.z))
      hash = hash_i32(hash, f32_bits_q(rotation.x))
      hash = hash_i32(hash, f32_bits_q(rotation.y))
      hash = hash_i32(hash, f32_bits_q(rotation.z))
      hash = hash_i32(hash, entity.color())
      hash = hash_i32(hash, f32_bits_q(entity.metallic()))
      hash = hash_i32(hash, f32_bits_q(entity.roughness()))
      hash = hash_i32(hash, f32_bits_q(entity.emissive()))
      hash = hash_i32(hash, f32_bits_q(entity.opacity()))
      hash = hash_i32(hash, f32_bits_q(entity.transmission()))
      hash = hash_i32(hash, f32_bits_q(entity.absorption()))
      hash = hash_i32(hash, f32_bits_q(entity.specular()))
      hash = hash_i32(hash, entity.opacity_mode())
      if entity.ao_texture_id() > 0 {
        hash = hash_i32(hash, entity.ao_texture_id())
      }
      if entity.height_texture_id() > 0 {
        hash = hash_i32(hash, entity.height_texture_id())
      }
      if entity.height_scale() != 0 {
        hash = hash_i32(hash, entity.height_scale())
      }
      if entity.scatter() > 0 {
        hash = hash_i32(hash, entity.scatter())
      }
      if entity.shell_edge() > 0 || entity.shell_rim() > 0 {
        hash = hash_i32(hash, entity.shell_edge())
        hash = hash_i32(hash, entity.shell_rim())
      }
      if entity.line_width() != @core.ONE {
        hash = hash_i32(hash, entity.line_width())
      }
      hash = hash_i32(hash, entity.pattern())
      hash = hash_i32(hash, entity.pattern_scale())
      hash = hash_i32(hash, entity.clearcoat())
      hash = hash_i32(hash, entity.mesh_id())
      hash = hash_i32(hash, entity.texture_id())
      hash = hash_i32(hash, entity.normal_texture_id())
      hash = hash_i32(hash, entity.roughness_texture_id())
      hash = hash_i32(hash, entity.emissive_texture_id())
      hash = hash_i32(hash, entity.metallic_texture_id())
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        let texture_id = entity.texture_slot(slot)
        if texture_id > 0 {
          match runtime.textures.get(texture_id) {
            Some(texture) => {
              hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
              hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
            }
            None => ()
          }
        }
      }
      if entity.shape() == @core.SHAPE_MESH {
        match runtime.meshes.get(entity.mesh_id()) {
          Some(mesh) => {
            hash = hash_i32(hash, hash_lo(mesh.parameter_hash()))
            hash = hash_i32(hash, hash_hi(mesh.parameter_hash()))
          }
          None => ()
        }
      }
      hash = hash_i32(hash, entity.parent_id())
      hash = hash_i32(hash, entity.uv_scale_x())
      hash = hash_i32(hash, entity.uv_scale_y())
      hash = hash_i32(hash, entity.uv_offset_x())
      hash = hash_i32(hash, entity.uv_offset_y())
      let model = world.world_matrix(i)
      hash = hash_float_array(hash, model.values)
      hash = hash_float_array(hash, model.normal_matrix())
      triangles += if entity.shape() == @core.SHAPE_MESH {
        match runtime.meshes.get(entity.mesh_id()) {
          Some(mesh) => if mesh.is_lines() { 0 } else { mesh.index_count() / 3 }
          None => 0
        }
      } else {
        @core.shape_triangles(entity.shape())
      }
      count += 1
    }
  }
  write_install_word(0, INSTALL_MAGIC)
  write_install_word(1, 1)
  write_install_word(2, world.sequence())
  write_install_word(3, count)
  if world.track_count() > 0 {
    let temporal = world.temporal_hash()
    hash = hash_i32(hash, hash_lo(temporal))
    hash = hash_i32(hash, hash_hi(temporal))
  }
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    world.world_matrix(index)
  })
  for offset in 0..<@core.STRUCTURE_WORDS {
    hash = hash_i32(hash, structure[offset])
  }
  write_install_word(4, hash_lo(hash))
  write_install_word(5, hash_hi(hash))
  write_install_word(6, if is_staged { 1 } else { 0 })
  write_install_word(7, triangles)
  write_install_word(8, light.x.to_int())
  write_install_word(9, light.y.to_int())
  write_install_word(10, light.z.to_int())
  write_install_word(@core.INSTALL_LIGHT, place_low(light.x))
  write_install_word(@core.INSTALL_LIGHT + 1, place_high(light.x))
  write_install_word(@core.INSTALL_LIGHT + 2, place_low(light.y))
  write_install_word(@core.INSTALL_LIGHT + 3, place_high(light.y))
  write_install_word(@core.INSTALL_LIGHT + 4, place_low(light.z))
  write_install_word(@core.INSTALL_LIGHT + 5, place_high(light.z))
  write_install_word(11, world.light_color())
  write_install_word(12, world.exposure())
  write_install_word(13, world.ambient_color())
  write_install_word(14, world.ambient_intensity())
  write_install_word(15, world.ao_strength())
  write_install_word(16, world.ao_radius())
  write_install_word(17, world.bloom_strength())
  write_install_word(18, world.bloom_threshold())
  write_install_word(19, world.grade_saturation())
  write_install_word(20, world.grade_contrast())
  write_install_word(21, world.grade_vignette())
  write_install_word(22, world.grade_lift())
  write_install_word(23, world.grade_gamma())
  write_install_word(24, world.grade_gain())
  write_install_word(25, world.grade_tone())
  write_install_word(26, world.sky_strength())
  write_install_word(27, world.shadow_softness())
  write_install_word(28, lamps.length())
  for index in 0..<lamps.length() {
    let slot = lamps[index]
    let lamp = world.lamps[slot]
    write_install_word(29 + index * 3, world.entities[slot].id())
    write_install_word(30 + index * 3, lamp.color)
    write_install_word(31 + index * 3, lamp.intensity)
  }
  // every word of the header is written on every emission: the receipt's
  // canonical digest reads the region's bytes, and a word left over from a
  // frame that had more lamps would make it depend on the history
  for index in lamps.length()..<@core.MAX_LAMPS {
    for word in 0..<3 {
      write_install_word(29 + index * 3 + word, 0)
    }
  }
  write_install_word(38, world.ssr_strength())
  for offset in 0..<@core.STRUCTURE_WORDS {
    write_install_word(INSTALL_STRUCTURE + offset, structure[offset])
  }
  let mut cursor = INSTALL_HEADER_WORDS
  for i in 0..<world.used() {
    let entity = world.entity(i)
    if entity.alive() {
      let model = world.world_matrix(i)
      write_entity_at(
        INSTALL_ADDRESS,
        cursor,
        entity,
        Some(model),
        Some(model.normal_matrix()),
        -1,
        world_position=true,
        origin=@core.Vec3L::zero(),
      )
      cursor += ENTITY_WORDS
    }
  }
  runtime.install_hash = hash
  runtime.install_length = cursor * 4
  runtime.install_revision = world.sequence()
  runtime.install_valid = true
  runtime.install_epoch = epoch
  runtime.install_sequence = world.sequence()
  runtime.install_staged = staged_word
  runtime.install_meshes = meshes
  runtime.install_textures = textures
  hash
}

///|
// what a drawn entity adds to the plan hash: every word of it, folded in the
// order they always were, into one value. A frame folds the value, so an
// entity that stands still is folded from the frame before
fn drawn_contribution(
  entity : @core.Entity,
  framed : @core.Vec3,
  model : @core.Mat4,
  normal : FixedArray[Float],
) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  let scale = entity.scale()
  let rotation = entity.rotation()
  hash = hash_i32(hash, entity.id())
  hash = hash_i32(hash, entity.shape())
  hash = hash_i32(hash, f32_bits_q(framed.x))
  hash = hash_i32(hash, f32_bits_q(framed.y))
  hash = hash_i32(hash, f32_bits_q(framed.z))
  hash = hash_i32(hash, f32_bits_q(scale.x))
  hash = hash_i32(hash, f32_bits_q(scale.y))
  hash = hash_i32(hash, f32_bits_q(scale.z))
  hash = hash_i32(hash, f32_bits_q(rotation.x))
  hash = hash_i32(hash, f32_bits_q(rotation.y))
  hash = hash_i32(hash, f32_bits_q(rotation.z))
  hash = hash_i32(hash, entity.color())
  hash = hash_i32(hash, f32_bits_q(entity.metallic()))
  hash = hash_i32(hash, f32_bits_q(entity.roughness()))
  hash = hash_i32(hash, f32_bits_q(entity.emissive()))
  hash = hash_i32(hash, f32_bits_q(entity.opacity()))
  hash = hash_i32(hash, f32_bits_q(entity.transmission()))
  hash = hash_i32(hash, f32_bits_q(entity.absorption()))
  hash = hash_i32(hash, f32_bits_q(entity.specular()))
  hash = hash_i32(hash, entity.opacity_mode())
  if entity.ao_texture_id() > 0 {
    hash = hash_i32(hash, entity.ao_texture_id())
  }
  if entity.height_texture_id() > 0 {
    hash = hash_i32(hash, entity.height_texture_id())
  }
  if entity.height_scale() != 0 {
    hash = hash_i32(hash, entity.height_scale())
  }
  if entity.scatter() > 0 {
    hash = hash_i32(hash, entity.scatter())
  }
  if entity.shell_edge() > 0 || entity.shell_rim() > 0 {
    hash = hash_i32(hash, entity.shell_edge())
    hash = hash_i32(hash, entity.shell_rim())
  }
  if entity.line_width() != @core.ONE {
    hash = hash_i32(hash, entity.line_width())
  }
  hash = hash_i32(hash, entity.pattern())
  hash = hash_i32(hash, entity.pattern_scale())
  hash = hash_i32(hash, entity.clearcoat())
  hash = hash_i32(hash, entity.mesh_id())
  hash = hash_i32(hash, entity.texture_id())
  hash = hash_i32(hash, entity.normal_texture_id())
  hash = hash_i32(hash, entity.roughness_texture_id())
  hash = hash_i32(hash, entity.emissive_texture_id())
  hash = hash_i32(hash, entity.metallic_texture_id())
  for slot in 0..<@core.TEXTURE_SLOT_COUNT {
    let texture_id = entity.texture_slot(slot)
    if texture_id > 0 {
      match runtime.textures.get(texture_id) {
        Some(texture) => {
          hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
          hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
        }
        None => ()
      }
    }
  }
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => {
        hash = hash_i32(hash, hash_lo(mesh.parameter_hash()))
        hash = hash_i32(hash, hash_hi(mesh.parameter_hash()))
      }
      None => ()
    }
  }
  hash = hash_i32(hash, entity.parent_id())
  hash = hash_i32(hash, entity.uv_scale_x())
  hash = hash_i32(hash, entity.uv_scale_y())
  hash = hash_i32(hash, entity.uv_offset_x())
  hash = hash_i32(hash, entity.uv_offset_y())
  hash = hash_float_array(hash, model.values)
  hash = hash_float_array(hash, normal)
  hash
}

///|
// is the mesh a kept record was written against the one the entity draws
// now? Its whole content is hashed into the record's contribution, so a mesh
// pushed through updateMesh, baked, coloured or skinned since is told apart
// here, and costs its own record and no other. A skinned mesh is never kept
fn record_stands(
  entity : @core.Entity,
  cache : FrameCache,
  index : Int32,
) -> Bool {
  if entity.shape() != @core.SHAPE_MESH {
    return true
  }
  match runtime.meshes.get(entity.mesh_id()) {
    Some(mesh) =>
      !mesh.is_skinned() &&
      hash_lo(mesh.parameter_hash()) == cache.mesh_lo[index] &&
      hash_hi(mesh.parameter_hash()) == cache.mesh_hi[index]
    None => cache.mesh_lo[index] == 0 && cache.mesh_hi[index] == 0
  }
}

///|
// the hash of the mesh an entity draws, none for a shape or a mesh that is
// not there: what a kept record remembers of it
fn drawn_mesh_hash(entity : @core.Entity) -> UInt64 {
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => mesh.parameter_hash()
      None => 0UL
    }
  } else {
    0UL
  }
}

///|
#export_name("render")
pub fn render() -> Int32 {
  let world = match frame_evaluated(runtime.tick) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  let install_hash = emit_install()
  let particle_triangles = emit_particles(world, runtime.tick)
  let scatter_hash = emit_scatter(world, runtime.tick, false)
  emit_sky_table(world)
  // which slots a tick may move, read before the snapshot is hashed: a slot
  // it may move is hashed again, and the others only when an entity changed
  // since they were
  let frame_cache = runtime.frame_cache
  if frame_cache.tracks != runtime.track_changes ||
    frame_cache.used != world.used() {
    frame_cache.animated = world.frame_animated()
    frame_cache.tracks = runtime.track_changes
    if frame_cache.used > world.used() {
      for index in world.used()..<frame_cache.used {
        frame_cache.at[index] = -1
      }
    }
    frame_cache.used = world.used()
  }
  let snapshot = if runtime.cache_on {
    let fresh = frame_cache.snap_epoch != runtime.entity_changes
    frame_cache.snap_epoch = runtime.entity_changes
    world.snapshot_hash_kept(
      runtime.tick,
      frame_cache.snap,
      frame_cache.animated,
      fresh,
    )
  } else {
    world.snapshot_hash(runtime.tick)
  }
  let is_staged = staged()
  let camera = world.camera()
  let light = world.light_position()
  // every position a plan carries is relative to the render origin, and the
  // origin itself rides in the header: a frame means the same wherever in the
  // world its scene stands
  let origin = world.render_origin()
  let camera_at = world.camera_position_framed()
  let target_at = world.camera_target_framed()
  let light_at = world.light_position_framed()
  // every matrix and every normal matrix is written into the slots this host
  // keeps: nothing is made per entity per frame
  frame_slots(world.capacity)
  let matrices = runtime.plan_matrices
  let normals = runtime.plan_normals
  // where every entity stands comes first, before a matrix is made for any
  // entity's own sake (V2 work package 3.3 step 5): a root's place is its own
  // position, a child's takes its chain's matrices. The frame does the full
  // work of a record only for what it draws; the rest it names by four words
  let (places, written) = world.frame_places(origin, matrices)
  // the shadow box is the frame before's unless a track can reach an entity,
  // and then it is fitted
  let view = world.frame_view_kept(
    places,
    runtime.frame_width,
    runtime.frame_height,
    Some(runtime.meshes),
    runtime.shadow_fit,
    frame_cache.animated,
    runtime.entity_changes,
    runtime.cache_on && runtime.fit_on,
  )
  let matters = world.frame_matters_by(places, view, runtime.shadow_fit.radii)
  // the palettes of a frame share one budget of slots; it is counted before a
  // word of the plan is written, so a frame that does not fit leaves the last
  // plan whole
  if world.frame_palette_slots(runtime.meshes) > @core.MAX_PALETTE_SLOTS {
    return @core.ERR_CAPACITY
  }
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, PLAN_VERSION)
  hash = hash_i32(hash, runtime.tick)
  hash = hash_i32(hash, hash_lo(snapshot))
  hash = hash_i32(hash, hash_hi(snapshot))
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, hash_lo(install_hash))
  hash = hash_i32(hash, hash_hi(install_hash))
  hash = hash_i32(hash, runtime.frame_width)
  hash = hash_i32(hash, runtime.frame_height)
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_i32(hash, world.query_id())
  hash = hash_i32(hash, camera_at.x)
  hash = hash_i32(hash, camera_at.y)
  hash = hash_i32(hash, camera_at.z)
  hash = hash_i32(hash, target_at.x)
  hash = hash_i32(hash, target_at.y)
  hash = hash_i32(hash, target_at.z)
  if !place_is_zero(origin) {
    hash = hash_place(hash, origin.x)
    hash = hash_place(hash, origin.y)
    hash = hash_place(hash, origin.z)
    hash = hash_place(hash, light.x)
    hash = hash_place(hash, light.y)
    hash = hash_place(hash, light.z)
  }
  hash = hash_i32(hash, world.exposure())
  hash = hash_i32(hash, world.ambient_color())
  hash = hash_i32(hash, world.ambient_intensity())
  hash = hash_i32(hash, world.ao_strength())
  hash = hash_i32(hash, world.ao_radius())
  hash = hash_i32(hash, world.bloom_strength())
  hash = hash_i32(hash, world.bloom_threshold())
  hash = hash_i32(hash, world.grade_saturation())
  hash = hash_i32(hash, world.grade_contrast())
  hash = hash_i32(hash, world.grade_vignette())
  hash = hash_i32(hash, world.grade_lift())
  hash = hash_i32(hash, world.grade_gamma())
  hash = hash_i32(hash, world.grade_gain())
  hash = hash_i32(hash, world.grade_tone())
  if world.sky_strength() > 0 {
    hash = hash_i32(hash, world.sky_strength())
  }
  if world.shadow_softness() > 0 {
    hash = hash_i32(hash, world.shadow_softness())
  }
  if world.ssr_strength() > 0 {
    hash = hash_i32(hash, world.ssr_strength())
  }
  if world.scatter_count() > 0 {
    hash = hash_i32(hash, hash_lo(scatter_hash))
    hash = hash_i32(hash, hash_hi(scatter_hash))
  }
  if world.ambient_model() > 0 {
    hash = hash_i32(hash, world.ambient_model())
  }
  if world.lamp_shadows() > 0 {
    hash = hash_i32(hash, world.lamp_shadows())
  }
  if world.sky_background() > 0 {
    hash = hash_i32(hash, world.sky_background())
  }
  if world.haze() > 0 {
    hash = hash_i32(hash, world.haze())
    hash = hash_i32(hash, world.haze_distance())
  }
  if world.star_field() > 0 {
    hash = hash_i32(hash, world.star_field())
  }
  if world.aperture() > 0 {
    hash = hash_i32(hash, world.aperture())
    hash = hash_i32(hash, world.focus())
  }
  if world.auto_exposure() > 0 {
    hash = hash_i32(hash, world.auto_exposure())
  }
  hash = hash_i32(hash, camera.focal())
  // the shadow box is the frame's own: what it drew decided it, and it decides
  // in turn what else the next frame of this state and camera draws
  let shadow = view.shadow
  hash = hash_i32(hash, shadow.cx.reinterpret_as_int())
  hash = hash_i32(hash, shadow.cy.reinterpret_as_int())
  hash = hash_i32(hash, shadow.half.reinterpret_as_int())
  hash = hash_i32(hash, shadow.near.reinterpret_as_int())
  hash = hash_i32(hash, shadow.far.reinterpret_as_int())
  let lamps = lamp_slots(world)
  hash = hash_i32(hash, lamps.length())
  for slot in lamps {
    let lamp = world.lamps[slot]
    let translation = (places[slot * 3] * 65536.0F).to_int()
    hash = hash_i32(hash, translation)
    hash = hash_i32(hash, (places[slot * 3 + 1] * 65536.0F).to_int())
    hash = hash_i32(hash, (places[slot * 3 + 2] * 65536.0F).to_int())
    hash = hash_i32(hash, lamp.color)
    hash = hash_i32(hash, lamp.intensity)
  }
  // what this frame may keep of the frame before: the records of the entities
  // that stand still, while no change reached an entity, no texture was put up
  // or taken down and the frame is laid out from the same origin. A mesh is
  // compared where it is drawn. The cache is a speed-up and nothing else: with
  // it switched off every record is written whole and the plan is the same
  let cache = runtime.frame_cache
  let textures = runtime.textures.changes()
  let keep = runtime.cache_on &&
    cache.valid &&
    cache.epoch == runtime.entity_changes &&
    cache.textures == textures &&
    cache.origin.x == origin.x &&
    cache.origin.y == origin.y &&
    cache.origin.z == origin.z
  let animated = cache.animated
  // where the record of every drawn entity lands; the rest are named after
  // them. A record the frame does not draw is dead wherever it lay
  let offsets = runtime.plan_offsets
  let mut count = 0
  let mut culled = 0
  let mut cursor = REQUEST_HEADER_WORDS
  for index in 0..<world.used() {
    let entity = world.entity(index)
    let shown = entity.alive() && entity.opacity_mode() != @core.OPACITY_HIDDEN
    if shown {
      if matters[index] {
        offsets[index] = cursor
        cursor += PLAN_RECORD_WORDS
        count += 1
      } else {
        culled += 1
      }
    }
    if cache.at[index] >= 0 && !(shown && matters[index]) {
      cache.at[index] = -1
    }
  }
  if keep {
    // the records that stay, from where the frame before left them to where
    // this one lays them out. Those that move down go first, in slot order:
    // where one lands was a record of an entity before it in the order, and
    // of those, one that stays has already moved or never had to, and the
    // rest are dead. Then those that move up, against the order, for the
    // mirror reason
    for index in 0..<world.used() {
      let from = cache.at[index]
      if from >= 0 && offsets[index] < from {
        move_record(from, offsets[index])
        cache.at[index] = offsets[index]
      }
    }
    let mut index = world.used() - 1
    while index >= 0 {
      let from = cache.at[index]
      if from >= 0 && offsets[index] > from {
        move_record(from, offsets[index])
        cache.at[index] = offsets[index]
      }
      index -= 1
    }
  }
  let mut triangles = 0
  let mut kept = 0
  let mut slots = 0
  let mut authored : FixedArray[@core.Mat4] = FixedArray::make(
    0,
    @core.Mat4::identity(),
  )
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() && entity.opacity_mode() != @core.OPACITY_HIDDEN {
      if matters[index] {
        let at = offsets[index]
        if keep && cache.at[index] >= 0 && record_stands(entity, cache, index) {
          // what it added to the hash the frame before
          hash = hash_i32(hash, cache.lo[index])
          hash = hash_i32(hash, cache.hi[index])
          kept += 1
        } else {
          // the matrix of what the frame draws: written now unless the places
          // wrote it with a chain
          world.frame_matrix(index, origin, matrices, written)
          let model = matrices[index]
          let mut bone_base = -1
          let mut skinned = false
          if entity.shape() == @core.SHAPE_MESH {
            match runtime.meshes.get(entity.mesh_id()) {
              Some(mesh) =>
                if mesh.is_skinned() {
                  skinned = true
                  if authored.length() == 0 {
                    authored = active_world().world_matrices_from(origin)
                  }
                  // a bone is not drawn and may be hidden or out of the
                  // picture: its evaluated matrix is made for the palette all
                  // the same
                  for id in mesh.bones() {
                    world.frame_matrix(
                      world.index_of(id),
                      origin,
                      matrices,
                      written,
                    )
                  }
                  bone_base = slots
                  slots += emit_palette(
                    world, authored, matrices, index, mesh, bone_base,
                  )
                }
              None => ()
            }
          }
          // the normal matrix is written into the slot's own nine floats
          model.normal_matrix_into(normals[index])
          write_entity_at(
            PLAN_ADDRESS,
            at,
            entity,
            Some(model),
            Some(normals[index]),
            bone_base,
            world_position=false,
            origin~,
          )
          write_record_keys(at)
          let pair = drawn_contribution(
            entity,
            world.entities[index].position.offset(origin),
            model,
            normals[index],
          )
          hash = hash_i32(hash, hash_lo(pair))
          hash = hash_i32(hash, hash_hi(pair))
          // kept for the next frame unless the tick can reach the record: a
          // track, a field, or a palette whose place in the frame is counted
          // as the frame goes
          if animated[index] || skinned || world.scatter(index).alive() {
            cache.at[index] = -1
          } else {
            cache.at[index] = at
            cache.lo[index] = hash_lo(pair)
            cache.hi[index] = hash_hi(pair)
            let mesh_hash = drawn_mesh_hash(entity)
            cache.mesh_lo[index] = hash_lo(mesh_hash)
            cache.mesh_hi[index] = hash_hi(mesh_hash)
          }
        }
        // the header counts and sizes what the frame draws
        if !world.emitter(index).alive() {
          triangles += if entity.shape() == @core.SHAPE_MESH {
            match runtime.meshes.get(entity.mesh_id()) {
              Some(mesh) =>
                if mesh.is_lines() {
                  0
                } else {
                  mesh.index_count() / 3
                }
              None => 0
            }
          } else {
            @core.shape_triangles(entity.shape())
          }
        }
      } else {
        // named, not written: its id and where it stands, the words a record
        // of it would carry (its own position, as a record's is)
        let named_at = world.entities[index].position.offset(origin)
        let id = entity.id()
        let x = f32_bits_q(named_at.x)
        let y = f32_bits_q(named_at.y)
        let z = f32_bits_q(named_at.z)
        write_word(cursor, id)
        write_word(cursor + 1, x)
        write_word(cursor + 2, y)
        write_word(cursor + 3, z)
        hash = hash_i32(hash, id)
        hash = hash_i32(hash, x)
        hash = hash_i32(hash, y)
        hash = hash_i32(hash, z)
        cursor += @core.CULLED_WORDS
      }
    }
  }
  runtime.frame_kept = kept
  write_word(0, PLAN_MAGIC)
  write_word(1, PLAN_VERSION)
  write_word(2, world.sequence())
  write_word(3, hash_lo(install_hash))
  write_word(4, hash_hi(install_hash))
  write_word(5, runtime.frame_width)
  write_word(6, runtime.frame_height)
  write_word(7, world.query_id())
  write_word(8, if is_staged { 1 } else { 0 })
  write_word(9, camera_at.x)
  write_word(10, camera_at.y)
  write_word(11, camera_at.z)
  write_word(12, target_at.x)
  write_word(13, target_at.y)
  write_word(14, target_at.z)
  write_word(15, light_at.x)
  write_word(16, light_at.y)
  write_word(17, light_at.z)
  write_word(18, world.light_color())
  write_word(19, count)
  write_word(20, triangles + particle_triangles)
  write_word(21, camera.focal())
  write_word(@core.REQUEST_CULLED, culled)
  write_word(22, hash_lo(hash))
  write_word(23, hash_hi(hash))
  write_word(24, world.exposure())
  write_word(25, world.ambient_color())
  write_word(26, world.ambient_intensity())
  write_word(27, world.ao_strength())
  write_word(28, world.ao_radius())
  write_word(29, world.bloom_strength())
  write_word(30, world.bloom_threshold())
  write_word(31, world.grade_saturation())
  write_word(32, world.grade_contrast())
  write_word(33, world.grade_vignette())
  write_word(34, world.grade_lift())
  write_word(35, world.grade_gamma())
  write_word(36, world.grade_gain())
  write_word(37, world.grade_tone())
  write_word(38, runtime.tick)
  write_word(39, @core.TICK_RATE)
  write_word(40, hash_lo(snapshot))
  write_word(41, hash_hi(snapshot))
  write_word(42, world.sky_strength())
  write_word(43, world.shadow_softness())
  write_word(44, lamps.length())
  for index in 0..<lamps.length() {
    let slot = lamps[index]
    let lamp = world.lamps[slot]
    write_word(45 + index * 6, world.entities[slot].id())
    write_word(46 + index * 6, (places[slot * 3] * 65536.0F).to_int())
    write_word(47 + index * 6, (places[slot * 3 + 1] * 65536.0F).to_int())
    write_word(48 + index * 6, (places[slot * 3 + 2] * 65536.0F).to_int())
    write_word(49 + index * 6, lamp.color)
    write_word(50 + index * 6, lamp.intensity)
  }
  // the rest of the lamp words are written too, as in the install: what a
  // frame without a lamp in a slot leaves there must not be the last frame's
  for index in lamps.length()..<@core.MAX_LAMPS {
    for word in 0..<6 {
      write_word(45 + index * 6 + word, 0)
    }
  }
  write_word(63, world.ssr_strength())
  write_word(64, world.ambient_model())
  write_word(65, world.lamp_shadows())
  write_word(66, world.sky_background())
  write_word(67, world.haze())
  write_word(68, world.haze_distance())
  write_word(@core.REQUEST_APERTURE, world.aperture())
  write_word(@core.REQUEST_FOCUS, world.focus())
  write_word(@core.REQUEST_STAR_FIELD, world.star_field())
  write_word(@core.REQUEST_VIEW, place_low(origin.x))
  write_word(@core.REQUEST_VIEW + 1, place_high(origin.x))
  write_word(@core.REQUEST_VIEW + 2, place_low(origin.y))
  write_word(@core.REQUEST_VIEW + 3, place_high(origin.y))
  write_word(@core.REQUEST_VIEW + 4, place_low(origin.z))
  write_word(@core.REQUEST_VIEW + 5, place_high(origin.z))
  write_word(@core.REQUEST_LIGHT, place_low(light.x))
  write_word(@core.REQUEST_LIGHT + 1, place_high(light.x))
  write_word(@core.REQUEST_LIGHT + 2, place_low(light.y))
  write_word(@core.REQUEST_LIGHT + 3, place_high(light.y))
  write_word(@core.REQUEST_LIGHT + 4, place_low(light.z))
  write_word(@core.REQUEST_LIGHT + 5, place_high(light.z))
  write_word(@core.REQUEST_SHADOW, shadow.cx.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 1, shadow.cy.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 2, shadow.half.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 3, shadow.near.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 4, shadow.far.reinterpret_as_int())
  write_word(@core.REQUEST_AUTO_EXPOSURE, world.auto_exposure())
  // the carriers of a structure are poses before they are draws: a carrier may
  // be hidden or out of the picture, and its evaluated matrix is made all the same
  if world.space_time_index() >= 0 {
    world.frame_matrix(world.space_time_index(), origin, matrices, written)
  }
  if world.celestial_index() >= 0 {
    world.frame_matrix(world.celestial_index(), origin, matrices, written)
  }
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    matrices[index]
  })
  for offset in 0..<@core.STRUCTURE_WORDS {
    hash = hash_i32(hash, structure[offset])
    write_word(REQUEST_STRUCTURE + offset, structure[offset])
  }
  // the plan holds a frame the next one may keep of
  cache.valid = true
  cache.epoch = runtime.entity_changes
  cache.textures = textures
  cache.origin = origin
  runtime.palette_length = slots * 16 * 4
  runtime.plan_hash = hash
  runtime.plan_length = cursor * 4
  0
}

///|
// the frame cache, for the tests and the benchmarks: switched off, every
// record of every frame is written whole and the plan is the same. What a
// frame keeps is still noted, so a frame that follows may keep it
#export_name("frame_cache")
pub fn frame_cache(on : Int32) -> Int32 {
  runtime.cache_on = on != 0
  0
}

///|
// how many records the last frame kept from the one before
#export_name("frame_kept")
pub fn frame_kept() -> Int32 {
  runtime.frame_kept
}

///|
// the shadow box's own reuse, for the tests and the benchmarks: switched
// off, every entity is fitted again every frame and the plan is the same
#export_name("fit_cache")
pub fn fit_cache(on : Int32) -> Int32 {
  runtime.fit_on = on != 0
  0
}

///|
// how many entities the last frame's fit of the shadow box left as the frame
// before took them, for the tests and the benchmarks
#export_name("fit_kept")
pub fn fit_kept() -> Int32 {
  runtime.shadow_fit.reused()
}

///|
// the frame's evaluated world, kept from the frame before: switched off (for
// the tests and the benchmarks), every frame copies the world afresh and the
// plan is the same
#export_name("world_cache")
pub fn world_cache(on : Int32) -> Int32 {
  runtime.world_on = on != 0
  0
}

///|
// how the last frame came by its world: 2 a new copy, 1 the kept one put
// back whole, 0 the kept one put back where a tick can write
#export_name("world_restored")
pub fn world_restored() -> Int32 {
  runtime.world_restored
}

///|
#export_name("mesh_address")
pub fn mesh_address() -> Int32 {
  MESH_INPUT_ADDRESS
}

///|
#export_name("mesh_upload")
pub fn mesh_upload(vertex_count : Int32, index_count : Int32) -> Int32 {
  if vertex_count < 3 ||
    vertex_count > @core.MAX_MESH_VERTICES ||
    index_count < 3 ||
    index_count > @core.MAX_MESH_INDICES ||
    index_count % 3 != 0 {
    return @core.ERR_INVALID_VALUE
  }
  let float_count = vertex_count * @core.MESH_VERTEX_FLOATS
  let vertices = FixedArray::make(float_count, 0.0F)
  for index in 0..<float_count {
    vertices[index] = memory_load_f32(MESH_INPUT_ADDRESS + index * 4)
  }
  let indices = FixedArray::make(index_count, 0U)
  let index_address = MESH_INPUT_ADDRESS + float_count * 4
  for index in 0..<index_count {
    indices[index] = memory_load_u32(index_address + index * 4)
  }
  runtime.meshes.upload(vertices, indices)
}

///|
#export_name("mesh_update")
pub fn mesh_update(id : Int32) -> Int32 {
  let count = match runtime.meshes.get(id) {
    Some(mesh) => mesh.vertex_count()
    None => return @core.ERR_NOT_FOUND
  }
  let float_count = count * @core.MESH_VERTEX_FLOATS
  let vertices = FixedArray::make(float_count, 0.0F)
  for index in 0..<float_count {
    vertices[index] = memory_load_f32(MESH_INPUT_ADDRESS + index * 4)
  }
  runtime.meshes.update(id, vertices)
}

///|
// the meshes the store holds: a released slot is not one
#export_name("mesh_count")
pub fn mesh_count() -> Int32 {
  runtime.meshes.live()
}

///|
// the first entity that draws the mesh, 0 when none does
#export_name("mesh_referrer")
pub fn mesh_referrer(id : Int32) -> Int32 {
  let world = active_world()
  let mut found = 0
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() && entity.mesh_id() == id {
      found = entity.id()
      break
    }
  }
  found
}

///|
#export_name("mesh_release")
pub fn mesh_release(id : Int32) -> Int32 {
  if runtime.meshes.get(id) is None {
    return @core.ERR_NOT_FOUND
  }
  if mesh_referrer(id) != 0 {
    return @core.ERR_BUSY
  }
  stage_release_mesh(id)
  runtime.meshes.release(id)
}

///|
const CANONICAL_BYTES : Int32 = @core.CANONICAL_WORDS * 4

///|
const CANONICAL_MAGIC : Int32 = 0x314E4341

///|
const CANONICAL_ADDRESS : Int32 = @core.CANONICAL_ADDRESS

///|
// a run of linear memory, a word at a time
fn digest_memory(sha : @core.Sha256, address : Int32, length : Int32) -> Unit {
  let words = length / 4
  for index in 0..<words {
    sha.update_word(memory_load_u32(address + index * 4).reinterpret_as_int())
  }
  for index in (words * 4)..<length {
    sha.update_byte(memory_load_u8(address + index).to_byte())
  }
}

///|
fn digest_header(sha : @core.Sha256, stream : Int32) -> Unit {
  sha.update_word(CANONICAL_MAGIC)
  sha.update_word(@core.CANONICAL_VERSION)
  sha.update_word(PROTOCOL_VERSION)
  sha.update_word(stream)
}

///|
fn store_digest(address : Int32, digest : FixedArray[Byte]) -> Unit {
  for index in 0..<32 {
    memory_store_u8(address + index, digest[index].to_int())
  }
}

///|
// every mesh and texture an alive entity draws, in id order, with the bytes the
// renderer is given for it: the 64-bit content hashes the install hash mixes in
// are not a cryptographic promise, so the content itself is what is digested
fn digest_resources(sha : @core.Sha256, world : @core.World) -> Unit {
  let mesh_wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
  let texture_wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() {
      let mesh_id = entity.mesh_id()
      if entity.shape() == @core.SHAPE_MESH &&
        mesh_id >= 1 &&
        mesh_id <= @core.MAX_MESHES {
        mesh_wanted[mesh_id] = true
      }
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        let texture_id = entity.texture_slot(slot)
        if texture_id >= 1 && texture_id <= @core.MAX_TEXTURES {
          texture_wanted[texture_id] = true
        }
      }
    }
  }
  let mut meshes = 0
  for id in 1..<=@core.MAX_MESHES {
    if mesh_wanted[id] {
      meshes += 1
    }
  }
  digest_header(sha, 2)
  sha.update_word(meshes)
  for id in 1..<=@core.MAX_MESHES {
    if mesh_wanted[id] {
      sha.update_word(id)
      match runtime.meshes.get(id) {
        Some(mesh) => {
          let vertex_count = mesh.vertex_count()
          let index_count = mesh.index_count()
          if mesh.topology() != @core.MESH_TOPOLOGY_TRIANGLES {
            sha.update_word(mesh.topology())
          }
          sha.update_word(vertex_count)
          sha.update_word(index_count)
          for index in 0..<(vertex_count * @core.MESH_VERTEX_FLOATS) {
            sha.update_double(mesh.vertices[index])
          }
          for index in 0..<index_count {
            sha.update_word(mesh.indices[index].reinterpret_as_int())
          }
          match mesh.bake() {
            Some(baked) => {
              sha.update_word(1)
              sha.update_word(baked.channels)
              sha.update_word(baked.rays)
              sha.update_word(baked.seed)
              sha.update_double(baked.max_thickness)
              for index in 0..<vertex_count {
                sha.update_double(baked.ao[index])
                sha.update_double(baked.curvature[index])
                sha.update_double(baked.thickness[index])
              }
            }
            None => sha.update_word(0)
          }
          for attribute in [mesh.colours(), mesh.bones(), mesh.skin()] {
            sha.update_word(attribute.length())
            for index in 0..<attribute.length() {
              sha.update_word(attribute[index])
            }
          }
        }
        None => sha.update_word(-1)
      }
    }
  }
  let mut textures = 0
  for id in 1..<=@core.MAX_TEXTURES {
    if texture_wanted[id] {
      textures += 1
    }
  }
  digest_header(sha, 3)
  sha.update_word(textures)
  for id in 1..<=@core.MAX_TEXTURES {
    if texture_wanted[id] {
      sha.update_word(id)
      match runtime.textures.get(id) {
        Some(texture) => {
          let pixels = texture.pixels()
          let byte_count = pixels.length()
          sha.update_word(texture.width())
          sha.update_word(texture.height())
          sha.update_word(texture.wrap())
          sha.update_word(texture.filter())
          sha.update_word(byte_count)
          let words = byte_count / 4
          for index in 0..<words {
            let base = index * 4
            sha.update_word(
              pixels[base].to_int() |
              (pixels[base + 1].to_int() << 8) |
              (pixels[base + 2].to_int() << 16) |
              (pixels[base + 3].to_int() << 24),
            )
          }
          for index in (words * 4)..<byte_count {
            sha.update_byte(pixels[index])
          }
        }
        None => sha.update_word(-1)
      }
    }
  }
}

///|
#export_name("canonical_address")
pub fn canonical_address() -> Int32 {
  CANONICAL_ADDRESS
}

///|
// The canonical digests of the active state, for a receipt. Words: magic, the
// canonical version, the protocol, staged, the tick, the sequence, the code of
// the plan's render and 0; then three SHA-256 of 32 bytes: the world, the
// install, the plan. The world is the authoritative stream of core; the
// install is the install region as the renderer reads it followed by the
// content of every resource it references; the plan is the plan region at the
// current tick, rendered here so the three belong to one state.
#export_name("canonical_digest")
pub fn canonical_digest() -> Int32 {
  let world = active_world()
  let is_staged = staged()
  ignore(emit_install())
  let plan_code = render()
  memory_store_i32(CANONICAL_ADDRESS, CANONICAL_MAGIC)
  memory_store_i32(CANONICAL_ADDRESS + 4, @core.CANONICAL_VERSION)
  memory_store_i32(CANONICAL_ADDRESS + 8, PROTOCOL_VERSION)
  memory_store_i32(CANONICAL_ADDRESS + 12, if is_staged { 1 } else { 0 })
  memory_store_i32(CANONICAL_ADDRESS + 16, runtime.tick)
  memory_store_i32(CANONICAL_ADDRESS + 20, world.sequence())
  memory_store_i32(CANONICAL_ADDRESS + 24, plan_code)
  memory_store_i32(CANONICAL_ADDRESS + 28, 0)
  store_digest(CANONICAL_ADDRESS + 32, world.canonical_sha256())
  let install = @core.Sha256::new()
  digest_header(install, 1)
  digest_memory(install, INSTALL_ADDRESS, runtime.install_length)
  digest_resources(install, world)
  store_digest(CANONICAL_ADDRESS + 64, install.digest())
  let plan = @core.Sha256::new()
  digest_header(plan, 4)
  if plan_code >= 0 {
    digest_memory(plan, PLAN_ADDRESS, runtime.plan_length)
  }
  store_digest(CANONICAL_ADDRESS + 96, plan.digest())
  CANONICAL_BYTES
}

///|
#export_name("mesh_data_address")
pub fn mesh_data_address() -> Int32 {
  MODEL_INPUT_ADDRESS
}

///|
fn apply_mesh_build(input : FixedArray[Byte]) -> Int32 {
  let (kind, params, data_count) = match @core.decode_mesh_build(input) {
    Ok(command) => command
    Err(code) => return record_failure(code)
  }
  let data = FixedArray::makei(data_count, fn(index : Int32) -> Float {
    memory_load_f32(MODEL_INPUT_ADDRESS + index * 4)
  })
  let candidate = active_copy()
  let id = @core.apply_build(candidate, runtime.meshes, kind, params, data)
  if id < 0 {
    return record_failure(id)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  runtime.entity_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  runtime.last_built = id
  id
}

///|
#export_name("mesh_read")
pub fn mesh_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let vertex_count = mesh.vertex_count()
      let index_count = mesh.index_count()
      let bounds = mesh.bounds()
      memory_store_i32(MESH_INPUT_ADDRESS, vertex_count)
      memory_store_i32(MESH_INPUT_ADDRESS + 4, index_count)
      memory_store_f32(MESH_INPUT_ADDRESS + 8, bounds.min_x)
      memory_store_f32(MESH_INPUT_ADDRESS + 12, bounds.min_y)
      memory_store_f32(MESH_INPUT_ADDRESS + 16, bounds.min_z)
      memory_store_f32(MESH_INPUT_ADDRESS + 20, bounds.max_x)
      memory_store_f32(MESH_INPUT_ADDRESS + 24, bounds.max_y)
      memory_store_f32(MESH_INPUT_ADDRESS + 28, bounds.max_z)
      let float_count = vertex_count * @core.MESH_VERTEX_FLOATS
      for index in 0..<float_count {
        memory_store_f32(
          MESH_INPUT_ADDRESS + MESH_HEADER_BYTES + index * 4,
          mesh.vertices[index],
        )
      }
      for index in 0..<index_count {
        memory_store_i32(
          MESH_INPUT_ADDRESS + MESH_HEADER_BYTES + float_count * 4 + index * 4,
          mesh.indices[index].reinterpret_as_int(),
        )
      }
      let plain = MESH_HEADER_BYTES + (float_count + index_count) * 4
      match mesh.bake() {
        None => plain
        Some(baked) => {
          // the baked fields follow the indices: a four-word header, then one
          // array per channel, each a value per vertex
          let base = MESH_INPUT_ADDRESS + plain
          memory_store_i32(base, baked.channels)
          memory_store_i32(base + 4, baked.rays)
          memory_store_i32(base + 8, baked.seed)
          memory_store_f32(base + 12, baked.max_thickness)
          let count = vertex_count
          for index in 0..<count {
            memory_store_f32(base + 16 + index * 4, baked.ao[index])
            memory_store_f32(
              base + 16 + (count + index) * 4,
              baked.curvature[index],
            )
            memory_store_f32(
              base + 16 + (2 * count + index) * 4,
              baked.thickness[index],
            )
          }
          plain + (4 + 3 * count) * 4
        }
      }
    }
    None => 0
  }
}

///|

///|
#export_name("mesh_paint")
pub fn mesh_paint(spec_words : Int32) -> Int32 {
  if spec_words < 8 {
    return @core.ERR_MALFORMED
  }
  let word = fn(offset : Int32) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + offset * 4).reinterpret_as_int()
  }
  let mesh_id = word(0)
  let seed_count = word(6)
  if spec_words != 8 + seed_count * 5 ||
    seed_count < 0 ||
    seed_count > @core.MAX_PAINT_SEEDS {
    return @core.ERR_MALFORMED
  }
  let unit = fn(offset : Int32) -> Float {
    Float::from_int(word(offset)) / 65536.0F
  }
  let seeds = FixedArray::makei(seed_count, fn(
    index : Int32,
  ) -> @core.PaintSeed {
    let base = 8 + index * 5
    @core.PaintSeed::{
      u: unit(base),
      v: unit(base + 1),
      color: word(base + 2),
      roughness: unit(base + 3),
      height: unit(base + 4),
    }
  })
  match runtime.meshes.get(mesh_id) {
    None => @core.ERR_NOT_FOUND
    Some(mesh) =>
      if mesh.is_lines() {
        @core.ERR_INVALID_VALUE
      } else {
        match
          @core.paint_surface(mesh, mesh.bake(), @core.PaintSpec::{
            resolution: word(1),
            iterations: word(2),
            diffusivity: unit(3),
            edge: unit(4),
            channel: word(5),
            seam_angle: unit(7),
            seeds,
          }) {
          Err(code) => code
          Ok(pixels) =>
            if pixels.length() > @core.MAX_TEXTURE_BYTES {
              @core.ERR_CAPACITY
            } else {
              // one pixel is one little-endian word: red in the lowest byte
              for index in 0..<(pixels.length() / 4) {
                memory_store_i32(
                  TEXTURE_INPUT_ADDRESS + index * 4,
                  pixels[index * 4].to_int() |
                  (pixels[index * 4 + 1].to_int() << 8) |
                  (pixels[index * 4 + 2].to_int() << 16) |
                  (pixels[index * 4 + 3].to_int() << 24),
                )
              }
              pixels.length()
            }
        }
      }
  }
}

///|
#export_name("mesh_bake")
pub fn mesh_bake(
  id : Int32,
  channels : Int32,
  rays : Int32,
  seed : Int32,
  max_thickness : Int32,
) -> Int32 {
  stage_mesh(id)
  runtime.meshes.bake(
    id,
    channels,
    rays,
    seed,
    Float::from_int(max_thickness) / 65536.0F,
  )
}

///|
#export_name("mesh_hash_low")
pub fn mesh_hash_low(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => hash_lo(mesh.parameter_hash())
    None => 0
  }
}

///|
#export_name("mesh_hash_high")
pub fn mesh_hash_high(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => hash_hi(mesh.parameter_hash())
    None => 0
  }
}

///|
#export_name("mesh_topology")
pub fn mesh_topology(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => mesh.topology()
    None => 0
  }
}

///|
#export_name("mesh_colours")
pub fn mesh_colours(id : Int32, count : Int32) -> Int32 {
  if count < 0 || count > @core.MAX_MESH_VERTICES {
    return @core.ERR_INVALID_VALUE
  }
  let colours = FixedArray::makei(count, fn(index : Int32) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  stage_mesh(id)
  let candidate = active_copy()
  let code = @core.apply_set_colours(candidate, runtime.meshes, id, colours)
  if code < 0 {
    return record_failure(code)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  code
}

///|
#export_name("mesh_colours_length")
pub fn mesh_colours_length(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => mesh.colours().length()
    None => 0
  }
}

///|
// the packed colour words of a mesh, written to the mesh input region
#export_name("mesh_colours_read")
pub fn mesh_colours_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let colours = mesh.colours()
      for index in 0..<colours.length() {
        memory_store_i32(MESH_INPUT_ADDRESS + index * 4, colours[index])
      }
      colours.length()
    }
    None => 0
  }
}

///|
// `bones` entity ids, then two words per vertex: four bone indices and four
// weights; both empty makes the mesh rigid again
#export_name("mesh_skin")
pub fn mesh_skin(id : Int32, bone_count : Int32, vertex_count : Int32) -> Int32 {
  if bone_count < 0 ||
    bone_count > @core.MAX_SKIN_BONES ||
    vertex_count < 0 ||
    vertex_count > @core.MAX_MESH_VERTICES ||
    (bone_count == 0) != (vertex_count == 0) {
    return @core.ERR_INVALID_VALUE
  }
  let words = FixedArray::makei(bone_count + 2 * vertex_count, fn(
    index : Int32,
  ) -> Int32 {
    memory_load_u32(MODEL_INPUT_ADDRESS + index * 4).reinterpret_as_int()
  })
  let bones = FixedArray::makei(bone_count, fn(index : Int32) -> Int32 {
    words[index]
  })
  let skin = FixedArray::makei(2 * vertex_count, fn(index : Int32) -> Int32 {
    words[bone_count + index]
  })
  stage_mesh(id)
  let candidate = active_copy()
  let code = @core.apply_set_skin(candidate, runtime.meshes, id, bones, skin)
  if code < 0 {
    return record_failure(code)
  }
  // the world is replaced by the one the change was made on
  runtime.authored_changes += 1
  match runtime.candidate {
    Some(_) => runtime.candidate = Some(candidate)
    None => runtime.world = candidate
  }
  code
}

///|
// a mesh's skin as it was set: the bone count, the vertex count, then the
// bones and the per-vertex words, written to the mesh input region
#export_name("mesh_skin_read")
pub fn mesh_skin_read(id : Int32) -> Int32 {
  match runtime.meshes.get(id) {
    Some(mesh) => {
      let bones = mesh.bones()
      let skin = mesh.skin()
      memory_store_i32(MESH_INPUT_ADDRESS, bones.length())
      memory_store_i32(MESH_INPUT_ADDRESS + 4, skin.length() / 2)
      for index in 0..<bones.length() {
        memory_store_i32(MESH_INPUT_ADDRESS + (2 + index) * 4, bones[index])
      }
      for index in 0..<skin.length() {
        memory_store_i32(
          MESH_INPUT_ADDRESS + (2 + bones.length() + index) * 4,
          skin[index],
        )
      }
      if bones.length() == 0 {
        0
      } else {
        2 + bones.length() + skin.length()
      }
    }
    None => 0
  }
}

///|
#export_name("bones_address")
pub fn bones_address() -> Int32 {
  BONE_ADDRESS
}

///|
// the bytes of the last plan's palettes: sixteen floats per bone slot
#export_name("bones_length")
pub fn bones_length() -> Int32 {
  runtime.palette_length
}

///|
#export_name("texture_address")
pub fn texture_address() -> Int32 {
  TEXTURE_INPUT_ADDRESS
}

///|
#export_name("texture_upload")
pub fn texture_upload(
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  byte_count : Int32,
) -> Int32 {
  if width < 1 ||
    width > @core.MAX_TEXTURE_DIMENSION ||
    height < 1 ||
    height > @core.MAX_TEXTURE_DIMENSION ||
    byte_count != width * height * 4 ||
    byte_count > @core.MAX_TEXTURE_BYTES {
    return @core.ERR_INVALID_VALUE
  }
  let pixels = FixedArray::make(byte_count, b'\x00')
  for index in 0..<byte_count {
    pixels[index] = memory_load_u8(TEXTURE_INPUT_ADDRESS + index).to_byte()
  }
  runtime.textures.upload(width, height, wrap, filter, pixels)
}

///|
// the textures the store holds: a released slot is not one
#export_name("texture_count")
pub fn texture_count() -> Int32 {
  runtime.textures.live()
}

///|
// the first entity that uses the texture in any slot, 0 when none does
#export_name("texture_referrer")
pub fn texture_referrer(id : Int32) -> Int32 {
  let world = active_world()
  let mut found = 0
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() {
      for slot in 0..<@core.TEXTURE_SLOT_COUNT {
        if entity.texture_slot(slot) == id {
          found = entity.id()
          break
        }
      }
      if found != 0 {
        break
      }
    }
  }
  found
}

///|
#export_name("texture_release")
pub fn texture_release(id : Int32) -> Int32 {
  if runtime.textures.get(id) is None {
    return @core.ERR_NOT_FOUND
  }
  if texture_referrer(id) != 0 {
    return @core.ERR_BUSY
  }
  stage_release_texture(id)
  runtime.textures.release(id)
}

///|
#export_name("texture_total_bytes")
pub fn texture_total_bytes() -> Int32 {
  runtime.textures.total_bytes()
}

///|
#export_name("texture_hash_low")
pub fn texture_hash_low(id : Int32) -> Int32 {
  match runtime.textures.get(id) {
    Some(texture) => hash_lo(texture.parameter_hash())
    None => 0
  }
}

///|
#export_name("texture_hash_high")
pub fn texture_hash_high(id : Int32) -> Int32 {
  match runtime.textures.get(id) {
    Some(texture) => hash_hi(texture.parameter_hash())
    None => 0
  }
}

///|
fn read_ml_field(length : Int32) -> FixedArray[Float] {
  let field = FixedArray::make(length, 0.0F)
  for i in 0..<length {
    field[i] = memory_load_f32(ML_INPUT_ADDRESS + i * 4)
  }
  field
}

///|
fn read_ml_reference(length : Int32) -> FixedArray[Float] {
  let field = FixedArray::make(length, 0.0F)
  for i in 0..<length {
    field[i] = memory_load_f32(ML_REFERENCE_ADDRESS + i * 4)
  }
  field
}

///|
fn write_ml_field(field : FixedArray[Float]) -> Unit {
  for i in 0..<field.length() {
    memory_store_f32(ML_OUTPUT_ADDRESS + i * 4, field[i])
  }
}

///|
#export_name("diffusion_reset")
pub fn diffusion_reset(seed : Int32) -> Int32 {
  runtime.diffusion_network = @core.DiffusionNetwork::new(
    seed.reinterpret_as_uint(),
  )
  runtime.diffusion_loss = 0.0F
  runtime.diffusion_initial_loss = 0.0F
  runtime.diffusion_best_loss = 0.0F
  runtime.diffusion_final_loss = 0.0F
  0
}

///|
#export_name("diffusion_loss")
pub fn diffusion_loss() -> Float {
  runtime.diffusion_loss
}

///|
#export_name("diffusion_initial_loss")
pub fn diffusion_initial_loss() -> Float {
  runtime.diffusion_initial_loss
}

///|
#export_name("diffusion_best_loss")
pub fn diffusion_best_loss() -> Float {
  runtime.diffusion_best_loss
}

///|
#export_name("diffusion_final_loss")
pub fn diffusion_final_loss() -> Float {
  runtime.diffusion_final_loss
}

///|
#export_name("diffusion_evaluate")
pub fn diffusion_evaluate(length : Int32) -> Float {
  if length < 1 || length > MAX_DIFFUSION_VALUES {
    return 1.0F
  }
  @core.diffusion_mse(read_ml_field(length), read_ml_reference(length))
}

///|
#export_name("diffusion_hash")
pub fn diffusion_hash() -> UInt64 {
  runtime.diffusion_network.parameter_hash()
}

///|
#export_name("diffusion_hash_low")
pub fn diffusion_hash_low() -> Int32 {
  hash_lo(runtime.diffusion_network.parameter_hash())
}

///|
#export_name("diffusion_hash_high")
pub fn diffusion_hash_high() -> Int32 {
  hash_hi(runtime.diffusion_network.parameter_hash())
}

///|
#export_name("diffusion_checkpoint")
pub fn diffusion_checkpoint() -> Int32 {
  let parameters = runtime.diffusion_network.export_parameters()
  for index in 0..<parameters.length() {
    memory_store_f32(ML_CHECKPOINT_ADDRESS + index * 4, parameters[index])
  }
  parameters.length()
}

///|
#export_name("diffusion_checkpoint_version")
pub fn diffusion_checkpoint_version() -> Int32 {
  @core.DIFFUSION_CHECKPOINT_VERSION
}

///|
#export_name("diffusion_parameter_count")
pub fn diffusion_parameter_count() -> Int32 {
  @core.DIFFUSION_PARAMETERS
}

///|
#export_name("diffusion_restore")
pub fn diffusion_restore(length : Int32) -> Int32 {
  if length != @core.DIFFUSION_PARAMETERS {
    return @core.ERR_INVALID_VALUE
  }
  let parameters = read_ml_field(length)
  if !runtime.diffusion_network.restore_parameters(parameters) {
    return @core.ERR_INVALID_VALUE
  }
  runtime.diffusion_loss = 0.0F
  runtime.diffusion_initial_loss = 0.0F
  runtime.diffusion_best_loss = 0.0F
  runtime.diffusion_final_loss = 0.0F
  0
}

///|
#export_name("diffusion_learn")
pub fn diffusion_learn(
  length : Int32,
  width : Int32,
  height : Int32,
  epochs : Int32,
  seed : Int32,
) -> Int32 {
  if length < 1 ||
    length > MAX_DIFFUSION_VALUES ||
    width <= 0 ||
    height <= 0 ||
    width * height != length ||
    epochs < 1 ||
    epochs > 4_096 {
    return @core.ERR_INVALID_VALUE
  }
  let clean = read_ml_field(length)
  let checker = @core.diffusion_field_checker(clean, width, height, 4)
  let stripes = @core.diffusion_field_stripes(clean, width, height, 3)
  let targets : FixedArray[FixedArray[Float]] = [
    clean, clean, clean, clean, clean, clean, checker, stripes,
  ]
  let noise_levels = (
    [0.0F, 0.12F, 0.24F, 0.35F, 0.18F, 0.35F, 0.25F, 0.2F] : FixedArray[Float])
  let mut total = 0.0F
  let mut initial_loss = 0.0F
  let mut best_loss = -1.0F
  let mut final_loss = 0.0F
  for epoch in 0..<epochs {
    let mut epoch_total = 0.0F
    for sample in 0..<8 {
      let sample_seed = seed.reinterpret_as_uint() +
        (epoch * 8 + sample).reinterpret_as_uint() * 2_654_435_761U
      let target = targets[sample]
      let noisy = if sample == 4 || sample == 5 || sample == 6 {
        @core.diffusion_noise_correlated(
          target,
          width,
          height,
          sample_seed,
          noise_levels[sample],
        )
      } else {
        @core.diffusion_noise(target, sample_seed, noise_levels[sample])
      }
      epoch_total += runtime.diffusion_network.train_field(
        noisy, target, width, height, 0.002F,
      )
    }
    final_loss = epoch_total / 8.0F
    if epoch == 0 {
      initial_loss = final_loss
    }
    if best_loss < 0.0F || final_loss < best_loss {
      best_loss = final_loss
    }
    total += final_loss
  }
  runtime.diffusion_loss = total / Float::from_int(epochs)
  runtime.diffusion_initial_loss = initial_loss
  runtime.diffusion_best_loss = best_loss
  runtime.diffusion_final_loss = final_loss
  0
}

///|
#export_name("diffusion_denoise")
pub fn diffusion_denoise(
  length : Int32,
  width : Int32,
  height : Int32,
  passes : Int32,
  strength : Int32,
) -> Int32 {
  if length < 1 ||
    length > MAX_DIFFUSION_VALUES ||
    width <= 0 ||
    height <= 0 ||
    width * height != length ||
    passes < 1 ||
    passes > 32 ||
    strength < 0 ||
    strength > 65_536 {
    return @core.ERR_INVALID_VALUE
  }
  let field = read_ml_field(length)
  let strengthFloat = Float::from_int(strength) / 65_536.0F
  let output = @core.diffusion_denoise(
    field,
    width,
    height,
    runtime.diffusion_network,
    passes,
    strengthFloat,
  )
  write_ml_field(output)
  0
}
