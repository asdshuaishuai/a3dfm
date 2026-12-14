// Procedural shape builders shared by the showcase scenes, and the float
// helpers they need: a mesh sink (vertices and indices), rotations, rings,
// splines, frames, lofts, tubes, balls, flat rings and mudguards. None of them
// knows a scene: a scene hands in its points and a function from ring and point
// to texture coordinates, so the same builders serve a bird, a bicycle and
// whatever is built next. They were the pelican's private functions until
// 2026-12-04.

///|
fn s_v(x : Float, y : Float, z : Float) -> Vec3F {
  Vec3F::{ x, y, z, }
}

///|
fn s_abs(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn s_clamp01(value : Float) -> Float {
  if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
}

///|
fn s_sstep(from : Float, to : Float, value : Float) -> Float {
  s_smooth((value - from) / (to - from))
}

///|
fn s_dot(a : Vec3F, b : Vec3F) -> Float {
  a.x * b.x + a.y * b.y + a.z * b.z
}

///|
fn s_lerp(a : Vec3F, b : Vec3F, t : Float) -> Vec3F {
  s_v(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
}

///|
fn s_smooth(t : Float) -> Float {
  let c = if t < 0.0F { 0.0F } else if t > 1.0F { 1.0F } else { t }
  c * c * (3.0F - 2.0F * c)
}

///|
// a raised-cosine window: zero outside centre +- half, one at centre
fn s_bump(t : Float, centre : Float, half : Float) -> Float {
  let u = (t - centre) / half
  if u <= -1.0F || u >= 1.0F {
    0.0F
  } else {
    let c = s_cos(1.5707963F * u)
    c * c
  }
}

///|
// how much a unit direction faces another one, 0 .. 1
fn s_peak(dir : Vec3F, toward : Vec3F, power : Int32) -> Float {
  let c = s_dot(dir, vector_normalize(toward))
  if c <= 0.0F {
    0.0F
  } else if power == 3 {
    c * c * c
  } else {
    c * c
  }
}

///|
// value noise on a lattice that tiles with the unit square, and so repeats
// itself across it: a coordinate a little under 0 reads the lattice a little
// under 1. (Its lattice point is the floor: truncating toward zero read a
// negative coordinate off the wrong cell, and a normal map sampled across the
// seam of a wrapping part carried a line of wrong normals down it.)
fn s_value_noise(u : Float, v : Float, cells : Int32, seed : Int32) -> Float {
  let x = u * Float::from_int(cells)
  let y = v * Float::from_int(cells)
  let i = x.floor().to_int()
  let j = y.floor().to_int()
  let fx = s_smooth(x - Float::from_int(i))
  let fy = s_smooth(y - Float::from_int(j))
  let wrap = fn(k : Int32) -> Int32 { (k % cells + cells) % cells }
  let a = pel_hash(wrap(i), wrap(j), seed)
  let b = pel_hash(wrap(i + 1), wrap(j), seed)
  let c = pel_hash(wrap(i), wrap(j + 1), seed)
  let d = pel_hash(wrap(i + 1), wrap(j + 1), seed)
  a + (b - a) * fx + (c - a) * fy + (a - b - c + d) * fx * fy
}

///|
fn s_mix_colour(a : Int32, b : Int32, t : Float) -> Int32 {
  let mut out = 0
  for shift in [16, 8, 0] {
    let from = (a >> shift) & 0xFF
    let to = (b >> shift) & 0xFF
    out = out |
      (
        pel_byte(
          Float::from_int(from) +
          (Float::from_int(to) - Float::from_int(from)) * t,
        ) <<
        shift
      )
  }
  out
}

///|
priv struct MeshSink {
  data : JsFloat32Array
  mut cursor : Int32
  indices : Array[Int32]
  indexed : Bool
}

///|
fn s_sink_new(capacity : Int32, indexed : Bool) -> MeshSink {
  MeshSink::{
    data: js_f32_array_new(capacity),
    cursor: 0,
    indices: [],
    indexed,
  }
}

///|
fn s_sink_vertex(
  sink : MeshSink,
  point : Vec3F,
  normal : Vec3F,
  u : Float,
  v : Float,
) -> Unit {
  let at = sink.cursor
  float_set(sink.data, at, point.x)
  float_set(sink.data, at + 1, point.y)
  float_set(sink.data, at + 2, point.z)
  float_set(sink.data, at + 3, normal.x)
  float_set(sink.data, at + 4, normal.y)
  float_set(sink.data, at + 5, normal.z)
  float_set(sink.data, at + 6, u)
  float_set(sink.data, at + 7, v)
  sink.cursor = at + 8
}

///|
fn s_sink_tri(sink : MeshSink, a : Int32, b : Int32, c : Int32) -> Unit {
  if sink.indexed {
    sink.indices.push(a)
    sink.indices.push(b)
    sink.indices.push(c)
  }
}

///|
priv struct MeshRot {
  ax : Float
  ay : Float
  az : Float
  bx : Float
  by : Float
  bz : Float
  cx : Float
  cy : Float
  cz : Float
}

///|
fn s_rot_identity() -> MeshRot {
  MeshRot::{
    ax: 1.0F,
    ay: 0.0F,
    az: 0.0F,
    bx: 0.0F,
    by: 1.0F,
    bz: 0.0F,
    cx: 0.0F,
    cy: 0.0F,
    cz: 1.0F,
  }
}

///|
// the rows are the rotated x, y and z axes
fn s_rot_axis(axis : Int32, angle : Float) -> MeshRot {
  let c = s_cos(angle)
  let s = s_sin(angle)
  if axis == 0 {
    MeshRot::{
      ax: 1.0F,
      ay: 0.0F,
      az: 0.0F,
      bx: 0.0F,
      by: c,
      bz: s,
      cx: 0.0F,
      cy: -s,
      cz: c,
    }
  } else if axis == 1 {
    MeshRot::{
      ax: c,
      ay: 0.0F,
      az: s,
      bx: 0.0F,
      by: 1.0F,
      bz: 0.0F,
      cx: -s,
      cy: 0.0F,
      cz: c,
    }
  } else {
    MeshRot::{
      ax: c,
      ay: -s,
      az: 0.0F,
      bx: s,
      by: c,
      bz: 0.0F,
      cx: 0.0F,
      cy: 0.0F,
      cz: 1.0F,
    }
  }
}

///|
fn s_rot_mul(a : MeshRot, b : MeshRot) -> MeshRot {
  let c0 = s_rot_apply(a, s_v(b.ax, b.bx, b.cx))
  let c1 = s_rot_apply(a, s_v(b.ay, b.by, b.cy))
  let c2 = s_rot_apply(a, s_v(b.az, b.bz, b.cz))
  MeshRot::{
    ax: c0.x,
    ay: c1.x,
    az: c2.x,
    bx: c0.y,
    by: c1.y,
    bz: c2.y,
    cx: c0.z,
    cy: c1.z,
    cz: c2.z,
  }
}

///|
fn s_rot_apply(r : MeshRot, value : Vec3F) -> Vec3F {
  s_v(
    r.ax * value.x + r.ay * value.y + r.az * value.z,
    r.bx * value.x + r.by * value.y + r.bz * value.z,
    r.cx * value.x + r.cy * value.y + r.cz * value.z,
  )
}

///|
fn s_rot_about(r : MeshRot, origin : Vec3F, point : Vec3F) -> Vec3F {
  vector_add(origin, s_rot_apply(r, vector_sub(point, origin)))
}

///|
// v turned about a unit axis by an angle, Rodrigues' form
fn s_rot_about_axis(axis : Vec3F, v : Vec3F, angle : Float) -> Vec3F {
  let c = s_cos(angle)
  let s = s_sin(angle)
  vector_add(
    vector_add(vector_scale(v, c), vector_scale(vector_cross(axis, v), s)),
    vector_scale(axis, s_dot(axis, v) * (1.0F - c)),
  )
}

///|
// points around a centre: an ellipse for power 2, a rounded box for 4
fn s_ring(
  centre : Vec3F,
  a : Vec3F,
  b : Vec3F,
  ra : Float,
  rb : Float,
  sides : Int32,
  power : Int32,
) -> Array[Vec3F] {
  let points : Array[Vec3F] = []
  for j in 0..<sides {
    let theta = 6.2831853F * Float::from_int(j) / Float::from_int(sides)
    let c = s_cos(theta)
    let s = s_sin(theta)
    let (ca, sa) = if power == 4 {
      let mc = (if c < 0.0F { -c } else { c }).sqrt()
      let ms = (if s < 0.0F { -s } else { s }).sqrt()
      (if c < 0.0F { -mc } else { mc }, if s < 0.0F { -ms } else { ms })
    } else {
      (c, s)
    }
    points.push(
      vector_add(
        centre,
        vector_add(vector_scale(a, ra * ca), vector_scale(b, rb * sa)),
      ),
    )
  }
  points
}

///|
// a thin rectangle: the cross-section of a ribbon
fn s_ring_ribbon(
  centre : Vec3F,
  across : Vec3F,
  thick : Vec3F,
  half : Float,
  depth : Float,
) -> Array[Vec3F] {
  let w = vector_scale(across, half)
  let d = vector_scale(thick, depth)
  let wd = vector_add(w, d)
  let dw = vector_sub(d, w)
  [
    vector_add(centre, wd),
    vector_add(centre, dw),
    vector_sub(centre, wd),
    vector_sub(centre, dw),
  ]
}

///|
// a right-handed frame (a cross b = tangent) carried along a polyline
fn s_frames(
  points : Array[Vec3F],
  reference : Vec3F,
) -> (Array[Vec3F], Array[Vec3F]) {
  let count = points.length()
  let axes_a : Array[Vec3F] = []
  let axes_b : Array[Vec3F] = []
  for i in 0..<count {
    let before = points[if i > 0 { i - 1 } else { 0 }]
    let after = points[if i < count - 1 { i + 1 } else { count - 1 }]
    let tangent = vector_normalize(vector_sub(after, before))
    let carried = if i == 0 { reference } else { axes_a[i - 1] }
    let dot = s_dot(carried, tangent)
    let a = vector_normalize(
      s_v(
        carried.x - tangent.x * dot,
        carried.y - tangent.y * dot,
        carried.z - tangent.z * dot,
      ),
    )
    axes_a.push(a)
    axes_b.push(vector_cross(tangent, a))
  }
  (axes_a, axes_b)
}

///|
fn s_catmull(
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  p3 : Vec3F,
  f : Float,
) -> Vec3F {
  let f2 = f * f
  let f3 = f2 * f
  s_v(
    0.5F *
    (
      2.0F * p1.x +
      (-p0.x + p2.x) * f +
      (2.0F * p0.x - 5.0F * p1.x + 4.0F * p2.x - p3.x) * f2 +
      (-p0.x + 3.0F * p1.x - 3.0F * p2.x + p3.x) * f3
    ),
    0.5F *
    (
      2.0F * p1.y +
      (-p0.y + p2.y) * f +
      (2.0F * p0.y - 5.0F * p1.y + 4.0F * p2.y - p3.y) * f2 +
      (-p0.y + 3.0F * p1.y - 3.0F * p2.y + p3.y) * f3
    ),
    0.5F *
    (
      2.0F * p1.z +
      (-p0.z + p2.z) * f +
      (2.0F * p0.z - 5.0F * p1.z + 4.0F * p2.z - p3.z) * f2 +
      (-p0.z + 3.0F * p1.z - 3.0F * p2.z + p3.z) * f3
    ),
  )
}

///|
// evenly spaced samples of a Catmull-Rom curve through the control points
fn s_spline(control : Array[Vec3F], count : Int32) -> Array[Vec3F] {
  let last = control.length() - 1
  let points : Array[Vec3F] = []
  for k in 0..<count {
    let u = Float::from_int(k) /
      Float::from_int(count - 1) *
      Float::from_int(last)
    let i = if u > Float::from_int(last) { last } else { u.to_int() }
    let f = u - Float::from_int(i)
    points.push(
      s_catmull(
        control[if i > 0 { i - 1 } else { 0 }],
        control[i],
        control[if i + 1 < last { i + 1 } else { last }],
        control[if i + 2 < last { i + 2 } else { last }],
        f,
      ),
    )
  }
  points
}

///|
// A surface through rings of equal size, the one builder every part uses.
// `closed` joins the last point of a ring to the first. The normals come from
// the neighbours and are turned away from `backs[i]`, a point inside ring i or
// behind an open sheet, so winding never matters. `uv(i, j)` gives the texture
// coordinates of ring i, point j. A ring may collapse to a point (a pole, a tip)
// and then carries the one normal of that point, taken from the neighbouring ring.
//
// A closed loft whose `uv` runs from 0 to 1 round the ring (a skin's rectangle
// wrapped round a part) is lofted with `wrap_uv`: its first point is written a
// second time at the rectangle's far edge, with the same position and normal.
// Without it the band that closes the ring interpolates from the far edge of
// the rectangle back to the near one, and shows the whole rectangle squeezed
// into one band: a dark line down the belly of the first squirrel, and the
// underside of every bird before it. A `uv` that is not round the ring (a disc
// read from its centre) needs none of this, and neither does an open sheet.
fn s_loft(
  sink : MeshSink,
  rings : Array[Array[Vec3F]],
  backs : Array[Vec3F],
  closed : Bool,
  uv : (Int32, Int32) -> (Float, Float),
  wrap_uv~ : Bool = false,
) -> Unit {
  let rows = rings.length()
  let sides = rings[0].length()
  let wrapped = closed && wrap_uv
  let stride = if wrapped { sides + 1 } else { sides }
  let base = sink.cursor / 8
  let squared = fn(v : Vec3F) -> Float { v.x * v.x + v.y * v.y + v.z * v.z }
  // the tangent along ring `row` at point `j`
  let tangent = fn(row : Int32, j : Int32) -> Vec3F {
    let jp = if j + 1 < sides { j + 1 } else { 0 }
    let jm = if j > 0 { j - 1 } else { sides - 1 }
    if closed || (j > 0 && j + 1 < sides) {
      vector_sub(rings[row][jp], rings[row][jm])
    } else if j == 0 {
      vector_sub(rings[row][1], rings[row][0])
    } else {
      vector_sub(rings[row][sides - 1], rings[row][sides - 2])
    }
  }
  for i in 0..<rows {
    let before = if i > 0 { i - 1 } else { 0 }
    let after = if i < rows - 1 { i + 1 } else { rows - 1 }
    let mut lead = s_v(0.0F, 0.0F, 0.0F)
    for j in 0..<sides {
      let here = rings[i][j]
      let along = vector_sub(rings[after][j], rings[before][j])
      let cross = vector_cross(tangent(i, j), along)
      let mut normal = if squared(cross) > 1.0e-12F {
        vector_normalize(cross)
      } else if rows > 1 && squared(along) > 1.0e-12F {
        // a ring collapsed to a point, like an egg's pole or a tip: its own
        // tangent is zero, so the surface there takes the neighbouring ring's,
        // averaged round into the one normal of that point
        let row = if after > i { after } else { before }
        let mut sum = s_v(0.0F, 0.0F, 0.0F)
        let mut guide = s_v(0.0F, 0.0F, 0.0F)
        for q in 0..<sides {
          let run = vector_sub(here, rings[row][q])
          let mut turned = vector_normalize(vector_cross(tangent(row, q), run))
          if squared(turned) > 0.5F {
            if squared(guide) < 0.5F {
              guide = turned
            } else if s_dot(turned, guide) < 0.0F {
              turned = vector_scale(turned, -1.0F)
            }
            sum = vector_add(sum, turned)
          }
        }
        if squared(sum) > 1.0e-12F {
          vector_normalize(sum)
        } else {
          vector_normalize(along)
        }
      } else {
        // a vertex every ring shares, like a band's pole: outward from the back
        vector_normalize(vector_sub(here, backs[i]))
      }
      if s_dot(normal, vector_sub(here, backs[i])) < 0.0F {
        normal = vector_scale(normal, -1.0F)
      }
      if j == 0 {
        lead = normal
      }
      let (u, v) = uv(i, j)
      s_sink_vertex(sink, here, normal, u, v)
    }
    if wrapped {
      let (u, v) = uv(i, sides)
      s_sink_vertex(sink, rings[i][0], lead, u, v)
    }
  }
  let span = if closed { sides } else { sides - 1 }
  for i in 0..<(rows - 1) {
    for j in 0..<span {
      // the point after j round the ring: the seam's second copy where there is
      // one, the first point again where a ring simply closes
      let jp = if wrapped {
        j + 1
      } else if closed {
        if j + 1 < sides {
          j + 1
        } else {
          0
        }
      } else {
        j + 1
      }
      let a = base + i * stride + j
      let b = base + i * stride + jp
      let c = base + (i + 1) * stride + jp
      let d = base + (i + 1) * stride + j
      s_sink_tri(sink, a, b, c)
      s_sink_tri(sink, a, c, d)
    }
  }
}

///|
// a tube of `sides` around a spine with its frame, open at both ends;
// `uv(i, j)` gives the texture coordinates of ring i, point j
fn s_tube(
  sink : MeshSink,
  spine : Array[Vec3F],
  axis_a : Array[Vec3F],
  axis_b : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  uv : (Int32, Int32) -> (Float, Float),
  wrap_uv~ : Bool = false,
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  for i in 0..<spine.length() {
    rings.push(
      s_ring(spine[i], axis_a[i], axis_b[i], radii[i], radii[i], sides, 2),
    )
  }
  s_loft(sink, rings, spine, true, uv, wrap_uv~)
}

///|
// a sphere as rings from one pole to the other; `uv(i, j)` gives the texture
// coordinates of ring i, point j
fn s_ball(
  sink : MeshSink,
  centre : Vec3F,
  radii : Vec3F,
  rot : MeshRot,
  segments : Int32,
  rings : Int32,
  uv : (Int32, Int32) -> (Float, Float),
) -> Unit {
  let rows : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for r in 0..<=rings {
    let phi = -1.5707963F +
      3.1415927F * Float::from_int(r) / Float::from_int(rings)
    let cp = s_cos(phi)
    let ring : Array[Vec3F] = []
    for q in 0..<segments {
      let theta = 6.2831853F * Float::from_int(q) / Float::from_int(segments)
      let dir = s_v(cp * s_cos(theta), s_sin(phi), cp * s_sin(theta))
      ring.push(
        vector_add(
          centre,
          s_rot_apply(
            rot,
            s_v(dir.x * radii.x, dir.y * radii.y, dir.z * radii.z),
          ),
        ),
      )
    }
    rows.push(ring)
    backs.push(centre)
  }
  s_loft(sink, rows, backs, true, uv)
}

///|
// a tube round a polyline, its frame taken from a reference direction clear
// of the first leg
fn s_hose(
  sink : MeshSink,
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  uv : (Int32, Int32) -> (Float, Float),
) -> Unit {
  let first = vector_normalize(vector_sub(points[1], points[0]))
  let reference = if s_abs(first.y) < 0.9F {
    s_v(0.0F, 1.0F, 0.0F)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  let (axis_a, axis_b) = s_frames(points, reference)
  let rings : Array[Array[Vec3F]] = []
  for i in 0..<points.length() {
    rings.push(
      s_ring(points[i], axis_a[i], axis_b[i], radii[i], radii[i], sides, 2),
    )
  }
  s_loft(sink, rings, points, true, uv)
}

///|
// a flat ring (a disc when `inner` is 0) round an axis, both faces
fn s_disc(
  sink : MeshSink,
  centre : Vec3F,
  axis : Vec3F,
  inner : Float,
  outer : Float,
  sides : Int32,
  uv : (Int32, Int32) -> (Float, Float),
) -> Unit {
  let reference = if s_abs(axis.y) < 0.9F {
    s_v(0.0F, 1.0F, 0.0F)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  let across_a = vector_normalize(
    vector_sub(reference, vector_scale(axis, s_dot(reference, axis))),
  )
  let across_b = vector_normalize(vector_cross(axis, across_a))
  let rings : Array[Array[Vec3F]] = []
  for k in 0..<=sides {
    let angle = 6.2831853F * Float::from_int(k % sides) / Float::from_int(sides)
    let radial = vector_add(
      vector_scale(across_a, s_cos(angle)),
      vector_scale(across_b, s_sin(angle)),
    )
    let ring : Array[Vec3F] = []
    if inner <= 0.0F {
      ring.push(centre)
    } else {
      ring.push(vector_add(centre, vector_scale(radial, inner)))
    }
    ring.push(vector_add(centre, vector_scale(radial, outer)))
    rings.push(ring)
  }
  let near : Array[Vec3F] = []
  let far : Array[Vec3F] = []
  for _ in 0..<=sides {
    near.push(vector_add(centre, axis))
    far.push(vector_sub(centre, axis))
  }
  s_loft(sink, rings, far, false, uv)
  s_loft(sink, rings, near, false, uv)
}

///|
// a mudguard: a strip over a wheel between two angles, crowned across its
// width, shown from both sides
fn s_fender(
  sink : MeshSink,
  axle : Vec3F,
  radius : Float,
  from : Float,
  to : Float,
  half : Float,
  uv : (Int32, Int32) -> (Float, Float),
) -> Unit {
  let wide = s_v(0.0F, 0.0F, 1.0F)
  for layer in 0..<2 {
    let rings : Array[Array[Vec3F]] = []
    let backs : Array[Vec3F] = []
    let lift = if layer == 0 { 0.0035F } else { -0.0035F }
    for k in 0..<=16 {
      let angle = from + (to - from) * Float::from_int(k) / 16.0F
      let radial = s_v(s_cos(angle), s_sin(angle), 0.0F)
      let base = vector_add(axle, vector_scale(radial, radius + lift))
      let crown = vector_scale(
        radial,
        if layer == 0 {
          0.006F
        } else {
          -0.006F
        },
      )
      rings.push([
        vector_sub(base, vector_scale(wide, half)),
        vector_add(base, crown),
        vector_add(base, vector_scale(wide, half)),
      ])
      // the outer face is turned away from the axle, the inner one towards it
      backs.push(
        if layer == 0 {
          axle
        } else {
          vector_add(axle, vector_scale(radial, radius + 2.0F))
        },
      )
    }
    s_loft(sink, rings, backs, false, uv)
  }
}

///|
// builds a static mesh twice, once to count and once to fill, and keeps its id
fn s_sink_upload(
  state : AppState,
  key : String,
  build : (MeshSink) -> Unit,
  capacity~ : Int32 = 6000,
) -> Int32 {
  let cached = js_get(to_js(state.mesh_cache), key)
  if !(js_is_undefined(cached) || js_is_null(cached)) {
    return from_js(cached)
  }
  let counting = s_sink_new(capacity * 8, true)
  build(counting)
  let data = js_f32_array_new(counting.cursor)
  let sink = MeshSink::{ data, cursor: 0, indices: [], indexed: false, }
  build(sink)
  let id = js_int(
    call_engine(state, "uploadMesh", [
      to_js(data),
      to_js(js_array_from(counting.indices)),
    ]),
    "id",
  )
  js_set(state.mesh_cache, key, to_js(id))
  id
}

///|
// an eye's frame: it looks out along `axis`, `up` is level with the brow and
// `right` runs from corner to corner
priv struct EyeFrame {
  centre : Vec3F
  axis : Vec3F
  up : Vec3F
  right : Vec3F
}

///|
fn s_eye_frame(centre : Vec3F, axis : Vec3F, brow : Vec3F) -> EyeFrame {
  let along = vector_normalize(axis)
  let up = vector_normalize(
    vector_sub(brow, vector_scale(along, s_dot(brow, along))),
  )
  EyeFrame::{
    centre,
    axis: along,
    up,
    right: vector_normalize(vector_cross(up, along)),
  }
}

///|
// a direction round the eye's axis: beta runs from 0 over the top (pi/2) to pi
// and under (3pi/2)
fn s_eye_dir(eye : EyeFrame, alpha : Float, beta : Float) -> Vec3F {
  vector_add(
    vector_scale(eye.axis, s_cos(alpha)),
    vector_add(
      vector_scale(eye.right, s_cos(beta) * s_sin(alpha)),
      vector_scale(eye.up, s_sin(beta) * s_sin(alpha)),
    ),
  )
}

///|
// a point of a sphere round the eye's centre at a polar angle from its axis
// and an azimuth beta round it
fn s_eye_point(
  eye : EyeFrame,
  polar : Float,
  beta : Float,
  radius : Float,
) -> Vec3F {
  vector_add(eye.centre, vector_scale(s_eye_dir(eye, polar, beta), radius))
}

///|
// a cap of an eyeball round its axis, `reach` wide, the iris painted round
// that axis: `uv` takes the polar angle and the azimuth
fn s_eye_cap(
  sink : MeshSink,
  eye : EyeFrame,
  radius : Float,
  reach : Float,
  rings : Int32,
  sides : Int32,
  uv : (Float, Float) -> (Float, Float),
) -> Unit {
  let points : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  let shape : Array[(Float, Float)] = []
  for k in 0..<=rings {
    let alpha = reach * Float::from_int(k) / Float::from_int(rings)
    let ring : Array[Vec3F] = []
    for q in 0..<sides {
      let beta = 6.2831853F * Float::from_int(q) / Float::from_int(sides)
      ring.push(s_eye_point(eye, alpha, beta, radius))
      shape.push((alpha, beta))
    }
    points.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, points, backs, true, fn(i : Int32, j : Int32) {
    let (alpha, beta) = shape[i * sides + j]
    uv(alpha, beta)
  })
}

///|
// the margin of a lower lid at a beta round the eye: an almond whose corners
// are level with the axis and which opens `under` at the bottom
fn s_eye_margin(beta : Float, under : Float) -> Float {
  let sine = s_sin(beta)
  1.5010F + (under - 1.5010F) * sine * sine
}

///|
// A lid is a band of a sphere a little larger than the eyeball, from its
// margin, the polar angle `margin` gives at each beta, back under the skin to
// `outer`. `row_uv` gives the texture of a row across the band, 0 at the margin
fn s_eye_lid(
  sink : MeshSink,
  eye : EyeFrame,
  margin : (Float) -> Float,
  outer : (Float) -> Float,
  beta_from : Float,
  beta_to : Float,
  radius : Float,
  steps : Int32,
  across : Int32,
  row_uv : (Int32) -> (Float, Float),
) -> Unit {
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for q in 0..<=steps {
    let beta = beta_from +
      (beta_to - beta_from) * Float::from_int(q) / Float::from_int(steps)
    let from = margin(beta)
    let to = outer(beta)
    let ring : Array[Vec3F] = []
    for k in 0..<=across {
      // dense near the margin, where the dark edge is
      let square = Float::from_int(k) / Float::from_int(across)
      ring.push(
        s_eye_point(eye, from + (to - from) * square * square, beta, radius),
      )
    }
    rings.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, rings, backs, false, fn(_i : Int32, j : Int32) { row_uv(j) })
}

///|
// An upper lid that is one rigid shell turned about the line from corner to
// corner, `lid` 0 open and 1 shut. Shut, it lies over the whole opening, from
// the lower lid's margin up to under the brow: each of its rows sets out from
// a point of that margin and follows the circle the turn carries it along.
// Open, the same shell has turned up by the sweep: its margin is the lower
// lid's margin come back up over the eye, and the rest of it is under the
// brow. One bone turns it, so it never widens or folds however far it has
// come. It rides a little outside the lower lid, so shut, its dark edge lies
// over that lid's margin: the seam of a shut eye. `reach` is how far back from
// its margin the shell runs: shut, a quarter radian past where its margin
// comes to rest when the eye is open
fn s_eye_shell(
  sink : MeshSink,
  eye : EyeFrame,
  lid : Float,
  margin : (Float) -> Float,
  sweep : Float,
  reach : Float,
  beta_from : Float,
  beta_to : Float,
  radius : Float,
  steps : Int32,
  across : Int32,
  row_uv : (Int32) -> (Float, Float),
) -> Unit {
  let turn = sweep * (1.0F - lid)
  let rings : Array[Array[Vec3F]] = []
  let backs : Array[Vec3F] = []
  for q in 0..<=steps {
    let beta = beta_from +
      (beta_to - beta_from) * Float::from_int(q) / Float::from_int(steps)
    let edge = s_eye_dir(eye, margin(beta), beta)
    let ring : Array[Vec3F] = []
    for k in 0..<=across {
      // dense near the margin, where the dark edge is
      let square = Float::from_int(k) / Float::from_int(across)
      // over the opening and on under the brow: the way the shell turns to open
      let direction = s_rot_about_axis(
        eye.right,
        edge,
        -(reach * square * square + turn),
      )
      ring.push(vector_add(eye.centre, vector_scale(direction, radius)))
    }
    rings.push(ring)
    backs.push(eye.centre)
  }
  s_loft(sink, rings, backs, false, fn(_i : Int32, j : Int32) { row_uv(j) })
}
