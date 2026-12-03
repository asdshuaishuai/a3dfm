///|
fn build_scene_06_physics(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(106)])
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 10.5F, y: 0.5F, z: 10.5F, },
    Vec3F::zero(),
    0x1B222E,
    label="physics-floor",
  )
  s_mat(state, floor, 0.05F, 0.62F, pattern=1, pattern_scale=1.5F)
  s_collider(state, floor, "box", true)
  let top_ledge = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -2.2F, y: 2.55F, z: 0.0F, },
    Vec3F::{ x: 1.35F, y: 0.14F, z: 1.35F, },
    Vec3F::zero(),
    0x334054,
    label="upper-bounce-step",
  )
  s_mat(state, top_ledge, 0.35F, 0.38F)
  s_collider(state, top_ledge, "box", true)
  let mid_ledge = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.4F, y: 1.45F, z: 0.0F, },
    Vec3F::{ x: 1.45F, y: 0.14F, z: 1.45F, },
    Vec3F::zero(),
    0x3A4A62,
    label="middle-bounce-step",
  )
  s_mat(state, mid_ledge, 0.35F, 0.38F)
  s_collider(state, mid_ledge, "box", true)
  let bumper1 = s_spawn(
    state,
    "orb",
    Vec3F::{ x: -0.42F, y: 2.02F, z: 0.35F, },
    Vec3F::{ x: 0.32F, y: 0.32F, z: 0.32F, },
    Vec3F::zero(),
    0xE29D52,
    label="bumper-sphere-a",
  )
  s_mat(state, bumper1, 0.85F, 0.22F)
  s_collider(state, bumper1, "sphere", true)
  let bumper2 = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 2.32F, y: 1.05F, z: -0.25F, },
    Vec3F::{ x: 0.34F, y: 0.34F, z: 0.34F, },
    Vec3F::zero(),
    0x56C6E8,
    label="bumper-sphere-b",
  )
  s_mat(state, bumper2, 0.85F, 0.22F)
  s_collider(state, bumper2, "sphere", true)
  let paddle = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.55F, y: 1.81F, z: -0.95F, },
    Vec3F::{ x: 0.58F, y: 0.22F, z: 0.18F, },
    Vec3F::zero(),
    0xE66858,
    label="kinematic-sweeper-paddle",
  )
  s_mat(state, paddle, 0.25F, 0.3F, clearcoat=0.7F)
  s_collider(state, paddle, "box", false)
  s_track_keys(state, 1, paddle, "position", "pingpong", "smooth", 120, [
    s_key4(0.0F, 0.55F, 1.81F, -1.05F),
    s_key4(60.0F, 0.55F, 1.81F, 1.05F),
    s_key4(120.0F, 0.55F, 1.81F, -1.05F),
  ])
  let tray_back = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 1.6F, y: 0.28F, z: -2.05F, },
    Vec3F::{ x: 2.3F, y: 0.26F, z: 0.12F, },
    Vec3F::zero(),
    0x293342,
    label="catchment-wall-back",
  )
  s_mat(state, tray_back, 0.2F, 0.5F)
  s_collider(state, tray_back, "box", true)
  let tray_front = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 1.6F, y: 0.28F, z: 2.05F, },
    Vec3F::{ x: 2.3F, y: 0.26F, z: 0.12F, },
    Vec3F::zero(),
    0x293342,
    label="catchment-wall-front",
  )
  s_mat(state, tray_front, 0.2F, 0.5F)
  s_collider(state, tray_front, "box", true)
  let tray_right = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 4.05F, y: 0.28F, z: 0.0F, },
    Vec3F::{ x: 0.12F, y: 0.26F, z: 1.9F, },
    Vec3F::zero(),
    0x293342,
    label="catchment-wall-right",
  )
  s_mat(state, tray_right, 0.2F, 0.5F)
  s_collider(state, tray_right, "box", true)
  let spout = s_spawn(
    state,
    "orb",
    Vec3F::{ x: -2.65F, y: 3.95F, z: 0.0F, },
    Vec3F::{ x: 0.14F, y: 0.14F, z: 0.14F, },
    Vec3F::zero(),
    0xFFB85C,
    label="colliding-bead-emitter",
  )
  s_mat(state, spout, 0.2F, 0.22F, emissive=1.8F)
  let bead_em = js_object_new()
  js_set(bead_em, "target", to_js(spout))
  js_set(bead_em, "count", to_js(128))
  js_set(bead_em, "speed", to_js(2.2F))
  js_set(bead_em, "spread", to_js(0.32F))
  js_set(bead_em, "tilt", to_js(1.18F))
  js_set(bead_em, "gravity", to_js(6.5F))
  js_set(bead_em, "life", to_js(260))
  js_set(bead_em, "period", to_js(300))
  js_set(bead_em, "seed", to_js(13))
  js_set(bead_em, "floor", to_js(-4.0F))
  js_set(bead_em, "trail", to_js(1))
  js_set(bead_em, "collide", to_js(true))
  js_set(bead_em, "restitution", to_js(0.42F))
  js_set(bead_em, "friction", to_js(0.24F))
  js_set(bead_em, "drag", to_js(0.06F))
  js_set(bead_em, "settleSpeed", to_js(0.09F))
  engine_do(state, "emitter", [to_js(bead_em)])
  let mist_source = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 1.9F, y: 0.22F, z: 0.0F, },
    Vec3F::{ x: 0.05F, y: 0.05F, z: 0.05F, },
    Vec3F::zero(),
    0x8ED8FF,
    label="anisotropic-mist-field",
  )
  engine_do(state, "opacity", [to_js(mist_source), to_js(0.0F)])
  let mist_em = js_object_new()
  js_set(mist_em, "target", to_js(mist_source))
  js_set(mist_em, "count", to_js(84))
  js_set(mist_em, "speed", to_js(1.4F))
  js_set(mist_em, "spread", to_js(0.95F))
  js_set(mist_em, "tilt", to_js(0.0F))
  js_set(mist_em, "gravity", to_js(0.35F))
  js_set(mist_em, "life", to_js(90))
  js_set(mist_em, "period", to_js(120))
  js_set(mist_em, "seed", to_js(29))
  js_set(mist_em, "floor", to_js(-2.0F))
  engine_do(state, "emitter", [to_js(mist_em)])
  let field = js_object_new()
  js_set(field, "target", to_js(mist_source))
  js_set(field, "source", to_js("emitter"))
  js_set(field, "resolution", to_js(14))
  js_set(field, "iterations", to_js(8))
  js_set(field, "diffusivity", to_js(0.9F))
  js_set(field, "operator", to_js("anisotropic"))
  js_set(
    field,
    "centre",
    to_js(vec3_array(Vec3F::{ x: 1.9F, y: 0.95F, z: 0.0F, })),
  )
  js_set(
    field,
    "halfExtent",
    to_js(vec3_array(Vec3F::{ x: 1.7F, y: 0.95F, z: 1.5F, })),
  )
  js_set(field, "extinction", to_js(1.45F))
  js_set(field, "emission", to_js(0.95F))
  js_set(field, "anisotropy", to_js(0.35F))
  js_set(field, "lightSteps", to_js(4))
  js_set(field, "edgeFade", to_js(0.22F))
  engine_do(state, "scatter", [to_js(field)])
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: -2.5F, y: 4.4F, z: 2.0F, },
      0.09F,
      0xFFD090,
      1.35F,
      "cascade-key-lamp",
    ),
  )
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: 3.2F, y: 2.9F, z: 2.2F, },
      0.09F,
      0x68D2FF,
      1.15F,
      "basin-fill-lamp",
    ),
  )
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.6F, y: 3.35F, z: 7.9F, })),
    to_js(vec3_array(Vec3F::{ x: 0.35F, y: 1.45F, z: 0.0F, })),
    to_js(1.48F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -5.5F, y: 8.5F, z: 5.5F, })),
    to_js(0xFFF0D6),
  ])
  s_env(
    state,
    exposure=0.98F,
    ambient_color=0x5876A8,
    ambient_intensity=0.82F,
    ambient_model="sky",
    shadow_softness=0.75F,
    ao_strength=0.4F,
    ao_radius=0.5F,
    bloom_strength=0.32F,
    bloom_threshold=1.15F,
    lamp_shadows=0.7F,
  )
}
