///|
// The eagle in the ash's highest branches (built by the sculpting pipeline,
// `scene_14_eagle_body.mbt` and its skin) and the hawk Veðrfölnir between its
// eyes; and Ratatoskr the squirrel, who runs up and down the trunk between the
// eagle and the dragon with the words each has for the other

///|
// the eagle on its perch: one mesh off the sculpting pipeline, its skin bound
// to it, turned on the spot to face along its branch
fn ygg_eagle(state : AppState, perch : Vec3F, heading : Vec3F) -> Unit {
  let plan = eag_skin_plan()
  let mesh = s_sink_upload(state, "ygg-eagle", capacity=9000, fn(
    sink : MeshSink,
  ) {
    eag_bird_write(sink, plan)
  })
  // the rest frame runs ahead along +x; a turn about y carries it onto the heading
  let yaw = s_atan2(0.0F - heading.z, heading.x)
  let id = s_spawn_mesh(
    state,
    mesh,
    perch,
    Vec3F::one(),
    s_v(0.0F, yaw, 0.0F),
    0xFFFFFF,
    label="eagle-vedrfolnir",
  )
  s_mat(state, id, 0.0F, 0.75F, scatter=0.25F)
  skin_bind(state, plan, "ygg-eagle-skin", id)
}

///|
// Ratatoskr on the trunk, head down the bark and belly to it, under a holder on
// the trunk's axis that turns one way while the squirrel runs down and the
// other while it runs up, so its head stays toward the way it goes. Its frame:
// out from the bark is +x, down the trunk is -y
fn ygg_ratatoskr(state : AppState) -> Unit {
  let holder = s_spawn(
    state,
    "orb",
    s_v(0.05F, 0.0F, -2.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0,
    label="ratatoskr-run",
  )
  engine_do(state, "opacityMode", [to_js(holder), to_js("hidden")])
  let mesh = folk_mesh_new()
  let back = fn(_share : Float) -> Int32 { 0xB0501E }
  let head = fn(_share : Float) -> Int32 { 0xC8602A }
  let ear = fn(_share : Float) -> Int32 { 0x8A3E18 }
  let dark = fn(_share : Float) -> Int32 { 0x0A0806 }
  let cream = fn(_share : Float) -> Int32 { 0xF2E8D4 }
  let half = 3.1415927F
  // the body: hips above, shoulders below
  let body = o_limb(
    mesh,
    [
      s_v(0.0F, 0.3F, 0.0F),
      s_v(0.0F, 0.16F, 0.0F),
      s_v(0.0F, 0.02F, 0.0F),
      s_v(0.0F, -0.1F, 0.0F),
    ],
    16,
    fn(t : Float) -> Float { 0.085F + 0.025F * s_sin(t * half) },
    16,
    0.4F,
    tint=back,
  )
  o_band(mesh, body, half, 1.15F, 4, 0xF2E8D4, 0.2F, lift=1.012F)
  // a round head on a short neck, its muzzle down the bark
  ignore(
    o_limb(
      mesh,
      [
        s_v(0.0F, -0.08F, 0.0F),
        s_v(-0.005F, -0.17F, 0.0F),
        s_v(-0.02F, -0.26F, 0.0F),
        s_v(-0.045F, -0.3F, 0.0F),
      ],
      12,
      fn(t : Float) -> Float { 0.03F + 0.05F * s_sin(t * half) },
      16,
      0.2F,
      tint=head,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [s_v(-0.045F, -0.3F, 0.0F), s_v(-0.05F, -0.318F, 0.0F)],
      3,
      fn(_t : Float) -> Float { 0.014F },
      8,
      0.1F,
      tint=fn(_share : Float) -> Int32 { 0x2A1A14 },
    ),
  )
  // the tail rises over its back, thick, with a white tip
  ignore(
    o_limb(
      mesh,
      [
        s_v(0.03F, 0.31F, 0.0F),
        s_v(0.11F, 0.42F, 0.0F),
        s_v(0.19F, 0.57F, 0.0F),
        s_v(0.22F, 0.74F, 0.0F),
        s_v(0.2F, 0.9F, 0.0F),
        s_v(0.14F, 1.0F, 0.0F),
      ],
      20,
      fn(t : Float) -> Float { 0.02F + 0.12F * s_sin(t * half) },
      16,
      0.3F,
      flat=0.8F,
      tint=fn(t : Float) -> Int32 {
        if t > 0.72F {
          0xF4EEE0
        } else {
          0xC8602A
        }
      },
    ),
  )
  for side in [1.0F, -1.0F] {
    // ears with tufts, standing up from the top of the head
    ignore(
      o_limb(
        mesh,
        [
          s_v(0.045F, -0.13F, side * 0.05F),
          s_v(0.075F, -0.1F, side * 0.07F),
          s_v(0.085F, -0.065F, side * 0.08F),
        ],
        6,
        fn(t : Float) -> Float { 0.03F * (1.0F - t) + 0.004F },
        10,
        0.1F,
        tint=ear,
      ),
    )
    ignore(
      o_limb(
        mesh,
        [s_v(-0.035F, -0.2F, side * 0.06F), s_v(-0.04F, -0.2F, side * 0.08F)],
        3,
        fn(_t : Float) -> Float { 0.017F },
        10,
        0.1F,
        tint=dark,
      ),
    )
    // the forelegs short and pale, the hind legs long and bent, feet on the bark
    ignore(
      o_limb(
        mesh,
        [s_v(-0.01F, -0.09F, side * 0.055F), s_v(-0.07F, -0.13F, side * 0.07F)],
        5,
        fn(t : Float) -> Float { 0.02F - 0.006F * t },
        8,
        0.1F,
        tint=cream,
      ),
    )
    ignore(
      o_limb(
        mesh,
        [
          s_v(0.0F, 0.24F, side * 0.065F),
          s_v(-0.06F, 0.3F, side * 0.08F),
          s_v(-0.1F, 0.22F, side * 0.085F),
        ],
        7,
        fn(t : Float) -> Float { 0.03F - 0.012F * t },
        8,
        0.1F,
        tint=back,
      ),
    )
  }
  let squirrel = s_spawn_mesh(
    state,
    folk_mesh_id(state, "ygg-ratatoskr", mesh),
    Vec3F::zero(),
    s_v(2.0F, 2.0F, 2.0F),
    Vec3F::zero(),
    0xFFFFFF,
    label="ratatoskr",
  )
  s_mat(state, squirrel, 0.0F, 0.8F, scatter=0.35F)
  engine_do(state, "parent", [to_js(squirrel), to_js(holder)])
  // the turn begins where the trunk faces the shot that looks at it
  let turns : Array[JsValue] = []
  for step in 0..<=24 {
    let share = if step <= 12 {
      Float::from_int(step) / 12.0F
    } else {
      Float::from_int(24 - step) / 12.0F
    }
    turns.push(
      s_key4(Float::from_int(step * 60), 0.0F, 1.92F + share * 12.566371F, 0.0F),
    )
  }
  s_track_keys(state, 90, holder, "rotation", "loop", "linear", YGG_LOOP, turns)
  let runs : Array[JsValue] = []
  for step in 0..<=48 {
    let share = if step <= 24 {
      s_smooth(Float::from_int(step) / 24.0F)
    } else {
      s_smooth(Float::from_int(48 - step) / 24.0F)
    }
    let height = 2.6F + share * 4.4F
    runs.push(
      s_key4(
        Float::from_int(step * 30),
        ygg_trunk_radius(height) + 0.17F,
        height,
        0.0F,
      ),
    )
  }
  s_track_keys(
    state,
    91,
    squirrel,
    "position",
    "loop",
    "linear",
    YGG_LOOP,
    runs,
  )
}
