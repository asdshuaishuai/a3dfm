///|
fn build_scene_01_studio(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(101)])
  let sphere = s_build_sphere(state, 0.48F, 28, 18)
  let cyl = s_build_cylinder(state, 0.42F, 0.42F, 1.35F, 28)
  let torus = s_build_torus(state, 0.52F, 0.17F, 32, 16)
  let plinth_box = s_build_box(state, 6.8F, 0.45F, 2.8F)
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 11.0F, y: 0.5F, z: 11.0F, },
    Vec3F::zero(),
    0x1C222D,
    label="studio-floor",
  )
  s_mat(state, floor, 0.0F, 0.78F, pattern=1, pattern_scale=1.6F)
  engine_do(state, "specular", [to_js(floor), to_js(0.32F)])
  let wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 3.4F, z: -4.8F, },
    Vec3F::{ x: 11.0F, y: 3.8F, z: 0.25F, },
    Vec3F::zero(),
    0x151B26,
    label="studio-backdrop",
  )
  s_mat(state, wall, 0.0F, 0.92F)
  engine_do(state, "specular", [to_js(wall), to_js(0.15F)])
  let plinth = s_spawn_mesh(
    state,
    plinth_box,
    Vec3F::{ x: 0.0F, y: 0.225F, z: -0.35F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x272E3B,
    label="material-plinth",
  )
  s_mat(state, plinth, 0.05F, 0.58F)
  let roughnesses = [0.08F, 0.24F, 0.44F, 0.68F, 0.9F]
  for i in 0..<5 {
    let x = -2.4F + Float::from_int(i) * 1.2F
    let metal_orb = s_spawn_mesh(
      state,
      sphere,
      Vec3F::{ x, y: 0.93F, z: -0.95F, },
      Vec3F::one(),
      Vec3F::zero(),
      0xE5BE74,
      label="metal-sphere-\{i}",
    )
    s_mat(state, metal_orb, 1.0F, roughnesses[i])
    let diel_orb = s_spawn_mesh(
      state,
      sphere,
      Vec3F::{ x, y: 0.93F, z: 0.42F, },
      Vec3F::one(),
      Vec3F::zero(),
      0x3474C6,
      label="dielectric-sphere-\{i}",
    )
    s_mat(state, diel_orb, 0.0F, roughnesses[i])
  }
  let ceramic = s_spawn_mesh(
    state,
    torus,
    Vec3F::{ x: -4.15F, y: 0.68F, z: 0.2F, },
    Vec3F::one(),
    Vec3F::{ x: 0.42F, y: 0.48F, z: 0.0F, },
    0x1D987B,
    label="clearcoat-ceramic",
  )
  s_mat(state, ceramic, 0.0F, 0.14F, clearcoat=1.0F)
  let matte = s_spawn_mesh(
    state,
    cyl,
    Vec3F::{ x: 4.15F, y: 0.675F, z: 0.15F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xD8D4CC,
    label="matte-chalk-column",
  )
  s_mat(state, matte, 0.0F, 0.96F)
  engine_do(state, "specular", [to_js(matte), to_js(0.05F)])
  let scatter_disc = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.0F, y: 0.56F, z: 2.05F, },
    Vec3F::{ x: 1.05F, y: 1.05F, z: 1.05F, },
    Vec3F::zero(),
    0xF2A278,
    label="wax-scatter-orb",
  )
  s_mat(state, scatter_disc, 0.0F, 0.48F, scatter=0.85F)
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: 5.0F, y: 3.8F, z: -2.6F, },
      0.1F,
      0x88BCFF,
      0.85F,
      "rim-fill-lamp",
    ),
  )
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 3.1F, z: 8.6F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.72F, z: -0.2F, })),
    to_js(1.58F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -5.4F, y: 8.4F, z: 5.8F, })),
    to_js(0xFFF2DE),
  ])
  s_env(
    state,
    exposure=1.02F,
    ambient_color=0x7CA0D8,
    ambient_intensity=0.88F,
    ambient_model="sky",
    sky_strength=0.25F,
    shadow_softness=0.8F,
    ao_strength=0.4F,
    ao_radius=0.55F,
    bloom_strength=0.18F,
    bloom_threshold=1.3F,
  )
}
