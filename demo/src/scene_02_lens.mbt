///|
fn build_scene_02_lens(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(102)])
  let col_mesh = s_build_cylinder(state, 0.24F, 0.28F, 2.3F, 24)
  let ring_mesh = s_build_torus(state, 0.62F, 0.14F, 36, 18)
  let sphere_mesh = s_build_sphere(state, 0.36F, 28, 18)
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.5F, z: -3.0F, },
    Vec3F::{ x: 10.0F, y: 0.5F, z: 12.5F, },
    Vec3F::zero(),
    0x18202B,
    label="lens-runway",
  )
  s_mat(state, floor, 0.08F, 0.24F, pattern=2, pattern_scale=1.2F)
  let rail = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 0.04F, z: -3.0F, },
    Vec3F::{ x: 0.32F, y: 0.04F, z: 11.0F, },
    Vec3F::zero(),
    0x3B4657,
    label="optical-rail",
  )
  s_mat(state, rail, 0.75F, 0.32F)
  let fg_left = s_spawn_mesh(
    state,
    col_mesh,
    Vec3F::{ x: -1.65F, y: 1.15F, z: 2.35F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xC85A4A,
    label="foreground-marker-left",
  )
  s_mat(state, fg_left, 0.15F, 0.36F, clearcoat=0.6F)
  let fg_orb = s_spawn_mesh(
    state,
    sphere_mesh,
    Vec3F::{ x: 1.15F, y: 0.92F, z: 2.55F, },
    Vec3F::{ x: 0.72F, y: 0.72F, z: 0.72F, },
    Vec3F::zero(),
    0x56D0FF,
    label="foreground-bokeh-orb",
  )
  s_mat(state, fg_orb, 0.0F, 0.2F, emissive=2.1F)
  let hero_base = s_spawn_mesh(
    state,
    col_mesh,
    Vec3F::{ x: 0.0F, y: 0.45F, z: 0.2F, },
    Vec3F::{ x: 1.9F, y: 0.4F, z: 1.9F, },
    Vec3F::zero(),
    0x2A3240,
    label="focus-pedestal",
  )
  s_mat(state, hero_base, 0.25F, 0.4F)
  let hero_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::{ x: 0.0F, y: 1.62F, z: 0.2F, },
    Vec3F::one(),
    Vec3F::{ x: 0.32F, y: 0.4F, z: 0.0F, },
    0xE8C070,
    label="focus-hero-ring",
  )
  s_mat(state, hero_ring, 0.95F, 0.16F, clearcoat=0.8F)
  let hero_core = s_spawn_mesh(
    state,
    sphere_mesh,
    Vec3F::{ x: 0.0F, y: 1.62F, z: 0.2F, },
    Vec3F::{ x: 0.95F, y: 0.95F, z: 0.95F, },
    Vec3F::zero(),
    0xE6F0FF,
    label="focus-hero-core",
  )
  s_mat(state, hero_core, 0.0F, 0.08F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(hero_core), to_js(0.82F)])
  engine_do(state, "absorption", [to_js(hero_core), to_js(0.28F)])
  s_track_keys(state, 1, hero_ring, "rotation", "loop", "linear", 240, [
    s_key4(0.0F, 0.32F, 0.0F, 0.0F),
    s_key4(120.0F, 0.32F, 3.14159F, 0.0F),
    s_key4(240.0F, 0.32F, 6.28318F, 0.0F),
  ])
  for i in 0..<6 {
    let z = -2.2F - Float::from_int(i) * 1.55F
    let side = if i % 2 == 0 { -1.0F } else { 1.0F }
    let x = side * (1.25F + Float::from_int(i % 3) * 0.48F)
    let pillar = s_spawn_mesh(
      state,
      col_mesh,
      Vec3F::{ x, y: 1.15F, z, },
      Vec3F::one(),
      Vec3F::zero(),
      0x2E384B,
      label="depth-column-\{i}",
    )
    s_mat(state, pillar, 0.35F, 0.38F)
    let color = if i % 3 == 0 {
      0xFFB85C
    } else if i % 3 == 1 {
      0x64D8FF
    } else {
      0xFF7CA0
    }
    let bokeh = s_spawn_mesh(
      state,
      sphere_mesh,
      Vec3F::{ x, y: 2.52F, z, },
      Vec3F::{ x: 0.56F, y: 0.56F, z: 0.56F, },
      Vec3F::zero(),
      color,
      label="bokeh-light-\{i}",
    )
    s_mat(state, bokeh, 0.0F, 0.2F, emissive=2.8F)
  }
  let far_arch = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 2.2F, z: -11.5F, },
    Vec3F::{ x: 3.4F, y: 0.22F, z: 0.28F, },
    Vec3F::zero(),
    0x3A4559,
    label="far-portal-lintel",
  )
  s_mat(state, far_arch, 0.4F, 0.45F)
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: -2.2F, y: 3.0F, z: 1.5F, },
      0.08F,
      0xFFD094,
      1.1F,
      "key-accent-lamp",
    ),
  )
  s_track_keys(state, 2, 0, "cameraPosition", "pingpong", "smooth", 240, [
    s_key4(0.0F, 0.35F, 1.58F, 5.0F),
    s_key4(120.0F, -0.75F, 1.85F, 4.4F),
    s_key4(240.0F, 0.55F, 1.48F, 5.3F),
  ])
  s_track_keys(state, 3, 0, "cameraTarget", "pingpong", "smooth", 240, [
    s_key4(0.0F, 0.0F, 1.52F, 0.2F),
    s_key4(120.0F, 0.0F, 1.55F, 0.2F),
    s_key4(240.0F, 0.0F, 1.48F, 0.2F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.35F, y: 1.58F, z: 5.0F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.52F, z: 0.2F, })),
    to_js(1.92F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -6.5F, y: 6.2F, z: -8.5F, })),
    to_js(0xFFD5A0),
  ])
  s_env(
    state,
    exposure=0.96F,
    ambient_color=0x4E6898,
    ambient_intensity=0.82F,
    ambient_model="sky",
    sky_background=1.0F,
    shadow_softness=0.75F,
    ssr_strength=0.45F,
    ao_strength=0.38F,
    ao_radius=0.5F,
    bloom_strength=0.48F,
    bloom_threshold=1.05F,
    haze=0.35F,
    haze_distance=16.0F,
    grade_vignette=0.18F,
    aperture=0.12F,
    focus=3.0F,
  )
}
