///|
fn assembly_floor_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-floor",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<256 {
        let joint_y = y < 3 || y >= 253
        let sub_y = y == 127 || y == 128
        for x in 0..<256 {
          let joint_x = x < 3 || x >= 253
          let sub_x = x == 127 || x == 128
          let h = ((x * 73856093) ^ (y * 19349663)) & 255
          let grain = (Float::from_int(h) / 255.0F - 0.5F) * 0.032F
          let wave = s_sin(Float::from_int(x) * 0.049F) *
            s_cos(Float::from_int(y) * 0.049F) *
            0.010F
          let mut r = 0.39F + grain + wave
          let mut g = 0.42F + grain + wave
          let mut b = 0.45F + grain + wave
          if joint_x || joint_y {
            r = 0.25F
            g = 0.27F
            b = 0.30F
          } else if sub_x || sub_y {
            r = r - 0.040F
            g = g - 0.040F
            b = b - 0.040F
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
        let edge = abs_float(v - 0.5F) > 0.42F
        let wear = abs_float(v - 0.5F) < 0.28F
        for x in 0..<128 {
          let cleat = x % 16 < 3
          let micro = (x + y * 2) % 8 == 0
          let h = (x * 1664525 + y * 1013904223) & 63
          let grit = (Float::from_int(h) / 63.0F - 0.5F) * 0.024F
          let mut r = 0.14F + grit
          let mut g = 0.15F + grit
          let mut b = 0.165F + grit
          if wear {
            r = r + 0.025F
            g = g + 0.025F
            b = b + 0.025F
          }
          if micro {
            r = r + 0.015F
            g = g + 0.015F
            b = b + 0.015F
          }
          if cleat {
            r = 0.25F + grit
            g = 0.265F + grit
            b = 0.285F + grit
          }
          if edge {
            r = 0.11F
            g = 0.12F
            b = 0.13F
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
fn assembly_wall_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-wall",
    256,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let horiz_seam = y == 0 || y == 1 || y == 64 || y == 65
        for x in 0..<256 {
          let cell = x % 16
          let shade = if cell < 2 {
            -0.080F
          } else if cell < 4 {
            -0.032F
          } else if cell < 10 {
            0.035F
          } else if cell < 12 {
            -0.022F
          } else {
            -0.072F
          }
          let h = ((x * 374761393) ^ (y * 668265263)) & 63
          let noise = (Float::from_int(h) / 63.0F - 0.5F) * 0.016F
          let mut r = 0.68F + shade + noise
          let mut g = 0.71F + shade + noise
          let mut b = 0.75F + shade + noise
          if horiz_seam {
            r = 0.48F
            g = 0.51F
            b = 0.55F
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
fn assembly_shutter_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-shutter",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let slat = y % 8
        let bottom_hazard = y < 14
        let shade = if slat == 0 {
          -0.13F
        } else if slat == 1 {
          -0.05F
        } else if slat < 6 {
          0.04F
        } else {
          -0.03F
        }
        for x in 0..<128 {
          let border = x < 4 || x >= 124
          let mut r = 0.60F + shade
          let mut g = 0.63F + shade
          let mut b = 0.67F + shade
          if bottom_hazard {
            let stripe = (x + y) / 8 % 2 == 0
            if stripe {
              r = 0.90F
              g = 0.68F
              b = 0.09F
            } else {
              r = 0.12F
              g = 0.13F
              b = 0.14F
            }
          } else if border {
            r = 0.40F
            g = 0.43F
            b = 0.47F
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
fn assembly_fence_mesh_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-fence-mesh",
    64,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let wy = y % 16 < 2
        for x in 0..<64 {
          let wx = x % 16 < 2
          if wx || wy {
            let v = if wx && wy { 140 } else { 106 }
            px.push(v)
            px.push(v + 8)
            px.push(v + 16)
            px.push(255)
          } else {
            px.push(0)
            px.push(0)
            px.push(0)
            px.push(255)
          }
        }
      }
      px
    },
  )
}

///|
fn assembly_carton_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-carton",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let yy = 127 - y
        let flute = if yy % 4 == 0 { -0.022F } else { 0.008F }
        let tape = yy >= 58 && yy <= 70
        for x in 0..<128 {
          let h = ((x * 1103515245) ^ (yy * 1597334677)) & 63
          let grain = (Float::from_int(h) / 63.0F - 0.5F) * 0.042F
          let mut r = 0.71F + grain + flute
          let mut g = 0.55F + grain + flute * 0.85F
          let mut b = 0.35F + grain + flute * 0.70F
          if tape {
            r = 0.78F + grain * 0.4F
            g = 0.63F + grain * 0.4F
            b = 0.42F + grain * 0.4F
          }
          let in_label = x >= 80 && x <= 116 && yy >= 18 && yy <= 46
          if in_label {
            let bar = yy >= 32 && yy <= 42 && x >= 84 && x <= 112 && x % 3 != 0
            let header = yy >= 21 && yy <= 25 && x >= 84 && x <= 108
            if bar || header {
              r = 0.12F
              g = 0.13F
              b = 0.15F
            } else {
              r = 0.92F
              g = 0.92F
              b = 0.90F
            }
          }
          let edge = x < 3 || x >= 125 || yy < 3 || yy >= 125
          if edge {
            r = r * 0.80F
            g = g * 0.80F
            b = b * 0.80F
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
fn assembly_product_texture(
  state : AppState,
  key : String,
  base_r : Float,
  base_g : Float,
  base_b : Float,
) -> Int32 {
  s_upload_rgba_cached(state, key, 64, 64, @core.TEXTURE_WRAP_CLAMP, fn() -> Array[
    Int32,
  ] {
    let px : Array[Int32] = []
    for y in 0..<64 {
      let yy = 63 - y
      let fin = if yy % 4 == 0 && yy >= 10 && yy <= 34 { -0.07F } else { 0.0F }
      for x in 0..<64 {
        let bezel = x < 4 || x >= 60 || yy < 4 || yy >= 60
        let plate = x >= 12 && x <= 52 && yy >= 40 && yy <= 54
        let bolt = (x == 8 || x == 55) && (yy == 8 || yy == 55)
        let mut r = base_r + fin
        let mut g = base_g + fin
        let mut b = base_b + fin
        if bezel {
          r = base_r * 0.58F
          g = base_g * 0.58F
          b = base_b * 0.58F
        }
        if plate {
          let text_row = (yy == 44 || yy == 49) &&
            x >= 16 &&
            x <= 48 &&
            x % 4 != 0
          if text_row {
            r = 0.15F
            g = 0.17F
            b = 0.20F
          } else {
            r = 0.88F
            g = 0.90F
            b = 0.93F
          }
        }
        if bolt {
          r = 0.84F
          g = 0.86F
          b = 0.89F
        }
        px.push(s_clamp_byte(r))
        px.push(s_clamp_byte(g))
        px.push(s_clamp_byte(b))
        px.push(255)
      }
    }
    px
  })
}

///|
fn assembly_hmi_screen_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "assembly-hmi-screen",
    128,
    128,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let yy = 127 - y
        for x in 0..<128 {
          let mut r = 0.06F
          let mut g = 0.11F
          let mut b = 0.18F
          let border = x < 4 || x >= 124 || yy < 4 || yy >= 124
          let header = yy >= 4 && yy <= 18 && x >= 4 && x < 124
          let run_pill = yy >= 26 && yy <= 40 && x >= 10 && x <= 54
          let ok_pill = yy >= 26 && yy <= 40 && x >= 62 && x <= 118
          let track_a = yy >= 52 && yy <= 60 && x >= 12 && x <= 116
          let track_b = yy >= 70 && yy <= 78 && x >= 12 && x <= 116
          let bot_node = yy >= 58 && yy <= 72 && x >= 56 && x <= 72
          let bar1 = yy >= 96 && yy <= 116 && x >= 14 && x <= 26
          let bar2 = yy >= 90 && yy <= 116 && x >= 32 && x <= 44
          let bar3 = yy >= 100 && yy <= 116 && x >= 50 && x <= 62
          let bar4 = yy >= 86 && yy <= 116 && x >= 68 && x <= 80
          let bar5 = yy >= 94 && yy <= 116 && x >= 86 && x <= 98
          let bar6 = yy >= 98 && yy <= 116 && x >= 104 && x <= 116
          if border {
            r = 0.16F
            g = 0.22F
            b = 0.30F
          } else if header {
            r = 0.10F
            g = 0.44F
            b = 0.72F
          } else if run_pill {
            r = 0.12F
            g = 0.80F
            b = 0.42F
          } else if ok_pill {
            r = 0.14F
            g = 0.24F
            b = 0.36F
          } else if bot_node {
            r = 0.96F
            g = 0.64F
            b = 0.12F
          } else if track_a || track_b {
            r = 0.24F
            g = 0.68F
            b = 0.92F
          } else if bar1 || bar2 || bar3 || bar4 || bar5 || bar6 {
            r = 0.22F
            g = 0.76F
            b = 0.62F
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
fn assembly_append_panel_quad(
  vertices : Array[Float],
  indices : Array[Int32],
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  p3 : Vec3F,
  nx : Float,
  ny : Float,
  nz : Float,
  su : Float,
  sv : Float,
) -> Unit {
  let base = vertices.length() / 8
  assembly_push_v(vertices, p0.x, p0.y, p0.z, nx, ny, nz, 0.0F, 0.0F)
  assembly_push_v(vertices, p1.x, p1.y, p1.z, nx, ny, nz, su, 0.0F)
  assembly_push_v(vertices, p2.x, p2.y, p2.z, nx, ny, nz, su, sv)
  assembly_push_v(vertices, p3.x, p3.y, p3.z, nx, ny, nz, 0.0F, sv)
  indices.push(base)
  indices.push(base + 1)
  indices.push(base + 2)
  indices.push(base)
  indices.push(base + 2)
  indices.push(base + 3)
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
    let t = 0.036F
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
      half_w * 1.48F,
      half_w * 1.18F,
      half_d * 1.32F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      length,
      0.0F,
      half_w * 1.32F,
      half_w * 0.98F,
      half_d * 1.18F,
    )
    assembly_append_box(
      vertices,
      indices,
      half_w * 1.12F,
      length * 0.5F,
      0.0F,
      half_w * 0.18F,
      length * 0.38F,
      half_d * 0.58F,
    )
    assembly_append_box(
      vertices,
      indices,
      -half_w * 1.12F,
      length * 0.5F,
      0.0F,
      half_w * 0.18F,
      length * 0.38F,
      half_d * 0.58F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      length * 0.18F,
      -half_d * 1.18F,
      half_w * 0.72F,
      length * 0.14F,
      half_d * 0.36F,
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
    let half_len = 6.42F
    let rail_z = 0.62F
    assembly_append_box(
      vertices, indices, 0.0F, 1.00F, rail_z, half_len, 0.088F, 0.055F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.00F,
      -rail_z,
      half_len,
      0.088F,
      0.055F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.91F, 0.0F, half_len, 0.04F, 0.58F,
    )
    assembly_append_box(
      vertices,
      indices,
      -3.50F,
      1.16F,
      0.59F,
      2.75F,
      0.025F,
      0.022F,
    )
    assembly_append_box(
      vertices, indices, 3.50F, 1.16F, 0.59F, 2.75F, 0.025F, 0.022F,
    )
    assembly_append_box(
      vertices,
      indices,
      -3.50F,
      1.16F,
      -0.59F,
      2.75F,
      0.025F,
      0.022F,
    )
    assembly_append_box(
      vertices,
      indices,
      3.50F,
      1.16F,
      -0.59F,
      2.75F,
      0.025F,
      0.022F,
    )
    let brackets = [-5.4F, -3.6F, -1.8F, 1.8F, 3.6F, 5.4F]
    for bx in brackets {
      assembly_append_box(
        vertices, indices, bx, 1.11F, 0.61F, 0.022F, 0.075F, 0.022F,
      )
      assembly_append_box(
        vertices,
        indices,
        bx,
        1.11F,
        -0.61F,
        0.022F,
        0.075F,
        0.022F,
      )
    }
    let legs = [-5.4F, -2.7F, 0.0F, 2.7F, 5.4F]
    for lx in legs {
      assembly_append_box(
        vertices, indices, lx, 0.46F, 0.56F, 0.058F, 0.46F, 0.058F,
      )
      assembly_append_box(
        vertices,
        indices,
        lx,
        0.46F,
        -0.56F,
        0.058F,
        0.46F,
        0.058F,
      )
      assembly_append_box(
        vertices, indices, lx, 0.025F, 0.56F, 0.11F, 0.025F, 0.11F,
      )
      assembly_append_box(
        vertices,
        indices,
        lx,
        0.025F,
        -0.56F,
        0.11F,
        0.025F,
        0.11F,
      )
      assembly_append_box(
        vertices, indices, lx, 0.24F, 0.0F, 0.042F, 0.042F, 0.54F,
      )
    }
    assembly_append_box(
      vertices,
      indices,
      -5.85F,
      0.72F,
      0.78F,
      0.30F,
      0.18F,
      0.16F,
    )
    assembly_append_box(
      vertices,
      indices,
      -5.50F,
      0.72F,
      0.66F,
      0.10F,
      0.14F,
      0.10F,
    )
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
      vertices, indices, 0.0F, 1.38F, 0.78F, 0.088F, 1.38F, 0.088F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.38F,
      -0.78F,
      0.088F,
      1.38F,
      0.088F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 2.74F, 0.0F, 0.15F, 0.11F, 0.94F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 2.54F, 0.64F, 0.08F, 0.12F, 0.12F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      2.54F,
      -0.64F,
      0.08F,
      0.12F,
      0.12F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.045F, 0.78F, 0.18F, 0.045F, 0.18F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.045F,
      -0.78F,
      0.18F,
      0.045F,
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
      vertices, indices, 0.0F, 1.46F, 0.68F, 0.68F, 0.56F, 0.055F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.46F,
      -0.68F,
      0.68F,
      0.56F,
      0.055F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 2.04F, 0.0F, 0.70F, 0.065F, 0.75F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.50F, 0.64F, 0.66F, 0.50F, 0.055F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.50F,
      -0.64F,
      0.66F,
      0.50F,
      0.055F,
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
      vertices, indices, 0.0F, 0.14F, 0.0F, 0.38F, 0.14F, 0.38F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.38F,
      -0.06F,
      0.29F,
      0.17F,
      0.32F,
    )
    assembly_append_box(
      vertices, indices, 0.27F, 0.45F, 0.0F, 0.075F, 0.19F, 0.19F,
    )
    assembly_append_box(
      vertices,
      indices,
      -0.27F,
      0.45F,
      0.0F,
      0.075F,
      0.19F,
      0.19F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.34F,
      -0.40F,
      0.19F,
      0.14F,
      0.10F,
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
      vertices, indices, 0.0F, 0.10F, 0.0F, 0.14F, 0.11F, 0.14F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.22F, 0.0F, 0.44F, 0.052F, 0.115F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.28F, 0.0F, 0.40F, 0.025F, 0.065F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_factory_steel_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-factory-steel", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let back_cols = [-10.15F, -5.05F, 0.0F, 4.35F, 8.65F, 10.15F]
    for cx in back_cols {
      assembly_append_box(
        vertices,
        indices,
        cx,
        3.0F,
        -8.22F,
        0.16F,
        3.0F,
        0.16F,
      )
    }
    let side_cols = [-4.2F, 0.0F, 4.2F, 8.2F]
    for cz in side_cols {
      assembly_append_box(
        vertices,
        indices,
        -10.22F,
        3.0F,
        cz,
        0.16F,
        3.0F,
        0.16F,
      )
      assembly_append_box(
        vertices, indices, 10.22F, 3.0F, cz, 0.16F, 3.0F, 0.16F,
      )
    }
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.14F,
      -8.26F,
      10.3F,
      0.14F,
      0.07F,
    )
    assembly_append_box(
      vertices,
      indices,
      -10.26F,
      0.14F,
      0.0F,
      0.07F,
      0.14F,
      8.4F,
    )
    assembly_append_box(
      vertices, indices, 10.26F, 0.14F, 0.0F, 0.07F, 0.14F, 8.4F,
    )
    assembly_append_box(
      vertices,
      indices,
      -3.0F,
      1.08F,
      -8.27F,
      7.2F,
      0.045F,
      0.045F,
    )
    assembly_append_box(
      vertices,
      indices,
      -10.27F,
      1.08F,
      0.0F,
      0.045F,
      0.045F,
      8.3F,
    )
    assembly_append_box(
      vertices, indices, 10.27F, 1.08F, 0.0F, 0.045F, 0.045F, 8.3F,
    )
    let truss_z = [-8.1F, -5.2F, -2.2F, 2.4F, 5.4F, 8.1F]
    for tz in truss_z {
      assembly_append_box(
        vertices, indices, 0.0F, 5.80F, tz, 10.3F, 0.15F, 0.11F,
      )
    }
    let purlins = [-9.8F, -6.5F, -3.2F, 3.2F, 6.5F, 9.8F]
    for px in purlins {
      assembly_append_box(
        vertices, indices, px, 5.95F, 0.0F, 0.075F, 0.075F, 8.2F,
      )
    }
    let lamp_xs = [-4.2F, 0.0F, 4.2F]
    for lx in lamp_xs {
      assembly_append_box(
        vertices, indices, lx, 5.04F, 0.0F, 0.74F, 0.075F, 0.28F,
      )
      assembly_append_box(
        vertices,
        indices,
        lx - 0.56F,
        5.50F,
        0.0F,
        0.025F,
        0.42F,
        0.025F,
      )
      assembly_append_box(
        vertices,
        indices,
        lx + 0.56F,
        5.50F,
        0.0F,
        0.025F,
        0.42F,
        0.025F,
      )
    }
    assembly_append_box(
      vertices, indices, 0.0F, 5.90F, 0.0F, 5.2F, 0.065F, 0.065F,
    )
    assembly_append_box(
      vertices,
      indices,
      -3.0F,
      5.38F,
      -8.25F,
      6.6F,
      0.06F,
      0.06F,
    )
    assembly_append_box(
      vertices,
      indices,
      -3.0F,
      4.32F,
      -8.25F,
      6.6F,
      0.06F,
      0.06F,
    )
    let mullions = [-9.5F, -7.3F, -5.1F, -2.9F, -0.7F, 1.5F, 3.5F]
    for mx in mullions {
      assembly_append_box(
        vertices,
        indices,
        mx,
        4.85F,
        -8.25F,
        0.045F,
        0.54F,
        0.055F,
      )
    }
    assembly_append_box(
      vertices,
      indices,
      6.5F,
      3.68F,
      -8.22F,
      2.02F,
      0.12F,
      0.14F,
    )
    assembly_append_box(
      vertices,
      indices,
      4.56F,
      1.84F,
      -8.22F,
      0.11F,
      1.84F,
      0.14F,
    )
    assembly_append_box(
      vertices,
      indices,
      8.44F,
      1.84F,
      -8.22F,
      0.11F,
      1.84F,
      0.14F,
    )
    assembly_append_box(
      vertices,
      indices,
      -10.23F,
      2.34F,
      4.8F,
      0.09F,
      0.08F,
      0.66F,
    )
    assembly_append_box(
      vertices,
      indices,
      -10.23F,
      1.15F,
      4.20F,
      0.09F,
      1.15F,
      0.06F,
    )
    assembly_append_box(
      vertices,
      indices,
      -10.23F,
      1.15F,
      5.40F,
      0.09F,
      1.15F,
      0.06F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_safety_fence_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-safety-fence", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    fn post(px : Float, pz : Float) -> Unit {
      assembly_append_box(
        vertices, indices, px, 1.00F, pz, 0.048F, 1.00F, 0.048F,
      )
      assembly_append_box(vertices, indices, px, 0.02F, pz, 0.11F, 0.02F, 0.11F)
    }
    let back_xs = [-6.8F, -4.53F, -2.26F, 0.0F, 2.26F, 4.53F, 6.8F]
    for bx in back_xs {
      post(bx, -5.0F)
    }
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.96F,
      -5.0F,
      6.8F,
      0.036F,
      0.036F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      0.16F,
      -5.0F,
      6.8F,
      0.032F,
      0.032F,
    )
    let side_zs = [-2.70F, -1.00F, 1.00F, 2.70F, 3.85F]
    for sz in side_zs {
      post(-6.8F, sz)
      post(6.8F, sz)
    }
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      1.96F,
      -3.85F,
      0.036F,
      0.036F,
      1.15F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      0.16F,
      -3.85F,
      0.032F,
      0.032F,
      1.15F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      1.96F,
      0.0F,
      0.036F,
      0.036F,
      1.00F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      0.16F,
      0.0F,
      0.032F,
      0.032F,
      1.00F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      1.96F,
      3.275F,
      0.036F,
      0.036F,
      0.575F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.8F,
      0.16F,
      3.275F,
      0.032F,
      0.032F,
      0.575F,
    )
    assembly_append_box(
      vertices,
      indices,
      6.8F,
      1.96F,
      -3.85F,
      0.036F,
      0.036F,
      1.15F,
    )
    assembly_append_box(
      vertices,
      indices,
      6.8F,
      0.16F,
      -3.85F,
      0.032F,
      0.032F,
      1.15F,
    )
    assembly_append_box(
      vertices, indices, 6.8F, 1.96F, 0.0F, 0.036F, 0.036F, 1.00F,
    )
    assembly_append_box(
      vertices, indices, 6.8F, 0.16F, 0.0F, 0.032F, 0.032F, 1.00F,
    )
    assembly_append_box(
      vertices, indices, 6.8F, 1.96F, 3.275F, 0.036F, 0.036F, 0.575F,
    )
    assembly_append_box(
      vertices, indices, 6.8F, 0.16F, 3.275F, 0.032F, 0.032F, 0.575F,
    )
    post(-5.5F, 3.85F)
    post(5.5F, 3.85F)
    assembly_append_box(
      vertices,
      indices,
      -6.15F,
      1.96F,
      3.85F,
      0.65F,
      0.036F,
      0.036F,
    )
    assembly_append_box(
      vertices,
      indices,
      -6.15F,
      0.16F,
      3.85F,
      0.65F,
      0.032F,
      0.032F,
    )
    assembly_append_box(
      vertices, indices, 6.15F, 1.96F, 3.85F, 0.65F, 0.036F, 0.036F,
    )
    assembly_append_box(
      vertices, indices, 6.15F, 0.16F, 3.85F, 0.65F, 0.032F, 0.032F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_fence_panels_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-fence-panels", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let y0 = 0.20F
    let y1 = 1.92F
    let sv = 4.3F
    fn span_x(x0 : Float, x1 : Float, z : Float, nz : Float) -> Unit {
      let su = (x1 - x0) * 2.5F
      assembly_append_panel_quad(
        vertices,
        indices,
        Vec3F::{ x: x0, y: y0, z, },
        Vec3F::{ x: x1, y: y0, z, },
        Vec3F::{ x: x1, y: y1, z, },
        Vec3F::{ x: x0, y: y1, z, },
        0.0F,
        0.0F,
        nz,
        su,
        sv,
      )
    }
    fn span_z(x : Float, z0 : Float, z1 : Float, nx : Float) -> Unit {
      let su = (z1 - z0) * 2.5F
      assembly_append_panel_quad(
        vertices,
        indices,
        Vec3F::{ x, y: y0, z: z0, },
        Vec3F::{ x, y: y0, z: z1, },
        Vec3F::{ x, y: y1, z: z1, },
        Vec3F::{ x, y: y1, z: z0, },
        nx,
        0.0F,
        0.0F,
        su,
        sv,
      )
    }
    span_x(-6.75F, 6.75F, -5.0F, 1.0F)
    span_z(-6.8F, -4.95F, -2.75F, 1.0F)
    span_z(-6.8F, -0.95F, 0.95F, 1.0F)
    span_z(-6.8F, 2.75F, 3.80F, 1.0F)
    span_z(6.8F, -4.95F, -2.75F, -1.0F)
    span_z(6.8F, -0.95F, 0.95F, -1.0F)
    span_z(6.8F, 2.75F, 3.80F, -1.0F)
    span_x(-6.75F, -5.55F, 3.85F, -1.0F)
    span_x(5.55F, 6.75F, 3.85F, -1.0F)
    (vertices, indices)
  })
}

///|
fn assembly_floor_markings_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-floor-markings", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let y = 0.008F
    let h = 0.004F
    let w = 0.065F
    fn box_frame(x0 : Float, x1 : Float, z0 : Float, z1 : Float) -> Unit {
      let cx = (x0 + x1) * 0.5F
      let cz = (z0 + z1) * 0.5F
      let hx = (x1 - x0) * 0.5F
      let hz = (z1 - z0) * 0.5F
      assembly_append_box(vertices, indices, cx, y, z0, hx + w, h, w)
      assembly_append_box(vertices, indices, cx, y, z1, hx + w, h, w)
      assembly_append_box(vertices, indices, x0, y, cz, w, h, hz)
      assembly_append_box(vertices, indices, x1, y, cz, w, h, hz)
    }
    box_frame(-7.25F, 7.25F, -5.35F, 4.35F)
    box_frame(-1.95F, 1.95F, -1.05F, 1.05F)
    box_frame(-9.35F, -7.35F, 2.25F, 4.35F)
    box_frame(7.25F, 9.25F, -4.85F, -2.75F)
    assembly_append_box(vertices, indices, 0.0F, y, 5.25F, 10.3F, h, 0.045F)
    assembly_append_box(vertices, indices, 0.0F, y, 7.15F, 10.3F, h, 0.045F)
    assembly_append_box(vertices, indices, 6.5F, y, -7.50F, 2.05F, h, 0.065F)
    (vertices, indices)
  })
}

///|
fn assembly_pallet_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-pallet", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let runners = [-0.52F, 0.0F, 0.52F]
    for rz in runners {
      assembly_append_box(
        vertices, indices, 0.0F, 0.015F, rz, 0.64F, 0.015F, 0.065F,
      )
      let blocks = [-0.54F, 0.0F, 0.54F]
      for bx in blocks {
        assembly_append_box(
          vertices, indices, bx, 0.075F, rz, 0.075F, 0.045F, 0.065F,
        )
      }
    }
    let planks = [-0.52F, -0.26F, 0.0F, 0.26F, 0.52F]
    for pz in planks {
      assembly_append_box(
        vertices, indices, 0.0F, 0.135F, pz, 0.64F, 0.016F, 0.082F,
      )
    }
    (vertices, indices)
  })
}

///|
fn assembly_sealed_stack_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-sealed-stack", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let cols = [-0.30F, 0.30F]
    let rows = [-0.26F, 0.26F]
    for cx in cols {
      for cz in rows {
        assembly_append_box(
          vertices, indices, cx, 0.22F, cz, 0.27F, 0.21F, 0.23F,
        )
        assembly_append_box(
          vertices, indices, cx, 0.66F, cz, 0.27F, 0.21F, 0.23F,
        )
      }
    }
    assembly_append_box(
      vertices,
      indices,
      -0.28F,
      1.09F,
      0.0F,
      0.27F,
      0.21F,
      0.24F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.28F,
      1.09F,
      -0.05F,
      0.27F,
      0.21F,
      0.24F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_hmi_cabinet_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-hmi-cabinet", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    assembly_append_box(
      vertices, indices, 0.0F, 0.05F, 0.0F, 0.38F, 0.05F, 0.28F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 0.56F, 0.0F, 0.35F, 0.46F, 0.24F,
    )
    assembly_append_box(
      vertices, indices, 0.0F, 1.03F, 0.14F, 0.37F, 0.035F, 0.22F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.32F,
      -0.06F,
      0.34F,
      0.26F,
      0.17F,
    )
    assembly_append_box(
      vertices,
      indices,
      0.0F,
      1.60F,
      -0.08F,
      0.35F,
      0.03F,
      0.19F,
    )
    (vertices, indices)
  })
}

///|
fn assembly_pallet_rack_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "assembly-pallet-rack", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let xs = [-1.55F, 0.0F, 1.55F]
    let zs = [-0.62F, 0.62F]
    for rx in xs {
      for rz in zs {
        assembly_append_box(
          vertices, indices, rx, 1.85F, rz, 0.055F, 1.85F, 0.055F,
        )
      }
      assembly_append_box(
        vertices, indices, rx, 0.85F, 0.0F, 0.032F, 0.032F, 0.62F,
      )
      assembly_append_box(
        vertices, indices, rx, 2.55F, 0.0F, 0.032F, 0.032F, 0.62F,
      )
    }
    let levels = [0.16F, 1.80F, 3.40F]
    for ly in levels {
      assembly_append_box(
        vertices, indices, 0.0F, ly, 0.60F, 1.58F, 0.055F, 0.045F,
      )
      assembly_append_box(
        vertices,
        indices,
        0.0F,
        ly,
        -0.60F,
        1.58F,
        0.055F,
        0.045F,
      )
      assembly_append_box(
        vertices,
        indices,
        0.0F,
        ly - 0.02F,
        0.0F,
        1.52F,
        0.02F,
        0.56F,
      )
    }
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
  let y_pick = 1.225F
  let y_lift = 2.28F
  let y_place = 1.255F
  let jaw_open = 0.37F
  let jaw_closed = 0.285F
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
  let y_in = 1.225F
  let y_in_crate = 1.255F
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
fn assembly_robot_knots() -> Array[Int32] {
  let knots : Array[Int32] = []
  let bounds = [38, 62, 76, 106, 120]
  let mut tick = 0
  while tick < 180 {
    knots.push(tick)
    let step = if tick < 38 {
      3
    } else if tick < 62 {
      6
    } else if tick < 76 {
      3
    } else if tick < 106 {
      1
    } else if tick < 120 {
      3
    } else {
      10
    }
    let mut next = tick + step
    for bound in bounds {
      if tick < bound && next > bound {
        next = bound
      }
    }
    tick = next
  }
  knots.push(180)
  knots
}

///|
fn assembly_product_knots() -> Array[Int32] {
  let knots : Array[Int32] = [0, 40]
  for tick in assembly_robot_knots() {
    if tick >= 62 && tick <= 120 {
      knots.push(tick)
    }
  }
  knots.push(132)
  knots.push(252)
  knots
}

///|
fn assembly_shift_knots(
  knots : Array[Int32],
  shift : Int32,
  length : Int32,
) -> Array[Int32] {
  let shifted : Array[Int32] = []
  for index in 0..<knots.length() {
    let raw = knots[index] + shift
    shifted.push(if raw >= length { raw - length } else { raw })
  }
  for i in 0..<shifted.length() {
    for j in 0..<(shifted.length() - 1 - i) {
      if shifted[j] > shifted[j + 1] {
        let swap = shifted[j]
        shifted[j] = shifted[j + 1]
        shifted[j + 1] = swap
      }
    }
  }
  shifted
}

///|
fn assembly_add_lamp(
  state : AppState,
  target : Int32,
  color : Int32,
  intensity : Float,
) -> Unit {
  let cfg = js_object_new()
  js_set(cfg, "target", to_js(target))
  js_set(cfg, "color", to_js(color))
  js_set(cfg, "intensity", to_js(intensity))
  engine_do(state, "lamp", [to_js(cfg)])
}

///|
fn build_scene_10_assembly(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(110)])
  let floor_tex = assembly_floor_texture(state)
  let belt_tex = assembly_belt_texture(state)
  let wall_tex = assembly_wall_texture(state)
  let shutter_tex = assembly_shutter_texture(state)
  let fence_tex = assembly_fence_mesh_texture(state)
  let carton_tex = assembly_carton_texture(state)
  let prod_blue_tex = assembly_product_texture(
    state, "assembly-product-blue", 0.22F, 0.58F, 0.90F,
  )
  let prod_green_tex = assembly_product_texture(
    state, "assembly-product-green", 0.18F, 0.76F, 0.60F,
  )
  let hmi_tex = assembly_hmi_screen_texture(state)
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
  let factory_steel_mesh = assembly_factory_steel_mesh(state)
  let safety_fence_mesh = assembly_safety_fence_mesh(state)
  let fence_panels_mesh = assembly_fence_panels_mesh(state)
  let floor_markings_mesh = assembly_floor_markings_mesh(state)
  let pallet_mesh = assembly_pallet_mesh(state)
  let sealed_stack_mesh = assembly_sealed_stack_mesh(state)
  let hmi_cabinet_mesh = assembly_hmi_cabinet_mesh(state)
  let pallet_rack_mesh = assembly_pallet_rack_mesh(state)
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.15F, z: 0.0F, },
    Vec3F::{ x: 10.5F, y: 0.15F, z: 8.5F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-epoxy-floor",
  )
  s_mat(state, floor, 0.04F, 0.50F, clearcoat=0.14F)
  engine_do(state, "texture", [to_js(floor), to_js(floor_tex)])
  s_uv(state, floor, 14.0F, 11.0F, 0.0F, 0.0F)
  let walkway = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 0.004F, z: 6.20F, },
    Vec3F::{ x: 10.3F, y: 0.004F, z: 0.90F, },
    Vec3F::zero(),
    0x2E7456,
    label="factory-walkway-strip",
  )
  s_mat(state, walkway, 0.02F, 0.74F)
  let floor_lines = s_spawn_mesh(
    state,
    floor_markings_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xEAB71A,
    label="factory-floor-markings",
  )
  s_mat(state, floor_lines, 0.02F, 0.74F)
  let back_wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 3.0F, z: -8.5F, },
    Vec3F::{ x: 10.6F, y: 3.0F, z: 0.18F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-back-wall",
  )
  s_mat(state, back_wall, 0.12F, 0.72F)
  engine_do(state, "texture", [to_js(back_wall), to_js(wall_tex)])
  s_uv(state, back_wall, 10.0F, 2.0F, 0.0F, 0.0F)
  let left_wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -10.5F, y: 3.0F, z: 0.0F, },
    Vec3F::{ x: 0.18F, y: 3.0F, z: 8.6F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-left-wall",
  )
  s_mat(state, left_wall, 0.12F, 0.72F)
  engine_do(state, "texture", [to_js(left_wall), to_js(wall_tex)])
  s_uv(state, left_wall, 8.0F, 2.0F, 0.0F, 0.0F)
  let right_wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 10.5F, y: 3.0F, z: 0.0F, },
    Vec3F::{ x: 0.18F, y: 3.0F, z: 8.6F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-right-wall",
  )
  s_mat(state, right_wall, 0.12F, 0.72F)
  engine_do(state, "texture", [to_js(right_wall), to_js(wall_tex)])
  s_uv(state, right_wall, 8.0F, 2.0F, 0.0F, 0.0F)
  let front_wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 3.0F, z: 8.5F, },
    Vec3F::{ x: 10.6F, y: 3.0F, z: 0.18F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-front-wall",
  )
  s_mat(state, front_wall, 0.12F, 0.72F)
  engine_do(state, "texture", [to_js(front_wall), to_js(wall_tex)])
  s_uv(state, front_wall, 10.0F, 2.0F, 0.0F, 0.0F)
  let roof_deck_mesh = s_plane_mesh(state)
  let roof_deck = s_spawn_mesh(
    state,
    roof_deck_mesh,
    Vec3F::{ x: 0.0F, y: 6.08F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x687688,
    label="factory-ceiling-deck",
  )
  s_mat(state, roof_deck, 0.0F, 0.90F, emissive=0.44F)
  engine_do(state, "texture", [to_js(roof_deck), to_js(wall_tex)])
  s_uv(state, roof_deck, 10.0F, 6.0F, 0.0F, 0.0F)
  engine_do(state, "opacity", [to_js(roof_deck), to_js(0.92F)])
  engine_do(state, "opacityMode", [to_js(roof_deck), to_js("additive")])
  let factory_steel = s_spawn_mesh(
    state,
    factory_steel_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x5A6675,
    label="factory-steel-structure",
  )
  s_mat(state, factory_steel, 0.36F, 0.74F)
  let shutter = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 6.5F, y: 1.80F, z: -8.28F, },
    Vec3F::{ x: 1.85F, y: 1.80F, z: 0.05F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="factory-shutter-door",
  )
  s_mat(state, shutter, 0.34F, 0.74F)
  engine_do(state, "texture", [to_js(shutter), to_js(shutter_tex)])
  let clerestory = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -3.0F, y: 4.85F, z: -8.29F, },
    Vec3F::{ x: 6.5F, y: 0.50F, z: 0.03F, },
    Vec3F::zero(),
    0xDCEEFF,
    label="factory-clerestory-windows",
  )
  s_mat(state, clerestory, 0.0F, 0.74F, emissive=1.35F)
  let pipe_air = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 5.25F, z: -7.85F, },
    Vec3F::{ x: 0.085F, y: 10.2F, z: 0.085F, },
    Vec3F::{ x: 0.0F, y: 0.0F, z: 1.5707963F, },
    0x3376BA,
    label="factory-overhead-pipe-air",
  )
  s_mat(state, pipe_air, 0.35F, 0.74F)
  let pipe_fire = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 4.96F, z: -7.85F, },
    Vec3F::{ x: 0.072F, y: 10.2F, z: 0.072F, },
    Vec3F::{ x: 0.0F, y: 0.0F, z: 1.5707963F, },
    0xC43834,
    label="factory-overhead-pipe-fire",
  )
  s_mat(state, pipe_fire, 0.35F, 0.74F)
  let personnel_door = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -10.26F, y: 1.15F, z: 4.80F, },
    Vec3F::{ x: 0.04F, y: 1.15F, z: 0.55F, },
    Vec3F::zero(),
    0x667484,
    label="factory-personnel-door",
  )
  s_mat(state, personnel_door, 0.28F, 0.74F)
  let exit_sign = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -10.22F, y: 2.55F, z: 4.80F, },
    Vec3F::{ x: 0.04F, y: 0.15F, z: 0.38F, },
    Vec3F::zero(),
    0x28DC6C,
    label="factory-exit-sign",
  )
  s_mat(state, exit_sign, 0.0F, 0.74F, emissive=1.55F)
  let bollard_l = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 4.45F, y: 0.48F, z: -7.75F, },
    Vec3F::{ x: 0.085F, y: 0.48F, z: 0.085F, },
    Vec3F::zero(),
    0xEAB218,
    label="dock-bollard-left",
  )
  s_mat(state, bollard_l, 0.25F, 0.74F)
  let bollard_r = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 8.55F, y: 0.48F, z: -7.75F, },
    Vec3F::{ x: 0.085F, y: 0.48F, z: 0.085F, },
    Vec3F::zero(),
    0xEAB218,
    label="dock-bollard-right",
  )
  s_mat(state, bollard_r, 0.25F, 0.74F)
  let rack = s_spawn_mesh(
    state,
    pallet_rack_mesh,
    Vec3F::{ x: -6.8F, y: 0.0F, z: -7.2F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x2E5D96,
    label="warehouse-pallet-rack",
  )
  s_mat(state, rack, 0.35F, 0.74F)
  let rack_stack_lo = s_spawn_mesh(
    state,
    sealed_stack_mesh,
    Vec3F::{ x: -7.55F, y: 0.18F, z: -7.2F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="rack-carton-stack-low",
  )
  s_mat(state, rack_stack_lo, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(rack_stack_lo), to_js(carton_tex)])
  let rack_stack_hi = s_spawn_mesh(
    state,
    sealed_stack_mesh,
    Vec3F::{ x: -6.05F, y: 1.82F, z: -7.2F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="rack-carton-stack-high",
  )
  s_mat(state, rack_stack_hi, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(rack_stack_hi), to_js(carton_tex)])
  let supply_pallet = s_spawn_mesh(
    state,
    pallet_mesh,
    Vec3F::{ x: -8.35F, y: 0.0F, z: 3.3F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xBC9058,
    label="supply-pallet",
  )
  s_mat(state, supply_pallet, 0.02F, 0.82F)
  let supply_stack = s_spawn_mesh(
    state,
    sealed_stack_mesh,
    Vec3F::{ x: -8.35F, y: 0.15F, z: 3.3F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="supply-carton-stack",
  )
  s_mat(state, supply_stack, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(supply_stack), to_js(carton_tex)])
  let dispatch_pallet = s_spawn_mesh(
    state,
    pallet_mesh,
    Vec3F::{ x: 8.25F, y: 0.0F, z: -3.8F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xBC9058,
    label="dispatch-pallet",
  )
  s_mat(state, dispatch_pallet, 0.02F, 0.82F)
  let dispatch_stack = s_spawn_mesh(
    state,
    sealed_stack_mesh,
    Vec3F::{ x: 8.25F, y: 0.15F, z: -3.8F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="dispatch-carton-stack",
  )
  s_mat(state, dispatch_stack, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(dispatch_stack), to_js(carton_tex)])
  let fence = s_spawn_mesh(
    state,
    safety_fence_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xEAA918,
    label="workcell-safety-fence",
  )
  s_mat(state, fence, 0.22F, 0.74F)
  let fence_mesh = s_spawn_mesh(
    state,
    fence_panels_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="workcell-fence-mesh",
  )
  s_mat(state, fence_mesh, 0.0F, 0.85F, emissive=0.38F)
  engine_do(state, "texture", [to_js(fence_mesh), to_js(fence_tex)])
  engine_do(state, "opacity", [to_js(fence_mesh), to_js(0.42F)])
  engine_do(state, "opacityMode", [to_js(fence_mesh), to_js("additive")])
  let hmi_cabinet = s_spawn_mesh(
    state,
    hmi_cabinet_mesh,
    Vec3F::{ x: 4.95F, y: 0.0F, z: 0.25F, },
    Vec3F::one(),
    Vec3F::{ x: 0.0F, y: -0.35F, z: 0.0F, },
    0xCFD6DE,
    label="hmi-control-cabinet",
  )
  s_mat(state, hmi_cabinet, 0.26F, 0.74F)
  let hmi_screen = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.32F, z: 0.14F, },
    Vec3F::{ x: 0.26F, y: 0.17F, z: 0.02F, },
    Vec3F::{ x: -0.18F, y: 0.0F, z: 0.0F, },
    0xFFFFFF,
    label="hmi-touchscreen",
  )
  s_mat(state, hmi_screen, 0.0F, 0.74F, emissive=1.30F)
  engine_do(state, "texture", [to_js(hmi_screen), to_js(hmi_tex)])
  engine_do(state, "parent", [to_js(hmi_screen), to_js(hmi_cabinet)])
  let hmi_estop = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.22F, y: 1.09F, z: 0.26F, },
    Vec3F::{ x: 0.045F, y: 0.035F, z: 0.045F, },
    Vec3F::zero(),
    0xE42B2B,
    label="hmi-estop-button",
  )
  s_mat(state, hmi_estop, 0.15F, 0.74F)
  engine_do(state, "parent", [to_js(hmi_estop), to_js(hmi_cabinet)])
  let bay_left = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -4.2F, y: 4.94F, z: 0.0F, },
    Vec3F::{ x: 0.66F, y: 0.045F, z: 0.21F, },
    Vec3F::zero(),
    0xFFF6E8,
    label="highbay-light-left",
  )
  s_mat(state, bay_left, 0.0F, 0.74F, emissive=1.65F)
  assembly_add_lamp(state, bay_left, 0xFFF4E4, 0.62F)
  let bay_center = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 4.94F, z: 0.0F, },
    Vec3F::{ x: 0.66F, y: 0.045F, z: 0.21F, },
    Vec3F::zero(),
    0xFFF6E8,
    label="highbay-light-center",
  )
  s_mat(state, bay_center, 0.0F, 0.74F, emissive=1.65F)
  assembly_add_lamp(state, bay_center, 0xFFF4E4, 0.68F)
  let bay_right = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 4.2F, y: 4.94F, z: 0.0F, },
    Vec3F::{ x: 0.66F, y: 0.045F, z: 0.21F, },
    Vec3F::zero(),
    0xFFF6E8,
    label="highbay-light-right",
  )
  s_mat(state, bay_right, 0.0F, 0.74F, emissive=1.65F)
  assembly_add_lamp(state, bay_right, 0xFFF4E4, 0.62F)
  let infeed_frame = s_spawn_mesh(
    state,
    conveyor_frame_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x8C98A6,
    label="infeed-conveyor-frame",
  )
  s_mat(state, infeed_frame, 0.42F, 0.74F)
  let infeed_belt = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.01F, z: 1.85F, },
    Vec3F::{ x: 6.35F, y: 0.055F, z: 0.56F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="infeed-conveyor-belt",
  )
  s_mat(state, infeed_belt, 0.04F, 0.86F)
  engine_do(state, "texture", [to_js(infeed_belt), to_js(belt_tex)])
  s_uv(state, infeed_belt, 16.0F, 1.0F, 0.0F, 0.0F)
  let outfeed_frame = s_spawn_mesh(
    state,
    conveyor_frame_mesh,
    Vec3F::{ x: 0.0F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x8C98A6,
    label="outfeed-conveyor-frame",
  )
  s_mat(state, outfeed_frame, 0.42F, 0.74F)
  let outfeed_belt = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 1.01F, z: -1.85F, },
    Vec3F::{ x: 6.35F, y: 0.055F, z: 0.56F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="outfeed-conveyor-belt",
  )
  s_mat(state, outfeed_belt, 0.04F, 0.86F)
  engine_do(state, "texture", [to_js(outfeed_belt), to_js(belt_tex)])
  s_uv(state, outfeed_belt, 16.0F, 1.0F, 0.0F, 0.0F)
  let infeed_drum = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 6.38F, y: 0.99F, z: 1.85F, },
    Vec3F::{ x: 0.085F, y: 0.58F, z: 0.085F, },
    Vec3F::{ x: 1.5707963F, y: 0.0F, z: 0.0F, },
    0xC8D2DE,
    label="infeed-end-drum",
  )
  s_mat(state, infeed_drum, 0.68F, 0.74F)
  let outfeed_drum = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 6.38F, y: 0.99F, z: -1.85F, },
    Vec3F::{ x: 0.085F, y: 0.58F, z: 0.085F, },
    Vec3F::{ x: 1.5707963F, y: 0.0F, z: 0.0F, },
    0xC8D2DE,
    label="outfeed-end-drum",
  )
  s_mat(state, outfeed_drum, 0.68F, 0.74F)
  let in_entry = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: -6.15F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x566475,
    label="infeed-entry-hood",
  )
  s_mat(state, in_entry, 0.34F, 0.74F)
  let out_entry = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: -6.15F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x566475,
    label="crate-entry-hood",
  )
  s_mat(state, out_entry, 0.34F, 0.74F)
  let out_exit = s_spawn_mesh(
    state,
    tunnel_mesh,
    Vec3F::{ x: 6.15F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x566475,
    label="dispatch-exit-hood",
  )
  s_mat(state, out_exit, 0.34F, 0.74F)
  let sensor_gantry = s_spawn_mesh(
    state,
    gantry_mesh,
    Vec3F::{ x: -4.9F, y: 0.0F, z: 1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x667486,
    label="optical-sensor-gantry",
  )
  s_mat(state, sensor_gantry, 0.38F, 0.74F)
  let sensor_led = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -4.9F, y: 2.90F, z: 1.85F, },
    Vec3F::{ x: 0.14F, y: 0.075F, z: 0.14F, },
    Vec3F::zero(),
    0x30E882,
    label="sensor-status-led",
  )
  s_mat(state, sensor_led, 0.0F, 0.74F, emissive=1.6F)
  let seal_gantry = s_spawn_mesh(
    state,
    gantry_mesh,
    Vec3F::{ x: 3.10F, y: 0.0F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x5C6B7D,
    label="sealing-scanner-gantry",
  )
  s_mat(state, seal_gantry, 0.38F, 0.74F)
  let seal_head = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 3.10F, y: 2.28F, z: -1.85F, },
    Vec3F::{ x: 0.44F, y: 0.14F, z: 0.42F, },
    Vec3F::zero(),
    0x3574B8,
    label="pneumatic-sealer-head",
  )
  s_mat(state, seal_head, 0.30F, 0.74F, clearcoat=0.35F)
  let laser_fan = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 3.10F, y: 1.82F, z: -1.85F, },
    Vec3F::{ x: 0.016F, y: 0.46F, z: 0.48F, },
    Vec3F::zero(),
    0xFF3A44,
    label="barcode-laser-curtain",
  )
  s_mat(state, laser_fan, 0.0F, 1.0F, emissive=2.0F)
  engine_do(state, "opacity", [to_js(laser_fan), to_js(0.14F)])
  engine_do(state, "opacityMode", [to_js(laser_fan), to_js("additive")])
  let andon_green = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 3.10F, y: 2.94F, z: -1.85F, },
    Vec3F::{ x: 0.072F, y: 0.065F, z: 0.072F, },
    Vec3F::zero(),
    0x2AE068,
    label="andon-stack-green",
  )
  s_mat(state, andon_green, 0.0F, 0.74F, emissive=1.55F)
  let andon_amber = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 3.10F, y: 3.08F, z: -1.85F, },
    Vec3F::{ x: 0.072F, y: 0.065F, z: 0.072F, },
    Vec3F::zero(),
    0xFFA426,
    label="andon-stack-amber",
  )
  s_mat(state, andon_amber, 0.0F, 0.74F, emissive=1.35F)
  let andon_red = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 3.10F, y: 3.22F, z: -1.85F, },
    Vec3F::{ x: 0.072F, y: 0.065F, z: 0.072F, },
    Vec3F::zero(),
    0xA62A2A,
    label="andon-stack-red",
  )
  s_mat(state, andon_red, 0.0F, 0.74F, emissive=0.22F)
  let pedestal = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 0.0F, y: 0.52F, z: 0.0F, },
    Vec3F::{ x: 0.62F, y: 0.52F, z: 0.62F, },
    Vec3F::zero(),
    0x46515E,
    label="robot-base-pedestal",
  )
  s_mat(state, pedestal, 0.42F, 0.74F)
  let turret = s_spawn_mesh(
    state,
    turret_mesh,
    Vec3F::{ x: 0.0F, y: 1.05F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29E1C,
    label="robot-axis1-turret",
  )
  s_mat(state, turret, 0.18F, 0.74F, clearcoat=0.72F)
  let shoulder_arm = s_spawn_mesh(
    state,
    upper_arm_mesh,
    Vec3F::{ x: 0.0F, y: 0.45F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29E1C,
    label="robot-axis2-upper-arm",
  )
  s_mat(state, shoulder_arm, 0.18F, 0.74F, clearcoat=0.72F)
  engine_do(state, "parent", [to_js(shoulder_arm), to_js(turret)])
  let forearm = s_spawn_mesh(
    state,
    forearm_mesh,
    Vec3F::{ x: 0.0F, y: 1.65F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xF29E1C,
    label="robot-axis3-forearm",
  )
  s_mat(state, forearm, 0.18F, 0.74F, clearcoat=0.72F)
  engine_do(state, "parent", [to_js(forearm), to_js(shoulder_arm)])
  let wrist = s_spawn_mesh(
    state,
    wrist_mesh,
    Vec3F::{ x: 0.0F, y: 1.55F, z: 0.0F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x3B4450,
    label="robot-axis4-wrist",
  )
  s_mat(state, wrist, 0.55F, 0.74F)
  engine_do(state, "parent", [to_js(wrist), to_js(forearm)])
  let jaw_left = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -0.37F, y: 0.40F, z: 0.0F, },
    Vec3F::{ x: 0.035F, y: 0.15F, z: 0.10F, },
    Vec3F::zero(),
    0xD0DAE6,
    label="robot-gripper-jaw-left",
  )
  s_mat(state, jaw_left, 0.65F, 0.74F)
  engine_do(state, "parent", [to_js(jaw_left), to_js(wrist)])
  let jaw_right = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.37F, y: 0.40F, z: 0.0F, },
    Vec3F::{ x: 0.035F, y: 0.15F, z: 0.10F, },
    Vec3F::zero(),
    0xD0DAE6,
    label="robot-gripper-jaw-right",
  )
  s_mat(state, jaw_right, 0.65F, 0.74F)
  engine_do(state, "parent", [to_js(jaw_right), to_js(wrist)])
  let product_a = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -6.1F, y: 1.225F, z: 1.85F, },
    Vec3F::{ x: 0.26F, y: 0.16F, z: 0.21F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="product-module-a",
  )
  s_mat(state, product_a, 0.36F, 0.74F, clearcoat=0.55F)
  engine_do(state, "texture", [to_js(product_a), to_js(prod_blue_tex)])
  let product_b = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -6.1F, y: 1.225F, z: 1.85F, },
    Vec3F::{ x: 0.26F, y: 0.16F, z: 0.21F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="product-module-b",
  )
  s_mat(state, product_b, 0.36F, 0.74F, clearcoat=0.55F)
  engine_do(state, "texture", [to_js(product_b), to_js(prod_green_tex)])
  let crate_a = s_spawn_mesh(
    state,
    crate_mesh,
    Vec3F::{ x: -6.1F, y: 1.07F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="packaging-crate-a",
  )
  s_mat(state, crate_a, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(crate_a), to_js(carton_tex)])
  let crate_b = s_spawn_mesh(
    state,
    crate_mesh,
    Vec3F::{ x: -6.1F, y: 1.07F, z: -1.85F, },
    Vec3F::one(),
    Vec3F::zero(),
    0xFFFFFF,
    label="packaging-crate-b",
  )
  s_mat(state, crate_b, 0.02F, 0.86F)
  engine_do(state, "texture", [to_js(crate_b), to_js(carton_tex)])
  let turret_keys : Array[JsValue] = []
  let shoulder_keys : Array[JsValue] = []
  let forearm_keys : Array[JsValue] = []
  let wrist_keys : Array[JsValue] = []
  let jaw_l_keys : Array[JsValue] = []
  let jaw_r_keys : Array[JsValue] = []
  for tk in assembly_robot_knots() {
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
    let oa = assembly_item_opacity(tk)
    let ca = assembly_crate_pos(tk)
    prod_a_op.push(s_key4(tf, oa, 0.0F, 0.0F))
    crate_a_pos.push(s_key4(tf, ca.x, ca.y, ca.z))
    crate_a_op.push(s_key4(tf, oa, 0.0F, 0.0F))
    let tb = tk + 180
    let ob = assembly_item_opacity(tb)
    let cb = assembly_crate_pos(tb)
    prod_b_op.push(s_key4(tf, ob, 0.0F, 0.0F))
    crate_b_pos.push(s_key4(tf, cb.x, cb.y, cb.z))
    crate_b_op.push(s_key4(tf, ob, 0.0F, 0.0F))
  }
  for tk in assembly_product_knots() {
    let (pa, ra) = assembly_product_pos(tk)
    prod_a_pos.push(s_key4(Float::from_int(tk), pa.x, pa.y, pa.z))
    prod_a_rot.push(s_key4(Float::from_int(tk), 0.0F, ra, 0.0F))
  }
  for tk in assembly_shift_knots(assembly_product_knots(), 180, 360) {
    let (pb, rb) = assembly_product_pos(tk)
    prod_b_pos.push(s_key4(Float::from_int(tk), pb.x, pb.y, pb.z))
    prod_b_rot.push(s_key4(Float::from_int(tk), 0.0F, rb, 0.0F))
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
    s_key4(42.0F, -8.07F, 0.0F, 0.0F),
    s_key4(180.0F, -8.07F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 18, outfeed_belt, "uvOffset", "loop", "linear", 180, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, -11.71F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 19, seal_head, "position", "loop", "smooth", 180, [
    s_key4(0.0F, 3.10F, 2.28F, -1.85F),
    s_key4(6.0F, 3.10F, 1.56F, -1.85F),
    s_key4(18.0F, 3.10F, 1.56F, -1.85F),
    s_key4(28.0F, 3.10F, 2.28F, -1.85F),
    s_key4(180.0F, 3.10F, 2.28F, -1.85F),
  ])
  s_track_keys(state, 20, laser_fan, "opacity", "loop", "smooth", 180, [
    s_key4(0.0F, 0.12F, 0.0F, 0.0F),
    s_key4(10.0F, 0.40F, 0.0F, 0.0F),
    s_key4(24.0F, 0.12F, 0.0F, 0.0F),
    s_key4(180.0F, 0.12F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 21, andon_amber, "emissive", "loop", "smooth", 90, [
    s_key4(0.0F, 0.45F, 0.0F, 0.0F),
    s_key4(45.0F, 2.10F, 0.0F, 0.0F),
    s_key4(90.0F, 0.45F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 24, sensor_led, "emissive", "loop", "smooth", 180, [
    s_key4(0.0F, 0.65F, 0.0F, 0.0F),
    s_key4(6.0F, 0.65F, 0.0F, 0.0F),
    s_key4(10.0F, 2.50F, 0.0F, 0.0F),
    s_key4(17.0F, 0.65F, 0.0F, 0.0F),
    s_key4(180.0F, 0.65F, 0.0F, 0.0F),
  ])
  s_track_keys(state, 22, 0, "cameraPosition", "pingpong", "smooth", 360, [
    s_key4(0.0F, 4.3F, 3.6F, 5.75F),
    s_key4(120.0F, 1.05F, 3.3F, 5.85F),
    s_key4(240.0F, -1.5F, 3.5F, 5.7F),
    s_key4(360.0F, -2.6F, 4.2F, 6.5F),
  ])
  s_track_keys(state, 23, 0, "cameraTarget", "pingpong", "smooth", 360, [
    s_key4(0.0F, 0.15F, 1.38F, -0.25F),
    s_key4(120.0F, 0.0F, 1.42F, -0.20F),
    s_key4(240.0F, 0.35F, 1.40F, -0.25F),
    s_key4(360.0F, 0.50F, 1.38F, -0.35F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 4.3F, y: 3.6F, z: 5.75F, })),
    to_js(vec3_array(Vec3F::{ x: 0.15F, y: 1.38F, z: -0.25F, })),
    to_js(1.25F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -3.8F, y: 10.5F, z: 5.8F, })),
    to_js(0xF5F7FB),
  ])
  s_env(
    state,
    exposure=1.02F,
    ambient_color=0x8898AC,
    ambient_intensity=0.86F,
    sky_strength=0.22F,
    shadow_softness=0.45F,
    ao_strength=0.35F,
    ao_radius=0.50F,
    ssr_strength=0.22F,
    bloom_strength=0.10F,
    bloom_threshold=1.60F,
    grade_contrast=1.02F,
    grade_vignette=0.06F,
    ambient_model="sky",
  )
}
