///|
const RAIN_LOOP : Int32 = 1080

///|
fn rain_hash(a : Int32, b : Int32, seed : Int32) -> Float {
  let n = (a * 374761393 + b * 668265263 + seed * 1442695041) & 0x7FFFFFFF
  Float::from_int(n % 10007) / 10007.0F
}

///|
fn rain_asphalt(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "rain-asphalt",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() {
      // one integer a byte channel, as uploadTexture takes them: a packed pixel is a
      // quarter of the length and a negative integer, and the upload is refused
      let pixels : Array[Int32] = []
      for y in 0..<256 {
        for x in 0..<256 {
          let grain = rain_hash(x, y, 15)
          let seam = if x % 64 == 0 || y % 64 == 0 { 0.72F } else { 1.0F }
          let value = ((24.0F + grain * 17.0F) * seam).to_int()
          pixels.push(value)
          pixels.push(value + 2)
          pixels.push(value + 5)
          pixels.push(255)
        }
      }
      pixels
    },
  )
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
  mesh_id : Int32,
  pos : Vec3F,
  scale : Vec3F,
  rot : Vec3F,
  color : Int32,
  label : String,
) -> Int32 {
  let id = s_spawn_mesh(state, mesh_id, pos, scale, rot, color, label~)
  engine_do(state, "parent", [to_js(id), to_js(parent)])
  id
}

///|
fn rain_car_body_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-maybach-body", fn(sink : MeshSink) {
    let stations : Array[(Float, Float, Float, Float)] = [
      (-1.58, 0.34, 0.37, 0.11),
      (-1.43, 0.57, 0.40, 0.17),
      (-1.08, 0.70, 0.42, 0.21),
      (-0.48, 0.73, 0.43, 0.23),
      (0.18, 0.73, 0.43, 0.23),
      (0.78, 0.70, 0.42, 0.22),
      (1.22, 0.64, 0.40, 0.19),
      (1.47, 0.51, 0.38, 0.15),
      (1.58, 0.31, 0.36, 0.10),
    ]
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for (z, width, centre, height) in stations {
      let middle = s_v(0.0F, centre, z)
      rings.push(
        s_ring(
          middle,
          s_v(1.0F, 0.0F, 0.0F),
          s_v(0.0F, 1.0F, 0.0F),
          width,
          height,
          24,
          4,
        ),
      )
      backs.push(middle)
    }
    s_loft(sink, rings, backs, true, fn(_i, _j) { (0.0F, 0.0F) })
  })
}

///|
fn rain_car_cabin_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-maybach-cabin", fn(sink : MeshSink) {
    let stations : Array[(Float, Float, Float, Float)] = [
      (-0.92, 0.34, 0.61, 0.10),
      (-0.62, 0.53, 0.70, 0.18),
      (-0.18, 0.60, 0.75, 0.23),
      (0.30, 0.60, 0.75, 0.23),
      (0.72, 0.53, 0.70, 0.18),
      (1.02, 0.34, 0.61, 0.10),
    ]
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for (z, width, centre, height) in stations {
      let middle = s_v(0.0F, centre, z)
      rings.push(
        s_ring(
          middle,
          s_v(1.0F, 0.0F, 0.0F),
          s_v(0.0F, 1.0F, 0.0F),
          width,
          height,
          24,
          4,
        ),
      )
      backs.push(middle)
    }
    s_loft(sink, rings, backs, true, fn(_i, _j) { (0.0F, 0.0F) })
  })
}

///|
fn rain_coat_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-coat", fn(sink : MeshSink) {
    let stations : Array[(Float, Float, Float)] = [
      (0.42, 0.34, 0.25),
      (0.72, 0.30, 0.22),
      (1.08, 0.28, 0.21),
      (1.34, 0.34, 0.23),
      (1.48, 0.25, 0.18),
    ]
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for (y, width, depth) in stations {
      let middle = s_v(0.0F, y, 0.0F)
      rings.push(
        s_ring(
          middle,
          s_v(1.0F, 0.0F, 0.0F),
          s_v(0.0F, 0.0F, 1.0F),
          width,
          depth,
          18,
          4,
        ),
      )
      backs.push(middle)
    }
    s_loft(sink, rings, backs, true, fn(_i, _j) { (0.0F, 0.0F) })
    for side in [-1.0F, 1.0F] {
      s_hose(
        sink,
        [
          s_v(side * 0.30, 1.36, 0.0F),
          s_v(side * 0.36, 1.08, 0.01F),
          s_v(side * 0.34, 0.78, 0.05F),
        ],
        [0.105, 0.09, 0.075],
        10,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
    }
  })
}

///|
fn rain_trousers_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-trousers", fn(sink : MeshSink) {
    for side in [-1.0F, 1.0F] {
      s_hose(
        sink,
        [
          s_v(side * 0.13, 0.72, 0.0F),
          s_v(side * 0.14, 0.38, 0.01F),
          s_v(side * 0.15, 0.06, 0.03F),
        ],
        [0.12, 0.105, 0.085],
        10,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
    }
  })
}

///|
fn rain_car(state : AppState, road_y : Float) -> Int32 {
  let root = s_spawn(
    state,
    "cube",
    s_v(0.0F, road_y, 1.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0x000000,
    label="迈巴赫 · 别回头",
  )
  engine_do(state, "opacityMode", [to_js(root), to_js("hidden")])
  let beam_mesh = s_build_cylinder(state, 0.04F, 0.42F, 3.2F, 20)
  for side in [-1.0F, 1.0F] {
    let beam = rain_mesh_part(
      state,
      root,
      beam_mesh,
      s_v(side * 0.46F, 0.46F, -3.05F),
      Vec3F::one(),
      s_v(-1.5707963F, 0.0F, 0.0F),
      0xD9ECFF,
      "maybach-headlight-beam",
    )
    engine_do(state, "opacity", [to_js(beam), to_js(0.055F)])
    engine_do(state, "opacityMode", [to_js(beam), to_js("additive")])
    s_mat(state, beam, 0.0F, 0.4F, emissive=1.1F)
  }
  let body = rain_mesh_part(
    state,
    root,
    rain_car_body_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x171C25,
    "maybach-body",
  )
  s_mat(state, body, 0.72F, 0.19F, clearcoat=1.0F, emissive=0.008F)
  let cabin = rain_mesh_part(
    state,
    root,
    rain_car_cabin_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x182332,
    "maybach-cabin",
  )
  s_mat(state, cabin, 0.22F, 0.06F, clearcoat=1.0F)
  engine_do(state, "transmission", [to_js(cabin), to_js(0.28F)])
  engine_do(state, "opacity", [to_js(cabin), to_js(0.78F)])
  let grill = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 0.36F, -1.49F),
    s_v(0.48F, 0.13F, 0.025F),
    Vec3F::zero(),
    0x353B43,
    "maybach-grille",
  )
  s_mat(state, grill, 0.9F, 0.2F)
  for bar in 0..<7 {
    let slat = rain_part(
      state,
      root,
      "cube",
      s_v(-0.36F + Float::from_int(bar) * 0.12F, 0.36F, -1.518F),
      s_v(0.012F, 0.11F, 0.012F),
      Vec3F::zero(),
      0xAAB2BD,
      "maybach-grille-slat",
    )
    s_mat(state, slat, 0.95F, 0.16F)
  }
  for side in [-1.0F, 1.0F] {
    for axle in [-0.92F, 0.94F] {
      let wheel = rain_mesh_part(
        state,
        root,
        s_build_torus(state, 0.18F, 0.065F, 28, 12),
        s_v(side * 0.72F, 0.23F, axle),
        Vec3F::one(),
        s_v(0.0F, 0.0F, 1.5707963F),
        0x050608,
        "maybach-wheel",
      )
      s_mat(state, wheel, 0.05F, 0.78F)
      let hub = rain_part(
        state,
        root,
        "cylinder",
        s_v(side * 0.80F, 0.23F, axle),
        s_v(0.13F, 0.015F, 0.13F),
        s_v(0.0F, 0.0F, 1.5707963F),
        0x7C838D,
        "maybach-wheel-rim",
      )
      s_mat(state, hub, 0.95F, 0.16F)
      for spoke in 0..<5 {
        let angle = 6.2831853F * Float::from_int(spoke) / 5.0F
        let bar = rain_part(
          state,
          root,
          "cube",
          s_v(
            side * 0.815F,
            0.23F + s_cos(angle) * 0.07F,
            axle + s_sin(angle) * 0.07F,
          ),
          s_v(0.018F, 0.115F, 0.022F),
          s_v(angle, 0.0F, 0.0F),
          0xAAB2BD,
          "maybach-spoke",
        )
        s_mat(state, bar, 0.92F, 0.2F)
      }
    }
    let head = rain_part(
      state,
      root,
      "cube",
      s_v(side * 0.49F, 0.47F, -1.5F),
      s_v(0.17F, 0.075F, 0.025F),
      Vec3F::zero(),
      0xE8F3FF,
      "maybach-headlight",
    )
    s_mat(state, head, 0.0F, 0.15F, emissive=4.0F)
    let tail = rain_part(
      state,
      root,
      "cube",
      s_v(side * 0.5F, 0.45F, 1.49F),
      s_v(0.16F, 0.065F, 0.025F),
      Vec3F::zero(),
      0xFF1420,
      "maybach-taillight",
    )
    s_mat(state, tail, 0.0F, 0.2F, emissive=3.6F)
  }
  for side in [-1.0F, 1.0F] {
    let trim = rain_part(
      state,
      root,
      "cube",
      s_v(side * 0.735F, 0.39F, 0.0F),
      s_v(0.014F, 0.022F, 1.28F),
      Vec3F::zero(),
      0xB7C0CC,
      "maybach-chrome-trim",
    )
    s_mat(state, trim, 0.96F, 0.14F)
    let mirror = rain_part(
      state,
      root,
      "orb",
      s_v(side * 0.69F, 0.72F, -0.48F),
      s_v(0.09F, 0.045F, 0.12F),
      Vec3F::zero(),
      0x111722,
      "maybach-mirror",
    )
    s_mat(state, mirror, 0.72F, 0.12F, clearcoat=1.0F)
    for pillar in [-0.52F, 0.52F] {
      let frame = rain_part(
        state,
        root,
        "cube",
        s_v(side * 0.585F, 0.75F, pillar),
        s_v(0.018F, 0.23F, 0.028F),
        s_v(-0.18F, 0.0F, 0.0F),
        0x090D14,
        "maybach-window-pillar",
      )
      s_mat(state, frame, 0.68F, 0.18F)
    }
  }
  let ornament = rain_part(
    state,
    root,
    "cylinder",
    s_v(0.0F, 0.66F, -1.02F),
    s_v(0.018F, 0.07F, 0.018F),
    Vec3F::zero(),
    0xD5DCE5,
    "maybach-hood-ornament",
  )
  s_mat(state, ornament, 0.98F, 0.1F)
  let plate = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 0.31F, 1.515F),
    s_v(0.26F, 0.075F, 0.015F),
    Vec3F::zero(),
    0xC8D0D8,
    "maybach-plate",
  )
  s_mat(state, plate, 0.1F, 0.5F, emissive=0.08F)
  let interior = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 0.73F, 0.12F),
    s_v(0.24F, 0.12F, 0.28F),
    Vec3F::zero(),
    0xC79A61,
    "驾驶舱里的暖光",
  )
  s_mat(state, interior, 0.0F, 0.4F, emissive=0.75F)
  let rim = s_place_lamp(
    state,
    s_v(-1.7F, 1.35F, 0.9F),
    0.02F,
    0x79B8FF,
    2.6F,
    "maybach-rim-light",
  )
  engine_do(state, "parent", [to_js(rim), to_js(root)])
  engine_do(state, "opacityMode", [to_js(rim), to_js("hidden")])
  root
}

///|
fn rain_person(
  state : AppState,
  pos : Vec3F,
  coat : Int32,
  scale : Float,
  label : String,
) -> Int32 {
  let root = s_spawn(
    state,
    "cube",
    pos,
    Vec3F::one(),
    Vec3F::zero(),
    coat,
    label~,
  )
  engine_do(state, "opacityMode", [to_js(root), to_js("hidden")])
  let torso = rain_mesh_part(
    state,
    root,
    rain_coat_mesh(state),
    Vec3F::zero(),
    s_v(scale, scale, scale),
    Vec3F::zero(),
    coat,
    label,
  )
  s_mat(state, torso, 0.0F, 0.82F, emissive=0.025F)
  let trousers = rain_mesh_part(
    state,
    root,
    rain_trousers_mesh(state),
    Vec3F::zero(),
    s_v(scale, scale, scale),
    Vec3F::zero(),
    0x11141A,
    label,
  )
  s_mat(state, trousers, 0.0F, 0.9F)
  let seam = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 0.98F * scale, 0.232F * scale),
    s_v(0.012F * scale, 0.78F * scale, 0.012F * scale),
    Vec3F::zero(),
    0x090C11,
    label,
  )
  s_mat(state, seam, 0.0F, 0.9F)
  let belt = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 0.91F * scale, 0.238F * scale),
    s_v(0.48F * scale, 0.045F * scale, 0.018F * scale),
    Vec3F::zero(),
    0x0A0D13,
    label,
  )
  s_mat(state, belt, 0.05F, 0.62F)
  let collar = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 1.45F * scale, 0.16F * scale),
    s_v(0.30F * scale, 0.06F * scale, 0.12F * scale),
    Vec3F::zero(),
    coat,
    label,
  )
  s_mat(state, collar, 0.0F, 0.8F)
  let head = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 1.63F * scale, 0.0F),
    s_v(0.17F * scale, 0.21F * scale, 0.17F * scale),
    Vec3F::zero(),
    0xB89B87,
    label,
  )
  s_mat(state, head, 0.0F, 0.76F)
  let hair = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 1.70F * scale, 0.045F * scale),
    s_v(0.175F * scale, 0.15F * scale, 0.17F * scale),
    Vec3F::zero(),
    0x17191E,
    label,
  )
  s_mat(state, hair, 0.0F, 0.92F)
  for side in [-1.0F, 1.0F] {
    let hand = rain_part(
      state,
      root,
      "orb",
      s_v(side * 0.34F * scale, 0.76F * scale, 0.05F * scale),
      s_v(0.07F * scale, 0.09F * scale, 0.065F * scale),
      Vec3F::zero(),
      0xB89B87,
      label,
    )
    s_mat(state, hand, 0.0F, 0.78F)
    let shoe = rain_part(
      state,
      root,
      "cube",
      s_v(side * 0.15F * scale, 0.045F * scale, -0.035F * scale),
      s_v(0.10F * scale, 0.055F * scale, 0.18F * scale),
      Vec3F::zero(),
      0x0B0D12,
      label,
    )
    s_mat(state, shoe, 0.05F, 0.42F)
  }
  root
}

///|
fn rain_odin_cloak_mesh(state : AppState) -> Int32 {
  s_sink_upload(state, "rain-odin-cloak", fn(sink : MeshSink) {
    let rows : Array[(Float, Float, Float, Float)] = [
      (0.12, 0.82, 0.52, 0.00),
      (0.55, 0.70, 0.44, 0.02),
      (1.10, 0.55, 0.34, 0.04),
      (1.65, 0.48, 0.30, 0.06),
      (2.15, 0.58, 0.32, 0.08),
      (2.60, 0.72, 0.34, 0.10),
      (2.78, 0.54, 0.28, 0.12),
    ]
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    for (y, width, depth, drift) in rows {
      let ring : Array[Vec3F] = []
      for j in 0..<28 {
        let angle = 6.2831853F * Float::from_int(j) / 28.0F
        let hem = if y < 0.2F {
          0.16F * s_abs(s_sin(angle * 3.0F)) +
          0.08F * s_abs(s_cos(angle * 5.0F))
        } else {
          0.0F
        }
        ring.push(
          s_v(s_cos(angle) * width, y + hem, drift + s_sin(angle) * depth),
        )
      }
      rings.push(ring)
      backs.push(s_v(0.0F, y, drift))
    }
    s_loft(sink, rings, backs, true, fn(i, j) {
      (Float::from_int(j) / 28.0F, Float::from_int(i) / 6.0F)
    })
  })
}

///|
fn rain_horse_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-odin-horse",
    fn(sink : MeshSink) {
      let stations : Array[(Float, Float, Float, Float)] = [
        (-0.92, 0.16, 0.72, 0.20),
        (-0.62, 0.27, 0.76, 0.30),
        (-0.18, 0.32, 0.80, 0.36),
        (0.28, 0.31, 0.80, 0.36),
        (0.68, 0.24, 0.76, 0.29),
        (0.90, 0.14, 0.72, 0.18),
      ]
      let rings : Array[Array[Vec3F]] = []
      let backs : Array[Vec3F] = []
      for (z, width, centre, height) in stations {
        let middle = s_v(0.0F, centre, z)
        rings.push(
          s_ring(
            middle,
            s_v(1.0F, 0.0F, 0.0F),
            s_v(0.0F, 1.0F, 0.0F),
            width,
            height,
            18,
            2,
          ),
        )
        backs.push(middle)
      }
      s_loft(sink, rings, backs, true, fn(_i, _j) { (0.0F, 0.0F) })
      s_hose(
        sink,
        [
          s_v(0.0F, 0.92F, -0.58F),
          s_v(0.0F, 1.22F, -0.78F),
          s_v(0.0F, 1.47F, -0.96F),
        ],
        [0.18, 0.14, 0.105],
        12,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
      s_ball(
        sink,
        s_v(0.0F, 1.49F, -1.08F),
        s_v(0.14F, 0.16F, 0.29F),
        s_rot_identity(),
        14,
        8,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
      for side in [-1.0F, 1.0F] {
        for axle in [-0.58F, 0.58F] {
          s_hose(
            sink,
            [
              s_v(side * 0.22F, 0.72F, axle),
              s_v(side * 0.25F, 0.36F, axle + 0.04F),
              s_v(side * 0.24F, 0.05F, axle - 0.02F),
            ],
            [0.075, 0.055, 0.045],
            8,
            fn(_i, _j) { (0.0F, 0.0F) },
          )
        }
      }
      s_hose(
        sink,
        [
          s_v(0.0F, 0.86F, 0.82F),
          s_v(0.0F, 0.58F, 1.02F),
          s_v(0.0F, 0.30F, 1.10F),
        ],
        [0.07, 0.05, 0.025],
        8,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
      s_hose(
        sink,
        [
          s_v(0.0F, 1.12F, 0.05F),
          s_v(0.0F, 1.52F, 0.08F),
          s_v(0.0F, 1.82F, 0.02F),
        ],
        [0.20, 0.16, 0.12],
        12,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
      s_ball(
        sink,
        s_v(0.0F, 1.96F, 0.0F),
        s_v(0.13F, 0.16F, 0.13F),
        s_rot_identity(),
        12,
        8,
        fn(_i, _j) { (0.0F, 0.0F) },
      )
    },
    capacity=12000,
  )
}

///|
fn rain_odin(state : AppState, road_y : Float) -> Int32 {
  let root = s_spawn(
    state,
    "cube",
    s_v(0.0F, road_y, -6.2F),
    Vec3F::one(),
    Vec3F::zero(),
    0x05070B,
    label="奥丁 · 雨中的神",
  )
  engine_do(state, "opacityMode", [to_js(root), to_js("hidden")])
  let cloak = rain_mesh_part(
    state,
    root,
    rain_odin_cloak_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x070A10,
    "odin-cloak",
  )
  s_mat(state, cloak, 0.16F, 0.68F, emissive=0.012F)
  let cloak_rim = rain_mesh_part(
    state,
    root,
    rain_odin_cloak_mesh(state),
    Vec3F::zero(),
    s_v(1.015F, 1.008F, 1.015F),
    Vec3F::zero(),
    0x27455F,
    "odin-cloak-rim",
  )
  engine_do(state, "opacity", [to_js(cloak_rim), to_js(0.06F)])
  engine_do(state, "opacityMode", [to_js(cloak_rim), to_js("additive")])
  s_mat(state, cloak_rim, 0.0F, 0.5F, emissive=0.45F)
  let shoulders = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 2.68F, 0.08F),
    s_v(0.76F, 0.20F, 0.34F),
    Vec3F::zero(),
    0x0B1019,
    "odin-shoulders",
  )
  s_mat(state, shoulders, 0.28F, 0.5F, clearcoat=0.25F)
  let head = rain_part(
    state,
    root,
    "cylinder",
    s_v(0.0F, 3.10F, 0.0F),
    s_v(0.23F, 0.24F, 0.22F),
    Vec3F::zero(),
    0x7C899B,
    "odin-helm",
  )
  s_mat(state, head, 0.82F, 0.26F, clearcoat=0.35F)
  let crown = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 3.34F, 0.0F),
    s_v(0.20F, 0.12F, 0.19F),
    Vec3F::zero(),
    0x697687,
    "odin-helm-crown",
  )
  s_mat(state, crown, 0.86F, 0.22F)
  let brow = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 3.20F, 0.205F),
    s_v(0.25F, 0.028F, 0.035F),
    Vec3F::zero(),
    0xAAB5C4,
    "odin-brow",
  )
  s_mat(state, brow, 0.9F, 0.18F)
  let nose = rain_part(
    state,
    root,
    "cube",
    s_v(0.0F, 3.06F, 0.225F),
    s_v(0.035F, 0.22F, 0.03F),
    Vec3F::zero(),
    0x9AA6B6,
    "odin-nose-guard",
  )
  s_mat(state, nose, 0.88F, 0.2F)
  let clasp = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 2.58F, 0.36F),
    s_v(0.075F, 0.075F, 0.025F),
    Vec3F::zero(),
    0x9EDCFF,
    "odin-clasp",
  )
  s_mat(state, clasp, 0.4F, 0.12F, emissive=2.2F)
  let spear = rain_part(
    state,
    root,
    "cylinder",
    s_v(0.82F, 1.62F, 0.0F),
    s_v(0.025F, 1.7F, 0.025F),
    Vec3F::zero(),
    0x8895A6,
    "gungnir",
  )
  s_mat(state, spear, 0.9F, 0.2F, emissive=0.12F)
  let eye = rain_part(
    state,
    root,
    "orb",
    s_v(0.0F, 3.1F, 0.205F),
    s_v(0.045F, 0.018F, 0.018F),
    Vec3F::zero(),
    0x9EDCFF,
    "odin-eye",
  )
  s_mat(state, eye, 0.0F, 0.1F, emissive=4.0F)
  let halo = s_place_lamp(
    state,
    s_v(0.0F, 3.0F, 0.25F),
    0.025F,
    0x8ECBFF,
    3.0F,
    "odin-light",
  )
  engine_do(state, "parent", [to_js(halo), to_js(root)])
  root
}

///|
fn rain_riders(state : AppState, road_y : Float) -> Unit {
  let horse = rain_horse_mesh(state)
  for index in 0..<8 {
    let side = if index % 2 == 0 { -1.0F } else { 1.0F }
    let z = -3.6F - Float::from_int(index / 2) * 1.1F
    let pos = s_v(
      side * (1.25F + Float::from_int(index / 2) * 0.16F),
      road_y,
      z,
    )
    let rider = rain_mesh_part(
      state,
      0,
      horse,
      pos,
      s_v(0.92F, 0.92F, 0.92F),
      s_v(0.0F, if side < 0.0F { -0.08F } else { 0.08F }, 0.0F),
      0x020306,
      "奥丁的八骑",
    )
    s_mat(state, rider, 0.08F, 0.86F, emissive=0.006F)
    let length = 120 + index % 3 * 10
    s_track_keys(
      state,
      50 + index,
      rider,
      "position",
      "loop",
      "smooth",
      length,
      [
        s_key4(0.0F, pos.x, pos.y, pos.z),
        s_key4(
          Float::from_int(length / 4),
          pos.x,
          pos.y + 0.018F,
          pos.z - 0.035F,
        ),
        s_key4(Float::from_int(length / 2), pos.x, pos.y, pos.z),
        s_key4(
          Float::from_int(length * 3 / 4),
          pos.x,
          pos.y + 0.012F,
          pos.z + 0.03F,
        ),
        s_key4(Float::from_int(length), pos.x, pos.y, pos.z),
      ],
    )
  }
}

///|
fn rain_quad(
  sink : MeshSink,
  a : Vec3F,
  b : Vec3F,
  c : Vec3F,
  d : Vec3F,
  normal : Vec3F,
) -> Unit {
  let base = sink.cursor / 8
  s_sink_vertex(sink, a, normal, 0.0F, 0.0F)
  s_sink_vertex(sink, b, normal, 1.0F, 0.0F)
  s_sink_vertex(sink, c, normal, 1.0F, 1.0F)
  s_sink_vertex(sink, d, normal, 0.0F, 1.0F)
  s_sink_tri(sink, base, base + 1, base + 2)
  s_sink_tri(sink, base, base + 2, base + 3)
}

///|
fn rain_box(sink : MeshSink, centre : Vec3F, size : Vec3F) -> Unit {
  let hx = size.x / 2.0F
  let hy = size.y / 2.0F
  let hz = size.z / 2.0F
  let x = centre.x
  let y = centre.y
  let z = centre.z
  rain_quad(
    sink,
    s_v(x - hx, y - hy, z + hz),
    s_v(x + hx, y - hy, z + hz),
    s_v(x + hx, y + hy, z + hz),
    s_v(x - hx, y + hy, z + hz),
    s_v(0.0F, 0.0F, 1.0F),
  )
  rain_quad(
    sink,
    s_v(x + hx, y - hy, z - hz),
    s_v(x - hx, y - hy, z - hz),
    s_v(x - hx, y + hy, z - hz),
    s_v(x + hx, y + hy, z - hz),
    s_v(0.0F, 0.0F, -1.0F),
  )
  rain_quad(
    sink,
    s_v(x + hx, y - hy, z + hz),
    s_v(x + hx, y - hy, z - hz),
    s_v(x + hx, y + hy, z - hz),
    s_v(x + hx, y + hy, z + hz),
    s_v(1.0F, 0.0F, 0.0F),
  )
  rain_quad(
    sink,
    s_v(x - hx, y - hy, z - hz),
    s_v(x - hx, y - hy, z + hz),
    s_v(x - hx, y + hy, z + hz),
    s_v(x - hx, y + hy, z - hz),
    s_v(-1.0F, 0.0F, 0.0F),
  )
  rain_quad(
    sink,
    s_v(x - hx, y + hy, z + hz),
    s_v(x + hx, y + hy, z + hz),
    s_v(x + hx, y + hy, z - hz),
    s_v(x - hx, y + hy, z - hz),
    s_v(0.0F, 1.0F, 0.0F),
  )
  rain_quad(
    sink,
    s_v(x - hx, y - hy, z - hz),
    s_v(x + hx, y - hy, z - hz),
    s_v(x + hx, y - hy, z + hz),
    s_v(x - hx, y - hy, z + hz),
    s_v(0.0F, -1.0F, 0.0F),
  )
}

///|
fn rain_building(index : Int32) -> (Vec3F, Vec3F) {
  let x = -15.5F +
    Float::from_int(index) * 1.45F +
    (rain_hash(index, 1, 101) - 0.5F) * 0.7F
  let z = -17.0F - rain_hash(index, 2, 102) * 10.0F
  let width = 0.85F + rain_hash(index, 3, 103) * 1.35F
  let depth = 0.9F + rain_hash(index, 4, 104) * 1.8F
  let height = 3.8F + rain_hash(index, 5, 105) * 5.8F
  (s_v(x, -3.0F + height / 2.0F, z), s_v(width, height, depth))
}

///|
fn rain_city_buildings_mesh(state : AppState) -> Int32 {
  s_sink_upload(
    state,
    "rain-city-buildings",
    fn(sink : MeshSink) {
      for index in 0..<22 {
        let (centre, size) = rain_building(index)
        rain_box(sink, centre, size)
      }
    },
    capacity=2000,
  )
}

///|
fn rain_city_windows_mesh(
  state : AppState,
  key : String,
  seed : Int32,
  warm : Bool,
) -> Int32 {
  s_sink_upload(
    state,
    key,
    fn(sink : MeshSink) {
      for index in 0..<22 {
        let (centre, size) = rain_building(index)
        let columns = 2 + (rain_hash(index, 6, seed) * 2.0F).to_int()
        let rows = 4 + (rain_hash(index, 7, seed) * 5.0F).to_int()
        for row in 0..<rows {
          for column in 0..<columns {
            if rain_hash(index * 100 + row * 10 + column, 8, seed) < 0.46 {
              continue
            }
            let wx = centre.x -
              size.x * 0.34F +
              Float::from_int(column) *
              size.x *
              0.68F /
              Float::from_int(columns - 1)
            let wy = centre.y -
              size.y * 0.38F +
              Float::from_int(row) * size.y * 0.76F / Float::from_int(rows - 1)
            let lit = rain_hash(index * 100 + row * 10 + column, 9, seed) > 0.5F
            if lit == warm {
              rain_box(
                sink,
                s_v(wx, wy, centre.z + size.z / 2.0F + 0.012F),
                s_v(0.11F, 0.16F, 0.025F),
              )
            }
          }
        }
      }
    },
    capacity=12000,
  )
}

///|
fn rain_city(state : AppState) -> Unit {
  let buildings = s_spawn_mesh(
    state,
    rain_city_buildings_mesh(state),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x0A101A,
    label="远处城市建筑",
  )
  s_mat(state, buildings, 0.05F, 0.94F)
  let warm = s_spawn_mesh(
    state,
    rain_city_windows_mesh(state, "rain-city-warm", 111, true),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFC98A,
    label="城市暖色窗灯",
  )
  engine_do(state, "opacity", [to_js(warm), to_js(0.72F)])
  engine_do(state, "opacityMode", [to_js(warm), to_js("additive")])
  s_mat(state, warm, 0.0F, 0.4F, emissive=1.65F)
  let cool = s_spawn_mesh(
    state,
    rain_city_windows_mesh(state, "rain-city-cool", 131, false),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8FC8FF,
    label="城市冷色窗灯",
  )
  engine_do(state, "opacity", [to_js(cool), to_js(0.58F)])
  engine_do(state, "opacityMode", [to_js(cool), to_js("additive")])
  s_mat(state, cool, 0.0F, 0.4F, emissive=1.35F)
}

///|
fn rain_lines_mesh(state : AppState, key : String, seed : Int32) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let points : Array[JsValue] = []
  for index in 0..<220 {
    let x = -6.0F + rain_hash(index, 1, seed) * 12.0F
    let y = rain_hash(index, 2, seed) * 7.5F
    let z = -14.0F + rain_hash(index, 3, seed) * 24.0F
    let length = 0.22F + rain_hash(index, 4, seed) * 0.42F
    points.push(to_js(js_array_from([x, y, z])))
    points.push(to_js(js_array_from([x - 0.035F, y - length, z + 0.02F])))
    points.push(to_js(js_array_from([x, y + 1.5F, z])))
    points.push(
      to_js(js_array_from([x - 0.035F, y + 1.5F - length, z + 0.02F])),
    )
  }
  let spec = js_object_new()
  js_set(spec, "kind", to_js("lines"))
  js_set(spec, "points", to_js(js_array_from(points)))
  let id = js_int(call_engine(state, "buildMesh", [to_js(spec)]), "id")
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn rain_streaks(state : AppState) -> Unit {
  let near = s_spawn_mesh(
    state,
    rain_lines_mesh(state, "rain-lines-near", 81),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xB8D8F2,
    label="近景雨丝",
  )
  engine_do(state, "lineWidth", [to_js(near), to_js(1.15F)])
  engine_do(state, "opacity", [to_js(near), to_js(0.20F)])
  engine_do(state, "opacityMode", [to_js(near), to_js("additive")])
  s_mat(state, near, 0.0F, 0.3F, emissive=1.4F)
  let far = s_spawn_mesh(
    state,
    rain_lines_mesh(state, "rain-lines-far", 91),
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8FB4D6,
    label="远景雨丝",
  )
  engine_do(state, "lineWidth", [to_js(far), to_js(0.75F)])
  engine_do(state, "opacity", [to_js(far), to_js(0.12F)])
  engine_do(state, "opacityMode", [to_js(far), to_js("additive")])
  s_mat(state, far, 0.0F, 0.35F, emissive=1.0F)
  s_track_keys(state, 6, near, "position", "loop", "linear", 45, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(45.0F, 0.0F, -1.5F, 0.0F),
  ])
  s_track_keys(state, 7, far, "position", "loop", "linear", 38, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(38.0F, 0.0F, -1.5F, 0.0F),
  ])
}

///|
fn rain_bridge(state : AppState, asphalt : Int32) -> Float {
  let road_y = 0.0F
  let road = s_spawn_mesh(
    state,
    s_build_plane(state, 13.0F, 34.0F),
    s_v(0.0F, road_y, -4.0F),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="雨夜高架桥",
  )
  engine_do(state, "texture", [to_js(road), to_js(asphalt)])
  s_uv(state, road, 5.0F, 13.0F, 0.0F, 0.0F)
  s_mat(state, road, 0.08F, 0.16F, clearcoat=0.75F)
  for side in [-1.0F, 1.0F] {
    let barrier = s_spawn(
      state,
      "cube",
      s_v(side * 5.98F, 0.22F, -4.0F),
      s_v(0.16F, 0.32F, 16.0F),
      Vec3F::zero(),
      0x39424D,
      label="混凝土防撞墙",
    )
    s_mat(state, barrier, 0.05F, 0.88F)
  }
  for index in 0..<6 {
    let joint = s_spawn(
      state,
      "cube",
      s_v(0.0F, 0.012F, 9.0F - Float::from_int(index) * 5.2F),
      s_v(6.0F, 0.012F, 0.035F),
      Vec3F::zero(),
      0x11161D,
      label="桥面伸缩缝",
    )
    s_mat(state, joint, 0.0F, 0.9F)
  }
  for side in [-1.0F, 1.0F] {
    let gantry = s_spawn(
      state,
      "cube",
      s_v(side * 5.75F, 2.75F, -12.0F),
      s_v(0.09F, 2.75F, 0.09F),
      Vec3F::zero(),
      0x3B4653,
      label="高架门架",
    )
    s_mat(state, gantry, 0.65F, 0.48F)
  }
  let beam = s_spawn(
    state,
    "cube",
    s_v(0.0F, 5.45F, -12.0F),
    s_v(5.85F, 0.10F, 0.10F),
    Vec3F::zero(),
    0x46515E,
    label="高架横梁",
  )
  s_mat(state, beam, 0.65F, 0.45F)
  let sign = s_spawn(
    state,
    "cube",
    s_v(0.0F, 4.95F, -12.0F),
    s_v(2.25F, 0.62F, 0.06F),
    Vec3F::zero(),
    0x0B3A2C,
    label="高架指路牌",
  )
  s_mat(state, sign, 0.05F, 0.62F, emissive=0.18F)
  for index in 0..<3 {
    let mark = s_spawn(
      state,
      "cube",
      s_v(-0.65F + Float::from_int(index) * 0.65F, 4.95F, -11.955F),
      s_v(0.42F, 0.045F, 0.012F),
      Vec3F::zero(),
      0xC7D8CF,
      label="指路牌反光标线",
    )
    s_mat(state, mark, 0.0F, 0.5F, emissive=0.35F)
  }
  for side in [-1.0F, 1.0F] {
    for centre in [4.5F, -11.5F] {
      let rail = s_spawn(
        state,
        "cube",
        s_v(side * 6.2F, 0.58F, centre),
        s_v(0.09F, 0.09F, 16.0F),
        Vec3F::zero(),
        0x626D7A,
        label="高架护栏",
      )
      s_mat(state, rail, 0.85F, 0.3F)
    }
    for index in 0..<18 {
      let post = s_spawn(
        state,
        "cube",
        s_v(side * 6.2F, 0.3F, 11.0F - Float::from_int(index) * 1.8F),
        s_v(0.07F, 0.55F, 0.07F),
        Vec3F::zero(),
        0x3C4652,
        label="护栏立柱",
      )
      s_mat(state, post, 0.7F, 0.42F)
    }
  }
  for index in 0..<12 {
    let stripe = s_spawn(
      state,
      "cube",
      s_v(0.0F, 0.008F, 10.0F - Float::from_int(index) * 2.4F),
      s_v(0.055F, 0.008F, 0.85F),
      Vec3F::zero(),
      0xC9C3A6,
      label="车道线",
    )
    s_mat(state, stripe, 0.0F, 0.42F, emissive=0.05F)
  }
  for side in [-1.0F, 1.0F] {
    for index in 0..<5 {
      let z = 8.0F - Float::from_int(index) * 6.5F
      let pole = s_spawn(
        state,
        "cylinder",
        s_v(side * 5.75F, 2.6F, z),
        s_v(0.045F, 2.6F, 0.045F),
        Vec3F::zero(),
        0x252C35,
        label="高架路灯",
      )
      s_mat(state, pole, 0.75F, 0.4F)
      let bulb = s_spawn(
        state,
        "orb",
        s_v(side * 5.45F, 5.15F, z),
        s_v(0.035F, 0.035F, 0.035F),
        Vec3F::zero(),
        0xFFD29A,
        label="路灯",
      )
      s_mat(state, bulb, 0.0F, 0.2F, emissive=2.8F)
      ignore(bulb)
    }
  }
  for index in 0..<9 {
    let z = -12.0F - Float::from_int(index) * 4.0F
    let tower = s_spawn(
      state,
      "cube",
      s_v(0.0F, -3.0F, z),
      s_v(0.22F, 3.0F, 0.22F),
      Vec3F::zero(),
      0x151B24,
      label="桥墩",
    )
    s_mat(state, tower, 0.05F, 0.9F)
  }
  road_y
}

///|
fn rain_emitter(
  state : AppState,
  pos : Vec3F,
  count : Int32,
  color : Int32,
  speed : Float,
  life : Int32,
  opacity : Float,
  seed : Int32,
  label : String,
) -> Int32 {
  let source = s_spawn(
    state,
    "orb",
    pos,
    s_v(0.01F, 0.01F, 0.01F),
    Vec3F::zero(),
    color,
    label~,
  )
  let cfg = js_object_new()
  js_set(cfg, "target", to_js(source))
  js_set(cfg, "count", to_js(count))
  js_set(cfg, "speed", to_js(speed))
  js_set(cfg, "spread", to_js(0.035F))
  js_set(cfg, "gravity", to_js(9.8F))
  js_set(cfg, "life", to_js(life))
  js_set(cfg, "period", to_js(life))
  js_set(cfg, "seed", to_js(seed))
  js_set(cfg, "floor", to_js(-0.2F))
  js_set(cfg, "stretch", to_js(0.85F))
  engine_do(state, "emitter", [to_js(cfg)])
  engine_do(state, "opacity", [to_js(source), to_js(opacity)])
  engine_do(state, "opacityMode", [to_js(source), to_js("additive")])
  s_mat(state, source, 0.0F, 0.25F, emissive=1.3F)
  source
}

///|
fn rain_spray(state : AppState, car : Int32, road_y : Float) -> Unit {
  for side in [-1.0F, 1.0F] {
    let source = s_spawn(
      state,
      "orb",
      s_v(side * 0.72F, 0.18F, 0.96F),
      s_v(0.018F, 0.018F, 0.018F),
      Vec3F::zero(),
      0xB8D8F2,
      label="轮胎水雾",
    )
    engine_do(state, "parent", [to_js(source), to_js(car)])
    let cfg = js_object_new()
    js_set(cfg, "target", to_js(source))
    js_set(cfg, "count", to_js(96))
    js_set(cfg, "speed", to_js(1.25F))
    js_set(cfg, "spread", to_js(0.62F))
    js_set(cfg, "tilt", to_js(1.15F))
    js_set(cfg, "gravity", to_js(3.8F))
    js_set(cfg, "life", to_js(26))
    js_set(cfg, "period", to_js(26))
    js_set(cfg, "seed", to_js(if side < 0.0F { 141 } else { 151 }))
    js_set(cfg, "floor", to_js(road_y + 0.015F))
    js_set(cfg, "stretch", to_js(0.35F))
    engine_do(state, "emitter", [to_js(cfg)])
    engine_do(state, "opacity", [to_js(source), to_js(0.13F)])
    engine_do(state, "opacityMode", [to_js(source), to_js("additive")])
    s_mat(state, source, 0.0F, 0.35F, emissive=0.85F)
  }
}

///|
fn rain_ripples(state : AppState) -> Unit {
  let ring = s_build_torus(state, 0.5F, 0.008F, 32, 6)
  for index in 0..<10 {
    let x = -4.8F + rain_hash(index, 1, 161) * 9.6F
    let z = 9.0F - rain_hash(index, 2, 162) * 21.0F
    let ripple = s_spawn_mesh(
      state,
      ring,
      s_v(x, 0.018F, z),
      s_v(0.08F, 0.08F, 0.08F),
      Vec3F::zero(),
      0xB7D2ED,
      label="桥面雨滴涟漪",
    )
    engine_do(state, "opacity", [to_js(ripple), to_js(0.16F)])
    engine_do(state, "opacityMode", [to_js(ripple), to_js("additive")])
    s_mat(state, ripple, 0.0F, 0.3F, emissive=0.75F)
    let length = 54 + index % 4 * 6
    let scale_id = 20 + index * 2
    let opacity_id = scale_id + 1
    s_track_keys(state, scale_id, ripple, "scale", "loop", "linear", length, [
      s_key4(0.0F, 0.08F, 0.08F, 0.08F),
      s_key4(Float::from_int(length), 1.15F, 0.08F, 1.15F),
    ])
    s_track_keys(
      state,
      opacity_id,
      ripple,
      "opacity",
      "loop",
      "linear",
      length,
      [
        s_key4(0.0F, 0.16F, 0.0F, 0.0F),
        s_key4(Float::from_int(length), 0.0F, 0.0F, 0.0F),
      ],
    )
  }
}

///|
fn rain_weather(state : AppState) -> Unit {
  ignore(
    rain_emitter(
      state,
      s_v(-4.0F, 6.5F, 5.0F),
      192,
      0xA9C7E8,
      9.0F,
      44,
      0.28F,
      115,
      "雨幕西",
    ),
  )
  ignore(
    rain_emitter(
      state,
      s_v(0.0F, 6.5F, -1.0F),
      192,
      0xB7D2ED,
      9.0F,
      44,
      0.24F,
      215,
      "雨幕中",
    ),
  )
  ignore(
    rain_emitter(
      state,
      s_v(4.0F, 6.5F, -7.0F),
      192,
      0x9DBDDD,
      9.0F,
      44,
      0.28F,
      315,
      "雨幕东",
    ),
  )
  let mist = rain_emitter(
    state,
    s_v(0.0F, 0.35F, -6.0F),
    256,
    0x70869D,
    0.35F,
    120,
    0.0F,
    415,
    "桥面雨雾",
  )
  let field = js_object_new()
  js_set(field, "target", to_js(mist))
  js_set(field, "resolution", to_js(14))
  js_set(field, "iterations", to_js(6))
  js_set(field, "diffusivity", to_js(0.55F))
  js_set(field, "source", to_js("emitter"))
  js_set(field, "centre", to_js(s_pt3(0.0F, 0.65F, -6.0F)))
  js_set(field, "halfExtent", to_js(s_pt3(5.6F, 1.35F, 8.0F)))
  js_set(field, "extinction", to_js(0.32F))
  js_set(field, "emission", to_js(0.12F))
  js_set(field, "operator", to_js("anisotropic"))
  js_set(field, "anisotropy", to_js(0.35F))
  js_set(field, "lightSteps", to_js(3))
  js_set(field, "edgeFade", to_js(0.35F))
  engine_do(state, "scatter", [to_js(field)])
}

///|
fn rain_camera_point(tick : Int32) -> (Vec3F, Vec3F) {
  let shots : Array[(Int32, Vec3F, Vec3F)] = [
    (0, s_v(3.4F, 1.45F, 5.4F), s_v(0.0F, 0.72F, 0.0F)),
    (180, s_v(2.35F, 1.15F, 3.35F), s_v(0.0F, 0.68F, 0.0F)),
    (360, s_v(-2.75F, 1.45F, 2.25F), s_v(0.0F, 1.75F, -5.9F)),
    (540, s_v(-1.95F, 1.25F, 2.05F), s_v(-1.25F, 1.1F, 0.55F)),
    (720, s_v(1.25F, 1.05F, -0.4F), s_v(0.0F, 0.62F, -3.0F)),
    (900, s_v(0.65F, 1.55F, 7.2F), s_v(0.0F, 1.0F, -7.5F)),
    (RAIN_LOOP, s_v(3.4F, 1.45F, 5.4F), s_v(0.0F, 0.72F, 0.0F)),
  ]
  let mut index = 0
  while index + 1 < shots.length() && tick > shots[index + 1].0 {
    index += 1
  }
  let a = shots[index]
  let b = shots[index + 1]
  let t = s_smooth(Float::from_int(tick - a.0) / Float::from_int(b.0 - a.0))
  let pos = s_v(
    a.1.x + (b.1.x - a.1.x) * t,
    a.1.y + (b.1.y - a.1.y) * t,
    a.1.z + (b.1.z - a.1.z) * t,
  )
  let look = s_v(
    a.2.x + (b.2.x - a.2.x) * t,
    a.2.y + (b.2.y - a.2.y) * t,
    a.2.z + (b.2.z - a.2.z) * t,
  )
  (pos, look)
}

///|
fn build_scene_15_rain(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(115)])
  let budget = js_object_new()
  js_set(budget, "entities", to_js(512))
  engine_do(state, "worldBudget", [to_js(budget)])
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let road_y = rain_bridge(state, rain_asphalt(state))
  let car = rain_car(state, road_y)
  let father = rain_person(
    state,
    s_v(-1.25F, road_y, 0.55F),
    0x11151D,
    1.0F,
    "楚子航的父亲",
  )
  let father_rim = s_place_lamp(
    state,
    s_v(1.15F, 2.1F, 1.1F),
    0.02F,
    0x9DBDE8,
    2.4F,
    "father-rim-light",
  )
  engine_do(state, "parent", [to_js(father_rim), to_js(father)])
  engine_do(state, "opacityMode", [to_js(father_rim), to_js("hidden")])
  let son = rain_person(
    state,
    s_v(0.38F, 0.22F, 0.15F),
    0x263347,
    0.38F,
    "楚子航",
  )
  engine_do(state, "parent", [to_js(son), to_js(car)])
  let odin = rain_odin(state, road_y)
  rain_riders(state, road_y)
  rain_city(state)
  rain_streaks(state)
  rain_spray(state, car, road_y)
  rain_ripples(state)
  rain_weather(state)
  let camera_keys : Array[JsValue] = []
  let target_keys : Array[JsValue] = []
  let mut tick = 0
  while tick <= RAIN_LOOP {
    let (pos, look) = rain_camera_point(tick)
    camera_keys.push(s_key4(Float::from_int(tick), pos.x, pos.y, pos.z))
    target_keys.push(s_key4(Float::from_int(tick), look.x, look.y, look.z))
    tick += 10
  }
  s_track_keys(
    state,
    1,
    0,
    "cameraPosition",
    "loop",
    "smooth",
    RAIN_LOOP,
    camera_keys,
  )
  s_track_keys(
    state,
    2,
    0,
    "cameraTarget",
    "loop",
    "smooth",
    RAIN_LOOP,
    target_keys,
  )
  s_track_keys(state, 3, car, "position", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, road_y, 1.0F),
    s_key4(540.0F, 0.0F, road_y, 0.55F),
    s_key4(660.0F, 0.0F, road_y, 0.5F),
    s_key4(840.0F, 0.0F, road_y, -9.0F),
    s_key4(960.0F, 0.0F, road_y, -15.0F),
    s_key4(Float::from_int(RAIN_LOOP), 0.0F, road_y, 1.0F),
  ])
  s_track_keys(state, 4, father, "rotation", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.55F, 0.0F),
    s_key4(660.0F, 0.0F, 0.55F, 0.0F),
    s_key4(780.0F, 0.0F, 0.15F, 0.0F),
    s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.55F, 0.0F),
  ])
  s_track_keys(state, 5, odin, "emissive", "loop", "smooth", RAIN_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, 0.0F, 0.0F, 0.0F),
    s_key4(420.0F, 0.5F, 0.5F, 0.5F),
    s_key4(820.0F, 0.5F, 0.5F, 0.5F),
    s_key4(Float::from_int(RAIN_LOOP), 0.0F, 0.0F, 0.0F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(s_pt3(3.4F, 1.45F, 5.4F)),
    to_js(s_pt3(0.0F, 0.72F, 0.0F)),
    to_js(2.1F),
  ])
  engine_do(state, "light", [to_js(s_pt3(-3.0F, 8.0F, 4.0F)), to_js(0x334466)])
  s_env(
    state,
    exposure=0.34F,
    ambient_color=0x18283E,
    ambient_intensity=0.16F,
    ambient_model="sky",
    sky_strength=0.12F,
    sky_background=0.08F,
    shadow_softness=0.72F,
    ssr_strength=0.62F,
    ao_strength=0.32F,
    ao_radius=0.55F,
    bloom_strength=0.42F,
    bloom_threshold=0.85F,
    lamp_shadows=0.0F,
    haze=0.62F,
    haze_distance=9.0F,
    grade_saturation=0.62F,
    grade_contrast=1.16F,
    grade_vignette=0.36F,
    aperture=0.035F,
    focus=5.0F,
  )
}
