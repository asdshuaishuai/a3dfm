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
      colourSpace: colour_space_name(metrics[@core.METRIC_COLOUR_SPACE]),
      brdfModel: brdf_model_name(metrics[@core.METRIC_BRDF_MODEL]),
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
      colourSpace: colour_space_name(wasm_colour_space(state.exports)),
      brdfModel: brdf_model_name(wasm_brdf_model(state.exports)),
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
      "AF301: the frame's skinned draws need more palette slots than a frame holds (\{@core.MAX_PALETTES} draws of at most \{@core.budget_skin_bones(wasm_asset_budget(state.exports))} bones)",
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
  let clusters = plan_clusters(
    state,
    count,
    hash_u64(word(view, 22), word(view, 23)),
  )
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
      colourSpace: colour_space_name(word(view, @core.REQUEST_COLOUR_SPACE)),
      brdfModel: brdf_model_name(word(view, @core.REQUEST_BRDF_MODEL)),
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
    clusters,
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
// the blocks of the frame's draws (`emit_clusters` in the wasm host): the
// region's words as a copy of the plan's own, and only when they are this
// plan's — the header names the plan's hash and its record count, and a region
// another plan left is read as none (every draw whole)
fn plan_clusters(
  state : EngineState,
  count : Int32,
  plan_hash : UInt64,
) -> JsValue {
  let length = wasm_cluster_length(state.exports)
  if length < @core.CLUSTER_HEADER_WORDS + count * @core.CLUSTER_WORDS {
    return js_null()
  }
  let address = wasm_cluster_address(state.exports)
  let view = memory_data_view(state.memory, address, length * 4)
  if word(view, 0) != @core.CLUSTER_MAGIC ||
    word(view, 1) != 1 ||
    word(view, 2) != @core.CLUSTER_INDICES ||
    word(view, 3) != count ||
    hash_u64(word(view, 5), word(view, 6)) != plan_hash {
    return js_null()
  }
  to_js(i32_array_copy(memory_ints(state.memory, address, length)))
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
    ior: 1.5F,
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
    shading: 0,
    toonSoftness: 0.0F,
    outlineWidth: 0.0F,
    outlineColor: "#000000",
    anisotropy: 0.0F,
    anisotropyRotation: 0.0F,
    lightRampTextureId: 0,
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
  js_define_hidden(object, "clusters", plan.clusters)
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
  } else if code == 2 {
    "constant"
  } else {
    "hemisphere"
  }
}

///|
pub fn colour_space_name(code : Int32) -> String {
  if code == 1 {
    "srgb"
  } else {
    "gamma22"
  }
}

///|
pub fn brdf_model_name(code : Int32) -> String {
  if code == 1 {
    "energy"
  } else {
    "legacy"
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
