///|
pub const PROTOCOL_VERSION : Int32 = 22

///|
pub const PLAN_VERSION : Int32 = 23

///|
pub const FRAME_WIDTH : Int32 = 768

///|
pub const FRAME_HEIGHT : Int32 = 480

///|
pub const MAX_COMMAND_BYTES : Int32 = 4_096

///|
const INPUT_ADDRESS : Int32 = 524_288

///|
const PLAN_ADDRESS : Int32 = 1_048_576

///|
const INSTALL_ADDRESS : Int32 = 1_720_000

///|
const REQUEST_HEADER_WORDS : Int32 = 38

///|
const INSTALL_HEADER_WORDS : Int32 = 26

///|
const ENTITY_WORDS : Int32 = 57

///|
const PLAN_MAGIC : Int32 = 0x31524641

///|
const INSTALL_MAGIC : Int32 = 0x31494641

///|
const ML_INPUT_ADDRESS : Int32 = 1_572_864

///|
const ML_OUTPUT_ADDRESS : Int32 = 1_638_400

///|
const ML_REFERENCE_ADDRESS : Int32 = 1_654_976

///|
const ML_CHECKPOINT_ADDRESS : Int32 = 1_671_360

///|
const MESH_INPUT_ADDRESS : Int32 = 2_500_000

///|
const TEXTURE_INPUT_ADDRESS : Int32 = 3_000_000

///|
const MAX_DIFFUSION_VALUES : Int32 = 4_096

///|
extern "wasm" fn memory_load_u8(address : Int32) -> Int32 =
  #|(func (param i32) (result i32) local.get 0 i32.load8_u)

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
fn host_entity(
  id : Int32,
  shape : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  sx : Int32,
  sy : Int32,
  sz : Int32,
  rx : Int32,
  ry : Int32,
  rz : Int32,
  color : Int32,
  metallic : Int32,
  roughness : Int32,
  emissive : Int32,
  opacity : Int32,
  transmission : Int32,
  absorption : Int32,
  pattern : Int32,
  pattern_scale : Int32,
  clearcoat : Int32,
  mesh_id : Int32,
  texture_id : Int32,
  normal_texture_id : Int32,
  roughness_texture_id : Int32,
  emissive_texture_id : Int32,
  metallic_texture_id : Int32,
  parent_id : Int32,
  uv_scale_x : Int32,
  uv_scale_y : Int32,
  uv_offset_x : Int32,
  uv_offset_y : Int32,
) -> Unit = "agentfield" "entity"

///|
priv struct Runtime {
  mut world : @core.World
  mut candidate : @core.World?
  mut plan_length : Int32
  mut plan_hash : UInt64
  mut install_length : Int32
  mut install_hash : UInt64
  mut install_revision : Int32
  mut diffusion_network : @core.DiffusionNetwork
  mut diffusion_loss : Float
  mut diffusion_initial_loss : Float
  mut diffusion_best_loss : Float
  mut diffusion_final_loss : Float
  meshes : @core.MeshStore
  textures : @core.TextureStore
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
  diffusion_network: @core.DiffusionNetwork::new(1U),
  diffusion_loss: 0.0F,
  diffusion_initial_loss: 0.0F,
  diffusion_best_loss: 0.0F,
  diffusion_final_loss: 0.0F,
  meshes: @core.MeshStore::new(),
  textures: @core.TextureStore::new(),
}

///|
fn hash_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn f32_bits_q(value : Int32) -> Int32 {
  (Float::from_int(value) / Float::from_int(65_536)).reinterpret_as_int()
}

///|
fn hash_i32(hash : UInt64, value : Int32) -> UInt64 {
  hash_u64(hash, value.reinterpret_as_uint().to_uint64())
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
fn staged() -> Bool {
  match runtime.candidate {
    Some(_) => true
    None => false
  }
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
#export_name("frame_width")
pub fn frame_width() -> Int32 {
  FRAME_WIDTH
}

///|
#export_name("frame_height")
pub fn frame_height() -> Int32 {
  FRAME_HEIGHT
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
      runtime.candidate = Some(runtime.world.copy())
      @core.ERR_NONE
    }
  }
}

///|
#export_name("commit_revision")
pub fn commit_revision() -> Int32 {
  match runtime.candidate {
    Some(world) => {
      runtime.world = world
      runtime.candidate = None
      runtime.plan_length = 0
      runtime.plan_hash = 0UL
      runtime.install_length = 0
      runtime.install_hash = 0UL
      runtime.install_revision = 0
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
      @core.ERR_NONE
    }
    None => @core.ERR_NOT_FOUND
  }
}

///|
#export_name("apply")
pub fn apply(length : Int32) -> Int32 {
  if length < 1 || length > MAX_COMMAND_BYTES {
    return record_failure(@core.ERR_MALFORMED)
  }
  let input : FixedArray[Byte] = FixedArray::make(length, b'\x00')
  for i in 0..<length {
    input[i] = memory_load_u8(INPUT_ADDRESS + i).to_byte()
  }
  let candidate = active_copy()
  match @core.decode(input) {
    Err(code) => record_failure(code)
    Ok(command) => {
      let code = match command {
        @core.Command::SpawnMesh(mesh_id, _, _, _, _) =>
          if runtime.meshes.get(mesh_id) is None {
            @core.ERR_NOT_FOUND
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
  host_metric(1, PROTOCOL_VERSION)
  host_metric(2, world.sequence())
  host_metric(3, world.seed())
  host_metric(4, hash_lo(state_hash))
  host_metric(5, hash_hi(state_hash))
  host_metric(6, world.entity_count())
  host_metric(7, world.last_spawned())
  host_metric(8, world.last_error())
  host_metric(9, hash_lo(runtime.plan_hash))
  host_metric(10, hash_hi(runtime.plan_hash))
  host_metric(11, runtime.plan_length)
  host_metric(12, world.query_id())
  let camera = world.camera()
  host_metric(13, camera.position().x)
  host_metric(14, camera.position().y)
  host_metric(15, camera.position().z)
  host_metric(16, camera.target().x)
  host_metric(17, camera.target().y)
  host_metric(18, camera.target().z)
  host_metric(19, FRAME_WIDTH)
  host_metric(20, FRAME_HEIGHT)
  host_metric(21, if is_staged { 1 } else { 0 })
  host_metric(22, hash_lo(runtime.install_hash))
  host_metric(23, hash_hi(runtime.install_hash))
  host_metric(24, runtime.install_revision)
  host_metric(25, world.exposure())
  host_metric(26, world.ambient_color())
  host_metric(27, world.ambient_intensity())
  host_metric(28, world.ao_strength())
  host_metric(29, world.ao_radius())
  host_metric(30, world.bloom_strength())
  host_metric(31, world.bloom_threshold())
  host_metric(32, world.grade_saturation())
  host_metric(33, world.grade_contrast())
  host_metric(34, world.grade_vignette())
  host_metric(35, world.grade_lift())
  host_metric(36, world.grade_gamma())
  host_metric(37, world.grade_gain())
  host_metric(38, world.grade_tone())
  for i in 0..<@core.MAX_ENTITIES {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      host_entity(
        entity.id(),
        entity.shape(),
        position.x,
        position.y,
        position.z,
        scale.x,
        scale.y,
        scale.z,
        rotation.x,
        rotation.y,
        rotation.z,
        entity.color(),
        entity.metallic(),
        entity.roughness(),
        entity.emissive(),
        entity.opacity(),
        entity.transmission(),
        entity.absorption(),
        entity.pattern(),
        entity.pattern_scale(),
        entity.clearcoat(),
        entity.mesh_id(),
        entity.texture_id(),
        entity.normal_texture_id(),
        entity.roughness_texture_id(),
        entity.emissive_texture_id(),
        entity.metallic_texture_id(),
        entity.parent_id(),
        entity.uv_scale_x(),
        entity.uv_scale_y(),
        entity.uv_offset_x(),
        entity.uv_offset_y(),
      )
    }
  }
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
  emit_observation(active_copy(), staged())
  0
}

///|
#export_name("query")
pub fn query(pixel_x : Int32, pixel_y : Int32) -> Int32 {
  match runtime.candidate {
    Some(world) =>
      world.query_meshes(
        runtime.meshes,
        pixel_x,
        pixel_y,
        FRAME_WIDTH,
        FRAME_HEIGHT,
      )
    None =>
      runtime.world.query_meshes(
        runtime.meshes,
        pixel_x,
        pixel_y,
        FRAME_WIDTH,
        FRAME_HEIGHT,
      )
  }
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
  let world = active_copy()
  let is_staged = staged()
  let light = world.light_position()
  let mut count = 0
  let mut triangles = 0
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, 1)
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_i32(hash, light.x)
  hash = hash_i32(hash, light.y)
  hash = hash_i32(hash, light.z)
  hash = hash_i32(hash, world.light_color())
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
  for i in 0..<@core.MAX_ENTITIES {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      hash = hash_i32(hash, entity.id())
      hash = hash_i32(hash, entity.shape())
      hash = hash_i32(hash, f32_bits_q(position.x))
      hash = hash_i32(hash, f32_bits_q(position.y))
      hash = hash_i32(hash, f32_bits_q(position.z))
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
      hash = hash_i32(hash, entity.pattern())
      hash = hash_i32(hash, entity.pattern_scale())
      hash = hash_i32(hash, entity.clearcoat())
      hash = hash_i32(hash, entity.mesh_id())
      hash = hash_i32(hash, entity.texture_id())
      hash = hash_i32(hash, entity.normal_texture_id())
      hash = hash_i32(hash, entity.roughness_texture_id())
      hash = hash_i32(hash, entity.emissive_texture_id())
      hash = hash_i32(hash, entity.metallic_texture_id())
      if entity.texture_id() > 0 {
        match runtime.textures.get(entity.texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.normal_texture_id() > 0 {
        match runtime.textures.get(entity.normal_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.roughness_texture_id() > 0 {
        match runtime.textures.get(entity.roughness_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.emissive_texture_id() > 0 {
        match runtime.textures.get(entity.emissive_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.metallic_texture_id() > 0 {
        match runtime.textures.get(entity.metallic_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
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
          Some(mesh) => mesh.index_count() / 3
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
  write_install_word(4, hash_lo(hash))
  write_install_word(5, hash_hi(hash))
  write_install_word(6, if is_staged { 1 } else { 0 })
  write_install_word(7, triangles)
  write_install_word(8, light.x)
  write_install_word(9, light.y)
  write_install_word(10, light.z)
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
  let mut cursor = INSTALL_HEADER_WORDS
  for i in 0..<@core.MAX_ENTITIES {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      write_install_word(cursor, entity.id())
      write_install_word(cursor + 1, entity.shape())
      write_install_word(cursor + 2, f32_bits_q(position.x))
      write_install_word(cursor + 3, f32_bits_q(position.y))
      write_install_word(cursor + 4, f32_bits_q(position.z))
      write_install_word(cursor + 5, f32_bits_q(scale.x))
      write_install_word(cursor + 6, f32_bits_q(scale.y))
      write_install_word(cursor + 7, f32_bits_q(scale.z))
      write_install_word(cursor + 8, f32_bits_q(rotation.x))
      write_install_word(cursor + 9, f32_bits_q(rotation.y))
      write_install_word(cursor + 10, f32_bits_q(rotation.z))
      write_install_word(cursor + 11, entity.color())
      write_install_word(cursor + 12, f32_bits_q(entity.metallic()))
      write_install_word(cursor + 13, f32_bits_q(entity.roughness()))
      write_install_word(cursor + 14, f32_bits_q(entity.emissive()))
      write_install_word(cursor + 15, entity.pattern())
      write_install_word(cursor + 16, f32_bits_q(entity.pattern_scale()))
      write_install_word(cursor + 17, f32_bits_q(entity.clearcoat()))
      write_install_word(cursor + 18, entity.mesh_id())
      write_install_word(cursor + 19, entity.texture_id())
      write_install_word(cursor + 20, entity.normal_texture_id())
      write_install_word(cursor + 21, entity.roughness_texture_id())
      write_install_word(cursor + 22, entity.emissive_texture_id())
      write_install_word(cursor + 23, entity.parent_id())
      let model = world.world_matrix(i)
      let normal_matrix = model.normal_matrix()
      for index in 0..<16 {
        write_install_word(
          cursor + 24 + index,
          model.values[index].reinterpret_as_int(),
        )
      }
      for index in 0..<9 {
        write_install_word(
          cursor + 40 + index,
          normal_matrix[index].reinterpret_as_int(),
        )
      }
      write_install_word(cursor + 49, entity.uv_scale_x())
      write_install_word(cursor + 50, entity.uv_scale_y())
      write_install_word(cursor + 51, entity.uv_offset_x())
      write_install_word(cursor + 52, entity.uv_offset_y())
      write_install_word(cursor + 53, entity.metallic_texture_id())
      write_install_word(cursor + 54, f32_bits_q(entity.opacity()))
      write_install_word(cursor + 55, f32_bits_q(entity.transmission()))
      write_install_word(cursor + 56, f32_bits_q(entity.absorption()))
      cursor += ENTITY_WORDS
    }
  }
  runtime.install_hash = hash
  runtime.install_length = cursor * 4
  runtime.install_revision = world.sequence()
  hash
}

///|
#export_name("render")
pub fn render() -> Int32 {
  let install_hash = emit_install()
  let world = active_copy()
  let is_staged = staged()
  let camera = world.camera()
  let light = world.light_position()
  let mut count = 0
  let mut triangles = 0
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, PLAN_VERSION)
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, hash_lo(install_hash))
  hash = hash_i32(hash, hash_hi(install_hash))
  hash = hash_i32(hash, FRAME_WIDTH)
  hash = hash_i32(hash, FRAME_HEIGHT)
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_i32(hash, world.query_id())
  hash = hash_i32(hash, camera.position().x)
  hash = hash_i32(hash, camera.position().y)
  hash = hash_i32(hash, camera.position().z)
  hash = hash_i32(hash, camera.target().x)
  hash = hash_i32(hash, camera.target().y)
  hash = hash_i32(hash, camera.target().z)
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
  for i in 0..<@core.MAX_ENTITIES {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      hash = hash_i32(hash, entity.id())
      hash = hash_i32(hash, entity.shape())
      hash = hash_i32(hash, f32_bits_q(position.x))
      hash = hash_i32(hash, f32_bits_q(position.y))
      hash = hash_i32(hash, f32_bits_q(position.z))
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
      hash = hash_i32(hash, entity.pattern())
      hash = hash_i32(hash, entity.pattern_scale())
      hash = hash_i32(hash, entity.clearcoat())
      hash = hash_i32(hash, entity.mesh_id())
      hash = hash_i32(hash, entity.texture_id())
      hash = hash_i32(hash, entity.normal_texture_id())
      hash = hash_i32(hash, entity.roughness_texture_id())
      hash = hash_i32(hash, entity.emissive_texture_id())
      hash = hash_i32(hash, entity.metallic_texture_id())
      if entity.texture_id() > 0 {
        match runtime.textures.get(entity.texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.normal_texture_id() > 0 {
        match runtime.textures.get(entity.normal_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.roughness_texture_id() > 0 {
        match runtime.textures.get(entity.roughness_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.emissive_texture_id() > 0 {
        match runtime.textures.get(entity.emissive_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
        }
      }
      if entity.metallic_texture_id() > 0 {
        match runtime.textures.get(entity.metallic_texture_id()) {
          Some(texture) => {
            hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
            hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
          }
          None => ()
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
          Some(mesh) => mesh.index_count() / 3
          None => 0
        }
      } else {
        @core.shape_triangles(entity.shape())
      }
      count += 1
    }
  }
  write_word(0, PLAN_MAGIC)
  write_word(1, PLAN_VERSION)
  write_word(2, world.sequence())
  write_word(3, hash_lo(install_hash))
  write_word(4, hash_hi(install_hash))
  write_word(5, FRAME_WIDTH)
  write_word(6, FRAME_HEIGHT)
  write_word(7, world.query_id())
  write_word(8, if is_staged { 1 } else { 0 })
  write_word(9, camera.position().x)
  write_word(10, camera.position().y)
  write_word(11, camera.position().z)
  write_word(12, camera.target().x)
  write_word(13, camera.target().y)
  write_word(14, camera.target().z)
  write_word(15, light.x)
  write_word(16, light.y)
  write_word(17, light.z)
  write_word(18, world.light_color())
  write_word(19, count)
  write_word(20, triangles)
  write_word(21, 0)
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
  let mut cursor = REQUEST_HEADER_WORDS
  for i in 0..<@core.MAX_ENTITIES {
    let entity = world.entity(i)
    if entity.alive() {
      let position = entity.position()
      let scale = entity.scale()
      let rotation = entity.rotation()
      write_word(cursor, entity.id())
      write_word(cursor + 1, entity.shape())
      write_word(cursor + 2, f32_bits_q(position.x))
      write_word(cursor + 3, f32_bits_q(position.y))
      write_word(cursor + 4, f32_bits_q(position.z))
      write_word(cursor + 5, f32_bits_q(scale.x))
      write_word(cursor + 6, f32_bits_q(scale.y))
      write_word(cursor + 7, f32_bits_q(scale.z))
      write_word(cursor + 8, f32_bits_q(rotation.x))
      write_word(cursor + 9, f32_bits_q(rotation.y))
      write_word(cursor + 10, f32_bits_q(rotation.z))
      write_word(cursor + 11, entity.color())
      write_word(cursor + 12, f32_bits_q(entity.metallic()))
      write_word(cursor + 13, f32_bits_q(entity.roughness()))
      write_word(cursor + 14, f32_bits_q(entity.emissive()))
      write_word(cursor + 15, entity.pattern())
      write_word(cursor + 16, f32_bits_q(entity.pattern_scale()))
      write_word(cursor + 17, f32_bits_q(entity.clearcoat()))
      write_word(cursor + 18, entity.mesh_id())
      write_word(cursor + 19, entity.texture_id())
      write_word(cursor + 20, entity.normal_texture_id())
      write_word(cursor + 21, entity.roughness_texture_id())
      write_word(cursor + 22, entity.emissive_texture_id())
      write_word(cursor + 23, entity.parent_id())
      let model = world.world_matrix(i)
      let normal_matrix = model.normal_matrix()
      for index in 0..<16 {
        write_word(
          cursor + 24 + index,
          model.values[index].reinterpret_as_int(),
        )
      }
      for index in 0..<9 {
        write_word(
          cursor + 40 + index,
          normal_matrix[index].reinterpret_as_int(),
        )
      }
      write_word(cursor + 49, entity.uv_scale_x())
      write_word(cursor + 50, entity.uv_scale_y())
      write_word(cursor + 51, entity.uv_offset_x())
      write_word(cursor + 52, entity.uv_offset_y())
      write_word(cursor + 53, entity.metallic_texture_id())
      write_word(cursor + 54, f32_bits_q(entity.opacity()))
      write_word(cursor + 55, f32_bits_q(entity.transmission()))
      write_word(cursor + 56, f32_bits_q(entity.absorption()))
      cursor += ENTITY_WORDS
    }
  }
  runtime.plan_hash = hash
  runtime.plan_length = cursor * 4
  0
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
#export_name("mesh_count")
pub fn mesh_count() -> Int32 {
  runtime.meshes.count()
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
#export_name("texture_count")
pub fn texture_count() -> Int32 {
  runtime.textures.count()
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
