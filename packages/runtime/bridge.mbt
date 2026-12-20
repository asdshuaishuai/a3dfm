///|
priv struct TxState {
  mut result : JsValue
  mut error : JsValue
  mut failed : Bool
}

///|
fn create_state(bytes : Bytes) -> EngineState {
  let host = HostState::{
    metrics: FixedArray::make(METRIC_SLOTS, 0),
    meshes: [],
    textures: [],
  }
  let wasm_module_value = wasm_module(bytes)
  let instance = wasm_instance(wasm_module_value, fn(
    field : Int32,
    value : Int32,
  ) -> Unit {
    host.metrics[field] = value
  })
  let exports = wasm_exports(instance)
  EngineState::{
    host,
    exports,
    memory: wasm_memory(exports),
    last_code: 0,
    last_command: "",
    last_config: js_undefined(),
    last_message: "",
    tx_error: 0,
    tx_message: "",
    renderer: js_undefined(),
    texture_specs: js_object_new(),
    paint_specs: js_object_new(),
    staged_host_meshes: None,
    staged_host_textures: None,
    staged_release: false,
    staged_texture_specs: None,
    staged_paint_specs: None,
    paint_ms: 0.0,
    manifest_revision: -1,
    bake_ms: 0.0,
    plan_valid: false,
    plan_tick: 0,
    plan_revision: -1,
    plan_cache: None,
    manifest: None,
    labels: Map([]),
    staged_labels: None,
    uv_stretches: Map([]),
    skeletons: Map([]),
    bind_reports: Map([]),
    staged_skeletons: None,
    staged_bind_reports: None,
    external_feed_hash: 14_695_981_039_346_656_037UL,
    external_feed_count: 0,
    noise_keys: [],
    noise_textures: [],
    sky_table_atlas: js_null(),
    sky_table_serial: -1,
    sky_table_scale: 1.0F,
    observed: FixedArray::make(
      observe_snapshot_words(@core.ENTITY_CAPACITY_DEFAULT),
      0,
    ),
    observed_ids: Map([]),
    observed_names: Map([]),
    observed_valid: false,
    last_diagnostics: js_array_new(),
    failed_command: "",
    failed_message: "",
    failed_code: 0,
    served_revision: -1,
    served_tick: 0,
    served_install: 0UL,
    still_revision: -1,
    still_tick: 0,
    still_install: 0UL,
    staged_tick: 0,
    staged_feed_hash: 0UL,
    staged_feed_count: 0,
    tx_open: false,
  }
}

///|
fn time_mode_name(sim_active : Bool, external_count : Int32) -> String {
  if sim_active && external_count > 0 {
    "mixed"
  } else if sim_active {
    "stateful"
  } else if external_count > 0 {
    "external-driven"
  } else {
    "analytic"
  }
}

///|
fn external_feed_digest(state : EngineState) -> JsValue {
  if state.external_feed_count > 0 {
    to_js(hash_hex(state.external_feed_hash))
  } else {
    js_null()
  }
}

///|
fn note_external_mesh_update(
  state : EngineState,
  id : Int32,
  mesh_hash : UInt64,
) -> Unit {
  let mut hash = state.external_feed_hash
  let tick = wasm_tick(state.exports)
  hash = (hash ^ tick.reinterpret_as_uint().to_uint64()) * 1_099_511_628_211UL
  hash = (hash ^ id.reinterpret_as_uint().to_uint64()) * 1_099_511_628_211UL
  hash = (hash ^ mesh_hash) * 1_099_511_628_211UL
  state.external_feed_hash = hash
  state.external_feed_count += 1
}

///|
fn clone_labels(source : Map[Int32, String]) -> Map[Int32, String] {
  let copy : Map[Int32, String] = Map([])
  source.each(fn(id : Int32, text : String) -> Unit { copy[id] = text })
  copy
}

///|
fn clone_skeletons(source : Map[Int32, Skeleton]) -> Map[Int32, Skeleton] {
  let copy : Map[Int32, Skeleton] = Map([])
  source.each(fn(id : Int32, skeleton : Skeleton) -> Unit {
    copy[id] = Skeleton::{
      target: skeleton.target,
      bones: skeleton.bones.copy(),
    }
  })
  copy
}

///|
fn clone_bind_reports(
  source : Map[Int32, BindReport],
) -> Map[Int32, BindReport] {
  let copy : Map[Int32, BindReport] = Map([])
  source.each(fn(id : Int32, report : BindReport) -> Unit { copy[id] = report })
  copy
}

///|
fn active_labels(state : EngineState, active : Bool) -> Map[Int32, String] {
  if active {
    match state.staged_labels {
      Some(staged) => staged
      None => state.labels
    }
  } else {
    state.labels
  }
}

///|
fn apply_labels(
  state : EngineState,
  active : Bool,
  entities : Array[Entity],
) -> Unit {
  let table = active_labels(state, active)
  for entity in entities {
    match table.get(entity.id) {
      Some(text) => entity.label = text
      None => ()
    }
  }
}

///|
fn sync_last_code(api : JsObject, state : EngineState) -> Unit {
  js_set(api, "lastCode", to_js(state.last_code))
}

///|
fn write_command(state : EngineState, command : FixedArray[Byte]) -> Unit {
  let input = memory_bytes(state.memory, INPUT_ADDRESS, command.length())
  bytes_set(input, command)
}

///|
fn execute_command(
  state : EngineState,
  command : FixedArray[Byte],
) -> Observation {
  write_command(state, command)
  state.last_code = wasm_apply(state.exports, command.length())
  // Any command may change authored state, and reset rewinds the sequence,
  // so the revision key alone cannot tell a fresh manifest from a stale one.
  state.manifest_revision = -1
  state.plan_valid = false
  let observation = observe_state(state, true)
  let command = state.last_command
  state.last_message = ""
  let diagnostics = diagnostics_for(state, state.last_code)
  state.last_diagnostics = diagnostics
  if state.last_code < 0 {
    note_failure(state, command)
    if state.tx_error == 0 {
      state.tx_error = state.last_code
      state.tx_message = state.last_message
    }
  } else {
    state.failed_command = ""
  }
  Observation::{ ..observation, diagnostics, }
}

///|
fn note_failure(state : EngineState, command : String) -> Unit {
  state.failed_command = command
  state.failed_message = state.last_message
  state.failed_code = state.last_code
}

///|
fn mark_served(state : EngineState) -> Unit {
  if state.plan_valid {
    state.served_revision = state.plan_revision
    state.served_tick = state.plan_tick
    match state.plan_cache {
      Some(plan) => state.served_install = plan.installHash
      None => ()
    }
  }
}

///|
fn still_frame(
  state : EngineState,
  tick : Int32,
  samples : Int32,
  aperture : Float,
  focus : Float,
) -> Result[RenderPlan, String] {
  if js_is_undefined(state.renderer) || js_is_null(state.renderer) {
    return Err("still needs a renderer: call setRenderer first")
  }
  let plan = render_at(state, tick) catch {
    error => return Err(error.to_string())
  }
  let render_still = js_get(state.renderer, "renderStill")
  if js_is_undefined(render_still) {
    return Err("the bound renderer cannot accumulate stills")
  }
  let arguments : Array[JsValue] = [
    plan_value(state, plan),
    js_undefined(),
    to_js(samples),
    to_js(aperture),
    to_js(focus),
  ]
  ignore(js_apply(render_still, state.renderer, js_array_from(arguments)))
  Ok(plan)
}

///|
fn finite_field(values : Array[Float]) -> Bool {
  for value in values {
    if value != value {
      return false
    }
  }
  true
}

///|
fn rejected(words : FixedArray[Int32]) -> Bool {
  for word in words {
    if word == outside_every_range {
      return true
    }
  }
  false
}

///|
fn failed_command(state : EngineState, code : Int32) -> Observation {
  state.last_code = code
  state.last_message = ""
  let observation = observe_state(state, true)
  let command = state.last_command
  let diagnostics = diagnostics_for(state, code)
  state.last_diagnostics = diagnostics
  note_failure(state, command)
  if state.tx_error == 0 {
    state.tx_error = code
    state.tx_message = state.last_message
  }
  Observation::{
    ..observation,
    lastError: code,
    error: error_message(code),
    diagnostics,
  }
}

///|
fn entity_uses_texture(entity : Entity, texture_id : Int32) -> Bool {
  let object = to_js(entity)
  for slot in 0..<@core.TEXTURE_SLOT_COUNT {
    if js_int(object, @core.texture_slot_field(slot)) == texture_id {
      return true
    }
  }
  false
}

///|
fn stage_revision_state(state : EngineState) -> Unit {
  state.staged_labels = Some(clone_labels(state.labels))
  state.staged_skeletons = Some(clone_skeletons(state.skeletons))
  state.staged_bind_reports = Some(clone_bind_reports(state.bind_reports))
  state.staged_host_meshes = Some(state.host.meshes.copy())
  state.staged_host_textures = Some(state.host.textures.copy())
  state.staged_release = false
  state.staged_texture_specs = Some(@ffi.js_clone_object(state.texture_specs))
  state.staged_paint_specs = Some(@ffi.js_clone_object(state.paint_specs))
  // the core's revision does not carry the runtime tick nor the external feed digest
  state.staged_tick = wasm_tick(state.exports)
  state.staged_feed_hash = state.external_feed_hash
  state.staged_feed_count = state.external_feed_count
}

///|
fn commit_revision_state(state : EngineState) -> Unit {
  match state.staged_labels {
    Some(staged) => state.labels = staged
    None => ()
  }
  state.staged_labels = None
  state.staged_skeletons = None
  state.staged_bind_reports = None
  state.staged_host_meshes = None
  state.staged_host_textures = None
  state.staged_release = false
  state.staged_texture_specs = None
  state.staged_paint_specs = None
}

///|
fn rollback_revision_state(state : EngineState) -> Unit {
  state.staged_labels = None
  match state.staged_skeletons {
    Some(staged) => state.skeletons = staged
    None => ()
  }
  match state.staged_bind_reports {
    Some(staged) => state.bind_reports = staged
    None => ()
  }
  state.staged_skeletons = None
  state.staged_bind_reports = None
  // the host's records go back to the lists the revision started from: what it
  // added, what it released and the meshes it baked, coloured or skinned alike
  let mut had_resources = state.staged_release
  match state.staged_host_meshes {
    Some(previous) => {
      had_resources = had_resources ||
        previous.length() != state.host.meshes.length()
      host_restore(state.host.meshes, previous)
    }
    None => ()
  }
  match state.staged_host_textures {
    Some(previous) => {
      had_resources = had_resources ||
        previous.length() != state.host.textures.length()
      host_restore(state.host.textures, previous)
    }
    None => ()
  }
  state.staged_host_meshes = None
  state.staged_host_textures = None
  state.staged_release = false
  match state.staged_texture_specs {
    Some(previous) => state.texture_specs = previous
    None => ()
  }
  match state.staged_paint_specs {
    Some(previous) => state.paint_specs = previous
    None => ()
  }
  state.staged_texture_specs = None
  state.staged_paint_specs = None
  state.external_feed_hash = state.staged_feed_hash
  state.external_feed_count = state.staged_feed_count
  if wasm_tick(state.exports) != state.staged_tick {
    // restoring it rewrites the plan region, so the plan held is not the one there now
    ignore(wasm_render_at(state.exports, state.staged_tick))
    state.plan_valid = false
  }
  if had_resources {
    state.manifest = None
    state.manifest_revision = -1
    state.plan_valid = false
  }
}

///|
#export_name("create_agent_field")
pub fn create_agent_field(bytes : Bytes) -> JsObject {
  let state = create_state(bytes)
  let api = js_object_new()
  js_set(api, "exports", to_js(state.exports))
  js_set(api, "lastCode", to_js(0))
  // which of the engine's two builds this is, for a receipt to say
  js_set(api, "wasmTarget", to_js(engine_target(bytes)))
  js_set(
    api,
    "execute",
    to_js(fn(command : Bytes) -> Observation {
      let fixed_command : FixedArray[Byte] = from_js(to_js(command))
      let observation = execute_command(state, fixed_command)
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "reset",
    to_js(fn(seed : JsValue) -> Observation {
      let value = js_int_or(seed, 1)
      if value == outside_every_range {
        let observation = failed_command(state, @core.ERR_INVALID_VALUE)
        sync_last_code(api, state)
        return observation
      }
      let observation = execute_command(state, reset_command(value))
      if state.last_code == 0 {
        // the world a reset leaves has none of the entities a skin names: the
        // host let every skin go, and the host copies of the meshes follow
        for index in 0..<state.host.meshes.length() {
          if !js_is_null(state.host.meshes[index].skin) {
            mesh_attributes_refresh(state, state.host.meshes[index].id)
          }
        }
        active_labels(state, true).clear()
        state.skeletons = Map([])
        state.bind_reports = Map([])
        state.external_feed_hash = 14_695_981_039_346_656_037UL
        state.external_feed_count = 0
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "ping",
    to_js(fn() -> Observation {
      let observation = execute_command(state, ping_command())
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "spawn",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "spawn", value)
      let config = config_object(value)
      let shape_name = js_string_or(js_get(to_js(config), "shape"), "cube")
      let shape = match shape_name {
        "orb" => @core.SHAPE_ORB
        "torus" => @core.SHAPE_TORUS
        "cylinder" => @core.SHAPE_CYLINDER
        "cube" => @core.SHAPE_CUBE
        _ => return failed_command(state, @core.ERR_UNKNOWN_COMMAND)
      }
      let position = config_place(config, "position")
      let scale = config_vec3(config, "scale", Vec3F::one())
      let rotation = config_vec3(config, "rotation", Vec3F::zero())
      let color = js_int_or(js_get(to_js(config), "color"), 0xFFFFFF)
      if !colour_ok(color) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(
        state,
        spawn_command(shape, position, scale, rotation, color),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "spawnMesh",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "spawnMesh", value)
      let config = config_object(value)
      let mesh_id = js_int_or(js_get(to_js(config), "meshId"), 0)
      let position = config_place(config, "position")
      let scale = config_vec3(config, "scale", Vec3F::one())
      let rotation = config_vec3(config, "rotation", Vec3F::zero())
      let color = js_int_or(js_get(to_js(config), "color"), 0xFFFFFF)
      if !colour_ok(color) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(
        state,
        spawn_mesh_command(mesh_id, position, scale, rotation, color),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "move",
    to_js(fn(id_raw : JsValue, position : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "move", js_undefined())
      let observation = execute_command(
        state,
        move_command(id, js_place(position)),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "scale",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "scale", js_undefined())
      let observation = execute_command(
        state,
        transform_command(@core.CMD_SCALE, id, js_vec3(value)),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "rotate",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "rotate", js_undefined())
      let observation = execute_command(
        state,
        transform_command(@core.CMD_ROTATE, id, js_vec3(value)),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "material",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "material", value)
      let config = config_object(value)
      let metallic = js_float_or(js_get(to_js(config), "metallic"), 0.0F)
      let roughness = js_float_or(js_get(to_js(config), "roughness"), 0.5F)
      let emissive = js_float_or(js_get(to_js(config), "emissive"), 0.0F)
      let pattern = js_int_or(
        js_get(to_js(config), "pattern"),
        @core.PATTERN_SOLID,
      )
      let pattern_scale = js_float_or(
        js_get(to_js(config), "patternScale"),
        1.0F,
      )
      let clearcoat = js_float_or(js_get(to_js(config), "clearcoat"), 0.0F)
      let scatter = js_float_or(js_get(to_js(config), "scatter"), 0.0F)
      let shading_name = js_string_or(js_get(to_js(config), "shading"), "pbr")
      if shading_name != "pbr" && shading_name != "toon" {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let shading = if shading_name == "toon" {
        @core.SHADING_TOON
      } else {
        @core.SHADING_PBR
      }
      let toon_softness = js_float_or(
        js_get(to_js(config), "toonSoftness"),
        0.0F,
      )
      let anisotropy = js_float_or(js_get(to_js(config), "anisotropic"), 0.0F)
      let anisotropy_rotation = js_float_or(
        js_get(to_js(config), "anisotropicRotation"),
        0.0F,
      )
      let observation = execute_command(
        state,
        material_command(
          id, metallic, roughness, emissive, pattern, pattern_scale, clearcoat, scatter,
          shading, toon_softness, anisotropy, anisotropy_rotation,
        ),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "color",
    to_js(fn(id_raw : JsValue, color_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let color = js_whole(color_raw)
      note_config(state, "color", js_undefined())
      if !colour_ok(color) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(state, color_command(id, color))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "delete",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "delete", js_undefined())
      let observation = execute_command(state, delete_command(id))
      if state.last_code == 0 {
        active_labels(state, true).remove(id)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "label",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "label", js_undefined())
      let text = if js_is_undefined(value) || js_is_null(value) {
        ""
      } else if js_is_string(value) {
        from_js(value)
      } else {
        let failed = failed_command(state, @core.ERR_INVALID_VALUE)
        sync_last_code(api, state)
        return failed
      }
      if text.length() > 64 {
        let failed = failed_command(state, @core.ERR_INVALID_VALUE)
        sync_last_code(api, state)
        return failed
      }
      let current = observe_state(state, true)
      let mut exists = false
      for index in 0..<js_array_length(to_js(current.entities)) {
        if js_int(js_array_get(to_js(current.entities), index), "id") == id {
          exists = true
          break
        }
      }
      if !exists {
        let failed = failed_command(state, @core.ERR_NOT_FOUND)
        sync_last_code(api, state)
        return failed
      }
      let table = active_labels(state, true)
      if text == "" {
        table.remove(id)
      } else {
        table[id] = text
      }
      state.manifest_revision = -1
      state.manifest = None
      state.plan_valid = false
      state.plan_cache = None
      state.last_code = 0
      sync_last_code(api, state)
      let observation = observe_state(state, true)
      Observation::{
        ..observation,
        lastError: 0,
        error: None,
        diagnostics: diagnostics_for(state, 0),
      }
    }),
  )
  js_set(
    api,
    "camera",
    to_js(fn(position : JsValue, target : JsValue) -> Observation {
      note_config(state, "camera", js_undefined())
      let observation = execute_command(
        state,
        camera_command(js_place(position), js_place(target)),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "cameraFocal",
    to_js(fn(
      position : JsValue,
      target : JsValue,
      focal : Float,
    ) -> Observation {
      note_config(state, "cameraFocal", js_undefined())
      let observation = execute_command(
        state,
        camera_focal_command(js_place(position), js_place(target), focal),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "light",
    to_js(fn(position : JsValue, color_raw : JsValue) -> Observation {
      let color = js_whole(color_raw)
      note_config(state, "light", js_undefined())
      if !colour_ok(color) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(
        state,
        light_command(js_place(position), color),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "texture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "texture", js_undefined())
      let observation = execute_command(state, texture_command(id, texture_id))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "normalTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "normalTexture", js_undefined())
      let observation = execute_command(
        state,
        normal_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "parent",
    to_js(fn(id_raw : JsValue, parent_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let parent_id = js_whole(parent_id_raw)
      note_config(state, "parent", js_undefined())
      let observation = execute_command(state, parent_command(id, parent_id))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "roughnessTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "roughnessTexture", js_undefined())
      let observation = execute_command(
        state,
        roughness_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "emissiveTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "emissiveTexture", js_undefined())
      let observation = execute_command(
        state,
        emissive_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "metallicTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "metallicTexture", js_undefined())
      let observation = execute_command(
        state,
        metallic_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "opacity",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "opacity", js_undefined())
      let observation = execute_command(state, opacity_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "transmission",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "transmission", js_undefined())
      let observation = execute_command(state, transmission_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "absorption",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "absorption", js_undefined())
      let observation = execute_command(state, absorption_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "frameSize",
    to_js(fn(width_raw : JsValue, height_raw : JsValue) -> Observation {
      let width = js_whole(width_raw)
      let height = js_whole(height_raw)
      note_config(state, "frameSize", js_undefined())
      let observation = execute_command(state, frame_command(width, height))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "specular",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "specular", js_undefined())
      let observation = execute_command(state, specular_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "ior",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "ior", js_undefined())
      let observation = execute_command(state, ior_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "aoTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "aoTexture", js_undefined())
      let observation = execute_command(
        state,
        ao_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "lightRamp",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "lightRamp", js_undefined())
      if texture_id == outside_every_range {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(
        state,
        light_ramp_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "heightTexture",
    to_js(fn(id_raw : JsValue, texture_id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      let texture_id = js_whole(texture_id_raw)
      note_config(state, "heightTexture", js_undefined())
      let observation = execute_command(
        state,
        height_texture_command(id, texture_id),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "heightScale",
    to_js(fn(id_raw : JsValue, value : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "heightScale", js_undefined())
      let observation = execute_command(state, height_scale_command(id, value))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "shell",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "shell", value)
      let config = config_object(value)
      let edge = js_float_or(js_get(to_js(config), "edge"), 0.0F)
      let rim = js_float_or(js_get(to_js(config), "rim"), 0.0F)
      let observation = execute_command(state, shell_command(id, edge, rim))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "lineWidth",
    to_js(fn(id_raw : JsValue, width : Float) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "lineWidth", js_undefined())
      let observation = execute_command(state, line_width_command(id, width))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "outline",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "outline", value)
      let config = config_object(value)
      let width = js_float_or(js_get(to_js(config), "width"), 1.0F)
      let color = js_whole(js_get(to_js(config), "color"))
      if !width.is_finite() || color == outside_every_range {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let observation = execute_command(
        state,
        outline_command(id, width, color),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "opacityMode",
    to_js(fn(id_raw : JsValue, mode : String) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "opacityMode", js_undefined())
      if mode != "auto" &&
        mode != "opaque" &&
        mode != "cutout" &&
        mode != "additive" &&
        mode != "hidden" {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let code = opacity_mode_code(mode)
      let observation = execute_command(state, opacity_mode_command(id, code))
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "uvTransform",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "uvTransform", js_undefined())
      let config = config_object(value)
      let scale = js_vec2(js_get(to_js(config), "scale"))
      let offset = js_vec2(js_get(to_js(config), "offset"))
      let observation = execute_command(
        state,
        uv_transform_command(id, scale, offset),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "query",
    to_js(fn(x : Float, y : Float) -> QueryResult { query_state(state, x, y) }),
  )
  js_set(
    api,
    "observe",
    to_js(fn() -> Observation { observe_state(state, false) }),
  )
  js_set(
    api,
    "observeActive",
    to_js(fn() -> Observation { observe_state(state, true) }),
  )
  js_set(
    api,
    "beginRevision",
    to_js(fn() -> Int32 {
      state.last_code = wasm_begin_revision(state.exports)
      if state.last_code == 0 {
        stage_revision_state(state)
        state.failed_command = ""
        state.last_diagnostics = js_array_new()
      }
      sync_last_code(api, state)
      state.last_code
    }),
  )
  js_set(
    api,
    "commitRevision",
    to_js(fn() -> JsValue {
      state.last_code = wasm_commit_revision(state.exports)
      sync_last_code(api, state)
      if state.last_code == 0 {
        commit_revision_state(state)
        state.failed_command = ""
        state.last_diagnostics = js_array_new()
        to_js(observe_state(state, false))
      } else {
        to_js(state.last_code)
      }
    }),
  )
  js_set(
    api,
    "rollbackRevision",
    to_js(fn() -> Int32 {
      state.last_code = wasm_rollback_revision(state.exports)
      if state.last_code == 0 {
        rollback_revision_state(state)
        state.failed_command = ""
        state.last_diagnostics = js_array_new()
      }
      sync_last_code(api, state)
      state.last_code
    }),
  )
  js_set(
    api,
    "transact",
    to_js(fn(action : JsValue) -> JsValue {
      let begin = wasm_begin_revision(state.exports)
      state.last_code = begin
      sync_last_code(api, state)
      if begin != 0 {
        js_throw(js_error("revision already active"))
        ignore(js_undefined())
      }
      stage_revision_state(state)
      state.tx_error = 0
      state.tx_message = ""
      state.tx_open = true
      let transaction = TxState::{
        result: js_undefined(),
        error: js_undefined(),
        failed: false,
      }
      js_try(
        action,
        fn(value : JsValue) -> Unit { transaction.result = value },
        fn(error : JsValue) -> Unit {
          transaction.error = error
          transaction.failed = true
        },
      )
      state.tx_open = false
      if transaction.failed {
        let _ = wasm_rollback_revision(state.exports)
        rollback_revision_state(state)
        if state.tx_error == 0 {
          state.failed_command = "transact"
          state.failed_message = "the transaction threw"
          state.failed_code = -1
          state.last_diagnostics = js_array_new()
        }
        state.last_code = 0
        sync_last_code(api, state)
        js_throw(transaction.error)
        ignore(js_undefined())
      }
      if state.last_code < 0 || state.tx_error < 0 {
        let _ = wasm_rollback_revision(state.exports)
        rollback_revision_state(state)
        state.last_code = 0
        sync_last_code(api, state)
        let reason = if state.tx_message != "" {
          state.tx_message
        } else {
          match error_message(state.tx_error) {
            Some(text) => text
            None => "unknown error"
          }
        }
        js_throw(js_error("command failed inside the transaction: \{reason}"))
        ignore(js_undefined())
      }
      state.last_code = wasm_commit_revision(state.exports)
      if state.last_code == 0 {
        commit_revision_state(state)
        state.failed_command = ""
      }
      sync_last_code(api, state)
      to_js(TransactionResult::{
        result: transaction.result,
        state: observe_state(state, false),
      })
    }),
  )
  js_set(
    api,
    "installManifest",
    to_js(fn() -> JsValue {
      js_result(Ok(install_manifest(state)) catch { error => Err(error) })
    }),
  )
  js_set(
    api,
    "ensureInstallation",
    to_js(fn(value : JsValue) -> Installation {
      let manifest : InstallManifest = from_js(value)
      ensure_installation(state, manifest)
    }),
  )
  js_set(
    api,
    "renderPlan",
    to_js(fn() -> JsValue {
      let served = Ok(plan_value(state, render_plan(state))) catch {
        error => Err(error)
      }
      mark_served(state)
      js_result(served)
    }),
  )
  js_set(
    api,
    "setRenderer",
    to_js(fn(renderer : JsValue) -> Unit { state.renderer = renderer }),
  )
  js_set(
    api,
    "still",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "still", value)
      let config = config_object(value)
      let tick_value = js_get(to_js(config), "tick")
      let tick = if js_is_undefined(tick_value) {
        wasm_tick(state.exports)
      } else {
        js_whole(tick_value)
      }
      let samples = js_int_or(js_get(to_js(config), "samples"), 16)
      let aperture = js_float_or(js_get(to_js(config), "aperture"), 0.0F)
      let focus = js_float_or(js_get(to_js(config), "focus"), 1.0F)
      if tick < 0 ||
        tick > @core.MAX_TICK ||
        samples < 1 ||
        samples > 64 ||
        !(aperture >= 0.0F && aperture <= 1.0F) ||
        !(focus >= 0.25F && focus <= 200.0F) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      match still_frame(state, tick, samples, aperture, focus) {
        Ok(plan) => {
          state.last_code = 0
          state.still_revision = wasm_revision(state.exports)
          state.still_tick = tick
          state.still_install = plan.installHash
          let observation = observe_state(state, true)
          sync_last_code(api, state)
          Observation::{
            ..observation,
            diagnostics: diagnostics_for(state, 0),
          }
        }
        Err(message) => {
          js_throw(js_error(message))
          observe_state(state, true)
        }
      }
    }),
  )
  js_set(
    api,
    "environment",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "environment", value)
      let config = config_object(value)
      let exposure = js_float_or(js_get(to_js(config), "exposure"), 1.0F)
      let ambient_color = js_int_or(
        js_get(to_js(config), "ambientColor"),
        0xFFFFFF,
      )
      if !colour_ok(ambient_color) {
        return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let ambient_intensity = js_float_or(
        js_get(to_js(config), "ambientIntensity"),
        1.0F,
      )
      let ao_strength = js_float_or(js_get(to_js(config), "aoStrength"), 0.0F)
      let ao_radius = js_float_or(js_get(to_js(config), "aoRadius"), 0.5F)
      let bloom_strength = js_float_or(
        js_get(to_js(config), "bloomStrength"),
        0.0F,
      )
      let bloom_threshold = js_float_or(
        js_get(to_js(config), "bloomThreshold"),
        0.75F,
      )
      let grade_saturation = js_float_or(
        js_get(to_js(config), "gradeSaturation"),
        1.0F,
      )
      let grade_contrast = js_float_or(
        js_get(to_js(config), "gradeContrast"),
        1.0F,
      )
      let grade_vignette = js_float_or(
        js_get(to_js(config), "gradeVignette"),
        0.0F,
      )
      let grade_lift = js_float_or(js_get(to_js(config), "gradeLift"), 0.0F)
      let grade_gamma = js_float_or(js_get(to_js(config), "gradeGamma"), 1.0F)
      let grade_gain = js_float_or(js_get(to_js(config), "gradeGain"), 1.0F)
      let grade_tone = js_float_or(js_get(to_js(config), "gradeTone"), 0.0F)
      let sky_strength = js_float_or(js_get(to_js(config), "skyStrength"), 0.0F)
      let shadow_softness = js_float_or(
        js_get(to_js(config), "shadowSoftness"),
        0.0F,
      )
      let ssr_strength = js_float_or(js_get(to_js(config), "ssrStrength"), 0.0F)
      let ambient_model = match
        js_string_or(js_get(to_js(config), "ambientModel"), "hemisphere") {
        "sky" => 1
        "hemisphere" => 0
        "constant" => 2
        _ => return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let colour_space = match
        js_string_or(js_get(to_js(config), "colourSpace"), "gamma22") {
        "srgb" => 1
        "gamma22" => 0
        _ => return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let brdf_model = match
        js_string_or(js_get(to_js(config), "brdfModel"), "legacy") {
        "energy" => 1
        "legacy" => 0
        _ => return failed_command(state, @core.ERR_INVALID_VALUE)
      }
      let lamp_shadows = js_float_or(js_get(to_js(config), "lampShadows"), 0.0F)
      let sky_background = js_float_or(
        js_get(to_js(config), "skyBackground"),
        0.0F,
      )
      let haze = js_float_or(js_get(to_js(config), "haze"), 0.0F)
      let haze_distance = js_float_or(
        js_get(to_js(config), "hazeDistance"),
        10.0F,
      )
      let star_field = js_float_or(js_get(to_js(config), "starField"), 0.0F)
      let aperture = js_float_or(js_get(to_js(config), "aperture"), 0.0F)
      let focus = js_float_or(js_get(to_js(config), "focus"), 1.0F)
      let auto_exposure = js_float_or(
        js_get(to_js(config), "autoExposure"),
        0.0F,
      )
      let observation = execute_command(
        state,
        environment_command(
          exposure, ambient_color, ambient_intensity, ao_strength, ao_radius, bloom_strength,
          bloom_threshold, grade_saturation, grade_contrast, grade_vignette, grade_lift,
          grade_gamma, grade_gain, grade_tone, sky_strength, shadow_softness, ssr_strength,
          ambient_model, lamp_shadows, sky_background, haze, haze_distance, star_field,
          aperture, focus, auto_exposure, colour_space, brdf_model,
        ),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  register_mesh_build(api, state)
  register_subdivide(api, state)
  register_sculpt(api, state)
  register_part_tools(api, state)
  register_unwrap(api, state)
  register_ik(api, state)
  register_texture_gen(api, state)
  register_paint(api, state)
  register_field(api, state)
  register_time(api, state)
  register_lamp(api, state)
  register_capacity(api, state)
  register_scatter(api, state)
  register_space_time(api, state)
  register_skin(api, state)
  register_skeleton(api, state)
  register_authoring(api, state)
  register_observe(api, state)
  register_scene_batch(api, state)
  register_rsi(api, state)
  register_release(api, state)
  register_canonical(api, state)
  register_bundle(api, state)
  js_set(
    api,
    "uploadMesh",
    to_js(fn(
      vertices : JsValue,
      indices : JsValue,
      options : JsValue,
    ) -> MeshUploadResult {
      let result = mesh_upload_state(state, vertices, indices, options)
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "meshCount",
    to_js(fn() -> Int32 { wasm_mesh_count(state.exports) }),
  )
  js_set(
    api,
    "updateMesh",
    to_js(fn(id_raw : JsValue, vertices : JsValue) -> Int32 {
      let id = js_whole(id_raw)
      let code = mesh_update_state(state, id, vertices)
      sync_last_code(api, state)
      code
    }),
  )
  js_set(
    api,
    "meshHash",
    to_js(fn(id_raw : JsValue) -> String {
      let id = js_whole(id_raw)
      mesh_hash_hex(state, id)
    }),
  )
  js_set(
    api,
    "uploadTexture",
    to_js(fn(value : JsValue) -> TextureUploadResult {
      let config = config_object(value)
      let width = js_int_or(js_get(to_js(config), "width"), 0)
      let height = js_int_or(js_get(to_js(config), "height"), 0)
      let wrap = js_int_or(
        js_get(to_js(config), "wrap"),
        @core.TEXTURE_WRAP_REPEAT,
      )
      let filter = js_int_or(
        js_get(to_js(config), "filter"),
        @core.TEXTURE_FILTER_LINEAR,
      )
      let result = texture_upload_state(
        state,
        width,
        height,
        wrap,
        filter,
        js_get(to_js(config), "pixels"),
      )
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "textureCount",
    to_js(fn() -> Int32 { wasm_texture_count(state.exports) }),
  )
  js_set(
    api,
    "textureTotalBytes",
    to_js(fn() -> Int32 { wasm_texture_total_bytes(state.exports) }),
  )
  js_set(
    api,
    "textureHash",
    to_js(fn(id_raw : JsValue) -> String {
      let id = js_whole(id_raw)
      texture_hash_hex(state, id)
    }),
  )
  js_set(
    api,
    "diffusionReset",
    to_js(fn(seed : JsValue) -> Int32 {
      let value = js_int_or(seed, 1)
      state.last_code = if value == outside_every_range {
        @core.ERR_INVALID_VALUE
      } else {
        wasm_diffusion_reset(state.exports, value)
      }
      sync_last_code(api, state)
      state.last_code
    }),
  )
  js_set(
    api,
    "diffusionLoss",
    to_js(fn() -> Float { wasm_diffusion_loss(state.exports) }),
  )
  js_set(
    api,
    "diffusionInitialLoss",
    to_js(fn() -> Float { wasm_diffusion_initial_loss(state.exports) }),
  )
  js_set(
    api,
    "diffusionBestLoss",
    to_js(fn() -> Float { wasm_diffusion_best_loss(state.exports) }),
  )
  js_set(
    api,
    "diffusionFinalLoss",
    to_js(fn() -> Float { wasm_diffusion_final_loss(state.exports) }),
  )
  js_set(
    api,
    "diffusionEvaluate",
    to_js(fn(values : JsValue, reference : JsValue) -> DiffusionEvaluation {
      let result = diffusion_evaluate_state(
        state,
        js_numbers(values),
        js_numbers(reference),
      )
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "diffusionHash",
    to_js(fn() -> UInt64 { wasm_diffusion_hash(state.exports) }),
  )
  js_set(
    api,
    "diffusionHashHex",
    to_js(fn() -> String { diffusion_hash_hex(state) }),
  )
  js_set(
    api,
    "diffusionCheckpoint",
    to_js(fn() -> JsArray { diffusion_checkpoint_state(state) }),
  )
  js_set(
    api,
    "diffusionRestore",
    to_js(fn(values : JsValue) -> Int32 {
      let code = diffusion_restore_state(state, js_numbers(values))
      sync_last_code(api, state)
      code
    }),
  )
  js_set(
    api,
    "diffusionLearn",
    to_js(fn(
      values : JsValue,
      width_raw : JsValue,
      height_raw : JsValue,
      epochs : JsValue,
      seed : JsValue,
    ) -> DiffusionResult {
      let width = js_whole(width_raw)
      let height = js_whole(height_raw)
      let numbers = js_numbers(values)
      let result = diffusion_learn_state(
        state,
        numbers,
        width,
        height,
        js_int_or(epochs, 128),
        js_int_or(seed, 99),
      )
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "diffusionDenoise",
    to_js(fn(
      values : JsValue,
      width_raw : JsValue,
      height_raw : JsValue,
      passes : JsValue,
      strength : JsValue,
    ) -> DenoiseResult {
      let width = js_whole(width_raw)
      let height = js_whole(height_raw)
      let numbers = js_numbers(values)
      let result = diffusion_denoise_state(
        state,
        numbers,
        width,
        height,
        js_int_or(passes, 2),
        js_float_or(strength, 0.65F),
      )
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "diffusionTextureField",
    to_js(fn(texture_id_raw : JsValue, channel : JsValue) -> JsArray {
      let texture_id = js_whole(texture_id_raw)
      let selected = js_int_or(channel, 0)
      let result = match find_texture(state, texture_id) {
        Some(texture) =>
          match texture_channel_field(texture, selected) {
            Some(field) =>
              if field.length() > MAX_DIFFUSION_VALUES {
                state.last_code = @core.ERR_INVALID_VALUE
                js_array_new()
              } else {
                state.last_code = 0
                js_array_from(field)
              }
            None => {
              state.last_code = @core.ERR_INVALID_VALUE
              js_array_new()
            }
          }
        None => {
          state.last_code = @core.ERR_NOT_FOUND
          js_array_new()
        }
      }
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "diffusionLearnTexture",
    to_js(fn(
      texture_id_raw : JsValue,
      epochs : JsValue,
      seed : JsValue,
      channel : JsValue,
    ) -> DiffusionResult {
      let texture_id = js_whole(texture_id_raw)
      let result = diffusion_learn_texture_state(
        state,
        texture_id,
        js_int_or(epochs, 128),
        js_int_or(seed, 99),
        js_int_or(channel, 0),
      )
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "diffusionLearnTextures",
    to_js(fn(
      texture_ids : JsValue,
      epochs : JsValue,
      seed : JsValue,
    ) -> DiffusionResult {
      let result = diffusion_learn_textures_state(
        state,
        js_ints(texture_ids),
        js_int_or(epochs, 64),
        js_int_or(seed, 99),
      )
      sync_last_code(api, state)
      result
    }),
  )
  api
}

///|
// The engine as a page loads it: the build for the device it runs on, the one
// that needs WasmGC where the engine validates it and the other one elsewhere
#export_name("load_agent_field")
pub fn load_agent_field(gc_url : String, url : String) -> JsPromise[JsValue] {
  load_agent_field_ffi(gc_url, url, fn(bytes : Bytes) -> JsValue {
    to_js(create_agent_field(bytes))
  })
}

///|
// The bytes `load_agent_field` would hand it, for a tool that makes engines
// of its own from them
#export_name("engine_bytes")
pub fn engine_bytes(gc_url : String, url : String) -> JsPromise[JsValue] {
  load_agent_field_ffi(gc_url, url, fn(bytes : Bytes) -> JsValue {
    to_js(bytes)
  })
}

///|
fn register_authoring(api : JsObject, state : EngineState) -> Unit {
  js_set(api, "apiSchema", to_js(fn() -> JsArray { api_schema_objects() }))
  js_set(
    api,
    "diagnosticCodes",
    to_js(fn() -> JsArray { diagnostics_schema() }),
  )
  js_set(
    api,
    "lint",
    to_js(fn(config : JsValue) -> JsValue {
      let lint = fn() -> JsValue raise {
        let manifest = install_manifest(state)
        let plan = render_plan(state)
        let budget = wasm_asset_budget(state.exports)
        let draws = plan_draws(state, plan)
        let culled = plan_culled(state, plan)
        // a boolean is the older form, asking for readiness and nothing else
        let object = config_object(config)
        let readiness_requested = if js_is_bool(config) {
          (from_js(config) : Bool)
        } else {
          let asked = js_get(to_js(object), "readiness")
          js_is_bool(asked) && (from_js(asked) : Bool)
        }
        // the stretch budget the uv ruler is held to: 0, the default, judges no stretch
        let stretch_budget = js_float_or(
          js_get(to_js(object), "stretchBudget"),
          0.0F,
        )
        if !(stretch_budget >= 0.0F && stretch_budget <= 1000.0F) {
          raise Failure("stretchBudget must be a number from 0 to 1000")
        }
        let readiness = readiness_state(
          state, manifest, plan, budget, stretch_budget,
        )
        lint_scene(
          manifest, plan, draws, culled, budget, readiness, readiness_requested,
        )
      }
      js_result(Ok(lint()) catch { error => Err(error) })
    }),
  )
  js_set(
    api,
    "motionReport",
    to_js(fn(config : JsValue) -> JsValue { motion_report_state(state, config) }),
  )
}
