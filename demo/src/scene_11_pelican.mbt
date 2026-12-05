///|
const PEL_LOOP : Int32 = 720

///|

///|
const PEL_CRANK_TICKS : Int32 = 180

///|

///|
const PEL_TILE : Float = 13.5716803F

///|
// rows of the 128x64 colour atlas: every row is a ramp four pixels tall, u runs along it
const PEL_ROW_ASPHALT : Int32 = 0

///|
const PEL_ROW_GRASS : Int32 = 1

///|
const PEL_ROW_DRY : Int32 = 2

///|
const PEL_ROW_ROCK : Int32 = 3

///|
const PEL_ROW_SAND : Int32 = 4

///|
const PEL_ROW_TRUNK : Int32 = 5

///|
const PEL_ROW_FROND : Int32 = 6

///|
const PEL_ROW_DARK : Int32 = 7

///|
const PEL_ROW_TEAL : Int32 = 8

///|
const PEL_ROW_LEATHER : Int32 = 9

///|
const PEL_ROW_WICKER : Int32 = 10

///|
const PEL_ROW_STEEL : Int32 = 11

///|
const PEL_ROW_FISH : Int32 = 12

///|
const PEL_ROW_TAN : Int32 = 13

///|
const PEL_ROW_FLOWER : Int32 = 14

///|
const PEL_ROW_PAINT : Int32 = 15

///|
// two texture periods cover five dashes, which is one terrain tile
const PEL_ROAD_PERIOD : Float = 5.4286721F

///|
fn pel_atan2(y : Float, x : Float) -> Float {
  Float::from_double(@math.atan2(y.to_double(), x.to_double()))
}

///|
fn pel_byte(value : Float) -> Int32 {
  let n = value.to_int()
  if n < 0 {
    0
  } else if n > 255 {
    255
  } else {
    n
  }
}

///|
fn pel_shade_colour(colour : Int32, factor : Float) -> Int32 {
  let mut out = 0
  for shift in [16, 8, 0] {
    out = out |
      (pel_byte(Float::from_int((colour >> shift) & 0xFF) * factor) << shift)
  }
  out
}

///|
// the ramps carry the painted shading: strata in the rock, rings in a trunk,
// orange into yellow along a beak, cream into white along a feather
fn pel_ramp(row : Int32, t : Float) -> Int32 {
  match row {
    PEL_ROW_ASPHALT => s_mix_colour(0x3A3D43, 0x565A60, t)
    PEL_ROW_GRASS => s_mix_colour(0x446E2D, 0x82A64C, t)
    PEL_ROW_DRY => s_mix_colour(0x99894F, 0xCBBB77, t)
    PEL_ROW_ROCK =>
      pel_shade_colour(
        s_mix_colour(0x6A5F55, 0x958A7C, t),
        0.80F + 0.20F * s_sin(t * 18.849556F),
      )
    PEL_ROW_SAND => s_mix_colour(0xB3A27E, 0xDDCFAB, t)
    PEL_ROW_TRUNK =>
      pel_shade_colour(
        s_mix_colour(0x6A4C36, 0x8E6C4E, t),
        0.86F + 0.14F * s_sin(t * 50.265482F),
      )
    PEL_ROW_FROND => s_mix_colour(0x2A6030, 0x5CA448, t)
    PEL_ROW_DARK => s_mix_colour(0x14161C, 0x2A2C34, t)
    PEL_ROW_TEAL => s_mix_colour(0x178E93, 0x46CFC8, t)
    PEL_ROW_LEATHER => s_mix_colour(0x3E2216, 0x7C4A30, t)
    PEL_ROW_WICKER => s_mix_colour(0x8E6636, 0xD8B27A, t)
    PEL_ROW_STEEL => s_mix_colour(0x8E959E, 0xEEF1F4, t)
    PEL_ROW_FISH => s_mix_colour(0x5E7A88, 0xD5DFE4, t)
    PEL_ROW_TAN => s_mix_colour(0x4E4028, 0x7E6A4C, t)
    PEL_ROW_FLOWER => s_mix_colour(0xE2A61C, 0xFFDC58, t)
    _ => s_mix_colour(0xB4B4AD, 0xF4F4EC, t)
  }
}

///|
fn pel_atlas(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "pelican-atlas",
    128,
    64,
    @core.TEXTURE_WRAP_CLAMP,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<64 {
        let row = y / 4
        for x in 0..<128 {
          let colour = pel_ramp(row, Float::from_int(x) / 127.0F)
          px.push((colour >> 16) & 0xFF)
          px.push((colour >> 8) & 0xFF)
          px.push(colour & 0xFF)
          px.push(255)
        }
      }
      px
    },
  )
}

///|
fn pel_hash(i : Int32, j : Int32, seed : Int32) -> Float {
  let mut h = i.reinterpret_as_uint() * 374761393U +
    j.reinterpret_as_uint() * 668265263U +
    seed.reinterpret_as_uint() * 1442695041U
  h = (h ^ (h >> 13)) * 1274126177U
  h = h ^ (h >> 16)
  Float::from_int((h & 0x7FFFFFU).reinterpret_as_int()) / 8388608.0F
}

///|
fn pel_push_t(
  vertices : Array[Float],
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  row : Int32,
  t : Float,
) -> Unit {
  assembly_push_v(
    vertices,
    x,
    y,
    z,
    nx,
    ny,
    nz,
    (0.5F + t * 127.0F) / 128.0F,
    Float::from_int(row * 4 + 2) / 64.0F,
  )
}

///|
fn pel_push(
  vertices : Array[Float],
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  row : Int32,
) -> Unit {
  pel_push_t(vertices, x, y, z, nx, ny, nz, row, 0.5F)
}

///|
// a single triangle with one flat normal: a grass blade
fn pel_tri(
  vertices : Array[Float],
  indices : Array[Int32],
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  row : Int32,
  t : Float,
  face~ : Vec3F = Vec3F::zero(),
) -> Unit {
  let mut normal = vector_normalize(
    vector_cross(vector_sub(p1, p0), vector_sub(p2, p0)),
  )
  if s_dot(normal, face) < 0.0F {
    normal = vector_scale(normal, -1.0F)
  }
  let base = vertices.length() / 8
  for point in [p0, p1, p2] {
    pel_push_t(
      vertices,
      point.x,
      point.y,
      point.z,
      normal.x,
      normal.y,
      normal.z,
      row,
      t,
    )
  }
  indices.push(base)
  indices.push(base + 1)
  indices.push(base + 2)
}

///|
// a strip with a soft edge: 1 inside, falling to 0 across the feather
fn pel_band(value : Float, from : Float, to : Float, feather : Float) -> Float {
  s_smooth((value - from + feather) / feather) *
  (1.0F - s_smooth((value - to) / feather))
}

///|
fn pel_flat_quad(
  vertices : Array[Float],
  indices : Array[Int32],
  p0 : Vec3F,
  p1 : Vec3F,
  p2 : Vec3F,
  p3 : Vec3F,
  cell : Int32,
) -> Unit {
  let normal = vector_normalize(
    vector_cross(vector_sub(p1, p0), vector_sub(p3, p0)),
  )
  let base = vertices.length() / 8
  for point in [p0, p1, p2, p3] {
    pel_push(
      vertices,
      point.x,
      point.y,
      point.z,
      normal.x,
      normal.y,
      normal.z,
      cell,
    )
  }
  indices.push(base)
  indices.push(base + 1)
  indices.push(base + 2)
  indices.push(base)
  indices.push(base + 2)
  indices.push(base + 3)
}

///|
fn pel_box(
  vertices : Array[Float],
  indices : Array[Int32],
  centre : Vec3F,
  half_span : Vec3F,
  cell : Int32,
) -> Unit {
  let x0 = centre.x - half_span.x
  let x1 = centre.x + half_span.x
  let y0 = centre.y - half_span.y
  let y1 = centre.y + half_span.y
  let z0 = centre.z - half_span.z
  let z1 = centre.z + half_span.z
  pel_flat_quad(
    vertices,
    indices,
    s_v(x0, y0, z1),
    s_v(x1, y0, z1),
    s_v(x1, y1, z1),
    s_v(x0, y1, z1),
    cell,
  )
  pel_flat_quad(
    vertices,
    indices,
    s_v(x1, y0, z0),
    s_v(x0, y0, z0),
    s_v(x0, y1, z0),
    s_v(x1, y1, z0),
    cell,
  )
  pel_flat_quad(
    vertices,
    indices,
    s_v(x1, y0, z1),
    s_v(x1, y0, z0),
    s_v(x1, y1, z0),
    s_v(x1, y1, z1),
    cell,
  )
  pel_flat_quad(
    vertices,
    indices,
    s_v(x0, y0, z0),
    s_v(x0, y0, z1),
    s_v(x0, y1, z1),
    s_v(x0, y1, z0),
    cell,
  )
  pel_flat_quad(
    vertices,
    indices,
    s_v(x0, y1, z1),
    s_v(x1, y1, z1),
    s_v(x1, y1, z0),
    s_v(x0, y1, z0),
    cell,
  )
  pel_flat_quad(
    vertices,
    indices,
    s_v(x0, y0, z0),
    s_v(x1, y0, z0),
    s_v(x1, y0, z1),
    s_v(x0, y0, z1),
    cell,
  )
}

///|
// a height-field grid; `vary` mottles each vertex along its ramp with a hash,
// `face` is the side the normals are turned to
fn pel_grid(
  vertices : Array[Float],
  indices : Array[Int32],
  rows : Int32,
  cols : Int32,
  points : Array[Vec3F],
  row : Int32,
  vary~ : Bool = false,
  face~ : Vec3F = Vec3F::{ x: 0.0F, y: 1.0F, z: 0.0F, },
  base_t~ : Float = 0.5F,
  gradient~ : Float = 0.0F,
) -> Unit {
  let base = vertices.length() / 8
  for r in 0..<rows {
    for c in 0..<cols {
      let here = points[r * cols + c]
      let left = points[r * cols + (if c > 0 { c - 1 } else { c })]
      let right = points[r * cols + (if c < cols - 1 { c + 1 } else { c })]
      let down = points[(if r > 0 { r - 1 } else { r }) * cols + c]
      let up = points[(if r < rows - 1 { r + 1 } else { r }) * cols + c]
      let across = vector_sub(right, left)
      let along = vector_sub(up, down)
      let mut normal = vector_normalize(vector_cross(across, along))
      if s_dot(normal, face) < 0.0F {
        normal = vector_scale(normal, -1.0F)
      }
      let t = if vary {
        let grain = pel_hash(c * 7919 + row * 131, r * 104729 + row, row + 5)
        let wave = 0.5F +
          0.5F *
          s_sin(here.x * 1.7F + here.z * 2.3F + Float::from_int(row) * 1.9F)
        let mottled = base_t + (grain - 0.5F) * 0.5F + (wave - 0.5F) * 0.3F
        if mottled < 0.02F {
          0.02F
        } else if mottled > 0.98F {
          0.98F
        } else {
          mottled
        }
      } else {
        base_t
      }
      let t = t + gradient * Float::from_int(r) / Float::from_int(rows - 1)
      pel_push_t(
        vertices,
        here.x,
        here.y,
        here.z,
        normal.x,
        normal.y,
        normal.z,
        row,
        t,
      )
    }
  }
  for r in 0..<(rows - 1) {
    for c in 0..<(cols - 1) {
      let a = base + r * cols + c
      let b = a + 1
      let d = a + cols
      let e = d + 1
      indices.push(a)
      indices.push(d)
      indices.push(e)
      indices.push(a)
      indices.push(e)
      indices.push(b)
    }
  }
}

///|
fn pel_tube(
  vertices : Array[Float],
  indices : Array[Int32],
  points : Array[Vec3F],
  radii : Array[Float],
  sides : Int32,
  cell : Int32,
) -> Unit {
  let count = points.length()
  let tangents : Array[Vec3F] = []
  let frames_a : Array[Vec3F] = []
  let frames_b : Array[Vec3F] = []
  for i in 0..<count {
    let before = points[if i > 0 { i - 1 } else { 0 }]
    let after = points[if i < count - 1 { i + 1 } else { count - 1 }]
    tangents.push(vector_normalize(vector_sub(after, before)))
  }
  let tilt = tangents[0].y
  let reference = if tilt < 0.9F && tilt > -0.9F {
    s_v(0.0F, 1.0F, 0.0F)
  } else {
    s_v(1.0F, 0.0F, 0.0F)
  }
  frames_a.push(vector_normalize(vector_cross(tangents[0], reference)))
  frames_b.push(vector_cross(tangents[0], frames_a[0]))
  for i in 1..<count {
    let tangent = tangents[i]
    let previous = frames_a[i - 1]
    let dot = previous.x * tangent.x +
      previous.y * tangent.y +
      previous.z * tangent.z
    let carried = s_v(
      previous.x - tangent.x * dot,
      previous.y - tangent.y * dot,
      previous.z - tangent.z * dot,
    )
    let a = vector_normalize(carried)
    frames_a.push(a)
    frames_b.push(vector_cross(tangent, a))
  }
  let base = vertices.length() / 8
  for i in 0..<count {
    for s in 0..<sides {
      let angle = 6.2831853F * Float::from_int(s) / Float::from_int(sides)
      let ca = s_cos(angle)
      let sa = s_sin(angle)
      let dir = s_v(
        frames_a[i].x * ca + frames_b[i].x * sa,
        frames_a[i].y * ca + frames_b[i].y * sa,
        frames_a[i].z * ca + frames_b[i].z * sa,
      )
      let radius = radii[i]
      pel_push(
        vertices,
        points[i].x + dir.x * radius,
        points[i].y + dir.y * radius,
        points[i].z + dir.z * radius,
        dir.x,
        dir.y,
        dir.z,
        cell,
      )
    }
  }
  for i in 0..<(count - 1) {
    for s in 0..<sides {
      let a = base + i * sides + s
      let b = base + i * sides + (s + 1) % sides
      let c = base + (i + 1) * sides + (s + 1) % sides
      let d = base + (i + 1) * sides + s
      indices.push(a)
      indices.push(b)
      indices.push(c)
      indices.push(a)
      indices.push(c)
      indices.push(d)
    }
  }
  let start_centre = vertices.length() / 8
  pel_push(
    vertices,
    points[0].x,
    points[0].y,
    points[0].z,
    -tangents[0].x,
    -tangents[0].y,
    -tangents[0].z,
    cell,
  )
  for s in 0..<sides {
    indices.push(start_centre)
    indices.push(base + s)
    indices.push(base + (s + 1) % sides)
  }
  let last = count - 1
  let end_centre = vertices.length() / 8
  pel_push(
    vertices,
    points[last].x,
    points[last].y,
    points[last].z,
    tangents[last].x,
    tangents[last].y,
    tangents[last].z,
    cell,
  )
  for s in 0..<sides {
    let ring = base + last * sides
    indices.push(end_centre)
    indices.push(ring + s)
    indices.push(ring + (s + 1) % sides)
  }
}

///|
fn pel_ellipsoid(
  vertices : Array[Float],
  indices : Array[Int32],
  centre : Vec3F,
  radii : Vec3F,
  segments : Int32,
  rings : Int32,
  cell : Int32,
  bank~ : Float = 0.0F,
  pitch~ : Float = 0.0F,
) -> Unit {
  let cb = s_cos(bank)
  let sb = s_sin(bank)
  let cp = s_cos(pitch)
  let sp = s_sin(pitch)
  let base = vertices.length() / 8
  for r in 0..<=rings {
    let phi = -1.5707963F +
      3.1415927F * Float::from_int(r) / Float::from_int(rings)
    for q in 0..<segments {
      let theta = 6.2831853F * Float::from_int(q) / Float::from_int(segments)
      let dx = s_cos(phi) * s_cos(theta)
      let dy = s_sin(phi)
      let dz = s_cos(phi) * s_sin(theta)
      let px = dx * radii.x
      let py = dy * radii.y
      let pz = dz * radii.z
      let bx = px
      let by = py * cb - pz * sb
      let bz = py * sb + pz * cb
      let nx = dx / radii.x
      let ny = dy / radii.y
      let nz = dz / radii.z
      let nbx = nx
      let nby = ny * cb - nz * sb
      let nbz = ny * sb + nz * cb
      let normal = vector_normalize(
        s_v(nbx * cp - nby * sp, nbx * sp + nby * cp, nbz),
      )
      pel_push(
        vertices,
        centre.x + bx * cp - by * sp,
        centre.y + bx * sp + by * cp,
        centre.z + bz,
        normal.x,
        normal.y,
        normal.z,
        cell,
      )
    }
  }
  for r in 0..<rings {
    for q in 0..<segments {
      let a = base + r * segments + q
      let b = base + r * segments + (q + 1) % segments
      let c = base + (r + 1) * segments + (q + 1) % segments
      let d = base + (r + 1) * segments + q
      indices.push(a)
      indices.push(b)
      indices.push(c)
      indices.push(a)
      indices.push(c)
      indices.push(d)
    }
  }
}

///|
fn pel_tile_x(k : Int32, count : Int32) -> Float {
  -PEL_TILE / 2.0F + PEL_TILE * Float::from_int(k) / Float::from_int(count)
}

///|
fn pel_edge(x : Float) -> Float {
  let wave = 6.2831853F * x / PEL_TILE
  -2.75F - 0.3F * s_sin(wave * 3.0F) - 0.15F * s_sin(wave * 7.0F + 1.3F)
}

///|
fn pel_land(x : Float, z : Float) -> Float {
  if z <= 2.2F {
    return 0.0F
  }
  let wave = 6.2831853F * x / PEL_TILE
  let s = (z - 2.2F) / 6.8F
  let s2 = s * s
  s2 * (0.7F + 0.7F * s_sin(wave * 2.0F + 0.4F)) +
  s2 * s2 * 0.9F * (0.5F + 0.5F * s_sin(wave * 5.0F + 2.1F))
}

///|
fn pel_palm_spots() -> Array[Float] {
  [-3.4F, 3.4F]
}

///|
fn pel_palm_heights() -> Array[Float] {
  [2.75F, 2.5F]
}

///|
fn pel_palm_leans() -> Array[Float] {
  [-0.45F, -0.65F]
}

///|
// where a palm's crown sits in its terrain tile
fn pel_palm_top(k : Int32) -> Vec3F {
  s_v(pel_palm_spots()[k] + pel_palm_leans()[k], pel_palm_heights()[k], -2.9F)
}

///|
fn pel_palm_trunk(
  vertices : Array[Float],
  indices : Array[Int32],
  k : Int32,
) -> Unit {
  let points : Array[Vec3F] = []
  let radii : Array[Float] = []
  for i in 0..<7 {
    let t = Float::from_int(i) / 6.0F
    points.push(
      s_v(
        pel_palm_spots()[k] + pel_palm_leans()[k] * t * t,
        pel_palm_heights()[k] * t,
        -2.15F - 0.75F * t * t,
      ),
    )
    radii.push(0.15F - 0.055F * t)
  }
  pel_tube(vertices, indices, points, radii, 8, PEL_ROW_TRUNK)
}

///|
// The crown is its own mesh so a track can sway it; its origin is the top of
// the trunk. A frond is a rachis that rises and then falls, with thirteen
// pairs of narrow leaflets that point out and forward and hang.
fn pel_palm_crown(vertices : Array[Float], indices : Array[Int32]) -> Unit {
  let fronds = 10
  let up = s_v(0.0F, 1.0F, 0.0F)
  for j in 0..<fronds {
    let angle = 6.2831853F * Float::from_int(j) / Float::from_int(fronds) +
      0.37F
    let dx = s_cos(angle)
    let dz = s_sin(angle)
    let upper = j % 2 == 0
    let length = (if upper { 1.2F } else { 1.65F }) +
      0.2F * s_sin(angle * 3.0F + 1.0F)
    let rise = if upper { 0.62F } else { 0.5F }
    let droop = if upper { 0.8F } else { 1.25F }
    let spine = fn(s : Float) -> Vec3F {
      s_v(dx * length * s, rise * s - droop * s * s, dz * length * s)
    }
    for k in 0..<13 {
      let s = 0.12F + 0.88F * Float::from_int(k) / 12.0F
      let root = spine(s)
      let ahead = vector_normalize(
        vector_sub(spine(s + 0.02F), spine(s - 0.02F)),
      )
      let side = vector_normalize(vector_cross(ahead, up))
      let reach = 0.14F + 0.36F * s_sin(3.1415927F * s)
      let hang = 0.12F + 0.55F * s * s
      for sign in [1.0F, -1.0F] {
        let tip = vector_add(
          root,
          vector_add(
            vector_add(
              vector_scale(side, sign * 0.8F * reach),
              vector_scale(ahead, 0.6F * reach),
            ),
            s_v(0.0F, -hang * reach, 0.0F),
          ),
        )
        let tone = 0.5F + 0.42F * s + 0.08F * s_sin(angle * 2.0F)
        pel_tri(
          vertices,
          indices,
          vector_sub(root, vector_scale(ahead, 0.035F)),
          vector_add(root, vector_scale(ahead, 0.035F)),
          tip,
          PEL_ROW_FROND,
          tone,
          face=up,
        )
      }
    }
    // the rachis itself, a narrow blade along the spine
    for k in 0..<6 {
      let s0 = Float::from_int(k) / 6.0F
      let s1 = Float::from_int(k + 1) / 6.0F
      let a = spine(s0)
      let b = spine(s1)
      let ahead = vector_normalize(vector_sub(b, a))
      let side = vector_normalize(vector_cross(ahead, up))
      let w0 = 0.03F * (1.0F - 0.7F * s0)
      let w1 = 0.03F * (1.0F - 0.7F * s1)
      pel_tri(
        vertices,
        indices,
        vector_sub(a, vector_scale(side, w0)),
        vector_add(a, vector_scale(side, w0)),
        vector_sub(b, vector_scale(side, w1)),
        PEL_ROW_TRUNK,
        0.6F,
        face=up,
      )
      pel_tri(
        vertices,
        indices,
        vector_add(a, vector_scale(side, w0)),
        vector_add(b, vector_scale(side, w1)),
        vector_sub(b, vector_scale(side, w1)),
        PEL_ROW_TRUNK,
        0.6F,
        face=up,
      )
    }
  }
}

///|
fn pel_crown_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "pelican-palm-crown", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    pel_palm_crown(vertices, indices)
    (vertices, indices)
  })
}

///|
fn pel_terrain_mesh(state : AppState) -> Int32 {
  s_upload_mesh_cached(state, "pelican-coast-tile", fn() -> (
    Array[Float],
    Array[Int32],
  ) {
    let vertices : Array[Float] = []
    let indices : Array[Int32] = []
    let steps = 96
    let cols = steps + 1
    // gravel between the road and the cliff edge
    let shoulder : Array[Vec3F] = []
    for c in 0..<cols {
      let x = pel_tile_x(c, steps)
      shoulder.push(s_v(x, 0.0F, pel_edge(x)))
    }
    for c in 0..<cols {
      shoulder.push(s_v(pel_tile_x(c, steps), 0.0F, -1.5F))
    }
    pel_grid(
      vertices,
      indices,
      2,
      cols,
      shoulder,
      PEL_ROW_SAND,
      vary=true,
      base_t=0.55F,
    )
    // the cliff: five bands from the sea up to the edge, ledges on the way
    let cliff : Array[Vec3F] = []
    let rows_y = [-3.05F, -2.5F, -1.95F, -1.3F, -0.6F, 0.0F]
    for r in 0..<rows_y.length() {
      let f = Float::from_int(r) / 5.0F
      for c in 0..<cols {
        let x = pel_tile_x(c, steps)
        let wave = 6.2831853F * x / PEL_TILE
        let top = pel_edge(x)
        let foot = top - 0.55F - 0.2F * s_sin(wave * 9.0F + 0.7F)
        let ledge = 0.12F * s_sin(wave * 13.0F + Float::from_int(r) * 1.7F) * f
        cliff.push(s_v(x, rows_y[r], foot + (top - foot) * f + ledge))
      }
    }
    pel_grid(
      vertices,
      indices,
      6,
      cols,
      cliff,
      PEL_ROW_ROCK,
      face=Vec3F::{ x: 0.0F, y: 0.0F, z: 1.0F, },
      base_t=0.85F,
      gradient=-0.7F,
    )
    let land_steps = 56
    let land_cols = land_steps + 1
    fn band(rows : Array[Float], row : Int32, base_t : Float) -> Unit {
      let points : Array[Vec3F] = []
      for r in 0..<rows.length() {
        for c in 0..<land_cols {
          let x = pel_tile_x(c, land_steps)
          points.push(s_v(x, pel_land(x, rows[r]), rows[r]))
        }
      }
      pel_grid(
        vertices,
        indices,
        rows.length(),
        land_cols,
        points,
        row,
        vary=true,
        base_t~,
      )
    }
    band([1.5F, 2.2F], PEL_ROW_SAND, 0.5F)
    band([2.2F, 2.9F, 3.7F], PEL_ROW_GRASS, 0.45F)
    band([3.7F, 4.6F, 5.6F], PEL_ROW_DRY, 0.5F)
    band([5.6F, 6.7F, 7.8F, 9.0F], PEL_ROW_ROCK, 0.5F)
    // the guardrail along the cliff edge
    for k in 0..<6 {
      pel_box(
        vertices,
        indices,
        s_v(
          -PEL_TILE / 2.0F + PEL_TILE / 6.0F * (Float::from_int(k) + 0.5F),
          0.36F,
          -1.62F,
        ),
        s_v(0.045F, 0.36F, 0.045F),
        PEL_ROW_PAINT,
      )
    }
    pel_box(
      vertices,
      indices,
      s_v(0.0F, 0.63F, -1.62F),
      s_v(PEL_TILE / 2.0F, 0.05F, 0.02F),
      PEL_ROW_PAINT,
    )
    // shrubs of three lobes on the sea-side shoulder
    let shrub_spots = [
      (-4.9F, -2.05F, 0.30F),
      (-0.9F, -2.2F, 0.24F),
      (2.2F, -2.0F, 0.28F),
      (5.6F, -2.25F, 0.22F),
    ]
    for k in 0..<shrub_spots.length() {
      let spot = shrub_spots[k]
      for lobe in 0..<3 {
        let seed = Float::from_int(k * 3 + lobe)
        let dx = 0.45F * spot.2 * s_sin(seed * 2.3F)
        let dz = 0.35F * spot.2 * s_cos(seed * 1.7F)
        pel_ellipsoid(
          vertices,
          indices,
          s_v(
            spot.0 + dx,
            spot.2 * (0.38F + 0.1F * Float::from_int(lobe)),
            spot.1 + dz,
          ),
          s_v(
            spot.2 * (1.0F - 0.15F * Float::from_int(lobe)),
            spot.2 * (0.7F - 0.1F * Float::from_int(lobe)),
            spot.2 * (0.9F - 0.1F * Float::from_int(lobe)),
          ),
          10,
          5,
          PEL_ROW_FROND,
        )
      }
    }
    // grass tufts and a few flowers on the land shoulder
    for k in 0..<44 {
      let x = -PEL_TILE / 2.0F + PEL_TILE * pel_hash(k, 1, 71)
      let z = 2.3F + 0.9F * pel_hash(k, 2, 71)
      let ground = pel_land(x, z)
      let row = if pel_hash(k, 3, 71) > 0.6F {
        PEL_ROW_DRY
      } else {
        PEL_ROW_GRASS
      }
      for blade in 0..<3 {
        let angle = Float::from_int(k * 3 + blade) * 2.4F
        let lean = 0.06F + 0.05F * pel_hash(k, blade + 4, 71)
        let height = 0.16F + 0.14F * pel_hash(k, blade + 8, 71)
        let side = s_v(s_cos(angle) * 0.025F, 0.0F, s_sin(angle) * 0.025F)
        let root = s_v(x, ground, z)
        let tip = s_v(
          x + s_sin(angle) * lean,
          ground + height,
          z + s_cos(angle) * lean,
        )
        pel_tri(
          vertices,
          indices,
          vector_add(root, side),
          vector_sub(root, side),
          tip,
          row,
          0.35F + 0.5F * pel_hash(k, blade + 12, 71),
          face=s_v(0.2F, 0.6F, 1.0F),
        )
      }
    }
    for k in 0..<14 {
      let x = -PEL_TILE / 2.0F + PEL_TILE * pel_hash(k, 21, 73)
      let z = 2.4F + 0.8F * pel_hash(k, 22, 73)
      let ground = pel_land(x, z) + 0.2F
      let row = if pel_hash(k, 23, 73) > 0.5F {
        PEL_ROW_FLOWER
      } else {
        PEL_ROW_PAINT
      }
      let centre = s_v(x, ground, z)
      let reach = s_v(0.03F, 0.0F, 0.0F)
      let wide = s_v(0.0F, 0.0F, 0.03F)
      pel_tri(
        vertices,
        indices,
        vector_add(centre, reach),
        vector_sub(centre, reach),
        vector_add(centre, wide),
        row,
        0.95F,
      )
      pel_tri(
        vertices,
        indices,
        vector_sub(centre, reach),
        vector_add(centre, reach),
        vector_sub(centre, wide),
        row,
        0.95F,
      )
    }
    for k in 0..<2 {
      pel_palm_trunk(vertices, indices, k)
    }
    (vertices, indices)
  })
}

///|
// 256 px along the road cover two dash periods, 256 px across cover the
// three units between the shoulders; it is symmetric, so either way up
fn pel_road_texture(state : AppState) -> Int32 {
  s_upload_rgba_cached(
    state,
    "pelican-road",
    256,
    256,
    @core.TEXTURE_WRAP_REPEAT,
    fn() -> Array[Int32] {
      let px : Array[Int32] = []
      for y in 0..<256 {
        let v = Float::from_int(y) / 255.0F
        let across = (-1.5F + 3.0F * v).abs()
        for x in 0..<256 {
          let u = Float::from_int(x) / 256.0F
          let grain = pel_hash(x, y, 11)
          let mottle = s_value_noise(u, v, 8, 5)
          let patches = s_value_noise(u, v, 4, 9)
          let mut level = 0.335F +
            0.075F * (mottle - 0.5F) +
            0.09F * (patches - 0.5F) +
            0.07F * (grain - 0.5F)
          // the wheels have polished their tracks
          level = level + 0.04F * pel_band(across, 0.58F, 0.95F, 0.08F)
          let speck = pel_hash(x * 3 + 1, y * 5 + 2, 23)
          if speck > 0.94F {
            level = level + 0.13F
          }
          let grey = pel_shade_colour(0xFFFFFF, level)
          let mut colour = grey
          let edge = pel_band(across, 1.255F, 1.335F, 0.012F)
          if edge > 0.0F {
            colour = s_mix_colour(
              grey,
              0xE4E4DA,
              edge * (0.72F + 0.28F * grain),
            )
          }
          let along = u * PEL_ROAD_PERIOD
          let phase = along -
            Float::from_int((along / 2.7143360F).to_int()) * 2.7143360F
          if across < 0.062F && phase > 0.70F && phase < 2.0F {
            colour = s_mix_colour(colour, 0xE9C46A, 0.80F + 0.20F * grain)
          }
          px.push((colour >> 16) & 0xFF)
          px.push((colour >> 8) & 0xFF)
          px.push(colour & 0xFF)
          px.push(255)
        }
      }
      px
    },
  )
}

///|
// a tracking shot from the rider's right and a little ahead, a short telephoto
// at the height of the handlebar, breathing around its line over the loop
fn pel_camera(phase : Float) -> Vec3F {
  let turn = 6.2831853F * phase
  let reach = 4.40F + 0.10F * s_sin(turn)
  let swing = 0.26F + 0.05F * s_sin(turn + 1.0F)
  s_v(
    0.20F + reach * s_sin(swing),
    1.14F + 0.05F * s_sin(turn + 2.0F),
    reach * s_cos(swing),
  )
}

///|
fn pel_leg_angles(phi : Float) -> (Float, Float) {
  let pedal_x = 0.17F * s_cos(phi)
  let pedal_y = 0.30F + 0.17F * s_sin(phi)
  let toward_x = pedal_x - 0.03F + 0.14F
  let toward_y = pedal_y + 0.045F - 1.0F
  let distance = (toward_x * toward_x + toward_y * toward_y).sqrt()
  let ux = toward_x / distance
  let uy = toward_y / distance
  let l1 = 0.46F
  let l2 = 0.44F
  let along = (l1 * l1 - l2 * l2 + distance * distance) / (2.0F * distance)
  let bend = (l1 * l1 - along * along).sqrt()
  let knee_x = -0.14F + along * ux - bend * uy
  let knee_y = 1.0F + along * uy + bend * ux
  let ankle_x = pedal_x - 0.03F
  let ankle_y = pedal_y + 0.045F
  let thigh = pel_atan2(knee_x + 0.14F, 1.0F - knee_y)
  let shin = pel_atan2(ankle_x - knee_x, knee_y - ankle_y)
  (thigh, shin)
}

///|
fn pel_pedal(
  state : AppState,
  track_id : Int32,
  side : Float,
  phase : Float,
) -> Unit {
  let still = Vec3F::zero()
  let pedal = s_spawn(
    state,
    "cube",
    s_v(0.17F, 0.30F, 0.124F * side),
    s_v(0.045F, 0.011F, 0.039F),
    still,
    0x2A2A2E,
    label="pedal-\{if side > 0.0F { "r" } else { "l" }}",
  )
  let keys : Array[JsValue] = []
  for step in 0..<=30 {
    let tick = step * 6
    let phi = -12.566371F *
      Float::from_int(tick) /
      Float::from_int(PEL_CRANK_TICKS) +
      phase
    keys.push(
      s_key4(
        Float::from_int(tick),
        0.17F * s_cos(phi),
        0.30F + 0.17F * s_sin(phi),
        0.125F * side,
      ),
    )
  }
  s_track_keys(
    state,
    track_id,
    pedal,
    "position",
    "loop",
    "linear",
    PEL_CRANK_TICKS,
    keys,
  )
}

///|
fn pel_wrap_angle(value : Float) -> Float {
  let turn = value + 3.1415927F
  turn -
  Float::from_int((turn / 6.2831853F).floor().to_int()) * 6.2831853F -
  3.1415927F
}

///|
// gulls wheel behind the rider: a body with two flat wings that flap about it.
// The heading is kept unwrapped from key to key so linear interpolation never
// spins the body the long way round.
fn pel_gull(
  state : AppState,
  index : Int32,
  centre : Vec3F,
  rx : Float,
  rz : Float,
  period : Int32,
  phase : Float,
  track_base : Int32,
) -> Unit {
  let still = Vec3F::zero()
  let body = s_spawn(
    state,
    "orb",
    centre,
    s_v(0.15F, 0.034F, 0.030F),
    still,
    0xF2F2EE,
    label="gull-\{index}",
  )
  let left = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.0F, -0.13F),
    s_v(0.085F, 0.006F, 0.125F),
    still,
    0xC9CED4,
    label="gull-\{index}-wing-l",
  )
  let right = s_spawn(
    state,
    "cube",
    s_v(0.0F, 0.0F, 0.13F),
    s_v(0.085F, 0.006F, 0.125F),
    still,
    0xC9CED4,
    label="gull-\{index}-wing-r",
  )
  engine_do(state, "parent", [to_js(left), to_js(body)])
  engine_do(state, "parent", [to_js(right), to_js(body)])
  let step = period / 36
  let place : Array[JsValue] = []
  let heading : Array[JsValue] = []
  let mut yaw = 0.0F
  for k in 0..<=36 {
    let omega = 6.2831853F * Float::from_int(k) / 36.0F + phase
    place.push(
      s_key4(
        Float::from_int(k * step),
        centre.x + rx * s_cos(omega),
        centre.y,
        centre.z + rz * s_sin(omega),
      ),
    )
    // the body's +x axis follows the direction of flight
    let raw = pel_atan2(-rz * s_cos(omega), -rx * s_sin(omega))
    yaw = if k == 0 { raw } else { yaw + pel_wrap_angle(raw - yaw) }
    heading.push(s_key4(Float::from_int(k * step), 0.0F, yaw, 0.0F))
  }
  s_track_keys(
    state, track_base, body, "position", "loop", "linear", period, place,
  )
  s_track_keys(
    state,
    track_base + 1,
    body,
    "rotation",
    "loop",
    "linear",
    period,
    heading,
  )
  s_track_noise(
    state,
    track_base + 4,
    body,
    "position",
    period,
    Vec3F::zero(),
    s_v(0.0F, 0.22F, 0.0F),
    3.0F,
    2,
    90 + index,
    relative=true,
  )
  for (wing, sign, offset) in [(left, 1.0F, 2), (right, -1.0F, 3)] {
    let keys : Array[JsValue] = []
    for k in 0..<=6 {
      let lift = 0.55F * s_sin(6.2831853F * Float::from_int(k) / 6.0F + phase)
      keys.push(s_key4(Float::from_int(k * 4), sign * lift, 0.0F, 0.0F))
    }
    s_track_keys(
      state,
      track_base + offset,
      wing,
      "rotation",
      "loop",
      "smooth",
      24,
      keys,
    )
  }
}

///|
fn build_scene_11_pelican(state : AppState) -> Unit {
  engine_do(state, "reset", [to_js(111)])
  let atlas = pel_atlas(state)
  let terrain_mesh = pel_terrain_mesh(state)
  let crown_mesh = pel_crown_mesh(state)
  let sheet_mesh = s_plane_mesh(state)
  let island_mesh = s_sphere_mesh(state)
  let still = Vec3F::zero()
  let one = Vec3F::one()
  let white = 0xFFFFFF

  // the road is one long sheet: its texture scrolls instead of the mesh
  let road = s_spawn_mesh(
    state,
    sheet_mesh,
    still,
    s_v(1.9428571F, 1.0F, 0.1764706F),
    still,
    white,
    label="coast-road",
  )
  engine_do(state, "texture", [to_js(road), to_js(pel_road_texture(state))])
  s_mat(state, road, 0.0F, 0.92F)
  s_uv(state, road, 40.8F / PEL_ROAD_PERIOD, 1.0F, 0.0F, 0.0F)
  s_track_keys(state, 32, road, "uvOffset", "loop", "linear", 144, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(144.0F, 1.0F, 0.0F, 0.0F),
  ])

  let tile_a = s_spawn_mesh(
    state,
    terrain_mesh,
    still,
    one,
    still,
    white,
    label="coast-tile-a",
  )
  let tile_b = s_spawn_mesh(
    state,
    terrain_mesh,
    s_v(PEL_TILE, 0.0F, 0.0F),
    one,
    still,
    white,
    label="coast-tile-b",
  )
  engine_do(state, "parent", [to_js(tile_b), to_js(tile_a)])
  let tile_c = s_spawn_mesh(
    state,
    terrain_mesh,
    s_v(PEL_TILE, 0.0F, 0.0F),
    one,
    still,
    white,
    label="coast-tile-c",
  )
  engine_do(state, "parent", [to_js(tile_c), to_js(tile_b)])
  let tile_d = s_spawn_mesh(
    state,
    terrain_mesh,
    s_v(-PEL_TILE, 0.0F, 0.0F),
    one,
    still,
    white,
    label="coast-tile-d",
  )
  engine_do(state, "parent", [to_js(tile_d), to_js(tile_a)])
  let tiles = [tile_a, tile_b, tile_c, tile_d]
  for tile in tiles {
    engine_do(state, "texture", [to_js(tile), to_js(atlas)])
    s_mat(state, tile, 0.0F, 0.95F)
  }
  // the coast never ends: the lead tile's track wraps, so the landscape it carries comes back round
  // two tiles later, where it started, instead of a second track looping from where the first stopped
  s_track_keys(
    state,
    30,
    tile_a,
    "position",
    "loop",
    "linear",
    PEL_LOOP,
    [
      s_key4(0.0F, 0.0F, 0.0F, 0.0F),
      s_key4(720.0F, -2.0F * PEL_TILE, 0.0F, 0.0F),
    ],
    wrap_x=2.0F * PEL_TILE,
  )

  // palm crowns ride their tiles and sway in tracks of their own
  for t in 0..<4 {
    for k in 0..<2 {
      let crown = s_spawn_mesh(
        state,
        crown_mesh,
        pel_palm_top(k),
        one,
        still,
        white,
        label="palm-crown-\{t}-\{k}",
      )
      engine_do(state, "parent", [to_js(crown), to_js(tiles[t])])
      engine_do(state, "texture", [to_js(crown), to_js(atlas)])
      s_mat(state, crown, 0.0F, 0.9F)
      s_track_noise(
        state,
        33 + t * 2 + k,
        crown,
        "rotation",
        PEL_LOOP,
        Vec3F::zero(),
        s_v(0.03F, 0.035F, 0.05F),
        2.0F,
        2,
        61 + t * 2 + k,
      )
    }
  }

  let ocean = s_spawn_mesh(
    state,
    sheet_mesh,
    s_v(0.0F, -3.0F, 0.0F),
    s_v(16.0F, 1.0F, 16.0F),
    still,
    0x1E5570,
    label="pacific-ocean",
  )
  s_mat(state, ocean, 0.0F, 0.06F, clearcoat=1.0F)
  let water_norm = s_proc_tex(state, "waterNormal", 256, 256, 31)
  engine_do(state, "normalTexture", [to_js(ocean), to_js(water_norm)])
  s_uv(state, ocean, 16.0F, 16.0F, 0.0F, 0.0F)
  s_track_keys(state, 16, ocean, "uvOffset", "loop", "linear", 240, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(240.0F, -0.12F, -0.2F, 0.0F),
  ])

  // headlands in three layers: the haze sorts them by distance
  let far_shore = s_spawn_mesh(
    state,
    island_mesh,
    s_v(5.0F, -2.4F, -15.7F),
    s_v(16.0F, 7.2F, 4.6F),
    still,
    0x2E3A4A,
    label="far-shore",
  )
  s_mat(state, far_shore, 0.0F, 1.0F)
  let headland = s_spawn_mesh(
    state,
    island_mesh,
    s_v(-15.5F, -1.0F, -12.0F),
    s_v(16.0F, 9.0F, 6.5F),
    still,
    0x2E3A4A,
    label="headland",
  )
  s_mat(state, headland, 0.0F, 1.0F)
  let stack = s_spawn_mesh(
    state,
    island_mesh,
    s_v(14.5F, -1.2F, -11.0F),
    s_v(10.0F, 8.125F, 6.25F),
    still,
    0x2E3A4A,
    label="sea-stack",
  )
  s_mat(state, stack, 0.0F, 1.0F)

  let bank = s_spawn(
    state,
    "orb",
    s_v(0.0F, 7.0F, -14.1F),
    s_v(0.02F, 0.02F, 0.02F),
    still,
    0xFFE2CC,
    label="sunset-cloud-bank",
  )
  engine_do(state, "opacity", [to_js(bank), to_js(0.0F)])
  let bank_field = js_object_new()
  js_set(bank_field, "target", to_js(bank))
  js_set(bank_field, "source", to_js("noise"))
  js_set(bank_field, "octaves", to_js(4))
  js_set(bank_field, "frequency", to_js(0.1F))
  js_set(bank_field, "seed", to_js(41))
  js_set(bank_field, "coverage", to_js(0.58F))
  js_set(bank_field, "detail", to_js(0.4F))
  js_set(bank_field, "warp", to_js(0.08F))
  js_set(bank_field, "baseFeather", to_js(0.2F))
  js_set(bank_field, "density", to_js(3.2F))
  js_set(bank_field, "centre", to_js(vec3_array(s_v(0.0F, 7.0F, -14.1F))))
  js_set(bank_field, "halfExtent", to_js(vec3_array(s_v(15.5F, 3.0F, 1.8F))))
  js_set(bank_field, "extinction", to_js(1.2F))
  js_set(bank_field, "emission", to_js(2.0F))
  js_set(bank_field, "anisotropy", to_js(0.1F))
  js_set(bank_field, "lightSteps", to_js(4))
  js_set(bank_field, "edgeFade", to_js(0.3F))
  js_set(bank_field, "scatterOctaves", to_js(3))
  js_set(bank_field, "powder", to_js(0.15F))
  js_set(bank_field, "ambientGradient", to_js(0.4F))
  engine_do(state, "scatter", [to_js(bank_field)])
  s_track_keys(state, 19, bank, "uvOffset", "loop", "linear", PEL_LOOP, [
    s_key4(0.0F, 0.0F, 0.0F, 0.0F),
    s_key4(720.0F, 0.15F, 0.0F, 0.0F),
  ])

  pel_bike(state)

  // the bird is one mesh bound to a skeleton; its skin is one atlas
  state.pelican = Some(pel_rig_build(state))
  if state.pelican is Some(rig) {
    let bird = s_spawn_mesh(
      state,
      rig.mesh_id,
      still,
      one,
      still,
      white,
      label="pelican",
    )
    pel_rig_bind(state, rig, bird)
    pel_skin_bind(state, bird)
    // the emission map is black but for the mouth, so this lights that alone
    s_mat(
      state,
      bird,
      0.0F,
      1.0F,
      emissive=0.5F,
      clearcoat=0.06F,
      scatter=0.16F,
    )
  }

  // dust the rear wheel kicks back along the shoulder: the emitter axis is
  // straight up and `tilt` leans it toward +x, which the yaw turns backward
  let dust = s_spawn(
    state,
    "orb",
    s_v(-0.56F, 0.05F, 0.0F),
    s_v(0.020F, 0.020F, 0.020F),
    s_v(0.0F, 3.1415927F, 0.0F),
    0xD9C7A4,
    label="rear-wheel-dust",
  )
  engine_do(state, "opacity", [to_js(dust), to_js(0.34F)])
  let dust_em = js_object_new()
  js_set(dust_em, "target", to_js(dust))
  js_set(dust_em, "count", to_js(48))
  js_set(dust_em, "speed", to_js(1.9F))
  js_set(dust_em, "spread", to_js(0.45F))
  js_set(dust_em, "tilt", to_js(1.30F))
  js_set(dust_em, "gravity", to_js(2.0F))
  js_set(dust_em, "life", to_js(40))
  js_set(dust_em, "period", to_js(40))
  js_set(dust_em, "seed", to_js(77))
  js_set(dust_em, "floor", to_js(0.0F))
  engine_do(state, "emitter", [to_js(dust_em)])

  pel_gull(state, 1, s_v(-5.0F, 2.5F, -11.5F), 4.2F, 1.4F, 720, 0.4F, 40)
  pel_gull(state, 2, s_v(-4.0F, 3.1F, -13.0F), 5.5F, 1.9F, 360, 2.4F, 45)
  pel_gull(state, 3, s_v(-6.0F, 2.1F, -9.5F), 3.0F, 1.1F, 240, 4.0F, 50)

  // a cool fill from the camera's left: the sun is a three-quarter key from
  // its right, so the fill lifts the side of the bird the key leaves dark
  ignore(
    s_place_lamp(
      state,
      s_v(-2.6F, 1.9F, 3.0F),
      0.02F,
      0xBFD4FF,
      0.22F,
      "cool-fill",
    ),
  )
  let start = pel_camera(0.0F)
  engine_do(state, "cameraFocal", [
    to_js(s_pt3(start.x, start.y, start.z)),
    to_js(s_pt3(0.2F, 1.08F, 0.0F)),
    to_js(3.5F),
  ])
  // the sun sits low over the sea, behind the rider and left of the frame: the
  // shadow falls towards the camera. Far enough that it lights the whole road
  // evenly, and softness 0.2 keeps a bike's shadow narrower than the bike
  engine_do(state, "light", [to_js(s_pt3(6.5F, 4.6F, 7.5F)), to_js(0xFFB070)])
  s_env(
    state,
    exposure=1.05F,
    ambient_color=0x9DB8C8,
    ambient_intensity=0.55F,
    ambient_model="sky",
    sky_strength=0.5F,
    sky_background=1.0F,
    shadow_softness=0.2F,
    ssr_strength=0.0F,
    ao_strength=0.4F,
    ao_radius=0.45F,
    bloom_strength=0.3F,
    bloom_threshold=1.0F,
    haze=0.55F,
    haze_distance=26.0F,
    grade_saturation=1.14F,
    grade_contrast=1.06F,
    grade_vignette=0.28F,
  )
  let keys : Array[JsValue] = []
  for step in 0..<=60 {
    let point = pel_camera(Float::from_int(step) / 60.0F)
    keys.push(s_key4(Float::from_int(step * 12), point.x, point.y, point.z))
  }
  s_track_keys(state, 18, 0, "cameraPosition", "loop", "linear", PEL_LOOP, keys)
}
