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
    0xFFFFFF,
    label="露台的地面",
  )
  s_mat(state, floor, 0.0F, 0.26F)
  let tiles = s_upload_bytes_cached(
    state,
    "watcher-tiles",
    128,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    watcher_floor_tiles,
  )
  engine_do(state, "texture", [to_js(floor), to_js(tiles)])
  s_uv(state, floor, 9.0F, 9.0F, 0.0F, 0.0F)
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
}

///|
// the telescope on its tripod, trained on the sky: three legs from the ground
// to a pivot and a brass tube through it
fn watcher_telescope(state : AppState) -> Unit {
  let spec = fn(radius : Float, length : Float) -> JsObject {
    let tube = js_object_new()
    js_set(tube, "kind", to_js("tube"))
    js_set(
      tube,
      "path",
      to_js(js_array_from([s_pt3(0.0F, 0.0F, 0.0F), s_pt3(0.0F, length, 0.0F)])),
    )
    js_set(tube, "radius", to_js(radius))
    js_set(tube, "segments", to_js(12))
    js_set(tube, "caps", to_js(true))
    tube
  }
  let scope = js_int(
    call_engine(state, "buildMesh", [to_js(spec(0.05F, 1.05F))]),
    "id",
  )
  let leg = js_int(
    call_engine(state, "buildMesh", [to_js(spec(0.014F, 1.0F))]),
    "id",
  )
  let tube = s_spawn_mesh(
    state,
    scope,
    s_v(-4.00F, 0.68F, -3.00F),
    Vec3F::one(),
    s_v(0.61F, 0.45F, 0.0F),
    0xC9A24E,
    label="望远镜",
  )
  s_mat(state, tube, 0.8F, 0.35F)
  // a leg runs from its foot, 0.36 out from the middle, up to the pivot
  let reach = (0.36F * 0.36F + 0.86F * 0.86F).sqrt()
  let tilt = s_atan2(0.36F, 0.86F)
  for index in 0..<3 {
    let turn = 6.2831853F * Float::from_int(index) / 3.0F + 0.5F
    let foot = s_spawn_mesh(
      state,
      leg,
      s_v(-3.945F + 0.36F * s_cos(turn), 0.0F, -2.886F + 0.36F * s_sin(turn)),
      s_v(1.0F, reach, 1.0F),
      s_v(0.0F, -turn, tilt),
      0x6A5535,
    )
    s_mat(state, foot, 0.6F, 0.45F)
  }
}

///|
// the terrace's paving: four slabs to the texture, each a little lighter or
// darker than its neighbours, with a dark joint between them and a fine grain
fn watcher_floor_tiles() -> JsUint8Array {
  let data = js_u8_array_new(128 * 128 * 4)
  let mut at = 0
  for y in 0..<128 {
    for x in 0..<128 {
      let shade = 0.92F + 0.16F * watcher_hash(x / 64, y / 64, 21)
      let joint = if x % 64 < 3 || y % 64 < 3 { 0.55F } else { 1.0F }
      let grain = 1.0F + 0.05F * (watcher_hash(x / 4, y / 4, 22) - 0.5F)
      let tone = shade * joint * grain
      u8_set(data, at, (0.2F * tone * 255.0F + 0.5F).to_int())
      u8_set(data, at + 1, (0.225F * tone * 255.0F + 0.5F).to_int())
      u8_set(data, at + 2, (0.28F * tone * 255.0F + 0.5F).to_int())
      u8_set(data, at + 3, 255)
      at += 4
    }
  }
  data
}

///|
// The camera sweeps across the front of the figure and back, once a loop. It is
// nearest at the middle of each sweep, where the left hand is up or just down,
// and a little lower there, so the figure stands against the stars; farther
// out at the ends of the sweep, where the hand is down and the figure turns.
// `near` is 1 at a quarter of the loop and 0 at its ends and its half: the
// cosine is taken away, not added (it is +1 at the ends), which is the way
// round that was written first and made the pointing moment the far one
fn watcher_camera(phase : Float) -> Vec3F {
  let turn = 6.2831853F * phase
  let near = 0.5F - 0.5F * s_cos(2.0F * turn)
  let bearing = 0.85F * s_sin(turn + 0.5F) * (1.0F - 0.30F * near)
  let reach = 2.20F - 1.58F * near
  Vec3F::{
    x: reach * s_sin(bearing),
    y: 1.12F + 0.46F * near,
    z: reach * s_cos(bearing),
  }
}

///|
// Chapter 13: a modelled figure with a skeleton of its own. Everything it
// draws is written by the page as parametric patches and merged into seven
// meshes on one skeleton of 24 bones; its skin is one sheet with the face
// drawn texel by texel. The head and the legs are sculpted: a loft through
// their front and side silhouettes, then the features stroke by stroke; the
// hands are a flat palm and five digits of three joints each. The
// pose is closed form: the feet are planted, the hands reach, the knees and
// the elbows are solved between, and the skirt and the hair follow a beat
// late
fn build_scene_13_watcher(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(13)])
  // the hero chapter: the figure, its 24 bones, the terrace, the telescope and
  // the coat details exceed the default 64-slot world
  let budget = js_object_new()
  js_set(budget, "entities", to_js(256))
  engine_do(state, "worldBudget", [to_js(budget)])
  // the hero tier holds the denser head mesh and the larger atlas
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let studio = url_query_param("shot") == "studio"
  let still = Vec3F::zero()
  let one = Vec3F::one()
  if !studio {
    watcher_terrace(state)
    watcher_telescope(state)
  } else {
    // a neutral grey studio: the material reference the night scene hides
    let floor_spec = js_object_new()
    js_set(floor_spec, "kind", to_js("plane"))
    js_set(floor_spec, "width", to_js(8.0F))
    js_set(floor_spec, "depth", to_js(8.0F))
    let floor_mesh = js_int(
      call_engine(state, "buildMesh", [to_js(floor_spec)]),
      "id",
    )
    let floor = s_spawn_mesh(
      state,
      floor_mesh,
      s_v(0.0F, -0.01F, 0.0F),
      one,
      still,
      0x7A7D84,
    )
    s_mat(state, floor, 0.0F, 0.82F, emissive=0.05F)
    let room_spec = js_object_new()
    js_set(room_spec, "kind", to_js("box"))
    js_set(room_spec, "width", to_js(12.0F))
    js_set(room_spec, "height", to_js(12.0F))
    js_set(room_spec, "depth", to_js(12.0F))
    let room_mesh = js_int(
      call_engine(state, "buildMesh", [to_js(room_spec)]),
      "id",
    )
    let room = s_spawn_mesh(
      state,
      room_mesh,
      s_v(0.0F, 3.0F, 0.0F),
      one,
      still,
      0x6E7178,
    )
    s_mat(state, room, 0.0F, 1.0F, emissive=0.10F)
  }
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
  let coat = s_spawn_mesh(
    state,
    meshes.coat,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者的外套",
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
  let legs = s_spawn_mesh(
    state,
    meshes.legs,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者的腿",
  )
  let hands = s_spawn_mesh(
    state,
    meshes.hands,
    still,
    one,
    still,
    0xFFFFFF,
    label="守望者的手",
  )
  let gold = s_spawn_mesh(
    state,
    meshes.gold,
    still,
    one,
    still,
    0xD9AE4A,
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
  for drawn in [body, head, legs, hands] {
    watcher_skin_bind(state, drawn)
  }
  watcher_hair_bind(state, hair)
  watcher_coat_bind(state, coat)
  s_mat(state, body, 0.0F, 0.80F, clearcoat=0.03F, scatter=0.06F)
  engine_do(state, "specular", [to_js(body), to_js(0.22F)])
  s_mat(state, coat, 0.0F, 0.72F, clearcoat=0.06F, scatter=0.10F)
  engine_do(state, "specular", [to_js(coat), to_js(0.36F)])
  s_mat(state, hair, 0.0F, 0.58F, clearcoat=0.10F)
  engine_do(state, "specular", [to_js(hair), to_js(0.28F)])
  s_mat(state, head, 0.0F, 0.76F, clearcoat=0.02F, scatter=0.24F)
  engine_do(state, "specular", [to_js(head), to_js(0.5F)])
  s_mat(state, legs, 0.0F, 0.55F, clearcoat=0.12F, scatter=0.06F)
  s_mat(state, hands, 0.0F, 0.60F, scatter=0.18F)
  s_mat(state, gold, 0.85F, 0.28F)
  s_mat(state, gem, 0.0F, 0.2F, emissive=1.6F)
  if url_query_param("shade") != "pbr" {
    s_mat(
      state,
      body,
      0.0F,
      0.80F,
      clearcoat=0.03F,
      scatter=0.06F,
      shading="toon",
      toon_softness=0.65F,
    )
    s_mat(
      state,
      coat,
      0.0F,
      0.72F,
      clearcoat=0.06F,
      scatter=0.10F,
      shading="toon",
      toon_softness=0.65F,
    )
    s_mat(
      state,
      hair,
      0.0F,
      0.58F,
      clearcoat=0.10F,
      shading="toon",
      toon_softness=0.65F,
    )
    s_mat(
      state,
      head,
      0.0F,
      0.76F,
      clearcoat=0.02F,
      scatter=0.24F,
      shading="toon",
      toon_softness=0.65F,
    )
    s_mat(
      state,
      legs,
      0.0F,
      0.55F,
      clearcoat=0.12F,
      scatter=0.06F,
      shading="toon",
      toon_softness=0.65F,
    )
    s_mat(
      state,
      hands,
      0.0F,
      0.60F,
      scatter=0.18F,
      shading="toon",
      toon_softness=0.65F,
    )
  }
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
  // 3D lashes on the head bone: the painted eye keeps its iris, these give the
  // lid a depth the flat sheet cannot
  let head_bone = gem + W_HEAD
  let head_rest = watcher_rest()[W_HEAD]
  let head_scale = watcher_head_scale()
  let head_vertical = 1.0F + (head_scale - 1.0F) * 0.85F
  for side in [-1.0F, 1.0F] {
    let eye = Vec3F::{
      x: side * 0.040F * head_scale,
      y: 1.34F + (1.492F - 1.34F) * head_vertical,
      z: 0.092F * head_scale,
    }
    let lash_at = vector_sub(eye, head_rest)
    let upper : Array[Array[Float]] = [
      [lash_at.x - 0.013F, lash_at.y + 0.004F, lash_at.z + 0.001F],
      [lash_at.x - 0.006F, lash_at.y + 0.010F, lash_at.z + 0.002F],
      [lash_at.x + 0.004F, lash_at.y + 0.010F, lash_at.z + 0.002F],
      [lash_at.x + 0.013F, lash_at.y + 0.004F, lash_at.z + 0.001F],
    ]
    let lower : Array[Array[Float]] = [
      [lash_at.x - 0.011F, lash_at.y - 0.009F, lash_at.z + 0.001F],
      [lash_at.x, lash_at.y - 0.012F, lash_at.z + 0.001F],
      [lash_at.x + 0.011F, lash_at.y - 0.009F, lash_at.z + 0.001F],
    ]
    let wing : Array[Array[Float]] = [
      [lash_at.x + side * 0.012F, lash_at.y + 0.004F, lash_at.z + 0.001F],
      [lash_at.x + side * 0.019F, lash_at.y + 0.008F, lash_at.z + 0.000F],
      [lash_at.x + side * 0.025F, lash_at.y + 0.013F, lash_at.z - 0.001F],
    ]
    for (spine, radius) in [(upper, 0.0028F), (lower, 0.0018F), (wing, 0.0022F)] {
      let spec = js_object_new()
      let points : Array[JsValue] = []
      for point in spine {
        points.push(
          to_js(
            js_array_from([to_js(point[0]), to_js(point[1]), to_js(point[2])]),
          ),
        )
      }
      js_set(spec, "spine", to_js(js_array_from(points)))
      js_set(spec, "radius", to_js(radius * head_scale))
      js_set(spec, "taper", to_js(0.35F))
      js_set(spec, "sides", to_js(5))
      js_set(spec, "twist", to_js(0.0F))
      let built = call_engine(state, "strand", [to_js(spec)])
      let mesh_id = js_int(built, "id")
      let lash = s_spawn_mesh(state, mesh_id, still, one, still, 0x1A1420)
      engine_do(state, "parent", [to_js(lash), to_js(head_bone)])
      s_mat(state, lash, 0.0F, 0.45F)
    }
  }
  // gold cuffs at the wrists, hung on the hand bones so they follow the arms
  let cuff_spec = js_object_new()
  js_set(cuff_spec, "kind", to_js("torus"))
  js_set(cuff_spec, "radius", to_js(0.023F))
  js_set(cuff_spec, "tube", to_js(0.006F))
  js_set(cuff_spec, "segments", to_js(20))
  js_set(cuff_spec, "tubeSegments", to_js(10))
  let cuff_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(cuff_spec)]),
    "id",
  )
  for hand in [gem + W_HAND_L, gem + W_HAND_R] {
    // the built-in torus is two units across; scale it down to a wrist band
    let cuff = s_spawn_mesh(
      state,
      cuff_mesh,
      still,
      s_v(0.023F, 0.023F, 0.023F),
      still,
      0xDCB85C,
    )
    engine_do(state, "parent", [to_js(cuff), to_js(hand)])
    s_mat(state, cuff, 0.85F, 0.28F, clearcoat=0.4F)
  }
  // the coat's front: three gold buttons and a cut gem, hung on the chest bone
  let chest_bone = gem + W_CHEST
  let button_spec = js_object_new()
  js_set(button_spec, "kind", to_js("sphere"))
  js_set(button_spec, "radius", to_js(0.010F))
  js_set(button_spec, "segments", to_js(16))
  js_set(button_spec, "rings", to_js(10))
  let button_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(button_spec)]),
    "id",
  )
  for button in [0.10F, 0.15F, 0.20F] {
    let placed = s_spawn_mesh(
      state,
      button_mesh,
      s_v(0.065F, button, 0.148F),
      one,
      still,
      0xDCB85C,
    )
    engine_do(state, "parent", [to_js(placed), to_js(chest_bone)])
    s_mat(state, placed, 0.9F, 0.25F, clearcoat=0.4F)
  }
  let gem_spec = js_object_new()
  js_set(gem_spec, "kind", to_js("sphere"))
  js_set(gem_spec, "radius", to_js(0.020F))
  js_set(gem_spec, "segments", to_js(20))
  js_set(gem_spec, "rings", to_js(14))
  let gem_mesh = js_int(
    call_engine(state, "buildMesh", [to_js(gem_spec)]),
    "id",
  )
  let chest_gem = s_spawn_mesh(
    state,
    gem_mesh,
    s_v(0.0F, 0.165F, 0.150F),
    s_v(0.72F, 1.0F, 0.52F),
    still,
    0x3F7BD8,
  )
  engine_do(state, "parent", [to_js(chest_gem), to_js(chest_bone)])
  s_mat(state, chest_gem, 0.1F, 0.12F, emissive=0.08F, clearcoat=0.8F)
  engine_do(state, "transmission", [to_js(chest_gem), to_js(0.7F)])
  engine_do(state, "ior", [to_js(chest_gem), to_js(1.77F)])
  engine_do(state, "absorption", [to_js(chest_gem), to_js(0.25F)])
  for
    shared in [
      (meshes.coat, coat, meshes.coat_skin),
      (meshes.hair, hair, meshes.hair_skin),
      (meshes.head, head, meshes.head_skin),
      (meshes.legs, legs, meshes.legs_skin),
      (meshes.hands, hands, meshes.hands_skin),
      (meshes.gold, gold, meshes.gold_skin),
      (meshes.gem, gem, meshes.gem_skin),
    ] {
    watcher_skin_call(state, shared.0, body, gem, shared.2)
  }
  // the lantern hangs from the right hand, its light with it
  let hand = gem + W_HAND_R
  let hang = Vec3F::{ x: 0.0F, y: -0.14F, z: 0.012F, }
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
  if !studio {
    // the moon is the key, from high in front and to the figure's right; a cool
    // fill lifts the side the lantern leaves
    ignore(
      s_place_lamp(
        state,
        s_v(2.6F, 2.0F, 3.0F),
        0.02F,
        0xFFE0C0,
        0.72F,
        "warm-fill",
      ),
    )
    // a rim from behind and above, off the figure's left shoulder: it draws the
    // line of the hair and the coat off the dark sky
    ignore(
      s_place_lamp(
        state,
        s_v(-1.7F, 2.1F, -2.0F),
        0.02F,
        0xA9C0FF,
        0.42F,
        "rim",
      ),
    )
  }
  let start = watcher_camera(0.0F)
  engine_do(state, "cameraFocal", [
    to_js(s_pt3(start.x, start.y, start.z)),
    to_js(s_pt3(0.0F, 1.42F, 0.0F)),
    to_js(2.1F),
  ])
  if studio {
    engine_do(state, "light", [to_js(s_pt3(2.0F, 3.6F, 3.8F)), to_js(0xFFF3E4)])
    // a soft fill from the left and a back light: no hard cast shadow on the
    // grey backdrop (the lantern's glass already holds the first lamp slot)
    ignore(
      s_place_lamp(
        state,
        s_v(-3.2F, 2.2F, 3.0F),
        0.02F,
        0xFFEFE2,
        0.20F,
        "studio-fill",
      ),
    )
    ignore(
      s_place_lamp(
        state,
        s_v(-0.4F, 2.9F, -1.6F),
        0.02F,
        0xFFE6CC,
        0.20F,
        "studio-back",
      ),
    )
    s_env(
      state,
      exposure=0.52F,
      ambient_color=0x9A9DA5,
      ambient_intensity=0.26F,
      ambient_model="hemisphere",
      sky_strength=0.0F,
      sky_background=0.0F,
      shadow_softness=0.62F,
      ssr_strength=0.35F,
      ao_strength=0.35F,
      ao_radius=0.4F,
      bloom_strength=0.12F,
      bloom_threshold=1.8F,
      lamp_shadows=0.0F,
      haze=0.0F,
      star_field=0.0F,
      grade_saturation=1.02F,
      grade_contrast=1.02F,
      grade_vignette=0.08F,
    )
  } else {
    engine_do(state, "light", [to_js(s_pt3(-3.4F, 6.2F, 4.4F)), to_js(0xE4EAFF)])
    s_env(
      state,
      exposure=0.78F,
      ambient_color=0x6E7A9C,
      ambient_intensity=0.75F,
      ambient_model="sky",
      sky_strength=0.25F,
      sky_background=0.7F,
      shadow_softness=0.3F,
      ssr_strength=0.5F,
      ao_strength=0.5F,
      ao_radius=0.4F,
      bloom_strength=0.3F,
      bloom_threshold=1.4F,
      lamp_shadows=0.6F,
      haze=0.25F,
      haze_distance=12.0F,
      star_field=1.0F,
      grade_saturation=1.1F,
      grade_contrast=1.04F,
      grade_vignette=0.24F,
    )
  }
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
  // the same near beat raises the look-at to the face, so the default tick
  // opens on a portrait; the wide ends keep the full figure
  let target_keys : Array[JsValue] = []
  for step in 0..<=120 {
    let tick = Float::from_int(step * 8)
    let phase = tick / Float::from_int(W_LOOP)
    let turn = 6.2831853F * phase
    let near = 0.5F - 0.5F * s_cos(2.0F * turn)
    target_keys.push(s_key4(tick, 0.0F, 1.03F + 0.47F * near, 0.0F))
  }
  s_track_keys(
    state,
    W_CAMERA_TARGET_TRACK,
    0,
    "cameraTarget",
    "loop",
    "linear",
    W_LOOP,
    target_keys,
  )
  if studio {
    engine_do(state, "clearTrack", [to_js(W_CAMERA_TRACK)])
    engine_do(state, "clearTrack", [to_js(W_CAMERA_TARGET_TRACK)])
    engine_do(state, "cameraFocal", [
      to_js(s_pt3(1.00F, 0.95F, 1.95F)),
      to_js(s_pt3(0.0F, 0.90F, 0.0F)),
      to_js(2.1F),
    ])
  }
}
