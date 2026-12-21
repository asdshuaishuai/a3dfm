///|
fn rain_fx_water_texture(state : AppState) -> Int32 {
  let key = "rain-fx-water-color"
  let cached = js_get(to_js(state.texture_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let id = s_upload_bytes_cached(
    state,
    key,
    128,
    512,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> JsUint8Array {
      let data = js_u8_array_new(128 * 512 * 4)
      let mut at = 0
      for y in 0..<512 {
        let v = Float::from_int(y) / 511.0F
        let edge = 1.0F - s_smooth(s_abs(v - 0.5F) * 2.0F)
        for x in 0..<128 {
          let u = Float::from_int(x) / 127.0F
          let broad = @core.tile_noise_smooth(u, v, 18, 5, 157)
          let streak = @core.tile_noise_smooth(u, v, 42, 3, 163)
          let fine = @core.tile_noise_smooth(u, v, 64, 11, 167)
          let foam = s_clamp01(edge * 0.7F + broad * 0.35F + streak * 0.2F)
          u8_set(data, at, rain_byte(38.0F + broad * 42.0F + foam * 90.0F))
          u8_set(data, at + 1, rain_byte(78.0F + broad * 58.0F + foam * 82.0F))
          u8_set(data, at + 2, rain_byte(102.0F + broad * 62.0F + foam * 68.0F))
          u8_set(
            data,
            at + 3,
            rain_byte(70.0F + broad * 90.0F + streak * 45.0F + fine * 20.0F),
          )
          at += 4
        }
      }
      data
    },
  )
  js_set(state.texture_cache, key, to_js(id))
  id
}

///|
fn rain_fx_emitter(
  state : AppState,
  target : Int32,
  count : Int32,
  speed : Float,
  spread : Float,
  tilt : Float,
  gravity : Float,
  life : Int32,
  period : Int32,
  burst : Int32,
  phase : Int32,
  seed : Int32,
  floor : Float,
  stretch : Float,
) -> Unit {
  let emitter = js_object_new()
  js_set(emitter, "target", to_js(target))
  js_set(emitter, "count", to_js(count))
  js_set(emitter, "speed", to_js(speed))
  js_set(emitter, "spread", to_js(spread))
  js_set(emitter, "tilt", to_js(tilt))
  js_set(emitter, "gravity", to_js(gravity))
  js_set(emitter, "life", to_js(life))
  js_set(emitter, "period", to_js(period))
  js_set(emitter, "burst", to_js(burst))
  js_set(emitter, "phase", to_js(phase))
  js_set(emitter, "seed", to_js(seed))
  js_set(emitter, "floor", to_js(floor))
  js_set(emitter, "stretch", to_js(stretch))
  engine_do(state, "emitter", [to_js(emitter)])
}

///|
fn rain_fx_build(state : AppState, father : Int32, car : Int32) -> RainFxRig {
  let rain = s_spawn(
    state,
    "orb",
    s_v(0.0F, 6.0F, -4.0F),
    s_v(0.012F, 0.09F, 0.012F),
    Vec3F::zero(),
    0xA9C6DC,
    label="FX_Rain",
  )
  s_mat(state, rain, 0.1F, 0.18F, emissive=0.55F)
  engine_do(state, "opacity", [to_js(rain), to_js(0.36F)])
  let rain_emitter = js_object_new()
  js_set(rain_emitter, "target", to_js(rain))
  js_set(rain_emitter, "count", to_js(224))
  js_set(rain_emitter, "speed", to_js(9.0F))
  js_set(rain_emitter, "spread", to_js(0.55F))
  js_set(rain_emitter, "tilt", to_js(3.1415927F))
  js_set(rain_emitter, "gravity", to_js(2.5F))
  js_set(rain_emitter, "life", to_js(42))
  js_set(rain_emitter, "period", to_js(42))
  js_set(rain_emitter, "seed", to_js(150))
  js_set(rain_emitter, "floor", to_js(-0.25F))
  js_set(rain_emitter, "stretch", to_js(1.0F))
  engine_do(state, "emitter", [to_js(rain_emitter)])
  let rain_lines = s_spawn_mesh(
    state,
    rain_lines_mesh(state, "rain-fx-lines", 151),
    s_v(0.0F, 0.0F, -4.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0x8FAFC9,
    label="FX_Rain_Lines",
  )
  s_mat(state, rain_lines, 0.0F, 0.35F, emissive=1.2F)
  engine_do(state, "opacity", [to_js(rain_lines), to_js(0.10F)])
  engine_do(state, "opacityMode", [to_js(rain_lines), to_js("additive")])
  engine_do(state, "lineWidth", [to_js(rain_lines), to_js(0.65F)])
  let rain_mist = js_object_new()
  js_set(rain_mist, "target", to_js(rain))
  js_set(rain_mist, "source", to_js("emitter"))
  js_set(rain_mist, "resolution", to_js(8))
  js_set(rain_mist, "iterations", to_js(3))
  js_set(rain_mist, "diffusivity", to_js(0.75F))
  js_set(rain_mist, "operator", to_js("isotropic"))
  js_set(rain_mist, "centre", to_js(vec3_array(s_v(0.0F, 1.3F, -4.0F))))
  js_set(rain_mist, "halfExtent", to_js(vec3_array(s_v(6.5F, 1.5F, 7.5F))))
  js_set(rain_mist, "extinction", to_js(0.16F))
  js_set(rain_mist, "emission", to_js(0.35F))
  js_set(rain_mist, "anisotropy", to_js(0.15F))
  js_set(rain_mist, "edgeFade", to_js(0.5F))
  engine_do(state, "scatter", [to_js(rain_mist)])
  let profile : Array[JsValue] = []
  for index in 0..<=6 {
    let angle = 1.5707963F * Float::from_int(index) / 6.0F
    profile.push(to_js(js_array_from([s_sin(angle), s_cos(angle)])))
  }
  let hemisphere_spec = js_object_new()
  js_set(hemisphere_spec, "kind", to_js("lathe"))
  js_set(hemisphere_spec, "profile", to_js(js_array_from(profile)))
  js_set(hemisphere_spec, "segments", to_js(48))
  let hemisphere = js_int(
    call_engine(state, "buildMesh", [to_js(hemisphere_spec)]),
    "id",
  )
  let aura_ring = s_build_torus(state, 1.0F, 0.018F, 48, 4)
  let aura_spec = js_object_new()
  js_set(aura_spec, "kind", to_js("merge"))
  js_set(
    aura_spec,
    "parts",
    to_js(
      js_array_from([
        s_merge_part(hemisphere, Vec3F::zero(), Vec3F::one()),
        s_merge_part(aura_ring, Vec3F::zero(), Vec3F::one()),
      ]),
    ),
  )
  let aura_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(aura_spec)]),
    "id",
  )
  let aura = s_spawn_mesh(
    state,
    aura_mesh,
    s_v(-0.5F, 0.05F, -2.0F),
    s_v(0.01F, 0.01F, 0.01F),
    Vec3F::zero(),
    0x6D9FC5,
    label="FX_AuraDomain",
  )
  s_mat(state, aura, 0.0F, 0.3F, emissive=2.4F)
  engine_do(state, "opacity", [to_js(aura), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(aura), to_js("additive")])
  let domain_points : Array[JsValue] = []
  for index in 0..<64 {
    let x = (rain_hash(index, 11, 152) - 0.5F) * 8.0F
    let y = 0.8F + rain_hash(index, 12, 153) * 3.6F
    let z = (rain_hash(index, 13, 154) - 0.5F) * 8.0F
    let length = 0.22F + rain_hash(index, 14, 155) * 0.28F
    domain_points.push(to_js(js_array_from([x, y, z])))
    domain_points.push(
      to_js(js_array_from([x - 0.012F, y - length, z + 0.006F])),
    )
  }
  let domain_spec = js_object_new()
  js_set(domain_spec, "kind", to_js("lines"))
  js_set(domain_spec, "points", to_js(js_array_from(domain_points)))
  let domain_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(domain_spec)]),
    "id",
  )
  let domain_rain = s_spawn_mesh(
    state,
    domain_mesh,
    s_v(0.0F, 0.0F, -2.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0x8EAAC4,
    label="FX_AuraDomain_Rain",
  )
  s_mat(state, domain_rain, 0.0F, 0.4F, emissive=1.5F)
  engine_do(state, "opacity", [to_js(domain_rain), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(domain_rain), to_js("additive")])
  engine_do(state, "lineWidth", [to_js(domain_rain), to_js(0.75F)])
  let spear_shaft = s_build_cylinder(state, 0.028F, 0.045F, 1.5F, 6)
  let spear_tip = s_build_cylinder(state, 0.0F, 0.095F, 0.34F, 6)
  let spear_spec = js_object_new()
  js_set(spear_spec, "kind", to_js("merge"))
  js_set(
    spear_spec,
    "parts",
    to_js(
      js_array_from([
        s_merge_part(spear_shaft, Vec3F::zero(), Vec3F::one()),
        s_merge_part(spear_tip, s_v(0.0F, 0.92F, 0.0F), Vec3F::one()),
      ]),
    ),
  )
  let spear_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(spear_spec)]),
    "id",
  )
  let trail_mesh = s_build_cylinder(state, 0.05F, 0.008F, 2.6F, 5)
  let spears : Array[Int32] = []
  for index in 0..<4 {
    let x = -2.6F + Float::from_int(index) * 1.7F
    let root = rain_root(state, s_v(x, 9.0F, -9.0F), "FX_GungnirRain_\{index}")
    engine_do(state, "rotate", [
      to_js(root),
      to_js(vec3_array(s_v(2.55F, 0.0F, 0.0F))),
    ])
    let spear = rain_mesh_part(
      state,
      root,
      spear_mesh,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xB08A3C,
      "FX_GungnirRain_Spear_\{index}",
    )
    s_mat(state, spear, 0.7F, 0.24F, emissive=2.2F)
    engine_do(state, "opacity", [to_js(spear), to_js(0.95F)])
    let trail = rain_mesh_part(
      state,
      root,
      trail_mesh,
      s_v(0.0F, -2.05F, 0.0F),
      Vec3F::one(),
      Vec3F::zero(),
      0xC8A24E,
      "FX_GungnirRain_Trail_\{index}",
    )
    s_mat(state, trail, 0.0F, 0.4F, emissive=3.0F)
    engine_do(state, "opacity", [to_js(trail), to_js(0.28F)])
    engine_do(state, "opacityMode", [to_js(trail), to_js("additive")])
    spears.push(root)
  }
  let impact_mesh = s_build_sphere(state, 0.28F, 10, 7)
  let ground_impacts : Array[Int32] = []
  for index in 0..<3 {
    let x = -2.6F + Float::from_int(index) * 1.7F
    let impact = s_spawn_mesh(
      state,
      impact_mesh,
      s_v(x, 0.12F, -3.0F),
      s_v(0.001F, 0.001F, 0.001F),
      Vec3F::zero(),
      0xFFC766,
      label="FX_GungnirImpact_\{index}",
    )
    s_mat(state, impact, 0.0F, 0.22F, emissive=3.2F)
    engine_do(state, "opacity", [to_js(impact), to_js(0.0F)])
    engine_do(state, "opacityMode", [to_js(impact), to_js("additive")])
    ground_impacts.push(impact)
  }
  let blood = rain_root(state, s_v(-0.1F, 0.55F, 0.15F), "FX_BloodMist")
  engine_do(state, "parent", [to_js(blood), to_js(father)])
  let blood_mesh = s_build_sphere(state, 0.035F, 7, 5)
  let blood_part = rain_mesh_part(
    state,
    blood,
    blood_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8A0F1E,
    "FX_BloodMist_Particles",
  )
  s_mat(state, blood_part, 0.0F, 1.0F, emissive=0.08F)
  engine_do(state, "opacity", [to_js(blood_part), to_js(0.35F)])
  let blood_emitter = js_object_new()
  js_set(blood_emitter, "target", to_js(blood_part))
  js_set(blood_emitter, "count", to_js(256))
  js_set(blood_emitter, "speed", to_js(1.4F))
  js_set(blood_emitter, "spread", to_js(1.25F))
  js_set(blood_emitter, "tilt", to_js(0.25F))
  js_set(blood_emitter, "gravity", to_js(0.55F))
  js_set(blood_emitter, "life", to_js(260))
  js_set(blood_emitter, "period", to_js(2880))
  js_set(blood_emitter, "burst", to_js(20))
  js_set(blood_emitter, "phase", to_js(2440))
  js_set(blood_emitter, "seed", to_js(2440))
  js_set(blood_emitter, "floor", to_js(-0.25F))
  js_set(blood_emitter, "stretch", to_js(0.15F))
  engine_do(state, "emitter", [to_js(blood_emitter)])
  let blood_field = js_object_new()
  js_set(blood_field, "target", to_js(blood_part))
  js_set(blood_field, "source", to_js("emitter"))
  js_set(blood_field, "resolution", to_js(12))
  js_set(blood_field, "iterations", to_js(6))
  js_set(blood_field, "diffusivity", to_js(0.7F))
  js_set(blood_field, "operator", to_js("anisotropic"))
  js_set(blood_field, "centre", to_js(vec3_array(s_v(-0.9F, 0.8F, -3.7F))))
  js_set(blood_field, "halfExtent", to_js(vec3_array(s_v(1.35F, 1.05F, 1.25F))))
  js_set(blood_field, "extinction", to_js(1.35F))
  js_set(blood_field, "emission", to_js(0.22F))
  js_set(blood_field, "anisotropy", to_js(0.2F))
  js_set(blood_field, "lightSteps", to_js(3))
  js_set(blood_field, "edgeFade", to_js(0.35F))
  js_set(blood_field, "scatterOctaves", to_js(2))
  js_set(blood_field, "powder", to_js(0.1F))
  js_set(blood_field, "ambientGradient", to_js(0.35F))
  engine_do(state, "scatter", [to_js(blood_field)])
  let smoke_mesh = s_build_sphere(state, 0.16F, 7, 5)
  let smoke_positions : Array[Vec3F] = [
    s_v(-2.6F, 0.75F, -3.6F),
    s_v(0.0F, 0.85F, -4.2F),
    s_v(2.6F, 0.75F, -3.6F),
    s_v(0.0F, 0.70F, -1.8F),
  ]
  for index in 0..<smoke_positions.length() {
    let smoke = s_spawn_mesh(
      state,
      smoke_mesh,
      smoke_positions[index],
      Vec3F::one(),
      Vec3F::zero(),
      0x334155,
      label="FX_ShadowSmoke_\{index}",
    )
    s_mat(state, smoke, 0.0F, 1.0F, emissive=0.0F)
    engine_do(state, "opacity", [to_js(smoke), to_js(0.32F)])
    rain_fx_emitter(
      state,
      smoke,
      64,
      1.1F,
      2.4F,
      3.1415927F,
      0.08F,
      140,
      RAIN_LOOP,
      64,
      1860,
      1900 + index,
      0.0F,
      0.35F,
    )
  }
  let wheel_spray = s_spawn_mesh(
    state,
    s_build_sphere(state, 0.04F, 7, 5),
    s_v(0.0F, 0.22F, 2.75F),
    Vec3F::one(),
    Vec3F::zero(),
    0xA9D4EA,
    label="FX_CarWheelSpray",
  )
  engine_do(state, "parent", [to_js(wheel_spray), to_js(car)])
  s_mat(state, wheel_spray, 0.0F, 0.55F, emissive=0.15F)
  engine_do(state, "opacity", [to_js(wheel_spray), to_js(0.20F)])
  rain_fx_emitter(
    state,
    wheel_spray,
    96,
    2.2F,
    0.9F,
    1.3F,
    4.0F,
    90,
    RAIN_LOOP,
    96,
    2700,
    2700,
    0.02F,
    0.65F,
  )
  let ripple = fn(x : Float, z : Float) -> Float {
    s_sin(x * 2.7F + z * 1.3F) * 0.035F + s_sin(x * 5.1F - z * 2.2F) * 0.012F
  }
  let water_wall_mesh = s_upload_mesh_cached(state, "rain-fx-water-wall", fn() {
    let columns = 40
    let rows = 12
    let width = 10.0F
    let depth = 2.8F
    let eps = 0.04F
    let vertices : Array[Float] = []
    for row in 0..<rows {
      let v = Float::from_int(row) / Float::from_int(rows - 1)
      let z = (v - 0.5F) * depth
      for column in 0..<columns {
        let u = Float::from_int(column) / Float::from_int(columns - 1)
        let x = (u - 0.5F) * width
        let hx = (ripple(x + eps, z) - ripple(x - eps, z)) / (2.0F * eps)
        let hz = (ripple(x, z + eps) - ripple(x, z - eps)) / (2.0F * eps)
        let normal = vector_normalize(s_v(-hx, 1.0F, -hz))
        vertices.push(x)
        vertices.push(ripple(x, z))
        vertices.push(z)
        vertices.push(normal.x)
        vertices.push(normal.y)
        vertices.push(normal.z)
        vertices.push(u)
        vertices.push(v)
      }
    }
    let indices : Array[Int32] = []
    for row in 0..<(rows - 1) {
      for column in 0..<(columns - 1) {
        let a = row * columns + column
        let b = a + 1
        let d = a + columns
        let e = d + 1
        indices.push(a)
        indices.push(d)
        indices.push(b)
        indices.push(b)
        indices.push(d)
        indices.push(e)
      }
    }
    (vertices, indices)
  })
  let water_wall = s_spawn_mesh(
    state,
    water_wall_mesh,
    s_v(0.0F, 1.4F, -6.0F),
    Vec3F::one(),
    s_v(1.5707963F, 0.0F, 0.0F),
    0xBFE6F2,
    label="FX_WaterWall",
  )
  // the curtain is lit from behind by the street: its own streaks glow, or at night it reads
  // as a pane of dark glass across the road
  s_mat(state, water_wall, 0.05F, 0.1F, emissive=0.70F, clearcoat=1.0F)
  engine_do(state, "texture", [
    to_js(water_wall),
    to_js(rain_fx_water_texture(state)),
  ])
  engine_do(state, "emissiveTexture", [
    to_js(water_wall),
    to_js(rain_fx_water_texture(state)),
  ])
  engine_do(state, "opacity", [to_js(water_wall), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(water_wall), to_js("auto")])
  engine_do(state, "specular", [to_js(water_wall), to_js(0.7F)])
  let normal_key = "rain-fx-water-normal"
  let cached_normal = js_get(to_js(state.texture_cache), normal_key)
  let water_normal = if js_is_undefined(cached_normal) ||
    js_is_null(cached_normal) {
    let normal_spec = js_object_new()
    js_set(normal_spec, "kind", to_js("waterNormal"))
    js_set(normal_spec, "width", to_js(128))
    js_set(normal_spec, "height", to_js(128))
    js_set(normal_spec, "seed", to_js(156))
    js_set(normal_spec, "tileUnits", to_js(3.0F))
    js_set(normal_spec, "strength", to_js(0.16F))
    let id = js_int(
      call_engine(state, "uploadProceduralTexture", [to_js(normal_spec)]),
      "id",
    )
    js_set(state.texture_cache, normal_key, to_js(id))
    id
  } else {
    from_js(cached_normal)
  }
  engine_do(state, "normalTexture", [to_js(water_wall), to_js(water_normal)])
  s_uv(state, water_wall, 1.0F, 1.0F, 0.0F, 0.0F)
  let water_impact = s_spawn_mesh(
    state,
    s_build_sphere(state, 0.32F, 12, 8),
    s_v(1.2F, 1.4F, -6.0F),
    s_v(0.001F, 0.001F, 0.001F),
    Vec3F::zero(),
    0xFFD27A,
    label="FX_WaterWall_Impact",
  )
  s_mat(state, water_impact, 0.0F, 0.2F, emissive=3.5F)
  engine_do(state, "opacity", [to_js(water_impact), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(water_impact), to_js("additive")])
  let shard_mesh = s_build_cylinder(state, 0.0F, 0.5F, 1.0F, 3)
  let fragments : Array[Int32] = []
  for index in 0..<8 {
    let x = -3.5F + Float::from_int(index)
    let fragment = s_spawn_mesh(
      state,
      shard_mesh,
      s_v(x, 0.0F, 0.0F),
      s_v(0.16F, 0.42F, 0.07F),
      s_v(
        0.2F + Float::from_int(index) * 0.17F,
        Float::from_int(index) * 0.7F,
        0.15F,
      ),
      0x9DD8ED,
      label="FX_WaterWall_Fragment_\{index}",
    )
    s_mat(state, fragment, 0.1F, 0.08F, emissive=0.45F)
    engine_do(state, "opacity", [to_js(fragment), to_js(0.0F)])
    engine_do(state, "opacityMode", [to_js(fragment), to_js("auto")])
    fragments.push(fragment)
  }
  RainFxRig::{
    rain,
    rain_lines,
    aura,
    domain_rain,
    spears,
    blood,
    water_wall,
    water_impact,
    ground_impacts,
    fragments,
  }
}
