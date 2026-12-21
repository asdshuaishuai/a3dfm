///|
const RAIN_LOOP : Int32 = 2880

///|
priv struct RainFatherRig {
  root : Int32
  mesh : Int32
  pelvis : Int32
  chest : Int32
  head : Int32
  sword : Int32
  thrown_sword : Int32
  trails : Array[Int32]
}

///|
priv struct RainOdinRig {
  root : Int32
  horse : Int32
  legs : Array[Int32]
  spear : Int32
}

///|
priv struct RainFxRig {
  rain : Int32
  rain_lines : Int32
  aura : Int32
  domain_rain : Int32
  spears : Array[Int32]
  blood : Int32
  water_wall : Int32
  water_impact : Int32
  ground_impacts : Array[Int32]
  fragments : Array[Int32]
}

///|
priv struct RainSceneRig {
  car : Int32
  son : Int32
  father : RainFatherRig
  odin : RainOdinRig
  case : Int32
  case_glow : Int32
  shadows : Array[RainShadowRig]
  traffic : Array[Int32]
  fx : RainFxRig
  road_y : Float
}

///|
fn rain_root(state : AppState, pos : Vec3F, label : String) -> Int32 {
  let root = s_spawn(
    state,
    "cube",
    pos,
    Vec3F::one(),
    Vec3F::zero(),
    0x000000,
    label~,
  )
  engine_do(state, "opacityMode", [to_js(root), to_js("hidden")])
  root
}

///|
fn rain_part(
  state : AppState,
  parent : Int32,
  shape : String,
  pos : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  color : Int32,
  label : String,
) -> Int32 {
  let id = s_spawn(state, shape, pos, scale, rot, color, label~)
  engine_do(state, "parent", [to_js(id), to_js(parent)])
  id
}

///|
fn rain_mesh_part(
  state : AppState,
  parent : Int32,
  mesh : Int32,
  pos : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  color : Int32,
  label : String,
) -> Int32 {
  let id = s_spawn_mesh(state, mesh, pos, scale, rot, color, label~)
  engine_do(state, "parent", [to_js(id), to_js(parent)])
  id
}

///|
// a byte out of a value on the 0..255 scale, as the chapter's texture writers count them
// (s_clamp_byte takes a 0..1 share and scales it: until 2026-12-22 these writers gave it
// bytes, so every map they wrote came out white)
fn rain_byte(v : Float) -> Int32 {
  let n = (v + 0.5F).to_int()
  if n < 0 {
    0
  } else if n > 255 {
    255
  } else {
    n
  }
}

///|
fn rain_hash(a : Int32, b : Int32, seed : Int32) -> Float {
  let n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0x7FFFFFFF
  Float::from_int(n % 10007) / 10007.0F
}

///|
fn rain_lines_mesh(state : AppState, key : String, seed : Int32) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let points : Array[JsValue] = []
  for index in 0..<320 {
    let x = -7.0F + rain_hash(index, 1, seed) * 14.0F
    let y = rain_hash(index, 2, seed) * 8.0F
    let z = -18.0F + rain_hash(index, 3, seed) * 30.0F
    let length = 0.20F + rain_hash(index, 4, seed) * 0.35F
    points.push(to_js(js_array_from([x, y, z])))
    points.push(to_js(js_array_from([x - 0.02F, y - length, z + 0.01F])))
  }
  let spec = js_object_new()
  js_set(spec, "kind", to_js("lines"))
  js_set(spec, "points", to_js(js_array_from(points)))
  let id = js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn rain_camera_point(tick : Int32) -> (Vec3F, Vec3F) {
  if tick >= 1080 && tick < 1800 {
    let t = Float::from_int(tick - 1080) / 720.0F
    let angle = 0.9424778F + t * 4.712389F
    let centre = s_v(-0.4F, 1.2F, -3.2F)
    let pos = s_v(
      centre.x + s_cos(angle) * 6.2F,
      2.4F + s_sin(t * 3.1415927F) * 0.6F,
      centre.z + s_sin(angle) * 6.2F,
    )
    return (pos, centre)
  }
  let shots : Array[(Int32, Int32, Vec3F, Vec3F, Vec3F, Vec3F)] = [
    (
      0,
      300,
      s_v(7.6F, 3.5F, 7.6F),
      s_v(5.2F, 1.50F, 5.8F),
      s_v(1.0F, -2.6F, -1.6F),
      s_v(0.0F, 1.0F, -1.4F),
    ),
    (
      300,
      600,
      s_v(-4.2F, 2.4F, 3.2F),
      s_v(-3.0F, 2.1F, 1.4F),
      s_v(-1.0F, 1.2F, -3.0F),
      s_v(-1.4F, 1.0F, -4.2F),
    ),
    (
      600,
      900,
      s_v(-2.2F, 1.25F, 3.0F),
      s_v(-1.4F, 1.35F, 1.8F),
      s_v(-0.9F, 1.1F, -0.6F),
      s_v(-0.7F, 1.1F, -1.4F),
    ),
    (
      900,
      1080,
      s_v(1.20F, 1.48F, 0.55F),
      s_v(1.18F, 1.46F, 0.45F),
      s_v(-0.4F, 1.0F, -5.0F),
      s_v(-0.3F, 1.0F, -5.2F),
    ),
    (
      1800,
      2160,
      s_v(4.8F, 10.0F, 3.5F),
      s_v(4.2F, 8.0F, 0.5F),
      s_v(0.0F, -1.2F, -4.0F),
      s_v(-0.2F, -0.4F, -4.6F),
    ),
    (
      2160,
      2520,
      s_v(4.0F, 1.0F, -0.5F),
      s_v(3.0F, 1.4F, -1.5F),
      s_v(-0.4F, 1.3F, -4.2F),
      s_v(-0.8F, 0.9F, -3.4F),
    ),
    (
      2520,
      2760,
      s_v(-2.3F, 1.45F, -0.1F),
      s_v(-2.0F, 1.50F, -0.5F),
      s_v(-1.0F, 1.1F, -2.4F),
      s_v(-1.0F, 1.0F, -2.0F),
    ),
    (
      2760,
      RAIN_LOOP,
      s_v(5.8F, 1.0F, 4.5F),
      s_v(5.0F, 1.25F, 6.5F),
      s_v(1.0F, 0.8F, -5.0F),
      s_v(1.0F, 0.8F, -10.0F),
    ),
  ]
  let mut index = 0
  while index + 1 < shots.length() && tick >= shots[index + 1].0 {
    index += 1
  }
  let a = shots[index]
  let end = if index + 1 >= shots.length() {
    RAIN_LOOP
  } else {
    shots[index + 1].0
  }
  let t = s_smooth(Float::from_int(tick - a.0) / Float::from_int(end - a.0))
  let pos = s_v(
    a.2.x + (a.3.x - a.2.x) * t,
    a.2.y + (a.3.y - a.2.y) * t,
    a.2.z + (a.3.z - a.2.z) * t,
  )
  let look = s_v(
    a.4.x + (a.5.x - a.4.x) * t,
    a.4.y + (a.5.y - a.4.y) * t,
    a.4.z + (a.5.z - a.4.z) * t,
  )
  (pos, look)
}

///|
fn rain_camera_shot(tick : Int32) -> Int32 {
  if tick < 300 {
    0
  } else if tick < 600 {
    1
  } else if tick < 900 {
    2
  } else if tick < 1080 {
    3
  } else if tick < 1800 {
    4
  } else if tick < 2160 {
    5
  } else if tick < 2520 {
    6
  } else if tick < 2760 {
    7
  } else {
    8
  }
}

///|
fn rain_camera_focal(tick : Int32) -> Float {
  match rain_camera_shot(tick) {
    0 => 0.95F
    1 => 1.35F
    2 => 1.05F
    3 => 1.15F
    4 => 1.00F
    5 => 1.90F
    6 => 1.10F
    7 => 1.55F
    _ => 1.05F
  }
}

///|
fn rain_apply_camera_lens(state : AppState, tick : Int32) -> Unit {
  let sample_tick = if tick >= RAIN_LOOP { RAIN_LOOP - 1 } else { tick }
  let samples = call_engine(state, "sampleTracks", [to_js(sample_tick)])
  let mut pos = Vec3F::zero()
  let mut target = Vec3F::zero()
  let mut found_pos = false
  let mut found_target = false
  for index in 0..<js_array_length(samples) {
    let sample = js_array_get(samples, index)
    if js_int(sample, "target") == 0 {
      let property = js_string(sample, "property")
      if property == "cameraPosition" {
        pos = js_vec3(js_get(sample, "value"))
        found_pos = true
      } else if property == "cameraTarget" {
        target = js_vec3(js_get(sample, "value"))
        found_target = true
      }
    }
  }
  if found_pos && found_target {
    engine_do(state, "cameraFocal", [
      to_js(vec3_array(pos)),
      to_js(vec3_array(target)),
      to_js(rain_camera_focal(sample_tick)),
    ])
  }
}

///|
fn rain_sample_vec(
  state : AppState,
  target : Int32,
  property : String,
  tick : Int32,
) -> Vec3F {
  let samples = call_engine(state, "sampleTracks", [to_js(tick)])
  for index in 0..<js_array_length(samples) {
    let sample = js_array_get(samples, index)
    if js_int(sample, "target") == target &&
      js_string(sample, "property") == property {
      return js_vec3(js_get(sample, "value"))
    }
  }
  Vec3F::zero()
}

///|
fn rain_follow_camera(
  state : AppState,
  rig : RainSceneRig,
  tick : Int32,
  base_pos : Vec3F,
  base_look : Vec3F,
) -> (Vec3F, Vec3F) {
  let sample_tick = if tick >= RAIN_LOOP { RAIN_LOOP - 1 } else { tick }
  if tick >= 600 && tick < 900 {
    let father = rain_sample_vec(
      state,
      rig.father.root,
      "position",
      sample_tick,
    )
    let t = Float::from_int(tick - 600) / 300.0F
    return (
      vector_add(father, s_v(-1.55F + t * 0.35F, 1.25F, 3.0F - t * 0.8F)),
      vector_add(father, s_v(0.0F, 1.10F, -0.55F)),
    )
  }
  if tick >= 2160 && tick < 2520 {
    let father = rain_sample_vec(
      state,
      rig.father.root,
      "position",
      sample_tick,
    )
    let t = Float::from_int(tick - 2160) / 360.0F
    return (
      vector_add(
        father,
        s_v(4.4F - t * 0.6F, 1.10F + t * 0.30F, 3.8F - t * 1.8F),
      ),
      vector_add(father, s_v(0.0F, 1.15F, 0.0F)),
    )
  }
  if tick >= 2520 && tick < 2760 {
    let father = rain_sample_vec(
      state,
      rig.father.root,
      "position",
      sample_tick,
    )
    return (
      vector_add(father, s_v(-1.35F, 1.45F, 2.60F)),
      vector_add(father, s_v(0.0F, 1.05F, 0.0F)),
    )
  }
  if tick >= 2760 {
    let car = rain_sample_vec(state, rig.car, "position", sample_tick)
    let t = s_smooth(Float::from_int(tick - 2760) / 120.0F)
    // the camera keeps pace until the car passes the middle pier, then loses it: it slows to a
    // stop while the car goes on through the pylon gate to the end of the bridge
    let mut u = (car.z + 8.8F) / 8.8F
    if u < 0.0F {
      u = 0.0F
    }
    if u > 1.0F {
      u = 1.0F
    }
    return (
      s_v(
        car.x + 5.2F,
        1.6F + t * 1.3F,
        -4.2F + 8.8F * (2.0F * u * u - u * u * u),
      ),
      vector_add(car, s_v(0.0F, 0.45F, -0.9F - t * 0.9F)),
    )
  }
  (base_pos, base_look)
}

///|
fn rain_camera_samples() -> FixedArray[Bool] {
  let samples = FixedArray::make(RAIN_LOOP + 1, false)
  let mut tick = 0
  while tick <= RAIN_LOOP {
    samples[tick] = true
    tick += 6
  }
  for cut in [300, 600, 900, 1080, 1800, 2160, 2520, 2760] {
    samples[cut] = true
    if cut > 0 {
      samples[cut - 1] = true
    }
  }
  samples
}

///|
fn rain_animate(state : AppState, rig : RainSceneRig) -> Unit {
  s_track_keys(state, 3, rig.son, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(600.0F, 0.0F, 0.0F, 0.0F),
    s_key4(900.0F, 0.0F, 1.8F, 0.0F),
    s_key4(1080.0F, 0.0F, 0.0F, 0.0F),
    s_key4(2520.0F, 0.0F, 0.0F, 0.0F),
    s_key4(2640.0F, 0.0F, 1.4F, 0.0F),
    s_key4(2760.0F, 0.0F, 0.0F, 0.0F),
    s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 130, rig.son, "position", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, -1.6F, 0.55F, 0.1F),
    s_key4(600.0F, -1.6F, 0.55F, 0.1F),
    s_key4(630.0F, -1.2F, 0.55F, 0.1F),
    s_key4(660.0F, -0.3F, 0.55F, 0.1F),
    s_key4(Float::from_int(RAIN_LOOP), -0.3F, 0.55F, 0.1F),
  ])
  s_track_keys(state, 5, rig.car, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(2640.0F, 0.0F, 0.0F, 0.0F),
    s_key4(2700.0F, 0.004F, 0.0F, 0.003F),
    s_key4(2760.0F, 0.0F, 0.0F, 0.0F),
    s_key4(2840.0F, -0.012F, 0.0F, 0.008F),
    s_key4(Float::from_int(RAIN_LOOP), -0.012F, 0.0F, 0.008F),
  ])
  s_track_keys(state, 4, rig.car, "position", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 1.2F, rig.road_y, 2.0F),
    s_key4(2520.0F, 1.2F, rig.road_y, 2.0F),
    s_key4(2640.0F, 1.2F, rig.road_y, 2.02F),
    s_key4(2700.0F, 1.2F, rig.road_y, 4.0F),
    s_key4(2760.0F, 1.2F, rig.road_y, 0.0F),
    s_key4(2840.0F, 1.2F, rig.road_y, -13.0F),
    s_key4(Float::from_int(RAIN_LOOP), 1.2F, rig.road_y, -13.0F),
  ])
  s_track_keys(
    state,
    20,
    rig.father.root,
    "position",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, -0.9F, rig.road_y, 0.5F),
      s_key4(300.0F, -0.9F, rig.road_y, 0.5F),
      s_key4(600.0F, -0.8F, rig.road_y, -0.2F),
      s_key4(900.0F, -0.7F, rig.road_y, -1.2F),
      s_key4(1200.0F, -0.9F, rig.road_y, -2.4F),
      s_key4(1500.0F, -0.5F, rig.road_y, -3.2F),
      s_key4(1800.0F, -0.4F, rig.road_y, -3.8F),
      s_key4(2160.0F, -0.2F, rig.road_y, -4.4F),
      s_key4(2340.0F, -0.4F, 1.4F, -4.6F),
      s_key4(2460.0F, -0.9F, 0.2F, -3.4F),
      s_key4(2580.0F, -1.0F, rig.road_y, -2.8F),
      s_key4(2700.0F, -1.0F, rig.road_y, -2.6F),
      s_key4(Float::from_int(RAIN_LOOP), -1.0F, rig.road_y, -2.6F),
    ],
  )
  s_track_keys(
    state,
    21,
    rig.father.root,
    "rotation",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(600.0F, 0.0F, 0.0F, 0.0F),
      s_key4(720.0F, 0.0F, 2.4F, 0.0F),
      s_key4(780.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2340.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2580.0F, 0.0F, 2.7F, 0.0F),
      s_key4(2700.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  s_track_keys(
    state,
    50,
    rig.odin.horse,
    "position",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, -1.4F, rig.road_y, -7.2F),
      s_key4(1800.0F, -1.4F, rig.road_y, -7.2F),
      s_key4(2160.0F, -1.4F, rig.road_y, -6.6F),
      s_key4(2520.0F, -1.4F, rig.road_y, -6.2F),
      s_key4(Float::from_int(RAIN_LOOP), -1.4F, rig.road_y, -6.2F),
    ],
  )
  for index in 0..<rig.odin.legs.length() {
    let phase = Float::from_int(index) * 0.78F
    let keys : Array[JsValue] = []
    for sample in 0..<=12 {
      let tick = Float::from_int(sample * 5)
      let angle = 6.2831853F * tick / 60.0F + phase
      keys.push(s_key4(tick, s_sin(angle) * 0.28F, 0.0F, 0.0F))
    }
    s_track_keys(
      state,
      52 + index,
      rig.odin.legs[index],
      "rotation",
      "loop",
      "linear",
      60,
      keys,
    )
  }
  s_track_keys(state, 70, rig.case, "position", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, -1.1F, 1.2F, 0.8F),
    s_key4(300.0F, -1.1F, 1.2F, 0.8F),
    s_key4(420.0F, -1.8F, 3.0F, -1.4F),
    s_key4(510.0F, -2.2F, 0.24F, -3.8F),
    s_key4(570.0F, -2.2F, 0.52F, -4.2F),
    s_key4(650.0F, -2.2F, 0.22F, -4.5F),
    s_key4(Float::from_int(RAIN_LOOP), -2.2F, 0.22F, -4.5F),
  ])
  s_track_keys(state, 71, rig.case, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(420.0F, 1.8F, 0.4F, 0.8F),
    s_key4(510.0F, 3.6F, 0.8F, 1.6F),
    s_key4(650.0F, 6.0F, 1.1F, 2.8F),
    s_key4(Float::from_int(RAIN_LOOP), 6.0F, 1.1F, 2.8F),
  ])
  s_track_keys(
    state,
    137,
    rig.case_glow,
    "opacity",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(500.0F, 0.0F, 0.0F, 0.0F),
      s_key4(540.0F, 0.85F, 0.0F, 0.0F),
      s_key4(650.0F, 0.45F, 0.0F, 0.0F),
      s_key4(900.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  rain_shadows_animate(state, rig.shadows)
  for index in 0..<rig.traffic.length() {
    let start = -14.0F + Float::from_int(index) * 4.0F
    s_track_keys(
      state,
      134 + index,
      rig.traffic[index],
      "position",
      "loop",
      "linear",
      600,
      [
        s_key4(0.0F, start, 3.33F, -15.15F),
        s_key4(600.0F, start + 28.0F, 3.33F, -15.15F),
      ],
    )
  }
  s_track_keys(state, 100, rig.fx.aura, "scale", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.01F, 0.01F, 0.01F),
    s_key4(1080.0F, 0.01F, 0.01F, 0.01F),
    s_key4(1200.0F, 8.0F, 8.0F, 8.0F),
    s_key4(1800.0F, 8.0F, 8.0F, 8.0F),
    s_key4(1980.0F, 0.01F, 0.01F, 0.01F),
    s_key4(Float::from_int(RAIN_LOOP), 0.01F, 0.01F, 0.01F),
  ])
  s_track_keys(
    state,
    101,
    rig.fx.aura,
    "opacity",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(1120.0F, 0.0F, 0.0F, 0.0F),
      s_key4(1240.0F, 0.04F, 0.0F, 0.0F),
      s_key4(1800.0F, 0.04F, 0.0F, 0.0F),
      s_key4(1980.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  s_track_keys(
    state,
    102,
    rig.fx.domain_rain,
    "opacity",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(1120.0F, 0.0F, 0.0F, 0.0F),
      s_key4(1260.0F, 0.11F, 0.0F, 0.0F),
      s_key4(1800.0F, 0.11F, 0.0F, 0.0F),
      s_key4(1980.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  s_track_keys(
    state,
    103,
    rig.fx.domain_rain,
    "position",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, -2.0F),
      s_key4(1260.0F, 0.0F, 0.0F, -2.0F),
      s_key4(1980.0F, 0.0F, -0.25F, -2.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, -0.25F, -2.0F),
    ],
  )
  for index in 0..<rig.fx.spears.length() {
    let start = 1820 + index * 55
    let x = -2.6F + Float::from_int(index) * 1.7F
    let track = 104 + index * 2
    let position_keys : Array[JsValue] = [
      s_key4(0.0F, x, 9.0F, -9.0F),
      s_key4(Float::from_int(start), x, 9.0F, -9.0F),
      s_key4(Float::from_int(start + 65), x, 3.5F, -6.0F),
      s_key4(Float::from_int(start + 130), x, 0.15F, -3.0F),
    ]
    let scale_keys : Array[JsValue] = [
      s_key4(0.0F, 0.001F, 0.001F, 0.001F),
      s_key4(Float::from_int(start), 0.001F, 0.001F, 0.001F),
      s_key4(Float::from_int(start + 4), 1.0F, 1.0F, 1.0F),
      s_key4(Float::from_int(start + 130), 1.0F, 1.0F, 1.0F),
      s_key4(Float::from_int(start + 138), 0.001F, 0.001F, 0.001F),
    ]
    if index == 3 {
      position_keys.push(s_key4(2700.0F, x, 9.0F, -9.0F))
      position_keys.push(s_key4(2780.0F, x, 9.0F, -9.0F))
      position_keys.push(s_key4(2810.0F, 1.2F, 4.0F, -2.0F))
      position_keys.push(s_key4(2820.0F, 1.2F, 1.4F, 0.0F))
      position_keys.push(s_key4(Float::from_int(RAIN_LOOP), 1.2F, 1.4F, 0.0F))
      scale_keys.push(s_key4(2700.0F, 0.001F, 0.001F, 0.001F))
      scale_keys.push(s_key4(2780.0F, 0.001F, 0.001F, 0.001F))
      scale_keys.push(s_key4(2784.0F, 1.0F, 1.0F, 1.0F))
      scale_keys.push(s_key4(2820.0F, 1.0F, 1.0F, 1.0F))
      scale_keys.push(s_key4(2828.0F, 0.001F, 0.001F, 0.001F))
      scale_keys.push(
        s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
      )
    } else {
      position_keys.push(s_key4(Float::from_int(RAIN_LOOP), x, 9.0F, -9.0F))
      scale_keys.push(
        s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
      )
    }
    s_track_keys(
      state,
      track,
      rig.fx.spears[index],
      "position",
      "loop",
      "linear",
      RAIN_LOOP,
      position_keys,
    )
    s_track_keys(
      state,
      track + 1,
      rig.fx.spears[index],
      "scale",
      "loop",
      "linear",
      RAIN_LOOP,
      scale_keys,
    )
  }
  for index in 0..<rig.fx.ground_impacts.length() {
    let impact = 1950 + index * 55
    let track = 344 + index * 2
    s_track_keys(
      state,
      track,
      rig.fx.ground_impacts[index],
      "scale",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.001F, 0.001F, 0.001F),
        s_key4(Float::from_int(impact - 4), 0.001F, 0.001F, 0.001F),
        s_key4(Float::from_int(impact), 1.0F, 1.0F, 1.0F),
        s_key4(Float::from_int(impact + 10), 2.2F, 2.2F, 2.2F),
        s_key4(Float::from_int(impact + 22), 0.001F, 0.001F, 0.001F),
        s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
      ],
    )
    s_track_keys(
      state,
      track + 1,
      rig.fx.ground_impacts[index],
      "opacity",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(impact - 4), 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(impact), 0.90F, 0.0F, 0.0F),
        s_key4(Float::from_int(impact + 10), 0.25F, 0.0F, 0.0F),
        s_key4(Float::from_int(impact + 22), 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
      ],
    )
  }
  s_track_keys(
    state,
    112,
    rig.fx.water_wall,
    "opacity",
    "loop",
    "smooth",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2640.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2740.0F, 0.30F, 0.0F, 0.0F),
      s_key4(2820.0F, 0.38F, 0.0F, 0.0F),
      s_key4(2860.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  s_track_keys(
    state,
    142,
    rig.fx.water_impact,
    "scale",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.001F, 0.001F, 0.001F),
      s_key4(2816.0F, 0.001F, 0.001F, 0.001F),
      s_key4(2820.0F, 1.0F, 1.0F, 1.0F),
      s_key4(2832.0F, 2.2F, 2.2F, 2.2F),
      s_key4(2844.0F, 0.001F, 0.001F, 0.001F),
      s_key4(Float::from_int(RAIN_LOOP), 0.001F, 0.001F, 0.001F),
    ],
  )
  s_track_keys(
    state,
    143,
    rig.fx.water_impact,
    "opacity",
    "loop",
    "linear",
    RAIN_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2816.0F, 0.0F, 0.0F, 0.0F),
      s_key4(2820.0F, 0.85F, 0.0F, 0.0F),
      s_key4(2832.0F, 0.35F, 0.0F, 0.0F),
      s_key4(2844.0F, 0.0F, 0.0F, 0.0F),
      s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
    ],
  )
  for index in 0..<rig.fx.fragments.length() {
    let x = -3.5F + Float::from_int(index)
    let y = 0.35F + rain_hash(index, 4, 707) * 2.1F
    let track = 113 + index * 2
    s_track_keys(
      state,
      track,
      rig.fx.fragments[index],
      "position",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, x, y, 0.0F),
        s_key4(2820.0F, x, y, 0.0F),
        s_key4(
          2860.0F,
          x + (rain_hash(index, 1, 704) - 0.5F) * 3.0F,
          y + rain_hash(index, 2, 705) * 2.0F,
          -2.0F - rain_hash(index, 3, 706) * 2.0F,
        ),
        s_key4(Float::from_int(RAIN_LOOP), x, y, 0.0F),
      ],
    )
    s_track_keys(
      state,
      track + 1,
      rig.fx.fragments[index],
      "opacity",
      "loop",
      "linear",
      RAIN_LOOP,
      [
        s_key4(0.0F, 0.0F, 0.0F, 0.0F),
        s_key4(2820.0F, 0.0F, 0.0F, 0.0F),
        s_key4(2830.0F, 0.45F, 0.0F, 0.0F),
        s_key4(2870.0F, 0.0F, 0.0F, 0.0F),
        s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
      ],
    )
  }
  let camera_keys : Array[JsValue] = []
  let target_keys : Array[JsValue] = []
  let samples = rain_camera_samples()
  for tick in 0..<=RAIN_LOOP {
    if samples[tick] {
      let (base_pos, base_look) = rain_camera_point(tick)
      let (pos, look) = rain_follow_camera(
        state, rig, tick, base_pos, base_look,
      )
      camera_keys.push(s_key4(Float::from_int(tick), pos.x, pos.y, pos.z))
      target_keys.push(s_key4(Float::from_int(tick), look.x, look.y, look.z))
    }
  }
  s_track_keys(
    state,
    1,
    0,
    "cameraPosition",
    "loop",
    "linear",
    RAIN_LOOP,
    camera_keys,
  )
  s_track_keys(
    state,
    2,
    0,
    "cameraTarget",
    "loop",
    "linear",
    RAIN_LOOP,
    target_keys,
  )
  s_env(
    state,
    exposure=0.98F,
    ambient_color=0x4A6485,
    ambient_intensity=0.74F,
    ambient_model="sky",
    sky_strength=0.30F,
    sky_background=0.5F,
    shadow_softness=0.55F,
    ssr_strength=0.0F,
    ao_strength=0.22F,
    ao_radius=0.45F,
    bloom_strength=0.25F,
    bloom_threshold=1.15F,
    lamp_shadows=0.0F,
    haze=0.28F,
    haze_distance=16.0F,
    grade_saturation=0.78F,
    grade_contrast=1.12F,
    grade_vignette=0.10F,
    aperture=0.0F,
    focus=6.0F,
  )
}

///|
fn rain_son_build(state : AppState, car : Int32) -> Int32 {
  let root = rain_root(state, s_v(-0.30F, 0.55F, 0.10F), "Char_ChuZihang")
  engine_do(state, "parent", [to_js(root), to_js(car)])
  let torso = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 0.18F, 0.0F),
    s_v(0.22F, 0.30F, 0.16F),
    Vec3F::zero(),
    0x3A4E6A,
    "Char_ChuZihang_Torso",
  )
  s_mat(state, torso, 0.0F, 0.82F)
  let head = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 0.43F, -0.02F),
    s_v(0.09F, 0.11F, 0.09F),
    Vec3F::zero(),
    0xB89B87,
    "Char_ChuZihang_Head",
  )
  s_mat(state, head, 0.0F, 0.76F)
  for side in [-1.0F, 1.0F] {
    let arm = rain_part(
      state,
      root,
      "cube",
      s_v(side * 0.23F, 0.17F, -0.20F),
      s_v(0.065F, 0.30F, 0.065F),
      s_v(1.15F, 0.0F, side * 0.18F),
      0x2B3A4E,
      "Char_ChuZihang_Arm_\{if side < 0.0F { "L" } else { "R" }}",
    )
    s_mat(state, arm, 0.0F, 0.84F)
  }
  let wheel_mesh = s_mesh(
    state,
    "rain-car-steering-wheel",
    s_merge_spec([
      s_merge_part(
        s_build_torus(state, 0.16F, 0.018F, 18, 6),
        Vec3F::zero(),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.28F, 0.025F, 0.025F),
        Vec3F::zero(),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.025F, 0.025F, 0.28F),
        Vec3F::zero(),
        Vec3F::one(),
      ),
    ]),
  )
  let wheel = rain_mesh_part(
    state,
    car,
    wheel_mesh,
    s_v(-0.30F, 0.92F, -0.42F),
    Vec3F::one(),
    s_v(1.5707963F, 0.0F, 0.0F),
    0x10151C,
    "Car_SteeringWheel",
  )
  s_mat(state, wheel, 0.15F, 0.58F)
  root
}

///|
fn rain_clear_mesh_store(state : AppState) -> Unit {
  let observation = call_engine(state, "observe", [])
  let last = js_int(observation, "lastBuiltMesh")
  let released : Array[Int32] = []
  let mut id = 1
  while id <= last {
    let hash = from_js(call_engine(state, "meshHash", [to_js(id)]))
    if hash != "0000000000000000" {
      ignore(call_engine(state, "releaseMesh", [to_js(id)]))
      released.push(id)
    }
    id += 1
  }
  drop_cached_ids(state.mesh_cache, released)
}

///|
fn rain_release_unused_meshes(state : AppState) -> Unit {
  let manifest = call_engine(state, "installManifest", [])
  let meshes = js_get(manifest, "meshes")
  let drawn : Array[Int32] = []
  for index in 0..<js_array_length(meshes) {
    drawn.push(js_int(js_array_get(meshes, index), "id"))
  }
  let observation = call_engine(state, "observe", [])
  let last = js_int(observation, "lastBuiltMesh")
  let released : Array[Int32] = []
  let mut id = 1
  while id <= last {
    let mut keep = false
    for other in drawn {
      if other == id {
        keep = true
      }
    }
    if !keep {
      let hash = from_js(call_engine(state, "meshHash", [to_js(id)]))
      if hash != "0000000000000000" {
        ignore(call_engine(state, "releaseMesh", [to_js(id)]))
        released.push(id)
      }
    }
    id += 1
  }
  drop_cached_ids(state.mesh_cache, released)
}

///|
fn build_scene_15_rain(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(115)])
  rain_clear_mesh_store(state)
  let budget = js_object_new()
  js_set(budget, "entities", to_js(512))
  engine_do(state, "worldBudget", [to_js(budget)])
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let road_y = rain_environment_build(state)
  let car = rain_car_build(state, road_y)
  let son = rain_son_build(state, car)
  let father = rain_father_build(state, s_v(-0.9F, road_y, 0.5F))
  let odin = rain_odin_build(state, road_y)
  let (case, case_glow) = rain_case_build(state)
  let shadows = rain_shadows_build(state)
  let traffic = rain_city_traffic_build(state)
  let fx = rain_fx_build(state, father.root, car)
  let rig = RainSceneRig::{
    car,
    son,
    father,
    odin,
    case,
    case_glow,
    shadows,
    traffic,
    fx,
    road_y,
  }
  rain_animate(state, rig)
  rain_release_unused_meshes(state)
}
