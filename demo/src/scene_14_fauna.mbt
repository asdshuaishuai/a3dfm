///|
// The eagle in the ash's highest branches and the hawk Veðrfölnir between its
// eyes; and Ratatoskr the squirrel, who runs up and down the trunk between the
// eagle and the dragon with the words each has for the other

///|
fn ygg_eagle(state : AppState, perch : Vec3F, heading : Vec3F) -> Unit {
  let along = o_norm(s_v(heading.x, 0.0F, heading.z))
  let aside = o_norm(o_cross(s_v(0.0F, 1.0F, 0.0F), along))
  let mesh = folk_mesh_new()
  let at = fn(forward : Float, above : Float, across : Float) -> Vec3F {
    o_add(
      perch,
      o_add(
        o_add(o_scale(along, forward), s_v(0.0F, above, 0.0F)),
        o_scale(aside, across),
      ),
    )
  }
  let dark = fn(_share : Float) -> Int32 { 0x6E5A46 }
  let pale = fn(_share : Float) -> Int32 { 0xEAE4D6 }
  let yellow = fn(_share : Float) -> Int32 { 0xC8A23C }
  let talon = fn(_share : Float) -> Int32 { 0x3A3632 }
  ignore(
    o_limb(
      mesh,
      [
        at(-0.55F, 0.16F, 0.0F),
        at(-0.2F, 0.2F, 0.0F),
        at(0.15F, 0.26F, 0.0F),
        at(0.4F, 0.4F, 0.0F),
      ],
      12,
      fn(t : Float) -> Float {
        0.06F + 0.24F * o_pow(s_sin(t * 3.1415927F), 0.6F)
      },
      16,
      1.0F,
      tint=dark,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [
        at(0.36F, 0.38F, 0.0F),
        at(0.44F, 0.58F, 0.0F),
        at(0.42F, 0.76F, 0.0F),
        at(0.48F, 0.88F, 0.0F),
      ],
      12,
      fn(t : Float) -> Float { 0.17F - 0.07F * t },
      16,
      1.0F,
      tint=dark,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(0.44F, 0.84F, 0.0F), at(0.5F, 0.95F, 0.0F), at(0.6F, 0.98F, 0.0F)],
      9,
      fn(t : Float) -> Float { 0.08F + 0.075F * s_sin(t * 3.1415927F) },
      16,
      1.0F,
      tint=pale,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(0.6F, 0.95F, 0.0F), at(0.74F, 0.93F, 0.0F), at(0.8F, 0.87F, 0.0F)],
      7,
      fn(t : Float) -> Float { 0.055F * (1.0F - t) + 0.004F },
      10,
      0.5F,
      flat=0.8F,
      tint=yellow,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(-0.5F, 0.14F, 0.0F), at(-1.2F, 0.02F, 0.0F)],
      7,
      fn(t : Float) -> Float { 0.19F + 0.05F * t },
      12,
      1.0F,
      flat=0.07F,
      tint=pale,
    ),
  )
  for side in [1.0F, -1.0F] {
    ignore(
      o_limb(
        mesh,
        [
          at(0.22F, 0.42F, side * 0.24F),
          at(-0.1F, 0.36F, side * 0.34F),
          at(-0.5F, 0.22F, side * 0.27F),
          at(-0.95F, 0.05F, side * 0.14F),
        ],
        12,
        fn(t : Float) -> Float { 0.2F * o_pow(1.0F - t, 0.8F) + 0.02F },
        14,
        1.0F,
        flat=0.35F,
        boxy=0.3F,
        tint=dark,
      ),
    )
    ignore(
      o_limb(
        mesh,
        [at(0.2F, 0.2F, side * 0.12F), at(0.24F, 0.0F, side * 0.13F)],
        5,
        fn(t : Float) -> Float { 0.028F - 0.006F * t },
        8,
        0.3F,
        tint=yellow,
      ),
    )
    for claw in 0..<3 {
      let turn = (Float::from_int(claw) - 1.0F) * 0.5F
      let tip = o_add(
        at(0.24F, 0.0F, side * 0.13F),
        o_add(
          o_scale(along, 0.1F * s_cos(turn)),
          o_scale(aside, 0.1F * s_sin(turn)),
        ),
      )
      ignore(
        o_limb(
          mesh,
          [
            at(0.24F, 0.0F, side * 0.13F),
            tip,
            o_sub(tip, s_v(0.0F, 0.05F, 0.0F)),
          ],
          5,
          fn(t : Float) -> Float { 0.013F * (1.0F - t) + 0.002F },
          6,
          0.2F,
          tint=talon,
        ),
      )
    }
  }
  // Veðrfölnir, the weather-bleached hawk, between the eagle's eyes: blue-grey
  // against the white of the head
  let bleached = fn(_share : Float) -> Int32 { 0x6E7C8C }
  ignore(
    o_limb(
      mesh,
      [at(0.36F, 1.05F, 0.0F), at(0.52F, 1.08F, 0.0F), at(0.66F, 1.11F, 0.0F)],
      8,
      fn(t : Float) -> Float { 0.04F + 0.022F * s_sin(t * 3.1415927F) },
      12,
      0.3F,
      tint=bleached,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(0.68F, 1.13F, 0.0F), at(0.75F, 1.145F, 0.0F)],
      4,
      fn(t : Float) -> Float { 0.05F - 0.022F * t },
      12,
      0.2F,
      tint=bleached,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(0.76F, 1.135F, 0.0F), at(0.81F, 1.12F, 0.0F)],
      3,
      fn(t : Float) -> Float { 0.014F * (1.0F - t) + 0.002F },
      6,
      0.1F,
      tint=talon,
    ),
  )
  ignore(
    o_limb(
      mesh,
      [at(0.34F, 1.05F, 0.0F), at(0.2F, 1.03F, 0.0F)],
      4,
      fn(t : Float) -> Float { 0.032F + 0.01F * t },
      8,
      0.2F,
      flat=0.3F,
      tint=bleached,
    ),
  )
  for side in [1.0F, -1.0F] {
    ignore(
      o_limb(
        mesh,
        [at(0.52F, 1.08F, side * 0.042F), at(0.3F, 1.05F, side * 0.05F)],
        4,
        fn(t : Float) -> Float { 0.03F - 0.016F * t },
        8,
        0.2F,
        flat=0.4F,
        tint=bleached,
      ),
    )
  }
  let id = s_spawn_mesh(
    state,
    folk_mesh_id(state, "ygg-eagle", mesh),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="eagle-vedrfolnir",
  )
  s_mat(state, id, 0.0F, 0.7F, emissive=0.1F, scatter=0.2F)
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
