///|
pub using @renderer {normalize, orb_mesh, subtract}

///|
#export_name("build_render_graph")
pub fn build_render_graph(plan : JsValue) -> JsObject {
  @renderer.build_render_graph(plan)
}

///|
#export_name("linear_color")
pub fn linear_color(hex : String) -> JsArray {
  @renderer.linear_color(hex)
}

///|
#export_name("draw_base_color")
pub fn draw_base_color(draw : JsValue, selected : JsValue) -> JsArray {
  @renderer.draw_base_color(draw, selected)
}

///|
#export_name("light_view_projection")
pub fn light_view_projection(plan : JsValue) -> JsFloat32Array {
  @renderer.light_view_projection(plan)
}

///|
#export_name("camera_view_projection")
pub fn camera_view_projection(plan : JsValue) -> JsFloat32Array {
  @renderer.camera_view_projection(plan)
}

///|
#export_name("build_mip_chain")
pub fn build_mip_chain(
  pixels : JsValue,
  width : Int32,
  height : Int32,
) -> JsArray {
  @renderer.build_mip_chain(pixels, width, height)
}

///|
#export_name("linear_color_as")
pub fn linear_color_as(hex : String, colour_space : Int32) -> JsArray {
  @renderer.linear_color_as(hex, colour_space)
}

///|
#export_name("build_mip_chain_linear")
pub fn build_mip_chain_linear(
  pixels : JsValue,
  width : Int32,
  height : Int32,
) -> JsArray {
  @renderer.build_mip_chain_of(pixels, width, height, true)
}

///|
#export_name("build_instance_groups")
pub fn build_instance_groups(plan : JsValue) -> JsArray {
  @renderer.build_instance_groups(plan)
}

///|
// the tick a face of the scene probe shows at `tick` on a stride
#export_name("probe_face_tick")
pub fn probe_face_tick(tick : Int32, face : Int32, stride : Int32) -> Int32 {
  @renderer.probe_face_tick(tick, face, stride)
}

///|
// the stride a statement gets for the one it asked for, and the ticks the six faces show
#export_name("probe_round")
pub fn probe_round(tick : Int32, stride : Int32) -> JsObject {
  let taken = @renderer.probe_stride_taken(stride)
  let ticks : Array[JsValue] = []
  for face in 0..<6 {
    ticks.push(to_js(@renderer.probe_face_tick(tick, face, taken)))
  }
  let report = js_object_new()
  js_set(report, "stride", to_js(taken))
  js_set(report, "ticks", to_js(js_array_from(ticks)))
  report
}

///|
#export_name("orb_mesh")
pub fn export_orb_mesh() -> JsObject {
  @renderer.orb_mesh()
}

///|
#export_name("shadow_instance_groups")
pub fn shadow_instance_groups(plan : JsValue) -> JsArray {
  @renderer.shadow_instance_groups(plan)
}

///|
// the two keys of a record as the bridge spells them, for the tests: a plan's
// record carries the keys the wasm host mixed, and the two spellings are one
#export_name("record_keys")
pub fn record_keys(words : JsValue, base : Int32) -> JsArray {
  let typed : JsInt32Array = from_js(words)
  let (lo, hi) = plan_group_key(typed, base)
  let (matrix_lo, matrix_hi) = plan_matrix_hash(typed, base)
  js_array_from([lo, hi, matrix_lo, matrix_hi])
}

///|
// single source of truth for ABI layout and capacity constants exported to tests and tools
#export_name("abi_constants")
pub fn abi_constants() -> JsObject {
  let info = js_object_new()
  js_set(info, "protocolVersion", to_js(@core.PROTOCOL_VERSION))
  js_set(info, "planVersion", to_js(@core.PLAN_VERSION))
  js_set(info, "requestHeaderWords", to_js(@core.REQUEST_HEADER_WORDS))
  js_set(info, "installHeaderWords", to_js(@core.INSTALL_HEADER_WORDS))
  js_set(info, "entityWords", to_js(@core.ENTITY_WORDS))
  js_set(info, "planRecordWords", to_js(@core.PLAN_RECORD_WORDS))
  js_set(info, "culledWords", to_js(@core.CULLED_WORDS))
  js_set(info, "metricSlots", to_js(@core.METRIC_SLOTS))
  js_set(info, "maxEntities", to_js(@core.MAX_ENTITIES))
  js_set(info, "maxMeshes", to_js(@core.MAX_MESHES))
  js_set(info, "maxTextures", to_js(@core.MAX_TEXTURES))
  js_set(info, "maxTracks", to_js(@core.MAX_TRACKS))
  js_set(info, "maxLamps", to_js(@core.MAX_LAMPS))
  js_set(info, "maxSimStepsPerCall", to_js(@core.MAX_SIM_STEPS_PER_CALL))
  js_set(info, "simCarryFloor", to_js(@core.SIM_CARRY_FLOOR))
  js_set(info, "simCarryCells", to_js(@core.SIM_CARRY_CELLS))
  js_set(info, "simStepIsotropic", to_js(@core.SIM_STEP_ISOTROPIC))
  js_set(info, "simStepAnisotropic", to_js(@core.SIM_STEP_ANISOTROPIC))
  js_set(info, "simStepAdvect", to_js(@core.SIM_STEP_ADVECT))
  info
}

///|
#export_name("create_meshes")
pub fn create_meshes() -> JsArray {
  @renderer.create_meshes()
}

///|
#export_name("create_webgpu_renderer")
pub fn create_webgpu_renderer(canvas : JsValue) -> JsPromise[JsValue] {
  @renderer.create_webgpu_renderer(canvas)
}

///|
#export_name("create_webgl2_renderer")
pub fn create_webgl2_renderer(canvas : JsValue) -> JsValue {
  @renderer.create_webgl2_renderer(canvas)
}

///|
// the lighting core as both shader sets read it: every function's GLSL and its
// WGSL, emitted from the one source the renderer shades by
#export_name("shader_core")
pub fn shader_core() -> JsObject {
  let core = js_object_new()
  let glsl = js_object_new()
  let wgsl = js_object_new()
  for name in @renderer.core_names() {
    js_set(glsl, name, to_js(@renderer.core_glsl([name])))
    js_set(wgsl, name, to_js(@renderer.core_wgsl([name])))
  }
  js_set(core, "glsl", to_js(glsl))
  js_set(core, "wgsl", to_js(wgsl))
  core
}

///|
// every module the WebGPU renderer creates: the `wgsl` check compiles these, as they are
#export_name("wgsl_shaders")
pub fn wgsl_shaders() -> JsObject {
  let shaders = js_object_new()
  for (name, text) in @renderer.wgsl_shaders() {
    js_set(shaders, name, to_js(text))
  }
  shaders
}

///|
// the uniform block as its table lays it: a field's name, kind, count and where it starts
#export_name("uniform_layout")
pub fn uniform_layout() -> JsArray {
  let layout : Array[JsValue] = []
  let fields = @renderer.uniform_fields()
  let offsets = @renderer.uniform_offsets()
  for index in 0..<fields.length() {
    let field = fields[index]
    let entry = js_object_new()
    js_set(entry, "name", to_js(field.name))
    js_set(entry, "kind", to_js(field.kind))
    js_set(entry, "count", to_js(field.count))
    js_set(entry, "offset", to_js(offsets[index]))
    layout.push(to_js(entry))
  }
  js_array_from(layout)
}

///|
// the offsets the writer names, each with the field it stands for; and the block's size
#export_name("uniform_named")
pub fn uniform_named() -> JsArray {
  let named : Array[JsValue] = []
  for (field, offset) in @renderer.uniform_named() {
    named.push(to_js(js_array_from([to_js(field), to_js(offset)])))
  }
  js_array_from(named)
}

///|
#export_name("uniform_block_floats")
pub fn uniform_block_floats() -> Int32 {
  @renderer.uniform_block_floats()
}

///|
// every lever a quality statement names, with what it does and the `features` key that
// says what came of it: the reference an agent reads is written from this table
#export_name("quality_levers")
pub fn quality_levers() -> JsArray {
  let levers : Array[JsValue] = []
  for lever in @renderer.quality_levers() {
    let entry = js_object_new()
    js_set(entry, "name", to_js(lever.name))
    js_set(entry, "kind", to_js(lever.kind))
    js_set(entry, "about", to_js(lever.about))
    js_set(entry, "feature", to_js(lever.feature))
    levers.push(to_js(entry))
  }
  js_array_from(levers)
}

///|
#export_name("temporal_state_new")
pub fn temporal_state_new() -> @renderer.TemporalState {
  @renderer.temporal_state_new()
}

///|
#export_name("temporal_history_weight")
pub fn temporal_history_weight(frames : Int32) -> Float {
  @renderer.temporal_history_weight(frames)
}

///|
#export_name("temporal_frame")
pub fn temporal_frame(
  state : @renderer.TemporalState,
  tick : Int32,
  install : String,
  output_width : Int32,
  output_height : Int32,
  scene_width : Int32,
  scene_height : Int32,
) -> Float {
  @renderer.temporal_frame(
    state, tick, install, output_width, output_height, scene_width, scene_height,
  )
}

///|
#export_name("temporal_wanted")
pub fn temporal_wanted(
  state : @renderer.TemporalState,
  still : Bool,
  width : Int32,
  height : Int32,
) -> Bool {
  @renderer.temporal_wanted(state, still, width, height)
}

///|
#export_name("temporal_begin")
pub fn temporal_begin(
  state : @renderer.TemporalState,
  tick : Int32,
  install : String,
  output_width : Int32,
  output_height : Int32,
  scene_width : Int32,
  scene_height : Int32,
) -> Bool {
  @renderer.temporal_begin(
    state, tick, install, output_width, output_height, scene_width, scene_height,
  )
}

///|
#export_name("temporal_weight")
pub fn temporal_weight(state : @renderer.TemporalState) -> Float {
  @renderer.temporal_weight(state)
}

///|
#export_name("temporal_jitter")
pub fn temporal_jitter(index : Int32) -> JsArray {
  let (x, y) = @renderer.temporal_jitter(index)
  js_array_from([to_js(x), to_js(y)])
}

///|
// what a frame asks of the two resources in the cost model's units, and what it costs on
// the GPU the model was calibrated on, pass by pass: frame_cost(plan, installManifest(), tier)
#export_name("frame_cost")
pub fn frame_cost(
  plan : JsValue,
  manifest : JsValue,
  tier : JsValue,
) -> JsValue {
  js_result(
    Ok(@renderer.frame_cost(plan, manifest, tier)) catch {
      error => Err(error)
    },
  )
}

///|
#export_name("cost_statement")
pub fn cost_statement() -> JsObject {
  @renderer.cost_statement()
}
