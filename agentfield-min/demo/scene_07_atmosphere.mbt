///|
fn atmo_build_wing(state : AppState) -> Int32 {
  let outline = js_array_from([
    s_pt2(0.0F, 0.0F),
    s_pt2(4.6F, -2.05F),
    s_pt2(4.75F, -2.42F),
    s_pt2(0.0F, -1.55F),
  ])
  let wing_spec = js_object_new()
  js_set(wing_spec, "kind", to_js("extrude"))
  js_set(wing_spec, "height", to_js(0.11F))
  js_set(wing_spec, "polygon", to_js(outline))
  let wing_id = js_int(
    call_engine(state, "buildMesh", [to_js(wing_spec)]),
    "id",
  )
  let tip_outline = js_array_from([
    s_pt2(0.0F, 0.0F),
    s_pt2(0.62F, -0.35F),
    s_pt2(0.48F, -0.58F),
    s_pt2(0.0F, -0.38F),
  ])
  let tip_spec = js_object_new()
  js_set(tip_spec, "kind", to_js("extrude"))
  js_set(tip_spec, "height", to_js(0.05F))
  js_set(tip_spec, "polygon", to_js(tip_outline))
  let tip_id = js_int(call_engine(state, "buildMesh", [to_js(tip_spec)]), "id")
  let parts : Array[JsObject] = [
    s_merge_part(wing_id, Vec3F::zero(), Vec3F::one()),
    s_merge_part(
      tip_id,
      Vec3F::{ x: 4.55F, y: 0.06F, z: -2.05F, },
      Vec3F::one(),
      rot=Vec3F::{ x: 0.0F, y: 0.0F, z: 1.18F, },
    ),
  ]
  let merge_spec = js_object_new()
  js_set(merge_spec, "kind", to_js("merge"))
  js_set(merge_spec, "parts", to_js(js_array_from(parts)))
  js_int(call_engine(state, "buildMesh", [to_js(merge_spec)]), "id")
}

///|
fn atmo_build_window_frame(
  state : AppState,
  hx : Float,
  hy : Float,
  radius : Float,
) -> Int32 {
  let path_items : Array[JsValue] = []
  let corners = [
    (hx - radius, hy - radius, 0.0F),
    (-(hx - radius), hy - radius, 1.5707963F),
    (-(hx - radius), -(hy - radius), 3.1415927F),
    (hx - radius, -(hy - radius), 4.712389F),
  ]
  for corner in corners {
    for step in 0..<7 {
      let angle = corner.2 + Float::from_int(step) * 0.2617994F
      let px = corner.0 + s_cos(angle) * radius
      let py = corner.1 + s_sin(angle) * radius
      path_items.push(s_pt3(px, py, 0.0F))
    }
  }
  let spec = js_object_new()
  js_set(spec, "kind", to_js("tube"))
  js_set(spec, "path", to_js(js_array_from(path_items)))
  js_set(spec, "radius", to_js(0.05F))
  js_set(spec, "segments", to_js(10))
  js_set(spec, "closed", to_js(true))
  js_set(spec, "caps", to_js(false))
  js_set(spec, "subdivide", to_js(2))
  js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
}

///|
fn atmo_window_pos(
  cam : Vec3F,
  pitch : Float,
  distance : Float,
  lx : Float,
  ly : Float,
) -> Vec3F {
  let forward = Vec3F::{ x: 0.0F, y: -s_sin(pitch), z: -s_cos(pitch), }
  let up = Vec3F::{ x: 0.0F, y: s_cos(pitch), z: -s_sin(pitch), }
  Vec3F::{
    x: cam.x + forward.x * distance + lx,
    y: cam.y + forward.y * distance + up.y * ly,
    z: cam.z + forward.z * distance + up.z * ly,
  }
}

///|
fn build_scene_07_atmosphere(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(107)])
  let pitch = 0.065F
  let cam = Vec3F::{ x: 0.0F, y: 3.0F, z: 11.2F, }
  let wing_mesh = atmo_build_wing(state)
  let box_mesh = s_build_box(state, 1.0F, 1.0F, 1.0F)
  let sea_id = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 0.0F, y: 0.5F, z: -2.0F, },
    Vec3F::{ x: 0.02F, y: 0.02F, z: 0.02F, },
    Vec3F::zero(),
    0xFAFBFD,
    label="volumetric-cloud-sea",
  )
  engine_do(state, "opacity", [to_js(sea_id), to_js(0.0F)])
  let field = js_object_new()
  js_set(field, "target", to_js(sea_id))
  js_set(field, "source", to_js("noise"))
  js_set(field, "octaves", to_js(5))
  js_set(field, "frequency", to_js(0.0625F))
  js_set(field, "seed", to_js(23))
  js_set(field, "coverage", to_js(0.72F))
  js_set(field, "detail", to_js(0.42F))
  js_set(field, "warp", to_js(0.06F))
  js_set(field, "baseFeather", to_js(0.16F))
  js_set(field, "density", to_js(1.9F))
  js_set(
    field,
    "centre",
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.5F, z: -2.0F, })),
  )
  js_set(
    field,
    "halfExtent",
    to_js(vec3_array(Vec3F::{ x: 15.9F, y: 1.55F, z: 13.9F, })),
  )
  js_set(field, "extinction", to_js(1.6F))
  js_set(field, "emission", to_js(1.05F))
  js_set(field, "anisotropy", to_js(0.62F))
  js_set(field, "lightSteps", to_js(6))
  js_set(field, "edgeFade", to_js(0.14F))
  js_set(field, "scatterOctaves", to_js(4))
  js_set(field, "powder", to_js(0.35F))
  js_set(field, "ambientGradient", to_js(0.75F))
  engine_do(state, "scatter", [to_js(field)])
  let wing_id = s_spawn_mesh(
    state,
    wing_mesh,
    Vec3F::{ x: 0.65F, y: 2.08F, z: 8.1F, },
    Vec3F::one(),
    Vec3F::{ x: 0.36F, y: -0.22F, z: 0.05F, },
    0xF2F5F9,
    label="aircraft-wing",
  )
  s_mat(state, wing_id, 0.0F, 0.42F, emissive=0.16F, clearcoat=0.35F)
  engine_do(state, "specular", [to_js(wing_id), to_js(0.55F)])
  let strobe = s_spawn(
    state,
    "orb",
    Vec3F::{ x: 5.22F, y: 2.64F, z: 5.65F, },
    Vec3F::{ x: 0.055F, y: 0.055F, z: 0.055F, },
    Vec3F::zero(),
    0x66FF88,
    label="wingtip-strobe",
  )
  s_mat(state, strobe, 0.0F, 0.2F, emissive=3.5F)
  let hx = 1.02F
  let hy = 0.63F
  let wrot = Vec3F::{ x: -pitch, y: 0.0F, z: 0.0F, }
  let wall_specs = [
    (0.0F, hy + 0.75F, Vec3F::{ x: 2.6F, y: 1.5F, z: 0.03F, }, "cabin-top"),
    (
      0.0F,
      -(hy + 0.75F),
      Vec3F::{ x: 2.6F, y: 1.5F, z: 0.03F, },
      "cabin-bottom",
    ),
    (
      -(hx + 0.75F),
      0.0F,
      Vec3F::{ x: 1.5F, y: hy + 0.02F, z: 0.03F, },
      "cabin-left",
    ),
    (
      hx + 0.75F,
      0.0F,
      Vec3F::{ x: 1.5F, y: hy + 0.02F, z: 0.03F, },
      "cabin-right",
    ),
  ]
  for ws in wall_specs {
    let wid = s_spawn_mesh(
      state,
      box_mesh,
      atmo_window_pos(cam, pitch, 1.08F, ws.0, ws.1),
      ws.2,
      wrot,
      0x25282E,
      label=ws.3,
    )
    s_mat(state, wid, 0.0F, 0.78F)
  }
  let frame_mesh = atmo_build_window_frame(state, hx, hy, 0.36F)
  let frame_id = s_spawn_mesh(
    state,
    frame_mesh,
    atmo_window_pos(cam, pitch, 1.0F, 0.0F, 0.0F),
    Vec3F::one(),
    wrot,
    0x3A3E46,
    label="window-frame",
  )
  s_mat(state, frame_id, 0.0F, 0.45F)
  s_track_keys(state, 1, 0, "lightPosition", "pingpong", "smooth", 240, [
    s_key4(0.0F, -9.2F, 3.1F, -14.0F),
    s_key4(60.0F, -5.0F, 6.8F, -12.2F),
    s_key4(120.0F, -1.5F, 12.2F, -8.5F),
    s_key4(180.0F, 4.5F, 6.4F, -12.2F),
    s_key4(240.0F, 8.8F, 2.8F, -14.2F),
  ])
  s_track_keys(state, 2, 0, "lightColor", "pingpong", "smooth", 240, [
    s_key4(0.0F, 1.0F, 0.7F, 0.42F),
    s_key4(60.0F, 1.0F, 0.86F, 0.68F),
    s_key4(120.0F, 1.0F, 0.97F, 0.92F),
    s_key4(180.0F, 1.0F, 0.82F, 0.62F),
    s_key4(240.0F, 1.0F, 0.6F, 0.32F),
  ])
  s_track_keys(state, 3, 0, "ambientColor", "pingpong", "smooth", 240, [
    s_key4(0.0F, 0.4F, 0.45F, 0.72F),
    s_key4(60.0F, 0.54F, 0.64F, 0.94F),
    s_key4(120.0F, 0.54F, 0.68F, 1.0F),
    s_key4(180.0F, 0.52F, 0.6F, 0.9F),
    s_key4(240.0F, 0.36F, 0.39F, 0.64F),
  ])
  s_track_keys(state, 4, sea_id, "uvOffset", "loop", "linear", 240, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(240.0F, 0.0F, 1.0F, 0.0F),
  ])
  s_track_noise(
    state,
    5,
    wing_id,
    "rotation",
    240,
    Vec3F::zero(),
    Vec3F::{ x: 0.008F, y: 0.0F, z: 0.014F, },
    1.5F,
    2,
    19,
    relative=true,
  )
  s_track_keys(state, 6, strobe, "emissive", "loop", "linear", 60, [
    s_key4(0.0F, 0.6F, 0.0F, 0.0F),
    s_key4(5.0F, 3.8F, 0.0F, 0.0F),
    s_key4(12.0F, 0.6F, 0.0F, 0.0F),
    s_key4(60.0F, 0.6F, 0.0F, 0.0F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(cam)),
    to_js(
      vec3_array(Vec3F::{
        x: 0.0F,
        y: cam.y - s_sin(pitch) * 16.0F,
        z: cam.z - s_cos(pitch) * 16.0F,
      }),
    ),
    to_js(1.48F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -9.2F, y: 3.1F, z: -14.0F, })),
    to_js(0xFF9040),
  ])
  s_env(
    state,
    exposure=0.92F,
    ambient_color=0x5278C4,
    ambient_intensity=0.96F,
    ambient_model="sky",
    sky_background=1.0F,
    shadow_softness=1.0F,
    ao_strength=0.3F,
    ao_radius=0.5F,
    bloom_strength=0.22F,
    bloom_threshold=1.25F,
    haze=0.78F,
    haze_distance=13.0F,
  )
}
