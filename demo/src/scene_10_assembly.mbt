///|
fn assembly_floor_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-floor",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let v = Float::from_int(y) / 128.0F
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let gx = u * 8.0F - Float::from_int((u * 8.0F).to_int())
          let gy = v * 8.0F - Float::from_int((v * 8.0F).to_int())
          let seam = if gx < 0.028F || gy < 0.028F { 0.06F } else { 0.0F }
          let dx = abs_float(u - 0.5F)
          let dy = abs_float(v - 0.5F)
          let in_box = dx < 0.36F && dy < 0.34F
          let on_border = in_box && (dx > 0.325F || dy > 0.305F)
          let stripe = (x + y) / 5 % 2 == 0
          let mut r = 0.16F - seam
          let mut g = 0.18F - seam
          let mut b = 0.21F - seam
          if on_border {
            if stripe {
              r = 0.88F
              g = 0.68F
              b = 0.10F
            } else {
              r = 0.09F
              g = 0.10F
              b = 0.11F
            }
          } else if dx < 0.11F && dy < 0.11F {
            r = 0.12F
            g = 0.13F
            b = 0.16F
          }
          px.push(s_clamp_byte(r))
          px.push(s_clamp_byte(g))
          px.push(s_clamp_byte(b))
          px.push(255)
        }
      }
      px
    },
  )
}

///|
fn assembly_belt_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-belt",
    128,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let v = Float::from_int(y) / 64.0F
        let edge = abs_float(v - 0.5F) > 0.43F
        let center_dash = abs_float(v - 0.5F) < 0.045F
        for x in 0..<128 {
          let rib = x % 16 < 3
          let dash_on = x % 32 < 14
          let mut r = 0.11F
          let mut g = 0.12F
          let mut b = 0.14F
          if rib {
            r = 0.17F
            g = 0.18F
            b = 0.21F
          }
          if edge {
            r = 0.26F
            g = 0.28F
            b = 0.32F
          } else if center_dash && dash_on {
            r = 0.55F
            g = 0.62F
            b = 0.72F
          }
          px.push(s_clamp_byte(r))
          px.push(s_clamp_byte(g))
          px.push(s_clamp_byte(b))
          px.push(255)
        }
      }
      px
    },
  )
}

///|
fn assembly_push_v(
  vertices : Array[Float],
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  u : Float,
  v : Float,
) -> Unit {
  vertices.push(x)
  vertices.push(y)
  vertices.push(z)
  vertices.push(nx)
  vertices.push(ny)
  vertices.push(nz)
  vertices.push(u)
  vertices.push(v)
}

///|
fn assembly_append_box(
  vertices : Array[Float],
  indices : Array[Int32],
  cx : Float,
  cy : Float,
  cz : Float,
  hx : Float,
  hy : Float,
  hz : Float,
) -> Unit {
  let x0 = cx - hx
  let x1 = cx + hx
  let y0 = cy - hy
  let y1 = cy + hy
  let z0 = cz - hz
  let z1 = cz + hz
  fn quad(
    p0 : Vec3F,
    p1 : Vec3F,
    p2 : Vec3F,
    p3 : Vec3F,
    nx : Float,
    ny : Float,
    nz : Float,
  ) -> Unit {
    let base = vertices.length() / 8
    assembly_push_v(vertices, p0.x, p0.y, p0.z, nx, ny, nz, 0.0F, 0.0F)
    assembly_push_v(vertices, p1.x, p1.y, p1.z, nx, ny, nz, 1.0F, 0.0F)
    assembly_push_v(vertices, p2.x, p2.y, p2.z, nx, ny, nz, 1.0F, 1.0F)
    assembly_push_v(vertices, p3.x, p3.y, p3.z, nx, ny, nz, 0.0F, 1.0F)
    indices.push(base)
    indices.push(base + 1)
    indices.push(base + 2)
    indices.push(base)
    indices.push(base + 2)
    indices.push(base + 3)
  }
  quad(
    Vec3F::{ x: x0, y: y0, z: z1, },
    Vec3F::{ x: x1, y: y0, z: z1, },
    Vec3F::{ x: x1, y: y1, z: z1, },
    Vec3F::{ x: x0, y: y1, z: z1, },
    0.0F,
    0.0F,
    1.0F,
  )
  quad(
    Vec3F::{ x: x1, y: y0, z: z0, },
    Vec3F::{ x: x0, y: y0, z: z0, },
    Vec3F::{ x: x0, y: y1, z: z0, },
    Vec3F::{ x: x1, y: y1, z: z0, },
    0.0F,
    0.0F,
    -1.0F,
  )
  quad(
    Vec3F::{ x: x1, y: y0, z: z1, },
    Vec3F::{ x: x1, y: y0, z: z0, },
    Vec3F::{ x: x1, y: y1, z: z0, },
    Vec3F::{ x: x1, y: y1, z: z1, },
    1.0F,
    0.0F,
    0.0F,
  )
  quad(
    Vec3F::{ x: x0, y: y0, z: z0, },
    Vec3F::{ x: x0, y: y0, z: z1, },
    Vec3F::{ x: x0, y: y1, z: z1, },
    Vec3F::{ x: x0, y: y1, z: z0, },
    -1.0F,
    0.0F,
    0.0F,
  )
  quad(
    Vec3F::{ x: x0, y: y1, z: z1, },
    Vec3F::{ x: x1, y: y1, z: z1, },
    Vec3F::{ x: x1, y: y1, z: z0, },
    Vec3F::{ x: x0, y: y1, z: z0, },
    0.0F,
    1.0F,
    0.0F,
  )
  quad(
    Vec3F::{ x: x0, y: y0, z: z0, },
    Vec3F::{ x: x1, y: y0, z: z0, },
    Vec3F::{ x: x1, y: y0, z: z1, },
    Vec3F::{ x: x0, y: y0, z: z1, },
    0.0F,
    -1.0F,
    0.0F,
  )
}

///|
fn assembly_crate_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-open-crate", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let w = 0.42F
    let d = 0.36F
    let h = 0.34F
    let t = 0.04F
    assembly_append_box(vertices, indices, 0.0F, t * 0.5F, 0.0F, w, t * 0.5F, d)
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      h * 0.5F,
      d - t * 0.5F,
      w,
      h * 0.5F,
      t * 0.5F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      h * 0.5F,
      -(d - t * 0.5F),
      w,
      h * 0.5F,
      t * 0.5F,
    )
    assembly_append_box(
      vertices,
      indices,
      w - t * 0.5F,
      h * 0.5F,
      0.0F,
      t * 0.5F,
      h * 0.5F,
      d - t,
    )
    assembly_append_box(
      vertices,
      indices,
      -(w - t * 0.5F),
      h * 0.5F,
      0.0F,
      t * 0.5F,
      h * 0.5F,
      d - t,
    )
    (vertices, indices)
  })
}

///|
fn assembly_arm_link_mesh(
  state : AppState,
  key : String,
  length : Float,
  half_w : Float,
  half_d : Float,
) -> Int32 {
  s_upload_mesh_cached(state, key, fn() -> (Array[Float], Array[Int32]) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      length * 0.5F,
      0.0F,
      half_w,
      length * 0.5F,
      half_d,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.0F,
      0.0F,
      half_w * 1.42F,
      half_w * 1.15F,
      half_d * 1.25F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      length,
      0.0F,
      half_w * 1.28F,
      half_w * 0.96F,
      half_d * 1.15F,
    )
    assembly_append_box(
      vertices,
      indices,
      half_w * 1.08F,
      length * 0.5F,
      0.0F,
      half_w * 0.16F,
      length * 0.36F,
      half_d * 0.55F,
    )
    assembly_append_box(
      vertices,
      indices,
      -half_w * 1.08F,
      length * 0.5F,
      0.0F,
      half_w * 0.16F,
      length * 0.36F,
      half_d * 0.55F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_conveyor_frame_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-conveyor-frame", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let half_len = 6.4F
    let rail_z = 0.62F
    assembly_append_box(
      vertices, indices, 0.0F, 1.00F, rail_z, half_len, 0.085F, 0.055F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.00F,
      -rail_z,
      half_len,
      0.085F,
      0.055F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.91F, 0.0F, half_len, 0.04F, 0.58F,
    )
    let legs = [-5.4F, -2.7F, 0.0F, 2.7F, 5.4F]
    for lx in legs {
      assembly_append_box(
        vertices, indices, lx, 0.46F, 0.55F, 0.06F, 0.46F, 0.06F,
      )
      assembly_append_box(
        vertices,
        indices,
        lx,
        0.46F,
        -0.55F,
        0.06F,
        0.46F,
        0.06F,
      )
      assembly_append_box(
        vertices, indices, lx, 0.22F, 0.0F, 0.045F, 0.045F, 0.54F,
      )
    }
    (vertices, indices)
  })
}

///|
fn assembly_gantry_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-gantry", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices, indices, 0.0F, 1.38F, 0.78F, 0.09F, 1.38F, 0.09F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.38F,
      -0.78F,
      0.09F,
      1.38F,
      0.09F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 2.74F, 0.0F, 0.14F, 0.11F, 0.92F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.05F, 0.78F, 0.18F, 0.05F, 0.18F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.05F,
      -0.78F,
      0.18F,
      0.05F,
      0.18F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_tunnel_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-tunnel", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices, indices, 0.0F, 1.45F, 0.68F, 0.68F, 0.55F, 0.06F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.45F,
      -0.68F,
      0.68F,
      0.55F,
      0.06F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 2.02F, 0.0F, 0.68F, 0.06F, 0.74F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.50F, 0.64F, 0.66F, 0.50F, 0.06F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.50F,
      -0.64F,
      0.66F,
      0.50F,
      0.06F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_turret_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-turret-housing", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices, indices, 0.0F, 0.14F, 0.0F, 0.36F, 0.14F, 0.36F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.38F,
      -0.06F,
      0.28F,
      0.16F,
      0.30F,
    )
    assembly_append_box(
      vertices, indices, 0.26F, 0.45F, 0.0F, 0.07F, 0.18F, 0.18F,
    )
    assembly_append_box(
      vertices,
      indices,
      -0.26F,
      0.45F,
      0.0F,
      0.07F,
      0.18F,
      0.18F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_wrist_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-wrist-gripper", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices, indices, 0.0F, 0.10F, 0.0F, 0.13F, 0.11F, 0.13F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.22F, 0.0F, 0.43F, 0.048F, 0.11F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_solve_ik(
  r_target : Float,
  y_target : Float,
) -> (Float, Float, Float) {
  let l1 = 1.65
  let l2 = 1.55
  let shoulder_y = 1.50
  let wrist_drop = 0.40
  let r = r_target.to_double()
  let h = y_target.to_double() + wrist_drop - shoulder_y
  let d2 = r * r + h * h
  let raw_cos = (d2 - l1 * l1 - l2 * l2) / (2.0 * l1 * l2)
  let cos_a2 = if raw_cos < -0.999 {
    -0.999
  } else if raw_cos > 0.999 {
    0.999
  } else {
    raw_cos
  }
  let a2 = @math.acos(cos_a2)
  let phi = @math.atan2(r, h)
  let beta = @math.atan2(l2 * @math.sin(a2), l1 + l2 * @math.cos(a2))
  let a1 = phi - beta
  let a3 = 3.141592653589793 - (a1 + a2)
  (Float::from_double(a1), Float::from_double(a2), Float::from_double(a3))
}

///|
fn assembly_smooth_t(u : Float) -> Float {
  let c = clamp_float(u, 0.0F, 1.0F)
  c * c * (3.0F - 2.0F * c)
}

///|
fn assembly_robot_target(cycle_tick : Int32) -> (Float, Float, Float, Float) {
  let r = 1.85F
  let y_hover = 2.05F
  let y_pick = 1.205F
  let y_lift = 2.28F
  let y_place = 1.245F
  let jaw_open = 0.37F
  let jaw_closed = 0.275F
  if cycle_tick <= 38 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick) / 38.0F)
    let yaw = 3.1415926F * (1.0F - u)
    (yaw, r, y_hover + s_sin(u * 3.1415926F) * 0.18F, jaw_open)
  } else if cycle_tick <= 52 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 38) / 14.0F)
    (0.0F, r, y_hover + (y_pick - y_hover) * u, jaw_open)
  } else if cycle_tick <= 62 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 52) / 10.0F)
    (0.0F, r, y_pick, jaw_open + (jaw_closed - jaw_open) * u)
  } else if cycle_tick <= 76 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 62) / 14.0F)
    (0.0F, r, y_pick + (y_lift - y_pick) * u, jaw_closed)
  } else if cycle_tick <= 106 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 76) / 30.0F)
    let yaw = 3.1415926F * u
    (yaw, r, y_lift, jaw_closed)
  } else if cycle_tick <= 120 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 106) / 14.0F)
    (3.1415926F, r, y_lift + (y_place - y_lift) * u, jaw_closed)
  } else if cycle_tick <= 130 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 120) / 10.0F)
    (3.1415926F, r, y_place, jaw_closed + (jaw_open - jaw_closed) * u)
  } else if cycle_tick <= 146 {
    let u = assembly_smooth_t(Float::from_int(cycle_tick - 130) / 16.0F)
    (3.1415926F, r, y_place + (y_hover - y_place) * u, jaw_open)
  } else {
    (3.1415926F, r, y_hover, jaw_open)
  }
}

///|
fn assembly_product_pos(phase_tick : Int32) -> (Vec3F, Float) {
  let t = (phase_tick % 360 + 360) % 360
  let z_in = 1.85F
  let z_out = -1.85F
  let y_in = 1.205F
  let y_in_crate = 1.245F
  if t <= 40 {
    let u = Float::from_int(t) / 40.0F
    (Vec3F::{ x: -6.1F + 6.1F * u, y: y_in, z: z_in, }, 0.0F)
  } else if t <= 62 {
    (Vec3F::{ x: 0.0F, y: y_in, z: z_in, }, 0.0F)
  } else if t <= 120 {
    let (yaw, r, y_tip, _) = assembly_robot_target(t)
    (Vec3F::{ x: r * s_sin(yaw), y: y_tip, z: r * s_cos(yaw), }, yaw)
  } else if t <= 132 {
    (Vec3F::{ x: 0.0F, y: y_in_crate, z: z_out, }, 3.1415926F)
  } else if t <= 252 {
    let u = Float::from_int(t - 132) / 120.0F
    (Vec3F::{ x: 6.2F * u, y: y_in_crate, z: z_out, }, 3.1415926F)
  } else {
    (Vec3F::{ x: -6.1F, y: y_in, z: z_in, }, 0.0F)
  }
}

///|
fn assembly_crate_pos(phase_tick : Int32) -> Vec3F {
  let t = (phase_tick % 360 + 360) % 360
  let z_out = -1.85F
  let y_belt = 1.07F
  if t <= 40 {
    let u = Float::from_int(t) / 40.0F
    Vec3F::{ x: -6.1F + 6.1F * u, y: y_belt, z: z_out, }
  } else if t <= 132 {
    Vec3F::{ x: 0.0F, y: y_belt, z: z_out, }
  } else if t <= 252 {
    let u = Float::from_int(t - 132) / 120.0F
    Vec3F::{ x: 6.2F * u, y: y_belt, z: z_out, }
  } else {
    Vec3F::{ x: -6.1F, y: y_belt, z: z_out, }
  }
}

///|
fn assembly_item_opacity(phase_tick : Int32) -> Float {
  let t = (phase_tick % 360 + 360) % 360
  if t < 6 {
    Float::from_int(t) / 6.0F
  } else if t <= 246 {
    1.0F
  } else if t < 252 {
    Float::from_int(252 - t) / 6.0F
  } else {
    0.0F
  }
}

///|
fn build_scene_10_assembly(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(110)])
  let floor_tex = assembly_floor_texture(state)
  let belt_tex = assembly_belt_texture(state)
  let crate_mesh = assembly_crate_mesh(state)
  let upper_arm_mesh = assembly_arm_link_mesh(
    state, "assembly-upper-arm", 1.65F, 0.14F, 0.16F,
  )
  let forearm_mesh = assembly_arm_link_mesh(
    state, "assembly-forearm", 1.55F, 0.11F, 0.12F,
  )
  let conveyor_frame_mesh = assembly_conveyor_frame_mesh(state)
  let gantry_mesh = assembly_gantry_mesh(state)
  let tunnel_mesh = assembly_tunnel_mesh(state)
  let turret_mesh = assembly_turret_mesh(state)
  let wrist_mesh = assembly_wrist_mesh(state)
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.15F, z: 0.0F, },
    Vec3F::{ x: 10.5F, y: 0.15F, z: 7.5F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-epoxy-floor",
  )
  s_mat(state, floor, 0.06F, 0.34F, clearcoat=0.35F)
  engine_do(state, "texture", [to_js(floor), to_js(floor_tex)])
  let infeed_frame = s_spawn_mesh(
    state,
    conveyor_frame_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x6A7482,
    label="infeed-conveyor-frame",
  )
  s_mat(state, infeed_frame, 0.82F, 0.36F)
  let infeed_belt = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.01F, z: 1.85F, },
    Vec3F::{ x: 6.35F, y: 0.055F, z: 0.56F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="infeed-conveyor-belt",
  )
  s_mat(state, infeed_belt, 0.05F, 0.82F)
  engine_do(state, "texture", [to_js(infeed_belt), to_js(belt_tex)])
  s_uv(state, infeed_belt, 10.0F, 1.0F, 0.0F, 0.0F)
  let outfeed_frame = s_spawn_mesh(
    state,
    conveyor_frame_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x6A7482,
    label="outfeed-conveyor-frame",
  )
  s_mat(state, outfeed_frame, 0.82F, 0.36F)
  let outfeed_belt = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.01F, z: -1.85F, },
    Vec3F::{ x: 6.35F, y: 0.055F, z: 0.56F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="outfeed-conveyor-belt",
  )
  s_mat(state, outfeed_belt, 0.05F, 0.82F)
  engine_do(state, "texture", [to_js(outfeed_belt), to_js(belt_tex)])
  s_uv(state, outfeed_belt, 10.0F, 1.0F, 0.0F, 0.0F)
  let in_entry = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: -6.15F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x2B3340,
    label="infeed-entry-hood",
  )
  s_mat(state, in_entry, 0.70F, 0.44F)
  let out_entry = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: -6.15F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x2B3340,
    label="crate-entry-hood",
  )
  s_mat(state, out_entry, 0.70F, 0.44F)
  let out_exit = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: 6.15F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x2B3340,
    label="dispatch-exit-hood",
  )
  s_mat(state, out_exit, 0.70F, 0.44F)
  let sensor_gantry = s_spawn_mesh(
    state,
    gantry_mesh,
    Vec3F::{ x: -2.35F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x4B5564,
    label="optical-sensor-gantry",
  )
  s_mat(state, sensor_gantry, 0.78F, 0.34F)
  let sensor_led = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -2.35F, y: 2.90F, z: 1.85F, },
    Vec3F::{ x: 0.14F, y: 0.08F, z: 0.14F, },
    Vec3F::zero(),
    0x32E888,
    label="sensor-status-led",
  )
  s_mat(state, sensor_led, 0.0F, 0.35F, emissive=2.2F)
  let seal_gantry = s_spawn_mesh(
    state,
    gantry_mesh,
    Vec3F::{ x: 3.10F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x3B4656,
    label="sealing-scanner-gantry",
  )
  s_mat(state, seal_gantry, 0.80F, 0.32F)
  let seal_head = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 3.10F, y: 2.28F, z: -1.85F, },
    Vec3F::{ x: 0.44F, y: 0.14F, z: 0.42F, },
    Vec3F::zero(),
    0xE8921E,
    label="pneumatic-sealer-head",
  )
  s_mat(state, seal_head, 0.45F, 0.38F)
  let laser_fan = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 3.10F, y: 1.82F, z: -1.85F, },
    Vec3F::{ x: 0.02F, y: 0.48F, z: 0.50F, },
    Vec3F::zero(),
    0xFF3A44,
    label="barcode-laser-curtain",
  )
  s_mat(state, laser_fan, 0.0F, 1.0F, emissive=2.4F)
  engine_do(state, "opacity", [to_js(laser_fan), to_js(0.32F)])
  engine_do(state, "opacityMode", [to_js(laser_fan), to_js("additive")])
  let beacon = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 3.10F, y: 3.04F, z: -1.85F, },
    Vec3F::{ x: 0.13F, y: 0.17F, z: 0.13F, },
    Vec3F::zero(),
    0xFFA42C,
    label="safety-beacon-lamp",
  )
  s_mat(state, beacon, 0.0F, 0.30F, emissive=2.5F)
  let beacon_lamp = js_object_new()
  js_set(beacon_lamp, "target", to_js(beacon))
  js_set(beacon_lamp, "color", to_js(0xFF9C2E))
  js_set(beacon_lamp, "intensity", to_js(2.4F))
  engine_do(state, "lamp", [to_js(beacon_lamp)])
  let bay_light = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 5.20F, z: 0.0F, },
    Vec3F::{ x: 1.60F, y: 0.08F, z: 0.42F, },
    Vec3F::zero(),
    0xDCEEFF,
    label="overhead-workcell-baylight",
  )
  s_mat(state, bay_light, 0.0F, 0.25F, emissive=2.6F)
  let cell_lamp = js_object_new()
  js_set(cell_lamp, "target", to_js(bay_light))
  js_set(cell_lamp, "color", to_js(0xDCEEFF))
  js_set(cell_lamp, "intensity", to_js(4.2F))
  engine_do(state, "lamp", [to_js(cell_lamp)])
  let pedestal = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 0.52F, z: 0.0F, },
    Vec3F::{ x: 0.62F, y: 0.52F, z: 0.62F, },
    Vec3F::zero(),
    0x2C3440,
    label="robot-base-pedestal",
  )
  s_mat(state, pedestal, 0.85F, 0.38F)
  let turret = s_spawn_mesh(
    state,
    turret_mesh,
    Vec3F::{ x: 0.0F, y: 1.05F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29F1D,
    label="robot-axis1-turret",
  )
  s_mat(state, turret, 0.25F, 0.32F, clearcoat=0.65F)
  let shoulder_arm = s_spawn_mesh(
    state,
    upper_arm_mesh,
    Vec3F::{ x: 0.0F, y: 0.45F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29F1D,
    label="robot-axis2-upper-arm",
  )
  s_mat(state, shoulder_arm, 0.24F, 0.30F, clearcoat=0.65F)
  engine_do(state, "parent", [to_js(shoulder_arm), to_js(turret)])
  let forearm = s_spawn_mesh(
    state,
    forearm_mesh,
    Vec3F::{ x: 0.0F, y: 1.65F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29F1D,
    label="robot-axis3-forearm",
  )
  s_mat(state, forearm, 0.24F, 0.30F, clearcoat=0.65F)
  engine_do(state, "parent", [to_js(forearm), to_js(shoulder_arm)])
  let wrist = s_spawn_mesh(
    state,
    wrist_mesh,
    Vec3F::{ x: 0.0F, y: 1.55F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x272E38,
    label="robot-axis4-wrist",
  )
  s_mat(state, wrist, 0.88F, 0.28F)
  engine_do(state, "parent", [to_js(wrist), to_js(forearm)])
  let jaw_left = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -0.37F, y: 0.40F, z: 0.0F, },
    Vec3F::{ x: 0.035F, y: 0.15F, z: 0.10F, },
    Vec3F::zero(),
    0xBCC6D4,
    label="robot-gripper-jaw-left",
  )
  s_mat(state, jaw_left, 0.92F, 0.24F)
  engine_do(state, "parent", [to_js(jaw_left), to_js(wrist)])
  let jaw_right = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.37F, y: 0.40F, z: 0.0F, },
    Vec3F::{ x: 0.035F, y: 0.15F, z: 0.10F, },
    Vec3F::zero(),
    0xBCC6D4,
    label="robot-gripper-jaw-right",
  )
  s_mat(state, jaw_right, 0.92F, 0.24F)
  engine_do(state, "parent", [to_js(jaw_right), to_js(wrist)])
  let product_a = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -6.1F, y: 1.205F, z: 1.85F, },
    Vec3F::{ x: 0.24F, y: 0.14F, z: 0.20F, },
    Vec3F::zero(),
    0x2E9BF0,
    label="product-module-a",
  )
  s_mat(state, product_a, 0.62F, 0.26F, clearcoat=0.72F)
  let product_b = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -6.1F, y: 1.205F, z: 1.85F, },
    Vec3F::{ x: 0.24F, y: 0.14F, z: 0.20F, },
    Vec3F::zero(),
    0x34D19E,
    label="product-module-b",
  )
  s_mat(state, product_b, 0.62F, 0.26F, clearcoat=0.72F)
  let crate_a = s_spawn_mesh(
    state,
    crate_mesh,
    Vec3F::{ x: -6.1F, y: 1.07F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xC89B62,
    label="packaging-crate-a",
  )
  s_mat(state, crate_a, 0.02F, 0.84F)
  let crate_b = s_spawn_mesh(
    state,
    crate_mesh,
    Vec3F::{ x: -6.1F, y: 1.07F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xC89B62,
    label="packaging-crate-b",
  )
  s_mat(state, crate_b, 0.02F, 0.84F)
  let turret_keys : Array[JsValue] = []
  let shoulder_keys : Array[JsValue] = []
  let forearm_keys : Array[JsValue] = []
  let wrist_keys : Array[JsValue] = []
  let jaw_l_keys : Array[JsValue] = []
  let jaw_r_keys : Array[JsValue] = []
  let robot_segs = 36
  for k in 0..<=robot_segs {
    let tk = 180 * k / robot_segs
    let (yaw, r, y_tip, jaw) = assembly_robot_target(tk)
    let (a1, a2, a3) = assembly_solve_ik(r, y_tip)
    let tf = Float::from_int(tk)
    turret_keys.push(s_key4(tf, 0.0F, yaw, 0.0F))
    shoulder_keys.push(s_key4(tf, a1, 0.0F, 0.0F))
    forearm_keys.push(s_key4(tf, a2, 0.0F, 0.0F))
    wrist_keys.push(s_key4(tf, a3, 0.0F, 0.0F))
    jaw_l_keys.push(s_key4(tf, -jaw, 0.40F, 0.0F))
    jaw_r_keys.push(s_key4(tf, jaw, 0.40F, 0.0F))
  }
  s_track_keys(state, 1, turret, "rotation", "loop", "linear", 180, turret_keys)
  s_track_keys(
    state, 2, shoulder_arm, "rotation", "loop", "linear", 180, shoulder_keys,
  )
  s_track_keys(
    state, 3, forearm, "rotation", "loop", "linear", 180, forearm_keys,
  )
  s_track_keys(state, 4, wrist, "rotation", "loop", "linear", 180, wrist_keys)
  s_track_keys(
    state, 5, jaw_left, "position", "loop", "linear", 180, jaw_l_keys,
  )
  s_track_keys(
    state, 6, jaw_right, "position", "loop", "linear", 180, jaw_r_keys,
  )
  let prod_a_pos : Array[JsValue] = []
  let prod_a_rot : Array[JsValue] = []
  let prod_a_op : Array[JsValue] = []
  let crate_a_pos : Array[JsValue] = []
  let crate_a_op : Array[JsValue] = []
  let prod_b_pos : Array[JsValue] = []
  let prod_b_rot : Array[JsValue] = []
  let prod_b_op : Array[JsValue] = []
  let crate_b_pos : Array[JsValue] = []
  let crate_b_op : Array[JsValue] = []
  let pipe_segs = 60
  for k in 0..<=pipe_segs {
    let tk = 360 * k / pipe_segs
    let tf = Float::from_int(tk)
    let (pa, ra) = assembly_product_pos(tk)
    let oa = assembly_item_opacity(tk)
    let ca = assembly_crate_pos(tk)
    prod_a_pos.push(s_key4(tf, pa.x, pa.y, pa.z))
    prod_a_rot.push(s_key4(tf, 0.0F, ra, 0.0F))
    prod_a_op.push(s_key4(tf, oa, 0.0F, 0.0F))
    crate_a_pos.push(s_key4(tf, ca.x, ca.y, ca.z))
    crate_a_op.push(s_key4(tf, oa, 0.0F, 0.0F))
    let tb = tk + 180
    let (pb, rb) = assembly_product_pos(tb)
    let ob = assembly_item_opacity(tb)
    let cb = assembly_crate_pos(tb)
    prod_b_pos.push(s_key4(tf, pb.x, pb.y, pb.z))
    prod_b_rot.push(s_key4(tf, 0.0F, rb, 0.0F))
    prod_b_op.push(s_key4(tf, ob, 0.0F, 0.0F))
    crate_b_pos.push(s_key4(tf, cb.x, cb.y, cb.z))
    crate_b_op.push(s_key4(tf, ob, 0.0F, 0.0F))
  }
  s_track_keys(
    state, 7, product_a, "position", "loop", "linear", 360, prod_a_pos,
  )
  s_track_keys(
    state, 8, product_a, "rotation", "loop", "linear", 360, prod_a_rot,
  )
  s_track_keys(state, 9, product_a, "opacity", "loop", "linear", 360, prod_a_op)
  s_track_keys(
    state, 10, crate_a, "position", "loop", "linear", 360, crate_a_pos,
  )
  s_track_keys(state, 11, crate_a, "opacity", "loop", "linear", 360, crate_a_op)
  s_track_keys(
    state, 12, product_b, "position", "loop", "linear", 360, prod_b_pos,
  )
  s_track_keys(
    state, 13, product_b, "rotation", "loop", "linear", 360, prod_b_rot,
  )
  s_track_keys(
    state, 14, product_b, "opacity", "loop", "linear", 360, prod_b_op,
  )
  s_track_keys(
    state, 15, crate_b, "position", "loop", "linear", 360, crate_b_pos,
  )
  s_track_keys(state, 16, crate_b, "opacity", "loop", "linear", 360, crate_b_op)
  s_track_keys(state, 17, infeed_belt, "uvOffset", "loop", "linear", 180, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, -4.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 18, outfeed_belt, "uvOffset", "loop", "linear", 180, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, -4.0F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 19, seal_head, "position", "loop", "smooth", 180, [
    s_key4(0.0F, 3.10F, 2.28F, -1.85F),
    s_key4(6.0F, 3.10F, 1.56F, -1.85F),
    s_key4(18.0F, 3.10F, 1.56F, -1.85F),
    s_key4(28.0F, 3.10F, 2.28F, -1.85F),
    s_key4(180.0F, 3.10F, 2.28F, -1.85F),
  ])
  s_track_keys(state, 20, laser_fan, "opacity", "loop", "smooth", 180, [
    s_key4(0.0F, 0.22F, 0.0F, 0.0F),
    s_key4(10.0F, 0.72F, 0.0F, 0.0F),
    s_key4(24.0F, 0.22F, 0.0F, 0.0F),
    s_key4(180.0F, 0.22F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 21, beacon, "lampIntensity", "loop", "smooth", 90, [
    s_key4(0.0F, 1.4F, 0.0F, 0.0F),
    s_key4(45.0F, 3.6F, 0.0F, 0.0F),
    s_key4(90.0F, 1.4F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 22, 0, "cameraPosition", "pingpong", "smooth", 360, [
    s_key4(0.0F, 7.6F, 5.4F, 8.6F),
    s_key4(180.0F, 4.2F, 4.8F, 9.4F),
    s_key4(360.0F, -5.8F, 5.6F, 8.8F),
  ])
  s_track_keys(state, 23, 0, "cameraTarget", "pingpong", "smooth", 360, [
    s_key4(0.0F, 0.3F, 1.45F, -0.1F),
    s_key4(180.0F, 0.5F, 1.50F, -0.15F),
    s_key4(360.0F, 0.2F, 1.45F, -0.1F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 7.6F, y: 5.4F, z: 8.6F, })),
    to_js(vec3_array(Vec3F::{ x: 0.3F, y: 1.45F, z: -0.1F, })),
    to_js(1.45F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: 5.5F, y: 11.5F, z: 6.5F, })),
    to_js(0xF5F7FA),
  ])
  s_env(
    state,
    exposure=1.08F,
    ambient_color=0x3B495E,
    ambient_intensity=0.58F,
    shadow_softness=0.35F,
    ao_strength=0.42F,
    ao_radius=0.55F,
    ssr_strength=0.32F,
    bloom_strength=0.28F,
    bloom_threshold=1.18F,
    grade_contrast=1.05F,
    grade_vignette=0.14F,
    ambient_model="sky",
  )
}
