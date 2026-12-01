///|
const POND_RADIUS : Float = 1.4

///|
fn build_rain_scene(state : AppState, report : JsObject) -> Unit {
  engine_do(state, "reset", [to_js(31)])
  let environment = js_object_new()
  js_set(environment, "skyStrength", to_js(0.8))
  js_set(environment, "shadowSoftness", to_js(0.6))
  js_set(environment, "exposure", to_js(0.85))
  js_set(environment, "ssrStrength", to_js(0.7))
  engine_do(state, "environment", [to_js(environment)])
  let columns = 45
  let terrain = mesh_config("grid")
  js_set(terrain, "columns", to_js(columns))
  js_set(terrain, "rows", to_js(columns))
  js_set(terrain, "width", to_js(12.0F))
  js_set(terrain, "depth", to_js(12.0F))
  js_set(terrain, "heightScale", to_js(0.5))
  let heights : Array[Float] = []
  for row in 0..<columns {
    for column in 0..<columns {
      let x = (Float::from_int(column) - 22.0F) *
        12.0F /
        Float::from_int(columns - 1)
      let z = (Float::from_int(row) - 22.0F) *
        12.0F /
        Float::from_int(columns - 1)
      let distance = (x * x + z * z).sqrt()
      let rise = distance - 2.1
      let ripple = @math.sin(column.to_double() * 0.9) *
        @math.cos(row.to_double() * 0.7)
      heights.push(
        (if rise > 0.0F { rise } else { 0.0F }) * 0.22F +
        Float::from_double(ripple) * 0.012F,
      )
    }
  }
  js_set(terrain, "heights", to_js(js_array_from(heights)))
  place_mesh(
    state,
    model_mesh(state, "ground", terrain, report),
    Vec3F::zero(),
    Vec3F::zero(),
    0x3B4A3E,
    0.0F,
    0.9F,
    0.0F,
  )
  let rim = call_engine(state, "spawn", [
    to_js(
      spawn_config(
        "torus",
        Vec3F::{ x: 0.0F, y: 0.005F, z: 0.0F, },
        Vec3F::{ x: 1.45F, y: 0.17F, z: 1.45F, },
        Vec3F::zero(),
        0x5E625C,
      ),
    ),
  ])
  ignore(
    engine_do(state, "material", [
      js_get(rim, "lastSpawned"),
      to_js(material_config(0.0F, 0.55F, 0.0F, @core.PATTERN_SOLID, 1.0F)),
    ]),
  )
  let extent = 2.0F * (POND_RADIUS + 0.04)
  let pond = surface_create(
    state, extent, true, 0.5, 0.5, 0.0, 0, 0.1, 16, false, 0.065, 21,
  )
  let surface = surface_attach(state, pond, 0x6F9BB5)
  state.surface = Some(pond)
  ignore(
    engine_do(state, "material", [
      to_js(surface),
      to_js(
        material_config(
          0.0F,
          0.05F,
          0.0F,
          @core.PATTERN_SLOPE,
          1.0F,
          clearcoat=0.3F,
        ),
      ),
    ]),
  )
  let textures = js_object_new()
  js_set(report, "textures", to_js(textures))
  let wave_config = texture_config("waterNormal", 256, 29)
  js_set(wave_config, "tileUnits", to_js(0.9))
  js_set(wave_config, "strength", to_js(0.008))
  let waves = model_texture(
    state, textures, report, "water normal", wave_config,
  )
  ignore(waves)
  uv_scale(state, surface, 3.0)
  ignore(
    engine_do(state, "normalTexture", [
      to_js(surface),
      js_get(js_get(to_js(textures), "water normal"), "id"),
    ]),
  )
  ignore(engine_do(state, "transmission", [to_js(surface), to_js(0.7)]))
  ignore(engine_do(state, "absorption", [to_js(surface), to_js(0.8)]))
  let colours = [0x9A9C96, 0x7E837C, 0xB1B0A6, 0x6E746C, 0xA5A89E]
  for index in 0..<5 {
    let angle = Float::from_int(index) * 1.2566371F + 0.4
    let distance = 1.95F + Float::from_int(index % 3) * 0.22
    let size = 0.16F + Float::from_int(index % 3) * 0.06
    let pebble = call_engine(state, "spawn", [
      to_js(
        spawn_config(
          "orb",
          Vec3F::{
            x: distance * Float::from_double(@math.cos(angle.to_double())),
            y: size * 0.55F,
            z: distance * Float::from_double(@math.sin(angle.to_double())),
          },
          Vec3F::{ x: size, y: size * 0.7F, z: size * 1.2F, },
          Vec3F::{ x: 0.0F, y: angle, z: 0.0F, },
          colours[index],
        ),
      ),
    ])
    ignore(
      engine_do(state, "material", [
        js_get(pebble, "lastSpawned"),
        to_js(material_config(0.0F, 0.45F, 0.0F, @core.PATTERN_SOLID, 1.0F)),
      ]),
    )
  }
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -4.4F, y: 3.6F, z: -4.4F, })),
    to_js(0xFFF2DC),
  ])
  let lantern = call_engine(state, "spawn", [
    to_js(
      spawn_config(
        "orb",
        Vec3F::{ x: -1.3F, y: 0.085F, z: 1.25F, },
        Vec3F::{ x: 0.07F, y: 0.07F, z: 0.07F, },
        Vec3F::zero(),
        0xFFB36B,
      ),
    ),
  ])
  let lantern_id = js_int(lantern, "lastSpawned")
  engine_do(state, "material", [
    to_js(lantern_id),
    to_js(material_config(0.0F, 0.4F, 1.6F, @core.PATTERN_SOLID, 1.0F)),
  ])
  engine_do(state, "lamp", [to_js(lamp_config(lantern_id, 0xFFB36B, 1.1F))])
  engine_do(state, "track", [
    to_js(
      noise_track(
        31,
        lantern_id,
        "emissive",
        Vec3F::{ x: 1.6F, y: 0.0F, z: 0.0F, },
        Vec3F::{ x: 0.45F, y: 0.0F, z: 0.0F, },
        3.0F,
        2,
        4,
        "loop",
        600,
      ),
    ),
  ])
  engine_do(state, "track", [
    to_js(
      noise_track(
        32,
        lantern_id,
        "lampIntensity",
        Vec3F::{ x: 1.1F, y: 0.0F, z: 0.0F, },
        Vec3F::{ x: 0.3F, y: 0.0F, z: 0.0F, },
        3.0F,
        2,
        4,
        "loop",
        600,
      ),
    ),
  ])
  engine_do(state, "camera", [
    to_js(vec3_array(Vec3F::{ x: 2.9F, y: 2.3F, z: 2.9F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.1F, z: 0.0F, })),
  ])
  engine_do(state, "track", [
    to_js(
      orbit_track(
        30,
        0,
        "cameraPosition",
        Vec3F::{ x: 0.0F, y: 2.3F, z: 0.0F, },
        3.3F,
        3.3F,
        1500,
        0.7853982F,
        0,
      ),
    ),
  ])
}

///|
fn run_rain_demo(state : AppState) -> JsValue {
  stop_playback(state)
  let report = js_object_new()
  ignore(transact(state, fn() -> Unit { build_rain_scene(state, report) }))
  state.play_length = 600
  let frames = contact_sheet(state, 6, 100)
  ignore(seek(state, 0))
  start_playback(state)
  let observation = call_engine(state, "observe", [])
  let summary = js_object_new()
  js_set(summary, "playing", to_js(state.playing))
  js_set(summary, "frames", frames)
  js_set(summary, "entities", js_get(observation, "entityCount"))
  match state.surface {
    Some(pond) => js_set(summary, "surface", to_js(surface_sample(pond)))
    None => ()
  }
  js_set(summary, "lamps", js_get(observation, "lampCount"))
  js_set(summary, "tracks", js_get(observation, "trackCount"))
  js_set(summary, "lastError", js_get(observation, "lastError"))
  to_js(summary)
}
