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
  mut rsi_history : JsArray
  mut pointer : JsValue
  mut webgpu_error : JsValue
  mut recovering : Bool
  mut canvas_tainted : Bool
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
  mut quality_frame_ms : Float
  mut quality_frames : Int32
  mut quality_fast : Int32
  mut quality_slow : Int32
  mut quality_switches : Int32
  mut quality_stamp : Float
  mut quality_pinned : Bool
  mut frame_scale : Float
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
  renderer_do(state, "render", [plan, state.render_graph])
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
fn material_config(
  metallic : Float,
  roughness : Float,
  emissive : Float,
  pattern : Int32,
  pattern_scale : Float,
  clearcoat~ : Float = 0.0F,
) -> JsObject {
  let config = js_object_new()
  js_set(config, "metallic", to_js(metallic))
  js_set(config, "roughness", to_js(roughness))
  js_set(config, "emissive", to_js(emissive))
  js_set(config, "pattern", to_js(pattern))
  js_set(config, "patternScale", to_js(pattern_scale))
  js_set(config, "clearcoat", to_js(clearcoat))
  config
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
    _ => build_scene_01_studio(state)
  }
}

///|
fn sync_scene_chrome(state : AppState, meta : SceneMeta) -> Unit {
  dom_set_text(state.scene_code, "\{meta.code} / \{showcase_scenes().length()}")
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
fn load_scene(state : AppState, id : String) -> JsValue {
  stop_playback(state)
  let active = call_engine(state, "observeActive", [])
  if js_bool(active, "staged") {
    engine_do(state, "rollbackRevision", [])
  }
  let meta = find_scene(id)
  state.current_scene = meta.id
  state.pool = None
  state.pelican = None
  state.selected_id = 0
  state.receipt = js_null()
  state.rsi_history = js_array_new()
  state.pointer = js_null()
  state.render_graph = js_null()
  state.play_length = meta.play_length
  state.frame_scale = meta.frame_scale
  state.shown_tick = -1
  sheet_clear(state.sheet)
  reset_stages(state)
  set_stage(state, "write", "done")
  sync_scene_chrome(state, meta)
  ignore(transact(state, fn() -> Unit { build_showcase_scene(state, meta.id) }))
  scene_quality_default(state, meta.auto_quality)
  if !js_is_null(state.renderer) && !js_is_undefined(state.renderer) {
    apply_quality(state, refresh=false)
  }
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
  let list = showcase_scenes()
  let current = find_scene(state.current_scene)
  let count = list.length()
  let next_idx = ((current.index + delta) % count + count) % count
  ignore(load_scene(state, list[next_idx].id))
}

///|
fn restart(state : AppState) -> Unit {
  ignore(load_scene(state, state.current_scene))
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
fn score_object(
  score : Int32,
  distance : Float,
  average_scale : Float,
  scale_error : Float,
  rotation_error : Float,
  roughness_error : Float,
  pattern_error : Float,
  light_distance : Float,
  exposure_error : Float,
  ambient_error : Float,
  clearcoat_error : Float,
  center_id : Int32,
  hits : Int32,
  target_hits : Int32,
  plan_hash : String,
  staged : Bool,
) -> JsObject {
  let result = js_object_new()
  js_set(result, "score", to_js(score))
  js_set(result, "distance", to_js(distance))
  js_set(result, "averageScale", to_js(average_scale))
  js_set(result, "scaleError", to_js(scale_error))
  js_set(result, "rotationError", to_js(rotation_error))
  js_set(result, "roughnessError", to_js(roughness_error))
  js_set(result, "patternError", to_js(pattern_error))
  js_set(result, "lightDistance", to_js(light_distance))
  js_set(result, "exposureError", to_js(exposure_error))
  js_set(result, "ambientError", to_js(ambient_error))
  js_set(result, "clearcoatError", to_js(clearcoat_error))
  js_set(result, "centerId", to_js(center_id))
  js_set(result, "hits", to_js(hits))
  js_set(result, "targetHits", to_js(target_hits))
  js_set(result, "planHash", to_js(plan_hash))
  js_set(result, "staged", to_js(staged))
  result
}

///|
fn score_active(state : AppState, target_id : Int32) -> JsValue raise {
  let plan = call_engine(state, "renderPlan", [])
  render_frame(state, plan)
  let active = call_engine(state, "observeActive", [])
  let target = find_entity(js_get(active, "entities"), target_id)
  if js_is_null(target) {
    raise bridge_error("Target entity \{target_id} not found")
  }
  let center = call_engine(state, "query", [
    to_js(Float::from_int(js_int(plan, "width")) / 2.0F),
    to_js(Float::from_int(js_int(plan, "height")) / 2.0F),
  ])
  let center_id = js_int(center, "id")
  let mut hits = 0
  let mut target_hits = 0
  for y in [120, 240, 360] {
    for x in [192, 384, 576] {
      let query = call_engine(state, "query", [
        to_js(Float::from_int(x)),
        to_js(Float::from_int(y)),
      ])
      let id = js_int(query, "id")
      if id != 0 {
        hits += 1
      }
      if id == target_id {
        target_hits += 1
      }
    }
  }
  let camera_target = js_get(js_get(plan, "camera"), "target")
  let position = js_get(target, "position")
  let dx = js_float(camera_target, "x") - js_float(position, "x")
  let dy = js_float(camera_target, "y") - js_float(position, "y")
  let dz = js_float(camera_target, "z") - js_float(position, "z")
  let distance = (dx * dx + dy * dy + dz * dz).sqrt()
  let scale = js_get(target, "scale")
  let average_scale = (
      js_float(scale, "x") + js_float(scale, "y") + js_float(scale, "z")
    ) /
    3.0F
  let scale_error = abs_float(average_scale - 1.0F)
  let rotation_error = abs_float(js_float(js_get(target, "rotation"), "y"))
  let roughness_error = abs_float(js_float(target, "roughness") - 0.35F)
  let pattern_error = abs_float(
    Float::from_int(js_int(target, "pattern")) - 2.0F,
  )
  let light_position = js_vec3(js_get(js_get(plan, "light"), "position"))
  let light_target = Vec3F::{
    x: js_float(position, "x") - 3.0F,
    y: js_float(position, "y") + 6.0F,
    z: js_float(position, "z") + 4.0F,
  }
  let light_delta = vector_sub(light_position, light_target)
  let light_distance = (light_delta.x * light_delta.x +
  light_delta.y * light_delta.y +
  light_delta.z * light_delta.z).sqrt()
  let environment = js_get(plan, "environment")
  let exposure_error = abs_float(js_float(environment, "exposure") - 1.1F)
  let ambient_error = abs_float(
    js_float(environment, "ambientIntensity") - 0.9F,
  )
  let clearcoat_error = abs_float(js_float(target, "clearcoat") - 0.4F)
  let score = 100_000 -
    @math.round(distance.to_double() * 1_000.0).to_int() -
    @math.round(scale_error.to_double() * 3_000.0).to_int() -
    @math.round(rotation_error.to_double() * 500.0).to_int() -
    @math.round(roughness_error.to_double() * 2_000.0).to_int() -
    @math.round(pattern_error.to_double() * 500.0).to_int() -
    @math.round(light_distance.to_double() * 100.0).to_int() -
    @math.round(exposure_error.to_double() * 1_000.0).to_int() -
    @math.round(ambient_error.to_double() * 500.0).to_int() -
    @math.round(clearcoat_error.to_double() * 1_000.0).to_int() +
    (if center_id == target_id { 1_000 } else { 0 }) +
    hits * 10 +
    target_hits * 25
  to_js(
    score_object(
      score,
      distance,
      average_scale,
      scale_error,
      rotation_error,
      roughness_error,
      pattern_error,
      light_distance,
      exposure_error,
      ambient_error,
      clearcoat_error,
      center_id,
      hits,
      target_hits,
      js_string(plan, "hashHex"),
      js_bool(plan, "staged"),
    ),
  )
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
fn apply_mutation(
  state : AppState,
  index : Int32,
  active : JsValue,
  entity : JsValue,
) -> Unit {
  let position = js_vec3(js_get(entity, "position"))
  let camera = js_get(active, "camera")
  let camera_target = js_vec3(js_get(camera, "target"))
  let light_target = Vec3F::{
    x: position.x - 3.0F,
    y: position.y + 6.0F,
    z: position.z + 4.0F,
  }
  match index % 9 {
    0 => {
      let next = vector_add(
        camera_target,
        vector_scale(vector_sub(position, camera_target), 0.35F),
      )
      engine_do(state, "camera", [
        to_js(vec3_array(js_vec3(js_get(camera, "position")))),
        to_js(vec3_array(next)),
      ])
    }
    1 => {
      let next = vector_add(
        position,
        vector_scale(vector_sub(camera_target, position), 0.35F),
      )
      engine_do(state, "move", [
        to_js(js_int(entity, "id")),
        to_js(vec3_array(next)),
      ])
    }
    2 => {
      let scale = js_vec3(js_get(entity, "scale"))
      let average = (scale.x + scale.y + scale.z) / 3.0F
      let factor = 1.0F + (1.0F - average) * 0.35F
      engine_do(state, "scale", [
        to_js(js_int(entity, "id")),
        to_js(vec3_array(vector_scale(scale, factor))),
      ])
    }
    3 => {
      let rotation = js_vec3(js_get(entity, "rotation"))
      engine_do(state, "rotate", [
        to_js(js_int(entity, "id")),
        to_js(vec3_array(vector_scale(rotation, 0.65F))),
      ])
    }
    4 => {
      let roughness = js_float(entity, "roughness")
      let next = roughness + (0.35F - roughness) * 0.35F
      let config = material_config(
        js_float(entity, "metallic"),
        next,
        js_float(entity, "emissive"),
        js_int(entity, "pattern"),
        js_float(entity, "patternScale"),
        clearcoat=js_float(entity, "clearcoat"),
      )
      engine_do(state, "material", [to_js(js_int(entity, "id")), to_js(config)])
    }
    5 => {
      let pattern = js_int(entity, "pattern")
      let next_pattern = if pattern < 2 { pattern + 1 } else { pattern - 1 }
      let pattern_scale = js_float(entity, "patternScale")
      let next_scale = pattern_scale + (1.5F - pattern_scale) * 0.35F
      let config = material_config(
        js_float(entity, "metallic"),
        js_float(entity, "roughness"),
        js_float(entity, "emissive"),
        next_pattern,
        next_scale,
        clearcoat=js_float(entity, "clearcoat"),
      )
      engine_do(state, "material", [to_js(js_int(entity, "id")), to_js(config)])
    }
    6 => {
      let plan = call_engine(state, "renderPlan", [])
      let current = js_vec3(js_get(js_get(plan, "light"), "position"))
      let next = vector_add(
        current,
        vector_scale(vector_sub(light_target, current), 0.35F),
      )
      engine_do(state, "light", [to_js(vec3_array(next)), to_js(0xFFF1D6)])
    }
    7 => {
      let clearcoat = js_float(entity, "clearcoat")
      let next = clearcoat + (0.4F - clearcoat) * 0.35F
      let config = material_config(
        js_float(entity, "metallic"),
        js_float(entity, "roughness"),
        js_float(entity, "emissive"),
        js_int(entity, "pattern"),
        js_float(entity, "patternScale"),
        clearcoat=next,
      )
      engine_do(state, "material", [to_js(js_int(entity, "id")), to_js(config)])
    }
    _ => {
      let plan = call_engine(state, "renderPlan", [])
      let environment = js_get(plan, "environment")
      let exposure = js_float(environment, "exposure")
      let ambient = js_float(environment, "ambientIntensity")
      let next_exposure = exposure + (1.1F - exposure) * 0.35F
      let next_ambient = ambient + (0.9F - ambient) * 0.35F
      let config = js_object_new()
      js_set(config, "exposure", to_js(next_exposure))
      js_set(config, "ambientColor", to_js(0xFFFFFF))
      js_set(config, "ambientIntensity", to_js(next_ambient))
      engine_do(state, "environment", [to_js(config)])
    }
  }
}

///|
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
  let mut best_value = score_active(state, target_id)
  state.rsi_history = js_array_new()
  let baseline = js_clone_object(best_value)
  js_set(baseline, "iteration", to_js(0))
  js_set(baseline, "mutation", to_js("baseline"))
  js_set(baseline, "accepted", to_js(true))
  js_array_push(state.rsi_history, to_js(baseline))
  let mut best_score = js_int(best_value, "score")
  for iteration in 1..<=9 {
    let mutation_index = (iteration - 1) % 9
    engine_do(state, "beginRevision", [])
    let active = call_engine(state, "observeActive", [])
    let entity = find_entity(js_get(active, "entities"), target_id)
    apply_mutation(state, mutation_index, active, entity)
    if js_int(state.engine, "lastCode") < 0 {
      engine_do(state, "rollbackRevision", [])
      break
    }
    let candidate = score_active(state, target_id)
    let candidate_score = js_int(candidate, "score")
    let accepted = candidate_score > best_score
    if accepted {
      engine_do(state, "commitRevision", [])
      best_score = candidate_score
      best_value = candidate
      let candidate_object : JsObject = from_js(candidate)
      js_set(candidate_object, "staged", to_js(false))
    } else {
      engine_do(state, "rollbackRevision", [])
    }
    let history = js_clone_object(candidate)
    let mutation_name = match mutation_index {
      0 => "camera-focus"
      1 => "entity-toward-target"
      2 => "scale-normalize"
      3 => "rotation-normalize"
      4 => "roughness-normalize"
      5 => "pattern-step"
      6 => "light-focus"
      7 => "clearcoat-normalize"
      _ => "environment-normalize"
    }
    js_set(history, "iteration", to_js(iteration))
    js_set(history, "mutation", to_js(mutation_name))
    js_set(history, "accepted", to_js(accepted))
    js_array_push(state.rsi_history, to_js(history))
    ignore(draw_state(state, false))
    if accepted &&
      js_int(candidate, "centerId") == target_id &&
      js_float(candidate, "scaleError") < 0.03F &&
      js_float(candidate, "rotationError") < 0.03F &&
      js_float(candidate, "roughnessError") < 0.03F &&
      js_float(candidate, "patternError") == 0.0F &&
      js_float(candidate, "lightDistance") < 0.5F &&
      js_float(candidate, "exposureError") < 0.03F &&
      js_float(candidate, "ambientError") < 0.03F &&
      js_float(candidate, "clearcoatError") < 0.03F {
      break
    }
  }
  set_stage(state, "revise", "done")
  dom_set_text(state.rsi_text, json_stringify(to_js(state.rsi_history)))
  let result = js_object_new()
  let final_state = call_engine(state, "observe", [])
  js_set(result, "best", best_value)
  js_set(result, "history", to_js(state.rsi_history))
  js_set(result, "state", final_state)
  to_js(result)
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
  let warnings : Array[String] = []
  if js_is_null(state.physics) {
    state.physics = call_engine(state, "checkPhysics", [])
  }
  for index in 0..<js_array_length(state.physics) {
    warnings.push(finding_text(js_array_get(state.physics, index)))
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
  let finished = call_renderer(state, "finish", [])
  js_promise_then(
    to_js(finished),
    fn(_ : JsValue) -> JsValue {
      to_js(
        png_delivery_ffi(state.canvas, fn(delivery : JsObject) -> JsValue {
          complete_png_delivery(state, plan, delivery)
        }),
      )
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
  engine_do(state, "setRenderer", [state.renderer])
  apply_quality(state, refresh=false)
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
    to_js(fn(id : String) -> JsValue { load_scene(state, id) }),
  )
  js_set(api, "currentScene", to_js(fn() -> String { state.current_scene }))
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
  ignore(load_scene(state, state.current_scene))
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
  new_app_state(document_query, url_query_param("scene"))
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
    quality_frame_ms: 0.0,
    quality_frames: 0,
    quality_fast: 0,
    quality_slow: 0,
    quality_switches: 0,
    quality_stamp: 0.0,
    quality_pinned: false,
    frame_scale: 1.0,
    quality_text: query("#quality-status"),
    still_status: query("#still-status"),
    stats,
    stages,
    engine: js_null(),
    renderer: js_null(),
    selected_id: 0,
    receipt: js_null(),
    rsi_history: js_array_new(),
    pointer: js_null(),
    webgpu_error: js_null(),
    recovering: false,
    canvas_tainted: false,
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
    dom_on(card, "click", fn(_ : JsValue) -> Unit {
      ignore(load_scene(state, id))
    })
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
  let loaded = to_js(load_agent_field("./engine.wasm"))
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
