///|
let fl_pi : Float = 3.1415927F

///|
let fl_outer : Float = 1.62F

///|
let fl_bore : Float = 0.80F

///|
let fl_plate_top : Float = 1.16F

///|
let fl_plate_bot : Float = 0.88F

///|
let fl_raised : Float = 1.205F

///|
let fl_raised_radius : Float = 1.06F

///|
let fl_rim_top : Float = 1.125F

///|
let fl_rim_bot : Float = 0.935F

///|
let fl_face_outer : Float = 1.585F

///|
let fl_bolt_circle : Float = 1.36F

///|
let fl_holes : Int32 = 12

///|
let fl_hole_radius : Float = 0.092F

///|
let fl_hole_chamfer : Float = 0.012F

///|
let fl_face_hole : Float = 0.104F

///|
let fl_hub_corner : Float = 1.10F

///|
let fl_hub_end : Float = 1.16F

///|
let fl_neck : Float = 0.90F

///|
let fl_base_top : Float = 0.16F

///|
let fl_face_columns : Int32 = 12

///|
let fl_segments : Int32 = 144

///|
priv struct FlangeMesh {
  vertices : Array[Float]
  indices : Array[Int32]
  colours : Array[Float]
}

///|
fn FlangeMesh::new() -> FlangeMesh {
  { vertices: [], indices: [], colours: [], }
}

///|
fn FlangeMesh::count(self : FlangeMesh) -> Int32 {
  self.vertices.length() / 8
}

///|
fn FlangeMesh::push(
  self : FlangeMesh,
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  u : Float,
  v : Float,
  shade : Float,
) -> Int32 {
  let index = self.count()
  self.vertices.push(x)
  self.vertices.push(y)
  self.vertices.push(z)
  self.vertices.push(nx)
  self.vertices.push(ny)
  self.vertices.push(nz)
  self.vertices.push(u)
  self.vertices.push(v)
  self.colours.push(shade)
  self.colours.push(shade)
  self.colours.push(shade)
  index
}

///|
fn FlangeMesh::tri(self : FlangeMesh, a : Int32, b : Int32, c : Int32) -> Unit {
  self.indices.push(a)
  self.indices.push(b)
  self.indices.push(c)
}

///|
fn fl_clamp(value : Float, low : Float, high : Float) -> Float {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn fl_acos(value : Float) -> Float {
  Float::from_double(@math.acos(fl_clamp(value, -1.0F, 1.0F).to_double()))
}

///|
fn flange_revolve(
  mesh : FlangeMesh,
  profile : Array[(Float, Float)],
  segments : Int32,
  v_scale : Float,
  v_offset : Float,
  shade : Float,
) -> Unit {
  let n = profile.length()
  if n < 2 {
    return
  }
  let seg_r : Array[Float] = []
  let seg_y : Array[Float] = []
  let prefix : Array[Float] = [0.0F]
  for i in 0..<(n - 1) {
    let dr = profile[i + 1].0 - profile[i].0
    let dy = profile[i + 1].1 - profile[i].1
    let len = (dr * dr + dy * dy).sqrt()
    if len > 0.0F {
      seg_r.push(dy / len)
      seg_y.push(0.0F - dr / len)
    } else {
      seg_r.push(0.0F)
      seg_y.push(0.0F)
    }
    prefix.push(prefix[i] + len)
  }
  let rows_r : Array[Float] = []
  let rows_y : Array[Float] = []
  let rows_nr : Array[Float] = []
  let rows_ny : Array[Float] = []
  let rows_v : Array[Float] = []
  for j in 0..<n {
    let r = profile[j].0
    let y = profile[j].1
    let v = v_offset + prefix[j] * v_scale
    let mut emitted = false
    if j > 0 && j < n - 1 {
      let ar = seg_r[j - 1]
      let ay = seg_y[j - 1]
      let br = seg_r[j]
      let by = seg_y[j]
      if ar * br + ay * by < 0.82F {
        rows_r.push(r)
        rows_y.push(y)
        rows_nr.push(ar)
        rows_ny.push(ay)
        rows_v.push(v)
        rows_r.push(r)
        rows_y.push(y)
        rows_nr.push(br)
        rows_ny.push(by)
        rows_v.push(v)
        emitted = true
      }
    }
    if !emitted {
      let mut nr = 0.0F
      let mut ny = 1.0F
      if j == 0 {
        nr = seg_r[0]
        ny = seg_y[0]
      } else if j == n - 1 {
        nr = seg_r[n - 2]
        ny = seg_y[n - 2]
      } else {
        let ar = seg_r[j - 1]
        let ay = seg_y[j - 1]
        let br = seg_r[j]
        let by = seg_y[j]
        let sr = ar + br
        let sy = ay + by
        let len = (sr * sr + sy * sy).sqrt()
        if len > 0.0F {
          nr = sr / len
          ny = sy / len
        } else {
          nr = br
          ny = by
        }
      }
      rows_r.push(r)
      rows_y.push(y)
      rows_nr.push(nr)
      rows_ny.push(ny)
      rows_v.push(v)
    }
  }
  let row_count = rows_r.length()
  let base = mesh.count()
  let fseg = Float::from_int(segments)
  for row in 0..<row_count {
    let r = rows_r[row]
    let y = rows_y[row]
    let nr = rows_nr[row]
    let ny = rows_ny[row]
    let v = rows_v[row]
    for col in 0..<=segments {
      let cx = if col == 0 || col == segments {
        1.0F
      } else {
        s_cos(2.0F * fl_pi * Float::from_int(col) / fseg)
      }
      let cz = if col == 0 || col == segments {
        0.0F
      } else {
        s_sin(2.0F * fl_pi * Float::from_int(col) / fseg)
      }
      ignore(
        mesh.push(
          r * cx,
          y,
          r * cz,
          nr * cx,
          ny,
          nr * cz,
          Float::from_int(col) / fseg,
          v,
          shade,
        ),
      )
    }
  }
  let stride = segments + 1
  for row in 0..<(row_count - 1) {
    for col in 0..<segments {
      let a = base + row * stride + col
      let b = a + 1
      let c = a + stride
      let d = c + 1
      mesh.tri(a, c, d)
      mesh.tri(a, d, b)
    }
  }
}

///|
fn flange_disc(
  mesh : FlangeMesh,
  y : Float,
  radius : Float,
  up : Bool,
  segments : Int32,
  shade : Float,
) -> Unit {
  let ny = if up { 1.0F } else { -1.0F }
  let center = mesh.push(0.0F, y, 0.0F, 0.0F, ny, 0.0F, 0.5F, 0.5F, shade)
  let base = mesh.count()
  let fseg = Float::from_int(segments)
  for col in 0..<segments {
    let angle = 2.0F * fl_pi * Float::from_int(col) / fseg
    let cx = s_cos(angle)
    let cz = s_sin(angle)
    ignore(
      mesh.push(
        radius * cx,
        y,
        radius * cz,
        0.0F,
        ny,
        0.0F,
        0.5F + 0.5F * cx,
        0.5F + 0.5F * cz,
        shade,
      ),
    )
  }
  for col in 0..<segments {
    let a = base + col
    let b = base + (col + 1) % segments
    if up {
      mesh.tri(center, a, b)
    } else {
      mesh.tri(center, b, a)
    }
  }
}

///|
fn flange_rows(
  r_in : Float,
  r_out : Float,
  r_c : Float,
  r_face : Float,
  hole_rows : Int32,
) -> Array[Float] {
  let rows : Array[Float] = []
  let near = r_c - r_face
  let far = r_c + r_face
  let margin = 4
  for i in 0..<margin {
    rows.push(
      r_in + (near - r_in) * Float::from_int(i) / Float::from_int(margin),
    )
  }
  rows.push(near)
  for i in 1..<hole_rows {
    rows.push(
      near + (far - near) * Float::from_int(i) / Float::from_int(hole_rows),
    )
  }
  rows.push(far)
  for i in 1..<=margin {
    rows.push(
      far + (r_out - far) * Float::from_int(i) / Float::from_int(margin),
    )
  }
  rows
}

///|
fn flange_holed_face(
  mesh : FlangeMesh,
  y : Float,
  up : Bool,
  rows : Array[Float],
  columns : Int32,
  holes : Int32,
  r_c : Float,
  r_face : Float,
  v_scale : Float,
  v_offset : Float,
  shade : Float,
) -> Unit {
  let ny = if up { 1.0F } else { -1.0F }
  let fholes = Float::from_int(holes)
  let fcols = Float::from_int(columns)
  let delta = fl_pi / fholes
  let row_count = rows.length()
  let stride = columns + 1
  for k in 0..<holes {
    let mid = (Float::from_int(k) + 0.5F) * 2.0F * fl_pi / fholes
    let base = mesh.count()
    for row in 0..<row_count {
      let r = rows[row]
      let mut beta = 0.0F
      if o_abs(r - r_c) < r_face {
        let cosb = (r * r + r_c * r_c - r_face * r_face) / (2.0F * r * r_c)
        beta = fl_acos(cosb)
      }
      let left = 0.0F - delta + beta
      let right = delta - beta
      for col in 0..<=columns {
        let t = Float::from_int(col) / fcols
        let angle = mid + left + (right - left) * t
        let cx = s_cos(angle)
        let cz = s_sin(angle)
        ignore(
          mesh.push(
            r * cx,
            y,
            r * cz,
            0.0F,
            ny,
            0.0F,
            angle / (2.0F * fl_pi),
            v_offset + r * v_scale,
            shade,
          ),
        )
      }
    }
    for row in 0..<(row_count - 1) {
      for col in 0..<columns {
        let a = base + row * stride + col
        let b = a + 1
        let c = a + stride
        let d = c + 1
        mesh.tri(a, c, d)
        mesh.tri(a, d, b)
      }
    }
  }
}

///|
fn flange_hole_walls(
  mesh : FlangeMesh,
  y0 : Float,
  y1 : Float,
  holes : Int32,
  r_c : Float,
  r_h : Float,
  r_face : Float,
  chamfer : Float,
  rows : Array[Float],
  v_scale : Float,
  v_offset : Float,
  shade_wall : Float,
  shade_chamfer : Float,
) -> Unit {
  let fholes = Float::from_int(holes)
  let a = 0.70710678F
  for k in 0..<holes {
    let theta = Float::from_int(k) * 2.0F * fl_pi / fholes
    let cx = r_c * s_cos(theta)
    let cz = r_c * s_sin(theta)
    let raw : Array[Float] = []
    for r in rows {
      if o_abs(r - r_c) <= r_face + 0.0001F {
        let mut beta = 0.0F
        if o_abs(r - r_c) < r_face {
          let cosb = (r * r + r_c * r_c - r_face * r_face) / (2.0F * r * r_c)
          beta = fl_acos(cosb)
        }
        for side in 0..<2 {
          let angle = if side == 0 { theta + beta } else { theta - beta }
          let px = r * s_cos(angle)
          let pz = r * s_sin(angle)
          let mut gamma = s_atan2(pz - cz, px - cx)
          if gamma < 0.0F {
            gamma = gamma + 2.0F * fl_pi
          }
          raw.push(gamma)
        }
      }
    }
    raw.sort_by(fn(left : Float, right : Float) -> Int32 {
      if left < right {
        -1
      } else if left > right {
        1
      } else {
        0
      }
    })
    let angles : Array[Float] = []
    for value in raw {
      if angles.is_empty() || value - angles[angles.length() - 1] > 0.0005F {
        angles.push(value)
      }
    }
    if angles.length() > 1 &&
      angles[0] + 2.0F * fl_pi - angles[angles.length() - 1] < 0.0005F {
      ignore(angles.pop())
    }
    let count = angles.length()
    if count < 3 {
      continue
    }
    let ring_y : Array[Float] = [y0, y0 + chamfer, y1 - chamfer, y1]
    let ring_r : Array[Float] = [r_face, r_h, r_h, r_face]
    let ring_kind : Array[Int32] = [0, 1, 1, 2]
    let bases : Array[Int32] = []
    for ring in 0..<4 {
      bases.push(mesh.count())
      let radius = ring_r[ring]
      let ry = ring_y[ring]
      let kind = ring_kind[ring]
      for i in 0..<count {
        let gamma = angles[i]
        let cg = s_cos(gamma)
        let sg = s_sin(gamma)
        let mut nx = 0.0F - cg
        let mut ny = 0.0F
        let mut nz = 0.0F - sg
        if kind == 0 {
          nx = nx * a
          ny = 0.0F - a
          nz = nz * a
        } else if kind == 2 {
          nx = nx * a
          ny = a
          nz = nz * a
        }
        let shade = if kind == 1 { shade_wall } else { shade_chamfer }
        ignore(
          mesh.push(
            cx + radius * cg,
            ry,
            cz + radius * sg,
            nx,
            ny,
            nz,
            gamma / (2.0F * fl_pi),
            v_offset + ry * v_scale,
            shade,
          ),
        )
      }
    }
    for ring in 0..<3 {
      let top = bases[ring]
      let bottom = bases[ring + 1]
      for i in 0..<count {
        let next = (i + 1) % count
        let a0 = top + i
        let b0 = top + next
        let c0 = bottom + i
        let d0 = bottom + next
        mesh.tri(a0, c0, d0)
        mesh.tri(a0, d0, b0)
      }
    }
  }
}

///|
fn flange_body_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let c_bore = 0.014F
  flange_revolve(
    mesh,
    [
      (fl_bore + c_bore, fl_raised),
      (fl_bore, fl_raised - c_bore),
      (fl_bore, fl_base_top),
    ],
    fl_segments,
    1.35F,
    0.10F,
    0.44F,
  )
  flange_revolve(
    mesh,
    [
      (fl_raised_radius, fl_plate_top),
      (fl_raised_radius, fl_raised - 0.012F),
      (fl_raised_radius - 0.012F, fl_raised),
      (fl_bore + c_bore, fl_raised),
    ],
    fl_segments,
    1.35F,
    0.35F,
    1.0F,
  )
  flange_revolve(
    mesh,
    [
      (fl_face_outer, fl_plate_bot),
      (fl_outer, fl_rim_bot),
      (fl_outer, fl_rim_top),
      (fl_face_outer, fl_plate_top),
    ],
    fl_segments,
    1.35F,
    0.0F,
    0.92F,
  )
  let rows_top = flange_rows(
    fl_raised_radius, fl_face_outer, fl_bolt_circle, fl_face_hole, 22,
  )
  flange_holed_face(
    mesh, fl_plate_top, true, rows_top, fl_face_columns, fl_holes, fl_bolt_circle,
    fl_face_hole, 1.35F, 0.45F, 0.97F,
  )
  let rows_bot = flange_rows(
    fl_hub_end, fl_face_outer, fl_bolt_circle, fl_face_hole, 22,
  )
  flange_holed_face(
    mesh, fl_plate_bot, false, rows_bot, fl_face_columns, fl_holes, fl_bolt_circle,
    fl_face_hole, 1.35F, 0.80F, 0.58F,
  )
  flange_hole_walls(
    mesh, fl_plate_bot, fl_plate_top, fl_holes, fl_bolt_circle, fl_hole_radius, fl_face_hole,
    fl_hole_chamfer, rows_top, 1.35F, 0.50F, 0.44F, 0.68F,
  )
  mesh
}

///|
fn flange_hub_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let neck_top = 0.52F
  let ax = 1.044F
  let ay = 0.7792F
  flange_revolve(
    mesh,
    [(fl_neck, fl_base_top), (fl_neck, neck_top), (ax, ay)],
    fl_segments,
    1.15F,
    0.20F,
    0.78F,
  )
  let fillet : Array[(Float, Float)] = []
  for step in 1..<=6 {
    let t = Float::from_int(step) / 6.0F
    let s = 1.0F - t
    let r = s * s * ax + 2.0F * s * t * fl_hub_corner + t * t * fl_hub_end
    let y = s * s * ay + 2.0F * s * t * fl_plate_bot + t * t * fl_plate_bot
    fillet.push((r, y))
  }
  flange_revolve(mesh, [(ax, ay), ..fillet], fl_segments, 1.15F, 0.20F, 0.90F)
  mesh
}

///|
fn flange_pedestal_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  flange_revolve(
    mesh,
    [(1.30F, 0.0F), (1.32F, 0.015F), (1.32F, 0.135F), (1.30F, 0.16F)],
    fl_segments,
    1.2F,
    0.0F,
    0.74F,
  )
  flange_disc(mesh, 0.16F, 1.30F, true, fl_segments, 0.86F)
  mesh
}

///|
fn flange_gasket_ring_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let y0 = 0.0F
  let y1 = 0.045F
  let r_in = 0.66F
  let r_out = 1.00F
  let holes = 8
  let r_c = 0.86F
  let r_h = 0.062F
  let chamfer = 0.008F
  let r_face = r_h + chamfer
  let rows = flange_rows(r_in, r_out, r_c, r_face, 14)
  flange_holed_face(
    mesh, y1, true, rows, 10, holes, r_c, r_face, 1.6F, 0.20F, 0.96F,
  )
  flange_holed_face(
    mesh, y0, false, rows, 10, holes, r_c, r_face, 1.6F, 0.60F, 0.62F,
  )
  flange_hole_walls(
    mesh, y0, y1, holes, r_c, r_h, r_face, chamfer, rows, 1.6F, 0.0F, 0.50F, 0.68F,
  )
  flange_revolve(mesh, [(r_out, y0), (r_out, y1)], 80, 1.6F, 0.0F, 0.88F)
  flange_revolve(mesh, [(r_in, y1), (r_in, y0)], 80, 1.6F, 0.0F, 0.82F)
  mesh
}

///|
fn flange_gasket_seal_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let y0 = 0.0F
  let y1 = 0.065F
  let r_in = 0.50F
  let r_out = 0.64F
  let c = 0.01F
  flange_revolve(
    mesh,
    [
      (r_in, y0),
      (r_out - c, y0),
      (r_out, y0 + c),
      (r_out, y1 - c),
      (r_out - c, y1),
      (r_in + c, y1),
      (r_in, y1 - c),
      (r_in, y0 + c),
      (r_in, y0),
    ],
    fl_segments,
    1.8F,
    0.0F,
    0.55F,
  )
  mesh
}

///|
fn flange_stud_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let half = 0.41F
  let r_major = 0.052F
  let r_minor = 0.044F
  let end_r = 0.032F
  let chamfer = 0.028F
  let pitch = 0.046F
  let profile : Array[(Float, Float)] = []
  profile.push((end_r, 0.0F - half))
  profile.push((r_major, 0.0F - half + chamfer))
  let start = 0.0F - half + chamfer
  let finish = half - chamfer
  let steps = ((finish - start) / (pitch / 2.0F)).floor().to_int()
  for i in 1..<steps {
    let y = start +
      (finish - start) * Float::from_int(i) / Float::from_int(steps)
    let r = if i % 2 == 0 { r_major } else { r_minor }
    profile.push((r, y))
  }
  profile.push((r_major, finish))
  profile.push((end_r, half))
  flange_revolve(mesh, profile, 18, 2.0F, 0.05F, 0.85F)
  flange_disc(mesh, 0.0F - half, end_r, false, 18, 0.7F)
  flange_disc(mesh, half, end_r, true, 18, 0.9F)
  mesh
}

///|
fn flange_hex_x(k : Int32, radius : Float) -> Float {
  radius * s_cos(Float::from_int(k) * 1.0471976F)
}

///|
fn flange_hex_z(k : Int32, radius : Float) -> Float {
  radius * s_sin(Float::from_int(k) * 1.0471976F)
}

///|
fn flange_nut_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let h = 0.17F
  let across = 0.32F
  let hole = 0.105F
  let chamfer = 0.022F
  let radius = across / 1.7320508F
  let y0 = 0.0F - h * 0.5F
  let y1 = h * 0.5F
  let inset = (radius - chamfer * 0.92F) / radius
  let bevel_y = 0.92F
  let phis : Array[Float] = []
  for k in 0..<6 {
    let ax = flange_hex_x(k, radius)
    let az = flange_hex_z(k, radius)
    let bx = flange_hex_x(k + 1, radius)
    let bz = flange_hex_z(k + 1, radius)
    let mx = (ax + bx) * 0.5F
    let mz = (az + bz) * 0.5F
    let mlen = (mx * mx + mz * mz).sqrt()
    let snx = mx / mlen
    let snz = mz / mlen
    let n_side = mesh.count()
    ignore(mesh.push(ax, y0 + chamfer, az, snx, 0.0F, snz, 0.0F, 0.0F, 0.9F))
    ignore(mesh.push(bx, y0 + chamfer, bz, snx, 0.0F, snz, 1.0F, 0.0F, 0.9F))
    ignore(mesh.push(bx, y1 - chamfer, bz, snx, 0.0F, snz, 1.0F, 1.0F, 0.9F))
    ignore(mesh.push(ax, y1 - chamfer, az, snx, 0.0F, snz, 0.0F, 1.0F, 0.9F))
    mesh.tri(n_side, n_side + 1, n_side + 2)
    mesh.tri(n_side, n_side + 2, n_side + 3)
    let bn_x = snx
    let bn_y = 0.0F - bevel_y
    let bn_z = snz
    let bl = (bn_x * bn_x + bn_y * bn_y + bn_z * bn_z).sqrt()
    let tn_x = snx
    let tn_y = bevel_y
    let tn_z = snz
    let tl = (tn_x * tn_x + tn_y * tn_y + tn_z * tn_z).sqrt()
    let b_base = mesh.count()
    ignore(
      mesh.push(
        ax * inset,
        y0,
        az * inset,
        bn_x / bl,
        bn_y / bl,
        bn_z / bl,
        0.0F,
        0.0F,
        0.85F,
      ),
    )
    ignore(
      mesh.push(
        bx * inset,
        y0,
        bz * inset,
        bn_x / bl,
        bn_y / bl,
        bn_z / bl,
        1.0F,
        0.0F,
        0.85F,
      ),
    )
    ignore(
      mesh.push(
        bx,
        y0 + chamfer,
        bz,
        bn_x / bl,
        bn_y / bl,
        bn_z / bl,
        1.0F,
        1.0F,
        0.85F,
      ),
    )
    ignore(
      mesh.push(
        ax,
        y0 + chamfer,
        az,
        bn_x / bl,
        bn_y / bl,
        bn_z / bl,
        0.0F,
        1.0F,
        0.85F,
      ),
    )
    mesh.tri(b_base, b_base + 1, b_base + 2)
    mesh.tri(b_base, b_base + 2, b_base + 3)
    let t_base = mesh.count()
    ignore(
      mesh.push(
        ax,
        y1 - chamfer,
        az,
        tn_x / tl,
        tn_y / tl,
        tn_z / tl,
        0.0F,
        0.0F,
        0.95F,
      ),
    )
    ignore(
      mesh.push(
        bx,
        y1 - chamfer,
        bz,
        tn_x / tl,
        tn_y / tl,
        tn_z / tl,
        1.0F,
        0.0F,
        0.95F,
      ),
    )
    ignore(
      mesh.push(
        bx * inset,
        y1,
        bz * inset,
        tn_x / tl,
        tn_y / tl,
        tn_z / tl,
        1.0F,
        1.0F,
        0.95F,
      ),
    )
    ignore(
      mesh.push(
        ax * inset,
        y1,
        az * inset,
        tn_x / tl,
        tn_y / tl,
        tn_z / tl,
        0.0F,
        1.0F,
        0.95F,
      ),
    )
    mesh.tri(t_base, t_base + 1, t_base + 2)
    mesh.tri(t_base, t_base + 2, t_base + 3)
    for i in 0..<4 {
      let t = Float::from_int(i) / 4.0F
      let px = (ax + (bx - ax) * t) * inset
      let pz = (az + (bz - az) * t) * inset
      let mut phi = s_atan2(pz, px)
      if phi < 0.0F {
        phi = phi + 2.0F * fl_pi
      }
      phis.push(phi)
    }
  }
  let m = phis.length()
  let outer_x : Array[Float] = []
  let outer_z : Array[Float] = []
  for k in 0..<6 {
    let ax = flange_hex_x(k, radius) * inset
    let az = flange_hex_z(k, radius) * inset
    let bx = flange_hex_x(k + 1, radius) * inset
    let bz = flange_hex_z(k + 1, radius) * inset
    for i in 0..<4 {
      let t = Float::from_int(i) / 4.0F
      outer_x.push(ax + (bx - ax) * t)
      outer_z.push(az + (bz - az) * t)
    }
  }
  let top_base = mesh.count()
  for i in 0..<m {
    let px = outer_x[i]
    let pz = outer_z[i]
    let phi = phis[i]
    ignore(
      mesh.push(
        px,
        y1,
        pz,
        0.0F,
        1.0F,
        0.0F,
        0.5F + px * 1.5F,
        0.5F + pz * 1.5F,
        0.96F,
      ),
    )
    let qx = hole * s_cos(phi)
    let qz = hole * s_sin(phi)
    ignore(
      mesh.push(
        qx,
        y1,
        qz,
        0.0F,
        1.0F,
        0.0F,
        0.5F + qx * 1.5F,
        0.5F + qz * 1.5F,
        0.96F,
      ),
    )
  }
  for i in 0..<m {
    let next = (i + 1) % m
    let o0 = top_base + i * 2
    let i0 = o0 + 1
    let o1 = top_base + next * 2
    let i1 = o1 + 1
    mesh.tri(o0, i0, i1)
    mesh.tri(o0, i1, o1)
  }
  let bot_base = mesh.count()
  for i in 0..<m {
    let px = outer_x[i]
    let pz = outer_z[i]
    let phi = phis[i]
    ignore(
      mesh.push(
        px,
        y0,
        pz,
        0.0F,
        -1.0F,
        0.0F,
        0.5F + px * 1.5F,
        0.5F + pz * 1.5F,
        0.66F,
      ),
    )
    let qx = hole * s_cos(phi)
    let qz = hole * s_sin(phi)
    ignore(
      mesh.push(
        qx,
        y0,
        qz,
        0.0F,
        -1.0F,
        0.0F,
        0.5F + qx * 1.5F,
        0.5F + qz * 1.5F,
        0.66F,
      ),
    )
  }
  for i in 0..<m {
    let next = (i + 1) % m
    let o0 = bot_base + i * 2
    let i0 = o0 + 1
    let o1 = bot_base + next * 2
    let i1 = o1 + 1
    mesh.tri(o0, i1, i0)
    mesh.tri(o0, o1, i1)
  }
  let wall0 = mesh.count()
  let wall_stride = m + 1
  for row in 0..<2 {
    let ry = if row == 0 { y0 } else { y1 }
    let shade = if row == 0 { 0.55F } else { 0.78F }
    for col in 0..<=m {
      let idx = col % m
      let phi = phis[idx]
      let cx = s_cos(phi)
      let sz = s_sin(phi)
      let u = if col == m {
        1.0F
      } else {
        Float::from_int(col) / Float::from_int(m)
      }
      ignore(
        mesh.push(
          hole * cx,
          ry,
          hole * sz,
          0.0F - cx,
          0.0F,
          0.0F - sz,
          u,
          Float::from_int(row),
          shade,
        ),
      )
    }
  }
  for col in 0..<m {
    let a = wall0 + col
    let b = a + 1
    let c = wall0 + wall_stride + col
    let d = c + 1
    mesh.tri(a, c, d)
    mesh.tri(a, d, b)
  }
  mesh
}

///|
fn flange_washer_mesh() -> FlangeMesh {
  let mesh = FlangeMesh::new()
  let y0 = 0.0F - 0.016F
  let y1 = 0.016F
  let r_in = 0.112F
  let r_out = 0.195F
  let c = 0.004F
  flange_revolve(
    mesh,
    [
      (r_in, y0),
      (r_out - c, y0),
      (r_out, y0 + c),
      (r_out, y1 - c),
      (r_out - c, y1),
      (r_in + c, y1),
      (r_in, y1),
      (r_in, y0),
    ],
    32,
    2.0F,
    0.0F,
    0.88F,
  )
  mesh
}

///|
fn flange_tray_mesh() -> FlangeMesh {
  let vertices : Array[Float] = []
  let indices : Array[Int32] = []
  assembly_append_box(
    vertices, indices, 0.0F, 0.0175F, 0.0F, 1.2F, 0.0175F, 0.75F,
  )
  assembly_append_box(
    vertices, indices, 0.0F, 0.0325F, 0.7275F, 1.2F, 0.0325F, 0.0225F,
  )
  assembly_append_box(
    vertices,
    indices,
    0.0F,
    0.0325F,
    -0.7275F,
    1.2F,
    0.0325F,
    0.0225F,
  )
  assembly_append_box(
    vertices, indices, 1.1775F, 0.0325F, 0.0F, 0.0225F, 0.0325F, 0.705F,
  )
  assembly_append_box(
    vertices,
    indices,
    -1.1775F,
    0.0325F,
    0.0F,
    0.0225F,
    0.0325F,
    0.705F,
  )
  let colours : Array[Float] = []
  let count = vertices.length() / 8
  for _ in 0..<count {
    colours.push(1.0F)
    colours.push(1.0F)
    colours.push(1.0F)
  }
  { vertices, indices, colours, }
}

///|
priv struct FlangeSteel {
  colour : Int32
  normal : Int32
  rough : Int32
  height : Int32
}

///|
priv struct FlangeGranite {
  colour : Int32
  normal : Int32
  rough : Int32
}

///|
fn flange_upload_data(
  state : AppState,
  key : String,
  side : Int32,
  data : JsUint8Array,
) -> Int32 {
  let cached = js_get(to_js(state.texture_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let cfg = js_object_new()
  js_set(cfg, "width", to_js(side))
  js_set(cfg, "height", to_js(side))
  js_set(cfg, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(cfg, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(cfg, "pixels", to_js(data))
  let id = js_int(call_engine(state, "uploadTexture", [to_js(cfg)]), "id")
  js_set(state.texture_cache, key, to_js(id))
  id
}

///|
fn flange_steel_data(
  side : Int32,
) -> (Array[Float], JsUint8Array, JsUint8Array, JsUint8Array) {
  let relief : Array[Float] = []
  let colour = js_u8_array_new(side * side * 4)
  let rough = js_u8_array_new(side * side * 4)
  let height = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    for col in 0..<side {
      let u = (Float::from_int(col) + 0.5F) * unit
      let low = o_fbm(u, v, 3.0F, 11.0F, 3)
      let fine = o_noise(u, v, 110, 23)
      let drift = o_fbm(u, v, 5.0F, 31.0F, 2)
      let phase = v * 26.0F + 0.65F * drift + 0.18F * o_noise(u, v, 8, 41)
      let wave = o_abs(s_sin(fl_pi * phase))
      let ridge = o_pow(wave, 0.55F)
      let h = s_clamp01(
        0.5F +
        0.30F * (ridge - 0.5F) +
        0.10F * (fine - 0.5F) +
        0.08F * (low - 0.5F),
      )
      relief.push(h)
      let patch = s_clamp01((o_fbm(u, v, 2.0F, 77.0F, 2) - 0.58F) * 4.0F)
      let shade = s_clamp01(
        0.70F +
        0.18F * (ridge - 0.5F) +
        0.12F * (fine - 0.5F) +
        0.13F * (low - 0.5F) -
        0.13F * patch,
      )
      let r = s_clamp01(shade * 0.97F + 0.08F * patch)
      let g = s_clamp01(shade * 0.99F + 0.03F * patch)
      let b = s_clamp01(shade * 1.03F - 0.04F * patch)
      let rough_v = s_clamp01(
        0.34F +
        0.20F * (0.5F - ridge) +
        0.14F * (fine - 0.5F) +
        0.12F * (low - 0.5F) +
        0.18F * patch,
      )
      let at = (row * side + col) * 4
      u8_set(colour, at, o_byte(r))
      u8_set(colour, at + 1, o_byte(g))
      u8_set(colour, at + 2, o_byte(b))
      u8_set(colour, at + 3, 255)
      let rb = o_byte(rough_v)
      u8_set(rough, at, rb)
      u8_set(rough, at + 1, rb)
      u8_set(rough, at + 2, rb)
      u8_set(rough, at + 3, 255)
      let hb = o_byte(h)
      u8_set(height, at, hb)
      u8_set(height, at + 1, hb)
      u8_set(height, at + 2, hb)
      u8_set(height, at + 3, 255)
    }
  }
  (relief, colour, rough, height)
}

///|
fn flange_granite_data(
  side : Int32,
) -> (Array[Float], JsUint8Array, JsUint8Array) {
  let relief : Array[Float] = []
  let colour = js_u8_array_new(side * side * 4)
  let rough = js_u8_array_new(side * side * 4)
  let unit = 1.0F / Float::from_int(side)
  for row in 0..<side {
    let v = (Float::from_int(row) + 0.5F) * unit
    for col in 0..<side {
      let u = (Float::from_int(col) + 0.5F) * unit
      let low = o_fbm(u, v, 4.0F, 13.0F, 3)
      let grain = o_noise(u, v, 150, 29)
      let micro = o_noise(u, v, 256, 47)
      let fleck = o_noise(u, v, 90, 61)
      let speck = s_clamp01((o_noise(u, v, 170, 73) - 0.79F) * 6.0F)
      let dark = s_clamp01((0.22F - o_noise(u, v, 120, 83)) * 6.0F)
      let base = 0.21F + 0.09F * (low - 0.5F) + 0.05F * (grain - 0.5F)
      let light = speck * 0.85F
      let r = s_clamp01(base + light * 0.56F - dark * 0.10F)
      let g = s_clamp01(base + light * 0.53F - dark * 0.10F)
      let b = s_clamp01(base * 1.05F + light * 0.49F - dark * 0.09F)
      let rough_v = s_clamp01(
        0.24F +
        0.10F * (low - 0.5F) +
        0.06F * (micro - 0.5F) +
        0.05F * (fleck - 0.5F),
      )
      relief.push(0.5F + 0.18F * (micro - 0.5F) + 0.12F * (grain - 0.5F))
      let at = (row * side + col) * 4
      u8_set(colour, at, o_byte(r))
      u8_set(colour, at + 1, o_byte(g))
      u8_set(colour, at + 2, o_byte(b))
      u8_set(colour, at + 3, 255)
      let rb = o_byte(rough_v)
      u8_set(rough, at, rb)
      u8_set(rough, at + 1, rb)
      u8_set(rough, at + 2, rb)
      u8_set(rough, at + 3, 255)
    }
  }
  (relief, colour, rough)
}

///|
fn flange_steel_maps(state : AppState) -> FlangeSteel {
  let side = 512
  let (relief, colour, rough, height) = flange_steel_data(side)
  let normal = o_normals(relief, 0.009F)
  let colour_id = flange_upload_data(state, "flange-steel-colour", side, colour)
  let normal_id = flange_upload_data(state, "flange-steel-normal", side, normal)
  let rough_id = flange_upload_data(state, "flange-steel-rough", side, rough)
  let height_id = flange_upload_data(state, "flange-steel-height", side, height)
  { colour: colour_id, normal: normal_id, rough: rough_id, height: height_id, }
}

///|
fn flange_granite_maps(state : AppState) -> FlangeGranite {
  let side = 512
  let (relief, colour, rough) = flange_granite_data(side)
  let normal = o_normals(relief, 0.0012F)
  let colour_id = flange_upload_data(
    state, "flange-granite-colour", side, colour,
  )
  let normal_id = flange_upload_data(
    state, "flange-granite-normal", side, normal,
  )
  let rough_id = flange_upload_data(state, "flange-granite-rough", side, rough)
  { colour: colour_id, normal: normal_id, rough: rough_id, }
}

///|
fn flange_upload(
  state : AppState,
  key : String,
  build : () -> FlangeMesh,
) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let mesh = build()
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(js_array_from(mesh.vertices)),
      to_js(js_array_from(mesh.indices)),
    ]),
    "id",
  )
  if mesh.colours.length() > 0 && mesh.colours.length() == mesh.count() * 3 {
    engine_do(state, "vertexColours", [
      to_js(id),
      to_js(js_array_from(mesh.colours)),
    ])
  }
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
fn flange_bind_steel(
  state : AppState,
  id : Int32,
  maps : FlangeSteel,
  height_scale : Float,
) -> Unit {
  engine_do(state, "texture", [to_js(id), to_js(maps.colour)])
  engine_do(state, "normalTexture", [to_js(id), to_js(maps.normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(maps.rough)])
  if height_scale > 0.0F {
    engine_do(state, "heightTexture", [to_js(id), to_js(maps.height)])
    engine_do(state, "heightScale", [to_js(id), to_js(height_scale)])
  }
}

///|
fn flange_bind_granite(
  state : AppState,
  id : Int32,
  maps : FlangeGranite,
) -> Unit {
  engine_do(state, "texture", [to_js(id), to_js(maps.colour)])
  engine_do(state, "normalTexture", [to_js(id), to_js(maps.normal)])
  engine_do(state, "roughnessTexture", [to_js(id), to_js(maps.rough)])
}

///|
fn flange_camera_track(state : AppState) -> Unit {
  let ticks : Array[Float] = [
    0.0F, 120.0F, 240.0F, 360.0F, 480.0F, 600.0F, 720.0F,
  ]
  let cams : Array[(Float, Float, Float)] = [
    (-2.90F, 2.25F, 4.55F),
    (-1.60F, 2.70F, 5.00F),
    (0.50F, 3.10F, 5.15F),
    (2.90F, 2.55F, 4.75F),
    (3.10F, 1.35F, 4.35F),
    (1.10F, 1.55F, 5.15F),
    (-2.90F, 2.25F, 4.55F),
  ]
  let targets : Array[(Float, Float, Float)] = [
    (0.02F, 0.80F, 0.02F),
    (0.00F, 0.78F, 0.00F),
    (0.00F, 0.74F, 0.00F),
    (0.05F, 0.76F, 0.00F),
    (0.05F, 0.80F, 0.00F),
    (0.00F, 0.82F, 0.00F),
    (0.02F, 0.80F, 0.02F),
  ]
  let cam_keys : Array[JsValue] = []
  let tgt_keys : Array[JsValue] = []
  let steps = 8
  for seg in 0..<6 {
    for step in 0..<steps {
      let t = Float::from_int(step) / Float::from_int(steps)
      let e = s_smooth(t)
      let tick = ticks[seg] + (ticks[seg + 1] - ticks[seg]) * t
      let ca = cams[seg]
      let cb = cams[seg + 1]
      let ta = targets[seg]
      let tb = targets[seg + 1]
      cam_keys.push(
        s_key4(
          tick,
          ca.0 + (cb.0 - ca.0) * e,
          ca.1 + (cb.1 - ca.1) * e,
          ca.2 + (cb.2 - ca.2) * e,
        ),
      )
      tgt_keys.push(
        s_key4(
          tick,
          ta.0 + (tb.0 - ta.0) * e,
          ta.1 + (tb.1 - ta.1) * e,
          ta.2 + (tb.2 - ta.2) * e,
        ),
      )
    }
  }
  cam_keys.push(s_key4(720.0F, -2.90F, 2.25F, 4.55F))
  tgt_keys.push(s_key4(720.0F, 0.02F, 0.80F, 0.02F))
  s_track_keys(state, 1, 0, "cameraPosition", "loop", "linear", 720, cam_keys)
  s_track_keys(state, 2, 0, "cameraTarget", "loop", "linear", 720, tgt_keys)
}

///|
fn build_scene_16_flange(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(116)])
  let assets = js_object_new()
  js_set(assets, "tier", to_js("hero"))
  engine_do(state, "assetBudget", [to_js(assets)])
  let steel = flange_steel_maps(state)
  let granite = flange_granite_maps(state)
  let body_mesh = flange_upload(state, "flange-body", fn() {
    flange_body_mesh()
  })
  let hub_mesh = flange_upload(state, "flange-hub", fn() { flange_hub_mesh() })
  let pedestal_mesh = flange_upload(state, "flange-pedestal", fn() {
    flange_pedestal_mesh()
  })
  let gasket_ring_mesh = flange_upload(state, "flange-gasket-ring", fn() {
    flange_gasket_ring_mesh()
  })
  let gasket_seal_mesh = flange_upload(state, "flange-gasket-seal", fn() {
    flange_gasket_seal_mesh()
  })
  let stud_mesh = flange_upload(state, "flange-stud", fn() {
    flange_stud_mesh()
  })
  let nut_mesh = flange_upload(state, "flange-nut", fn() { flange_nut_mesh() })
  let washer_mesh = flange_upload(state, "flange-washer", fn() {
    flange_washer_mesh()
  })
  let tray_mesh = flange_upload(state, "flange-tray", fn() {
    flange_tray_mesh()
  })
  let floor = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -1.17F, z: 0.0F, },
    Vec3F::{ x: 12.0F, y: 0.25F, z: 10.0F, },
    Vec3F::zero(),
    0x0E1218,
    label="flange-floor",
  )
  s_mat(state, floor, 0.18F, 0.42F)
  let wall = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: 3.45F, z: -6.3F, },
    Vec3F::{ x: 10.0F, y: 4.35F, z: 0.14F, },
    Vec3F::zero(),
    0x141A23,
    label="flange-backdrop",
  )
  s_mat(state, wall, 0.06F, 0.88F)
  let plate = s_spawn(
    state,
    "cube",
    Vec3F::{ x: 0.0F, y: -0.13F, z: 0.0F, },
    Vec3F::{ x: 4.0F, y: 0.13F, z: 2.8F, },
    Vec3F::zero(),
    0xFFFFFF,
    label="flange-surface-plate",
  )
  s_mat(state, plate, 0.02F, 1.0F, clearcoat=0.18F)
  flange_bind_granite(state, plate, granite)
  s_uv(state, plate, 4.0F, 2.8F, 0.0F, 0.0F)
  for side in 0..<2 {
    let sx = if side == 0 { -2.45F } else { 2.45F }
    let trestle = s_spawn(
      state,
      "cube",
      Vec3F::{ x: sx, y: -0.59F, z: 0.0F, },
      Vec3F::{ x: 0.36F, y: 0.33F, z: 1.95F, },
      Vec3F::zero(),
      0x1A202A,
      label="flange-plate-stand-\{side}",
    )
    s_mat(state, trestle, 0.5F, 0.5F)
  }
  let cabinet = s_spawn(
    state,
    "cube",
    Vec3F::{ x: -4.35F, y: -0.08F, z: -3.35F, },
    Vec3F::{ x: 0.62F, y: 0.84F, z: 0.48F, },
    Vec3F::zero(),
    0x202833,
    label="flange-workshop-cabinet",
  )
  s_mat(state, cabinet, 0.35F, 0.55F)
  let bottle = s_spawn(
    state,
    "cylinder",
    Vec3F::{ x: 4.55F, y: -0.18F, z: -3.55F, },
    Vec3F::{ x: 0.3F, y: 0.74F, z: 0.3F, },
    Vec3F::zero(),
    0x2E3C4A,
    label="flange-gas-cylinder",
  )
  s_mat(state, bottle, 0.6F, 0.45F)
  let pedestal = s_spawn_mesh(
    state,
    pedestal_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0x8A9098,
    label="flange-pedestal",
  )
  s_mat(state, pedestal, 0.82F, 0.66F)
  flange_bind_steel(state, pedestal, steel, 0.0F)
  let hub = s_spawn_mesh(
    state,
    hub_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xE0E2E4,
    label="flange-hub",
  )
  s_mat(state, hub, 0.9F, 1.0F)
  flange_bind_steel(state, hub, steel, 0.0F)
  let body = s_spawn_mesh(
    state,
    body_mesh,
    Vec3F::zero(),
    Vec3F::one(),
    Vec3F::zero(),
    0xF2F4F7,
    label="flange-body",
  )
  s_mat(state, body, 1.0F, 0.72F)
  flange_bind_steel(state, body, steel, 0.004F)
  let gasket_pos = Vec3F::{ x: -2.55F, y: 0.0F, z: 1.35F, }
  let gasket_rot = Vec3F::{ x: 0.0F, y: 0.32F, z: 0.0F, }
  let gasket_ring = s_spawn_mesh(
    state,
    gasket_ring_mesh,
    gasket_pos,
    Vec3F::one(),
    gasket_rot,
    0xFFFFFF,
    label="flange-gasket-centering-ring",
  )
  s_mat(state, gasket_ring, 0.95F, 0.85F)
  flange_bind_steel(state, gasket_ring, steel, 0.0F)
  let gasket_seal = s_spawn_mesh(
    state,
    gasket_seal_mesh,
    gasket_pos,
    Vec3F::one(),
    gasket_rot,
    0x9CA0A6,
    label="flange-gasket-sealing-element",
  )
  s_mat(state, gasket_seal, 0.6F, 1.0F)
  flange_bind_steel(state, gasket_seal, steel, 0.0F)
  let tray = s_spawn_mesh(
    state,
    tray_mesh,
    Vec3F::{ x: 2.67F, y: 0.0F, z: 1.55F, },
    Vec3F::one(),
    Vec3F::zero(),
    0x4A525C,
    label="flange-parts-tray",
  )
  s_mat(state, tray, 0.65F, 0.42F)
  let stud_rotation_z = Vec3F::{ x: 0.0F, y: 0.0F, z: 1.5707963F, }
  let stud_rotation_x = Vec3F::{ x: 1.5707963F, y: 0.0F, z: 0.0F, }
  let stud1 = s_spawn_mesh(
    state,
    stud_mesh,
    Vec3F::{ x: 2.37F, y: 0.22F, z: 1.30F, },
    Vec3F::one(),
    stud_rotation_z,
    0x8A8F95,
    label="flange-stud-1",
  )
  s_mat(state, stud1, 0.9F, 0.9F)
  flange_bind_steel(state, stud1, steel, 0.0F)
  let stud2 = s_spawn_mesh(
    state,
    stud_mesh,
    Vec3F::{ x: 3.02F, y: 0.22F, z: 1.57F, },
    Vec3F::one(),
    stud_rotation_x,
    0x8A8F95,
    label="flange-stud-2",
  )
  s_mat(state, stud2, 0.9F, 0.9F)
  flange_bind_steel(state, stud2, steel, 0.0F)
  let nut_specs : Array[(Float, Float, Float, Float, Float, Float, Float)] = [
    (2.12F, 0.22F, 1.30F, 0.30F, 0.0F, 1.5707963F, 1.0F),
    (2.62F, 0.22F, 1.30F, 1.10F, 0.0F, 1.5707963F, 1.0F),
    (3.02F, 0.22F, 1.28F, 1.5707963F, 0.0F, 0.0F, 1.0F),
    (3.02F, 0.22F, 1.86F, 1.5707963F, 0.0F, 0.0F, 1.0F),
    (3.42F, 0.12F, 1.25F, 0.0F, 0.35F, 0.0F, 1.0F),
    (2.02F, 0.12F, 2.00F, 0.0F, -0.50F, 0.0F, 1.0F),
    (2.57F, 0.12F, 2.05F, 0.0F, 0.80F, 0.0F, 1.0F),
  ]
  let nut_ids : Array[Int32] = []
  for i in 0..<nut_specs.length() {
    let spec = nut_specs[i]
    let id = s_spawn_mesh(
      state,
      nut_mesh,
      Vec3F::{ x: spec.0, y: spec.1, z: spec.2, },
      Vec3F::one(),
      Vec3F::{ x: spec.3, y: spec.4, z: spec.5, },
      0x8A8F95,
      label="flange-nut-\{i}",
    )
    s_mat(state, id, 0.9F, 0.9F)
    flange_bind_steel(state, id, steel, 0.0F)
    nut_ids.push(id)
  }
  let washer_specs : Array[(Float, Float, Float, Float)] = [
    (3.52F, 0.051F, 1.97F, 0.20F),
    (1.75F, 0.051F, 1.65F, 0.50F),
  ]
  for i in 0..<washer_specs.length() {
    let spec = washer_specs[i]
    let id = s_spawn_mesh(
      state,
      washer_mesh,
      Vec3F::{ x: spec.0, y: spec.1, z: spec.2, },
      Vec3F::one(),
      Vec3F::{ x: 0.0F, y: spec.3, z: 0.0F, },
      0x8A8F95,
      label="flange-washer-\{i}",
    )
    s_mat(state, id, 0.9F, 0.9F)
    flange_bind_steel(state, id, steel, 0.0F)
  }
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: 4.0F, y: 3.2F, z: -2.2F, },
      0.09F,
      0x8CC4FF,
      1.15F,
      "flange-rim-lamp",
    ),
  )
  ignore(
    s_place_lamp(
      state,
      Vec3F::{ x: 4.6F, y: 1.4F, z: 3.2F, },
      0.07F,
      0xFFB780,
      0.65F,
      "flange-fill-lamp",
    ),
  )
  flange_camera_track(state)
  engine_do(state, "cameraFocal", [
    to_js(vec3_array(Vec3F::{ x: -2.9F, y: 2.25F, z: 4.55F, })),
    to_js(vec3_array(Vec3F::{ x: 0.02F, y: 0.80F, z: 0.02F, })),
    to_js(1.55F),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -4.6F, y: 6.2F, z: 4.8F, })),
    to_js(0xFFE8CC),
  ])
  s_env(
    state,
    exposure=1.04F,
    ambient_color=0x6E88B6,
    ambient_intensity=0.62F,
    ambient_model="sky",
    sky_strength=0.30F,
    sky_background=0.03F,
    shadow_softness=0.72F,
    ssr_strength=0.42F,
    ao_strength=0.55F,
    ao_radius=0.55F,
    bloom_strength=0.20F,
    bloom_threshold=1.22F,
    lamp_shadows=0.55F,
    haze=0.05F,
    haze_distance=14.0F,
    grade_saturation=1.02F,
    grade_contrast=1.04F,
    grade_vignette=0.14F,
  )
}
