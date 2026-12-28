///|
priv struct AppState {
  mut canvas : JsObject
  backend : JsObject
  render_state : JsObject
  observation : JsObject
  adapter_text : JsObject
  selection_text : JsObject
  receipt_text : JsObject
  rsi_text : JsObject
  ml_text : JsObject
  stats : JsObject
  stages : JsObject
  mut engine : JsValue
  mut renderer : JsValue
  mut selected_id : Int32
  mut receipt : JsValue
  mut pointer : JsValue
  mut webgpu_error : JsValue
  mut recovering : Bool
  mut canvas_tainted : Bool
  mut guard_left : Int32
  mut guard_failed : Bool
  mut uncaptured : Int32
  mut uncaptured_first : String
  mut guard_uncaptured : Int32
  mut resize_listening : Bool
  mut render_graph : JsValue
  mut diffusion_result : JsValue
  mut playing : Bool
  mut play_from : Int32
  mut play_length : Int32
  mut play_started : Float
  mut shown_tick : Int32
  tick_text : JsObject
  play_button : JsObject
  scrubber : JsObject
  tick_readout : JsObject
  sheet : JsObject
  time_text : JsObject
  physics_text : JsObject
  mut physics : JsValue
  mut pool : PoolSurface?
  mut pelican : PelRig?
  texture_cache : JsObject
  mesh_cache : JsObject
  mut current_scene : String
  mut render_at_original : JsValue
  mut lens_shot : Int32
  mut style_ramp_id : Int32
  scene_code : JsObject
  scene_title : JsObject
  scene_summary : JsObject
  drawer : JsObject
  drawer_toggle : JsObject
  still_samples : JsObject
  still_aperture : JsObject
  still_focus : JsObject
  mut quality : String
  mut quality_auto : Bool
  quality_state : QualityState
  mut quality_stamp : Float
  mut quality_pinned : Bool
  mut frame_scale : Float
  mut indirect_stride : Int32
  mut frame_pin_width : Int32
  mut frame_pin_height : Int32
  mut frame_base_width : Int32
  mut frame_base_height : Int32
  quality_text : JsObject
  still_status : JsObject
}

///|
fn call_engine(
  state : AppState,
  name : String,
  arguments : Array[JsValue],
) -> JsValue {
  js_apply(js_get(state.engine, name), state.engine, js_array_from(arguments))
}

///|
fn call_renderer(
  state : AppState,
  name : String,
  arguments : Array[JsValue],
) -> JsValue {
  js_apply(
    js_get(state.renderer, name),
    state.renderer,
    js_array_from(arguments),
  )
}

///|
fn engine_do(
  state : AppState,
  name : String,
  arguments : Array[JsValue],
) -> Unit {
  ignore(call_engine(state, name, arguments))
}

///|
fn renderer_do(
  state : AppState,
  name : String,
  arguments : Array[JsValue],
) -> Unit {
  ignore(call_renderer(state, name, arguments))
}

///|
fn render_frame(state : AppState, plan : JsValue) -> Unit {
  state.render_graph = to_js(build_render_graph(plan))
  // a frame the guard looks at is wrapped in a scope that keeps its validation errors
  let guarded = guard_armed(state)
  if guarded {
    ignore(call_device(state, "pushErrorScope", [to_js("validation")]))
  }
  renderer_do(state, "render", [plan, state.render_graph])
  if guarded {
    guard_close(state)
  }
}

///|
fn set_stage(state : AppState, name : String, value : String) -> Unit {
  dom_set_dataset(from_js(js_get(to_js(state.stages), name)), "state", value)
}

///|
fn reset_stages(state : AppState) -> Unit {
  for name in ["write", "validate", "render", "observe", "revise", "deliver"] {
    set_stage(state, name, "idle")
  }
}

///|
fn set_stat(state : AppState, name : String, value : String) -> Unit {
  dom_set_text(from_js(js_get(to_js(state.stats), name)), value)
}

///|
fn find_entity(entities : JsValue, id : Int32) -> JsValue {
  for index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, index)
    if js_int(entity, "id") == id {
      return entity
    }
  }
  js_null()
}

///|
fn update_ui(state : AppState, observation : JsValue) -> Unit {
  let plan = call_engine(state, "renderPlan", [])
  let backend : String = from_js(js_get(state.renderer, "backend"))
  set_stat(state, "backend", backend)
  set_stat(state, "entities", js_int(observation, "entityCount").to_string())
  set_stat(state, "triangles", js_int(plan, "triangles").to_string())
  set_stat(state, "revision", js_int(observation, "sequence").to_string())
  set_stat(state, "tick", js_int(observation, "tick").to_string())
  set_stat(
    state,
    "staged",
    if js_bool(observation, "staged") {
      "是"
    } else {
      "否"
    },
  )
  set_stat(state, "stateHash", js_string(observation, "stateHashHex"))
  set_stat(state, "planHash", js_string(plan, "hashHex"))
  set_stat(state, "query", js_int(observation, "queryId").to_string())
  let error = js_get(observation, "error")
  set_stat(
    state,
    "error",
    if js_is_undefined(error) || js_is_null(error) {
      "无"
    } else {
      from_js(error)
    },
  )
  let selected = find_entity(js_get(observation, "entities"), state.selected_id)
  if js_is_null(selected) {
    dom_set_text(state.selection_text, "未选择实体")
  } else {
    let shape = shape_label(js_int(selected, "shape"))
    let position = js_get(selected, "position")
    let rotation = js_get(selected, "rotation")
    let text = "#\{js_int(selected, "id")} · \{shape} · position \{fixed2(js_float(position, "x"))}, \{fixed2(js_float(position, "y"))}, \{fixed2(js_float(position, "z"))} · rotation \{fixed2(js_float(rotation, "x"))}, \{fixed2(js_float(rotation, "y"))}, \{fixed2(js_float(rotation, "z"))} · metallic \{fixed2(js_float(selected, "metallic"))} roughness \{fixed2(js_float(selected, "roughness"))} emissive \{fixed2(js_float(selected, "emissive"))} pattern \{js_int(selected, "pattern")} clearcoat \{fixed2(js_float(selected, "clearcoat"))}"
    dom_set_text(state.selection_text, text)
  }
  let serializable = js_clone_object(observation)
  js_set(
    serializable,
    "stateHash",
    to_js(js_string(observation, "stateHashHex")),
  )
  js_set(serializable, "planHash", to_js(js_string(observation, "planHashHex")))
  js_set(
    serializable,
    "installHash",
    to_js(js_string(observation, "installHashHex")),
  )
  dom_set_text(state.observation, json_stringify(to_js(serializable)))
}

///|
fn draw_state(state : AppState, active : Bool) -> JsValue {
  stop_playback(state)
  let plan = call_engine(state, "renderPlan", [])
  render_frame(state, plan)
  set_stage(state, "validate", "done")
  set_stage(state, "render", "done")
  set_stage(state, "observe", "done")
  let observation = call_engine(
    state,
    if active {
      "observeActive"
    } else {
      "observe"
    },
    [],
  )
  update_ui(state, observation)
  ignore(run_physics_check(state))
  plan
}

///|
fn vec3_array(value : Vec3F) -> JsArray {
  js_array_from([value.x, value.y, value.z])
}

///|
fn spawn_config(
  shape : String,
  position : Vec3F,
  scale : Vec3F,
  rotation : Vec3F,
  color : Int32,
) -> JsObject {
  let config = js_object_new()
  js_set(config, "shape", to_js(shape))
  js_set(config, "position", to_js(vec3_array(position)))
  js_set(config, "scale", to_js(vec3_array(scale)))
  js_set(config, "rotation", to_js(vec3_array(rotation)))
  js_set(config, "color", to_js(color))
  config
}

///|
fn shape_label(shape : Int32) -> String {
  match shape {
    @core.SHAPE_ORB => "orb"
    @core.SHAPE_TORUS => "torus"
    @core.SHAPE_CYLINDER => "cylinder"
    _ => "cube"
  }
}

///|
fn transact(state : AppState, action : () -> Unit) -> JsValue {
  call_engine(state, "transact", [to_js(action)])
}

///|
fn build_showcase_scene(state : AppState, id : String) -> Unit {
  match id {
    "lens" => build_scene_02_lens(state)
    "forge" => build_scene_03_forge(state)
    "gallery" => build_scene_04_gallery(state)
    "orrery" => build_scene_05_orrery(state)
    "physics" => build_scene_06_physics(state)
    "atmosphere" => build_scene_07_atmosphere(state)
    "atrium" => build_scene_08_atrium(state)
    "solar" => build_scene_09_solar(state)
    "assembly" => build_scene_10_assembly(state)
    "pelican" => build_scene_11_pelican(state)
    "blackhole" => build_scene_12_blackhole(state)
    "city" => build_scene_13_city(state)
    "yggdrasil" => build_scene_14_yggdrasil(state)
    "rain" => build_scene_15_rain(state)
    "flange" => build_scene_16_flange(state)
    _ => build_scene_01_studio(state)
  }
}

///|
fn sync_scene_chrome(state : AppState, meta : SceneMeta) -> Unit {
  let total = shown_scenes().length()
  dom_set_text(
    state.scene_code,
    if meta.hidden {
      "\{meta.code} / \{total} · 未公开"
    } else {
      "\{meta.code} / \{total}"
    },
  )
  dom_set_text(state.scene_title, meta.title)
  dom_set_text(state.scene_summary, meta.summary)
  dom_set_value(state.still_samples, meta.still_samples.to_string())
  dom_set_value(state.still_aperture, fixed3(meta.still_aperture))
  dom_set_value(state.still_focus, fixed2(meta.still_focus))
  dom_set_text(state.still_status, "")
  let max_tick = if meta.play_length > 1 { meta.play_length } else { 0 }
  dom_set_attr(state.scrubber, "max", max_tick.to_string())
  dom_set_text(
    document_query("#stage-hint"),
    if meta.animated {
      "左/右键拖动环绕视角 · 滚轮缩放 · 点击「重置」恢复默认运镜"
    } else {
      "右键/空白拖动环绕视角 · 滚轮缩放 · 左键拖拽实体 / Alt 旋转"
    },
  )
  let cards = document_query_all(".scene-card")
  for i in 0..<js_array_length(to_js(cards)) {
    let card : JsObject = from_js(js_array_get(to_js(cards), i))
    let active = if dom_get_dataset(card, "scene") == meta.id {
      "true"
    } else {
      "false"
    }
    dom_set_dataset(card, "active", active)
  }
}

///|
fn manifest_resource_ids(manifest : JsValue, key : String) -> Array[Int32] {
  let list = js_get(manifest, key)
  let ids : Array[Int32] = []
  if js_is_array(list) {
    for index in 0..<js_array_length(list) {
      ids.push(js_int(js_array_get(list, index), "id"))
    }
  }
  ids
}

///|
fn id_in_list(ids : Array[Int32], id : Int32) -> Bool {
  for item in ids {
    if item == id {
      return true
    }
  }
  false
}

///|
fn release_ids(
  state : AppState,
  ids : Array[Int32],
  command : String,
) -> Array[Int32] {
  let released : Array[Int32] = []
  for id in ids {
    let result = call_engine(state, command, [to_js(id)])
    if js_int(result, "code") == 0 {
      released.push(id)
    }
  }
  released
}

///|
// a cache entry that names a released resource must go: the next scene would
// otherwise draw an id the store no longer holds
fn drop_cached_ids(cache : JsObject, ids : Array[Int32]) -> Unit {
  let keys = js_keys(to_js(cache))
  for index in 0..<js_array_length(keys) {
    let key : String = from_js(js_array_get(keys, index))
    let value = js_get(to_js(cache), key)
    if !(js_is_null(value) || js_is_undefined(value)) {
      let cached : Int32 = from_js(value)
      if id_in_list(ids, cached) {
        js_set(cache, key, js_null())
      }
    }
  }
}

///|
// every resource the old chapter drew that the new one does not: after the
// build the old entities are gone, so the store is free to let them go
fn release_unused_resources(
  state : AppState,
  old_manifest : JsValue,
  new_manifest : JsValue,
) -> Unit {
  let old_meshes = manifest_resource_ids(old_manifest, "meshes")
  let new_meshes = manifest_resource_ids(new_manifest, "meshes")
  let old_textures = manifest_resource_ids(old_manifest, "textures")
  let new_textures = manifest_resource_ids(new_manifest, "textures")
  let stale_meshes : Array[Int32] = []
  for id in old_meshes {
    if !id_in_list(new_meshes, id) {
      stale_meshes.push(id)
    }
  }
  let stale_textures : Array[Int32] = []
  for id in old_textures {
    if !id_in_list(new_textures, id) {
      stale_textures.push(id)
    }
  }
  let released_meshes = release_ids(state, stale_meshes, "releaseMesh")
  let released_textures = release_ids(state, stale_textures, "releaseTexture")
  drop_cached_ids(state.mesh_cache, released_meshes)
  drop_cached_ids(state.texture_cache, released_textures)
}

///|
fn load_scene(state : AppState, id : String) -> JsValue {
  scene_load(state, id, fn() -> Unit {
    ignore(transact(state, fn() -> Unit { build_showcase_scene(state, id) }))
  })
}

///|
// what `load_scene` does around the moment a chapter's state is made: `install`
// is what makes it, by modelling the chapter or by loading its bundle
fn scene_load(state : AppState, id : String, install : () -> Unit) -> JsValue {
  stop_playback(state)
  let active = call_engine(state, "observeActive", [])
  if js_bool(active, "staged") {
    engine_do(state, "rollbackRevision", [])
  }
  let old_manifest = call_engine(state, "installManifest", [])
  engine_do(state, "reset", [to_js(1)])
  let empty_manifest = js_object_new()
  js_set(empty_manifest, "meshes", to_js(js_array_new()))
  js_set(empty_manifest, "textures", to_js(js_array_new()))
  release_unused_resources(state, old_manifest, to_js(empty_manifest))
  let meta = find_scene(id)
  state.current_scene = meta.id
  state.lens_shot = -1
  js_set_body_scene(meta.id)
  state.pool = None
  state.pelican = None
  state.selected_id = 0
  state.receipt = js_null()
  state.pointer = js_null()
  state.render_graph = js_null()
  state.play_length = meta.play_length
  state.frame_scale = meta.frame_scale
  state.indirect_stride = meta.indirect_stride
  state.shown_tick = -1
  sheet_clear(state.sheet)
  reset_stages(state)
  set_stage(state, "write", "done")
  sync_scene_chrome(state, meta)
  install()
  apply_page_style(state)
  scene_quality_default(state, meta.auto_quality)
  if !js_is_null(state.renderer) && !js_is_undefined(state.renderer) {
    apply_quality(state, refresh=false)
  }
  // the chapter's first frames are the WebGPU renderer's to deliver
  guard_arm(state)
  let plan = show_tick(state, meta.default_tick)
  set_stage(state, "validate", "done")
  set_stage(state, "render", "done")
  set_stage(state, "observe", "done")
  let obs = call_engine(state, "observe", [])
  update_ui(state, obs)
  ignore(run_physics_check(state))
  let backend = js_string(state.renderer, "backend")
  dom_set_text(
    state.render_state,
    "\{backend} · \{js_int(plan, "width")}×\{js_int(plan, "height")}",
  )
  if meta.animated {
    start_playback(state)
  }
  obs
}

///|
fn step_scene(state : AppState, delta : Int32) -> Unit {
  let current = find_scene(state.current_scene)
  let list = showcase_scenes()
  open_scene(state, list[scene_step_index(current.index, delta)].id)
}

///|
fn restart(state : AppState) -> Unit {
  open_scene(state, state.current_scene)
}

///|
fn set_drawer_open(state : AppState, open : Bool) -> Unit {
  let flag = if open { "true" } else { "false" }
  dom_set_dataset(state.drawer, "open", flag)
  dom_set_attr(state.drawer_toggle, "aria-expanded", flag)
}

///|
fn toggle_drawer(state : AppState) -> Unit {
  let is_open = dom_get_dataset(state.drawer, "open") == "true"
  set_drawer_open(state, !is_open)
}

///|
fn select_tab(name : String) -> Unit {
  let buttons = document_query_all(".tab-btn")
  for i in 0..<js_array_length(to_js(buttons)) {
    let btn : JsObject = from_js(js_array_get(to_js(buttons), i))
    dom_set_dataset(
      btn,
      "active",
      if dom_get_dataset(btn, "tab") == name {
        "true"
      } else {
        "false"
      },
    )
  }
  let panes = document_query_all(".tab-pane")
  for i in 0..<js_array_length(to_js(panes)) {
    let pane : JsObject = from_js(js_array_get(to_js(panes), i))
    dom_set_dataset(
      pane,
      "active",
      if dom_get_dataset(pane, "pane") == name {
        "true"
      } else {
        "false"
      },
    )
  }
}

///|
fn query_at(state : AppState, client_x : Float, client_y : Float) -> JsValue {
  let rect = canvas_rect(state.canvas)
  let width = Float::from_int(js_int(to_js(state.canvas), "width"))
  let height = Float::from_int(js_int(to_js(state.canvas), "height"))
  let x = (client_x - js_float(to_js(rect), "left")) *
    width /
    js_float(to_js(rect), "width")
  let y = (client_y - js_float(to_js(rect), "top")) *
    height /
    js_float(to_js(rect), "height")
  let result = call_engine(state, "query", [to_js(x), to_js(y)])
  state.selected_id = js_int(result, "id")
  set_stage(state, "observe", "done")
  update_ui(state, js_get(result, "observation"))
  result
}

///|
fn abs_float(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn clamp_float(value : Float, low : Float, high : Float) -> Float {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn vector_sub(a : Vec3F, b : Vec3F) -> Vec3F {
  Vec3F::{ x: a.x - b.x, y: a.y - b.y, z: a.z - b.z, }
}

///|
fn vector_scale(value : Vec3F, factor : Float) -> Vec3F {
  Vec3F::{ x: value.x * factor, y: value.y * factor, z: value.z * factor, }
}

///|
fn vector_add(a : Vec3F, b : Vec3F) -> Vec3F {
  Vec3F::{ x: a.x + b.x, y: a.y + b.y, z: a.z + b.z, }
}

///|
fn vector_cross(a : Vec3F, b : Vec3F) -> Vec3F {
  Vec3F::{
    x: a.y * b.z - a.z * b.y,
    y: a.z * b.x - a.x * b.z,
    z: a.x * b.y - a.y * b.x,
  }
}

///|
fn vector_normalize(value : Vec3F) -> Vec3F {
  let length = (value.x * value.x + value.y * value.y + value.z * value.z).sqrt()
  if length == 0.0F {
    value
  } else {
    vector_scale(value, 1.0F / length)
  }
}

///|
// a metric of the page's fixed spec: one number of the target or of the
// environment, and how far it may sit from its objective
fn rsi_field(
  field : String,
  to : Float,
  weight : Int32,
  goal : Float,
  of_environment~ : Bool = false,
) -> JsObject {
  let metric = js_object_new()
  js_set(metric, "kind", to_js("field"))
  js_set(metric, "field", to_js(field))
  js_set(metric, "to", to_js(to))
  js_set(metric, "weight", to_js(weight))
  js_set(metric, "goal", to_js(goal))
  if of_environment {
    js_set(metric, "of", to_js("environment"))
  }
  metric
}

///|
fn rsi_gap(
  name : String,
  from : String,
  to : String,
  offset : Vec3F,
  goal : Float,
) -> JsObject {
  let metric = js_object_new()
  js_set(metric, "name", to_js(name))
  js_set(metric, "kind", to_js("distance"))
  js_set(metric, "from", to_js(from))
  js_set(metric, "to", to_js(to))
  if offset.x != 0.0F || offset.y != 0.0F || offset.z != 0.0F {
    js_set(metric, "offset", to_js(vec3_array(offset)))
  }
  js_set(metric, "goal", to_js(goal))
  metric
}

///|
fn rsi_mutation(op : String, keys : Array[(String, JsValue)]) -> JsObject {
  let mutation = js_object_new()
  js_set(mutation, "op", to_js(op))
  for index in 0..<keys.length() {
    js_set(mutation, keys[index].0, keys[index].1)
  }
  mutation
}

///|
// the page's fixed objective: the target and the camera target meet, the scale,
// the yaw, the roughness, the pattern and the clearcoat take the values a
// showcase wants, the key light hangs where it lights the target, the exposure
// and the ambient light settle, and the target sits under the centre probe
fn rsi_spec(target_id : Int32) -> JsObject {
  let spec = js_object_new()
  js_set(spec, "target", to_js(target_id))
  let metrics = js_array_new()
  js_array_push(
    metrics,
    to_js(rsi_gap("distance", "target", "cameraTarget", Vec3F::zero(), 0.25F)),
  )
  js_array_push(metrics, to_js(rsi_field("scaleAverage", 1.0F, 3, 0.05F)))
  js_array_push(metrics, to_js(rsi_field("rotationY", 0.0F, 1, 0.03F)))
  js_array_push(metrics, to_js(rsi_field("roughness", 0.35F, 2, 0.03F)))
  js_array_push(metrics, to_js(rsi_field("pattern", 2.0F, 1, 0.0F)))
  js_array_push(metrics, to_js(rsi_field("clearcoat", 0.4F, 1, 0.05F)))
  js_array_push(
    metrics,
    to_js(
      rsi_gap(
        "light",
        "light",
        "target",
        Vec3F::{ x: -3.0F, y: 6.0F, z: 4.0F, },
        0.5F,
      ),
    ),
  )
  js_array_push(
    metrics,
    to_js(rsi_field("exposure", 1.1F, 1, 0.03F, of_environment=true)),
  )
  js_array_push(
    metrics,
    to_js(rsi_field("ambientIntensity", 0.9F, 1, 0.03F, of_environment=true)),
  )
  let centre = js_object_new()
  js_set(centre, "name", to_js("centre"))
  js_set(centre, "kind", to_js("picking"))
  js_set(centre, "columns", to_js(1))
  js_set(centre, "rows", to_js(1))
  js_set(centre, "miss", to_js(0.0F))
  js_set(centre, "offTarget", to_js(0.0F))
  js_set(centre, "centre", to_js(1.0F))
  js_array_push(metrics, to_js(centre))
  js_set(spec, "metrics", to_js(metrics))
  js_set(spec, "hard", to_js(js_array_from([to_js("inView")])))
  let mutations = js_array_new()
  for
    mutation in [
      rsi_mutation("cameraFocus", []),
      rsi_mutation("move", []),
      rsi_mutation("scale", [("to", to_js(1.0F))]),
      rsi_mutation("rotate", [("to", to_js(0.0F))]),
      rsi_mutation("material", [("roughness", to_js(0.35F))]),
      rsi_mutation("material", [
        ("pattern", to_js(2)),
        ("patternScale", to_js(1.5F)),
      ]),
      rsi_mutation("light", []),
      rsi_mutation("material", [("clearcoat", to_js(0.4F))]),
      rsi_mutation("environment", [
        ("exposure", to_js(1.1F)),
        ("ambientIntensity", to_js(0.9F)),
      ]),
    ] {
    js_array_push(mutations, to_js(mutation))
  }
  js_set(spec, "mutations", to_js(mutations))
  js_set(spec, "rounds", to_js(6))
  let budget = js_object_new()
  js_set(budget, "candidates", to_js(54))
  js_set(spec, "budget", to_js(budget))
  spec
}

///|
// the button runs the engine's improvement loop with the page's fixed spec
fn run_rsi(state : AppState) -> JsValue raise {
  let active = call_engine(state, "observeActive", [])
  if js_bool(active, "staged") {
    engine_do(state, "rollbackRevision", [])
  }
  let published = call_engine(state, "observe", [])
  let entities = js_get(published, "entities")
  let fallback_id = if js_array_length(entities) > 2 {
    js_int(js_array_get(entities, 2), "id")
  } else if js_array_length(entities) > 0 {
    js_int(js_array_get(entities, 0), "id")
  } else {
    0
  }
  let target_id = if state.selected_id == 0 {
    fallback_id
  } else {
    state.selected_id
  }
  if js_is_null(find_entity(js_get(published, "entities"), target_id)) {
    raise bridge_error("Target entity \{target_id} not found")
  }
  set_stage(state, "revise", "active")
  let result = call_engine(state, "rsi", [to_js(rsi_spec(target_id))])
  if js_int(result, "code") < 0 {
    let diagnostics = js_get(result, "diagnostics")
    let message = if js_array_length(diagnostics) > 0 {
      js_string(js_array_get(diagnostics, 0), "message")
    } else {
      js_string(result, "error")
    }
    set_stage(state, "revise", "done")
    raise bridge_error(
      "rsi was refused (\{js_int(result, "code")}): \{message}",
    )
  }
  ignore(draw_state(state, false))
  set_stage(state, "revise", "done")
  // the log carries the run without the whole scene the result also holds
  let log = js_object_new()
  js_set(log, "stopped", js_get(result, "stopped"))
  js_set(log, "candidates", js_get(result, "candidates"))
  js_set(log, "accepted", js_get(result, "accepted"))
  js_set(log, "baseline", js_get(result, "baseline"))
  js_set(log, "best", js_get(result, "best"))
  js_set(log, "history", js_get(result, "history"))
  dom_set_text(state.rsi_text, json_stringify(to_js(log)))
  result
}

///|
fn float_array_equal(first : JsArray, second : JsArray) -> Bool {
  if js_array_length(to_js(first)) != js_array_length(to_js(second)) {
    return false
  }
  for index in 0..<js_array_length(to_js(first)) {
    let a : Float = from_js(js_array_get(to_js(first), index))
    let b : Float = from_js(js_array_get(to_js(second), index))
    if a != b {
      return false
    }
  }
  true
}

///|
fn run_diffusion_demo(state : AppState) -> JsValue {
  let width = 16
  let height = 16
  let clean : Array[Float] = []
  let noisy : Array[Float] = []
  for y in 0..<height {
    for x in 0..<width {
      let value = 0.25F +
        0.35F *
        Float::from_double(
          @math.sin(x.to_double() * 0.45) * @math.cos(y.to_double() * 0.38),
        )
      let noise = 0.18F *
        Float::from_double(
          @math.sin(
            (x + 1).to_double() * 12.9898 + (y + 1).to_double() * 78.233,
          ),
        )
      clean.push(value)
      noisy.push(clamp_float(value + noise, -1.0F, 1.0F))
    }
  }
  engine_do(state, "diffusionReset", [to_js(5)])
  let learned = call_engine(state, "diffusionLearn", [
    to_js(js_array_from(clean)),
    to_js(width),
    to_js(height),
    to_js(512),
    to_js(99),
  ])
  let denoised = call_engine(state, "diffusionDenoise", [
    to_js(js_array_from(noisy)),
    to_js(width),
    to_js(height),
    to_js(1),
    to_js(1.0F),
  ])
  let clean_field = js_array_from(clean)
  let noisy_evaluation = call_engine(state, "diffusionEvaluate", [
    to_js(js_array_from(noisy)),
    to_js(clean_field),
  ])
  let denoised_evaluation = if js_int(denoised, "code") == 0 {
    call_engine(state, "diffusionEvaluate", [
      js_get(denoised, "values"),
      to_js(clean_field),
    ])
  } else {
    js_null()
  }
  let noisy_mse = js_float(noisy_evaluation, "mse")
  let denoised_mse = if js_is_null(denoised_evaluation) {
    1.0F
  } else {
    js_float(denoised_evaluation, "mse")
  }
  let checkpoint = call_engine(state, "diffusionCheckpoint", [])
  let saved_hash = js_string(learned, "parameterHashHex")
  engine_do(state, "diffusionReset", [to_js(123)])
  let restore_code : Int32 = from_js(
    call_engine(state, "diffusionRestore", [checkpoint]),
  )
  let restored_hash : String = from_js(
    call_engine(state, "diffusionHashHex", []),
  )
  let restored_denoised = call_engine(state, "diffusionDenoise", [
    to_js(js_array_from(noisy)),
    to_js(width),
    to_js(height),
    to_js(1),
    to_js(1.0F),
  ])
  let checkpoint_round_trip = restore_code == 0 &&
    restored_hash == saved_hash &&
    float_array_equal(
      from_js(js_get(denoised, "values")),
      from_js(js_get(restored_denoised, "values")),
    )
  let initial_loss = js_float(learned, "initialLoss")
  let best_loss = js_float(learned, "bestLoss")
  let quality_passed = js_int(noisy_evaluation, "code") == 0 &&
    js_int(denoised, "code") == 0 &&
    !js_is_null(denoised_evaluation) &&
    js_int(denoised_evaluation, "code") == 0 &&
    best_loss < initial_loss &&
    denoised_mse < noisy_mse * 0.3F
  let result = js_object_new()
  js_set(
    result,
    "network",
    to_js("3x3x6 conv · 3x3x6 conv · 1x1x1 conv residual"),
  )
  js_set(result, "width", to_js(width))
  js_set(result, "height", to_js(height))
  js_set(result, "epochs", to_js(512))
  js_set(result, "passes", to_js(1))
  js_set(result, "strength", to_js(1.0F))
  js_set(result, "trainingLoss", to_js(js_float(learned, "loss")))
  js_set(result, "initialLoss", to_js(initial_loss))
  js_set(result, "bestLoss", to_js(best_loss))
  js_set(result, "finalLoss", to_js(js_float(learned, "finalLoss")))
  js_set(result, "parameterHash", to_js(js_string(learned, "parameterHashHex")))
  js_set(result, "checkpointValues", to_js(js_array_length(to_js(checkpoint))))
  js_set(result, "restoreCode", to_js(restore_code))
  js_set(result, "restoredHash", to_js(restored_hash))
  js_set(result, "checkpointRoundTrip", to_js(checkpoint_round_trip))
  js_set(result, "noisyMse", to_js(noisy_mse))
  js_set(
    result,
    "denoisedMse",
    if js_is_null(denoised_evaluation) {
      js_null()
    } else {
      to_js(denoised_mse)
    },
  )
  js_set(result, "qualityThreshold", to_js(0.3F))
  js_set(result, "qualityPassed", to_js(quality_passed))
  js_set(result, "code", to_js(js_int(denoised, "code")))
  dom_set_text(state.ml_text, json_stringify(to_js(result)))
  state.diffusion_result = to_js(result)
  to_js(result)
}

///|
fn complete_png_delivery(
  state : AppState,
  plan : JsValue,
  delivery : JsObject,
) -> JsValue {
  let current = call_engine(state, "observe", [])
  let output = js_object_new()
  js_set(output, "mime", to_js(js_string(to_js(delivery), "mime")))
  js_set(
    output,
    "bytes",
    to_js(js_array_length(js_get(to_js(delivery), "bytes"))),
  )
  js_set(output, "sha256", to_js(js_string(to_js(delivery), "sha256")))
  let receipt = js_object_new()
  js_set(receipt, "protocol", to_js(js_int(current, "protocol")))
  js_set(receipt, "planVersion", to_js(js_int(plan, "version")))
  js_set(receipt, "revision", to_js(js_int(current, "sequence")))
  js_set(receipt, "stateHash", to_js(js_string(current, "stateHashHex")))
  js_set(receipt, "planHash", to_js(js_string(plan, "hashHex")))
  js_set(receipt, "renderGraph", state.render_graph)
  js_set(receipt, "environment", js_get(plan, "environment"))
  js_set(receipt, "diffusion", state.diffusion_result)
  js_set(receipt, "installation", js_get(plan, "installation"))
  js_set(receipt, "selectedId", to_js(js_int(plan, "selectedId")))
  // what the device raised that nothing caught, asked for now: a receipt from a
  // visitor's device says so where a machine of ours cannot see it
  ignore(call_renderer(state, "collectErrors", []))
  js_set(receipt, "deviceErrors", js_get(state.renderer, "deviceErrors"))
  // the wasm build the device took: the one that needs WasmGC, or the other one
  js_set(receipt, "wasmTarget", js_get(state.engine, "wasmTarget"))
  js_set(receipt, "bundle", bundle_report_js())
  js_set(receipt, "backend", js_get(state.renderer, "backend"))
  js_set(receipt, "features", js_get(state.renderer, "features"))
  js_set(receipt, "adapter", js_get(state.renderer, "adapterInfo"))
  js_set(
    receipt,
    "resolution",
    to_js(js_array_from([js_int(plan, "width"), js_int(plan, "height")])),
  )
  js_set(receipt, "entityCount", to_js(js_int(plan, "entityCount")))
  js_set(receipt, "tick", to_js(js_int(plan, "tick")))
  js_set(receipt, "snapshotHash", to_js(js_string(plan, "snapshotHashHex")))
  js_set(receipt, "triangles", to_js(js_int(plan, "triangles")))
  js_set(receipt, "output", to_js(output))
  // the canonical digests of the world, the install and this frame's plan
  js_set(receipt, "canonical", call_engine(state, "canonicalDigest", []))
  let warnings : Array[String] = []
  if js_is_null(state.physics) {
    state.physics = call_engine(state, "checkPhysics", [])
  }
  for index in 0..<js_array_length(state.physics) {
    warnings.push(finding_text(js_array_get(state.physics, index)))
  }
  let readiness = js_object_new()
  js_set(readiness, "readiness", to_js(true))
  let lint = call_engine(state, "lint", [to_js(readiness)])
  let findings = js_get(lint, "findings")
  for index in 0..<js_array_length(findings) {
    let finding = js_array_get(findings, index)
    if js_string(finding, "code") == "AF319" {
      warnings.push(finding_text(finding))
    }
  }
  js_set(receipt, "warnings", to_js(warnings))
  js_set(receipt, "completed", to_js(true))
  state.receipt = to_js(receipt)
  dom_set_text(state.receipt_text, json_stringify(to_js(receipt)))
  download_file(
    js_get(to_js(delivery), "blob"),
    "agentfield-\{js_string(plan, "hashHex")}.png",
  )
  set_stage(state, "deliver", "done")
  to_js(receipt)
}

///|
fn deliver_png(state : AppState) -> JsPromise[JsValue] {
  set_stage(state, "deliver", "active")
  let plan = draw_state(state, false)
  // a WebGL2 canvas is not preserved, so its image is taken in this task; the WebGPU
  // one is read once its work is done
  let taken : JsObject? = if js_string(state.renderer, "backend") == "webgl2" {
    Some(png_capture_ffi(state.canvas))
  } else {
    None
  }
  let finished = call_renderer(state, "finish", [])
  js_promise_then(
    to_js(finished),
    fn(_ : JsValue) -> JsValue {
      let complete = fn(delivery : JsObject) -> JsValue {
        complete_png_delivery(state, plan, delivery)
      }
      match taken {
        Some(image) => to_js(png_digest_ffi(image, complete))
        None => to_js(png_delivery_ffi(state.canvas, complete))
      }
    },
    fn(error : JsValue) -> JsValue {
      js_throw(error)
      js_undefined()
    },
  )
}

///|
fn screen_ray(
  state : AppState,
  client_x : Float,
  client_y : Float,
  plan : JsValue,
) -> Vec3F {
  let rect = canvas_rect(state.canvas)
  let width = Float::from_int(js_int(plan, "width"))
  let height = Float::from_int(js_int(plan, "height"))
  let x = (client_x - js_float(to_js(rect), "left")) *
    width /
    js_float(to_js(rect), "width")
  let y = (client_y - js_float(to_js(rect), "top")) *
    height /
    js_float(to_js(rect), "height")
  let camera = js_get(plan, "camera")
  let forward = vector_normalize(
    vector_sub(
      js_vec3(js_get(camera, "target")),
      js_vec3(js_get(camera, "position")),
    ),
  )
  let right = vector_normalize(
    vector_cross(forward, Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, }),
  )
  let up = vector_cross(right, forward)
  let ndc_x = x * 2.0F / width - 1.0F
  let ndc_y = 1.0F - y * 2.0F / height
  let aspect = width / height
  let focal = js_float(camera, "focal")
  vector_normalize(
    vector_add(
      forward,
      vector_add(
        vector_scale(right, ndc_x * aspect / focal),
        vector_scale(up, ndc_y / focal),
      ),
    ),
  )
}

///|
fn ground_point(origin : Vec3F, direction : Vec3F, plane_y : Float) -> Vec3F? {
  if abs_float(direction.y) < 0.00001F {
    None
  } else {
    let distance = (plane_y - origin.y) / direction.y
    if distance <= 0.0F {
      None
    } else {
      Some(vector_add(origin, vector_scale(direction, distance)))
    }
  }
}

///|
fn is_animated_scene(state : AppState) -> Bool {
  find_scene(state.current_scene).animated
}

///|
fn fit_camera_position(target : Vec3F, offset : Vec3F) -> Vec3F {
  let limit = 15.75F
  let mut k = 1.0F
  let cand_x = target.x + offset.x
  if cand_x > limit && offset.x > 0.001F {
    let s = (limit - target.x) / offset.x
    if s < k {
      k = s
    }
  } else if cand_x < -limit && offset.x < -0.001F {
    let s = (-limit - target.x) / offset.x
    if s < k {
      k = s
    }
  }
  let cand_y = target.y + offset.y
  if cand_y > limit && offset.y > 0.001F {
    let s = (limit - target.y) / offset.y
    if s < k {
      k = s
    }
  } else if cand_y < -limit && offset.y < -0.001F {
    let s = (-limit - target.y) / offset.y
    if s < k {
      k = s
    }
  }
  let cand_z = target.z + offset.z
  if cand_z > limit && offset.z > 0.001F {
    let s = (limit - target.z) / offset.z
    if s < k {
      k = s
    }
  } else if cand_z < -limit && offset.z < -0.001F {
    let s = (-limit - target.z) / offset.z
    if s < k {
      k = s
    }
  }
  let safe_k = clamp_float(k, 0.05F, 1.0F)
  clamp_camera_position(vector_add(target, vector_scale(offset, safe_k)))
}

///|
fn clamp_camera_position(v : Vec3F) -> Vec3F {
  Vec3F::{
    x: clamp_float(v.x, -15.75F, 15.75F),
    y: clamp_float(v.y, -15.75F, 15.75F),
    z: clamp_float(v.z, -15.75F, 15.75F),
  }
}

///|
fn release_camera_tracks(state : AppState) -> Unit {
  let tick = current_tick(state)
  let samples = call_engine(state, "sampleTracks", [to_js(tick)])
  let count = js_array_length(samples)
  let to_clear : Array[Int32] = []
  for i in 0..<count {
    let sample = js_array_get(samples, i)
    let target = js_int(sample, "target")
    let prop = js_string(sample, "property")
    if target == 0 && (prop == "cameraPosition" || prop == "cameraTarget") {
      to_clear.push(js_int(sample, "id"))
    }
  }
  if to_clear.is_empty() {
    return
  }
  let plan = call_engine(state, "renderPlan", [])
  let cam = js_get(plan, "camera")
  let pos = clamp_camera_position(js_vec3(js_get(cam, "position")))
  let target = js_vec3(js_get(cam, "target"))
  let focal = js_float(cam, "focal")
  for id in to_clear {
    engine_do(state, "clearTrack", [to_js(id)])
  }
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(pos)),
    to_js(vec3_array(target)),
    to_js(focal),
  ])
}

///|
fn start_camera_orbit(state : AppState, event : JsValue) -> Unit {
  release_camera_tracks(state)
  let plan = call_engine(state, "renderPlan", [])
  let camera = js_get(plan, "camera")
  let pointer = js_object_new()
  js_set(pointer, "mode", to_js("orbit"))
  js_set(pointer, "x", to_js(event_client_x(event)))
  js_set(pointer, "y", to_js(event_client_y(event)))
  js_set(pointer, "camera", camera)
  state.pointer = to_js(pointer)
  canvas_set_pointer_capture(state.canvas, event_pointer_id(event))
}

///|
fn pointer_down(state : AppState, event : JsValue) -> Unit {
  if event_button(event) == 2 {
    event_prevent_default(event)
    start_camera_orbit(state, event)
    return
  }
  if is_animated_scene(state) {
    start_camera_orbit(state, event)
    return
  }
  let hit = query_at(state, event_client_x(event), event_client_y(event))
  if js_int(hit, "id") == 0 {
    start_camera_orbit(state, event)
    return
  }
  let entity = find_entity(
    js_get(js_get(hit, "observation"), "entities"),
    js_int(hit, "id"),
  )
  let plan = call_engine(state, "renderPlan", [])
  let direction = screen_ray(
    state,
    event_client_x(event),
    event_client_y(event),
    plan,
  )
  let camera_position = js_vec3(js_get(js_get(plan, "camera"), "position"))
  let point = ground_point(
    camera_position,
    direction,
    js_float(js_get(entity, "position"), "y"),
  )
  engine_do(state, "beginRevision", [])
  let pointer = js_object_new()
  js_set(
    pointer,
    "mode",
    to_js(if event_alt_key(event) { "rotate" } else { "move" }),
  )
  js_set(pointer, "x", to_js(event_client_x(event)))
  js_set(pointer, "y", to_js(event_client_y(event)))
  js_set(pointer, "entity", entity)
  js_set(
    pointer,
    "point",
    match point {
      Some(value) => to_js(vec3_array(value))
      None => js_null()
    },
  )
  state.pointer = to_js(pointer)
  canvas_set_pointer_capture(state.canvas, event_pointer_id(event))
}

///|
fn pointer_move(state : AppState, event : JsValue) -> Unit {
  if js_is_null(state.pointer) {
    return
  }
  let pointer = state.pointer
  let dx = event_client_x(event) - js_float(pointer, "x")
  let dy = event_client_y(event) - js_float(pointer, "y")
  let mode = js_string(pointer, "mode")
  if mode == "orbit" {
    let camera = js_get(pointer, "camera")
    let camera_position = js_vec3(js_get(camera, "position"))
    let camera_target = js_vec3(js_get(camera, "target"))
    let offset = vector_sub(camera_position, camera_target)
    let radius = (offset.x * offset.x +
    offset.y * offset.y +
    offset.z * offset.z).sqrt()
    let safe_radius = if radius < 0.25F { 0.25F } else { radius }
    let theta = Float::from_double(
        @math.atan2(offset.x.to_double(), offset.z.to_double()),
      ) -
      dx * 0.008F
    let phi = Float::from_double(
        @math.acos(clamp_float(offset.y / safe_radius, -1.0F, 1.0F).to_double()),
      ) +
      dy * 0.008F
    let clamped_phi = clamp_float(phi, 0.12F, 3.14159265359F - 0.12F)
    let position = fit_camera_position(camera_target, Vec3F::{
      x: safe_radius *
      Float::from_double(@math.sin(clamped_phi.to_double())) *
      Float::from_double(@math.sin(theta.to_double())),
      y: safe_radius * Float::from_double(@math.cos(clamped_phi.to_double())),
      z: safe_radius *
      Float::from_double(@math.sin(clamped_phi.to_double())) *
      Float::from_double(@math.cos(theta.to_double())),
    })
    engine_do(state, "camera", [
      to_js(vec3_array(position)),
      to_js(vec3_array(camera_target)),
    ])
    if !state.playing {
      ignore(show_tick(state, current_tick(state)))
    }
    return
  } else if mode == "move" {
    let entity = js_get(pointer, "entity")
    let plan = call_engine(state, "renderPlan", [])
    let direction = screen_ray(
      state,
      event_client_x(event),
      event_client_y(event),
      plan,
    )
    let point = ground_point(
      js_vec3(js_get(js_get(plan, "camera"), "position")),
      direction,
      js_float(js_get(entity, "position"), "y"),
    )
    let previous = js_get(pointer, "point")
    match point {
      Some(value) =>
        if !js_is_null(previous) {
          let next = vector_add(
            js_vec3(js_get(entity, "position")),
            vector_sub(value, js_vec3(previous)),
          )
          engine_do(state, "move", [
            to_js(js_int(entity, "id")),
            to_js(vec3_array(next)),
          ])
        }
      None => ()
    }
  } else {
    let entity = js_get(pointer, "entity")
    let rotation = js_vec3(js_get(entity, "rotation"))
    let next = Vec3F::{
      x: rotation.x,
      y: rotation.y + dx * 0.01F,
      z: rotation.z + dy * 0.01F,
    }
    engine_do(state, "rotate", [
      to_js(js_int(entity, "id")),
      to_js(vec3_array(next)),
    ])
  }
  if js_int(state.engine, "lastCode") >= 0 {
    ignore(draw_state(state, true))
  }
}

///|
fn finish_pointer(state : AppState) -> Unit {
  if js_is_null(state.pointer) {
    return
  }
  let mode = js_string(state.pointer, "mode")
  state.pointer = js_null()
  if mode == "orbit" {
    if !state.playing {
      ignore(show_tick(state, current_tick(state)))
    }
    return
  }
  if js_int(state.engine, "lastCode") >= 0 {
    engine_do(state, "commitRevision", [])
  } else {
    engine_do(state, "rollbackRevision", [])
  }
  ignore(draw_state(state, false))
}

///|
fn pointer_cancel(state : AppState) -> Unit {
  if js_is_null(state.pointer) {
    return
  }
  let mode = js_string(state.pointer, "mode")
  state.pointer = js_null()
  if mode == "orbit" {
    return
  }
  engine_do(state, "rollbackRevision", [])
  ignore(draw_state(state, false))
}

///|
fn wheel(state : AppState, event : JsValue) -> Unit {
  event_prevent_default(event)
  if !is_animated_scene(state) &&
    event_shift_key(event) &&
    state.selected_id != 0 {
    let current = call_engine(state, "observe", [])
    let entity = find_entity(js_get(current, "entities"), state.selected_id)
    if js_is_null(entity) {
      return
    }
    let factor = if event_delta_y(event) < 0.0F { 1.08F } else { 0.92F }
    ignore(
      transact(state, fn() -> Unit {
        engine_do(state, "scale", [
          to_js(state.selected_id),
          to_js(
            vec3_array(vector_scale(js_vec3(js_get(entity, "scale")), factor)),
          ),
        ])
      }),
    )
    ignore(draw_state(state, false))
    return
  }
  release_camera_tracks(state)
  let plan = call_engine(state, "renderPlan", [])
  let camera = js_get(plan, "camera")
  let factor = if event_delta_y(event) < 0.0F { 0.92F } else { 1.08F }
  let target = js_vec3(js_get(camera, "target"))
  let offset = vector_sub(js_vec3(js_get(camera, "position")), target)
  let dist = (offset.x * offset.x + offset.y * offset.y + offset.z * offset.z).sqrt()
  let next_dist = clamp_float(dist * factor, 1.4F, 24.0F)
  let scale = if dist > 0.001F { next_dist / dist } else { 1.0F }
  let position = fit_camera_position(target, vector_scale(offset, scale))
  engine_do(state, "camera", [
    to_js(vec3_array(position)),
    to_js(vec3_array(target)),
  ])
  if !state.playing {
    ignore(show_tick(state, current_tick(state)))
  }
}

///|
fn adapter_description(renderer : JsValue) -> String {
  let info = js_get(renderer, "adapterInfo")
  if js_is_undefined(info) || js_is_null(info) {
    "GPU adapter information unavailable"
  } else {
    let vendor = js_get(info, "vendor")
    let architecture = js_get(info, "architecture")
    let description = js_get(info, "description")
    let parts : Array[String] = []
    if !js_is_undefined(vendor) && !js_is_null(vendor) && from_js(vendor) != "" {
      parts.push(from_js(vendor))
    }
    if !js_is_undefined(architecture) &&
      !js_is_null(architecture) &&
      from_js(architecture) != "" {
      parts.push(from_js(architecture))
    }
    if !js_is_undefined(description) &&
      !js_is_null(description) &&
      from_js(description) != "" {
      parts.push(from_js(description))
    }
    if parts.is_empty() {
      "GPU adapter information unavailable"
    } else {
      parts.join(" · ")
    }
  }
}

///|
fn install_device_lost_listener(state : AppState) -> Unit {
  let device = js_get(state.renderer, "device")
  if !js_is_null(device) && !js_is_undefined(device) {
    let lost = js_get(device, "lost")
    ignore(
      js_promise_then(
        to_js(lost),
        fn(info : JsValue) -> JsValue {
          recover_webgpu(state, info)
          js_undefined()
        },
        fn(_ : JsValue) -> JsValue { js_undefined() },
      ),
    )
  }
}

///|
fn recover_webgpu(state : AppState, info : JsValue) -> Unit {
  if state.recovering {
    return
  }
  state.recovering = true
  dom_set_text(
    state.render_state,
    "GPU device lost: \{js_string(info, "message")} · recovering",
  )
  let pending = to_js(create_webgpu_renderer(to_js(state.canvas)))
  ignore(
    js_promise_then(
      pending,
      fn(renderer : JsValue) -> JsValue {
        if js_is_null(renderer) || js_is_undefined(renderer) {
          state.recovering = false
          state.webgpu_error = js_error(
            "WebGPU device lost: \{js_string(info, "message")} · no adapter",
          )
          fallback_to_webgl2(state)
          js_undefined()
        } else {
          state.renderer = renderer
          state.webgpu_error = js_null()
          finish_setup(state)
          state.recovering = false
          js_undefined()
        }
      },
      fn(error : JsValue) -> JsValue {
        state.recovering = false
        state.webgpu_error = error
        fallback_to_webgl2(state)
        js_undefined()
      },
    ),
  )
}

///|
fn fallback_to_webgl2(state : AppState) -> Unit {
  state.canvas_tainted = true
  state.renderer = js_null()
  finish_setup(state)
}

///|
fn context_lost(state : AppState, event : JsValue) -> Unit {
  event_prevent_default(event)
  dom_set_text(state.render_state, "WebGL2 context lost · waiting for restore")
}

///|
fn context_restored(state : AppState) -> Unit {
  let backend : String = from_js(js_get(state.renderer, "backend"))
  if backend != "webgl2" {
    return
  }
  state.renderer = create_webgl2_renderer(to_js(state.canvas))
  if js_is_null(state.renderer) || js_is_undefined(state.renderer) {
    dom_set_text(state.render_state, "WebGL2 context restoration failed")
  } else {
    finish_setup(state)
  }
}

///|
fn use_fresh_canvas(state : AppState) -> Unit {
  state.canvas = canvas_replace(state.canvas)
  state.canvas_tainted = false
  setup_canvas_events(state)
}

///|
fn finish_setup(state : AppState) -> Unit {
  if js_is_null(state.renderer) || js_is_undefined(state.renderer) {
    if state.canvas_tainted {
      use_fresh_canvas(state)
    }
    state.renderer = create_webgl2_renderer(to_js(state.canvas))
  }
  if js_is_null(state.renderer) || js_is_undefined(state.renderer) {
    js_throw(js_error("Neither WebGPU nor WebGL2 is available"))
    return
  }
  ignore(publish_quality(state))
  let backend : String = from_js(js_get(state.renderer, "backend"))
  dom_set_text(
    state.backend,
    if backend == "webgpu" {
      "WebGPU · GPU 优先"
    } else {
      "WebGL2 · GPU 降级"
    },
  )
  dom_set_text(
    state.render_state,
    if backend == "webgpu" {
      "WGSL · PBR + PCF Shadow"
    } else {
      "GLSL · PBR + PCF Shadow"
    },
  )
  let mut adapter = adapter_description(state.renderer)
  if !js_is_null(state.webgpu_error) && !js_is_undefined(state.webgpu_error) {
    adapter += " · WebGPU fallback: \{js_error_message(state.webgpu_error)}"
  }
  dom_set_text(state.adapter_text, adapter)
  install_device_lost_listener(state)
  guard_install(state)
  // the window's resize is listened to once: a renderer installed later (a device recovered, the
  // way down to WebGL2) is the same page, and a second listener would draw every resize twice
  if !state.resize_listening {
    window_on_resize(fn() { follow_window_resize(state) })
    state.resize_listening = true
  }
  engine_do(state, "setRenderer", [state.renderer])
  apply_quality(state, refresh=false)
  if js_is_null(state.render_at_original) {
    state.render_at_original = js_get(state.engine, "renderAt")
    js_set(
      from_js(state.engine),
      "renderAt",
      to_js(fn(tick : Int32) -> JsValue {
        if state.current_scene == "rain" {
          let shot = rain_camera_shot(tick)
          if state.lens_shot != shot {
            rain_apply_camera_lens(state, tick)
            state.lens_shot = shot
          }
        }
        js_apply(
          state.render_at_original,
          state.engine,
          js_array_from([to_js(tick)]),
        )
      }),
    )
  }
  let api = js_object_new()
  js_set(api, "engine", state.engine)
  js_set(api, "renderer", state.renderer)
  let scene_entries : Array[JsObject] = []
  for item in showcase_scenes() {
    scene_entries.push(scene_meta_js(item))
  }
  js_set(api, "scenes", to_js(js_array_from(scene_entries)))
  js_set(
    api,
    "loadScene",
    to_js(fn(id : String) -> JsValue {
      bundle_modelled()
      load_scene(state, id)
    }),
  )
  js_set(api, "currentScene", to_js(fn() -> String { state.current_scene }))
  js_set(
    api,
    "openScene",
    to_js(fn(id : String) -> Unit { open_scene(state, id) }),
  )
  js_set(api, "lastBundle", to_js(fn() -> JsValue { bundle_report_js() }))
  js_set(api, "restart", to_js(fn() -> Unit { restart(state) }))
  js_set(
    api,
    "draw",
    to_js(fn(active : JsValue) -> JsValue {
      draw_state(state, !js_is_undefined(active) && from_js(active))
    }),
  )
  js_set(
    api,
    "queryAt",
    to_js(fn(x : Float, y : Float) -> JsValue { query_at(state, x, y) }),
  )
  js_set(
    api,
    "runRsi",
    to_js(fn() -> JsValue {
      js_result(Ok(run_rsi(state)) catch { error => Err(error) })
    }),
  )
  js_set(
    api,
    "runDiffusion",
    to_js(fn() -> JsValue { run_diffusion_demo(state) }),
  )
  js_set(api, "play", to_js(fn() -> JsValue { to_js(toggle_playback(state)) }))
  js_set(api, "pause", to_js(fn() -> Unit { stop_playback(state) }))
  js_set(api, "seek", to_js(fn(tick : Int32) -> JsValue { seek(state, tick) }))
  js_set(
    api,
    "contactSheet",
    to_js(fn(count : Int32, step : Int32) -> JsValue {
      contact_sheet(state, count, step)
    }),
  )
  js_set(
    api,
    "profile",
    to_js(fn(frames : Int32) -> JsPromise[JsValue] {
      profile_frames(state, frames)
    }),
  )
  js_set(
    api,
    "setQuality",
    to_js(fn(request : JsValue) -> JsValue { set_quality(state, request) }),
  )
  js_set(api, "quality", to_js(fn() -> JsValue { publish_quality(state) }))
  js_set(
    api,
    "frameBase",
    to_js(fn(width : JsValue, height : JsValue) -> JsValue {
      pin_frame_base(state, js_int_or(width, 0), js_int_or(height, 0))
    }),
  )
  js_set(
    api,
    "still",
    to_js(fn(config : JsValue) -> JsPromise[JsValue] {
      render_page_still(state, config)
    }),
  )
  js_set(
    api,
    "checkPhysics",
    to_js(fn() -> JsValue { run_physics_check(state) }),
  )
  js_set(
    api,
    "deliverPng",
    to_js(fn() -> JsPromise[JsValue] { deliver_png(state) }),
  )
  window_set_agentfield(to_js(api))
  bundles_then_open(state, state.current_scene)
}

///|
fn show_start_error(state : AppState, error : JsValue) -> Unit {
  dom_set_text(state.backend, "引擎启动失败")
  dom_set_text(state.render_state, js_error_message(error))
  console_error(error)
}

///|
fn stat_element_id(name : String) -> String {
  match name {
    "stateHash" => "state-hash"
    "planHash" => "plan-hash"
    _ => name
  }
}

///|
fn create_app_state() -> AppState {
  let state = new_app_state(document_query, url_query_param("scene"))
  // frame=768x480 in the address pins the base the tools measure at
  let pin = parse_frame_size(url_query_param("frame"))
  state.frame_pin_width = js_int(to_js(pin), "width")
  state.frame_pin_height = js_int(to_js(pin), "height")
  state
}

///|
fn headless_element(_ : String) -> JsObject {
  from_js(js_null())
}

///|
#export_name("headless_build_scene")
pub fn headless_build_scene(engine : JsValue, id : String) -> JsValue {
  let state = new_app_state(headless_element, "")
  state.engine = engine
  build_showcase_scene(state, id)
  call_engine(state, "observe", [])
}

///|
// the manifest of the chapter a headless visit opened before this one
let headless_before : Array[JsValue] = []

///|
// The page's own way from one chapter to the next, without a page: reset the
// world, release what the previous chapter held, then build the next chapter,
// as `load_scene` does for a visitor. A session holds one chapter's list
#export_name("headless_open_scene")
pub fn headless_open_scene(engine : JsValue, id : String) -> JsValue {
  let state = new_app_state(headless_element, "")
  state.engine = engine
  let before = if headless_before.length() > 0 {
    headless_before[0]
  } else {
    js_null()
  }
  if !js_is_null(before) {
    engine_do(state, "reset", [to_js(1)])
    let empty_manifest = js_object_new()
    js_set(empty_manifest, "meshes", to_js(js_array_new()))
    js_set(empty_manifest, "textures", to_js(js_array_new()))
    release_unused_resources(state, before, to_js(empty_manifest))
  }
  build_showcase_scene(state, id)
  let after = call_engine(state, "installManifest", [])
  headless_before.clear()
  headless_before.push(after)
  call_engine(state, "observe", [])
}

///|
#export_name("headless_scene_list")
pub fn headless_scene_list() -> JsArray {
  let list : Array[JsObject] = []
  for item in showcase_scenes() {
    list.push(scene_meta_js(item))
  }
  js_array_from(list)
}

///|
#export_name("headless_scene_step")
pub fn headless_scene_step(current : Int32, delta : Int32) -> Int32 {
  scene_step_index(current, delta)
}

///|
fn new_app_state(query : (String) -> JsObject, scene : String) -> AppState {
  let stats = js_object_new()
  for
    name in [
      "backend", "entities", "triangles", "revision", "tick", "staged", "stateHash",
      "planHash", "query", "error",
    ] {
    js_set(stats, name, to_js(query("#stat-\{stat_element_id(name)}")))
  }
  let stages = js_object_new()
  for name in ["write", "validate", "render", "observe", "revise", "deliver"] {
    js_set(stages, name, to_js(query("[data-stage=\"\{name}\"]")))
  }
  AppState::{
    canvas: query("#viewport"),
    backend: query("#backend"),
    render_state: query("#render-state"),
    observation: query("#observation"),
    adapter_text: query("#adapter"),
    selection_text: query("#selection"),
    receipt_text: query("#receipt"),
    rsi_text: query("#rsi-log"),
    ml_text: query("#ml-log"),
    tick_text: query("#stat-tick"),
    play_button: query("#play"),
    scrubber: query("#scrubber"),
    tick_readout: query("#tick-readout"),
    sheet: query("#sheet"),
    time_text: query("#time-log"),
    physics_text: query("#physics-log"),
    scene_code: query("#scene-code"),
    scene_title: query("#scene-title"),
    scene_summary: query("#scene-summary"),
    drawer: query("#drawer"),
    drawer_toggle: query("#drawer-toggle"),
    still_samples: query("#still-samples"),
    still_aperture: query("#still-aperture"),
    still_focus: query("#still-focus"),
    quality: "final",
    quality_auto: false,
    quality_state: quality_state_new(),
    quality_stamp: 0.0,
    quality_pinned: false,
    frame_scale: 1.0,
    indirect_stride: 1,
    frame_pin_width: 0,
    frame_pin_height: 0,
    frame_base_width: 768,
    frame_base_height: 480,
    quality_text: query("#quality-status"),
    still_status: query("#still-status"),
    stats,
    stages,
    engine: js_null(),
    renderer: js_null(),
    selected_id: 0,
    receipt: js_null(),
    pointer: js_null(),
    webgpu_error: js_null(),
    recovering: false,
    canvas_tainted: false,
    guard_left: 0,
    guard_failed: false,
    uncaptured: 0,
    uncaptured_first: "",
    guard_uncaptured: 0,
    resize_listening: false,
    render_graph: js_null(),
    diffusion_result: js_null(),
    playing: false,
    play_from: 0,
    play_length: 1,
    play_started: 0.0,
    shown_tick: 0,
    physics: js_null(),
    pool: None,
    pelican: None,
    texture_cache: js_object_new(),
    mesh_cache: js_object_new(),
    current_scene: if scene == "" {
      "studio"
    } else {
      find_scene(scene).id
    },
    render_at_original: js_null(),
    lens_shot: -1,
    style_ramp_id: 0,
  }
}

///|
fn setup_events(state : AppState) -> Unit {
  setup_canvas_events(state)
  setup_button_events(state)
}

///|
fn setup_canvas_events(state : AppState) -> Unit {
  dom_on(state.canvas, "pointerdown", fn(event : JsValue) -> Unit {
    pointer_down(state, event)
  })
  dom_on(state.canvas, "pointermove", fn(event : JsValue) -> Unit {
    pointer_move(state, event)
  })
  dom_on(state.canvas, "pointerup", fn(_ : JsValue) -> Unit {
    finish_pointer(state)
  })
  dom_on(state.canvas, "pointercancel", fn(_ : JsValue) -> Unit {
    pointer_cancel(state)
  })
  dom_on(state.canvas, "contextmenu", fn(event : JsValue) -> Unit {
    event_prevent_default(event)
  })
  dom_on_passive_false(state.canvas, "wheel", fn(event : JsValue) -> Unit {
    wheel(state, event)
  })
  dom_on(state.canvas, "webglcontextlost", fn(event : JsValue) -> Unit {
    context_lost(state, event)
  })
  dom_on(state.canvas, "webglcontextrestored", fn(_ : JsValue) -> Unit {
    context_restored(state)
  })
}

///|
fn setup_button_events(state : AppState) -> Unit {
  let cards = document_query_all(".scene-card")
  for i in 0..<js_array_length(to_js(cards)) {
    let card : JsObject = from_js(js_array_get(to_js(cards), i))
    let id = dom_get_dataset(card, "scene")
    dom_on(card, "click", fn(_ : JsValue) -> Unit { open_scene(state, id) })
  }
  let tabs = document_query_all(".tab-btn")
  for i in 0..<js_array_length(to_js(tabs)) {
    let btn : JsObject = from_js(js_array_get(to_js(tabs), i))
    let name = dom_get_dataset(btn, "tab")
    dom_on(btn, "click", fn(_ : JsValue) -> Unit { select_tab(name) })
  }
  dom_on(state.drawer_toggle, "click", fn(_ : JsValue) -> Unit {
    toggle_drawer(state)
  })
  dom_on(document_query("#drawer-close"), "click", fn(_ : JsValue) -> Unit {
    set_drawer_open(state, false)
  })
  dom_on(document_query("#prev-scene"), "click", fn(_ : JsValue) -> Unit {
    step_scene(state, -1)
  })
  dom_on(document_query("#next-scene"), "click", fn(_ : JsValue) -> Unit {
    step_scene(state, 1)
  })
  dom_on(document_query("#reset-scene"), "click", fn(_ : JsValue) -> Unit {
    restart(state)
  })
  dom_on(document_query("#replay"), "click", fn(_ : JsValue) -> Unit {
    restart(state)
  })
  dom_on(state.scrubber, "input", fn(_ : JsValue) -> Unit {
    let tick = dom_get_int(state.scrubber, 0)
    if state.playing {
      state.play_from = tick
      state.play_started = performance_now()
      state.shown_tick = -1
      ignore(show_tick(state, tick))
    } else {
      ignore(seek(state, tick))
    }
  })
  dom_on(document_query("#play"), "click", fn(_ : JsValue) -> Unit {
    ignore(toggle_playback(state))
  })
  dom_on(document_query("#quality"), "click", fn(_ : JsValue) -> Unit {
    ignore(cycle_quality(state))
  })
  dom_on(document_query("#still"), "click", fn(_ : JsValue) -> Unit {
    ignore(render_page_still(state, js_undefined()))
  })
  dom_on(document_query("#still-custom"), "click", fn(_ : JsValue) -> Unit {
    let cfg = js_object_new()
    js_set(cfg, "samples", to_js(dom_get_int(state.still_samples, 32)))
    js_set(cfg, "aperture", to_js(dom_get_float(state.still_aperture, 0.038F)))
    js_set(cfg, "focus", to_js(dom_get_float(state.still_focus, 5.5F)))
    ignore(render_page_still(state, to_js(cfg)))
  })
  dom_on(document_query("#physics-check"), "click", fn(_ : JsValue) -> Unit {
    ignore(run_physics_check(state))
  })
  dom_on(document_query("#sheet-run"), "click", fn(_ : JsValue) -> Unit {
    let step = if state.play_length >= 6 { state.play_length / 6 } else { 1 }
    ignore(contact_sheet(state, 6, step))
  })
  dom_on(document_query("#rsi"), "click", fn(_ : JsValue) -> Unit {
    let result = js_result(Ok(run_rsi(state)) catch { error => Err(error) })
    ignore(result)
  })
  dom_on(document_query("#diffusion"), "click", fn(_ : JsValue) -> Unit {
    ignore(run_diffusion_demo(state))
  })
  dom_on(document_query("#deliver"), "click", fn(_ : JsValue) -> Unit {
    ignore(
      js_promise_then(
        to_js(deliver_png(state)),
        fn(_ : JsValue) -> JsValue { js_undefined() },
        fn(error : JsValue) -> JsValue {
          console_error(error)
          js_undefined()
        },
      ),
    )
  })
  dom_on(document_query("#query"), "click", fn(_ : JsValue) -> Unit {
    let rect = canvas_rect(state.canvas)
    let left = js_float(to_js(rect), "left")
    let top = js_float(to_js(rect), "top")
    let width = js_float(to_js(rect), "width")
    let height = js_float(to_js(rect), "height")
    ignore(query_at(state, left + width / 2.0F, top + height / 2.0F))
  })
}

///|
#export_name("start_agentfield_app")
pub fn start_agentfield_app() -> Unit {
  let state = create_app_state()
  setup_events(state)
  // the engine's two builds from where the page says (a meta tag): the committed page takes
  // them from the release's tag on a CDN, and the repository's dev server swaps in the
  // checkout's own build
  let base = meta_base("a3dfm-engine")
  let loaded = to_js(
    load_agent_field(base + "engine-gc.wasm", base + "engine.wasm"),
  )
  let webgpu = js_promise_then(
    loaded,
    fn(engine : JsValue) -> JsValue {
      state.engine = engine
      to_js(create_webgpu_renderer(to_js(state.canvas)))
    },
    fn(error : JsValue) -> JsValue {
      show_start_error(state, error)
      js_throw(error)
      js_undefined()
    },
  )
  let ready = js_promise_then(
    to_js(webgpu),
    fn(renderer : JsValue) -> JsValue {
      // no adapter came (the browser has no WebGPU, or gives none on this machine): the WebGL2
      // fallback says so in the status
      if js_is_null(renderer) || js_is_undefined(renderer) {
        state.webgpu_error = js_error("没有可用的 WebGPU 适配器")
      }
      state.renderer = renderer
      finish_setup(state)
      js_undefined()
    },
    fn(error : JsValue) -> JsValue {
      state.webgpu_error = error
      state.canvas_tainted = true
      finish_setup(state)
      js_undefined()
    },
  )
  ignore(
    js_promise_then(
      to_js(ready),
      fn(_ : JsValue) -> JsValue { js_undefined() },
      fn(error : JsValue) -> JsValue {
        show_start_error(state, error)
        js_undefined()
      },
    ),
  )
}
