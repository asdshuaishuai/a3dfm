///|
fn blackhole_tour(phase : Float) -> Vec3F {
  let turn = 6.2831853F * phase
  let distance = 7.4F + 1.5F * s_cos(turn + 0.9F)
  let lift = s_sin(3.1415927F * phase)
  let inclination = 0.12F + 0.78F * lift * lift
  Vec3F::{
    x: distance * s_cos(inclination) * s_sin(turn),
    y: distance * s_sin(inclination),
    z: distance * s_cos(inclination) * s_cos(turn),
  }
}

///|
// a ring of thin posts that only emit, standing round the structure in the
// plane of its disk and well outside it. The camera's tour carries each across
// the axis behind the structure, where the structure bends it into arcs round
// the shadow; in front of the structure it is drawn straight, over the disk
fn blackhole_posts(state : AppState, count : Int32, radius : Float) -> Unit {
  let colours : Array[Int32] = [0xffb347, 0x8fd8ff, 0xfff0d0, 0xff9a76]
  let still = Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  for index in 0..<count {
    let turn = 6.2831853F * Float::from_int(index) / Float::from_int(count)
    let half = if index % 2 == 0 { 1.9F } else { 1.3F }
    let post = s_spawn(
      state,
      "cube",
      Vec3F::{ x: radius * s_cos(turn), y: 0.0F, z: radius * s_sin(turn), },
      Vec3F::{ x: 0.08F, y: half, z: 0.08F, },
      still,
      colours[index % colours.length()],
    )
    s_mat(state, post, 0.0F, 0.5F, emissive=2.5F)
  }
}

///|
fn build_scene_12_blackhole(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(112)])
  let unit = Vec3F::{ x: 0.1F, y: 0.1F, z: 0.1F, }
  let still = Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  // the carrier is a pose, not a body: it says where the structure is centred
  // and, by its rotation, which way the matter turns
  let body = s_spawn(
    state,
    "orb",
    still,
    unit,
    still,
    0x000000,
    label="史瓦西时空",
  )
  engine_do(state, "opacityMode", [to_js(body), to_js("hidden")])
  let structure = js_object_new()
  js_set(structure, "target", to_js(body))
  js_set(structure, "radius", to_js(0.5F))
  js_set(structure, "extent", to_js(16.0F))
  engine_do(state, "spaceTime", [to_js(structure)])
  let matter = js_object_new()
  js_set(matter, "target", to_js(body))
  js_set(matter, "kind", to_js("accretionDisk"))
  js_set(matter, "inner", to_js(3.0F))
  js_set(matter, "outer", to_js(9.0F))
  js_set(matter, "temperature", to_js(5600.0F))
  js_set(matter, "brightness", to_js(0.6F))
  js_set(matter, "timeScale", to_js(1.0F))
  js_set(matter, "loop", to_js(2160.0F))
  js_set(matter, "turbulence", to_js(1.0F))
  engine_do(state, "celestial", [to_js(matter)])
  blackhole_posts(state, 14, 10.0F)
  let start = blackhole_tour(0.0F)
  engine_do(state, "cameraFocal", [
    to_js(s_pt3(start.x, start.y, start.z)),
    to_js(s_pt3(0.0F, 0.0F, 0.0F)),
    to_js(2.2F),
  ])
  engine_do(state, "light", [to_js(s_pt3(0.0F, 12.0F, 0.0F)), to_js(0x000000)])
  // the stars are the scene's own sky: the structure bends them, it does not own them
  s_env(
    state,
    exposure=1.0F,
    ambient_color=0x000000,
    ambient_intensity=0.0F,
    ambient_model="hemisphere",
    sky_strength=0.0F,
    sky_background=0.0F,
    star_field=1.0F,
    shadow_softness=0.0F,
    ssr_strength=0.0F,
    ao_strength=0.0F,
    bloom_strength=0.32F,
    bloom_threshold=0.9F,
    grade_contrast=1.04F,
    grade_vignette=0.16F,
  )
  let keys : Array[JsValue] = []
  for step in 0..<=60 {
    let point = blackhole_tour(Float::from_int(step) / 60.0F)
    keys.push(s_key4(Float::from_int(step * 36), point.x, point.y, point.z))
  }
  s_track_keys(state, 1, 0, "cameraPosition", "loop", "linear", 2160, keys)
}
