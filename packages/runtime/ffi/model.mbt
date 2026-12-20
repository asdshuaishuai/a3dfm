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
pub const INSTALL_STRUCTURE : Int32 = @core.INSTALL_STRUCTURE

///|
pub const REQUEST_STRUCTURE : Int32 = @core.REQUEST_STRUCTURE

///|
pub const REQUEST_CULLED : Int32 = @core.REQUEST_CULLED

///|
pub const CULLED_WORDS : Int32 = @core.CULLED_WORDS

///|
pub const SPACE_TIME_WORDS : Int32 = @core.SPACE_TIME_WORDS

///|
pub const CELESTIAL_WORDS : Int32 = @core.CELESTIAL_WORDS

///|
pub const ENTITY_WORDS : Int32 = @core.ENTITY_WORDS

///|
pub const PLAN_RECORD_WORDS : Int32 = @core.PLAN_RECORD_WORDS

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
// the key light's shadow box, in the light's own frame (the light looking at
// the render origin): where its axis stands, how wide it is, how near and how
// far it reaches in front of the light, the world size of one of its texels,
// and whether the frame had something to fit it to
pub(all) struct PlanShadowBox {
  centre : Vec3F
  half : Float
  near : Float
  far : Float
  texel : Float
  fitted : Bool
}

///|
// a position of the world frame as the page reads and writes it: a double per
// axis, which holds every Q16.16 step of the world exactly
pub(all) struct Vec3D {
  x : Double
  y : Double
  z : Double
}

///|
pub fn Vec3D::zero() -> Vec3D {
  Vec3D::{ x: 0.0, y: 0.0, z: 0.0, }
}

///|
pub(all) struct Entity {
  id : Int32
  shape : Int32
  position : Vec3D
  scale : Vec3F
  rotation : Vec3F
  color : String
  metallic : Float
  roughness : Float
  emissive : Float
  opacity : Float
  transmission : Float
  ior : Float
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
  shellEdge : Float
  shellRim : Float
  lineWidth : Float
  shading : Int32
  toonSoftness : Float
  outlineWidth : Float
  outlineColor : String
  anisotropy : Float
  anisotropyRotation : Float
  lightRampTextureId : Int32
  boneBase : Int32
  parentId : Int32
  model : JsArray
  normalMatrix : JsArray
  uvScale : Vec3F
  uvOffset : Vec3F
  mut particleCount : Int32
  mut particleMatrices : JsValue
  mut label : String
  // mixed where the plan's words are read (read_entity): which draws may share
  // an instanced draw, and what became of this draw's matrices this frame. The
  // grouping used to spell both out again from the fields above, as a string
  // of them and as a 64-bit mix
  groupKeyLo : Int32
  groupKeyHi : Int32
  matrixHashLo : Int32
  matrixHashHi : Int32
}

///|
pub(all) struct MeshResource {
  id : Int32
  hashHex : String
  topology : String
  vertices : JsArray
  indices : JsArray
  vertexCount : Int32
  indexCount : Int32
  bake : JsValue
  colours : JsValue
  bones : JsValue
  skin : JsValue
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
  capacity : Int32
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
  anchor : Vec3D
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
  spaceTime : JsValue
  celestial : JsValue
}

///|
// the outcome of a batch: every op ran and the revision was committed, or the
// op at failedOp was rejected and the whole revision went back
pub(all) struct SceneBatch {
  code : Int32
  ops : Int32
  failedOp : Int32
  failedMethod : String
  joined : Bool
  created : JsArray
  canonical : JsValue
  error : String?
  diagnostics : JsArray
  state : Observation
}

///|
// the outcome of an improvement run: how many candidates were tried and taken,
// what stopped it, the baseline and the best score with their metrics, and one
// entry per candidate with its verdict and hashes
pub(all) struct RsiResult {
  code : Int32
  error : String?
  candidates : Int32
  accepted : Int32
  rounds : Int32
  stopped : String
  baseline : JsValue
  best : JsValue
  history : JsArray
  state : Observation
  diagnostics : JsArray
  ms : Float
}

///|
pub(all) struct Camera {
  position : Vec3D
  target : Vec3D
  focal : Float
}

///|
pub(all) struct Light {
  position : Vec3D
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
  colourSpace : String
  brdfModel : String
  lampShadows : Float
  skyBackground : Float
  haze : Float
  hazeDistance : Float
  starField : Float
  aperture : Float
  focus : Float
  autoExposure : Float
}

///|
pub(all) struct Lamp {
  id : Int32
  color : String
  intensity : Float
  position : Vec3D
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
// a space-time structure on its carrier: the place where geometry stops being flat
pub(all) struct SpaceTime {
  id : Int32
  position : Vec3F
  radius : Float
  extent : Float
  metric : String
}

///|
pub fn space_time_object(structure : SpaceTime) -> JsObject {
  let object = js_object_new()
  js_set(object, "id", to_js(structure.id))
  js_set(object, "position", to_js(structure.position))
  js_set(object, "radius", to_js(structure.radius))
  js_set(object, "extent", to_js(structure.extent))
  js_set(object, "metric", to_js(structure.metric))
  object
}

///|
// celestial matter inside a structure: `axis` is the pole of an accretion disk,
// `time` the seconds its flow has run and `loop` the seconds it repeats after
pub(all) struct Celestial {
  id : Int32
  kind : String
  axis : Vec3F
  inner : Float
  outer : Float
  temperature : Int32
  brightness : Float
  timeScale : Float
  loop_seconds : Float
  time : Float
  turbulence : Float
}

///|
pub fn celestial_object(matter : Celestial) -> JsObject {
  let object = js_object_new()
  js_set(object, "id", to_js(matter.id))
  js_set(object, "kind", to_js(matter.kind))
  js_set(object, "axis", to_js(matter.axis))
  js_set(object, "inner", to_js(matter.inner))
  js_set(object, "outer", to_js(matter.outer))
  js_set(object, "temperature", to_js(matter.temperature))
  js_set(object, "brightness", to_js(matter.brightness))
  js_set(object, "timeScale", to_js(matter.timeScale))
  js_set(object, "loop", to_js(matter.loop_seconds))
  js_set(object, "time", to_js(matter.time))
  js_set(object, "turbulence", to_js(matter.turbulence))
  object
}

///|
pub(all) struct InstallManifest {
  version : Int32
  revision : Int32
  entityCount : Int32
  capacity : Int32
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
  spaceTime : JsValue
  celestial : JsValue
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
  origin : Vec3D
  camera : Camera
  light : Light
  lamps : JsArray
  environment : Environment
  entityCount : Int32
  // the entities the frame leaves out, after the draws and in the same words:
  // their evaluated state is still in the plan, the renderer does not draw them
  mut culled : JsArray
  mut culledReady : Bool
  culledCount : Int32
  triangles : Int32
  tick : Int32
  tickRate : Int32
  snapshotHash : UInt64
  snapshotHashHex : String
  hash : UInt64
  hashHex : String
  // the entity objects of the frame, made the first time a tool reads them: the
  // renderer reads the words below and no object is made per entity
  mut draws : JsArray
  mut drawsReady : Bool
  // the plan region as this plan read it, a copy of its own: the words, the
  // same bytes as floats, and per draw how many particles stand for it and
  // where their matrices are
  words : JsValue
  floats : JsValue
  particleCounts : JsValue
  particles : JsValue
  // the blocks of the frame's draws (emit_clusters in the wasm host), the
  // region's words as the plan read them: per record, which of its mesh's
  // blocks the passes that look through the camera draw and which those that
  // look through the light do. Null when the host wrote none for this plan
  clusters : JsValue
  scatters : JsArray
  frameTextures : JsArray
  skyTable : JsValue
  skyScale : Float
  timeMode : String
  simVersion : Int32
  simDigestHex : String
  externalFeedDigest : JsValue
  spaceTime : JsValue
  celestial : JsValue
  bones : JsValue
  // the key light's shadow box as the frame fitted it (ShadowBox on the core
  // side): what the renderers build their shadow matrix from
  shadowBox : PlanShadowBox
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
  diagnostics : JsArray
}

///|
pub(all) struct MeshBuildResult {
  code : Int32
  id : Int32
  hashHex : String
  topology : String
  vertexCount : Int32
  indexCount : Int32
  triangles : Int32
  bounds : JsArray
  diagnostics : JsArray
}

///|
pub(all) struct ReleaseResult {
  code : Int32
  diagnostics : JsArray
}

///|
pub(all) struct CanonicalDigest {
  version : Int32
  protocol : Int32
  staged : Bool
  tick : Int32
  sequence : Int32
  code : Int32
  worldSha256 : String
  installSha256 : String
  planSha256 : String
  ms : Float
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

///|
// A bone in a skeleton declaration: the entity id, its parent in the same
// declaration, the name motion refers to, the part class and the optional
// joint limits.
pub(all) struct SkeletonBone {
  id : Int32
  parent : Int32
  name : String
  part : String
  joint : String
  axis : Vec3F
  limit_low : Float
  limit_high : Float
  pitch : Float
  has_joint : Bool
}

///|
pub(all) struct Skeleton {
  target : Int32
  bones : Array[SkeletonBone]
}

///|
// what one bind computed, kept for skeletonReport: the weights are in the mesh
// itself (the skin), this is the report of how they came out.
pub(all) struct BindReport {
  mesh : Int32
  target : Int32
  vertices : Int32
  bones : Int32
  max_influences : Int32
  weight_low : Float
  weight_high : Float
  unweighted : Int32
  components : Int32
  rigid_components : Int32
  cross_component_vertices : Int32
  probe_rotations : Int32
  probe_stretch_p99 : Float
  probe_rigid_error : Float
}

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
  mut staged_host_meshes : Array[MeshResource]?
  mut staged_host_textures : Array[TextureResource]?
  mut staged_release : Bool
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
  // the worst relative area stretch of a mesh for every mesh content it was read on,
  // and whether the uv square gives that content's charts area: a reading of the
  // content alone, which a mesh changed every tick would otherwise repeat every tick
  mut uv_stretches : Map[String, (Float, Bool)]
  // the authoring skeletons, keyed by their target entity, and the reports of
  // the binds they produced; neither is core world state: the skin is
  mut skeletons : Map[Int32, Skeleton]
  mut bind_reports : Map[Int32, BindReport]
  mut staged_skeletons : Map[Int32, Skeleton]?
  mut staged_bind_reports : Map[Int32, BindReport]?
  mut external_feed_hash : UInt64
  mut external_feed_count : Int32
  noise_keys : Array[String]
  noise_textures : Array[JsObject]
  // the atlas of the engine's tables as it was last composed, the number the
  // engine stamped on the sky's table then, and its peak
  mut sky_table_atlas : JsValue
  mut sky_table_serial : Int32
  mut sky_table_scale : Float
  mut observed : FixedArray[Int32]
  // where each entity id's record starts in `observed`, and the label name it
  // was last said with: ids only grow, so the snapshot is found through a map
  // and never indexed by the id itself
  mut observed_ids : Map[Int32, Int32]
  mut observed_names : Map[Int32, String]
  mut observed_valid : Bool
  mut last_diagnostics : JsArray
  mut failed_command : String
  mut failed_message : String
  mut failed_code : Int32
  mut served_revision : Int32
  mut served_tick : Int32
  mut served_install : UInt64
  mut still_revision : Int32
  mut still_tick : Int32
  mut still_install : UInt64
  mut staged_tick : Int32
  mut staged_feed_hash : UInt64
  mut staged_feed_count : Int32
  mut tx_open : Bool
}

///|
// the compact observation: the state as text, a delta against the previous one
pub(all) struct ObservationText {
  text : String
  sequence : Int32
  revision : Int32
  tick : Int32
  staged : Bool
  stateHashHex : String
  planHashHex : String
  installHashHex : String
  lastError : Int32
  error : String?
  diagnostics : JsArray
  changed : JsArray
  added : JsArray
  removed : JsArray
  unchanged : Int32
  planRevision : Int32
  planTick : Int32
  planStale : Bool
  stillRevision : Int32
  stillTick : Int32
  stillStale : Bool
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
let not_a_number : Float = Float::reinterpret_from_int(0x7FC00000)

///|
pub let outside_every_range : Int32 = 2_147_483_647

///|
// a value that is not finite, or does not fit the word, is encoded outside every
// parameter's range, so the core rejects it as it rejects 99 for a coordinate
pub fn fixed(value : Float) -> Int32 {
  let scaled = value.to_double() * 65_536.0
  if scaled == scaled && scaled >= -2_147_483_648.0 && scaled < 2_147_483_647.5 {
    @math.round(scaled).to_int()
  } else {
    outside_every_range
  }
}

///|
// past 2^53 a double no longer counts the Q16.16 steps one by one, so a
// position beyond it is encoded outside every range instead of rounded
pub let outside_every_wide_range : Int64 = 9_223_372_036_854_775_807L

///|
// a position of the world frame: the number times 65 536, rounded, in an Int64
pub fn fixed64(value : Double) -> Int64 {
  let scaled = value * 65_536.0
  if scaled == scaled &&
    scaled >= -9_007_199_254_740_992.0 &&
    scaled < 9_007_199_254_740_992.0 {
    @math.round(scaled).to_int64()
  } else {
    outside_every_wide_range
  }
}

///|
// an Int64 out of its low and high word
pub fn place64(low : Int32, high : Int32) -> Int64 {
  (low.reinterpret_as_uint().to_uint64() |
  (high.reinterpret_as_uint().to_uint64() << 32)).reinterpret_as_int64()
}

///|
// a world position axis in Q16.16 back as a number: exact, the axis being
// inside 2^53
pub fn wide_point(low : Int32, high : Int32) -> Double {
  place64(low, high).to_double() / 65_536.0
}

///|
// a position as three low and high word pairs
pub fn world_vec3(view : JsDataView, index : Int32) -> Vec3D {
  Vec3D::{
    x: wide_point(word(view, index), word(view, index + 1)),
    y: wide_point(word(view, index + 2), word(view, index + 3)),
    z: wide_point(word(view, index + 4), word(view, index + 5)),
  }
}

///|
// a position relative to another, both read as Int64 and subtracted before
// either becomes a number
pub fn place_minus(view : JsDataView, index : Int32, origin : Int32) -> Double {
  let place = place64(word(view, index), word(view, index + 1))
  let base = place64(word(view, origin), word(view, origin + 1))
  (place - base).to_double() / 65_536.0
}

///|
pub fn relative_vec3(view : JsDataView, index : Int32, origin : Int32) -> Vec3D {
  Vec3D::{
    x: place_minus(view, index, origin),
    y: place_minus(view, index + 2, origin + 2),
    z: place_minus(view, index + 4, origin + 4),
  }
}

///|
pub fn fixed_point(value : Int32) -> Float {
  Float::from_int(value) / ONE
}

///|
fn js_number_or_nan(value : JsValue) -> Float {
  if js_is_number(value) {
    from_js(value)
  } else {
    not_a_number
  }
}

///|
fn js_array_number(value : JsValue, index : Int32) -> Float {
  if index < js_array_length(value) {
    js_number_or_nan(js_array_get(value, index))
  } else {
    not_a_number
  }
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
        @core.ERR_BUSY => "still in use"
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
pub fn put_i64(buffer : FixedArray[Byte], index : Int32, value : Int64) -> Unit {
  put_i32(buffer, index, (value & 0xFFFF_FFFFL).to_int())
  put_i32(buffer, index + 4, (value >> 32).to_int())
}

///|
// a world position: three axes of eight bytes each, low word first
pub fn put_place(
  buffer : FixedArray[Byte],
  index : Int32,
  value : Vec3D,
) -> Unit {
  put_i64(buffer, index, fixed64(value.x))
  put_i64(buffer, index + 8, fixed64(value.y))
  put_i64(buffer, index + 16, fixed64(value.z))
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
pub fn fixed_vec3d(view : JsDataView, index : Int32) -> Vec3D {
  Vec3D::{
    x: word(view, index).to_double() / 65_536.0,
    y: word(view, index + 1).to_double() / 65_536.0,
    z: word(view, index + 2).to_double() / 65_536.0,
  }
}

///|
// a plan position: the f32 of each axis, its zero word skipped
pub fn render_vec3d(view : JsDataView, index : Int32) -> Vec3D {
  Vec3D::{
    x: float_word(view, index).to_double(),
    y: float_word(view, index + 2).to_double(),
    z: float_word(view, index + 4).to_double(),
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
// two 32-bit words used as one 64-bit accumulator: a word is mixed into both,
// the low one through a bijection and the high one by a wrapping multiply and
// add. Per frame and per entity there is no 64-bit arithmetic here, which the
// JS backend performs on big integers, and no string is built
pub struct Pair {
  mut lo : Int32
  mut hi : Int32
}

///|
pub fn Pair::new(lo : Int32, hi : Int32) -> Pair {
  Pair::{ lo, hi, }
}

///|
pub fn Pair::mix(self : Pair, value : Int32) -> Unit {
  self.lo = mix_low(self.lo, value)
  self.hi = self.hi * 0x1E3779B1 + value
}

///|
// the sixteen hex digits of a pair, the high word first
pub fn Pair::hex(self : Pair) -> String {
  pad_left(self.hi.reinterpret_as_uint().to_string(radix=16), 8, "0") +
  pad_left(self.lo.reinterpret_as_uint().to_string(radix=16), 8, "0")
}

///|
// one word into the low half of a pair: a bijection, so two keys differ in it
// whenever the words that made them differ
pub fn mix_low(low : Int32, value : Int32) -> Int32 {
  let mut x = low ^ value
  x = x ^ (x >> 16)
  x = x * 0x7FEB352D
  x = x ^ (x >> 15)
  x = x * 0x746CA68B
  x ^ (x >> 16)
}

///|
// which draws may share an instanced draw: the plan words that decide how a
// draw is shaded, mixed into two 32-bit words. This is the bridge's spelling of
// the key: the wasm host mixes the same, from the same words with the same
// constants, when it writes a record (record_key), and a plan's record carries
// the two words. The grouping reads them there; this is what read_entity mixes
// for a record that carries none, an observation's or an installation's, and
// what the tests hold the host's spelling against. The two words are held in
// locals: a pair object per entity per frame was a tenth of what the grouping
// costs
pub fn plan_group_key(words : JsInt32Array, base : Int32) -> (Int32, Int32) {
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  let shape = i32_get(words, base + @core.ENT_SHAPE)
  // a built-in shape never shares a key with a mesh: the shape sits below every mesh id
  let first = if shape == @core.SHAPE_MESH {
    i32_get(words, base + @core.ENT_MESH_ID)
  } else {
    shape - 1000
  }
  lo = mix_low(lo, first)
  hi = hi * 0x1E3779B1 + first
  let w = i32_get(words, base + @core.ENT_TEX_COLOR)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_NORMAL)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_ROUGHNESS)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_EMISSIVE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_METALLIC)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_AO)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_HEIGHT)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TEX_LIGHT_RAMP)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_BONE_BASE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_COLOR)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_METALLIC)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_ROUGHNESS)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_EMISSIVE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_OPACITY)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TRANSMISSION)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_ABSORPTION)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_PATTERN)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_PATTERN_SCALE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_CLEARCOAT)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_SPECULAR)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_OPACITY_MODE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_HEIGHT_SCALE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_SCATTER)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_SHELL_EDGE)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_SHELL_RIM)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_LINE_WIDTH)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_SHADING)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_TOON_SOFTNESS)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_OUTLINE_WIDTH)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_OUTLINE_COLOR)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_ANISOTROPY)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = i32_get(words, base + @core.ENT_ANISOTROPY_ROTATION)
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let ior = i32_get(words, base + @core.ENT_IOR)
  if ior != 1.5F.reinterpret_as_int() {
    lo = mix_low(lo, ior)
    hi = hi * 0x1E3779B1 + ior
  }
  let w = fixed_point(i32_get(words, base + @core.ENT_UV_SCALE_X)).reinterpret_as_int()
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = fixed_point(i32_get(words, base + @core.ENT_UV_SCALE_Y)).reinterpret_as_int()
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = fixed_point(i32_get(words, base + @core.ENT_UV_OFFSET_X)).reinterpret_as_int()
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  let w = fixed_point(i32_get(words, base + @core.ENT_UV_OFFSET_Y)).reinterpret_as_int()
  lo = mix_low(lo, w)
  hi = hi * 0x1E3779B1 + w
  (lo, hi)
}

///|
// what became of a draw's matrices this frame: its sixteen model floats and
// nine normal-matrix floats, mixed into two 32-bit words. A plan's record
// carries them (record_matrix_key in the wasm host mixes them as it writes);
// this is the same spelling, for the records that carry none and for the tests
pub fn plan_matrix_hash(words : JsInt32Array, base : Int32) -> (Int32, Int32) {
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  for index in 0..<25 {
    let w = i32_get(words, base + @core.ENT_MODEL + index)
    lo = mix_low(lo, w)
    hi = hi * 0x1E3779B1 + w
  }
  (lo, hi)
}

///|
pub fn read_entity(
  view : JsDataView,
  cursor : Int32,
  with_matrices~ : Bool = true,
  world_position~ : Bool = true,
  keyed~ : Bool = false,
) -> Entity {
  // a plan's record carries its group key and its matrix hash, mixed where it
  // was written by the two functions below; any other record has them mixed
  // here, the same way from the same words, so the objects a tool reads and
  // the groups the renderer draws cannot disagree
  let words = view_words(view, cursor, @core.ENTITY_WORDS)
  let (key_lo, key_hi) = if keyed {
    (
      word(view, cursor + @core.ENT_KEY_LO),
      word(view, cursor + @core.ENT_KEY_HI),
    )
  } else {
    plan_group_key(words, 0)
  }
  let (matrix_lo, matrix_hi) = if !with_matrices {
    (0x6A09E667, 0x3C6EF372)
  } else if keyed {
    (
      word(view, cursor + @core.ENT_MATRIX_LO),
      word(view, cursor + @core.ENT_MATRIX_HI),
    )
  } else {
    plan_matrix_hash(words, 0)
  }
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
  let shape = word(view, cursor + @core.ENT_SHAPE)
  let mesh_id = word(view, cursor + @core.ENT_MESH_ID)
  let texture_id = word(view, cursor + @core.ENT_TEX_COLOR)
  let normal_texture_id = word(view, cursor + @core.ENT_TEX_NORMAL)
  let roughness_texture_id = word(view, cursor + @core.ENT_TEX_ROUGHNESS)
  let emissive_texture_id = word(view, cursor + @core.ENT_TEX_EMISSIVE)
  let metallic_texture_id = word(view, cursor + @core.ENT_TEX_METALLIC)
  let ao_texture_id = word(view, cursor + @core.ENT_TEX_AO)
  let height_texture_id = word(view, cursor + @core.ENT_TEX_HEIGHT)
  let bone_base = word(view, cursor + @core.ENT_BONE_BASE)
  let color_word = word(view, cursor + @core.ENT_COLOR)
  let metallic = float_word(view, cursor + @core.ENT_METALLIC)
  let roughness = float_word(view, cursor + @core.ENT_ROUGHNESS)
  let emissive = float_word(view, cursor + @core.ENT_EMISSIVE)
  let opacity = float_word(view, cursor + @core.ENT_OPACITY)
  let transmission = float_word(view, cursor + @core.ENT_TRANSMISSION)
  let absorption = float_word(view, cursor + @core.ENT_ABSORPTION)
  let pattern = word(view, cursor + @core.ENT_PATTERN)
  let pattern_scale = float_word(view, cursor + @core.ENT_PATTERN_SCALE)
  let clearcoat = float_word(view, cursor + @core.ENT_CLEARCOAT)
  let ior = float_word(view, cursor + @core.ENT_IOR)
  let specular = float_word(view, cursor + @core.ENT_SPECULAR)
  let opacity_mode = word(view, cursor + @core.ENT_OPACITY_MODE)
  let height_scale = float_word(view, cursor + @core.ENT_HEIGHT_SCALE)
  let scatter = float_word(view, cursor + @core.ENT_SCATTER)
  let shell_edge = float_word(view, cursor + @core.ENT_SHELL_EDGE)
  let shell_rim = float_word(view, cursor + @core.ENT_SHELL_RIM)
  let line_width = float_word(view, cursor + @core.ENT_LINE_WIDTH)
  let shading = word(view, cursor + @core.ENT_SHADING)
  let toon_softness = float_word(view, cursor + @core.ENT_TOON_SOFTNESS)
  let outline_width = float_word(view, cursor + @core.ENT_OUTLINE_WIDTH)
  let outline_color = word(view, cursor + @core.ENT_OUTLINE_COLOR)
  let anisotropy = float_word(view, cursor + @core.ENT_ANISOTROPY)
  let anisotropy_rotation = float_word(
    view,
    cursor + @core.ENT_ANISOTROPY_ROTATION,
  )
  let light_ramp_texture_id = word(view, cursor + @core.ENT_TEX_LIGHT_RAMP)
  let uv_scale_x = fixed_point(word(view, cursor + @core.ENT_UV_SCALE_X))
  let uv_scale_y = fixed_point(word(view, cursor + @core.ENT_UV_SCALE_Y))
  let uv_offset_x = fixed_point(word(view, cursor + @core.ENT_UV_OFFSET_X))
  let uv_offset_y = fixed_point(word(view, cursor + @core.ENT_UV_OFFSET_Y))
  Entity::{
    id: word(view, cursor + @core.ENT_ID),
    shape,
    position: if world_position {
      world_vec3(view, cursor + @core.ENT_POS_X)
    } else {
      render_vec3d(view, cursor + @core.ENT_POS_X)
    },
    scale: render_vec3(view, cursor + @core.ENT_SCALE_X),
    rotation: render_vec3(view, cursor + @core.ENT_ROT_X),
    color: color_hex(color_word),
    metallic,
    roughness,
    emissive,
    pattern,
    patternScale: pattern_scale,
    clearcoat,
    meshId: mesh_id,
    textureId: texture_id,
    normalTextureId: normal_texture_id,
    roughnessTextureId: roughness_texture_id,
    emissiveTextureId: emissive_texture_id,
    parentId: word(view, cursor + @core.ENT_PARENT_ID),
    model,
    normalMatrix: normal_matrix,
    uvScale: Vec3F::{ x: uv_scale_x, y: uv_scale_y, z: 0.0F, },
    uvOffset: Vec3F::{ x: uv_offset_x, y: uv_offset_y, z: 0.0F, },
    particleCount: 0,
    particleMatrices: js_null(),
    label: "",
    metallicTextureId: metallic_texture_id,
    opacity,
    transmission,
    ior,
    absorption,
    specular,
    opacityMode: opacity_mode_name(opacity_mode),
    aoTextureId: ao_texture_id,
    heightTextureId: height_texture_id,
    heightScale: height_scale,
    scatter,
    shellEdge: shell_edge,
    shellRim: shell_rim,
    lineWidth: line_width,
    shading,
    toonSoftness: toon_softness,
    outlineWidth: outline_width,
    outlineColor: color_hex(outline_color),
    anisotropy,
    anisotropyRotation: anisotropy_rotation,
    lightRampTextureId: light_ramp_texture_id,
    boneBase: bone_base,
    groupKeyLo: key_lo,
    groupKeyHi: key_hi,
    matrixHashLo: matrix_lo,
    matrixHashHi: matrix_hi,
  }
}

///|
pub fn js_int_or(value : JsValue, default : Int32) -> Int32 {
  if js_is_undefined(value) {
    default
  } else {
    js_whole(value)
  }
}

///|
// A boolean is a flag read as a count. Anything else that is not a number,
// does not fit an Int32 or is not a whole one becomes a word outside every
// range: the core then rejects the command instead of reading NaN as zero,
// wrapping modulo 2^32, or cutting 8.5 down to 8. The schema says which
// parameters are counts, and a fraction in one of them is a mistake that
// used to be made silently (AGT-10)
pub fn js_whole(value : JsValue) -> Int32 {
  if js_is_bool(value) {
    if from_js(value) {
      1
    } else {
      0
    }
  } else if js_is_number(value) {
    let number : Double = from_js(value)
    if number >= -2_147_483_648.0 && number < 2_147_483_647.0 {
      let whole = number.to_int()
      if number == whole.to_double() {
        whole
      } else {
        outside_every_range
      }
    } else {
      outside_every_range
    }
  } else {
    outside_every_range
  }
}

///|
pub fn js_float_or(value : JsValue, default : Float) -> Float {
  if js_is_undefined(value) {
    default
  } else {
    js_number_or_nan(value)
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
    result.push(js_whole(js_array_get(value, index)))
  }
  result
}

///|
pub fn js_numbers(value : JsValue) -> Array[Float] {
  let result : Array[Float] = []
  for index in 0..<js_array_length(value) {
    result.push(js_number_or_nan(js_array_get(value, index)))
  }
  result
}

///|
pub fn js_vec2(value : JsValue) -> Vec3F {
  if js_is_array(value) {
    Vec3F::{
      x: js_array_number(value, 0),
      y: js_array_number(value, 1),
      z: 0.0F,
    }
  } else if js_is_null(value) {
    Vec3F::{ x: not_a_number, y: not_a_number, z: 0.0F, }
  } else {
    Vec3F::{
      x: js_number_or_nan(js_get(value, "x")),
      y: js_number_or_nan(js_get(value, "y")),
      z: 0.0F,
    }
  }
}

///|
pub fn js_double_or_nan(value : JsValue) -> Double {
  if js_is_number(value) {
    from_js(value)
  } else {
    not_a_number.to_double()
  }
}

///|
// a position off the page: read as a double, so every step the world can hold
// arrives as it was written
pub fn js_place(value : JsValue) -> Vec3D {
  if js_is_array(value) {
    Vec3D::{
      x: js_double_or_nan(js_array_get(value, 0)),
      y: js_double_or_nan(js_array_get(value, 1)),
      z: js_double_or_nan(js_array_get(value, 2)),
    }
  } else if js_is_null(value) {
    Vec3D::{
      x: not_a_number.to_double(),
      y: not_a_number.to_double(),
      z: not_a_number.to_double(),
    }
  } else {
    Vec3D::{
      x: js_double_or_nan(js_get(value, "x")),
      y: js_double_or_nan(js_get(value, "y")),
      z: js_double_or_nan(js_get(value, "z")),
    }
  }
}

///|
pub fn config_place(config : JsObject, key : String) -> Vec3D {
  let value = js_get(to_js(config), key)
  if js_is_undefined(value) {
    Vec3D::zero()
  } else {
    js_place(value)
  }
}

///|
pub fn js_vec3(value : JsValue) -> Vec3F {
  if js_is_array(value) {
    Vec3F::{
      x: js_array_number(value, 0),
      y: js_array_number(value, 1),
      z: js_array_number(value, 2),
    }
  } else if js_is_null(value) {
    Vec3F::{ x: not_a_number, y: not_a_number, z: not_a_number, }
  } else {
    Vec3F::{
      x: js_number_or_nan(js_get(value, "x")),
      y: js_number_or_nan(js_get(value, "y")),
      z: js_number_or_nan(js_get(value, "z")),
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
  } else if code == @core.OPACITY_HIDDEN {
    "hidden"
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
  } else if name == "hidden" {
    @core.OPACITY_HIDDEN
  } else {
    @core.OPACITY_AUTO
  }
}
