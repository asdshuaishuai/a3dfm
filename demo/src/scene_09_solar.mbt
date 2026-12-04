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
fn solar_venus_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "solar-venus-uv",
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
          let chevron = u * 3.0F - lat * lat * 2.2F
          let warp = solar_noise2(u * 2.0F, v * 4.0F, 37) - 0.5F
          let streak = s_sin(chevron * 6.2831853F + warp * 3.2F) * 0.5F + 0.5F
          let fine = s_sin(chevron * 12.566371F + warp * 5.0F + v * 6.0F) * 0.5F +
            0.5F
          let band = s_sin(lat * 18.0F + warp * 1.8F) * 0.5F + 0.5F
          let du = u - 0.62F
          let dv = v - 0.46F
          let spot = du * du / 0.0072F + dv * dv / 0.018F
          let dark = if spot < 1.0F { (1.0F - spot) * 0.46F } else { 0.0F }
          let pt = clamp_float((lat - 0.62F) / 0.30F, 0.0F, 1.0F)
          let collar = pt * pt * (3.0F - 2.0F * pt) * 0.16F
          let grain = solar_noise2(u * 6.0F, v * 9.0F, 47) - 0.5F
          let tone = clamp_float(
            0.70F +
            (streak - 0.5F) * 0.36F +
            (fine - 0.5F) * 0.10F +
            (band - 0.5F) * 0.14F +
            grain * 0.10F -
            dark +
            collar,
            0.0F,
            1.0F,
          )
          px.push(s_clamp_byte(tone))
          px.push(s_clamp_byte(tone * 0.92F + 0.03F))
          px.push(s_clamp_byte(tone * 0.64F + 0.05F))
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
priv struct SolarOrbit {
  a : Float
  e : Float
  inc : Float
  omega : Float
  node : Float
  m0 : Float
  period : Int32
  retrograde : Bool
}

///|
fn solar_kepler_point(orbit : SolarOrbit, mean_anomaly : Float) -> Vec3F {
  let e = orbit.e.to_double()
  let mut m = mean_anomaly.to_double() % 6.283185307179586
  if m < 0.0 {
    m += 6.283185307179586
  }
  let mut ea = m + e * @math.sin(m)
  for _ in 0..<7 {
    let f = ea - e * @math.sin(ea) - m
    let df = 1.0 - e * @math.cos(ea)
    ea = ea - f / df
  }
  let a = orbit.a.to_double()
  let cos_e = @math.cos(ea)
  let sin_e = @math.sin(ea)
  let p = a * (cos_e - e)
  let q_mag = a * (1.0 - e * e).sqrt() * sin_e
  let q = if orbit.retrograde { -q_mag } else { q_mag }
  let cw = @math.cos(orbit.omega.to_double())
  let sw = @math.sin(orbit.omega.to_double())
  let x1 = p * cw - q * sw
  let y1 = p * sw + q * cw
  let ci = @math.cos(orbit.inc.to_double())
  let si = @math.sin(orbit.inc.to_double())
  let y2 = y1 * ci
  let z2 = y1 * si
  let cn = @math.cos(orbit.node.to_double())
  let sn = @math.sin(orbit.node.to_double())
  let xa = x1 * cn - y2 * sn
  let ya = x1 * sn + y2 * cn
  Vec3F::{
    x: Float::from_double(xa),
    y: Float::from_double(z2),
    z: Float::from_double(-ya),
  }
}

///|
fn solar_orbit_normal(orbit : SolarOrbit) -> Vec3F {
  let ci = @math.cos(orbit.inc.to_double())
  let si = @math.sin(orbit.inc.to_double())
  let cn = @math.cos(orbit.node.to_double())
  let sn = @math.sin(orbit.node.to_double())
  let nx = si * sn
  let ny = -si * cn
  Vec3F::{
    x: Float::from_double(nx),
    y: Float::from_double(ci),
    z: Float::from_double(-ny),
  }
}

///|
fn solar_append_kepler_ribbon(
  vertices : Array[Float],
  indices : Array[Int32],
  orbit : SolarOrbit,
  half_width : Float,
  segs : Int32,
) -> Unit {
  let base = vertices.length() / 8
  let normal = solar_orbit_normal(orbit)
  for i in 0..<=segs {
    let t = Float::from_int(i) / Float::from_int(segs)
    let m = t * 6.2831853F
    let pos = solar_kepler_point(orbit, m)
    let next_pos = solar_kepler_point(orbit, m + 0.02F)
    let tx = next_pos.x - pos.x
    let ty = next_pos.y - pos.y
    let tz = next_pos.z - pos.z
    let rx = ty * normal.z - tz * normal.y
    let ry = tz * normal.x - tx * normal.z
    let rz = tx * normal.y - ty * normal.x
    let rlen = (rx * rx + ry * ry + rz * rz).sqrt()
    let inv = if rlen > 0.0001F { 1.0F / rlen } else { 1.0F }
    let ox = rx * inv * half_width
    let oy = ry * inv * half_width
    let oz = rz * inv * half_width
    solar_push_vertex(
      vertices,
      pos.x - ox,
      pos.y - oy,
      pos.z - oz,
      normal.x,
      normal.y,
      normal.z,
      0.0F,
      t,
    )
    solar_push_vertex(
      vertices,
      pos.x + ox,
      pos.y + oy,
      pos.z + oz,
      normal.x,
      normal.y,
      normal.z,
      1.0F,
      t,
    )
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
fn solar_ecliptic_orbits_mesh(
  state : AppState,
  orbits : Array[SolarOrbit],
) -> Int32 {
  s_upload_mesh_cached(state, "solar-orbits-kepler-v2", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    for orbit in orbits {
      solar_append_kepler_ribbon(vertices, indices, orbit, 0.036F, 92)
    }
    (vertices, indices)
  })
}

///|
fn solar_single_orbit_mesh(
  state : AppState,
  key : String,
  orbit : SolarOrbit,
) -> Int32 {
  s_upload_mesh_cached(state, key, fn() -> (Array[Float], Array[Int32]) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    solar_append_kepler_ribbon(vertices, indices, orbit, 0.036F, 96)
    (vertices, indices)
  })
}

///|
fn solar_anchor_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "solar-orbit-anchor", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = [0, 1, 2]
    solar_push_vertex(vertices, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F)
    solar_push_vertex(
      vertices, 0.001F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F,
    )
    solar_push_vertex(
      vertices, 0.0F, 0.0F, 0.001F, 0.0F, 1.0F, 0.0F, 0.0F, 1.0F,
    )
    (vertices, indices)
  })
}

///|
fn solar_knot_tick(
  orbit : SolarOrbit,
  index : Int32,
  segments : Int32,
) -> Int32 {
  if index == segments {
    orbit.period
  } else {
    orbit.period * index / segments
  }
}

///|
fn solar_kepler_at(orbit : SolarOrbit, tick : Int32) -> Vec3F {
  solar_kepler_point(
    orbit,
    orbit.m0 +
    6.2831853F * Float::from_int(tick) / Float::from_int(orbit.period),
  )
}

///|
fn solar_is_knot(orbit : SolarOrbit, segments : Int32, moment : Int32) -> Bool {
  let k = moment * segments / orbit.period
  (k < segments && solar_knot_tick(orbit, k, segments) == moment) ||
  (k + 1 < segments && solar_knot_tick(orbit, k + 1, segments) == moment)
}

///|
fn solar_track_kepler(
  state : AppState,
  id : Int32,
  target : Int32,
  orbit : SolarOrbit,
  segments : Int32,
) -> Unit {
  let keys : Array[JsValue] = []
  for k in 0..<=segments {
    let tick_k = solar_knot_tick(orbit, k, segments)
    let pos = solar_kepler_at(orbit, tick_k)
    keys.push(s_key4(Float::from_int(tick_k), pos.x, pos.y, pos.z))
  }
  s_track_keys(
    state,
    id,
    target,
    "position",
    "loop",
    "linear",
    orbit.period,
    keys,
  )
}

///|
fn solar_visit_point(
  orbit : SolarOrbit,
  tick : Int32,
  distance : Float,
  tilt_deg : Float,
) -> Vec3F {
  let pos = solar_kepler_at(orbit, tick)
  let flat = (pos.x * pos.x + pos.z * pos.z).sqrt()
  let tilt = tilt_deg * 0.01745329F
  let along = distance * Float::from_double(@math.sin(tilt.to_double()))
  let lift = distance * Float::from_double(@math.cos(tilt.to_double()))
  Vec3F::{
    x: pos.x - along * pos.x / flat,
    y: pos.y + lift,
    z: pos.z - along * pos.z / flat,
  }
}

///|
fn solar_camera_tour(
  state : AppState,
  orbit : SolarOrbit,
  length : Int32,
  dive_from : Int32,
  visit_until : Int32,
) -> Unit {
  let segments = 48
  let wide = fn(tick : Int32) -> Vec3F {
    let phase = 6.2831853F * Float::from_int(tick) / Float::from_int(length)
    let az = 315.0F + 6.0F * Float::from_double(@math.sin(phase.to_double()))
    let radius = 11.6F + 0.4F * Float::from_double(@math.cos(phase.to_double()))
    let rad = az * 0.01745329F
    Vec3F::{
      x: radius * Float::from_double(@math.cos(rad.to_double())),
      y: 13.8F,
      z: -radius * Float::from_double(@math.sin(rad.to_double())),
    }
  }
  let centre = Vec3F::{ x: 0.0F, y: -0.4F, z: -0.2F, }
  let above = fn(tick : Int32) -> Vec3F {
    solar_visit_point(orbit, tick, 0.75F, 35.0F)
  }
  let blend = fn(a : Vec3F, b : Vec3F, s : Float) -> Vec3F {
    Vec3F::{
      x: a.x + (b.x - a.x) * s,
      y: a.y + (b.y - a.y) * s,
      z: a.z + (b.z - a.z) * s,
    }
  }
  let ease = fn(s : Float) -> Float {
    let square = s * s
    square * (3.0F - 2.0F * s)
  }
  let camera : Array[JsValue] = []
  let target : Array[JsValue] = []
  let add = fn(tick : Int32, cam : Vec3F, aim : Vec3F) -> Unit {
    camera.push(s_key4(Float::from_int(tick), cam.x, cam.y, cam.z))
    target.push(s_key4(Float::from_int(tick), aim.x, aim.y, aim.z))
  }
  let mut visit_from = dive_from + 50
  while !solar_is_knot(orbit, segments, visit_from % orbit.period) {
    visit_from += 1
  }
  let mut visit_last = visit_until
  while !solar_is_knot(orbit, segments, visit_last % orbit.period) {
    visit_last -= 1
  }
  for i in 0..<=3 {
    let t = dive_from * i / 3
    add(t, wide(t), centre)
  }
  for i in 1..<=6 {
    let s = ease(Float::from_int(i) / 7.0F)
    let t = dive_from + (visit_from - dive_from) * i / 7
    add(
      t,
      blend(wide(dive_from), above(visit_from), s),
      blend(centre, solar_kepler_at(orbit, visit_from), s),
    )
  }
  for t in visit_from..<=visit_last {
    if solar_is_knot(orbit, segments, t % orbit.period) {
      add(t, above(t), solar_kepler_at(orbit, t))
    }
  }
  let back_to = visit_last + 50
  for i in 1..<=6 {
    let s = ease(Float::from_int(i) / 7.0F)
    let t = visit_last + (back_to - visit_last) * i / 7
    add(
      t,
      blend(above(visit_last), wide(back_to), s),
      blend(solar_kepler_at(orbit, visit_last), centre, s),
    )
  }
  for i in 0..<=7 {
    let t = back_to + (length - back_to) * i / 7
    add(t, wide(t), centre)
  }
  s_track_keys(state, 32, 0, "cameraPosition", "loop", "linear", length, camera)
  s_track_keys(state, 33, 0, "cameraTarget", "loop", "linear", length, target)
}

///|
fn solar_spawn_anchor(
  state : AppState,
  anchor_mesh : Int32,
  pos : Vec3F,
  label : String,
) -> Int32 {
  let anchor = s_spawn_mesh(
    state,
    anchor_mesh,
    pos,
    Vec3F::one(),
    Vec3F::zero(),
    0x000000,
    label~,
  )
  engine_do(state, "opacity", [to_js(anchor), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(anchor), to_js("additive")])
  anchor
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

///|
fn solar_spin_anchor(
  state : AppState,
  anchor_mesh : Int32,
  parent : Int32,
  pos : Vec3F,
  tilt_deg : Float,
  lon_deg : Float,
  label : String,
) -> Int32 {
  let anchor = s_spawn_mesh(
    state,
    anchor_mesh,
    pos,
    Vec3F::one(),
    Vec3F::{
      x: -tilt_deg * 0.017453292F,
      y: (lon_deg - 90.0F) * 0.017453292F,
      z: 0.0F,
    },
    0x000000,
    label~,
  )
  if parent > 0 {
    engine_do(state, "parent", [to_js(anchor), to_js(parent)])
  }
  engine_do(state, "opacity", [to_js(anchor), to_js(0.0F)])
  engine_do(state, "opacityMode", [to_js(anchor), to_js("additive")])
  anchor
}

///|
fn solar_track_spin(
  state : AppState,
  id : Int32,
  target : Int32,
  period : Int32,
  retrograde : Bool,
) -> Unit {
  s_track_keys(state, id, target, "rotation", "loop", "linear", period, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(
      Float::from_int(period),
      0.0F,
      if retrograde {
        -6.28318F
      } else {
        6.28318F
      },
      0.0F,
    ),
  ])
}

///|
fn solar_orbit_axis(
  state : AppState,
  anchor_mesh : Int32,
  orbit_anchor : Int32,
  orbit : SolarOrbit,
  label : String,
) -> Int32 {
  let n = solar_orbit_normal(orbit)
  let sign = if orbit.retrograde { -1.0F } else { 1.0F }
  let nx = sign * n.x
  let ny = sign * n.y
  let nz = sign * n.z
  let tilt = Float::from_double(@math.acos(ny.to_double())) * 57.29578F
  let mut lon = Float::from_double(
      @math.atan2((-nz).to_double(), nx.to_double()),
    ) *
    57.29578F
  if lon < 0.0F {
    lon += 360.0F
  }
  solar_spin_anchor(
    state,
    anchor_mesh,
    orbit_anchor,
    Vec3F::zero(),
    tilt,
    lon,
    label,
  )
}

///|
fn solar_moon_anchors(
  state : AppState,
  anchor_mesh : Int32,
  orbit : SolarOrbit,
  parent : Int32,
  orbit_id : Int32,
  name : String,
) -> Int32 {
  let orbit_anchor = solar_spawn_anchor(
    state,
    anchor_mesh,
    solar_kepler_point(orbit, orbit.m0),
    "\{name}-orbit-anchor",
  )
  engine_do(state, "parent", [to_js(orbit_anchor), to_js(parent)])
  solar_track_kepler(state, orbit_id, orbit_anchor, orbit, 24)
  solar_orbit_axis(state, anchor_mesh, orbit_anchor, orbit, "\{name}-spin-axis")
}

///|
fn build_scene_09_solar(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(109)])
  let sphere = s_build_sphere(state, 0.5F, 36, 22)
  let ring_mesh = solar_ring_disc_mesh(state)
  let anchor_mesh = solar_anchor_mesh(state)
  let belt_inner_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-inner", 220, 5.30F, 6.02F, 0.24F, 0.032F, 0.115F, 4100,
  )
  let belt_outer_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-outer", 220, 5.95F, 6.58F, 0.30F, 0.030F, 0.105F, 6300,
  )
  let kuiper_mesh = solar_asteroid_belt_mesh(
    state, "solar-belt-kuiper", 220, 14.05F, 15.25F, 0.58F, 0.042F, 0.135F, 8200,
  )
  let mercury_orbit = SolarOrbit::{
    a: 2.08F,
    e: 0.2056F,
    inc: 0.1222F,
    omega: 0.508F,
    node: 0.843F,
    m0: 1.6174F,
    period: 101,
    retrograde: false,
  }
  let venus_orbit = SolarOrbit::{
    a: 2.85F,
    e: 0.0068F,
    inc: 0.0592F,
    omega: 0.958F,
    node: 1.338F,
    m0: 5.6431F,
    period: 162,
    retrograde: false,
  }
  let earth_orbit = SolarOrbit::{
    a: 3.70F,
    e: 0.0167F,
    inc: 0.0F,
    omega: 1.796F,
    node: 0.0F,
    m0: 5.7324F,
    period: 240,
    retrograde: false,
  }
  let moon_orbit = SolarOrbit::{
    a: 0.56F,
    e: 0.0549F,
    inc: 0.0898F,
    omega: 0.4F,
    node: 0.2F,
    m0: 0.6F,
    period: 56,
    retrograde: false,
  }
  let mars_orbit = SolarOrbit::{
    a: 4.68F,
    e: 0.0934F,
    inc: 0.0323F,
    omega: 5.000F,
    node: 0.865F,
    m0: 2.3008F,
    period: 341,
    retrograde: false,
  }
  let ceres_orbit = SolarOrbit::{
    a: 5.88F,
    e: 0.0758F,
    inc: 0.1848F,
    omega: 1.284F,
    node: 1.402F,
    m0: 5.4400F,
    period: 481,
    retrograde: false,
  }
  let jupiter_orbit = SolarOrbit::{
    a: 7.70F,
    e: 0.0489F,
    inc: 0.0227F,
    omega: 4.779F,
    node: 1.755F,
    m0: 2.0344F,
    period: 721,
    retrograde: false,
  }
  let io_orbit = SolarOrbit::{
    a: 1.22F,
    e: 0.0041F,
    inc: 0.01F,
    omega: 0.0F,
    node: 0.0F,
    m0: 1.1F,
    period: 48,
    retrograde: false,
  }
  let saturn_orbit = SolarOrbit::{
    a: 9.85F,
    e: 0.0565F,
    inc: 0.0434F,
    omega: 5.924F,
    node: 1.984F,
    m0: 5.0015F,
    period: 1043,
    retrograde: false,
  }
  let titan_orbit = SolarOrbit::{
    a: 1.98F,
    e: 0.0288F,
    inc: 0.02F,
    omega: 0.5F,
    node: 0.3F,
    m0: 2.1F,
    period: 84,
    retrograde: false,
  }
  let uranus_orbit = SolarOrbit::{
    a: 11.75F,
    e: 0.0457F,
    inc: 0.0134F,
    omega: 1.692F,
    node: 1.292F,
    m0: 4.4946F,
    period: 1359,
    retrograde: false,
  }
  let neptune_orbit = SolarOrbit::{
    a: 13.25F,
    e: 0.0113F,
    inc: 0.0309F,
    omega: 4.770F,
    node: 2.299F,
    m0: 5.5643F,
    period: 1627,
    retrograde: false,
  }
  let triton_orbit = SolarOrbit::{
    a: 1.04F,
    e: 0.0001F,
    inc: 0.40F,
    omega: 0.2F,
    node: 1.1F,
    m0: 1.4F,
    period: 76,
    retrograde: true,
  }
  let pluto_orbit = SolarOrbit::{
    a: 13.45F,
    e: 0.135F,
    inc: 0.2995F,
    omega: 1.986F,
    node: 1.925F,
    m0: 0.9418F,
    period: 1664,
    retrograde: false,
  }
  let charon_orbit = SolarOrbit::{
    a: 0.50F,
    e: 0.002F,
    inc: 0.0F,
    omega: 0.0F,
    node: 0.4F,
    m0: 1.6F,
    period: 52,
    retrograde: false,
  }
  let eris_orbit = SolarOrbit::{
    a: 13.85F,
    e: 0.125F,
    inc: 0.4538F,
    omega: 2.0192F,
    node: 0.626F,
    m0: 3.6912F,
    period: 1740,
    retrograde: false,
  }
  let ecliptic_orbits = solar_ecliptic_orbits_mesh(state, [
    mercury_orbit, venus_orbit, earth_orbit, mars_orbit, ceres_orbit, jupiter_orbit,
    saturn_orbit, uranus_orbit, neptune_orbit,
  ])
  let pluto_orbit_mesh = solar_single_orbit_mesh(
    state, "solar-orbit-pluto-kepler", pluto_orbit,
  )
  let eris_orbit_mesh = solar_single_orbit_mesh(
    state, "solar-orbit-eris-kepler", eris_orbit,
  )
  let starfield_mesh = solar_starfield_mesh(state)
  let sun_tex = solar_sun_texture(state)
  let venus_tex = solar_venus_texture(state)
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
    pluto_orbit_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xA48CE0,
    label="pluto-inclined-orbit",
  )
  s_mat(state, pluto_guide, 0.0F, 1.0F, emissive=0.88F)
  engine_do(state, "opacity", [to_js(pluto_guide), to_js(0.30F)])
  engine_do(state, "opacityMode", [to_js(pluto_guide), to_js("additive")])
  let eris_guide = s_spawn_mesh(
    state,
    eris_orbit_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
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
  js_set(sun_lamp1, "intensity", to_js(0.96F))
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
  js_set(sun_lamp2, "intensity", to_js(0.78F))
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
    Vec3F::{ x: 0.89F, y: 0.0F, z: 0.0F, },
    Vec3F::{ x: 0.036F, y: 0.0F, z: 0.0F, },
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
  let mercury_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(mercury_orbit, mercury_orbit.m0),
    7.04F,
    318.24F,
    "mercury-orbit-anchor",
  )
  solar_track_kepler(state, 5, mercury_anchor, mercury_orbit, 48)
  let mercury = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.34F, y: 0.34F, z: 0.34F, },
    Vec3F::zero(),
    0xB6ABA0,
    label="mercury",
  )
  s_mat(state, mercury, 0.05F, 0.88F)
  engine_do(state, "texture", [to_js(mercury), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(mercury), to_js(mercury_anchor)])
  solar_track_spin(state, 6, mercury, 67, false)
  let venus_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(venus_orbit, venus_orbit.m0),
    178.76F,
    210.19F,
    "venus-orbit-anchor",
  )
  solar_track_kepler(state, 7, venus_anchor, venus_orbit, 48)
  let venus = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.50F, y: 0.50F, z: 0.50F, },
    Vec3F::zero(),
    0x8C8C8C,
    label="venus",
  )
  s_mat(state, venus, 0.0F, 0.70F, scatter=0.15F)
  engine_do(state, "texture", [to_js(venus), to_js(venus_tex)])
  engine_do(state, "parent", [to_js(venus), to_js(venus_anchor)])
  solar_track_spin(state, 8, venus, 175, false)
  let earth_anchor = solar_spawn_anchor(
    state,
    anchor_mesh,
    solar_kepler_point(earth_orbit, earth_orbit.m0),
    "earth-orbit-anchor",
  )
  solar_track_kepler(state, 9, earth_anchor, earth_orbit, 48)
  let earth_axis = solar_spin_anchor(
    state,
    anchor_mesh,
    earth_anchor,
    Vec3F::zero(),
    23.44F,
    90.0F,
    "earth-spin-axis",
  )
  let earth = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.56F, y: 0.56F, z: 0.56F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="earth",
  )
  s_mat(state, earth, 0.04F, 0.42F, clearcoat=0.45F, scatter=0.14F)
  engine_do(state, "texture", [to_js(earth), to_js(earth_tex)])
  engine_do(state, "parent", [to_js(earth), to_js(earth_axis)])
  solar_track_spin(state, 10, earth, 116, false)
  let moon_axis = solar_moon_anchors(
    state, anchor_mesh, moon_orbit, earth_anchor, 11, "moon",
  )
  let moon = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.16F, y: 0.16F, z: 0.16F, },
    Vec3F::zero(),
    0xD0D6DE,
    label="earth-moon",
  )
  s_mat(state, moon, 0.0F, 0.90F)
  engine_do(state, "texture", [to_js(moon), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(moon), to_js(moon_axis)])
  solar_track_spin(state, 34, moon, moon_orbit.period, false)
  let mars_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(mars_orbit, mars_orbit.m0),
    26.72F,
    352.91F,
    "mars-orbit-anchor",
  )
  solar_track_kepler(state, 12, mars_anchor, mars_orbit, 48)
  let mars = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.42F, y: 0.42F, z: 0.42F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="mars",
  )
  s_mat(state, mars, 0.0F, 0.82F)
  engine_do(state, "texture", [to_js(mars), to_js(mars_tex)])
  engine_do(state, "parent", [to_js(mars), to_js(mars_anchor)])
  solar_track_spin(state, 13, mars, 119, false)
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
  s_track_keys(state, 14, belt_inner, "rotation", "loop", "linear", 480, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(480.0F, 0.0F, 6.28318F, 0.0F),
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
  s_track_keys(state, 15, belt_outer, "rotation", "loop", "linear", 560, [
    s_key4(0.0F, 0.0F, 0.6F, 0.0F),
    s_key4(560.0F, 0.0F, 6.88318F, 0.0F),
  ])
  let ceres = s_spawn_mesh(
    state,
    sphere,
    solar_kepler_point(ceres_orbit, ceres_orbit.m0),
    Vec3F::{ x: 0.34F, y: 0.32F, z: 0.34F, },
    Vec3F::zero(),
    0xCEC4B6,
    label="dwarf-ceres",
  )
  s_mat(state, ceres, 0.04F, 0.84F)
  engine_do(state, "texture", [to_js(ceres), to_js(rock_tex)])
  solar_track_kepler(state, 16, ceres, ceres_orbit, 48)
  let jupiter_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(jupiter_orbit, jupiter_orbit.m0),
    2.22F,
    247.82F,
    "jupiter-orbit-anchor",
  )
  solar_track_kepler(state, 17, jupiter_anchor, jupiter_orbit, 48)
  let jupiter = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 1.52F, y: 1.44F, z: 1.52F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="jupiter",
  )
  s_mat(state, jupiter, 0.0F, 0.62F, scatter=0.18F)
  engine_do(state, "texture", [to_js(jupiter), to_js(jupiter_tex)])
  engine_do(state, "parent", [to_js(jupiter), to_js(jupiter_anchor)])
  solar_track_spin(state, 18, jupiter, 48, false)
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
  let io_axis = solar_moon_anchors(
    state, anchor_mesh, io_orbit, jupiter_anchor, 19, "io",
  )
  let io = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.24F, y: 0.24F, z: 0.24F, },
    Vec3F::zero(),
    0xE8C858,
    label="jupiter-io",
  )
  s_mat(state, io, 0.0F, 0.78F)
  engine_do(state, "texture", [to_js(io), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(io), to_js(io_axis)])
  solar_track_spin(state, 35, io, io_orbit.period, false)
  let saturn_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(saturn_orbit, saturn_orbit.m0),
    28.05F,
    79.53F,
    "saturn-orbit-anchor",
  )
  solar_track_kepler(state, 20, saturn_anchor, saturn_orbit, 48)
  let saturn = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 1.30F, y: 1.20F, z: 1.30F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="saturn",
  )
  s_mat(state, saturn, 0.0F, 0.64F, scatter=0.22F)
  engine_do(state, "texture", [to_js(saturn), to_js(saturn_tex)])
  engine_do(state, "parent", [to_js(saturn), to_js(saturn_anchor)])
  solar_track_spin(state, 21, saturn, 52, false)
  let saturn_ring = s_spawn_mesh(
    state,
    ring_mesh,
    Vec3F::zero(),
    Vec3F::{ x: 1.26F, y: 1.0F, z: 1.26F, },
    Vec3F::zero(),
    0xF2E2BE,
    label="saturn-cassini-rings",
  )
  s_mat(state, saturn_ring, 0.05F, 0.56F, emissive=0.22F, scatter=0.62F)
  engine_do(state, "texture", [to_js(saturn_ring), to_js(saturn_ring_tex)])
  engine_do(state, "opacity", [to_js(saturn_ring), to_js(0.94F)])
  engine_do(state, "parent", [to_js(saturn_ring), to_js(saturn)])
  let titan_axis = solar_moon_anchors(
    state, anchor_mesh, titan_orbit, saturn_anchor, 22, "titan",
  )
  let titan = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.26F, y: 0.26F, z: 0.26F, },
    Vec3F::zero(),
    0xE4AC5C,
    label="saturn-titan",
  )
  s_mat(state, titan, 0.0F, 0.66F, scatter=0.35F)
  engine_do(state, "texture", [to_js(titan), to_js(ice_tex)])
  engine_do(state, "parent", [to_js(titan), to_js(titan_axis)])
  solar_track_spin(state, 36, titan, titan_orbit.period, false)
  let uranus_anchor = solar_spin_anchor(
    state,
    anchor_mesh,
    0,
    solar_kepler_point(uranus_orbit, uranus_orbit.m0),
    97.72F,
    77.65F,
    "uranus-orbit-anchor",
  )
  solar_track_kepler(state, 23, uranus_anchor, uranus_orbit, 48)
  let uranus = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.92F, y: 0.90F, z: 0.92F, },
    Vec3F::zero(),
    0x8CE4EC,
    label="uranus",
  )
  s_mat(state, uranus, 0.02F, 0.48F, clearcoat=0.25F, scatter=0.24F)
  engine_do(state, "texture", [to_js(uranus), to_js(ice_tex)])
  engine_do(state, "parent", [to_js(uranus), to_js(uranus_anchor)])
  solar_track_spin(state, 24, uranus, 83, false)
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
  let neptune_anchor = solar_spawn_anchor(
    state,
    anchor_mesh,
    solar_kepler_point(neptune_orbit, neptune_orbit.m0),
    "neptune-orbit-anchor",
  )
  solar_track_kepler(state, 25, neptune_anchor, neptune_orbit, 48)
  let neptune_axis = solar_spin_anchor(
    state,
    anchor_mesh,
    neptune_anchor,
    Vec3F::zero(),
    28.03F,
    319.24F,
    "neptune-spin-axis",
  )
  let neptune = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.88F, y: 0.86F, z: 0.88F, },
    Vec3F::zero(),
    0x3B72F2,
    label="neptune",
  )
  s_mat(state, neptune, 0.04F, 0.46F, clearcoat=0.3F, scatter=0.24F)
  engine_do(state, "texture", [to_js(neptune), to_js(ice_tex)])
  engine_do(state, "parent", [to_js(neptune), to_js(neptune_axis)])
  solar_track_spin(state, 26, neptune, 78, false)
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
  let triton_axis = solar_moon_anchors(
    state, anchor_mesh, triton_orbit, neptune_anchor, 27, "triton",
  )
  let triton = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.22F, y: 0.22F, z: 0.22F, },
    Vec3F::zero(),
    0xD2C4D4,
    label="neptune-triton",
  )
  s_mat(state, triton, 0.0F, 0.72F)
  engine_do(state, "texture", [to_js(triton), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(triton), to_js(triton_axis)])
  solar_track_spin(state, 37, triton, triton_orbit.period, false)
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
  s_track_keys(state, 28, kuiper, "rotation", "loop", "linear", 1860, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(1860.0F, 0.0F, 6.28318F, 0.0F),
  ])
  let pluto_anchor = solar_spawn_anchor(
    state,
    anchor_mesh,
    solar_kepler_point(pluto_orbit, pluto_orbit.m0),
    "pluto-orbit-anchor",
  )
  solar_track_kepler(state, 29, pluto_anchor, pluto_orbit, 48)
  let pluto_axis = solar_spin_anchor(
    state,
    anchor_mesh,
    pluto_anchor,
    Vec3F::zero(),
    112.82F,
    137.35F,
    "pluto-spin-axis",
  )
  let pluto = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.38F, y: 0.38F, z: 0.38F, },
    Vec3F::zero(),
    0xE6D0B4,
    label="dwarf-pluto",
  )
  s_mat(state, pluto, 0.02F, 0.72F, emissive=0.06F)
  engine_do(state, "texture", [to_js(pluto), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(pluto), to_js(pluto_axis)])
  solar_track_spin(state, 39, pluto, charon_orbit.period, false)
  let charon_axis = solar_moon_anchors(
    state, anchor_mesh, charon_orbit, pluto_axis, 30, "charon",
  )
  let charon = s_spawn_mesh(
    state,
    sphere,
    Vec3F::zero(),
    Vec3F::{ x: 0.20F, y: 0.20F, z: 0.20F, },
    Vec3F::zero(),
    0xB6B0AE,
    label="pluto-charon",
  )
  s_mat(state, charon, 0.0F, 0.84F)
  engine_do(state, "texture", [to_js(charon), to_js(rock_tex)])
  engine_do(state, "parent", [to_js(charon), to_js(charon_axis)])
  solar_track_spin(state, 38, charon, charon_orbit.period, false)
  let eris = s_spawn_mesh(
    state,
    sphere,
    solar_kepler_point(eris_orbit, eris_orbit.m0),
    Vec3F::{ x: 0.38F, y: 0.38F, z: 0.38F, },
    Vec3F::zero(),
    0xE4F0FF,
    label="dwarf-eris",
  )
  s_mat(state, eris, 0.04F, 0.50F, emissive=0.08F, clearcoat=0.35F)
  engine_do(state, "texture", [to_js(eris), to_js(rock_tex)])
  solar_track_kepler(state, 31, eris, eris_orbit, 48)
  solar_camera_tour(state, venus_orbit, 972, 200, 380)
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: 8.49F, y: 13.8F, z: 8.49F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: -0.4F, z: -0.2F, })),
    to_js(1.18F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: 1.5F, y: 14.5F, z: 11.5F, })),
    to_js(0x2A3852),
  ])
  s_env(
    state,
    exposure=1.12F,
    ambient_color=0x1C2A44,
    ambient_intensity=0.28F,
    bloom_strength=0.44F,
    bloom_threshold=1.12F,
    grade_vignette=0.14F,
  )
}
