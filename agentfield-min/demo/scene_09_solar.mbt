///|
fn solar_hash(seed : Int32) -> Float {
  let mut h = seed.reinterpret_as_uint() * 747796405U + 2891336453U
  h = h ^ (h >> 15)
  h = h * 277803737U
  h = h ^ (h >> 16)
  let u = h & 0x00FFFFFFU
  Float::from_int(u.reinterpret_as_int()) / 16777216.0F
}

///|
fn solar_noise2(u : Float, v : Float, seed : Int32) -> Float {
  let x = u * 6.2831853F
  let y = v * 3.1415926F
  let f = Float::from_int(seed % 17) * 0.37F
  let a = s_sin(x * 2.0F + f) * s_cos(y * 3.0F - f * 0.5F)
  let b = s_sin(x * 5.0F - y * 4.0F + f * 1.3F) * 0.5F
  let c = s_cos(x * 9.0F + y * 7.0F - f * 2.1F) * 0.25F
  let d = s_sin(x * 15.0F - y * 11.0F + f * 0.7F) * 0.14F
  0.5F + (a + b + c + d) * 0.28F
}

///|
fn solar_sun_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(state, "solar-sun", 128, 64, @core.TEXTURE_WRAP_REPEAT, fn() -> Array[
    Int32,
  ] {
    let px : Array[Int32] = []
    for y in 0..<64 {
      let v = Float::from_int(y) / 64.0F
      for x in 0..<128 {
        let u = Float::from_int(x) / 128.0F
        let n1 = solar_noise2(u * 2.0F, v * 2.0F, 3)
        let n2 = solar_noise2(u * 5.0F + 0.3F, v * 5.0F, 11)
        let cell = clamp_float(n1 * 0.65F + n2 * 0.35F, 0.0F, 1.0F)
        let hot = cell * cell
        let r = 0.88F + hot * 0.12F
        let g = 0.42F + cell * 0.44F + hot * 0.14F
        let b = 0.08F + hot * 0.56F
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
fn solar_earth_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-earth",
    256,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let v = Float::from_int(y) / 128.0F
        let lat = abs_float(v * 2.0F - 1.0F)
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let cont = solar_noise2(u, v, 5) +
            (solar_noise2(u * 2.0F + 0.2F, v * 2.0F, 13) - 0.5F) * 0.45F
          let cloud = solar_noise2(u * 2.0F + 0.41F, v * 3.0F, 29)
          let polar = lat > 0.82F - (cont - 0.5F) * 0.14F
          let mut r = 0.08F
          let mut g = 0.24F
          let mut b = 0.56F
          if polar {
            r = 0.90F
            g = 0.94F
            b = 0.98F
          } else if cont > 0.53F {
            let elev = clamp_float((cont - 0.53F) * 3.2F, 0.0F, 1.0F)
            let arid = clamp_float(
              1.0F - abs_float(lat - 0.28F) * 3.5F,
              0.0F,
              1.0F,
            )
            r = 0.18F + arid * 0.44F + elev * 0.18F
            g = 0.46F + arid * 0.14F - elev * 0.08F
            b = 0.16F + arid * 0.10F + elev * 0.06F
          } else {
            let shelf = clamp_float((cont - 0.42F) * 4.0F, 0.0F, 1.0F)
            r = 0.06F + shelf * 0.06F
            g = 0.20F + shelf * 0.22F
            b = 0.52F + shelf * 0.20F
          }
          if cloud > 0.65F {
            let c_alpha = clamp_float((cloud - 0.65F) * 2.4F, 0.0F, 0.72F)
            r = r + (0.96F - r) * c_alpha
            g = g + (0.98F - g) * c_alpha
            b = b + (1.0F - b) * c_alpha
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
fn solar_mars_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-mars",
    128,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let v = Float::from_int(y) / 64.0F
        let lat = abs_float(v * 2.0F - 1.0F)
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let n = solar_noise2(u * 2.0F, v * 2.0F, 7)
          let fine = solar_noise2(u * 4.0F, v * 4.0F, 19)
          let polar = lat > 0.87F - (n - 0.5F) * 0.08F
          let mut r = 0.68F + (n - 0.5F) * 0.34F + (fine - 0.5F) * 0.14F
          let mut g = 0.30F + (n - 0.5F) * 0.20F + (fine - 0.5F) * 0.08F
          let mut b = 0.16F + (n - 0.5F) * 0.12F
          if polar {
            r = 0.92F
            g = 0.88F
            b = 0.86F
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
fn solar_jupiter_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-jupiter",
    256,
    128,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<128 {
        let v = Float::from_int(y) / 128.0F
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let swirl = (solar_noise2(u * 2.0F, v * 4.0F, 9) - 0.5F) * 0.045F
          let vy = v + swirl
          let b1 = s_sin(vy * 34.0F) * 0.5F + 0.5F
          let b2 = s_cos(vy * 18.0F + 0.8F) * 0.5F + 0.5F
          let eq = clamp_float(1.0F - abs_float(v - 0.5F) * 2.2F, 0.0F, 1.0F)
          let mut r = 0.56F + b1 * 0.28F + eq * 0.08F
          let mut g = 0.42F + b1 * 0.24F + b2 * 0.10F
          let mut b = 0.30F + b2 * 0.18F + b1 * 0.08F
          if b1 < 0.36F {
            r = 0.66F + b2 * 0.14F
            g = 0.34F + b2 * 0.12F
            b = 0.20F + b2 * 0.08F
          }
          let du = (u - 0.36F) * 6.5F
          let dv = (v - 0.63F) * 14.0F
          let spot_d = (du * du + dv * dv).sqrt()
          if spot_d < 1.0F {
            let w = 1.0F - spot_d
            let ring_s = 0.5F + 0.5F * s_sin(spot_d * 9.0F)
            r = r + (0.86F - r) * w * 0.9F
            g = g + (0.28F + ring_s * 0.12F - g) * w * 0.9F
            b = b + (0.16F - b) * w * 0.9F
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
fn solar_saturn_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-saturn",
    128,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let v = Float::from_int(y) / 64.0F
        let polar = clamp_float(
          (abs_float(v * 2.0F - 1.0F) - 0.72F) * 3.5F,
          0.0F,
          1.0F,
        )
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let n = (solar_noise2(u * 2.0F, v * 3.0F, 15) - 0.5F) * 0.025F
          let vy = v + n
          let band = s_sin(vy * 28.0F) * 0.5F + 0.5F
          let soft = s_cos(vy * 12.0F) * 0.5F + 0.5F
          let r = (0.76F + band * 0.14F) * (1.0F - polar * 0.25F)
          let g = (0.66F + band * 0.12F + soft * 0.05F) * (1.0F - polar * 0.15F)
          let b = 0.44F + soft * 0.14F + polar * 0.12F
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
fn solar_ice_band_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-ice-bands",
    128,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let v = Float::from_int(y) / 64.0F
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let streak = solar_noise2(u * 2.0F, v * 6.0F, 23)
          let band = s_sin(v * 22.0F + streak * 0.8F) * 0.5F + 0.5F
          let bright = if streak > 0.72F {
            (streak - 0.72F) * 0.9F
          } else {
            0.0F
          }
          let base = 0.74F + band * 0.18F + bright
          px.push(s_clamp_byte(base * 0.96F))
          px.push(s_clamp_byte(base))
          px.push(s_clamp_byte(base * 1.04F))
          px.push(255)
        }
      }
      px
    },
  )
}

///|
fn solar_rock_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-rock",
    128,
    64,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let v = Float::from_int(y) / 64.0F
        for x in 0..<128 {
          let u = Float::from_int(x) / 128.0F
          let n1 = solar_noise2(u * 2.0F, v * 2.0F, 31)
          let n2 = solar_noise2(u * 6.0F, v * 6.0F, 47)
          let crater = if n2 < 0.32F {
            -0.22F
          } else if n2 < 0.40F {
            0.12F
          } else {
            0.0F
          }
          let shade = clamp_float(
            0.56F + (n1 - 0.5F) * 0.42F + crater,
            0.22F,
            0.98F,
          )
          px.push(s_clamp_byte(shade))
          px.push(s_clamp_byte(shade * 0.98F))
          px.push(s_clamp_byte(shade * 0.95F))
          px.push(255)
        }
      }
      px
    },
  )
}

///|
fn solar_saturn_ring_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-ring-saturn",
    256,
    16,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for _y in 0..<16 {
        for x in 0..<256 {
          let u = Float::from_int(x) / 255.0F
          let fine = s_sin(u * 190.0F) * 0.5F + 0.5F
          let med = s_cos(u * 58.0F + 0.6F) * 0.5F + 0.5F
          let mut r = 0.84F
          let mut g = 0.76F
          let mut b = 0.60F
          let mut a = 0.0F
          if u >= 0.05F && u < 0.22F {
            let t = (u - 0.05F) / 0.17F
            r = 0.64F + fine * 0.10F
            g = 0.58F + fine * 0.08F
            b = 0.50F + fine * 0.06F
            a = 0.26F + t * 0.22F + fine * 0.08F
          } else if u >= 0.22F && u < 0.59F {
            r = 0.88F + fine * 0.10F
            g = 0.79F + med * 0.10F
            b = 0.60F + med * 0.12F
            a = 0.78F + fine * 0.14F + med * 0.06F
          } else if u >= 0.59F && u < 0.67F {
            r = 0.36F
            g = 0.34F
            b = 0.32F
            a = 0.05F
          } else if u >= 0.67F && u < 0.87F {
            r = 0.80F + fine * 0.08F
            g = 0.74F + med * 0.08F
            b = 0.62F + med * 0.08F
            a = 0.62F + fine * 0.12F
          } else if u >= 0.87F && u < 0.90F {
            r = 0.42F
            g = 0.40F
            b = 0.36F
            a = 0.08F
          } else if u >= 0.90F && u < 0.97F {
            r = 0.78F
            g = 0.74F
            b = 0.66F
            a = 0.48F * (1.0F - (u - 0.90F) / 0.07F)
          }
          px.push(s_clamp_byte(r))
          px.push(s_clamp_byte(g))
          px.push(s_clamp_byte(b))
          px.push(s_clamp_byte(a))
        }
      }
      px
    },
  )
}

///|
fn solar_faint_ring_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-ring-faint",
    128,
    16,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for _y in 0..<16 {
        for x in 0..<128 {
          let u = Float::from_int(x) / 127.0F
          let r1 = clamp_float(1.0F - abs_float(u - 0.32F) * 9.0F, 0.0F, 1.0F)
          let r2 = clamp_float(1.0F - abs_float(u - 0.62F) * 11.0F, 0.0F, 1.0F)
          let r3 = clamp_float(1.0F - abs_float(u - 0.84F) * 14.0F, 0.0F, 1.0F)
          let halo = clamp_float(s_sin(u * 3.1415926F), 0.0F, 1.0F) * 0.22F
          let a = clamp_float(
            halo + r1 * 0.42F + r2 * 0.56F + r3 * 0.48F,
            0.0F,
            0.78F,
          )
          let shade = 0.76F + (r1 + r2 + r3) * 0.16F
          px.push(s_clamp_byte(shade))
          px.push(s_clamp_byte(shade))
          px.push(s_clamp_byte(shade))
          px.push(s_clamp_byte(a))
        }
      }
      px
    },
  )
}

///|
fn solar_push_vertex(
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
fn solar_ring_disc_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "solar-ring-disc", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let segs = 84
    let r_in = 0.58F
    let r_out = 1.24F
    for side in 0..<2 {
      let base = vertices.length() / 8
      let ny = if side == 0 { 0.94F } else { -0.94F }
      let y_off = if side == 0 { 0.002F } else { -0.002F }
      for i in 0..<=segs {
        let t = Float::from_int(i) / Float::from_int(segs)
        let angle = t * 6.2831853F
        let c = s_cos(angle)
        let s = s_sin(angle)
        let nr = 0.34F
        solar_push_vertex(
          vertices,
          c * r_in,
          y_off,
          s * r_in,
          c * nr,
          ny,
          s * nr,
          0.0F,
          t,
        )
        solar_push_vertex(
          vertices,
          c * r_out,
          y_off,
          s * r_out,
          c * nr,
          ny,
          s * nr,
          1.0F,
          t,
        )
      }
      for i in 0..<segs {
        let a = base + i * 2
        let b = a + 1
        let c = a + 2
        let d = a + 3
        if side == 0 {
          indices.push(a)
          indices.push(c)
          indices.push(b)
          indices.push(b)
          indices.push(c)
          indices.push(d)
        } else {
          indices.push(a)
          indices.push(b)
          indices.push(c)
          indices.push(b)
          indices.push(d)
          indices.push(c)
        }
      }
    }
    (vertices, indices)
  })
}

///|
fn solar_append_rock(
  vertices : Array[Float],
  indices : Array[Int32],
  cx : Float,
  cy : Float,
  cz : Float,
  rx : Float,
  ry : Float,
  rz : Float,
  yaw : Float,
  pitch : Float,
  seed : Int32,
) -> Unit {
  let phi = 1.6180339F
  let inv = 1.0F / (1.0F + phi * phi).sqrt()
  let a = inv
  let b = phi * inv
  let raw_x = [-a, a, -a, a, 0.0F, 0.0F, 0.0F, 0.0F, b, b, -b, -b]
  let raw_y = [b, b, -b, -b, -a, a, -a, a, 0.0F, 0.0F, 0.0F, 0.0F]
  let raw_z = [0.0F, 0.0F, 0.0F, 0.0F, b, b, -b, -b, -a, a, -a, a]
  let cyaw = s_cos(yaw)
  let syaw = s_sin(yaw)
  let cp = s_cos(pitch)
  let sp = s_sin(pitch)
  let base = vertices.length() / 8
  for i in 0..<12 {
    let jitter = 0.72F + solar_hash(seed * 31 + i * 7 + 3) * 0.56F
    let lx = raw_x[i] * rx * jitter
    let ly = raw_y[i] * ry * jitter
    let lz = raw_z[i] * rz * jitter
    let py = ly * cp - lz * sp
    let pz = ly * sp + lz * cp
    let wx = lx * cyaw + pz * syaw
    let wz = -lx * syaw + pz * cyaw
    let n = vector_normalize(Vec3F::{ x: wx, y: py, z: wz, })
    let u = 0.5F + raw_x[i] * 0.45F
    let v = 0.5F + raw_y[i] * 0.45F
    solar_push_vertex(vertices, cx + wx, cy + py, cz + wz, n.x, n.y, n.z, u, v)
  }
  let tris = [
    0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2,
    10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4,
    11, 6, 2, 10, 8, 6, 7, 9, 8, 1,
  ]
  for t in tris {
    indices.push(base + t)
  }
}

///|
fn solar_asteroid_belt_mesh(
  state : AppState,
  key : String,
  count : Int32,
  r_min : Float,
  r_max : Float,
  y_spread : Float,
  size_min : Float,
  size_max : Float,
  seed_base : Int32,
) -> Int32 {
  s_upload_mesh_cached(state, key, fn() -> (Array[Float], Array[Int32]) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    for i in 0..<count {
      let s = seed_base + i * 19
      let angle = (Float::from_int(i) + solar_hash(s + 1)) /
        Float::from_int(count) *
        6.2831853F
      let u_r = (solar_hash(s + 2) + solar_hash(s + 3)) * 0.5F
      let radius = r_min + u_r * (r_max - r_min)
      let y = (solar_hash(s + 4) - 0.5F) * 2.0F * y_spread
      let sz = size_min +
        solar_hash(s + 5) * solar_hash(s + 6) * (size_max - size_min)
      let sx = sz * (0.78F + solar_hash(s + 7) * 0.55F)
      let sy = sz * (0.62F + solar_hash(s + 8) * 0.50F)
      let szz = sz * (0.78F + solar_hash(s + 9) * 0.55F)
      let yaw = solar_hash(s + 10) * 6.2831853F
      let pitch = solar_hash(s + 11) * 3.1415926F
      solar_append_rock(
        vertices,
        indices,
        s_cos(angle) * radius,
        y,
        s_sin(angle) * radius,
        sx,
        sy,
        szz,
        yaw,
        pitch,
        s,
      )
    }
    (vertices, indices)
  })
}

///|
fn solar_append_orbit_ribbon(
  vertices : Array[Float],
  indices : Array[Int32],
  rx : Float,
  rz : Float,
  half_width : Float,
  segs : Int32,
) -> Unit {
  let base = vertices.length() / 8
  for i in 0..<=segs {
    let t = Float::from_int(i) / Float::from_int(segs)
    let angle = t * 6.2831853F
    let c = s_cos(angle)
    let s = s_sin(angle)
    let ix = c * (rx - half_width)
    let iz = s * (rz - half_width)
    let ox = c * (rx + half_width)
    let oz = s * (rz + half_width)
    solar_push_vertex(vertices, ix, 0.0F, iz, 0.0F, 1.0F, 0.0F, 0.0F, t)
    solar_push_vertex(vertices, ox, 0.0F, oz, 0.0F, 1.0F, 0.0F, 1.0F, t)
  }
  for i in 0..<segs {
    let a = base + i * 2
    let b = a + 1
    let c = a + 2
    let d = a + 3
    indices.push(a)
    indices.push(c)
    indices.push(b)
    indices.push(b)
    indices.push(c)
    indices.push(d)
  }
}

///|
fn solar_ecliptic_orbits_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "solar-orbits-ecliptic", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let radii = [
      2.05F, 2.85F, 3.75F, 4.70F, 5.90F, 7.75F, 10.05F, 12.15F, 13.50F,
    ]
    for r in radii {
      solar_append_orbit_ribbon(vertices, indices, r, r, 0.036F, 88)
    }
    (vertices, indices)
  })
}

///|
fn solar_unit_orbit_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "solar-orbit-unit", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    solar_append_orbit_ribbon(vertices, indices, 1.0F, 1.0F, 0.0028F, 96)
    (vertices, indices)
  })
}

///|
fn solar_starfield_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "solar-starfield", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let count = 420
    for i in 0..<count {
      let s = 9001 + i * 17
      let theta = solar_hash(s + 1) * 6.2831853F
      let cos_phi = solar_hash(s + 2) * 2.0F - 1.0F
      let sin_phi = clamp_float(1.0F - cos_phi * cos_phi, 0.0F, 1.0F).sqrt()
      let dist = 24.5F + solar_hash(s + 3) * 4.5F
      let cx = s_cos(theta) * sin_phi * dist
      let cy = cos_phi * dist
      let cz = s_sin(theta) * sin_phi * dist
      let sz = 0.045F + solar_hash(s + 4) * solar_hash(s + 5) * 0.095F
      let base = vertices.length() / 8
      solar_push_vertex(vertices, cx, cy + sz, cz, 0.0F, 1.0F, 0.0F, 0.5F, 0.0F)
      solar_push_vertex(
        vertices,
        cx,
        cy - sz,
        cz,
        0.0F,
        -1.0F,
        0.0F,
        0.5F,
        1.0F,
      )
      solar_push_vertex(vertices, cx + sz, cy, cz, 1.0F, 0.0F, 0.0F, 1.0F, 0.5F)
      solar_push_vertex(
        vertices,
        cx - sz,
        cy,
        cz,
        -1.0F,
        0.0F,
        0.0F,
        0.0F,
        0.5F,
      )
      solar_push_vertex(vertices, cx, cy, cz + sz, 0.0F, 0.0F, 1.0F, 0.5F, 0.5F)
      solar_push_vertex(
        vertices,
        cx,
        cy,
        cz - sz,
        0.0F,
        0.0F,
        -1.0F,
        0.5F,
        0.5F,
      )
      let oct = [
        0, 4, 2, 0, 2, 5, 0, 5, 3, 0, 3, 4, 1, 2, 4, 1, 5, 2, 1, 3, 5, 1, 4, 3,
      ]
      for idx in oct {
        indices.push(base + idx)
      }
    }
    (vertices, indices)
  })
}

///|
fn build_scene_09_solar(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(109)])
  let sphere = s_build_sphere(state, 0.5F, 36, 22)
  let ring_mesh = solar_ring_disc_mesh(state)
  let belt_inner_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-inner", 220, 5.30F, 6.02F, 0.24F, 0.032F, 0.115F, 4100,
  )
  let belt_outer_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-outer", 220, 5.95F, 6.58F, 0.30F, 0.030F, 0.105F, 6300,
  )
  let kuiper_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-kuiper", 220, 14.05F, 15.25F, 0.58F, 0.042F, 0.135F, 8200,
  )
  let ecliptic_orbits = solar_ecliptic_orbits_mesh(state)
  let unit_orbit = solar_unit_orbit_mesh(state)
  let starfield_mesh = solar_starfield_mesh(state)
  let sun_tex = solar_sun_texture(state)
  let earth_tex = solar_earth_texture(state)
  let mars_tex = solar_mars_texture(state)
  let jupiter_tex = solar_jupiter_texture(state)
  let saturn_tex = solar_saturn_texture(state)
  let ice_tex = solar_ice_band_texture(state)
  let rock_tex = solar_rock_texture(state)
  let saturn_ring_tex = solar_saturn_ring_texture(state)
  let faint_ring_tex = solar_faint_ring_texture(state)
  let stars = s_spawn_mesh(
    state,
    starfield_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xD8E8FF,
    label="deep-space-starfield",
  )
  s_mat(state, stars, 0.0F, 1.0F, emissive=2.8F)
  let orbits = s_spawn_mesh(
    state,
    ecliptic_orbits,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x5A88C8,
    label="ecliptic-orbit-guides",
  )
  s_mat(state, orbits, 0.0F, 1.0F, emissive=0.92F)
  engine_do(state, "opacity", [to_js(orbits), to_js(0.32F)])
  engine_do(state, "opacityMode", [to_js(orbits), to_js("additive")])
  let pluto_guide = s_spawn_mesh(
    state,
    unit_orbit,
    Vec3F::{ x: 0.6F, y: 0.0F, z: -0.3F, },
    Vec3F::{ x: 14.2F, y: 1.0F, z: 13.1F, },
    Vec3F::{ x: 0.14F, y: 0.0F, z: -0.10F, },
    0xA48CE0,
    label="pluto-inclined-orbit",
  )
  s_mat(state, pluto_guide, 0.0F, 1.0F, emissive=0.88F)
  engine_do(state, "opacity", [to_js(pluto_guide), to_js(0.30F)])
  engine_do(state, "opacityMode", [to_js(pluto_guide), to_js("additive")])
  let eris_guide = s_spawn_mesh(
    state,
    unit_orbit,
    Vec3F::{ x: -0.4F, y: 0.0F, z: 0.4F, },
    Vec3F::{ x: 14.9F, y: 1.0F, z: 13.8F, },
    Vec3F::{ x: -0.18F, y: 0.0F, z: 0.14F, },
    0x7CC0E0,
    label="eris-inclined-orbit",
  )
  s_mat(state, eris_guide, 0.0F, 1.0F, emissive=0.82F)
  engine_do(state, "opacity", [to_js(eris_guide), to_js(0.26F)])
  engine_do(state, "opacityMode", [to_js(eris_guide), to_js("additive")])
  let sun = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 2.24F, y: 2.24F, z: 2.24F, },
    Vec3F::zero(),
    0xFFE296,
    label="sun-photosphere",
  )
  s_mat(state, sun, 0.0F, 0.5F, emissive=2.8F)
  engine_do(state, "texture", [to_js(sun), to_js(sun_tex)])
  engine_do(state, "emissiveTexture", [to_js(sun), to_js(sun_tex)])
  let sun_lamp1 = js_object_new()
  js_set(sun_lamp1, "target", to_js(sun))
  js_set(sun_lamp1, "color", to_js(0xFFF2CC))
  js_set(sun_lamp1, "intensity", to_js(8.0F))
  engine_do(state, "lamp", [to_js(sun_lamp1)])
  let corona = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 2.66F, y: 2.66F, z: 2.66F, },
    Vec3F::zero(),
    0xFF9C3C,
    label="sun-corona-shell",
  )
  s_mat(state, corona, 0.0F, 1.0F, emissive=1.55F)
  engine_do(state, "opacity", [to_js(corona), to_js(0.32F)])
  engine_do(state, "opacityMode", [to_js(corona), to_js("additive")])
  let sun_top = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.0F, y: 0.85F, z: 0.0F, },
    Vec3F::{ x: 0.04F, y: 0.04F, z: 0.04F, },
    Vec3F::zero(),
    0xFFE2A8,
    label="sun-ecliptic-light",
  )
  engine_do(state, "opacity", [to_js(sun_top), to_js(0.0F)])
  let sun_lamp2 = js_object_new()
  js_set(sun_lamp2, "target", to_js(sun_top))
  js_set(sun_lamp2, "color", to_js(0xFFE4AC))
  js_set(sun_lamp2, "intensity", to_js(6.5F))
  engine_do(state, "lamp", [to_js(sun_lamp2)])
  s_track_keys(state, 1, sun, "rotation", "loop", "linear", 360, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(360.0F, 0.0F, 6.28318F, 0.0F),
  ])
  s_track_keys(state, 2, sun, "uvOffset", "loop", "linear", 360, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(360.0F, 0.45F, 0.12F, 0.0F),
  ])
  s_track_noise(
    state,
    3,
    sun,
    "lampIntensity",
    180,
    Vec3F::{ x: 7.4F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.3F, y: 0.0F, z: 0.0F, },
    2.5F,
    2,
    19,
  )
  s_track_noise(
    state,
    4,
    corona,
    "scale",
    180,
    Vec3F::{ x: 2.66F, y: 2.66F, z: 2.66F, },
    Vec3F::{ x: 0.06F, y: 0.06F, z: 0.06F, },
    2.0F,
    2,
    23,
  )
  let mercury = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 2.05F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.34F, y: 0.34F, z: 0.34F, },
    Vec3F::zero(),
    0xB6ABA0,
    label="mercury",
  )
  s_mat(state, mercury, 0.05F, 0.88F)
  engine_do(state, "texture", [to_js(mercury), to_js(rock_tex)])
  s_track_orbit(
    state,
    5,
    mercury,
    "position",
    Vec3F::zero(),
    2.05F,
    2.05F,
    90,
    62.0F,
    0.0F,
  )
  s_track_keys(state, 6, mercury, "rotation", "loop", "linear", 180, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, 0.0F, 6.28318F, 0.0F),
  ])
  let venus = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 2.85F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.50F, y: 0.50F, z: 0.50F, },
    Vec3F::zero(),
    0xECCD8E,
    label="venus",
  )
  s_mat(state, venus, 0.0F, 0.64F, scatter=0.28F)
  engine_do(state, "texture", [to_js(venus), to_js(ice_tex)])
  s_track_orbit(
    state,
    7,
    venus,
    "position",
    Vec3F::zero(),
    2.85F,
    2.85F,
    120,
    35.0F,
    0.0F,
  )
  s_track_keys(state, 8, venus, "rotation", "loop", "linear", 360, [
    s_key4(0.0F, 0.0F, 6.28318F, 0.0F),
    s_key4(360.0F, 0.0F, 0.0F, 0.0F),
  ])
  let earth = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 3.75F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.56F, y: 0.56F, z: 0.56F, },
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.41F, },
    0xFFFFFF,
    label="earth",
  )
  s_mat(state, earth, 0.04F, 0.42F, clearcoat=0.45F, scatter=0.14F)
  engine_do(state, "texture", [to_js(earth), to_js(earth_tex)])
  s_track_orbit(
    state,
    9,
    earth,
    "position",
    Vec3F::zero(),
    3.75F,
    3.75F,
    180,
    15.0F,
    0.0F,
  )
  s_track_keys(state, 10, earth, "rotation", "loop", "linear", 120, [
    s_key4(0.0F, 0.0F, 0.0F, 0.41F),
    s_key4(120.0F, 0.0F, 6.28318F, 0.41F),
  ])
  let moon = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.92F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.28F, y: 0.28F, z: 0.28F, },
    Vec3F::zero(),
    0xD0D6DE,
    label="earth-moon",
  )
  s_mat(state, moon, 0.0F, 0.90F)
  engine_do(state, "texture", [to_js(moon), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(moon), to_js(earth)])
  s_track_orbit(
    state,
    11,
    moon,
    "position",
    Vec3F::zero(),
    0.92F,
    0.92F,
    60,
    10.0F,
    0.0F,
  )
  let mars = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 4.70F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.42F, y: 0.42F, z: 0.42F, },
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.44F, },
    0xFFFFFF,
    label="mars",
  )
  s_mat(state, mars, 0.0F, 0.82F)
  engine_do(state, "texture", [to_js(mars), to_js(mars_tex)])
  s_track_orbit(
    state,
    12,
    mars,
    "position",
    Vec3F::zero(),
    4.70F,
    4.70F,
    240,
    185.0F,
    0.0F,
  )
  s_track_keys(state, 13, mars, "rotation", "loop", "linear", 120, [
    s_key4(0.0F, 0.0F, 0.0F, 0.44F),
    s_key4(120.0F, 0.0F, 6.28318F, 0.44F),
  ])
  let belt_inner = s_spawn_mesh(
    state,
    belt_inner_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xA89C8E,
    label="main-asteroid-belt-inner",
  )
  s_mat(state, belt_inner, 0.06F, 0.86F)
  engine_do(state, "texture", [to_js(belt_inner), to_js(rock_tex)])
  s_track_keys(state, 14, belt_inner, "rotation", "loop", "linear", 360, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(360.0F, 0.0F, 6.28318F, 0.0F),
  ])
  let belt_outer = s_spawn_mesh(
    state,
    belt_outer_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8E867E,
    label="main-asteroid-belt-outer",
  )
  s_mat(state, belt_outer, 0.08F, 0.88F)
  engine_do(state, "texture", [to_js(belt_outer), to_js(rock_tex)])
  s_track_keys(state, 15, belt_outer, "rotation", "loop", "linear", 720, [
    s_key4(0.0F, 0.0F, 0.6F, 0.0F),
    s_key4(720.0F, 0.0F, 6.88318F, 0.0F),
  ])
  let ceres = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 5.90F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.34F, y: 0.32F, z: 0.34F, },
    Vec3F::zero(),
    0xCEC4B6,
    label="dwarf-ceres",
  )
  s_mat(state, ceres, 0.04F, 0.84F)
  engine_do(state, "texture", [to_js(ceres), to_js(rock_tex)])
  s_track_orbit(
    state,
    16,
    ceres,
    "position",
    Vec3F::zero(),
    5.90F,
    5.90F,
    360,
    40.0F,
    0.0F,
  )
  s_track_keys(
    state,
    17,
    ceres,
    "position",
    "loop",
    "smooth",
    360,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(90.0F, 0.0F, 0.38F, 0.0F),
      s_key4(180.0F, 0.0F, 0.0F, 0.0F),
      s_key4(270.0F, 0.0F, -0.38F, 0.0F),
      s_key4(360.0F, 0.0F, 0.0F, 0.0F),
    ],
    relative=true,
  )
  let jupiter = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 7.75F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 1.52F, y: 1.44F, z: 1.52F, },
    Vec3F::{ x: 0.05F, y: 0.0F, z: 0.0F, },
    0xFFFFFF,
    label="jupiter",
  )
  s_mat(state, jupiter, 0.0F, 0.62F, scatter=0.18F)
  engine_do(state, "texture", [to_js(jupiter), to_js(jupiter_tex)])
  s_track_orbit(
    state,
    18,
    jupiter,
    "position",
    Vec3F::zero(),
    7.75F,
    7.75F,
    360,
    95.0F,
    0.0F,
  )
  s_track_keys(state, 19, jupiter, "rotation", "loop", "linear", 90, [
    s_key4(0.0F, 0.05F, 0.0F, 0.0F),
    s_key4(90.0F, 0.05F, 6.28318F, 0.0F),
  ])
  let jupiter_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::zero(),
    Vec3F::{ x: 0.78F, y: 1.0F, z: 0.78F, },
    Vec3F::zero(),
    0xB89878,
    label="jupiter-gossamer-ring",
  )
  s_mat(state, jupiter_ring, 0.0F, 0.74F, emissive=0.14F, scatter=0.4F)
  engine_do(state, "texture", [to_js(jupiter_ring), to_js(faint_ring_tex)])
  engine_do(state, "opacity", [to_js(jupiter_ring), to_js(0.24F)])
  engine_do(state, "parent", [to_js(jupiter_ring), to_js(jupiter)])
  let io = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 0.80F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.16F, y: 0.16F, z: 0.16F, },
    Vec3F::zero(),
    0xE8C858,
    label="jupiter-io",
  )
  s_mat(state, io, 0.0F, 0.78F)
  engine_do(state, "texture", [to_js(io), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(io), to_js(jupiter)])
  s_track_orbit(
    state,
    20,
    io,
    "position",
    Vec3F::zero(),
    0.80F,
    0.80F,
    60,
    18.0F,
    0.0F,
  )
  let saturn = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 10.05F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 1.30F, y: 1.20F, z: 1.30F, },
    Vec3F::{ x: 0.466F, y: 0.0F, z: 0.0F, },
    0xFFFFFF,
    label="saturn",
  )
  s_mat(state, saturn, 0.0F, 0.64F, scatter=0.22F)
  engine_do(state, "texture", [to_js(saturn), to_js(saturn_tex)])
  s_track_orbit(
    state,
    21,
    saturn,
    "position",
    Vec3F::zero(),
    10.05F,
    10.05F,
    720,
    65.0F,
    0.0F,
  )
  s_track_keys(state, 22, saturn, "rotation", "loop", "linear", 120, [
    s_key4(0.0F, 0.466F, 0.0F, 0.0F),
    s_key4(120.0F, 0.466F, 6.28318F, 0.0F),
  ])
  let saturn_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::zero(),
    Vec3F::{ x: 1.26F, y: 1.0F, z: 1.26F, },
    Vec3F::zero(),
    0xF2E2BE,
    label="saturn-cassini-rings",
  )
  s_mat(state, saturn_ring, 0.05F, 0.56F, emissive=0.34F, scatter=0.62F)
  engine_do(state, "texture", [to_js(saturn_ring), to_js(saturn_ring_tex)])
  engine_do(state, "opacity", [to_js(saturn_ring), to_js(0.94F)])
  engine_do(state, "parent", [to_js(saturn_ring), to_js(saturn)])
  let titan = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 1.56F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.21F, y: 0.21F, z: 0.21F, },
    Vec3F::zero(),
    0xE4AC5C,
    label="saturn-titan",
  )
  s_mat(state, titan, 0.0F, 0.66F, scatter=0.35F)
  engine_do(state, "texture", [to_js(titan), to_js(ice_tex)])
  engine_do(state, "parent", [to_js(titan), to_js(saturn)])
  s_track_orbit(
    state,
    23,
    titan,
    "position",
    Vec3F::zero(),
    1.56F,
    1.56F,
    90,
    30.0F,
    0.0F,
  )
  let uranus = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 12.15F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.92F, y: 0.90F, z: 0.92F, },
    Vec3F::{ x: 0.12F, y: 0.35F, z: 1.54F, },
    0x8CE4EC,
    label="uranus",
  )
  s_mat(state, uranus, 0.02F, 0.48F, clearcoat=0.25F, scatter=0.24F)
  engine_do(state, "texture", [to_js(uranus), to_js(ice_tex)])
  s_track_orbit(
    state,
    24,
    uranus,
    "position",
    Vec3F::zero(),
    12.15F,
    12.15F,
    720,
    345.0F,
    0.0F,
  )
  s_track_keys(state, 25, uranus, "uvOffset", "loop", "linear", 180, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(180.0F, 1.0F, 0.0F, 0.0F),
  ])
  let uranus_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::zero(),
    Vec3F::{ x: 1.08F, y: 1.0F, z: 1.08F, },
    Vec3F::zero(),
    0xA8ECFA,
    label="uranus-vertical-rings",
  )
  s_mat(state, uranus_ring, 0.05F, 0.54F, emissive=0.28F, scatter=0.52F)
  engine_do(state, "texture", [to_js(uranus_ring), to_js(faint_ring_tex)])
  engine_do(state, "opacity", [to_js(uranus_ring), to_js(0.54F)])
  engine_do(state, "parent", [to_js(uranus_ring), to_js(uranus)])
  let neptune = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 13.50F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.88F, y: 0.86F, z: 0.88F, },
    Vec3F::{ x: 0.49F, y: 0.0F, z: 0.0F, },
    0x3B72F2,
    label="neptune",
  )
  s_mat(state, neptune, 0.04F, 0.46F, clearcoat=0.3F, scatter=0.24F)
  engine_do(state, "texture", [to_js(neptune), to_js(ice_tex)])
  s_track_orbit(
    state,
    26,
    neptune,
    "position",
    Vec3F::zero(),
    13.50F,
    13.50F,
    720,
    585.0F,
    0.0F,
  )
  s_track_keys(state, 27, neptune, "rotation", "loop", "linear", 180, [
    s_key4(0.0F, 0.49F, 0.0F, 0.0F),
    s_key4(180.0F, 0.49F, 6.28318F, 0.0F),
  ])
  let neptune_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::zero(),
    Vec3F::{ x: 1.02F, y: 1.0F, z: 1.02F, },
    Vec3F::zero(),
    0x78A8F6,
    label="neptune-adams-ring",
  )
  s_mat(state, neptune_ring, 0.05F, 0.56F, emissive=0.30F, scatter=0.50F)
  engine_do(state, "texture", [to_js(neptune_ring), to_js(faint_ring_tex)])
  engine_do(state, "opacity", [to_js(neptune_ring), to_js(0.50F)])
  engine_do(state, "parent", [to_js(neptune_ring), to_js(neptune)])
  let triton = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 1.15F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.25F, y: 0.25F, z: 0.25F, },
    Vec3F::zero(),
    0xD2C4D4,
    label="neptune-triton",
  )
  s_mat(state, triton, 0.0F, 0.72F)
  engine_do(state, "texture", [to_js(triton), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(triton), to_js(neptune)])
  s_track_orbit(
    state,
    28,
    triton,
    "position",
    Vec3F::zero(),
    1.15F,
    1.15F,
    90,
    20.0F,
    0.0F,
  )
  let kuiper = s_spawn_mesh(
    state,
    kuiper_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8EA4C0,
    label="kuiper-icy-belt",
  )
  s_mat(state, kuiper, 0.06F, 0.78F)
  engine_do(state, "texture", [to_js(kuiper), to_js(rock_tex)])
  s_track_keys(state, 29, kuiper, "rotation", "loop", "linear", 720, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(720.0F, 0.0F, 6.28318F, 0.0F),
  ])
  let pluto = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 14.2F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.38F, y: 0.38F, z: 0.38F, },
    Vec3F::zero(),
    0xE6D0B4,
    label="dwarf-pluto",
  )
  s_mat(state, pluto, 0.02F, 0.72F, emissive=0.06F)
  engine_do(state, "texture", [to_js(pluto), to_js(rock_tex)])
  s_track_orbit(
    state,
    30,
    pluto,
    "position",
    Vec3F::{ x: 0.6F, y: 0.0F, z: -0.3F, },
    14.2F,
    13.1F,
    720,
    435.0F,
    0.0F,
  )
  s_track_keys(
    state,
    31,
    pluto,
    "position",
    "loop",
    "smooth",
    720,
    [
      s_key4(0.0F, 0.0F, 0.8F, 0.0F),
      s_key4(180.0F, 0.0F, 1.85F, 0.0F),
      s_key4(360.0F, 0.0F, 0.0F, 0.0F),
      s_key4(540.0F, 0.0F, -1.85F, 0.0F),
      s_key4(720.0F, 0.0F, 0.8F, 0.0F),
    ],
    relative=true,
  )
  let charon = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 1.32F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.54F, y: 0.54F, z: 0.54F, },
    Vec3F::zero(),
    0xB6B0AE,
    label="pluto-charon",
  )
  s_mat(state, charon, 0.0F, 0.84F)
  engine_do(state, "texture", [to_js(charon), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(charon), to_js(pluto)])
  s_track_orbit(
    state,
    32,
    charon,
    "position",
    Vec3F::zero(),
    1.32F,
    1.32F,
    60,
    15.0F,
    0.0F,
  )
  let eris = s_spawn_mesh(
    state,
    sphere,
    Vec3F::{ x: 14.9F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.38F, y: 0.38F, z: 0.38F, },
    Vec3F::zero(),
    0xE4F0FF,
    label="dwarf-eris",
  )
  s_mat(state, eris, 0.04F, 0.50F, emissive=0.08F, clearcoat=0.35F)
  engine_do(state, "texture", [to_js(eris), to_js(rock_tex)])
  s_track_orbit(
    state,
    33,
    eris,
    "position",
    Vec3F::{ x: -0.4F, y: 0.0F, z: 0.4F, },
    14.9F,
    13.8F,
    720,
    215.0F,
    0.0F,
  )
  s_track_keys(
    state,
    34,
    eris,
    "position",
    "loop",
    "smooth",
    720,
    [
      s_key4(0.0F, 0.0F, -0.8F, 0.0F),
      s_key4(180.0F, 0.0F, -2.25F, 0.0F),
      s_key4(360.0F, 0.0F, 0.0F, 0.0F),
      s_key4(540.0F, 0.0F, 2.25F, 0.0F),
      s_key4(720.0F, 0.0F, -0.8F, 0.0F),
    ],
    relative=true,
  )
  s_track_keys(state, 35, 0, "cameraPosition", "pingpong", "smooth", 720, [
    s_key4(0.0F, -0.8F, 9.2F, 15.6F),
    s_key4(360.0F, 4.4F, 7.8F, 15.0F),
    s_key4(720.0F, -3.6F, 9.8F, 14.9F),
  ])
  s_track_keys(state, 36, 0, "cameraTarget", "pingpong", "smooth", 720, [
    s_key4(0.0F, 0.0F, -0.4F, 0.2F),
    s_key4(360.0F, 0.8F, -0.3F, 0.4F),
    s_key4(720.0F, -0.6F, -0.4F, 0.1F),
  ])
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: -0.8F, y: 9.2F, z: 15.6F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: -0.4F, z: 0.2F, })),
    to_js(1.18F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: 1.5F, y: 14.5F, z: 11.5F, })),
    to_js(0x2A3852),
  ])
  s_env(
    state,
    exposure=1.06F,
    ambient_color=0x1C2A44,
    ambient_intensity=0.28F,
    bloom_strength=0.44F,
    bloom_threshold=1.12F,
    grade_vignette=0.14F,
  )
}
