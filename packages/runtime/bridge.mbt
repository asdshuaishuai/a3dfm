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
    external_feed_hash: 14_695_981_039_346_656_037UL,
    external_feed_count: 0,
    noise_keys: [],
    noise_textures: [],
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
fn observe_state(state : EngineState, active : Bool) -> Observation {
  for index in 0..<METRIC_SLOTS {
    state.host.metrics[index] = 0
  }
  if active {
    wasm_observe_active(state.exports)
  } else {
    wasm_observe(state.exports)
  }
  let metrics = state.host.metrics
  let entity_count = metrics[@core.METRIC_ENTITY_COUNT]
  let entities : Array[Entity] = []
  if entity_count > 0 {
    let view = memory_data_view(
      state.memory,
      wasm_observe_address(state.exports),
      entity_count * ENTITY_WORDS * 4,
    )
    let mut cursor = 0
    for _ in 0..<entity_count {
      entities.push(read_entity(view, cursor, with_matrices=false))
      cursor += ENTITY_WORDS
    }
  }
  apply_labels(state, active, entities)
  let state_hash = hash_u64(
    metrics[@core.METRIC_STATE_HASH_LO],
    metrics[@core.METRIC_STATE_HASH_HI],
  )
  let plan_hash = hash_u64(
    metrics[@core.METRIC_PLAN_HASH_LO],
    metrics[@core.METRIC_PLAN_HASH_HI],
  )
  let install_hash = hash_u64(
    metrics[@core.METRIC_INSTALL_HASH_LO],
    metrics[@core.METRIC_INSTALL_HASH_HI],
  )
  Observation::{
    protocol: metrics[@core.METRIC_PROTOCOL],
    sequence: metrics[@core.METRIC_SEQUENCE],
    seed: metrics[@core.METRIC_SEED].reinterpret_as_uint(),
    stateHash: state_hash,
    stateHashHex: hash_hex(state_hash),
    entityCount: entity_count,
    capacity: metrics[@core.METRIC_ENTITY_CAPACITY],
    lastSpawned: metrics[@core.METRIC_LAST_SPAWNED],
    lastBuiltMesh: metrics[@core.METRIC_LAST_BUILT_MESH],
    tick: metrics[@core.METRIC_TICK],
    trackCount: metrics[@core.METRIC_TRACK_COUNT],
    lampCount: metrics[@core.METRIC_LAMP_COUNT],
    scatterCount: metrics[@core.METRIC_SCATTER_COUNT],
    frameWidth: metrics[@core.METRIC_FRAME_WIDTH],
    frameHeight: metrics[@core.METRIC_FRAME_HEIGHT],
    lastError: metrics[@core.METRIC_LAST_ERROR],
    error: error_message(metrics[@core.METRIC_LAST_ERROR]),
    planHash: plan_hash,
    planHashHex: hash_hex(plan_hash),
    planLength: metrics[@core.METRIC_PLAN_LENGTH],
    queryId: metrics[@core.METRIC_QUERY_ID],
    anchor: Vec3D::{
      x: wide_point(
        metrics[@core.METRIC_ANCHOR_X_LO],
        metrics[@core.METRIC_ANCHOR_X_HI],
      ),
      y: wide_point(
        metrics[@core.METRIC_ANCHOR_Y_LO],
        metrics[@core.METRIC_ANCHOR_Y_HI],
      ),
      z: wide_point(
        metrics[@core.METRIC_ANCHOR_Z_LO],
        metrics[@core.METRIC_ANCHOR_Z_HI],
      ),
    },
    camera: Camera::{
      position: Vec3D::{
        x: wide_point(
          metrics[@core.METRIC_CAMERA_X],
          metrics[@core.METRIC_CAMERA_X_HI],
        ),
        y: wide_point(
          metrics[@core.METRIC_CAMERA_Y],
          metrics[@core.METRIC_CAMERA_Y_HI],
        ),
        z: wide_point(
          metrics[@core.METRIC_CAMERA_Z],
          metrics[@core.METRIC_CAMERA_Z_HI],
        ),
      },
      target: Vec3D::{
        x: wide_point(
          metrics[@core.METRIC_TARGET_X],
          metrics[@core.METRIC_TARGET_X_HI],
        ),
        y: wide_point(
          metrics[@core.METRIC_TARGET_Y],
          metrics[@core.METRIC_TARGET_Y_HI],
        ),
        z: wide_point(
          metrics[@core.METRIC_TARGET_Z],
          metrics[@core.METRIC_TARGET_Z_HI],
        ),
      },
      focal: fixed_point(metrics[@core.METRIC_CAMERA_FOCAL]),
    },
    resolution: js_array_from([
      metrics[@core.METRIC_FRAME_WIDTH],
      metrics[@core.METRIC_FRAME_HEIGHT],
    ]),
    staged: metrics[@core.METRIC_STAGED] == 1,
    installHash: install_hash,
    installHashHex: hash_hex(install_hash),
    installRevision: metrics[@core.METRIC_INSTALL_REVISION],
    environment: Environment::{
      exposure: fixed_point(metrics[@core.METRIC_EXPOSURE]),
      ambientColor: color_hex(metrics[@core.METRIC_AMBIENT_COLOR]),
      ambientIntensity: fixed_point(metrics[@core.METRIC_AMBIENT_INTENSITY]),
      aoStrength: fixed_point(metrics[@core.METRIC_AO_STRENGTH]),
      aoRadius: fixed_point(metrics[@core.METRIC_AO_RADIUS]),
      bloomStrength: fixed_point(metrics[@core.METRIC_BLOOM_STRENGTH]),
      bloomThreshold: fixed_point(metrics[@core.METRIC_BLOOM_THRESHOLD]),
      gradeSaturation: fixed_point(metrics[@core.METRIC_GRADE_SATURATION]),
      gradeContrast: fixed_point(metrics[@core.METRIC_GRADE_CONTRAST]),
      gradeVignette: fixed_point(metrics[@core.METRIC_GRADE_VIGNETTE]),
      gradeLift: fixed_point(metrics[@core.METRIC_GRADE_LIFT]),
      gradeGamma: fixed_point(metrics[@core.METRIC_GRADE_GAMMA]),
      gradeGain: fixed_point(metrics[@core.METRIC_GRADE_GAIN]),
      gradeTone: fixed_point(metrics[@core.METRIC_GRADE_TONE]),
      skyStrength: fixed_point(metrics[@core.METRIC_SKY_STRENGTH]),
      shadowSoftness: fixed_point(metrics[@core.METRIC_SHADOW_SOFTNESS]),
      ssrStrength: fixed_point(metrics[@core.METRIC_SSR_STRENGTH]),
      ambientModel: ambient_model_name(metrics[@core.METRIC_AMBIENT_MODEL]),
      lampShadows: fixed_point(metrics[@core.METRIC_LAMP_SHADOWS]),
      skyBackground: fixed_point(metrics[@core.METRIC_SKY_BACKGROUND]),
      haze: fixed_point(metrics[@core.METRIC_HAZE]),
      hazeDistance: fixed_point(metrics[@core.METRIC_HAZE_DISTANCE]),
      starField: fixed_point(metrics[@core.METRIC_STAR_FIELD]),
      aperture: fixed_point(metrics[@core.METRIC_APERTURE]),
      focus: fixed_point(metrics[@core.METRIC_FOCUS]),
      autoExposure: fixed_point(metrics[@core.METRIC_AUTO_EXPOSURE]),
    },
    entities: js_array_from(entities),
    diagnostics: js_array_new(),
    simActive: metrics[@core.METRIC_SIM_ACTIVE] == 1,
    simTick: metrics[@core.METRIC_SIM_TICK],
    simCheckpoints: metrics[@core.METRIC_SIM_CHECKPOINTS],
    simStepsLast: metrics[@core.METRIC_SIM_STEPS_LAST],
    simDigestHex: hash_hex(
      hash_u64(
        metrics[@core.METRIC_SIM_DIGEST_LO],
        metrics[@core.METRIC_SIM_DIGEST_HI],
      ),
    ),
    timeMode: time_mode_name(
      metrics[@core.METRIC_SIM_ACTIVE] == 1,
      state.external_feed_count,
    ),
    externalFeedDigest: external_feed_digest(state),
    spaceTime: space_time_from_words(
      words_from_metrics(
        metrics,
        @core.METRIC_SPACE_TIME,
        @core.SPACE_TIME_WORDS,
      ),
    ),
    celestial: celestial_from_words(
      words_from_metrics(metrics, @core.METRIC_CELESTIAL, @core.CELESTIAL_WORDS),
      metrics[@core.METRIC_TICK],
    ),
  }
}

///|
fn words_from_metrics(
  metrics : FixedArray[Int32],
  base : Int32,
  count : Int32,
) -> FixedArray[Int32] {
  FixedArray::makei(count, fn(offset : Int32) -> Int32 {
    metrics[base + offset]
  })
}

///|
fn words_from_view(
  view : JsDataView,
  base : Int32,
  count : Int32,
) -> FixedArray[Int32] {
  FixedArray::makei(count, fn(offset : Int32) -> Int32 {
    word(view, base + offset)
  })
}

///|
fn space_time_from_words(words : FixedArray[Int32]) -> JsValue {
  if words[0] == 0 {
    return js_null()
  }
  to_js(
    space_time_object(SpaceTime::{
      id: words[0],
      position: Vec3F::{
        x: fixed_point(words[1]),
        y: fixed_point(words[2]),
        z: fixed_point(words[3]),
      },
      radius: fixed_point(words[4]),
      extent: fixed_point(words[5]),
      metric: metric_name(words[6]),
    }),
  )
}

///|
fn celestial_from_words(words : FixedArray[Int32], tick : Int32) -> JsValue {
  if words[0] == 0 {
    return js_null()
  }
  let scale = fixed_point(words[8])
  to_js(
    celestial_object(Celestial::{
      id: words[0],
      kind: celestial_kind_name(words[11]),
      axis: Vec3F::{
        x: fixed_point(words[1]),
        y: fixed_point(words[2]),
        z: fixed_point(words[3]),
      },
      inner: fixed_point(words[4]),
      outer: fixed_point(words[5]),
      temperature: words[6],
      brightness: fixed_point(words[7]),
      timeScale: scale,
      loop_seconds: Float::from_int(words[9]) / Float::from_int(@core.TICK_RATE),
      time: Float::from_int(tick) * scale / Float::from_int(@core.TICK_RATE),
      turbulence: fixed_point(words[10]),
    }),
  )
}

///|
fn install_manifest(state : EngineState) -> InstallManifest raise {
  // The manifest only depends on authored state. Commands invalidate the
  // cache; the revision key then keeps repeated frames off the wasm export.
  let revision = wasm_revision(state.exports)
  if state.manifest_revision == revision {
    match state.manifest {
      Some(manifest) => return manifest
      None => ()
    }
  }
  let manifest = emit_manifest(state)
  state.manifest_revision = revision
  state.manifest = Some(manifest)
  manifest
}

///|
fn emit_manifest(state : EngineState) -> InstallManifest raise {
  wasm_install(state.exports)
  let address = wasm_install_address(state.exports)
  let length = wasm_install_length(state.exports)
  let view = memory_data_view(state.memory, address, length)
  if view_u32(view, 0) != INSTALL_MAGIC {
    raise bridge_error("Invalid install manifest magic")
  }
  if view_u32(view, 4) != 1 {
    raise bridge_error("Unsupported install manifest version")
  }
  let count = word(view, 3)
  let expected = (INSTALL_HEADER_WORDS + count * ENTITY_WORDS) * 4
  if length != expected {
    raise bridge_error(
      "Invalid install manifest length: \{length} != \{expected}",
    )
  }
  let entities : Array[Entity] = []
  let mut cursor = INSTALL_HEADER_WORDS
  for _ in 0..<count {
    entities.push(read_entity(view, cursor))
    cursor += ENTITY_WORDS
  }
  apply_labels(state, true, entities)
  let hash = hash_u64(word(view, 4), word(view, 5))
  let lamps : Array[Lamp] = []
  for index in 0..<word(view, 28) {
    let base = 29 + index * 3
    let lamp_id = word(view, base)
    let mut found = -1
    for entity_index in 0..<entities.length() {
      if entities[entity_index].id == lamp_id {
        found = entity_index
      }
    }
    if found < 0 {
      raise bridge_error("Lamp target is missing from installation: \{lamp_id}")
    }
    lamps.push(Lamp::{
      id: lamp_id,
      color: color_hex(word(view, base + 1)),
      intensity: fixed_point(word(view, base + 2)),
      position: entities[found].position,
    })
  }
  let meshes : Array[MeshResource] = []
  for mesh in state.host.meshes {
    if entities.any(fn(entity : Entity) -> Bool {
        entity.shape == @core.SHAPE_MESH && entity.meshId == mesh.id
      }) {
      // one entry per id, the last record standing: the renderers take the
      // first entry they find for an id
      let mut at = -1
      for index in 0..<meshes.length() {
        if meshes[index].id == mesh.id {
          at = index
        }
      }
      if at >= 0 {
        meshes[at] = mesh
      } else {
        meshes.push(mesh)
      }
    }
  }
  let textures : Array[TextureResource] = []
  for texture in state.host.textures {
    if entities.any(fn(entity : Entity) -> Bool {
        entity_uses_texture(entity, texture.id)
      }) {
      textures.push(texture)
    }
  }
  InstallManifest::{
    version: word(view, 1),
    revision: word(view, 2),
    entityCount: count,
    triangles: word(view, 7),
    staged: word(view, 6) == 1,
    light: Light::{
      position: world_vec3(view, @core.INSTALL_LIGHT),
      color: color_hex(word(view, 11)),
    },
    environment: Environment::{
      exposure: fixed_point(word(view, 12)),
      ambientColor: color_hex(word(view, 13)),
      ambientIntensity: fixed_point(word(view, 14)),
      aoStrength: fixed_point(word(view, 15)),
      aoRadius: fixed_point(word(view, 16)),
      bloomStrength: fixed_point(word(view, 17)),
      bloomThreshold: fixed_point(word(view, 18)),
      gradeSaturation: fixed_point(word(view, 19)),
      gradeContrast: fixed_point(word(view, 20)),
      gradeVignette: fixed_point(word(view, 21)),
      gradeLift: fixed_point(word(view, 22)),
      gradeGamma: fixed_point(word(view, 23)),
      gradeGain: fixed_point(word(view, 24)),
      gradeTone: fixed_point(word(view, 25)),
      skyStrength: fixed_point(word(view, 26)),
      shadowSoftness: fixed_point(word(view, 27)),
      ssrStrength: fixed_point(word(view, 38)),
      ambientModel: ambient_model_name(wasm_ambient_model(state.exports)),
      lampShadows: fixed_point(wasm_lamp_shadows(state.exports)),
      skyBackground: fixed_point(wasm_sky_background(state.exports)),
      haze: fixed_point(wasm_haze(state.exports)),
      hazeDistance: fixed_point(wasm_haze_distance(state.exports)),
      starField: fixed_point(wasm_star_field(state.exports)),
      aperture: fixed_point(wasm_aperture(state.exports)),
      focus: fixed_point(wasm_focus(state.exports)),
      autoExposure: fixed_point(wasm_auto_exposure(state.exports)),
    },
    hash,
    hashHex: hash_hex(hash),
    capacity: wasm_entity_capacity(state.exports),
    meshes: js_array_from(meshes),
    textures: js_array_from(textures),
    entities: js_array_from(entities),
    lamps: js_array_from(lamps.map(lamp_object)),
    spaceTime: space_time_from_words(
      words_from_view(view, INSTALL_STRUCTURE, @core.SPACE_TIME_WORDS),
    ),
    celestial: celestial_from_words(
      words_from_view(
        view,
        INSTALL_STRUCTURE + @core.SPACE_TIME_WORDS,
        @core.CELESTIAL_WORDS,
      ),
      wasm_tick(state.exports),
    ),
  }
}

///|
fn ensure_installation(
  state : EngineState,
  manifest : InstallManifest,
) -> Installation {
  if js_is_undefined(state.renderer) || js_is_null(state.renderer) {
    Installation::{
      id: "wasm-\{manifest.revision}-\{manifest.hashHex}",
      revision: manifest.revision,
      hash: manifest.hashHex,
      capacity: 0,
    }
  } else {
    let ensure_method = js_get(state.renderer, "ensureInstallation")
    let result = js_call1(ensure_method, state.renderer, to_js(manifest))
    let installation : Installation = from_js(result)
    installation
  }
}

///|
fn render_plan(state : EngineState) -> RenderPlan raise {
  let manifest = install_manifest(state)
  // the renderer can be swapped under a cached plan, so the installation is confirmed first
  let installation = ensure_installation(state, manifest)
  if state.plan_valid &&
    state.plan_tick == wasm_tick(state.exports) &&
    state.plan_revision == state.manifest_revision &&
    state.plan_cache is Some(plan) {
    return plan
  }
  let render_code = wasm_render(state.exports)
  if render_code == @core.ERR_SIM_BUDGET {
    raise bridge_error(
      "AF206: simulation step budget exceeded (\{@core.MAX_SIM_STEPS_PER_CALL}); call warmSimulation first",
    )
  }
  if render_code == @core.ERR_CAPACITY {
    raise bridge_error(
      "AF301: the frame's skinned draws need more palette slots than a frame holds (\{@core.MAX_PALETTES} draws of at most \{@core.MAX_SKIN_BONES} bones)",
    )
  }
  if render_code < 0 {
    raise bridge_error("Failed to render plan: \{render_code}")
  }
  let plan = read_plan(state, manifest, installation)
  state.plan_valid = true
  state.plan_tick = wasm_tick(state.exports)
  state.plan_revision = state.manifest_revision
  state.plan_cache = Some(plan)
  plan
}

///|
// the frame's bone palettes as a view on wasm memory: sixteen floats per slot,
// a run per skinned draw in draw order; null when nothing is skinned
fn plan_bones(state : EngineState) -> JsValue {
  let bytes = wasm_bones_length(state.exports)
  let bones : JsValue = if bytes > 0 {
    to_js(
      memory_floats(state.memory, wasm_bones_address(state.exports), bytes / 4),
    )
  } else {
    js_null()
  }
  bones
}

///|
fn read_plan(
  state : EngineState,
  manifest : InstallManifest,
  installation : Installation,
) -> RenderPlan raise {
  let address = wasm_plan_address(state.exports)
  let length = wasm_plan_length(state.exports)
  let mut view = memory_data_view(state.memory, address, length)
  if view_u32(view, 0) != PLAN_MAGIC {
    raise bridge_error("Invalid frame request magic")
  }
  if view_u32(view, 4) != @core.PLAN_VERSION {
    raise bridge_error("Unsupported frame request version")
  }
  // the header counts what the frame draws and what it leaves out: a record
  // of seventy-one words for each of the first, the entity's sixty-seven and
  // the four that key it, then four words for each of the rest, so the length
  // counts both
  let count = word(view, 19)
  let culled = word(view, @core.REQUEST_CULLED)
  let expected = (
      REQUEST_HEADER_WORDS +
      count * PLAN_RECORD_WORDS +
      culled * @core.CULLED_WORDS
    ) *
    4
  if length != expected {
    raise bridge_error("Invalid frame request length: \{length} != \{expected}")
  }
  let install_hash = hash_u64(word(view, 3), word(view, 4))
  if install_hash != manifest.hash {
    raise bridge_error("Frame request does not match install manifest")
  }
  // from here the plan owns its bytes, a copy of the region: the entity objects
  // a tool reads later are the ones of this frame, not of whatever the engine
  // rendered since. The renderer reads the words through typed views and no
  // object is made per entity; the objects are made the first time they are
  // asked for (plan_draws)
  let words = i32_array_copy(memory_ints(state.memory, address, length / 4))
  let floats = words_floats(words)
  view = words_view(words)
  // every position in a plan is relative to its render origin, which rides in
  // the header: the page adds it back for a world position
  let origin = world_vec3(view, @core.REQUEST_VIEW)
  let (particle_counts, particles) = plan_particles(state, view, count)
  let (scatters, frame_textures) = read_scatter(state)
  let (sky_table, sky_scale) = read_sky_table(state, frame_textures)
  let hash = hash_u64(word(view, 22), word(view, 23))
  let snapshot = hash_u64(word(view, 40), word(view, 41))
  RenderPlan::{
    version: word(view, 1),
    revision: word(view, 2),
    installHash: install_hash,
    installHashHex: hash_hex(install_hash),
    installation,
    width: word(view, 5),
    height: word(view, 6),
    selectedId: word(view, 7),
    staged: word(view, 8) == 1,
    origin,
    camera: Camera::{
      position: fixed_vec3d(view, 9),
      target: fixed_vec3d(view, 12),
      focal: fixed_point(word(view, 21)),
    },
    light: Light::{
      position: relative_vec3(view, @core.REQUEST_LIGHT, @core.REQUEST_VIEW),
      color: color_hex(word(view, 18)),
    },
    environment: Environment::{
      exposure: fixed_point(word(view, 24)),
      ambientColor: color_hex(word(view, 25)),
      ambientIntensity: fixed_point(word(view, 26)),
      aoStrength: fixed_point(word(view, 27)),
      aoRadius: fixed_point(word(view, 28)),
      bloomStrength: fixed_point(word(view, 29)),
      bloomThreshold: fixed_point(word(view, 30)),
      gradeSaturation: fixed_point(word(view, 31)),
      gradeContrast: fixed_point(word(view, 32)),
      gradeVignette: fixed_point(word(view, 33)),
      gradeLift: fixed_point(word(view, 34)),
      gradeGamma: fixed_point(word(view, 35)),
      gradeGain: fixed_point(word(view, 36)),
      gradeTone: fixed_point(word(view, 37)),
      skyStrength: fixed_point(word(view, 42)),
      shadowSoftness: fixed_point(word(view, 43)),
      ssrStrength: fixed_point(word(view, 63)),
      ambientModel: ambient_model_name(word(view, 64)),
      lampShadows: fixed_point(word(view, 65)),
      skyBackground: fixed_point(word(view, 66)),
      haze: fixed_point(word(view, 67)),
      hazeDistance: fixed_point(word(view, 68)),
      starField: fixed_point(word(view, 69)),
      aperture: fixed_point(word(view, @core.REQUEST_APERTURE)),
      focus: fixed_point(word(view, @core.REQUEST_FOCUS)),
      autoExposure: fixed_point(word(view, @core.REQUEST_AUTO_EXPOSURE)),
    },
    entityCount: count,
    culled: js_array_new(),
    culledReady: false,
    culledCount: culled,
    lamps: js_array_from(frame_lamps(view)),
    triangles: word(view, 20),
    tick: word(view, 38),
    tickRate: word(view, 39),
    snapshotHash: snapshot,
    snapshotHashHex: hash_hex(snapshot),
    hash,
    hashHex: hash_hex(hash),
    draws: js_array_new(),
    drawsReady: false,
    words: to_js(words),
    floats: to_js(floats),
    particleCounts: particle_counts,
    particles,
    scatters,
    frameTextures: frame_textures,
    skyTable: sky_table,
    skyScale: sky_scale,
    timeMode: time_mode_name(
      wasm_sim_active(state.exports) == 1,
      state.external_feed_count,
    ),
    simVersion: @core.SIM_VERSION,
    simDigestHex: hash_hex(
      hash_u64(
        wasm_sim_digest_lo(state.exports),
        wasm_sim_digest_hi(state.exports),
      ),
    ),
    externalFeedDigest: external_feed_digest(state),
    spaceTime: space_time_from_words(
      words_from_view(view, REQUEST_STRUCTURE, @core.SPACE_TIME_WORDS),
    ),
    celestial: celestial_from_words(
      words_from_view(
        view,
        REQUEST_STRUCTURE + @core.SPACE_TIME_WORDS,
        @core.CELESTIAL_WORDS,
      ),
      word(view, 38),
    ),
    bones: plan_bones(state),
    shadowBox: plan_shadow_box(view),
  }
}

///|
// the shadow box the frame fitted, read off the five words after the key
// light. The words of the box that never fitted anything are the constants
// the core began with, and that is how a fallback is told apart
fn plan_shadow_box(view : JsDataView) -> PlanShadowBox {
  let cx = float_word(view, @core.REQUEST_SHADOW)
  let cy = float_word(view, @core.REQUEST_SHADOW + 1)
  let half = float_word(view, @core.REQUEST_SHADOW + 2)
  let near = float_word(view, @core.REQUEST_SHADOW + 3)
  let far = float_word(view, @core.REQUEST_SHADOW + 4)
  let fitted = !(cx == 0.0F &&
    cy == 0.0F &&
    half == @core.SHADOW_HALF &&
    near == @core.SHADOW_NEAR &&
    far == @core.SHADOW_FAR)
  PlanShadowBox::{
    centre: Vec3F::{ x: cx, y: cy, z: 0.0F, },
    half,
    near,
    far,
    texel: half * 2.0F / Float::from_int(@core.SHADOW_SIZE),
    fitted,
  }
}

///|
// per draw of the frame: how many particles stand for it, and the view of their
// matrices. Both null when the frame has none
fn plan_particles(
  state : EngineState,
  view : JsDataView,
  count : Int32,
) -> (JsValue, JsValue) raise {
  let length = wasm_particles_length(state.exports)
  if length <= 0 {
    return (js_null(), js_null())
  }
  let address = wasm_particles_address(state.exports)
  let systems_view = memory_data_view(state.memory, address, length)
  if word(systems_view, 0) != PARTICLE_MAGIC || word(systems_view, 1) != 1 {
    raise bridge_error("Invalid particle buffer")
  }
  let systems = word(systems_view, 3)
  let counts = js_i32_array_new(count)
  let matrices : Array[JsValue] = []
  for _ in 0..<count {
    matrices.push(js_null())
  }
  let mut offset = 5 + 2 * systems
  for system in 0..<systems {
    let id = word(systems_view, 5 + system)
    let particles = word(systems_view, 5 + systems + system)
    // the draw that carries the system is found by its id
    let mut cursor = REQUEST_HEADER_WORDS
    for index in 0..<count {
      if word(view, cursor + @core.ENT_ID) == id {
        i32_set(counts, index, particles)
        matrices[index] = to_js(
          memory_floats(
            state.memory,
            address + offset * 4,
            particles * PARTICLE_FLOATS,
          ),
        )
      }
      cursor += PLAN_RECORD_WORDS
    }
    offset += particles * PARTICLE_FLOATS
  }
  (to_js(counts), to_js(js_array_from(matrices)))
}

///|
// the evaluated readout of a tick (`observe_evaluated` in the wasm host):
// every alive entity as that tick evaluates it, in the record format of a
// plan and with its matrices, in the observation region. None when the tick
// cannot be evaluated now, and none when the scene has moved past the plan the
// caller holds: the readout evaluates the world as it is and says so by
// another snapshot hash
fn evaluated_readout(
  state : EngineState,
  tick : Int32,
  snapshot : UInt64,
) -> JsDataView? {
  if wasm_observe_evaluated(state.exports, tick) < 0 {
    return None
  }
  let hash = hash_u64(
    wasm_evaluated_snapshot_lo(state.exports),
    wasm_evaluated_snapshot_hi(state.exports),
  )
  if hash != snapshot {
    return None
  }
  Some(
    memory_data_view(
      state.memory,
      wasm_observe_address(state.exports),
      wasm_evaluated_length(state.exports),
    ),
  )
}

///|
// one record's entity object: its words read again, with its label and, for a
// record of the plan, the particles that stand for an emitter. `at` is where
// the record begins in the view: a plan's records follow its header, the
// readout's begin at its first word
fn plan_entity(
  plan : RenderPlan,
  view : JsDataView,
  labels : Map[Int32, String],
  at : Int32,
  in_plan~ : Bool = true,
) -> Entity {
  let entity = read_entity(view, at, world_position=false, keyed=in_plan)
  match labels.get(entity.id) {
    Some(text) => entity.label = text
    None => ()
  }
  if in_plan {
    let index = (at - REQUEST_HEADER_WORDS) / PLAN_RECORD_WORDS
    let counts : JsInt32Array = from_js(plan.particleCounts)
    if !js_is_null(plan.particleCounts) && i32_get(counts, index) > 0 {
      entity.particleCount = i32_get(counts, index)
      entity.particleMatrices = js_array_get(plan.particles, index)
    }
  }
  entity
}

///|
// the entity objects of the plan's records [first, first + count): made when a
// tool first reads them, from the plan's own words
fn plan_span(
  state : EngineState,
  plan : RenderPlan,
  first : Int32,
  count : Int32,
) -> JsArray {
  let words : JsInt32Array = from_js(plan.words)
  let view = words_view(words)
  let labels = active_labels(state, true)
  let entities : Array[Entity] = []
  for index in first..<(first + count) {
    entities.push(
      plan_entity(
        plan,
        view,
        labels,
        REQUEST_HEADER_WORDS + index * PLAN_RECORD_WORDS,
      ),
    )
  }
  js_array_from(entities)
}

///|
fn plan_draws(state : EngineState, plan : RenderPlan) -> JsArray {
  if !plan.drawsReady {
    plan.draws = plan_span(state, plan, 0, plan.entityCount)
    plan.drawsReady = true
  }
  plan.draws
}

///|
fn label_of(labels : Map[Int32, String], id : Int32) -> String {
  match labels.get(id) {
    Some(text) => text
    None => ""
  }
}

///|
// what a plan that can no longer be completed says of an entity it left out:
// its id and where it stood. Everything else is left at nothing
fn plan_named(
  view : JsDataView,
  labels : Map[Int32, String],
  at : Int32,
) -> Entity {
  let id = word(view, at)
  Entity::{
    id,
    shape: 0,
    position: Vec3D::{
      x: float_word(view, at + 1).to_double(),
      y: float_word(view, at + 2).to_double(),
      z: float_word(view, at + 3).to_double(),
    },
    scale: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    rotation: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    color: color_hex(0),
    metallic: 0.0F,
    roughness: 0.0F,
    emissive: 0.0F,
    opacity: 0.0F,
    transmission: 0.0F,
    specular: 0.0F,
    opacityMode: opacity_mode_name(0),
    absorption: 0.0F,
    pattern: 0,
    patternScale: 0.0F,
    clearcoat: 0.0F,
    meshId: 0,
    textureId: 0,
    normalTextureId: 0,
    roughnessTextureId: 0,
    emissiveTextureId: 0,
    metallicTextureId: 0,
    aoTextureId: 0,
    heightTextureId: 0,
    heightScale: 0.0F,
    scatter: 0.0F,
    shellEdge: 0.0F,
    shellRim: 0.0F,
    lineWidth: 1.0F,
    boneBase: -1,
    parentId: 0,
    model: js_array_new(),
    normalMatrix: js_array_new(),
    uvScale: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    uvOffset: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    particleCount: 0,
    particleMatrices: js_null(),
    label: label_of(labels, id),
    groupKeyLo: 0,
    groupKeyHi: 0,
    matrixHashLo: 0,
    matrixHashHi: 0,
  }
}

///|
// the entities the frame left out, as the objects they always were: completed
// from the evaluated readout of the plan's tick, where each has the record the
// plan did not write for it. The plan's own bytes name each one by four words
fn plan_left_out(state : EngineState, plan : RenderPlan) -> JsArray {
  let words : JsInt32Array = from_js(plan.words)
  let view = words_view(words)
  let labels = active_labels(state, true)
  let entities : Array[Entity] = []
  let mut cursor = REQUEST_HEADER_WORDS + plan.entityCount * PLAN_RECORD_WORDS
  let readout = evaluated_readout(state, plan.tick, plan.snapshotHash)
  // the readout's records by id
  let records : Map[Int32, Int32] = Map([])
  let source = match readout {
    Some(records_view) => {
      let total = wasm_evaluated_length(state.exports) / 4 / ENTITY_WORDS
      for index in 0..<total {
        records.set(
          word(records_view, index * ENTITY_WORDS + @core.ENT_ID),
          index * ENTITY_WORDS,
        )
      }
      records_view
    }
    None => view
  }
  let complete = readout is Some(_)
  for _ in 0..<plan.culledCount {
    let id = i32_get(words, cursor)
    let record = if complete { records.get(id) } else { None }
    match record {
      Some(at) =>
        entities.push(plan_entity(plan, source, labels, at, in_plan=false))
      None => entities.push(plan_named(view, labels, cursor))
    }
    cursor += @core.CULLED_WORDS
  }
  js_array_from(entities)
}

///|
// the entities the frame left out. A tool reading them gets what it always
// got; the frame itself never asks
fn plan_culled(state : EngineState, plan : RenderPlan) -> JsArray {
  if !plan.culledReady {
    plan.culled = plan_left_out(state, plan)
    plan.culledReady = true
  }
  plan.culled
}

///|
// one draw's object, by its record: what a group makes of its first draw
fn plan_draw_at(
  state : EngineState,
  plan : RenderPlan,
  index : Int32,
) -> JsValue {
  let words : JsInt32Array = from_js(plan.words)
  to_js(
    plan_entity(
      plan,
      words_view(words),
      active_labels(state, true),
      REQUEST_HEADER_WORDS + index * PLAN_RECORD_WORDS,
    ),
  )
}

///|
// the plan as the page and the renderers get it: its header as plain fields and
// the frame's words as two views a tool's JSON leaves out. The entity objects
// are a getter: the first read makes them, later reads find them
fn plan_value(state : EngineState, plan : RenderPlan) -> JsValue {
  // a copy, not the record itself: the record's fields stay what they are
  let object = plan_public(to_js(plan))
  js_define_hidden(object, "words", plan.words)
  js_define_hidden(object, "floats", plan.floats)
  js_define_hidden(object, "particleCounts", plan.particleCounts)
  js_define_hidden(object, "particles", plan.particles)
  js_define_hidden(
    object,
    "materialise",
    to_js(fn(index : Int32) -> JsValue { plan_draw_at(state, plan, index) }),
  )
  js_define_getter(object, "draws", fn() { to_js(plan_draws(state, plan)) })
  js_define_getter(object, "culled", fn() { to_js(plan_culled(state, plan)) })
  to_js(object)
}

///|
fn ambient_model_name(code : Int32) -> String {
  if code == 1 {
    "sky"
  } else {
    "hemisphere"
  }
}

///|
fn frame_lamps(view : JsDataView) -> Array[JsObject] {
  let lamps : Array[JsObject] = []
  for index in 0..<word(view, 44) {
    let base = 45 + index * 6
    let lamp = Lamp::{
      id: word(view, base),
      color: color_hex(word(view, base + 4)),
      intensity: fixed_point(word(view, base + 5)),
      position: fixed_vec3d(view, base + 1),
    }
    lamps.push(lamp_object(lamp))
  }
  lamps
}

///|
fn reset_command(seed : Int32) -> FixedArray[Byte] {
  let command = command_buffer(5)
  put_u8(command, 0, @core.CMD_RESET)
  put_u32(command, 1, seed.reinterpret_as_uint())
  command
}

///|
fn ping_command() -> FixedArray[Byte] {
  let command = command_buffer(1)
  put_u8(command, 0, @core.CMD_PING)
  command
}

///|
fn spawn_command(
  shape : Int32,
  position : Vec3D,
  scale : Vec3F,
  rotation : Vec3F,
  color : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(53)
  put_u8(command, 0, @core.CMD_SPAWN)
  put_u8(command, 1, shape)
  put_place(command, 2, position)
  put_vec3(command, 26, scale)
  put_vec3(command, 38, rotation)
  put_color(command, 50, color)
  command
}

///|
fn spawn_mesh_command(
  mesh_id : Int32,
  position : Vec3D,
  scale : Vec3F,
  rotation : Vec3F,
  color : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(56)
  put_u8(command, 0, @core.CMD_SPAWN_MESH)
  put_i32(command, 1, mesh_id)
  put_place(command, 5, position)
  put_vec3(command, 29, scale)
  put_vec3(command, 41, rotation)
  put_color(command, 53, color)
  command
}

///|
// a move carries a world position, the other transforms a 32-bit quantity
fn move_command(id : Int32, position : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(29)
  put_u8(command, 0, @core.CMD_MOVE)
  put_i32(command, 1, id)
  put_place(command, 5, position)
  command
}

///|
fn transform_command(
  opcode : Int32,
  id : Int32,
  value : Vec3F,
) -> FixedArray[Byte] {
  let command = command_buffer(17)
  put_u8(command, 0, opcode)
  put_i32(command, 1, id)
  put_vec3(command, 5, value)
  command
}

///|
fn color_command(id : Int32, color : Int32) -> FixedArray[Byte] {
  let command = command_buffer(8)
  put_u8(command, 0, @core.CMD_COLOR)
  put_i32(command, 1, id)
  put_color(command, 5, color)
  command
}

///|
fn delete_command(id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(5)
  put_u8(command, 0, @core.CMD_DELETE)
  put_i32(command, 1, id)
  command
}

///|
fn camera_command(position : Vec3D, target : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(49)
  put_u8(command, 0, @core.CMD_CAMERA)
  put_place(command, 1, position)
  put_place(command, 25, target)
  command
}

///|
fn camera_focal_command(
  position : Vec3D,
  target : Vec3D,
  focal : Float,
) -> FixedArray[Byte] {
  let command = command_buffer(53)
  put_u8(command, 0, @core.CMD_CAMERA_FOCAL)
  put_place(command, 1, position)
  put_place(command, 25, target)
  put_i32(command, 49, fixed(focal))
  command
}

///|
fn anchor_command(position : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(@core.ANCHOR_BYTES)
  put_u8(command, 0, @core.CMD_ANCHOR)
  put_place(command, 1, position)
  command
}

///|
fn light_command(position : Vec3D, color : Int32) -> FixedArray[Byte] {
  let command = command_buffer(28)
  put_u8(command, 0, @core.CMD_LIGHT)
  put_place(command, 1, position)
  put_color(command, 25, color)
  command
}

///|
fn material_command(
  id : Int32,
  metallic : Float,
  roughness : Float,
  emissive : Float,
  pattern : Int32,
  pattern_scale : Float,
  clearcoat : Float,
  scatter : Float,
) -> FixedArray[Byte] {
  let command = command_buffer(33)
  put_u8(command, 0, @core.CMD_MATERIAL)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(metallic))
  put_i32(command, 9, fixed(roughness))
  put_i32(command, 13, fixed(emissive))
  put_i32(command, 17, pattern)
  put_i32(command, 21, fixed(pattern_scale))
  put_i32(command, 25, fixed(clearcoat))
  put_i32(command, 29, fixed(scatter))
  command
}

///|
fn environment_command(
  exposure : Float,
  ambient_color : Int32,
  ambient_intensity : Float,
  ao_strength : Float,
  ao_radius : Float,
  bloom_strength : Float,
  bloom_threshold : Float,
  grade_saturation : Float,
  grade_contrast : Float,
  grade_vignette : Float,
  grade_lift : Float,
  grade_gamma : Float,
  grade_gain : Float,
  grade_tone : Float,
  sky_strength : Float,
  shadow_softness : Float,
  ssr_strength : Float,
  ambient_model : Int32,
  lamp_shadows : Float,
  sky_background : Float,
  haze : Float,
  haze_distance : Float,
  star_field : Float,
  aperture : Float,
  focus : Float,
  auto_exposure : Float,
) -> FixedArray[Byte] {
  let command = command_buffer(104)
  put_u8(command, 0, @core.CMD_ENVIRONMENT)
  put_i32(command, 1, fixed(exposure))
  put_color(command, 5, ambient_color)
  put_i32(command, 8, fixed(ambient_intensity))
  put_i32(command, 12, fixed(ao_strength))
  put_i32(command, 16, fixed(ao_radius))
  put_i32(command, 20, fixed(bloom_strength))
  put_i32(command, 24, fixed(bloom_threshold))
  put_i32(command, 28, fixed(grade_saturation))
  put_i32(command, 32, fixed(grade_contrast))
  put_i32(command, 36, fixed(grade_vignette))
  put_i32(command, 40, fixed(grade_lift))
  put_i32(command, 44, fixed(grade_gamma))
  put_i32(command, 48, fixed(grade_gain))
  put_i32(command, 52, fixed(grade_tone))
  put_i32(command, 56, fixed(sky_strength))
  put_i32(command, 60, fixed(shadow_softness))
  put_i32(command, 64, fixed(ssr_strength))
  put_i32(command, 68, ambient_model)
  put_i32(command, 72, fixed(lamp_shadows))
  put_i32(command, 76, fixed(sky_background))
  put_i32(command, 80, fixed(haze))
  put_i32(command, 84, fixed(haze_distance))
  put_i32(command, 88, fixed(star_field))
  put_i32(command, 92, fixed(aperture))
  put_i32(command, 96, fixed(focus))
  put_i32(command, 100, fixed(auto_exposure))
  command
}

///|
fn texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn normal_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_NORMAL_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn parent_command(id : Int32, parent_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_PARENT)
  put_i32(command, 1, id)
  put_i32(command, 5, parent_id)
  command
}

///|
fn roughness_texture_command(
  id : Int32,
  texture_id : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_ROUGHNESS_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn emissive_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_EMISSIVE_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn metallic_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_METALLIC_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn opacity_command(id : Int32, opacity : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_OPACITY)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(opacity))
  command
}

///|
fn transmission_command(id : Int32, transmission : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_TRANSMISSION)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(transmission))
  command
}

///|
fn absorption_command(id : Int32, absorption : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_ABSORPTION)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(absorption))
  command
}

///|
fn frame_command(width : Int32, height : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_FRAME)
  put_i32(command, 1, width)
  put_i32(command, 5, height)
  command
}

///|
fn specular_command(id : Int32, specular : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_SPECULAR)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(specular))
  command
}

///|
fn ao_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_AO_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn height_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_HEIGHT_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn height_scale_command(id : Int32, scale : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_HEIGHT_SCALE)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(scale))
  command
}

///|
fn shell_command(id : Int32, edge : Float, rim : Float) -> FixedArray[Byte] {
  let command = command_buffer(13)
  put_u8(command, 0, @core.CMD_SHELL)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(edge))
  put_i32(command, 9, fixed(rim))
  command
}

///|
fn line_width_command(id : Int32, width : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_LINE_WIDTH)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(width))
  command
}

///|
fn opacity_mode_command(id : Int32, mode : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_OPACITY_MODE)
  put_i32(command, 1, id)
  put_i32(command, 5, mode)
  command
}

///|
fn uv_transform_command(
  id : Int32,
  scale : Vec3F,
  offset : Vec3F,
) -> FixedArray[Byte] {
  let command = command_buffer(21)
  put_u8(command, 0, @core.CMD_UV_TRANSFORM)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(scale.x))
  put_i32(command, 9, fixed(scale.y))
  put_i32(command, 13, fixed(offset.x))
  put_i32(command, 17, fixed(offset.y))
  command
}

///|
fn mesh_hash_hex(state : EngineState, id : Int32) -> String {
  if id < 1 {
    "0000000000000000"
  } else {
    hash_hex(
      hash_u64(
        wasm_mesh_hash_low(state.exports, id),
        wasm_mesh_hash_high(state.exports, id),
      ),
    )
  }
}

///|
fn mesh_upload_state(
  state : EngineState,
  vertices : JsValue,
  indices : JsValue,
) -> MeshUploadResult {
  let vertex_count = js_array_length(vertices) / 8
  let index_count = js_array_length(indices)
  // one native pass validates and one copies; typed arrays are accepted too
  if !js_array_finite_numbers(vertices) ||
    !js_array_whole_numbers(indices) ||
    js_array_length(vertices) % 8 != 0 ||
    vertex_count < 3 ||
    vertex_count > MAX_MESH_VERTICES ||
    index_count < 3 ||
    index_count % 3 != 0 ||
    index_count > MAX_MESH_INDICES {
    state.last_code = @core.ERR_INVALID_VALUE
    return MeshUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
    }
  }
  let address = wasm_mesh_address(state.exports)
  let vertex_view = memory_floats(state.memory, address, vertex_count * 8)
  floats_set_array(vertex_view, vertices)
  let index_address = address + vertex_count * 8 * 4
  let index_view = memory_u32(state.memory, index_address, index_count)
  let index_values = js_ints(indices)
  for index in 0..<index_count {
    u32_set(index_view, index, index_values[index].reinterpret_as_uint())
  }
  state.last_code = wasm_mesh_upload(state.exports, vertex_count, index_count)
  if state.last_code < 0 {
    MeshUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
    }
  } else {
    let result = MeshUploadResult::{
      code: 0,
      id: state.last_code,
      hashHex: mesh_hash_hex(state, state.last_code),
    }
    host_mesh_store(state, MeshResource::{
      id: result.id,
      hashHex: result.hashHex,
      topology: "triangles",
      vertices: js_numbers_copy(vertices),
      indices: js_numbers_copy(indices),
      vertexCount: vertex_count,
      indexCount: index_count,
      bake: js_null(),
      colours: js_null(),
      bones: js_null(),
      skin: js_null(),
    })
    result
  }
}

///|
fn mesh_update_state(
  state : EngineState,
  id : Int32,
  vertices : JsValue,
) -> Int32 {
  let mut found = -1
  for index in 0..<state.host.meshes.length() {
    if state.host.meshes[index].id == id {
      found = index
    }
  }
  if found < 0 {
    state.last_code = @core.ERR_NOT_FOUND
    return state.last_code
  }
  // one native pass validates and one copies; typed arrays are accepted too
  let length = state.host.meshes[found].vertexCount * 8
  if js_array_length(vertices) != length || !js_array_finite_numbers(vertices) {
    state.last_code = @core.ERR_INVALID_VALUE
    return state.last_code
  }
  let address = wasm_mesh_address(state.exports)
  let view = memory_floats(state.memory, address, length)
  floats_set_array(view, vertices)
  state.last_code = wasm_mesh_update(state.exports, id)
  if state.last_code < 0 {
    return state.last_code
  }
  let previous = state.host.meshes[found]
  let mesh_hash = hash_u64(
    wasm_mesh_hash_low(state.exports, id),
    wasm_mesh_hash_high(state.exports, id),
  )
  state.host.meshes[found] = MeshResource::{
    id,
    hashHex: hash_hex(mesh_hash),
    topology: previous.topology,
    vertices: js_numbers_copy(vertices),
    indices: previous.indices,
    vertexCount: previous.vertexCount,
    indexCount: previous.indexCount,
    bake: mesh_bake_view(state, id, previous.vertexCount, previous.indexCount),
    colours: previous.colours,
    bones: previous.bones,
    skin: previous.skin,
  }
  note_external_mesh_update(state, id, mesh_hash)
  state.manifest_revision = -1
  state.plan_valid = false
  0
}

///|
fn texture_hash_hex(state : EngineState, id : Int32) -> String {
  if id < 1 {
    "0000000000000000"
  } else {
    hash_hex(
      hash_u64(
        wasm_texture_hash_low(state.exports, id),
        wasm_texture_hash_high(state.exports, id),
      ),
    )
  }
}

///|
// the texture store is content-addressed, so an upload can hand back a
// texture it already holds: its host record is replaced where it stands
// rather than listed a second time
fn cache_host_texture(state : EngineState, texture : TextureResource) -> Unit {
  let mut found = -1
  for index in 0..<state.host.textures.length() {
    if state.host.textures[index].id == texture.id {
      found = index
    }
  }
  if found >= 0 {
    state.host.textures[found] = texture
  } else {
    host_texture_store(state, texture)
  }
}

///|
fn texture_upload_state(
  state : EngineState,
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  pixels : JsValue,
) -> TextureUploadResult {
  let byte_count = width * height * 4
  // a typed byte array is copied natively; a plain array is checked byte by byte
  let typed = js_is_byte_array(pixels)
  if width < 1 ||
    width > @core.MAX_TEXTURE_DIMENSION ||
    height < 1 ||
    height > @core.MAX_TEXTURE_DIMENSION ||
    (wrap != @core.TEXTURE_WRAP_REPEAT && wrap != @core.TEXTURE_WRAP_CLAMP) ||
    (
      filter != @core.TEXTURE_FILTER_NEAREST &&
      filter != @core.TEXTURE_FILTER_LINEAR
    ) ||
    byte_count > @core.MAX_TEXTURE_BYTES ||
    (!typed && !js_array_bytes(pixels)) ||
    js_array_length(pixels) != byte_count {
    state.last_code = @core.ERR_INVALID_VALUE
    return TextureUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      width: 0,
      height: 0,
    }
  }
  let address = wasm_texture_address(state.exports)
  let view = memory_bytes(state.memory, address, byte_count)
  if typed {
    bytes_set_array(view, pixels)
  } else {
    let values = js_ints(pixels)
    for index in 0..<byte_count {
      u8_set(view, index, values[index])
    }
  }
  state.last_code = wasm_texture_upload(
    state.exports,
    width,
    height,
    wrap,
    filter,
    byte_count,
  )
  if state.last_code < 0 {
    TextureUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      width: 0,
      height: 0,
    }
  } else {
    let result = TextureUploadResult::{
      code: 0,
      id: state.last_code,
      hashHex: texture_hash_hex(state, state.last_code),
      width,
      height,
    }
    cache_host_texture(state, TextureResource::{
      id: result.id,
      hashHex: result.hashHex,
      width,
      height,
      wrap,
      filter,
      pixels: js_numbers_copy(pixels),
    })
    result
  }
}

///|
fn query_state(state : EngineState, x : Float, y : Float) -> QueryResult {
  let id = wasm_query(
    state.exports,
    @math.round(x.to_double()).to_int(),
    @math.round(y.to_double()).to_int(),
  )
  // picking selects inside the engine, and the selection is in the plan
  state.plan_valid = false
  QueryResult::{ id, observation: observe_state(state, true), }
}

///|
fn write_float_field(state : EngineState, values : Array[Float]) -> Unit {
  let input = memory_floats(state.memory, ML_INPUT_ADDRESS, values.length())
  for index in 0..<values.length() {
    float_set(input, index, values[index])
  }
}

///|
fn write_reference_field(state : EngineState, values : Array[Float]) -> Unit {
  let reference = memory_floats(
    state.memory,
    ML_REFERENCE_ADDRESS,
    values.length(),
  )
  for index in 0..<values.length() {
    float_set(reference, index, values[index])
  }
}

///|
fn diffusion_hash_hex(state : EngineState) -> String {
  hash_hex(
    hash_u64(
      wasm_diffusion_hash_low(state.exports),
      wasm_diffusion_hash_high(state.exports),
    ),
  )
}

///|
fn diffusion_checkpoint_state(state : EngineState) -> JsArray {
  let length = wasm_diffusion_checkpoint(state.exports)
  let checkpoint = memory_floats(state.memory, ML_CHECKPOINT_ADDRESS, length)
  let values : Array[Float] = []
  for index in 0..<length {
    values.push(float_get(checkpoint, index))
  }
  js_array_from(values)
}

///|
fn diffusion_restore_state(state : EngineState, values : Array[Float]) -> Int32 {
  if values.length() != DIFFUSION_PARAMETERS {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_restore(state.exports, values.length())
  }
  state.last_code
}

///|
fn diffusion_learn_state(
  state : EngineState,
  values : Array[Float],
  width : Int32,
  height : Int32,
  epochs : Int32,
  seed : Int32,
) -> DiffusionResult {
  // a seed, a size or an epoch count that was not a number never reaches the network
  if rejected([width, height, epochs, seed]) || !finite_field(values) {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_learn(
      state.exports,
      values.length(),
      width,
      height,
      epochs,
      seed,
    )
  }
  DiffusionResult::{
    code: state.last_code,
    loss: wasm_diffusion_loss(state.exports),
    initialLoss: wasm_diffusion_initial_loss(state.exports),
    bestLoss: wasm_diffusion_best_loss(state.exports),
    finalLoss: wasm_diffusion_final_loss(state.exports),
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn find_texture(state : EngineState, id : Int32) -> TextureResource? {
  for texture in state.host.textures {
    if texture.id == id {
      return Some(texture)
    }
  }
  None
}

///|
fn texture_luminance_field(texture : TextureResource) -> Array[Float] {
  let pixels = js_ints(to_js(texture.pixels))
  let field : Array[Float] = []
  let length = texture.width * texture.height
  for index in 0..<length {
    let r = Float::from_int(pixels[index * 4])
    let g = Float::from_int(pixels[index * 4 + 1])
    let b = Float::from_int(pixels[index * 4 + 2])
    field.push((0.2126F * r + 0.7152F * g + 0.0722F * b) / 255.0F)
  }
  field
}

///|
fn texture_channel_field(
  texture : TextureResource,
  channel : Int32,
) -> Array[Float]? {
  if channel < 0 || channel > 4 {
    return None
  }
  let pixels = js_ints(to_js(texture.pixels))
  let field : Array[Float] = []
  let length = texture.width * texture.height
  for index in 0..<length {
    let value = if channel == 0 {
      let r = Float::from_int(pixels[index * 4])
      let g = Float::from_int(pixels[index * 4 + 1])
      let b = Float::from_int(pixels[index * 4 + 2])
      (0.2126F * r + 0.7152F * g + 0.0722F * b) / 255.0F
    } else {
      Float::from_int(pixels[index * 4 + channel - 1]) / 255.0F
    }
    field.push(value)
  }
  Some(field)
}

///|
fn diffusion_texture_result(
  state : EngineState,
  code : Int32,
) -> DiffusionResult {
  DiffusionResult::{
    code,
    loss: 0.0F,
    initialLoss: 0.0F,
    bestLoss: 0.0F,
    finalLoss: 0.0F,
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn diffusion_learn_texture_state(
  state : EngineState,
  texture_id : Int32,
  epochs : Int32,
  seed : Int32,
  channel : Int32,
) -> DiffusionResult {
  match find_texture(state, texture_id) {
    Some(texture) =>
      match texture_channel_field(texture, channel) {
        Some(field) =>
          if field.length() > MAX_DIFFUSION_VALUES {
            state.last_code = @core.ERR_INVALID_VALUE
            diffusion_texture_result(state, state.last_code)
          } else {
            diffusion_learn_state(
              state,
              field,
              texture.width,
              texture.height,
              epochs,
              seed,
            )
          }
        None => {
          state.last_code = @core.ERR_INVALID_VALUE
          diffusion_texture_result(state, state.last_code)
        }
      }
    None => {
      state.last_code = @core.ERR_NOT_FOUND
      diffusion_texture_result(state, state.last_code)
    }
  }
}

///|
fn diffusion_learn_textures_state(
  state : EngineState,
  texture_ids : Array[Int32],
  epochs : Int32,
  seed : Int32,
) -> DiffusionResult {
  let count = texture_ids.length()
  if count < 1 ||
    count > MAX_TEXTURE_SET ||
    epochs < 1 ||
    epochs > 4_096 ||
    rejected([seed]) {
    state.last_code = @core.ERR_INVALID_VALUE
    return diffusion_texture_result(state, state.last_code)
  }
  let fields : Array[Array[Float]] = []
  let widths : Array[Int32] = []
  let heights : Array[Int32] = []
  for id in texture_ids {
    match find_texture(state, id) {
      Some(texture) => {
        let field = texture_luminance_field(texture)
        if field.length() > MAX_DIFFUSION_VALUES {
          state.last_code = @core.ERR_INVALID_VALUE
          return diffusion_texture_result(state, state.last_code)
        }
        fields.push(field)
        widths.push(texture.width)
        heights.push(texture.height)
      }
      None => {
        state.last_code = @core.ERR_NOT_FOUND
        return diffusion_texture_result(state, state.last_code)
      }
    }
  }
  let mut total = 0.0F
  let mut initial_loss = 0.0F
  let mut best_loss = -1.0F
  let mut final_loss = 0.0F
  for epoch in 0..<epochs {
    let mut epoch_total = 0.0F
    for index in 0..<count {
      let step = diffusion_learn_state(
        state,
        fields[index],
        widths[index],
        heights[index],
        1,
        seed + epoch * count + index,
      )
      epoch_total += step.finalLoss
    }
    final_loss = epoch_total / Float::from_int(count)
    if epoch == 0 {
      initial_loss = final_loss
    }
    if best_loss < 0.0F || final_loss < best_loss {
      best_loss = final_loss
    }
    total += final_loss
  }
  state.last_code = 0
  DiffusionResult::{
    code: 0,
    loss: total / Float::from_int(epochs),
    initialLoss: initial_loss,
    bestLoss: best_loss,
    finalLoss: final_loss,
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn diffusion_denoise_state(
  state : EngineState,
  values : Array[Float],
  width : Int32,
  height : Int32,
  passes : Int32,
  strength : Float,
) -> DenoiseResult {
  if rejected([width, height, passes]) ||
    strength != strength ||
    !finite_field(values) {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_denoise(
      state.exports,
      values.length(),
      width,
      height,
      passes,
      fixed(strength),
    )
  }
  let output = memory_floats(state.memory, ML_OUTPUT_ADDRESS, values.length())
  let denoised : Array[Float] = []
  for index in 0..<values.length() {
    denoised.push(float_get(output, index))
  }
  DenoiseResult::{ code: state.last_code, values: js_array_from(denoised), }
}

///|
fn diffusion_evaluate_state(
  state : EngineState,
  values : Array[Float],
  reference : Array[Float],
) -> DiffusionEvaluation {
  if values.length() < 1 ||
    values.length() > MAX_DIFFUSION_VALUES ||
    values.length() != reference.length() ||
    !finite_field(values) ||
    !finite_field(reference) {
    state.last_code = @core.ERR_INVALID_VALUE
    DiffusionEvaluation::{ code: state.last_code, mse: 1.0F, }
  } else {
    write_float_field(state, values)
    write_reference_field(state, reference)
    state.last_code = 0
    DiffusionEvaluation::{
      code: 0,
      mse: wasm_diffusion_evaluate(state.exports, values.length()),
    }
  }
}

///|
fn stage_revision_state(state : EngineState) -> Unit {
  state.staged_labels = Some(clone_labels(state.labels))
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
  state.staged_host_meshes = None
  state.staged_host_textures = None
  state.staged_release = false
  state.staged_texture_specs = None
  state.staged_paint_specs = None
}

///|
fn rollback_revision_state(state : EngineState) -> Unit {
  state.staged_labels = None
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
      let observation = execute_command(
        state,
        material_command(
          id, metallic, roughness, emissive, pattern, pattern_scale, clearcoat, scatter,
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
          aperture, focus, auto_exposure,
        ),
      )
      sync_last_code(api, state)
      observation
    }),
  )
  register_mesh_build(api, state)
  register_texture_gen(api, state)
  register_paint(api, state)
  register_time(api, state)
  register_lamp(api, state)
  register_capacity(api, state)
  register_scatter(api, state)
  register_space_time(api, state)
  register_skin(api, state)
  register_authoring(api, state)
  register_observe(api, state)
  register_scene_batch(api, state)
  register_rsi(api, state)
  register_release(api, state)
  register_canonical(api, state)
  js_set(
    api,
    "uploadMesh",
    to_js(fn(vertices : JsValue, indices : JsValue) -> MeshUploadResult {
      let result = mesh_upload_state(state, vertices, indices)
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
#export_name("load_agent_field")
pub fn load_agent_field(url : String) -> JsPromise[JsObject] {
  load_agent_field_ffi(url, create_agent_field)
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
    to_js(fn() -> JsValue {
      let lint = fn() -> JsValue raise {
        let plan = render_plan(state)
        lint_scene(
          install_manifest(state),
          plan,
          plan_draws(state, plan),
          plan_culled(state, plan),
        )
      }
      js_result(Ok(lint()) catch { error => Err(error) })
    }),
  )
}
