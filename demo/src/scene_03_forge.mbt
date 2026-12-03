///|
fn forge_build_vessel(state : AppState) -> Int32 {
  let profile = js_array_from([
    s_pt2(0.0F, 0.0F),
    s_pt2(0.42F, 0.0F),
    s_pt2(0.46F, 0.12F),
    s_pt2(0.32F, 0.28F),
    s_pt2(0.62F, 0.72F),
    s_pt2(0.66F, 1.05F),
    s_pt2(0.42F, 1.38F),
    s_pt2(0.28F, 1.56F),
    s_pt2(0.36F, 1.72F),
    s_pt2(0.24F, 1.74F),
    s_pt2(0.2F, 1.48F),
    s_pt2(0.0F, 0.14F),
  ])
  let spec = js_object_new()
  js_set(spec, "kind", to_js("lathe"))
  js_set(spec, "profile", to_js(profile))
  js_set(spec, "segments", to_js(28))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn forge_build_arch_tube(state : AppState) -> Int32 {
  let path = js_array_from([
    s_pt3(-1.35F, 0.0F, 0.0F),
    s_pt3(-1.35F, 1.95F, 0.0F),
    s_pt3(-0.6F, 2.38F, 0.0F),
    s_pt3(0.6F, 2.38F, 0.0F),
    s_pt3(1.35F, 1.95F, 0.0F),
    s_pt3(1.35F, 0.0F, 0.0F),
  ])
  let spec = js_object_new()
  js_set(spec, "kind", to_js("tube"))
  js_set(spec, "path", to_js(path))
  js_set(spec, "radius", to_js(0.11F))
  js_set(spec, "segments", to_js(14))
  js_set(spec, "subdivide", to_js(3))
  js_set(spec, "miter", to_js(true))
  js_set(spec, "closed", to_js(false))
  js_set(spec, "caps", to_js(true))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn forge_sdf_sphere(radius : Float, pos : Vec3F) -> JsValue {
  let obj = js_object_new()
  js_set(obj, "op", to_js("sphere"))
  js_set(obj, "radius", to_js(radius))
  js_set(obj, "position", to_js(vec3_array(pos)))
  to_js(obj)
}

///|
fn forge_build_sdf_core(state : AppState) -> Int32 {
  let box_op = js_object_new()
  js_set(box_op, "op", to_js("box"))
  js_set(box_op, "halfX", to_js(0.54F))
  js_set(box_op, "halfY", to_js(0.54F))
  js_set(box_op, "halfZ", to_js(0.54F))
  let smooth_op = js_object_new()
  js_set(smooth_op, "op", to_js("smoothUnion"))
  js_set(smooth_op, "k", to_js(0.16F))
  let program = js_array_from([
    forge_sdf_sphere(0.72F, Vec3F::zero()),
    to_js(box_op),
    to_js(smooth_op),
    forge_sdf_sphere(0.42F, Vec3F::{ x: 0.0F, y: 0.0F, z: 0.68F, }),
    to_js("subtract"),
    forge_sdf_sphere(0.42F, Vec3F::{ x: 0.0F, y: 0.0F, z: -0.68F, }),
    to_js("subtract"),
    forge_sdf_sphere(0.42F, Vec3F::{ x: 0.68F, y: 0.0F, z: 0.0F, }),
    to_js("subtract"),
    forge_sdf_sphere(0.42F, Vec3F::{ x: -0.68F, y: 0.0F, z: 0.0F, }),
    to_js("subtract"),
  ])
  let bounds = js_array_from([
    s_pt3(-1.15F, -1.15F, -1.15F),
    s_pt3(1.15F, 1.15F, 1.15F),
  ])
  let spec = js_object_new()
  js_set(spec, "kind", to_js("sdf"))
  js_set(spec, "resolution", to_js(24))
  js_set(spec, "bounds", to_js(bounds))
  js_set(spec, "program", to_js(program))
  let id = js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
  let bake = js_object_new()
  js_set(bake, "ao", to_js(true))
  js_set(bake, "curvature", to_js(true))
  js_set(bake, "rays", to_js(16))
  js_set(bake, "seed", to_js(7))
  ignore(call_engine(state, "bakeMesh", [to_js(id), to_js(bake)]))
  id
}

///|
fn forge_build_star_base(state : AppState) -> Int32 {
  let pts : Array[JsValue] = []
  for i in 0..<12 {
    let angle = Float::from_int(i) * 6.2831853F / 12.0F
    let r = if i % 2 == 0 { 0.88F } else { 0.62F }
    pts.push(s_pt2(s_cos(angle) * r, s_sin(angle) * r))
  }
  let spec = js_object_new()
  js_set(spec, "kind", to_js("extrude"))
  js_set(spec, "height", to_js(0.24F))
  js_set(spec, "polygon", to_js(js_array_from(pts)))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn forge_relief_height_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "forge-relief-height",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let pixels : Array[Int32] = []
      for y in 0..<128 {
        let v = Float::from_int(y) / 128.0F
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let n1 = @core.tile_noise_smooth(u, v, 5, 5, 19)
          let n2 = @core.tile_noise_smooth(u, v, 11, 11, 47)
          let groove = s_sin(u * 6.2831853F * 4.0F) *
            s_sin(v * 6.2831853F * 4.0F)
          let h = (0.5F + 0.25F * groove + 0.18F * n1 + 0.08F * n2).clamp(
            min=0.0F,
            max=1.0F,
          )
          let b = s_clamp_byte(h)
          pixels.push(b)
          pixels.push(b)
          pixels.push(b)
          pixels.push(255)
        }
      }
      pixels
    },
  )
}

///|
fn forge_paint_vessel(state : AppState, vessel_mesh : Int32) -> (Int32, Int32) {
  let bake = js_object_new()
  js_set(bake, "ao", to_js(true))
  js_set(bake, "curvature", to_js(true))
  js_set(bake, "rays", to_js(16))
  js_set(bake, "seed", to_js(11))
  ignore(call_engine(state, "bakeMesh", [to_js(vessel_mesh), to_js(bake)]))
  let ao_cfg = js_object_new()
  js_set(ao_cfg, "meshId", to_js(vessel_mesh))
  js_set(ao_cfg, "channel", to_js("ao"))
  js_set(ao_cfg, "resolution", to_js(128))
  let ao_tex = js_int(call_engine(state, "paint", [to_js(ao_cfg)]), "id")
  let seed1 = js_object_new()
  js_set(seed1, "u", to_js(0.25F))
  js_set(seed1, "v", to_js(0.18F))
  js_set(seed1, "color", to_js(0xA64B32))
  let seed2 = js_object_new()
  js_set(seed2, "u", to_js(0.5F))
  js_set(seed2, "v", to_js(0.52F))
  js_set(seed2, "color", to_js(0xD89A68))
  let seed3 = js_object_new()
  js_set(seed3, "u", to_js(0.75F))
  js_set(seed3, "v", to_js(0.86F))
  js_set(seed3, "color", to_js(0xECE4D5))
  let col_cfg = js_object_new()
  js_set(col_cfg, "meshId", to_js(vessel_mesh))
  js_set(col_cfg, "channel", to_js("color"))
  js_set(col_cfg, "resolution", to_js(128))
  js_set(col_cfg, "iterations", to_js(10))
  js_set(col_cfg, "diffusivity", to_js(0.85F))
  js_set(col_cfg, "edge", to_js(0.18F))
  js_set(col_cfg, "seeds", to_js(js_array_from([seed1, seed2, seed3])))
  let col_tex = js_int(call_engine(state, "paint", [to_js(col_cfg)]), "id")
  (col_tex, ao_tex)
}

///|
fn build_scene_03_forge(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(103)])
  let wood_tex = s_proc_tex(state, "wood", 256, 256, 17)
  let wood_norm = s_proc_tex(state, "woodNormal", 256, 256, 17)
  let relief_height = forge_relief_height_texture(state)
  let bench_plane = s_build_plane(state, 10.0F, 6.8F)
  let relief_plane = s_build_plane(state, 2.2F, 2.2F)
  let vessel_mesh = forge_build_vessel(state)
  let (vessel_col, vessel_ao) = forge_paint_vessel(state, vessel_mesh)
  let arch_mesh = forge_build_arch_tube(state)
  let sdf_mesh = forge_build_sdf_core(state)
  let star_mesh = forge_build_star_base(state)
  let bench = s_spawn_mesh(
    state,
    bench_plane,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xD2C4B0,
    label="oak-workbench",
  )
  s_mat(state, bench, 0.0F, 0.42F, clearcoat=0.25F)
  engine_do(state, "texture", [to_js(bench), to_js(wood_tex)])
  engine_do(state, "normalTexture", [to_js(bench), to_js(wood_norm)])
  s_uv(state, bench, 2.4F, 1.8F, 0.0F, 0.0F)
  let wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 2.8F, z: -3.4F, },
    Vec3F::{ x: 6.0F, y: 3.0F, z: 0.2F, },
    Vec3F::zero(),
    0x1C2029,
    label="forge-wall",
  )
  s_mat(state, wall, 0.0F, 0.9F)
  let vessel = s_spawn_mesh(
    state,
    vessel_mesh,
    Vec3F::{ x: -2.05F, y: 0.0F, z: 0.25F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="lathe-painted-vessel",
  )
  s_mat(state, vessel, 0.0F, 0.34F, clearcoat=0.45F)
  engine_do(state, "texture", [to_js(vessel), to_js(vessel_col)])
  engine_do(state, "aoTexture", [to_js(vessel), to_js(vessel_ao)])
  let arch = s_spawn_mesh(
    state,
    arch_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -0.4F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xD6A65C,
    label="miter-tube-arch",
  )
  s_mat(state, arch, 0.92F, 0.22F)
  let star = s_spawn_mesh(
    state,
    star_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -0.2F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x2B3342,
    label="extrude-star-plinth",
  )
  s_mat(state, star, 0.2F, 0.52F)
  let sdf_core = s_spawn_mesh(
    state,
    sdf_mesh,
    Vec3F::{ x: 0.0F, y: 1.15F, z: -0.2F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xC8D8EC,
    label="sdf-boolean-core",
  )
  s_mat(state, sdf_core, 0.82F, 0.26F, clearcoat=0.35F)
  let relief = s_spawn_mesh(
    state,
    relief_plane,
    Vec3F::{ x: 2.15F, y: 0.98F, z: 0.25F, },
    Vec3F::one(),
    Vec3F::{ x: 1.32F, y: -0.28F, z: 0.0F, },
    0x9DA8BA,
    label="parallax-height-relief",
  )
  s_mat(state, relief, 0.15F, 0.48F)
  engine_do(state, "heightTexture", [to_js(relief), to_js(relief_height)])
  engine_do(state, "heightScale", [to_js(relief), to_js(0.16F)])
  s_track_keys(state, 1, sdf_core, "rotation", "loop", "linear", 240, [
    s_key4(0.0F, 0.2F, 0.0F, 0.0F),
    s_key4(120.0F, 0.2F, 3.14159F, 0.0F),
    s_key4(240.0F, 0.2F, 6.28318F, 0.0F),
  ])
  s_track_keys(state, 2, vessel, "rotation", "loop", "linear", 240, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(240.0F, 0.0F, 6.28318F, 0.0F),
  ])
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: 2.8F, y: 3.0F, z: 1.8F, },
      0.09F,
      0xFFCA88,
      1.15F,
      "workshop-lamp",
    ),
  )
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 0.2F, y: 2.45F, z: 5.4F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 1.0F, z: -0.1F, })),
    to_js(1.55F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -4.8F, y: 6.5F, z: 4.5F, })),
    to_js(0xFFF0D4),
  ])
  s_env(
    state,
    exposure=1.0F,
    ambient_color=0x7B92BA,
    ambient_intensity=0.82F,
    ambient_model="sky",
    shadow_softness=0.85F,
    ao_strength=0.42F,
    ao_radius=0.5F,
    bloom_strength=0.18F,
    bloom_threshold=1.3F,
    lamp_shadows=0.85F,
  )
}
