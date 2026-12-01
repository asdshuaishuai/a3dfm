///|
const BASIN_RADIUS : Float = 0.5

///|
const BASIN_HEIGHT : Float = 0.385

///|
const BASIN_WALL : Float = 0.065

///|
const BASIN_FLOOR : Float = 0.04

///|
const WATER_LEVEL : Float = 0.372

///|
const CROWN_PARTICLES : Int32 = 200

///|
const CROWN_EXTINCTION : Float = 4.0

///|
fn splash_centre() -> Vec3F {
  Vec3F::{ x: -0.08, y: WATER_LEVEL - 0.004, z: -0.06, }
}

///|
fn splash_light() -> Vec3F {
  Vec3F::{ x: -4.21, y: 11.79, z: 3.68, }
}

///|
fn water_field() -> Array[Float] {
  [0.045, 0.06, 0.12, 0.03, 0.02, 0.012, 150.0, 0.55, 0.005, 55.0, 5.0]
}

///|
fn planar_object(x : Float, y : Float) -> JsObject {
  let object = js_object_new()
  js_set(object, "x", to_js(x))
  js_set(object, "y", to_js(y))
  object
}

///|
fn vec3_object(value : Vec3F) -> JsObject {
  let object = planar_object(value.x, value.y)
  js_set(object, "z", to_js(value.z))
  object
}

///|
fn place_part(
  state : AppState,
  mesh : JsValue,
  position : Vec3F,
  rotation : Vec3F,
  color : Int32,
  material : JsObject,
) -> Int32 {
  let config = js_object_new()
  js_set(config, "meshId", js_get(mesh, "id"))
  js_set(config, "position", to_js(vec3_array(position)))
  js_set(config, "rotation", to_js(vec3_array(rotation)))
  js_set(config, "color", to_js(color))
  let spawned = call_engine(state, "spawnMesh", [to_js(config)])
  let id = js_int(spawned, "lastSpawned")
  engine_do(state, "material", [to_js(id), to_js(material)])
  id
}

///|
fn model_texture(
  state : AppState,
  textures : JsObject,
  report : JsObject,
  label : String,
  config : JsObject,
) -> Int32 {
  let result = call_engine(state, "uploadProceduralTexture", [to_js(config)])
  let id = js_int(result, "id")
  let summary = js_object_new()
  js_set(summary, "id", to_js(id))
  js_set(summary, "code", js_get(result, "code"))
  if id > 0 {
    js_set(summary, "hash", call_engine(state, "textureHash", [to_js(id)]))
  }
  js_set(textures, label, to_js(summary))
  if id <= 0 {
    js_set(report, "error", js_get(result, "code"))
  }
  id
}

///|
fn texture_config(kind : String, size : Int32, seed : Int32) -> JsObject {
  let config = js_object_new()
  js_set(config, "kind", to_js(kind))
  js_set(config, "width", to_js(size))
  js_set(config, "height", to_js(size))
  js_set(config, "seed", to_js(seed))
  config
}

///|
fn ripple_config(
  radius : Float,
  segments : Int32,
  rings : Int32,
  power : Float,
) -> JsObject {
  let config = mesh_config("ripple")
  js_set(config, "radius", to_js(radius))
  js_set(config, "segments", to_js(segments))
  js_set(config, "rings", to_js(rings))
  js_set(config, "ringPower", to_js(power))
  config
}

///|
fn uv_scale(state : AppState, id : Int32, scale : Float) -> Unit {
  let transform = js_object_new()
  js_set(transform, "scale", to_js(planar_object(scale, scale)))
  js_set(transform, "offset", to_js(planar_object(0.0F, 0.0F)))
  engine_do(state, "uvTransform", [to_js(id), to_js(transform)])
}

///|
fn solid(roughness : Float, emissive : Float, clearcoat : Float) -> JsObject {
  material_config(
    0.0F,
    roughness,
    emissive,
    @core.PATTERN_SOLID,
    1.0F,
    clearcoat~,
  )
}

///|
fn build_splash_scene(state : AppState, report : JsObject) -> Unit {
  engine_do(state, "reset", [to_js(12)])
  let textures = js_object_new()
  js_set(report, "textures", to_js(textures))
  let plank_config = texture_config("wood", 512, 17)
  js_set(plank_config, "height", to_js(1024))
  let wood = model_texture(state, textures, report, "wood", plank_config)
  let wood_config = texture_config("woodNormal", 256, 17)
  js_set(wood_config, "height", to_js(512))
  let grain = model_texture(state, textures, report, "wood normal", wood_config)
  let wave_config = texture_config("waterNormal", 256, 29)
  js_set(wave_config, "tileUnits", to_js(0.432))
  js_set(wave_config, "strength", to_js(0.012))
  let waves = model_texture(
    state, textures, report, "water normal", wave_config,
  )
  let inner = BASIN_RADIUS - BASIN_WALL
  let floor_radius = inner - 0.004
  let caustic_config = texture_config("caustics", 512, 5)
  js_set(caustic_config, "radius", to_js(floor_radius))
  js_set(caustic_config, "depth", to_js(WATER_LEVEL - BASIN_FLOOR - 0.0015))
  js_set(caustic_config, "field", to_js(js_array_from(water_field())))
  js_set(caustic_config, "light", to_js(vec3_object(splash_light())))
  js_set(caustic_config, "gain", to_js(1.8))
  js_set(caustic_config, "clamp", to_js(1))
  let caustics = model_texture(
    state, textures, report, "caustics", caustic_config,
  )

  let deck = mesh_config("plane")
  js_set(deck, "width", to_js(26.0))
  js_set(deck, "depth", to_js(26.0))
  let deck_id = place_part(
    state,
    model_mesh(state, "deck", deck, report),
    Vec3F::{ x: 0.0, y: 0.0, z: -1.0, },
    Vec3F::{ x: 0.0, y: -0.6021, z: 0.0, },
    0xFFFFFF,
    solid(0.62, 0.0, 0.0),
  )
  uv_scale(state, deck_id, 26.0 / WOOD_TILE_UNITS)
  engine_do(state, "texture", [to_js(deck_id), to_js(wood)])
  engine_do(state, "normalTexture", [to_js(deck_id), to_js(grain)])

  let basin = mesh_config("lathe")
  js_set(basin, "segments", to_js(96))
  js_set(
    basin,
    "profile",
    to_js(
      js_array_from([
        point2(0.0, 0.0),
        point2(BASIN_RADIUS, 0.0),
        point2(BASIN_RADIUS, BASIN_HEIGHT),
        point2(inner, BASIN_HEIGHT),
        point2(inner, BASIN_FLOOR),
        point2(0.0, BASIN_FLOOR),
      ]),
    ),
  )
  ignore(
    place_part(
      state,
      model_mesh(state, "basin", basin, report),
      Vec3F::zero(),
      Vec3F::zero(),
      0xECEFF0,
      solid(0.42, 0.1, 0.25),
    ),
  )

  let floor = ripple_config(floor_radius, 72, 12, 1.0)
  for
    (key, value) in [
      ("moundHeight", 0.0),
      ("moundRadius", 0.1),
      ("ringRadius", 0.2),
      ("ringWidth", 0.05),
      ("ringDepth", 0.0),
      ("waveAmplitude", 0.0),
      ("waveFrequency", 100.0),
      ("waveDecay", 0.5),
      ("noiseAmplitude", 0.0),
      ("noiseScale", 20.0),
    ] {
    js_set(floor, key, to_js(value))
  }
  let floor_id = place_part(
    state,
    model_mesh(state, "floor", floor, report),
    Vec3F::{ x: 0.0, y: BASIN_FLOOR + 0.0015, z: 0.0, },
    Vec3F::zero(),
    0x5F7E97,
    solid(0.5, 0.9, 0.0),
  )
  engine_do(state, "emissiveTexture", [to_js(floor_id), to_js(caustics)])

  let water = ripple_config(inner - 0.003, 80, 25, 1.7)
  js_set(water, "field", to_js(js_array_from(water_field())))
  js_set(water, "seed", to_js(5))
  js_set(report, "floorId", to_js(floor_id))
  let water_id = place_part(
    state,
    model_mesh(state, "water", water, report),
    Vec3F::{ x: 0.0, y: WATER_LEVEL, z: 0.0, },
    Vec3F::zero(),
    0x7AA2C2,
    solid(0.08, 0.0, 0.35),
  )
  js_set(report, "waterId", to_js(water_id))
  uv_scale(state, water_id, 2.0)
  engine_do(state, "normalTexture", [to_js(water_id), to_js(waves)])
  engine_do(state, "transmission", [to_js(water_id), to_js(0.9)])
  engine_do(state, "absorption", [to_js(water_id), to_js(0.6)])

  // the crown is a field, not a sheet: a steady jet of particles over the basin centre, splatted
  // into a box and kept sharp by edge-preserving diffusion, so the volume has a surface; the
  // emitter's own droplets are hidden and the sprays around it stay droplets
  let droplet = mesh_config("sphere")
  js_set(droplet, "radius", to_js(1.0F))
  js_set(droplet, "segments", to_js(8))
  js_set(droplet, "rings", to_js(4))
  let mist = model_mesh(state, "droplet", droplet, report)
  let crown = spray_source(
    state,
    mist,
    Vec3F::{ x: 0.0F, y: WATER_LEVEL - 0.012, z: 0.0F, },
    0.0F,
    0.012F,
    emitter_config(
      CROWN_PARTICLES,
      1.3,
      0.5,
      0.0,
      2.2,
      50,
      60,
      5,
      WATER_LEVEL - 0.06,
      0,
      0,
      0.0,
      0,
    ),
  )
  engine_do(state, "opacity", [to_js(crown), to_js(0.0F)])
  let field = js_object_new()
  js_set(field, "target", to_js(crown))
  js_set(field, "resolution", to_js(16))
  js_set(field, "iterations", to_js(8))
  js_set(field, "diffusivity", to_js(0.6))
  js_set(
    field,
    "centre",
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.95, z: 0.0F, })),
  )
  js_set(
    field,
    "halfExtent",
    to_js(vec3_array(Vec3F::{ x: 0.42, y: 0.62, z: 0.42, })),
  )
  js_set(field, "extinction", to_js(CROWN_EXTINCTION))
  js_set(field, "emission", to_js(1.6))
  js_set(field, "operator", to_js("anisotropic"))
  engine_do(state, "scatter", [to_js(field)])
  js_set(report, "crownId", to_js(crown))

  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.0, y: 1.3695, z: 2.1805, })),
    to_js(vec3_array(Vec3F::{ x: 0.0, y: 0.3965, z: 0.0, })),
    to_js(3.361),
  ])
  engine_do(state, "light", [to_js(vec3_array(splash_light())), to_js(0xFFFBF2)])
  let environment = js_object_new()
  js_set(environment, "exposure", to_js(0.7))
  js_set(environment, "ambientColor", to_js(0xF4F7FF))
  js_set(environment, "ambientIntensity", to_js(2.0))
  js_set(environment, "skyStrength", to_js(0.6))
  js_set(environment, "shadowSoftness", to_js(0.6))
  js_set(environment, "aoStrength", to_js(0.3))
  js_set(environment, "ssrStrength", to_js(0.7))
  engine_do(state, "environment", [to_js(environment)])
}

///|
fn run_splash_demo(state : AppState) -> JsValue {
  let report = js_object_new()
  ignore(transact(state, fn() -> Unit { build_splash_scene(state, report) }))
  ignore(draw_state(state, false))
  let observation = call_engine(state, "observe", [])
  let lines : Array[String] = []
  let mut vertices = 0
  let mut triangles = 0
  for
    label in [
      "deck", "basin", "floor", "water", "spire", "right wing", "right wing back",
      "left wing", "left wing back", "foam front", "foam side",
    ] {
    let entry = js_get(to_js(report), label)
    if js_is_undefined(entry) {
      continue
    }
    vertices += js_int(entry, "vertices")
    triangles += js_int(entry, "triangles")
    lines.push(
      "\{label}  #\{js_int(entry, "id")}  \{js_int(entry, "vertices")} 顶点  \{js_int(entry, "triangles")} 三角形  \{js_string(entry, "hash")}",
    )
  }
  let textures = js_get(to_js(report), "textures")
  for label in ["wood", "wood normal", "water normal", "caustics"] {
    let entry = js_get(textures, label)
    if js_is_undefined(entry) {
      continue
    }
    lines.push("\{label}  #\{js_int(entry, "id")}  \{js_string(entry, "hash")}")
  }
  let totals = js_object_new()
  js_set(totals, "entities", js_get(observation, "entityCount"))
  js_set(totals, "vertices", to_js(vertices))
  js_set(totals, "triangles", to_js(triangles))
  js_set(totals, "stateHash", js_get(observation, "stateHashHex"))
  js_set(totals, "planHash", js_get(observation, "planHashHex"))
  js_set(totals, "error", js_get(to_js(report), "error"))
  let mut text = "\{js_int(observation, "entityCount")} 个实体  \{vertices} 顶点  \{triangles} 三角形"
  for line in lines {
    text += "\n\{line}"
  }
  text += "\n状态哈希 \{js_string(observation, "stateHashHex")}"
  text += "\n计划哈希 \{js_string(observation, "planHashHex")}"
  dom_set_text(state.splash_text, text)
  to_js(totals)
}
