///|
fn rain_props_hose_uv(
  count : Int32,
  sides : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  fn(i, j) {
    (
      Float::from_int(i) / Float::from_int(count - 1),
      Float::from_int(j) / Float::from_int(sides),
    )
  }
}

///|
fn rain_props_ball_uv(
  segments : Int32,
  rings : Int32,
) -> (Int32, Int32) -> (Float, Float) {
  fn(i, j) {
    (
      Float::from_int(j) / Float::from_int(segments),
      Float::from_int(i) / Float::from_int(rings),
    )
  }
}

///|
fn rain_case_build(state : AppState) -> (Int32, Int32) {
  let root = rain_root(state, s_v(-1.1F, 1.2F, 0.8F), "Prop_Case")
  let unit = s_build_box(state, 1.0F, 1.0F, 1.0F)
  let rivet = s_build_sphere(state, 0.012F, 6, 4)
  let body = rain_mesh_part(
    state,
    root,
    unit,
    Vec3F::zero(),
    s_v(0.60F, 0.42F, 0.22F),
    Vec3F::zero(),
    0x2B313A,
    "Prop_Case_Body",
  )
  s_mat(state, body, 0.88F, 0.24F, clearcoat=0.35F)
  for face in [-1.0F, 1.0F] {
    let panel = rain_mesh_part(
      state,
      root,
      unit,
      s_v(0.0F, 0.0F, face * 0.116F),
      s_v(0.52F, 0.34F, 0.018F),
      Vec3F::zero(),
      0x20262E,
      "Prop_Case_Panel_\{if face < 0.0F { "Front" } else { "Back" }}",
    )
    s_mat(state, panel, 0.62F, 0.48F, clearcoat=0.12F)
    for side in [-1.0F, 1.0F] {
      for vertical in [-1.0F, 1.0F] {
        let corner = rain_mesh_part(
          state,
          root,
          unit,
          s_v(side * 0.285F, vertical * 0.19F, face * 0.112F),
          s_v(0.055F, 0.055F, 0.026F),
          Vec3F::zero(),
          0x8E98A4,
          "Prop_Case_Corner_\{if face < 0.0F { "F" } else { "B" }}\{if side < 0.0F { "L" } else { "R" }}\{if vertical < 0.0F { "D" } else { "U" }}",
        )
        s_mat(state, corner, 0.96F, 0.18F, clearcoat=0.25F)
      }
    }
  }
  for side in [-1.0F, 1.0F] {
    let strap = rain_mesh_part(
      state,
      root,
      unit,
      s_v(side * 0.215F, 0.0F, 0.0F),
      s_v(0.038F, 0.44F, 0.242F),
      Vec3F::zero(),
      0x171C23,
      "Prop_Case_Strap_\{if side < 0.0F { "L" } else { "R" }}",
    )
    s_mat(state, strap, 0.05F, 0.68F)
    let buckle = rain_mesh_part(
      state,
      root,
      unit,
      s_v(side * 0.215F, 0.025F, 0.128F),
      s_v(0.070F, 0.060F, 0.018F),
      Vec3F::zero(),
      0xB6A16B,
      "Prop_Case_Buckle_\{if side < 0.0F { "L" } else { "R" }}",
    )
    s_mat(state, buckle, 0.90F, 0.22F, emissive=0.03F)
    for vertical in [-1.0F, 1.0F] {
      let pin = rain_mesh_part(
        state,
        root,
        rivet,
        s_v(side * 0.215F, vertical * 0.145F, 0.132F),
        Vec3F::one(),
        Vec3F::zero(),
        0xD7DDE5,
        "Prop_Case_Rivet_\{if side < 0.0F { "L" } else { "R" }}\{if vertical < 0.0F { "D" } else { "U" }}",
      )
      s_mat(state, pin, 0.98F, 0.12F)
    }
  }
  let latch = rain_mesh_part(
    state,
    root,
    unit,
    s_v(0.0F, 0.02F, 0.128F),
    s_v(0.14F, 0.10F, 0.030F),
    Vec3F::zero(),
    0xAAB2BD,
    "Prop_Case_Latch",
  )
  s_mat(state, latch, 0.96F, 0.14F, clearcoat=0.30F)
  let latch_inset = rain_mesh_part(
    state,
    root,
    unit,
    s_v(0.0F, 0.02F, 0.145F),
    s_v(0.075F, 0.042F, 0.010F),
    Vec3F::zero(),
    0x2B333D,
    "Prop_Case_LatchInset",
  )
  s_mat(state, latch_inset, 0.75F, 0.32F)
  for side in [-1.0F, 1.0F] {
    let mount = rain_mesh_part(
      state,
      root,
      unit,
      s_v(side * 0.115F, 0.235F, 0.0F),
      s_v(0.055F, 0.045F, 0.080F),
      Vec3F::zero(),
      0x8E98A4,
      "Prop_Case_HandleMount_\{if side < 0.0F { "L" } else { "R" }}",
    )
    s_mat(state, mount, 0.92F, 0.22F)
    let hinge = rain_mesh_part(
      state,
      root,
      unit,
      s_v(side * 0.19F, -0.225F, -0.02F),
      s_v(0.065F, 0.035F, 0.16F),
      Vec3F::zero(),
      0x6E7884,
      "Prop_Case_Hinge_\{if side < 0.0F { "L" } else { "R" }}",
    )
    s_mat(state, hinge, 0.88F, 0.28F)
  }
  let handle = rain_mesh_part(
    state,
    root,
    s_build_torus(state, 0.11F, 0.018F, 16, 6),
    s_v(0.0F, 0.29F, 0.0F),
    s_v(1.0F, 0.65F, 1.0F),
    s_v(0.0F, 0.0F, 1.5707963F),
    0x151A21,
    "Prop_Case_Handle",
  )
  s_mat(state, handle, 0.12F, 0.48F)
  let glow = rain_mesh_part(
    state,
    root,
    unit,
    s_v(0.0F, 0.222F, 0.0F),
    s_v(0.46F, 0.018F, 0.14F),
    Vec3F::zero(),
    0x7EC8FF,
    "Prop_Case_Glow",
  )
  s_mat(state, glow, 0.0F, 0.25F, emissive=2.8F)
  engine_do(state, "opacity", [to_js(glow), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(glow), to_js("additive")])
  (root, glow)
}

///|
fn rain_city_traffic_build(state : AppState) -> Array[Int32] {
  let body = s_mesh(
    state,
    "rain-city-traffic-body",
    s_merge_spec([
      s_merge_part(
        s_build_box(state, 1.50F, 0.28F, 0.66F),
        Vec3F::zero(),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.78F, 0.26F, 0.58F),
        s_v(-0.08F, 0.24F, 0.0F),
        Vec3F::one(),
      ),
    ]),
  )
  let headlights = s_mesh(
    state,
    "rain-city-traffic-headlights",
    s_merge_spec([
      s_merge_part(
        s_build_box(state, 0.045F, 0.09F, 0.14F),
        s_v(0.76F, 0.02F, -0.20F),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.045F, 0.09F, 0.14F),
        s_v(0.76F, 0.02F, 0.20F),
        Vec3F::one(),
      ),
    ]),
  )
  let taillights = s_mesh(
    state,
    "rain-city-traffic-taillights",
    s_merge_spec([
      s_merge_part(
        s_build_box(state, 0.045F, 0.08F, 0.13F),
        s_v(-0.76F, 0.02F, -0.20F),
        Vec3F::one(),
      ),
      s_merge_part(
        s_build_box(state, 0.045F, 0.08F, 0.13F),
        s_v(-0.76F, 0.02F, 0.20F),
        Vec3F::one(),
      ),
    ]),
  )
  let cars : Array[Int32] = []
  for index in 0..<3 {
    let root = rain_root(
      state,
      s_v(-14.0F + Float::from_int(index) * 7.0F, 1.98F, -15.15F),
      "FX_CityTraffic_\{index}",
    )
    engine_do(state, "scale", [
      to_js(root),
      to_js(vec3_array(s_v(0.62F, 0.62F, 0.62F))),
    ])
    let body_part = rain_mesh_part(
      state,
      root,
      body,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      if index == 1 {
        0x5B2F35
      } else {
        0x263443
      },
      "FX_CityTraffic_Body_\{index}",
    )
    s_mat(state, body_part, 0.35F, 0.42F, clearcoat=0.5F)
    let head = rain_mesh_part(
      state,
      root,
      headlights,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFFE6BD,
      "FX_CityTraffic_Headlights_\{index}",
    )
    s_mat(state, head, 0.0F, 0.2F, emissive=3.0F)
    let tail = rain_mesh_part(
      state,
      root,
      taillights,
      Vec3F::zero(),
      Vec3F::one(),
      Vec3F::zero(),
      0xFF3B32,
      "FX_CityTraffic_Taillights_\{index}",
    )
    s_mat(state, tail, 0.0F, 0.2F, emissive=2.6F)
    cars.push(root)
  }
  cars
}
