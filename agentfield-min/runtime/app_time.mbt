///|
fn track_config(
  id : Int32,
  target : Int32,
  property : String,
  kind : String,
  mode : String,
) -> JsObject {
  let config = js_object_new()
  js_set(config, "id", to_js(id))
  js_set(config, "target", to_js(target))
  js_set(config, "property", to_js(property))
  js_set(config, "kind", to_js(kind))
  js_set(config, "mode", to_js(mode))
  config
}

///|
fn orbit_track(
  id : Int32,
  target : Int32,
  property : String,
  centre : Vec3F,
  radius_x : Float,
  radius_z : Float,
  period : Int32,
  yaw : Float,
  phase : Int32,
) -> JsObject {
  let config = track_config(id, target, property, "orbit", "loop")
  js_set(config, "length", to_js(period))
  js_set(config, "centre", to_js(vec3_array(centre)))
  js_set(config, "radii", to_js(js_array_from([radius_x, radius_z])))
  js_set(config, "period", to_js(period))
  js_set(config, "yaw", to_js(yaw))
  js_set(config, "phase", to_js(phase))
  config
}

///|
fn key_track(
  id : Int32,
  target : Int32,
  property : String,
  keys : Array[(Int32, Float, Float, Float)],
  mode : String,
  interp : String,
  length : Int32,
) -> JsObject {
  let config = track_config(id, target, property, "keys", mode)
  js_set(config, "interp", to_js(interp))
  js_set(config, "length", to_js(length))
  let entries : Array[JsArray] = []
  for key in keys {
    entries.push(js_array_from([Float::from_int(key.0), key.1, key.2, key.3]))
  }
  js_set(config, "keys", to_js(js_array_from(entries)))
  config
}

///|
fn spring_track(
  id : Int32,
  target : Int32,
  property : String,
  from : Vec3F,
  to : Vec3F,
  omega : Float,
  damping : Float,
  mode : String,
  length : Int32,
) -> JsObject {
  let config = track_config(id, target, property, "spring", mode)
  js_set(config, "length", to_js(length))
  js_set(config, "from", to_js(vec3_array(from)))
  js_set(config, "to", to_js(vec3_array(to)))
  js_set(config, "omega", to_js(omega))
  js_set(config, "damping", to_js(damping))
  config
}

///|
fn noise_track(
  id : Int32,
  target : Int32,
  property : String,
  base : Vec3F,
  amplitude : Vec3F,
  frequency : Float,
  octaves : Int32,
  seed : Int32,
  mode : String,
  length : Int32,
) -> JsObject {
  let config = track_config(id, target, property, "noise", mode)
  js_set(config, "length", to_js(length))
  js_set(config, "base", to_js(vec3_array(base)))
  js_set(config, "amplitude", to_js(vec3_array(amplitude)))
  js_set(config, "frequency", to_js(frequency))
  js_set(config, "octaves", to_js(octaves))
  js_set(config, "seed", to_js(seed))
  config
}

///|
fn lamp_config(target : Int32, color : Int32, intensity : Float) -> JsObject {
  let config = js_object_new()
  js_set(config, "target", to_js(target))
  js_set(config, "color", to_js(color))
  js_set(config, "intensity", to_js(intensity))
  config
}

///|
fn place_lamp(
  state : AppState,
  mesh : JsValue,
  position : Vec3F,
  size : Float,
  color : Int32,
  intensity : Float,
) -> Int32 {
  let config = js_object_new()
  js_set(config, "meshId", js_get(mesh, "id"))
  js_set(config, "position", to_js(vec3_array(position)))
  js_set(
    config,
    "scale",
    to_js(vec3_array(Vec3F::{ x: size, y: size, z: size, })),
  )
  js_set(config, "color", to_js(color))
  let spawned = call_engine(state, "spawnMesh", [to_js(config)])
  let id = js_int(spawned, "lastSpawned")
  engine_do(state, "material", [to_js(id), to_js(solid(0.4F, 2.0F, 0.0F))])
  engine_do(state, "lamp", [to_js(lamp_config(id, color, intensity))])
  id
}

///|
fn current_tick(state : AppState) -> Int32 {
  from_js(call_engine(state, "tick", []))
}

///|
fn stop_playback(state : AppState) -> Unit {
  if state.playing {
    state.playing = false
    dom_set_text(state.play_button, "播放")
    update_ui(state, call_engine(state, "observe", []))
  }
}

///|
fn render_tick(state : AppState, tick : Int32) -> JsValue {
  match state.surface {
    Some(surface) => surface_advance(state, surface, tick)
    None => ()
  }
  call_engine(state, "renderAt", [to_js(tick)])
}

///|
fn show_tick(state : AppState, tick : Int32) -> Unit {
  let plan = render_tick(state, tick)
  state.shown_tick = tick
  render_frame(state, plan)
  dom_set_text(state.tick_text, tick.to_string())
}

///|
fn playback_frame(state : AppState) -> Unit {
  if !state.playing {
    return
  }
  let rate = Float::from_int(from_js(call_engine(state, "tickRate", [])))
  let elapsed = performance_now() - state.play_started
  let offset = (elapsed / 1000.0F * rate).floor().to_int()
  let tick = state.play_from + offset % state.play_length
  if tick != state.shown_tick {
    show_tick(state, tick)
    quality_frame(state)
  }
  request_frame(fn() -> Unit { playback_frame(state) })
}

///|
fn start_playback(state : AppState) -> Unit {
  if state.playing {
    return
  }
  state.play_from = current_tick(state)
  state.play_started = performance_now()
  state.playing = true
  dom_set_text(state.play_button, "暂停")
  request_frame(fn() -> Unit { playback_frame(state) })
}

///|
fn toggle_playback(state : AppState) -> JsValue {
  if state.playing {
    stop_playback(state)
  } else {
    start_playback(state)
  }
  to_js(state.playing)
}

///|
fn seek(state : AppState, tick : Int32) -> JsValue {
  stop_playback(state)
  show_tick(state, tick)
  update_ui(state, call_engine(state, "observe", []))
  to_js(tick)
}

///|
fn render_page_still(state : AppState, config : JsValue) -> JsPromise[JsValue] {
  stop_playback(state)
  let settings = config_object(config)
  let samples = js_int_or(js_get(to_js(settings), "samples"), 16)
  let started = performance_now()
  let observation = call_engine(state, "still", [to_js(settings)])
  let failed = js_int(observation, "lastError") != 0
  let finished = call_renderer(state, "finish", [])
  js_promise_then(
    to_js(finished),
    fn(_ : JsValue) -> JsValue {
      // the clock only stops once the graphics work has been done
      let elapsed = (performance_now() - started).to_int()
      dom_set_text(
        state.still_text,
        if failed {
          "静帧被拒绝"
        } else {
          "静帧 \{samples} 样本 · \{elapsed} ms"
        },
      )
      observation
    },
    fn(error : JsValue) -> JsValue {
      js_throw(error)
      js_undefined()
    },
  )
}

///|
fn contact_sheet(state : AppState, count : Int32, step : Int32) -> JsValue {
  stop_playback(state)
  let cells = if count < 1 { 1 } else if count > 16 { 16 } else { count }
  let stride = if step < 1 { 1 } else { step }
  let start = current_tick(state)
  sheet_clear(state.sheet)
  let frames : Array[JsObject] = []
  let mut text = "\{cells} 帧  步长 \{stride} tick"
  for index in 0..<cells {
    let tick = start + index * stride
    let plan = render_tick(state, tick)
    render_frame(state, plan)
    sheet_show(state.sheet, canvas_data_url(state.canvas), "tick \{tick}")
    let frame = js_object_new()
    js_set(frame, "tick", to_js(tick))
    js_set(frame, "planHash", js_get(plan, "hashHex"))
    js_set(frame, "snapshotHash", js_get(plan, "snapshotHashHex"))
    frames.push(frame)
    text += "\ntick \{tick}  快照 \{js_string(plan, "snapshotHashHex")}  计划 \{js_string(plan, "hashHex")}"
  }
  show_tick(state, start)
  dom_set_text(state.time_text, text)
  to_js(js_array_from(frames))
}

///|
fn build_timeline_scene(state : AppState, report : JsObject) -> Unit {
  engine_do(state, "reset", [to_js(20)])
  let environment = js_object_new()
  js_set(environment, "skyStrength", to_js(0.5))
  js_set(environment, "shadowSoftness", to_js(0.6))
  engine_do(state, "environment", [to_js(environment)])
  let floor = mesh_config("plane")
  js_set(floor, "width", to_js(16.0F))
  js_set(floor, "depth", to_js(16.0F))
  ignore(
    place_part(
      state,
      model_mesh(state, "floor", floor, report),
      Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
      Vec3F::zero(),
      0x26344A,
      material_config(0.05F, 0.9F, 0.0F, @core.PATTERN_GRID, 1.0F),
    ),
  )
  let pillar = mesh_config("cylinder")
  js_set(pillar, "radiusBottom", to_js(0.25F))
  js_set(pillar, "radiusTop", to_js(0.25F))
  js_set(pillar, "height", to_js(1.2F))
  js_set(pillar, "segments", to_js(24))
  ignore(
    place_part(
      state,
      model_mesh(state, "pillar", pillar, report),
      Vec3F::{ x: 0.0F, y: 0.1F, z: 0.0F, },
      Vec3F::zero(),
      0xE3E9F0,
      material_config(
        0.1F,
        0.3F,
        0.0F,
        @core.PATTERN_SOLID,
        1.0F,
        clearcoat=0.4F,
      ),
    ),
  )
  let cube = mesh_config("box")
  js_set(cube, "width", to_js(0.6F))
  js_set(cube, "height", to_js(0.6F))
  js_set(cube, "depth", to_js(0.6F))
  let cube_id = place_part(
    state,
    model_mesh(state, "spinner", cube, report),
    Vec3F::{ x: 0.0F, y: 1.2F, z: 0.0F, },
    Vec3F::zero(),
    0xFFB86B,
    material_config(0.1F, 0.25F, 0.2F, @core.PATTERN_SOLID, 1.0F),
  )
  engine_do(state, "track", [
    to_js(
      key_track(
        1,
        cube_id,
        "rotation",
        [(0, 0.0F, 0.0F, 0.0F), (120, 0.0F, 6.283185F, 0.0F)],
        "loop",
        "linear",
        120,
      ),
    ),
  ])
  engine_do(state, "track", [
    to_js(
      key_track(
        2,
        cube_id,
        "emissive",
        [
          (0, 0.05F, 0.0F, 0.0F),
          (30, 1.0F, 0.0F, 0.0F),
          (60, 0.05F, 0.0F, 0.0F),
        ],
        "loop",
        "smooth",
        60,
      ),
    ),
  ])
  let orb = mesh_config("sphere")
  js_set(orb, "radius", to_js(0.34F))
  js_set(orb, "segments", to_js(24))
  js_set(orb, "rings", to_js(12))
  let orb_mesh = model_mesh(state, "orbiter", orb, report)
  let colours = [0x79D8FF, 0xFF7AA2, 0x9CF27D, 0xF4A261, 0xC9A7FF, 0xFFD166]
  for index in 0..<6 {
    let radius = 1.8F + Float::from_int(index) * 0.75F
    let period = 180 + index * 60
    let yaw = Float::from_int(index) * 0.7F
    let height = 0.6F + Float::from_int(index) * 0.18F
    let along = Float::from_double(@math.cos(yaw.to_double()))
    let across = Float::from_double(@math.sin(yaw.to_double()))
    let id = place_part(
      state,
      orb_mesh,
      Vec3F::{ x: radius * along, y: height, z: radius * across, },
      Vec3F::zero(),
      colours[index],
      material_config(
        0.15F,
        0.2F,
        0.06F,
        @core.PATTERN_SOLID,
        1.0F,
        clearcoat=0.6F,
      ),
    )
    engine_do(state, "track", [
      to_js(
        orbit_track(
          10 + index,
          id,
          "position",
          Vec3F::{ x: 0.0F, y: height, z: 0.0F, },
          radius,
          radius * 0.62F,
          period,
          yaw,
          index * 41,
        ),
      ),
    ])
  }
  let moon = place_part(
    state,
    orb_mesh,
    Vec3F::{ x: 2.6F, y: 0.6F, z: 0.0F, },
    Vec3F::zero(),
    0xFFFFFF,
    material_config(0.05F, 0.5F, 0.9F, @core.PATTERN_SOLID, 1.0F),
  )
  ignore(
    engine_do(state, "scale", [
      to_js(moon),
      to_js(vec3_array(Vec3F::{ x: 0.5F, y: 0.5F, z: 0.5F, })),
    ]),
  )
  engine_do(state, "track", [
    to_js(
      orbit_track(
        20,
        moon,
        "position",
        Vec3F::{ x: 0.0F, y: 0.78F, z: 0.0F, },
        2.6F,
        1.612F,
        60,
        0.0F,
        0,
      ),
    ),
  ])
  engine_do(state, "lamp", [to_js(lamp_config(moon, 0xCFE4FF, 1.5F))])
  ignore(
    place_lamp(
      state,
      orb_mesh,
      Vec3F::{ x: -2.3F, y: 0.16F, z: 1.5F, },
      0.16F,
      0xFFB070,
      0.8F,
    ),
  )
  engine_do(state, "track", [
    to_js(
      key_track(
        3,
        cube_id,
        "color",
        [
          (0, 1.0F, 0.72F, 0.42F),
          (60, 0.55F, 0.8F, 1.0F),
          (120, 1.0F, 0.72F, 0.42F),
        ],
        "loop",
        "smooth",
        120,
      ),
    ),
  ])
  engine_do(state, "track", [
    to_js(
      spring_track(
        4,
        cube_id,
        "scale",
        Vec3F::{ x: 1.35F, y: 1.35F, z: 1.35F, },
        Vec3F::{ x: 1.0F, y: 1.0F, z: 1.0F, },
        20.0F,
        0.3F,
        "loop",
        120,
      ),
    ),
  ])
  engine_do(state, "camera", [
    to_js(vec3_array(Vec3F::{ x: 6.0F, y: 4.0F, z: 8.0F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.5F, z: 0.0F, })),
  ])
  engine_do(state, "track", [
    to_js(
      orbit_track(
        30,
        0,
        "cameraPosition",
        Vec3F::{ x: 0.0F, y: 3.6F, z: 0.0F, },
        6.8F,
        6.8F,
        480,
        0.6F,
        0,
      ),
    ),
  ])
  engine_do(state, "track", [
    to_js(
      orbit_track(
        31,
        0,
        "lightPosition",
        Vec3F::{ x: 0.0F, y: 7.0F, z: 0.0F, },
        5.0F,
        5.0F,
        360,
        0.3F,
        0,
      ),
    ),
  ])
}

///|
fn run_timeline_demo(state : AppState) -> JsValue {
  stop_playback(state)
  let report = js_object_new()
  ignore(transact(state, fn() -> Unit { build_timeline_scene(state, report) }))
  state.play_length = 480
  let frames = contact_sheet(state, 6, 80)
  ignore(seek(state, 0))
  start_playback(state)
  let summary = js_object_new()
  js_set(summary, "playing", to_js(state.playing))
  js_set(summary, "frames", frames)
  js_set(
    summary,
    "entities",
    js_get(call_engine(state, "observe", []), "entityCount"),
  )
  js_set(
    summary,
    "tracks",
    js_get(call_engine(state, "observe", []), "trackCount"),
  )
  js_set(
    summary,
    "lamps",
    js_get(call_engine(state, "observe", []), "lampCount"),
  )
  to_js(summary)
}

///|
const SPLASH_PERIOD : Int32 = 300

///|
fn emitter_config(
  count : Int32,
  speed : Float,
  spread : Float,
  tilt : Float,
  gravity : Float,
  life : Int32,
  period : Int32,
  seed : Int32,
  floor : Float,
  trail : Int32,
  burst : Int32,
  stretch : Float,
  phase : Int32,
) -> JsObject {
  let config = js_object_new()
  js_set(config, "phase", to_js(phase))
  js_set(config, "floor", to_js(floor))
  js_set(config, "trail", to_js(trail))
  js_set(config, "count", to_js(count))
  js_set(config, "speed", to_js(speed))
  js_set(config, "spread", to_js(spread))
  js_set(config, "tilt", to_js(tilt))
  js_set(config, "gravity", to_js(gravity))
  js_set(config, "life", to_js(life))
  js_set(config, "period", to_js(period))
  js_set(config, "seed", to_js(seed))
  js_set(config, "burst", to_js(burst))
  js_set(config, "stretch", to_js(stretch))
  config
}

///|
fn spray_source(
  state : AppState,
  mesh : JsValue,
  position : Vec3F,
  yaw : Float,
  size : Float,
  config : JsObject,
) -> Int32 {
  let config_object = config
  let spawned = call_engine(state, "spawnMesh", [
    to_js(
      {
        let object = js_object_new()
        js_set(object, "meshId", js_get(mesh, "id"))
        js_set(object, "position", to_js(vec3_array(position)))
        js_set(
          object,
          "rotation",
          to_js(vec3_array(Vec3F::{ x: 0.0F, y: yaw, z: 0.0F, })),
        )
        js_set(
          object,
          "scale",
          to_js(vec3_array(Vec3F::{ x: size, y: size, z: size, })),
        )
        js_set(object, "color", to_js(0xE8F2F5))
        object
      },
    ),
  ])
  let id = js_int(spawned, "lastSpawned")
  engine_do(state, "material", [
    to_js(id),
    to_js(
      material_config(
        0.0F,
        0.1F,
        0.04F,
        @core.PATTERN_SOLID,
        1.0F,
        clearcoat=0.5F,
      ),
    ),
  ])
  engine_do(state, "opacity", [to_js(id), to_js(0.9)])
  js_set(config_object, "target", to_js(id))
  engine_do(state, "emitter", [to_js(config_object)])
  id
}

///|
fn animate_splash(state : AppState, report : JsObject) -> Unit {
  let centre = splash_centre()
  engine_do(state, "track", [
    to_js(
      orbit_track(
        40,
        0,
        "cameraPosition",
        Vec3F::{ x: 0.0F, y: 1.3695F, z: 0.0F, },
        2.1805F,
        2.1805F,
        720,
        1.5707963F,
        0,
      ),
    ),
  ])
  engine_do(state, "delete", [js_get(to_js(report), "waterId")])
  let extent = 2.0F * (BASIN_RADIUS - BASIN_WALL + 0.006)
  let pond = surface_create(
    state,
    extent,
    true,
    0.5,
    0.4,
    0.7,
    SPLASH_PERIOD,
    0.3,
    0,
    true,
    WATER_LEVEL,
    7,
  )
  let surface = surface_attach(state, pond, 0x7AA2C2)
  state.surface = Some(pond)
  js_set(report, "surfaceId", to_js(surface))
  engine_do(state, "material", [
    to_js(surface),
    to_js(
      material_config(
        0.0F,
        0.08F,
        0.0F,
        @core.PATTERN_SLOPE,
        1.0F,
        clearcoat=0.35F,
      ),
    ),
  ])
  uv_scale(state, surface, 2.0)
  engine_do(state, "normalTexture", [
    to_js(surface),
    to_js(
      js_int(js_get(js_get(to_js(report), "textures"), "water normal"), "id"),
    ),
  ])
  engine_do(state, "transmission", [to_js(surface), to_js(0.9)])
  engine_do(state, "absorption", [to_js(surface), to_js(0.6)])
  // the crown erupts with the sprays: one burst per period, then the field is gone until the next
  let crown_burst = emitter_config(
    CROWN_PARTICLES,
    1.3,
    0.5,
    0.0,
    2.2,
    50,
    SPLASH_PERIOD,
    5,
    WATER_LEVEL - 0.06,
    0,
    60,
    0.0,
    6,
  )
  js_set(crown_burst, "target", js_get(to_js(report), "crownId"))
  engine_do(state, "emitter", [to_js(crown_burst)])
  engine_do(state, "track", [
    to_js(
      key_track(
        60,
        surface,
        "uvOffset",
        [(0, 0.0F, 0.0F, 0.0F), (300, 0.2F, 0.1F, 0.0F)],
        "loop",
        "linear",
        300,
      ),
    ),
  ])
  let droplet = mesh_config("sphere")
  js_set(droplet, "radius", to_js(1.0F))
  js_set(droplet, "segments", to_js(8))
  js_set(droplet, "rings", to_js(4))
  let mist = model_mesh(state, "droplet", droplet, report)
  let rim_rest = Vec3F::{
    x: centre.x - 0.5,
    y: centre.y + 0.42,
    z: centre.z - 0.38,
  }
  let rim = place_lamp(state, mist, rim_rest, 0.016F, 0xA9CCFF, 0.7F)
  engine_do(state, "track", [
    to_js(
      spring_track(
        42,
        rim,
        "position",
        Vec3F::{
          x: rim_rest.x + 0.2,
          y: rim_rest.y - 0.14,
          z: rim_rest.z + 0.06,
        },
        rim_rest,
        14.0F,
        0.22F,
        "loop",
        SPLASH_PERIOD,
      ),
    ),
  ])
  ignore(
    place_lamp(
      state,
      mist,
      Vec3F::{ x: centre.x + 0.62, y: centre.y + 0.05, z: centre.z + 0.3, },
      0.012F,
      0xFFC9A0,
      0.45F,
    ),
  )
  let landing = WATER_LEVEL - 0.06
  ignore(
    spray_source(
      state,
      mist,
      Vec3F::{ x: centre.x, y: centre.y + 0.36, z: centre.z, },
      0.0F,
      0.012F,
      emitter_config(
        64,
        0.5,
        0.4,
        0.15,
        1.5,
        54,
        SPLASH_PERIOD,
        11,
        landing,
        2,
        40,
        0.7,
        8,
      ),
    ),
  )
  let east = spray_source(
    state,
    mist,
    Vec3F::{ x: centre.x + 0.22, y: centre.y + 0.25, z: centre.z, },
    0.0F,
    0.011F,
    emitter_config(
      48,
      0.5,
      0.3,
      1.15,
      1.5,
      48,
      SPLASH_PERIOD,
      23,
      landing,
      2,
      40,
      0.7,
      8,
    ),
  )
  let west = spray_source(
    state,
    mist,
    Vec3F::{ x: centre.x - 0.22, y: centre.y + 0.21, z: centre.z, },
    3.1415927F,
    0.011F,
    emitter_config(
      48,
      0.5,
      0.3,
      1.15,
      1.5,
      48,
      SPLASH_PERIOD,
      37,
      landing,
      2,
      40,
      0.7,
      8,
    ),
  )
  engine_do(state, "track", [
    to_js(
      noise_track(
        48,
        east,
        "rotation",
        Vec3F::zero(),
        Vec3F::{ x: 0.0F, y: 0.09F, z: 0.0F, },
        0.9F,
        2,
        3,
        "loop",
        SPLASH_PERIOD,
      ),
    ),
  ])
  engine_do(state, "track", [
    to_js(
      noise_track(
        49,
        west,
        "rotation",
        Vec3F::{ x: 0.0F, y: 3.1415927F, z: 0.0F, },
        Vec3F::{ x: 0.0F, y: 0.09F, z: 0.0F, },
        0.9F,
        2,
        9,
        "loop",
        SPLASH_PERIOD,
      ),
    ),
  ])
  for index in 0..<4 {
    let yaw = Float::from_int(index) * 1.5707963F
    ignore(
      spray_source(
        state,
        mist,
        Vec3F::{ x: centre.x, y: centre.y + 0.03, z: centre.z, },
        yaw,
        0.01F,
        emitter_config(
          40,
          0.42,
          0.35,
          1.35,
          1.5,
          40,
          SPLASH_PERIOD,
          50 + index,
          landing,
          2,
          36,
          0.7,
          8,
        ),
      ),
    )
  }
  for index in 0..<6 {
    let angle = Float::from_int(index) * 1.0471976F
    let along = Float::from_double(@math.cos(angle.to_double()))
    let across = Float::from_double(@math.sin(angle.to_double()))
    ignore(
      spray_source(
        state,
        mist,
        Vec3F::{ x: 0.47 * along, y: BASIN_HEIGHT + 0.012, z: 0.47 * across, },
        -angle,
        0.009F,
        emitter_config(
          24,
          0.55,
          0.25,
          1.75,
          5.0,
          70,
          SPLASH_PERIOD,
          90 + index,
          0.0,
          1,
          46,
          0.6,
          8,
        ),
      ),
    )
  }
}

///|
fn run_spray_demo(state : AppState) -> JsValue {
  stop_playback(state)
  let report = js_object_new()
  ignore(
    transact(state, fn() -> Unit {
      build_splash_scene(state, report)
      animate_splash(state, report)
    }),
  )
  state.play_length = 720
  let frames = contact_sheet(state, 6, 120)
  ignore(seek(state, 0))
  start_playback(state)
  let observation = call_engine(state, "observe", [])
  let summary = js_object_new()
  js_set(summary, "playing", to_js(state.playing))
  js_set(summary, "frames", frames)
  js_set(summary, "entities", js_get(observation, "entityCount"))
  js_set(summary, "tracks", js_get(observation, "trackCount"))
  js_set(summary, "lamps", js_get(observation, "lampCount"))
  js_set(summary, "lastError", js_get(observation, "lastError"))
  to_js(summary)
}
