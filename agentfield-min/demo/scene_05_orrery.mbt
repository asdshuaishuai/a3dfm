///|
fn orrery_dial_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "orrery-dial-ring",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let pixels : Array[Int32] = []
      for y in 0..<128 {
        let v = Float::from_int(y) / 128.0F
        let band = (v * 16.0F).to_int() % 2 == 0
        for x in 0..<128 {
          let tick_mark = x % 8 == 0 && y > 40 && y < 88
          let fine_mark = x % 4 == 0 && y > 52 && y < 76
          let level = if tick_mark {
            0.92F
          } else if fine_mark {
            0.55F
          } else if band {
            0.16F
          } else {
            0.12F
          }
          pixels.push(s_clamp_byte(level * 1.0F))
          pixels.push(s_clamp_byte(level * 0.86F))
          pixels.push(s_clamp_byte(level * 0.62F))
          pixels.push(255)
        }
      }
      pixels
    },
  )
}

///|
fn build_scene_05_orrery(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(105)])
  let dial_tex = orrery_dial_texture(state)
  let ring_outer_mesh = s_build_torus(state, 2.35F, 0.075F, 48, 16)
  let ring_mid_mesh = s_build_torus(state, 1.65F, 0.065F, 44, 16)
  let ring_inner_mesh = s_build_torus(state, 1.05F, 0.055F, 40, 14)
  let orb_mesh = s_build_sphere(state, 0.32F, 28, 18)
  let base_cyl = s_build_cylinder(state, 2.95F, 3.2F, 0.32F, 40)
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
    Vec3F::{ x: 11.0F, y: 0.5F, z: 11.0F, },
    Vec3F::zero(),
    0x131924,
    label="orrery-floor",
  )
  s_mat(state, floor, 0.15F, 0.28F, pattern=2, pattern_scale=1.5F)
  let dial = s_spawn_mesh(
    state,
    base_cyl,
    Vec3F::{ x: 0.0F, y: 0.16F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xD8C49A,
    label="orrery-dial-base",
  )
  s_mat(state, dial, 0.45F, 0.36F, clearcoat=0.35F)
  engine_do(state, "texture", [to_js(dial), to_js(dial_tex)])
  s_uv(state, dial, 3.0F, 1.0F, 0.0F, 0.0F)
  s_track_keys(state, 1, dial, "uvOffset", "loop", "linear", 240, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(240.0F, 1.0F, 0.0F, 0.0F),
  ])
  let stem = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 1.05F, z: 0.0F, },
    Vec3F::{ x: 0.16F, y: 0.85F, z: 0.16F, },
    Vec3F::zero(),
    0xC89E54,
    label="orrery-central-spindle",
  )
  s_mat(state, stem, 0.92F, 0.24F)
  let sun_core = s_spawn_mesh(
    state,
    orb_mesh,
    Vec3F::{ x: 0.0F, y: 2.05F, z: 0.0F, },
    Vec3F::{ x: 1.45F, y: 1.45F, z: 1.45F, },
    Vec3F::zero(),
    0xFFD478,
    label="spring-sun-core",
  )
  s_mat(state, sun_core, 0.1F, 0.18F, emissive=2.4F)
  let sun_lamp = js_object_new()
  js_set(sun_lamp, "target", to_js(sun_core))
  js_set(sun_lamp, "color", to_js(0xFFC872))
  js_set(sun_lamp, "intensity", to_js(2.2F))
  engine_do(state, "lamp", [to_js(sun_lamp)])
  s_track_spring(
    state,
    2,
    sun_core,
    "scale",
    120,
    Vec3F::{ x: 1.18F, y: 1.18F, z: 1.18F, },
    Vec3F::{ x: 1.48F, y: 1.48F, z: 1.48F, },
    14.0F,
    0.26F,
  )
  s_track_noise(
    state,
    3,
    sun_core,
    "lampIntensity",
    120,
    Vec3F::{ x: 2.2F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.35F, y: 0.0F, z: 0.0F, },
    3.0F,
    2,
    17,
  )
  let outer_ring = s_spawn_mesh(
    state,
    ring_outer_mesh,
    Vec3F::{ x: 0.0F, y: 2.05F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::{ x: 0.38F, y: 0.0F, z: 0.0F, },
    0xD9AE62,
    label="gimbal-outer-ring",
  )
  s_mat(state, outer_ring, 0.94F, 0.2F)
  let mid_ring = s_spawn_mesh(
    state,
    ring_mid_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.55F, },
    0x7AAAE0,
    label="gimbal-mid-ring",
  )
  s_mat(state, mid_ring, 0.88F, 0.24F)
  engine_do(state, "parent", [to_js(mid_ring), to_js(outer_ring)])
  let inner_ring = s_spawn_mesh(
    state,
    ring_inner_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::{ x: 0.92F, y: 0.0F, z: 0.0F, },
    0xE8826C,
    label="gimbal-inner-ring",
  )
  s_mat(state, inner_ring, 0.9F, 0.22F)
  engine_do(state, "parent", [to_js(inner_ring), to_js(mid_ring)])
  s_track_keys(state, 4, outer_ring, "rotation", "loop", "linear", 240, [
    s_key4(0.0F, 0.38F, 0.0F, 0.0F),
    s_key4(120.0F, 0.38F, 3.14159F, 0.0F),
    s_key4(240.0F, 0.38F, 6.28318F, 0.0F),
  ])
  s_track_noise(
    state,
    5,
    outer_ring,
    "rotation",
    240,
    Vec3F::zero(),
    Vec3F::{ x: 0.08F, y: 0.0F, z: 0.08F, },
    2.0F,
    2,
    29,
    relative=true,
  )
  s_track_keys(state, 6, mid_ring, "rotation", "loop", "linear", 120, [
    s_key4(0.0F, 0.0F, 0.0F, 0.55F),
    s_key4(120.0F, 6.28318F, 0.0F, 0.55F),
  ])
  s_track_keys(state, 7, inner_ring, "rotation", "loop", "linear", 80, [
    s_key4(0.0F, 0.92F, 0.0F, 0.0F),
    s_key4(80.0F, 0.92F, 0.0F, 6.28318F),
  ])
  let planet_colors = [0x4EC4F0, 0xE67E56, 0x6AD8A2, 0xC696F2]
  let planet_radii = [1.55F, 2.25F, 2.95F, 3.65F]
  let planet_periods = [80, 120, 240, 240]
  let planet_scales = [0.68F, 0.85F, 0.96F, 0.72F]
  for i in 0..<4 {
    let sc = planet_scales[i]
    let p = s_spawn_mesh(
      state,
      orb_mesh,
      Vec3F::{ x: planet_radii[i], y: 2.05F, z: 0.0F, },
      Vec3F::{ x: sc, y: sc, z: sc, },
      Vec3F::zero(),
      planet_colors[i],
      label="orbit-planet-\{i}",
    )
    s_mat(
      state,
      p,
      if i % 2 == 0 {
        0.25F
      } else {
        0.78F
      },
      0.24F,
      clearcoat=0.75F,
    )
    s_track_orbit(
      state,
      10 + i,
      p,
      "position",
      Vec3F::{ x: 0.0F, y: 2.05F + Float::from_int(i - 1) * 0.16F, z: 0.0F, },
      planet_radii[i],
      planet_radii[i] * 0.84F,
      planet_periods[i],
      Float::from_int(i) * 1.4F,
      Float::from_int(i) * 0.22F,
    )
    if i == 2 {
      let moon = s_spawn_mesh(
        state,
        orb_mesh,
        Vec3F::{ x: 0.62F, y: 0.18F, z: 0.0F, },
        Vec3F::{ x: 0.34F, y: 0.34F, z: 0.34F, },
        Vec3F::zero(),
        0xEAF2FF,
        label="child-moon",
      )
      s_mat(state, moon, 0.0F, 0.3F, emissive=0.6F)
      engine_do(state, "parent", [to_js(moon), to_js(p)])
      s_track_orbit(
        state,
        20,
        moon,
        "position",
        Vec3F::{ x: 0.0F, y: 0.12F, z: 0.0F, },
        0.62F,
        0.62F,
        60,
        0.0F,
        0.0F,
      )
    }
  }
  let cool_lamp = s_place_lamp(
    state,
    Vec3F::{ x: -4.2F, y: 3.4F, z: 3.2F, },
    0.09F,
    0x78C8FF,
    1.25F,
    "cool-rim-lamp",
  )
  ignore(cool_lamp)
  s_track_orbit(
    state,
    25,
    0,
    "cameraPosition",
    Vec3F::{ x: 0.0F, y: 4.1F, z: 0.0F, },
    7.8F,
    7.8F,
    240,
    0.45F,
    0.0F,
  )
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 7.0F, y: 4.1F, z: 3.4F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.85F, z: 0.0F, })),
    to_js(1.52F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -5.5F, y: 9.0F, z: 5.0F, })),
    to_js(0xDDE8FF),
  ])
  s_env(
    state,
    exposure=0.98F,
    ambient_color=0x385282,
    ambient_intensity=0.68F,
    ambient_model="sky",
    sky_strength=0.3F,
    shadow_softness=0.7F,
    ssr_strength=0.58F,
    ao_strength=0.4F,
    ao_radius=0.5F,
    bloom_strength=0.45F,
    bloom_threshold=1.05F,
    lamp_shadows=0.8F,
  )
}
