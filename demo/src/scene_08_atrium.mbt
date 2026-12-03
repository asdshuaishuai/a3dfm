///|
fn atrium_caustics_texture(state : AppState) -> Int32 {
  let cfg = js_object_new()
  js_set(cfg, "kind", to_js("caustics"))
  js_set(cfg, "width", to_js(256))
  js_set(cfg, "height", to_js(256))
  js_set(cfg, "seed", to_js(31))
  js_set(cfg, "radius", to_js(2.2F))
  js_set(cfg, "depth", to_js(0.45F))
  js_set(cfg, "gain", to_js(1.4F))
  js_set(
    cfg,
    "light",
    to_js(vec3_array(Vec3F::{ x: -0.35F, y: 0.9F, z: -0.25F, })),
  )
  js_set(
    cfg,
    "field",
    to_js(
      js_array_from([
        0.025F, 5.2F, 0.4F, 0.015F, 11.0F, 1.3F, 0.008F, 19.0F, 2.2F, 0.02F, 1.2F,
      ]),
    ),
  )
  js_int(call_engine(state, "uploadProceduralTexture", [to_js(cfg)]), "id")
}

///|
fn build_scene_08_atrium(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(108)])
  let water_norm = s_proc_tex(state, "waterNormal", 256, 256, 31)
  let caustics_tex = atrium_caustics_texture(state)
  let col_mesh = s_build_cylinder(state, 0.28F, 0.32F, 4.2F, 24)
  let ring_mesh = s_build_torus(state, 0.92F, 0.06F, 40, 14)
  let pool_bottom_mesh = s_build_plane(state, 4.8F, 3.8F)
  let sdf_mesh = forge_build_sdf_core(state)
  let deck_l = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -5.4F, y: -0.25F, z: 0.0F, },
    Vec3F::{ x: 3.0F, y: 0.5F, z: 8.5F, },
    Vec3F::zero(),
    0xB8AE9E,
    label="atrium-deck-left",
  )
  s_mat(state, deck_l, 0.0F, 0.62F, pattern=1, pattern_scale=1.2F)
  let deck_r = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 5.4F, y: -0.25F, z: 0.0F, },
    Vec3F::{ x: 3.0F, y: 0.5F, z: 8.5F, },
    Vec3F::zero(),
    0xB8AE9E,
    label="atrium-deck-right",
  )
  s_mat(state, deck_r, 0.0F, 0.62F, pattern=1, pattern_scale=1.2F)
  let deck_f = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.25F, z: 5.15F, },
    Vec3F::{ x: 2.5F, y: 0.5F, z: 3.25F, },
    Vec3F::zero(),
    0xB8AE9E,
    label="atrium-deck-front",
  )
  s_mat(state, deck_f, 0.0F, 0.62F, pattern=1, pattern_scale=1.2F)
  let deck_b = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.25F, z: -5.15F, },
    Vec3F::{ x: 2.5F, y: 0.5F, z: 3.25F, },
    Vec3F::zero(),
    0xB8AE9E,
    label="atrium-deck-back",
  )
  s_mat(state, deck_b, 0.0F, 0.62F, pattern=1, pattern_scale=1.2F)
  let pool_floor = s_spawn_mesh(
    state,
    pool_bottom_mesh,
    Vec3F::{ x: 0.0F, y: -0.45F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x46788C,
    label="pool-caustics-bed",
  )
  s_mat(state, pool_floor, 0.0F, 0.72F, emissive=0.45F)
  engine_do(state, "texture", [to_js(pool_floor), to_js(caustics_tex)])
  engine_do(state, "emissiveTexture", [to_js(pool_floor), to_js(caustics_tex)])
  s_uv(state, pool_floor, 2.0F, 1.6F, 0.0F, 0.0F)
  s_collider(state, deck_l, "box", true)
  s_collider(state, deck_r, "box", true)
  let pool = pool_create(state, 36, 36, 4.8F, 3.8F)
  pool_update(state, pool, 0)
  let water_id = s_spawn_mesh(
    state,
    pool.mesh_id,
    Vec3F::{ x: 0.0F, y: 0.14F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x9ADCE6,
    label="dynamic-reflecting-pool",
  )
  s_mat(state, water_id, 0.05F, 0.05F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(water_id), to_js(0.84F)])
  engine_do(state, "absorption", [to_js(water_id), to_js(0.45F)])
  engine_do(state, "normalTexture", [to_js(water_id), to_js(water_norm)])
  s_uv(state, water_id, 2.4F, 2.0F, 0.0F, 0.0F)
  s_track_keys(state, 1, water_id, "uvOffset", "loop", "linear", 300, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(300.0F, 0.6F, 0.4F, 0.0F),
  ])
  state.pool = Some(pool)
  let pool_base = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.6F, z: 0.0F, },
    Vec3F::{ x: 2.38F, y: 0.12F, z: 1.88F, },
    Vec3F::zero(),
    0x1C2A34,
    label="pool-collider-floor",
  )
  s_collider(state, pool_base, "box", true)
  let plinth = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 0.34F, z: 0.0F, },
    Vec3F::{ x: 0.68F, y: 0.42F, z: 0.68F, },
    Vec3F::zero(),
    0x27303E,
    label="atrium-center-plinth",
  )
  s_mat(state, plinth, 0.25F, 0.28F)
  s_collider(state, plinth, "box", true)
  let prism = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.56F, z: 0.0F, },
    Vec3F::{ x: 0.42F, y: 0.85F, z: 0.42F, },
    Vec3F::{ x: 0.0F, y: 0.78F, z: 0.0F, },
    0x9BE4FF,
    label="atrium-crystal-monolith",
  )
  s_mat(state, prism, 0.0F, 0.04F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(prism), to_js(0.92F)])
  engine_do(state, "absorption", [to_js(prism), to_js(0.58F)])
  let halo = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::{ x: 0.0F, y: 1.56F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::{ x: 0.48F, y: 0.0F, z: 0.0F, },
    0xDFB66A,
    label="atrium-brass-ring",
  )
  s_mat(state, halo, 0.94F, 0.18F, clearcoat=0.5F)
  s_track_keys(state, 2, halo, "rotation", "loop", "linear", 300, [
    s_key4(0.0F, 0.48F, 0.0F, 0.0F),
    s_key4(150.0F, 0.48F, 3.14159F, 0.0F),
    s_key4(300.0F, 0.48F, 6.28318F, 0.0F),
  ])
  let sculpture_ped = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 0.72F, z: -3.55F, },
    Vec3F::{ x: 0.75F, y: 0.48F, z: 0.75F, },
    Vec3F::zero(),
    0x2E3644,
    label="rear-sculpture-pedestal",
  )
  s_mat(state, sculpture_ped, 0.15F, 0.45F)
  let rear_sdf = s_spawn_mesh(
    state,
    sdf_mesh,
    Vec3F::{ x: 0.0F, y: 1.92F, z: -3.55F, },
    Vec3F::{ x: 0.92F, y: 0.92F, z: 0.92F, },
    Vec3F::zero(),
    0xE2C488,
    label="atrium-baked-sculpture",
  )
  s_mat(state, rear_sdf, 0.88F, 0.24F, clearcoat=0.4F)
  s_track_keys(state, 3, rear_sdf, "rotation", "loop", "linear", 300, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(300.0F, 0.0F, 6.28318F, 0.0F),
  ])
  for i in 0..<4 {
    let z = -3.6F + Float::from_int(i) * 2.2F
    let lc = s_spawn_mesh(
      state,
      col_mesh,
      Vec3F::{ x: -3.35F, y: 2.35F, z, },
      Vec3F::one(),
      Vec3F::zero(),
      0xDCD2C0,
      label="colonnade-l-\{i}",
    )
    s_mat(state, lc, 0.0F, 0.68F)
    let rc = s_spawn_mesh(
      state,
      col_mesh,
      Vec3F::{ x: 3.35F, y: 2.35F, z, },
      Vec3F::one(),
      Vec3F::zero(),
      0xDCD2C0,
      label="colonnade-r-\{i}",
    )
    s_mat(state, rc, 0.0F, 0.68F)
  }
  let beam_l = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -3.35F, y: 4.62F, z: -0.3F, },
    Vec3F::{ x: 0.45F, y: 0.28F, z: 4.3F, },
    Vec3F::zero(),
    0xCFC4B2,
    label="colonnade-beam-l",
  )
  s_mat(state, beam_l, 0.0F, 0.72F)
  let beam_r = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 3.35F, y: 4.62F, z: -0.3F, },
    Vec3F::{ x: 0.45F, y: 0.28F, z: 4.3F, },
    Vec3F::zero(),
    0xCFC4B2,
    label="colonnade-beam-r",
  )
  s_mat(state, beam_r, 0.0F, 0.72F)
  for i in 0..<3 {
    let z = -2.5F + Float::from_int(i) * 2.2F
    let louver = s_spawn(
      state,
      "cube",
      Vec3F::{ x: 0.0F, y: 4.78F, z, },
      Vec3F::{ x: 3.6F, y: 0.14F, z: 0.24F, },
      Vec3F::zero(),
      0xC6BAA8,
      label="atrium-roof-louver-\{i}",
    )
    s_mat(state, louver, 0.0F, 0.76F)
  }
  let lamp_l = s_place_lamp(
    state,
    Vec3F::{ x: -2.65F, y: 2.75F, z: -1.4F, },
    0.1F,
    0xFFB668,
    1.75F,
    "sconce-lamp-left",
  )
  let lamp_r = s_place_lamp(
    state,
    Vec3F::{ x: 2.65F, y: 2.75F, z: -1.4F, },
    0.1F,
    0xFFB668,
    1.75F,
    "sconce-lamp-right",
  )
  let lamp_pool = s_place_lamp(
    state,
    Vec3F::{ x: 0.0F, y: 2.85F, z: 0.85F, },
    0.09F,
    0x6CD8FF,
    1.35F,
    "pool-accent-lamp",
  )
  s_track_noise(
    state,
    4,
    lamp_l,
    "lampIntensity",
    120,
    Vec3F::{ x: 1.75F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.22F, y: 0.0F, z: 0.0F, },
    2.5F,
    2,
    41,
  )
  s_track_noise(
    state,
    5,
    lamp_r,
    "lampIntensity",
    120,
    Vec3F::{ x: 1.75F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.22F, y: 0.0F, z: 0.0F, },
    2.5F,
    2,
    53,
  )
  ignore(lamp_pool)
  let jet = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 0.0F, y: 0.82F, z: 0.0F, },
    Vec3F::{ x: 0.05F, y: 0.05F, z: 0.05F, },
    Vec3F::zero(),
    0xD8F4FF,
    label="fountain-droplet-jet",
  )
  s_mat(state, jet, 0.0F, 0.1F, emissive=0.8F)
  let jet_em = js_object_new()
  js_set(jet_em, "target", to_js(jet))
  js_set(jet_em, "count", to_js(56))
  js_set(jet_em, "speed", to_js(2.4F))
  js_set(jet_em, "spread", to_js(0.55F))
  js_set(jet_em, "tilt", to_js(0.0F))
  js_set(jet_em, "gravity", to_js(5.8F))
  js_set(jet_em, "life", to_js(80))
  js_set(jet_em, "period", to_js(100))
  js_set(jet_em, "seed", to_js(37))
  js_set(jet_em, "floor", to_js(-0.2F))
  js_set(jet_em, "stretch", to_js(0.35F))
  js_set(jet_em, "collide", to_js(true))
  js_set(jet_em, "restitution", to_js(0.35F))
  js_set(jet_em, "friction", to_js(0.2F))
  engine_do(state, "emitter", [to_js(jet_em)])
  let mist = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 0.0F, y: 1.6F, z: -2.0F, },
    Vec3F::{ x: 0.02F, y: 0.02F, z: 0.02F, },
    Vec3F::zero(),
    0xF2F6FC,
    label="atrium-morning-mist",
  )
  engine_do(state, "opacity", [to_js(mist), to_js(0.0F)])
  let mist_field = js_object_new()
  js_set(mist_field, "target", to_js(mist))
  js_set(mist_field, "source", to_js("noise"))
  js_set(mist_field, "octaves", to_js(4))
  js_set(mist_field, "frequency", to_js(0.16F))
  js_set(mist_field, "seed", to_js(71))
  js_set(mist_field, "coverage", to_js(0.56F))
  js_set(mist_field, "detail", to_js(0.3F))
  js_set(mist_field, "warp", to_js(0.12F))
  js_set(mist_field, "baseFeather", to_js(0.22F))
  js_set(mist_field, "density", to_js(0.26F))
  js_set(
    mist_field,
    "centre",
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.9F, z: -3.2F, })),
  )
  js_set(
    mist_field,
    "halfExtent",
    to_js(vec3_array(Vec3F::{ x: 5.5F, y: 1.8F, z: 3.4F, })),
  )
  js_set(mist_field, "extinction", to_js(0.85F))
  js_set(mist_field, "emission", to_js(0.95F))
  js_set(mist_field, "anisotropy", to_js(0.65F))
  js_set(mist_field, "lightSteps", to_js(4))
  js_set(mist_field, "edgeFade", to_js(0.28F))
  js_set(mist_field, "scatterOctaves", to_js(3))
  js_set(mist_field, "powder", to_js(0.25F))
  js_set(mist_field, "ambientGradient", to_js(0.5F))
  engine_do(state, "scatter", [to_js(mist_field)])
  s_track_keys(state, 6, mist, "uvOffset", "loop", "linear", 300, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(300.0F, 0.8F, 0.2F, 0.0F),
  ])
  s_track_keys(state, 7, 0, "lightPosition", "pingpong", "smooth", 300, [
    s_key4(0.0F, -7.8F, 6.2F, -10.5F),
    s_key4(150.0F, -1.2F, 11.4F, -6.5F),
    s_key4(300.0F, 7.6F, 5.8F, -10.5F),
  ])
  s_track_keys(state, 8, 0, "lightColor", "pingpong", "smooth", 300, [
    s_key4(0.0F, 1.0F, 0.78F, 0.54F),
    s_key4(150.0F, 1.0F, 0.96F, 0.9F),
    s_key4(300.0F, 1.0F, 0.72F, 0.46F),
  ])
  s_track_keys(state, 9, 0, "ambientColor", "pingpong", "smooth", 300, [
    s_key4(0.0F, 0.48F, 0.58F, 0.84F),
    s_key4(150.0F, 0.56F, 0.72F, 0.98F),
    s_key4(300.0F, 0.42F, 0.5F, 0.76F),
  ])
  s_track_keys(state, 10, 0, "cameraPosition", "pingpong", "smooth", 300, [
    s_key4(0.0F, -0.55F, 2.35F, 6.2F),
    s_key4(150.0F, 0.65F, 2.55F, 5.85F),
    s_key4(300.0F, -0.45F, 2.25F, 6.35F),
  ])
  s_track_keys(state, 11, 0, "cameraTarget", "pingpong", "smooth", 300, [
    s_key4(0.0F, 0.0F, 1.38F, -0.4F),
    s_key4(150.0F, 0.0F, 1.42F, -0.5F),
    s_key4(300.0F, 0.0F, 1.35F, -0.4F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: -0.55F, y: 2.35F, z: 6.2F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.38F, z: -0.4F, })),
    to_js(1.46F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -7.8F, y: 6.2F, z: -10.5F, })),
    to_js(0xFFD098),
  ])
  s_env(
    state,
    exposure=0.78F,
    ambient_color=0x6A8AC4,
    ambient_intensity=0.86F,
    ambient_model="sky",
    sky_background=1.0F,
    shadow_softness=0.9F,
    ssr_strength=0.82F,
    ao_strength=0.45F,
    ao_radius=0.55F,
    bloom_strength=0.35F,
    bloom_threshold=1.12F,
    lamp_shadows=0.9F,
    haze=0.42F,
    haze_distance=18.0F,
    grade_vignette=0.14F,
  )
}
