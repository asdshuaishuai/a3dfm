///|
pub const ONE : Float = 65_536.0F

///|
pub const INPUT_ADDRESS : Int32 = @core.INPUT_ADDRESS

///|
pub const ML_INPUT_ADDRESS : Int32 = @core.ML_INPUT_ADDRESS

///|
pub const ML_OUTPUT_ADDRESS : Int32 = @core.ML_OUTPUT_ADDRESS

///|
pub const ML_REFERENCE_ADDRESS : Int32 = @core.ML_REFERENCE_ADDRESS

///|
pub const ML_CHECKPOINT_ADDRESS : Int32 = @core.ML_CHECKPOINT_ADDRESS

///|
pub const MAX_MESH_VERTICES : Int32 = @core.MAX_MESH_VERTICES

///|
pub const MAX_MESH_INDICES : Int32 = @core.MAX_MESH_INDICES

///|
pub const DIFFUSION_PARAMETERS : Int32 = @core.DIFFUSION_PARAMETERS

///|
pub const INSTALL_MAGIC : Int32 = @core.INSTALL_MAGIC

///|
pub const PLAN_MAGIC : Int32 = @core.PLAN_MAGIC

///|
pub const INSTALL_HEADER_WORDS : Int32 = @core.INSTALL_HEADER_WORDS

///|
pub const REQUEST_HEADER_WORDS : Int32 = @core.REQUEST_HEADER_WORDS

///|
pub const ENTITY_WORDS : Int32 = @core.ENTITY_WORDS

///|
pub const MAX_DIFFUSION_VALUES : Int32 = @core.MAX_DIFFUSION_VALUES

///|
pub const MAX_TEXTURE_SET : Int32 = 8

///|
pub const MODEL_INPUT_ADDRESS : Int32 = @core.MODEL_INPUT_ADDRESS

///|
pub const METRIC_SLOTS : Int32 = @core.METRIC_SLOTS

///|
pub(all) suberror BridgeError {
  BridgeError(String)
}

///|
pub fn bridge_error(message : String) -> BridgeError {
  BridgeError(message)
}

///|
impl Show for BridgeError with fn output(self, logger) {
  match self {
    BridgeError(message) => logger.write_string(message)
  }
}

///|
pub(all) struct Vec3F {
  x : Float
  y : Float
  z : Float
}

///|
pub(all) struct Entity {
  id : Int32
  shape : Int32
  position : Vec3F
  scale : Vec3F
  rotation : Vec3F
  color : String
  metallic : Float
  roughness : Float
  emissive : Float
  opacity : Float
  transmission : Float
  specular : Float
  opacityMode : String
  absorption : Float
  pattern : Int32
  patternScale : Float
  clearcoat : Float
  meshId : Int32
  textureId : Int32
  normalTextureId : Int32
  roughnessTextureId : Int32
  emissiveTextureId : Int32
  metallicTextureId : Int32
  aoTextureId : Int32
  heightTextureId : Int32
  heightScale : Float
  scatter : Float
  parentId : Int32
  model : JsArray
  normalMatrix : JsArray
  uvScale : Vec3F
  uvOffset : Vec3F
  mut particleCount : Int32
  mut particleMatrices : JsValue
  mut label : String
}

///|
pub(all) struct MeshResource {
  id : Int32
  hashHex : String
  vertices : JsArray
  indices : JsArray
  vertexCount : Int32
  indexCount : Int32
  bake : JsValue
}

///|
pub(all) struct TextureResource {
  id : Int32
  hashHex : String
  width : Int32
  height : Int32
  wrap : Int32
  filter : Int32
  pixels : JsArray
}

///|
pub(all) struct Observation {
  protocol : Int32
  sequence : Int32
  seed : UInt32
  stateHash : UInt64
  stateHashHex : String
  entityCount : Int32
  lastSpawned : Int32
  lastBuiltMesh : Int32
  tick : Int32
  trackCount : Int32
  lampCount : Int32
  scatterCount : Int32
  frameWidth : Int32
  frameHeight : Int32
  lastError : Int32
  error : String?
  planHash : UInt64
  planHashHex : String
  planLength : Int32
  queryId : Int32
  camera : Camera
  resolution : JsArray
  staged : Bool
  installHash : UInt64
  installHashHex : String
  installRevision : Int32
  environment : Environment
  entities : JsArray
  diagnostics : JsArray
  simActive : Bool
  simTick : Int32
  simCheckpoints : Int32
  simStepsLast : Int32
  simDigestHex : String
  timeMode : String
  externalFeedDigest : JsValue
}

///|
pub(all) struct Camera {
  position : Vec3F
  target : Vec3F
  focal : Float
}

///|
pub(all) struct Light {
  position : Vec3F
  color : String
}

///|
pub(all) struct Environment {
  exposure : Float
  ambientColor : String
  ambientIntensity : Float
  aoStrength : Float
  aoRadius : Float
  bloomStrength : Float
  bloomThreshold : Float
  gradeSaturation : Float
  gradeContrast : Float
  gradeVignette : Float
  gradeLift : Float
  gradeGamma : Float
  gradeGain : Float
  gradeTone : Float
  skyStrength : Float
  shadowSoftness : Float
  ssrStrength : Float
  ambientModel : String
  lampShadows : Float
  skyBackground : Float
  haze : Float
  hazeDistance : Float
}

///|
pub(all) struct Lamp {
  id : Int32
  color : String
  intensity : Float
  position : Vec3F
}

///|
pub fn lamp_object(lamp : Lamp) -> JsObject {
  let object = js_object_new()
  js_set(object, "id", to_js(lamp.id))
  js_set(object, "color", to_js(lamp.color))
  js_set(object, "intensity", to_js(lamp.intensity))
  js_set(object, "position", to_js(lamp.position))
  object
}

///|
pub(all) struct InstallManifest {
  version : Int32
  revision : Int32
  entityCount : Int32
  triangles : Int32
  staged : Bool
  light : Light
  environment : Environment
  hash : UInt64
  hashHex : String
  meshes : JsArray
  textures : JsArray
  entities : JsArray
  lamps : JsArray
}

///|
pub(all) struct Installation {
  id : String
  revision : Int32
  hash : String
  capacity : Int32
}

///|
pub(all) struct RenderPlan {
  version : Int32
  revision : Int32
  installHash : UInt64
  installHashHex : String
  installation : Installation
  width : Int32
  height : Int32
  selectedId : Int32
  staged : Bool
  camera : Camera
  light : Light
  lamps : JsArray
  environment : Environment
  entityCount : Int32
  triangles : Int32
  tick : Int32
  tickRate : Int32
  snapshotHash : UInt64
  snapshotHashHex : String
  hash : UInt64
  hashHex : String
  draws : JsArray
  scatters : JsArray
  frameTextures : JsArray
  skyTable : JsValue
  skyScale : Float
  timeMode : String
  simVersion : Int32
  simDigestHex : String
  externalFeedDigest : JsValue
}

///|
pub(all) struct QueryResult {
  id : Int32
  observation : Observation
}

///|
pub(all) struct DiffusionResult {
  code : Int32
  loss : Float
  initialLoss : Float
  bestLoss : Float
  finalLoss : Float
  parameterHash : UInt64
  parameterHashHex : String
}

///|
pub(all) struct DiffusionEvaluation {
  code : Int32
  mse : Float
}

///|
pub(all) struct MeshUploadResult {
  code : Int32
  id : Int32
  hashHex : String
}

///|
pub(all) struct MeshBuildResult {
  code : Int32
  id : Int32
  hashHex : String
  vertexCount : Int32
  indexCount : Int32
  triangles : Int32
  bounds : JsArray
}

///|
pub(all) struct PaintResult {
  code : Int32
  id : Int32
  hashHex : String
  width : Int32
  height : Int32
  diagnostics : JsArray
  ms : Float
}

///|
pub(all) struct TextureUploadResult {
  code : Int32
  id : Int32
  hashHex : String
  width : Int32
  height : Int32
}

///|
pub(all) struct DenoiseResult {
  code : Int32
  values : JsArray
}

///|
pub(all) struct TransactionResult {
  result : JsValue
  state : Observation
}

///|
pub(all) struct HostState {
  metrics : FixedArray[Int32]
  meshes : Array[MeshResource]
  textures : Array[TextureResource]
}

///|
pub const PARTICLE_MAGIC : Int32 = @core.PARTICLE_MAGIC

///|
pub const PARTICLE_FLOATS : Int32 = @core.PARTICLE_FLOATS

///|
pub(all) struct EngineState {
  host : HostState
  exports : JsObject
  memory : WasmMemory
  mut last_code : Int32
  mut last_command : String
  mut last_config : JsValue
  mut last_message : String
  mut tx_error : Int32
  mut tx_message : String
  mut renderer : JsValue
  mut texture_specs : JsObject
  mut paint_specs : JsObject
  mut staged_mesh_count : Int32
  mut staged_texture_count : Int32
  mut staged_texture_specs : JsObject?
  mut staged_paint_specs : JsObject?
  mut paint_ms : Float
  mut manifest_revision : Int32
  mut manifest : InstallManifest?
  mut bake_ms : Float
  mut plan_valid : Bool
  mut plan_tick : Int32
  mut plan_revision : Int32
  mut plan_cache : RenderPlan?
  mut labels : Map[Int32, String]
  mut staged_labels : Map[Int32, String]?
  mut external_feed_hash : UInt64
  mut external_feed_count : Int32
  noise_keys : Array[String]
  noise_textures : Array[JsObject]
}

///|
pub fn Vec3F::zero() -> Vec3F {
  Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
}

///|
pub fn Vec3F::one() -> Vec3F {
  Vec3F::{ x: 1.0F, y: 1.0F, z: 1.0F, }
}

///|
pub fn fixed(value : Float) -> Int32 {
  @math.round(value.to_double() * 65_536.0).to_int()
}

///|
pub fn fixed_point(value : Int32) -> Float {
  Float::from_int(value) / ONE
}

///|
pub fn pad_left(value : String, width : Int32, fill : String) -> String {
  let mut result = value
  while result.length() < width {
    result = fill + result
  }
  result
}

///|
pub fn color_hex(value : Int32) -> String {
  "#" + pad_left((value & 0xFFFFFF).to_string(radix=16), 6, "0")
}

///|
pub fn hash_u64(low : Int32, high : Int32) -> UInt64 {
  (high.reinterpret_as_uint().to_uint64() << 32) |
  low.reinterpret_as_uint().to_uint64()
}

///|
pub fn hash_hex(value : UInt64) -> String {
  pad_left(value.to_string(radix=16), 16, "0")
}

///|
pub fn error_message(code : Int32) -> String? {
  if code == @core.ERR_NONE {
    None
  } else {
    Some(
      match code {
        @core.ERR_MALFORMED => "malformed command"
        @core.ERR_UNKNOWN_COMMAND => "unknown command"
        @core.ERR_CAPACITY => "a capacity limit is reached"
        @core.ERR_NOT_FOUND => "entity not found"
        @core.ERR_INVALID_VALUE => "invalid value"
        @core.ERR_CAMERA => "invalid camera"
        @core.ERR_BUSY => "revision already active"
        @core.ERR_SIM_BUDGET => "simulation step budget exceeded"
        _ => "unknown error"
      },
    )
  }
}

///|
pub fn command_buffer(size : Int32) -> FixedArray[Byte] {
  FixedArray::make(size, b'\x00')
}

///|
pub fn put_u8(buffer : FixedArray[Byte], index : Int32, value : Int32) -> Unit {
  buffer[index] = (value & 0xFF).to_byte()
}

///|
pub fn put_u32(
  buffer : FixedArray[Byte],
  index : Int32,
  value : UInt32,
) -> Unit {
  put_u8(buffer, index, value.reinterpret_as_int())
  put_u8(buffer, index + 1, (value >> 8).reinterpret_as_int())
  put_u8(buffer, index + 2, (value >> 16).reinterpret_as_int())
  put_u8(buffer, index + 3, (value >> 24).reinterpret_as_int())
}

///|
pub fn put_i32(buffer : FixedArray[Byte], index : Int32, value : Int32) -> Unit {
  put_u32(buffer, index, value.reinterpret_as_uint())
}

///|
pub fn put_vec3(
  buffer : FixedArray[Byte],
  index : Int32,
  value : Vec3F,
) -> Unit {
  put_i32(buffer, index, fixed(value.x))
  put_i32(buffer, index + 4, fixed(value.y))
  put_i32(buffer, index + 8, fixed(value.z))
}

///|
pub fn put_color(
  buffer : FixedArray[Byte],
  index : Int32,
  value : Int32,
) -> Unit {
  put_u8(buffer, index, (value >> 16) & 0xFF)
  put_u8(buffer, index + 1, (value >> 8) & 0xFF)
  put_u8(buffer, index + 2, value & 0xFF)
}

///|
pub fn word(view : JsDataView, index : Int32) -> Int32 {
  view_i32(view, index * 4)
}

///|
pub fn float_word(view : JsDataView, index : Int32) -> Float {
  view_f32(view, index * 4)
}

///|
pub fn render_vec3(view : JsDataView, index : Int32) -> Vec3F {
  Vec3F::{
    x: float_word(view, index),
    y: float_word(view, index + 1),
    z: float_word(view, index + 2),
  }
}

///|
pub fn fixed_vec3(view : JsDataView, index : Int32) -> Vec3F {
  Vec3F::{
    x: fixed_point(word(view, index)),
    y: fixed_point(word(view, index + 1)),
    z: fixed_point(word(view, index + 2)),
  }
}

///|
pub fn read_entity(
  view : JsDataView,
  cursor : Int32,
  with_matrices~ : Bool = true,
) -> Entity {
  let model = if with_matrices {
    let model_values : Array[Float] = []
    for index in 0..<16 {
      model_values.push(float_word(view, cursor + @core.ENT_MODEL + index))
    }
    js_array_from(model_values)
  } else {
    js_array_new()
  }
  let normal_matrix = if with_matrices {
    let normal_values : Array[Float] = []
    for index in 0..<9 {
      normal_values.push(
        float_word(view, cursor + @core.ENT_NORMAL_MATRIX + index),
      )
    }
    js_array_from(normal_values)
  } else {
    js_array_new()
  }
  Entity::{
    id: word(view, cursor + @core.ENT_ID),
    shape: word(view, cursor + @core.ENT_SHAPE),
    position: render_vec3(view, cursor + @core.ENT_POS_X),
    scale: render_vec3(view, cursor + @core.ENT_SCALE_X),
    rotation: render_vec3(view, cursor + @core.ENT_ROT_X),
    color: color_hex(word(view, cursor + @core.ENT_COLOR)),
    metallic: float_word(view, cursor + @core.ENT_METALLIC),
    roughness: float_word(view, cursor + @core.ENT_ROUGHNESS),
    emissive: float_word(view, cursor + @core.ENT_EMISSIVE),
    pattern: word(view, cursor + @core.ENT_PATTERN),
    patternScale: float_word(view, cursor + @core.ENT_PATTERN_SCALE),
    clearcoat: float_word(view, cursor + @core.ENT_CLEARCOAT),
    meshId: word(view, cursor + @core.ENT_MESH_ID),
    textureId: word(view, cursor + @core.ENT_TEX_COLOR),
    normalTextureId: word(view, cursor + @core.ENT_TEX_NORMAL),
    roughnessTextureId: word(view, cursor + @core.ENT_TEX_ROUGHNESS),
    emissiveTextureId: word(view, cursor + @core.ENT_TEX_EMISSIVE),
    parentId: word(view, cursor + @core.ENT_PARENT_ID),
    model,
    normalMatrix: normal_matrix,
    uvScale: Vec3F::{
      x: fixed_point(word(view, cursor + @core.ENT_UV_SCALE_X)),
      y: fixed_point(word(view, cursor + @core.ENT_UV_SCALE_Y)),
      z: 0.0F,
    },
    uvOffset: Vec3F::{
      x: fixed_point(word(view, cursor + @core.ENT_UV_OFFSET_X)),
      y: fixed_point(word(view, cursor + @core.ENT_UV_OFFSET_Y)),
      z: 0.0F,
    },
    particleCount: 0,
    particleMatrices: js_null(),
    label: "",
    metallicTextureId: word(view, cursor + @core.ENT_TEX_METALLIC),
    opacity: float_word(view, cursor + @core.ENT_OPACITY),
    transmission: float_word(view, cursor + @core.ENT_TRANSMISSION),
    absorption: float_word(view, cursor + @core.ENT_ABSORPTION),
    specular: float_word(view, cursor + @core.ENT_SPECULAR),
    opacityMode: opacity_mode_name(word(view, cursor + @core.ENT_OPACITY_MODE)),
    aoTextureId: word(view, cursor + @core.ENT_TEX_AO),
    heightTextureId: word(view, cursor + @core.ENT_TEX_HEIGHT),
    heightScale: float_word(view, cursor + @core.ENT_HEIGHT_SCALE),
    scatter: float_word(view, cursor + @core.ENT_SCATTER),
  }
}

///|
pub fn js_int_or(value : JsValue, default : Int32) -> Int32 {
  if js_is_undefined(value) {
    default
  } else {
    from_js(value)
  }
}

///|
pub fn js_float_or(value : JsValue, default : Float) -> Float {
  if js_is_undefined(value) {
    default
  } else {
    from_js(value)
  }
}

///|
pub fn js_string_or(value : JsValue, default : String) -> String {
  if js_is_undefined(value) {
    default
  } else {
    from_js(value)
  }
}

///|
pub fn config_object(value : JsValue) -> JsObject {
  if js_is_undefined(value) {
    js_object_new()
  } else {
    from_js(value)
  }
}

///|
pub fn config_vec3(config : JsObject, key : String, default : Vec3F) -> Vec3F {
  let value = js_get(to_js(config), key)
  if js_is_undefined(value) {
    default
  } else {
    js_vec3(value)
  }
}

///|
pub fn js_ints(value : JsValue) -> Array[Int32] {
  let result : Array[Int32] = []
  for index in 0..<js_array_length(value) {
    result.push(from_js(js_array_get(value, index)))
  }
  result
}

///|
pub fn js_numbers(value : JsValue) -> Array[Float] {
  let result : Array[Float] = []
  for index in 0..<js_array_length(value) {
    result.push(from_js(js_array_get(value, index)))
  }
  result
}

///|
pub fn js_vec2(value : JsValue) -> Vec3F {
  if js_is_array(value) {
    Vec3F::{
      x: from_js(js_array_get(value, 0)),
      y: from_js(js_array_get(value, 1)),
      z: 0.0F,
    }
  } else {
    Vec3F::{
      x: from_js(js_get(value, "x")),
      y: from_js(js_get(value, "y")),
      z: 0.0F,
    }
  }
}

///|
pub fn js_vec3(value : JsValue) -> Vec3F {
  if js_is_array(value) {
    let array = js_numbers(value)
    Vec3F::{ x: array[0], y: array[1], z: array[2], }
  } else {
    Vec3F::{
      x: from_js(js_get(value, "x")),
      y: from_js(js_get(value, "y")),
      z: from_js(js_get(value, "z")),
    }
  }
}

///|
pub fn[T] js_array_from(values : Array[T]) -> JsArray {
  let result = js_array_new()
  for value in values {
    js_array_push(result, to_js(value))
  }
  result
}

///|
pub fn opacity_mode_name(code : Int32) -> String {
  if code == @core.OPACITY_OPAQUE {
    "opaque"
  } else if code == @core.OPACITY_CUTOUT {
    "cutout"
  } else if code == @core.OPACITY_ADDITIVE {
    "additive"
  } else {
    "auto"
  }
}

///|
pub fn opacity_mode_code(name : String) -> Int32 {
  if name == "opaque" {
    @core.OPACITY_OPAQUE
  } else if name == "cutout" {
    @core.OPACITY_CUTOUT
  } else if name == "additive" {
    @core.OPACITY_ADDITIVE
  } else {
    @core.OPACITY_AUTO
  }
}
