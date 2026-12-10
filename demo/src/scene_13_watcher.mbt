///|
// the terrace the watcher stands on at night: a stone floor that takes the
// light, a parapet with its posts and two pillars behind, the stars overhead
fn watcher_terrace(state : AppState) -> Unit {
  let still = Vec3F::zero()
  let floor = s_spawn(
    state,
    "cube",
    s_v(0.0F, -0.06F, 0.0F),
    s_v(9.0F, 0.06F, 9.0F),
    still,
    0x2A3040,
    label="露台的地面",
  )
  s_mat(state, floor, 0.0F, 0.26F)
  let wall = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.2F, -3.4F),
    s_v(4.4F, 0.2F, 0.16F),
    still,
    0x313848,
    label="矮墙",
  )
  s_mat(state, wall, 0.0F, 0.6F)
  let rail = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.44F, -3.4F),
    s_v(4.4F, 0.05F, 0.22F),
    still,
    0x3E4658,
    label="压顶石",
  )
  s_mat(state, rail, 0.0F, 0.5F)
  for index in 0..<15 {
    let post = s_spawn(
      state,
      "cube",
      s_v(-4.2F + Float::from_int(index) * 0.6F, 0.29F, -3.4F),
      s_v(0.07F, 0.1F, 0.07F),
      still,
      0x434B60,
    )
    s_mat(state, post, 0.0F, 0.55F)
  }
  for side in [1.0F, -1.0F] {
    let pillar = s_spawn(
      state,
      "cube",
      s_v(side * 4.4F, 1.45F, -3.4F),
      s_v(0.26F, 1.45F, 0.26F),
      still,
      0x3A4154,
      label="立柱",
    )
    s_mat(state, pillar, 0.0F, 0.5F)
  }
}

///|
// The camera sweeps across the front of the figure and back, once a loop: near
// at the ends of the sweep, farther out at its middle, where the hand is up
fn watcher_camera(phase : Float) -> Vec3F {
  let turn = 6.2831853F * phase
  let bearing = 0.95F * s_sin(turn + 0.5F)
  let reach = 2.6F + 0.5F * (0.5F - 0.5F * s_cos(2.0F * turn))
  Vec3F::{
    x: reach * s_sin(bearing),
    y: 1.12F - 0.1F * s_sin(turn + 0.5F),
    z: reach * s_cos(bearing),
  }
}

///|
// Chapter 13: a modelled figure with a skeleton of its own. Everything it
// draws is written by the page as parametric patches and merged into five
// meshes on one skeleton of 24 bones; its skin is one sheet with the face
// drawn texel by texel. The pose is closed form: the feet are planted, the
// hands reach, the knees and the elbows are solved between, and the skirt
// and the hair follow a beat late
fn build_scene_13_watcher(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(13)])
  let still = Vec3F::zero()
  let one = Vec3F::one()
  watcher_terrace(state)
  let meshes = watcher_meshes(state)
  let body = s_spawn_mesh(
    state,
    meshes.body,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者",
  )
  let hair = s_spawn_mesh(
    state,
    meshes.hair,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者的头发",
  )
  let head = s_spawn_mesh(
    state,
    meshes.head,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者的头",
  )
  let gold = s_spawn_mesh(
    state,
    meshes.gold,
    still,
    one,
    still,
    0xE8C870,
    label="守望者的金饰",
  )
  let gem = s_spawn_mesh(
    state,
    meshes.gem,
    still,
    one,
    still,
    0x9FE8FF,
    label="守望者的宝石",
  )
  for drawn in [body, hair, head] {
    watcher_skin_bind(state, drawn)
  }
  s_mat(state, body, 0.0F, 1.0F, clearcoat=0.05F, scatter=0.06F)
  s_mat(state, hair, 0.0F, 1.0F)
  engine_do(state, "specular", [to_js(hair), to_js(0.3F)])
  s_mat(state, head, 0.0F, 1.0F, scatter=0.14F)
  s_mat(state, gold, 0.6F, 0.32F)
  s_mat(state, gem, 0.0F, 0.2F, emissive=1.6F)
  // the skeleton: the body's binding spawns the bones and their tracks, the
  // other meshes take the same bones. The bones are spawned in slot order
  // from here, so the gem's id says where they begin
  rig_bind(state, RigSpec::{
    root: body,
    mesh_id: meshes.body,
    bones: W_BONES,
    parent: watcher_parent,
    label: watcher_label,
    channels: watcher_channels(),
    world: watcher_pose,
    first_track: W_RIG_TRACK,
    loop_ticks: W_LOOP,
    skin: meshes.body_skin,
  })
  for
    shared in [
      (meshes.hair, hair, meshes.hair_skin),
      (meshes.head, head, meshes.head_skin),
      (meshes.gold, gold, meshes.gold_skin),
      (meshes.gem, gem, meshes.gem_skin),
    ] {
    watcher_skin_call(state, shared.0, body, gem, shared.2)
  }
  // the lantern hangs from the right hand, its light with it
  let hand = gem + W_HAND_R
  let hang = Vec3F::{ x: 0.0F, y: -0.078F, z: 0.012F, }
  let lantern = s_spawn_mesh(
    state,
    meshes.lantern,
    hang,
    one,
    still,
    0x6A5535,
    label="守望者的提灯",
  )
  engine_do(state, "parent", [to_js(lantern), to_js(hand)])
  s_mat(state, lantern, 0.8F, 0.38F)
  let glass = s_spawn_mesh(
    state,
    meshes.glass,
    hang,
    one,
    still,
    0xFFD9A0,
    label="提灯的光",
  )
  engine_do(state, "parent", [to_js(glass), to_js(hand)])
  s_mat(state, glass, 0.0F, 0.4F, emissive=2.6F)
  let lamp = js_object_new()
  js_set(lamp, "target", to_js(glass))
  js_set(lamp, "color", to_js(0xFFC27A))
  js_set(lamp, "intensity", to_js(0.22F))
  engine_do(state, "lamp", [to_js(lamp)])
  s_track_noise(
    state,
    W_LANTERN_TRACK,
    glass,
    "lampIntensity",
    W_LOOP,
    Vec3F::zero(),
    s_v(0.03F, 0.0F, 0.0F),
    26.0F,
    2,
    5,
    relative=true,
  )
  // the blink
  s_track_keys(
    state,
    W_BLINK_TRACK,
    head,
    "uvOffset",
    "loop",
    "linear",
    W_LOOP,
    watcher_blink_keys(),
  )
  // the moon is the key, from high in front and to the figure's right; a cool
  // fill lifts the side the lantern leaves
  ignore(
    s_place_lamp(
      state,
      s_v(2.4F, 1.7F, 2.6F),
      0.02F,
      0xCFDCFF,
      0.16F,
      "cool-fill",
    ),
  )
  let start = watcher_camera(0.0F)
  engine_do(state, "cameraFocal", [
    to_js(s_pt3(start.x, start.y, start.z)),
    to_js(s_pt3(0.0F, 1.03F, 0.0F)),
    to_js(2.3F),
  ])
  engine_do(state, "light", [to_js(s_pt3(-3.4F, 6.2F, 4.4F)), to_js(0xC4D0FF)])
  s_env(
    state,
    exposure=1.0F,
    ambient_color=0x3E4A70,
    ambient_intensity=0.56F,
    ambient_model="sky",
    sky_strength=0.25F,
    sky_background=0.5F,
    shadow_softness=0.3F,
    ssr_strength=0.5F,
    ao_strength=0.5F,
    ao_radius=0.4F,
    bloom_strength=0.3F,
    bloom_threshold=1.0F,
    lamp_shadows=0.6F,
    haze=0.25F,
    haze_distance=12.0F,
    star_field=1.0F,
    grade_saturation=1.1F,
    grade_contrast=1.04F,
    grade_vignette=0.24F,
  )
  let keys : Array[JsValue] = []
  for step in 0..<=120 {
    let tick = Float::from_int(step * 8)
    let point = watcher_camera(tick / Float::from_int(W_LOOP))
    keys.push(s_key4(tick, point.x, point.y, point.z))
  }
  s_track_keys(
    state,
    W_CAMERA_TRACK,
    0,
    "cameraPosition",
    "loop",
    "linear",
    W_LOOP,
    keys,
  )
}
