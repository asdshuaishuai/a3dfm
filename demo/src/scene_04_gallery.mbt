///|
fn gallery_cutout_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "gallery-cutout-screen",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let pixels : Array[Int32] = []
      for y in 0..<128 {
        let cell_y = y % 32
        for x in 0..<128 {
          let cell_x = x % 32
          let bar = cell_x < 5 || cell_y < 5 || cell_x > 27 || cell_y > 27
          if bar {
            pixels.push(196)
            pixels.push(172)
            pixels.push(132)
            pixels.push(255)
          } else {
            pixels.push(0)
            pixels.push(0)
            pixels.push(0)
            pixels.push(0)
          }
        }
      }
      pixels
    },
  )
}

///|
fn build_scene_04_gallery(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(104)])
  let screen_tex = gallery_cutout_texture(state)
  let sphere = s_build_sphere(state, 0.72F, 32, 20)
  let column = s_build_cylinder(state, 0.28F, 0.32F, 3.6F, 24)
  let screen_plane = s_build_plane(state, 2.8F, 3.2F)
  let beam_plane = s_build_plane(state, 0.9F, 3.6F)
  let floor_center = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 3.2F, y: 0.5F, z: 9.5F, },
    Vec3F::zero(),
    0x1B2230,
    label="ssr-mirror-floor",
  )
  s_mat(state, floor_center, 0.25F, 0.07F, clearcoat=0.75F)
  let floor_left = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -5.4F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 2.2F, y: 0.5F, z: 9.5F, },
    Vec3F::zero(),
    0x202836,
    label="ssr-satin-floor-left",
  )
  s_mat(state, floor_left, 0.22F, 0.24F)
  let floor_right = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 5.4F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 2.2F, y: 0.5F, z: 9.5F, },
    Vec3F::zero(),
    0x222A38,
    label="ssr-rough-floor-right",
  )
  s_mat(state, floor_right, 0.2F, 0.42F)
  let back_wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 2.5F, z: -5.2F, },
    Vec3F::{ x: 8.2F, y: 3.0F, z: 0.28F, },
    Vec3F::zero(),
    0x161B26,
    label="gallery-back-wall",
  )
  s_mat(state, back_wall, 0.0F, 0.85F)
  let back_strip = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.65F, z: -4.85F, },
    Vec3F::{ x: 2.4F, y: 1.2F, z: 0.08F, },
    Vec3F::zero(),
    0xFFE5B8,
    label="refraction-backdrop-panel",
  )
  s_mat(
    state,
    back_strip,
    0.0F,
    0.5F,
    emissive=1.35F,
    pattern=1,
    pattern_scale=2.2F,
  )
  for i in 0..<4 {
    let z = -3.4F + Float::from_int(i) * 2.1F
    let left_col = s_spawn_mesh(
      state,
      column,
      Vec3F::{ x: -3.55F, y: 1.8F, z, },
      Vec3F::one(),
      Vec3F::zero(),
      0x2E3748,
      label="gallery-col-l-\{i}",
    )
    s_mat(state, left_col, 0.15F, 0.48F)
    let right_col = s_spawn_mesh(
      state,
      column,
      Vec3F::{ x: 3.55F, y: 1.8F, z, },
      Vec3F::one(),
      Vec3F::zero(),
      0x2E3748,
      label="gallery-col-r-\{i}",
    )
    s_mat(state, right_col, 0.15F, 0.48F)
  }
  let screen = s_spawn_mesh(
    state,
    screen_plane,
    Vec3F::{ x: -2.45F, y: 1.65F, z: -2.1F, },
    Vec3F::one(),
    Vec3F::{ x: 1.5707963F, y: 0.32F, z: 0.0F, },
    0xE6C688,
    label="cutout-lattice-screen",
  )
  s_mat(state, screen, 0.82F, 0.34F)
  engine_do(state, "texture", [to_js(screen), to_js(screen_tex)])
  engine_do(state, "opacityMode", [to_js(screen), to_js("cutout")])
  s_uv(state, screen, 2.0F, 2.0F, 0.0F, 0.0F)
  let pedestal = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 0.32F, z: -0.6F, },
    Vec3F::{ x: 0.85F, y: 0.32F, z: 0.85F, },
    Vec3F::zero(),
    0x273040,
    label="crystal-pedestal",
  )
  s_mat(state, pedestal, 0.35F, 0.22F)
  let glass_orb = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.0F, y: 1.42F, z: -0.6F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x88EBD8,
    label="refractive-absorption-orb",
  )
  s_mat(state, glass_orb, 0.0F, 0.05F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(glass_orb), to_js(0.92F)])
  engine_do(state, "absorption", [to_js(glass_orb), to_js(0.72F)])
  let glass_prism = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 1.95F, y: 1.12F, z: -1.35F, },
    Vec3F::{ x: 0.55F, y: 1.1F, z: 0.55F, },
    Vec3F::{ x: 0.0F, y: 0.58F, z: 0.0F, },
    0x9AC8FF,
    label="refractive-glass-prism",
  )
  s_mat(state, glass_prism, 0.0F, 0.06F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(glass_prism), to_js(0.88F)])
  engine_do(state, "absorption", [to_js(glass_prism), to_js(0.45F)])
  let beam = s_spawn_mesh(
    state,
    beam_plane,
    Vec3F::{ x: 0.0F, y: 2.1F, z: -0.6F, },
    Vec3F::one(),
    Vec3F::{ x: 1.5707963F, y: 0.0F, z: 0.0F, },
    0x7CE6FF,
    label="additive-light-veil",
  )
  s_mat(state, beam, 0.0F, 1.0F, emissive=0.45F)
  engine_do(state, "opacity", [to_js(beam), to_js(0.28F)])
  engine_do(state, "opacityMode", [to_js(beam), to_js("additive")])
  let lamp1 = s_place_lamp(
    state,
    Vec3F::{ x: -2.2F, y: 3.1F, z: 0.6F, },
    0.11F,
    0xFFB668,
    1.9F,
    "amber-shadow-lamp",
  )
  let lamp2 = s_place_lamp(
    state,
    Vec3F::{ x: 2.4F, y: 3.0F, z: 0.2F, },
    0.11F,
    0x5CD6FF,
    1.8F,
    "cyan-shadow-lamp",
  )
  let lamp3 = s_place_lamp(
    state,
    Vec3F::{ x: 0.0F, y: 3.3F, z: -2.6F, },
    0.1F,
    0xFF7596,
    1.4F,
    "coral-shadow-lamp",
  )
  s_track_orbit(
    state,
    1,
    lamp1,
    "position",
    Vec3F::{ x: -1.8F, y: 3.05F, z: -0.4F, },
    1.3F,
    1.6F,
    240,
    0.0F,
    0.0F,
  )
  s_track_orbit(
    state,
    2,
    lamp2,
    "position",
    Vec3F::{ x: 1.9F, y: 2.95F, z: -0.6F, },
    1.4F,
    1.5F,
    240,
    3.14159F,
    0.0F,
  )
  s_track_keys(state, 3, glass_prism, "rotation", "loop", "linear", 240, [
    s_key4(0.0F, 0.0F, 0.58F, 0.0F),
    s_key4(240.0F, 0.0F, 6.86318F, 0.0F),
  ])
  ignore(lamp3)
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 2.35F, z: 6.4F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.15F, z: -1.2F, })),
    to_js(1.46F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -4.5F, y: 7.5F, z: 4.0F, })),
    to_js(0xCBD8F0),
  ])
  s_env(
    state,
    exposure=0.98F,
    ambient_color=0x3B507A,
    ambient_intensity=0.58F,
    ambient_model="sky",
    sky_strength=0.45F,
    shadow_softness=0.7F,
    ssr_strength=0.88F,
    ao_strength=0.55F,
    ao_radius=0.6F,
    bloom_strength=0.38F,
    bloom_threshold=1.05F,
    lamp_shadows=1.0F,
  )
}
