///|
// What the frame covers: every draw's triangles projected through the camera, clipped to
// the view frustum and measured on screen, with what each draw asks of the shader. The cost
// model (cost.mbt) counts from this; nothing here reaches the GPU.

///|
// nearer than this to the eye, a place is not on screen
const COST_NEAR : Float = 0.05

///|
const COST_PI : Float = 3.1415927

///|
// what a draw asks of the main shader beyond its place on screen
const COST_TEXTURED : Int32 = 0

///|
const COST_NORMAL : Int32 = 1

///|
const COST_PARALLAX : Int32 = 2

///|
const COST_EMISSIVE_MAP : Int32 = 3

///|
const COST_CLEARCOAT : Int32 = 4

///|
const COST_METAL : Int32 = 5

///|
const COST_ANISOTROPIC : Int32 = 6

///|
const COST_TOON : Int32 = 7

///|
const COST_CLASSES : Int32 = 8

///|
priv struct CostMesh {
  positions : FixedArray[Float]
  indices : FixedArray[Int32]
  bounds : FixedArray[Float]
  radius : Float
  triangles : Float
}

///|
// a built-in shape's vertex is a place and a normal; a mesh of the installation's carries
// a uv as well, as the renderers read them
const COST_BUILTIN_STRIDE : Int32 = 6

///|
const COST_RESOURCE_STRIDE : Int32 = 8

///|
// the depths a draw is read against keep one place every so many pixels, across and down
const COST_DEPTH_PITCH : Int32 = 8

///|
// two surfaces within this of each other in depth both pass the test, as they do through
// the renderers' less-or-equal depth function
const COST_DEPTH_EPSILON : Float = 0.00001

///|
// the built-in shapes' meshes, read once on the first frame that draws one, and behind them
// the lighter sphere the renderers draw an orb's particles with
const COST_PARTICLE_ORB : Int32 = 4

///|
let cost_builtin_meshes : FixedArray[CostMesh?] = FixedArray::make(5, None)

///|
fn cost_min(a : Float, b : Float) -> Float {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn cost_max(a : Float, b : Float) -> Float {
  if a > b {
    a
  } else {
    b
  }
}

///|
// a mesh's places and triangles in the form the projection walks: three floats a vertex
fn cost_mesh_of(resource : JsValue, stride : Int32) -> CostMesh {
  let raw_vertices = js_get(resource, "vertices")
  let raw_indices = js_get(resource, "indices")
  let vertex_count = js_array_length(raw_vertices) / stride
  let positions : FixedArray[Float] = FixedArray::make(vertex_count * 3, 0.0F)
  let bounds : FixedArray[Float] = FixedArray::make(6, 0.0F)
  let mut radius : Float = 0.0F
  for vertex in 0..<vertex_count {
    let x : Float = from_js(js_array_get(raw_vertices, vertex * stride))
    let y : Float = from_js(js_array_get(raw_vertices, vertex * stride + 1))
    let z : Float = from_js(js_array_get(raw_vertices, vertex * stride + 2))
    positions[vertex * 3] = x
    positions[vertex * 3 + 1] = y
    positions[vertex * 3 + 2] = z
    if vertex == 0 || x < bounds[0] {
      bounds[0] = x
    }
    if vertex == 0 || y < bounds[1] {
      bounds[1] = y
    }
    if vertex == 0 || z < bounds[2] {
      bounds[2] = z
    }
    if vertex == 0 || x > bounds[3] {
      bounds[3] = x
    }
    if vertex == 0 || y > bounds[4] {
      bounds[4] = y
    }
    if vertex == 0 || z > bounds[5] {
      bounds[5] = z
    }
    let reach = (x * x + y * y + z * z).sqrt()
    if reach > radius {
      radius = reach
    }
  }
  let index_count = js_array_length(raw_indices)
  let indices : FixedArray[Int32] = FixedArray::make(index_count, 0)
  for index in 0..<index_count {
    indices[index] = from_js(js_array_get(raw_indices, index))
  }
  CostMesh::{
    positions,
    indices,
    bounds,
    radius,
    triangles: Float::from_int(index_count / 3),
  }
}

///|
fn cost_builtin(shape : Int32) -> CostMesh {
  match cost_builtin_meshes[shape] {
    Some(mesh) => mesh
    None => {
      // an orb's particles are drawn with a sphere of eighty triangles where the orb itself
      // has a thousand and two hundred and eighty (the physics chapter's beads read sixteen
      // times their triangles before the meter knew of it)
      let mesh = cost_mesh_of(
        if shape == COST_PARTICLE_ORB {
          to_js(particle_orb_mesh())
        } else {
          js_array_get(to_js(create_meshes()), shape)
        },
        COST_BUILTIN_STRIDE,
      )
      cost_builtin_meshes[shape] = Some(mesh)
      mesh
    }
  }
}

///|
// the installation's meshes by their id
fn cost_resources(manifest : JsValue) -> Map[Int32, JsValue] raise {
  if js_is_null(manifest) || js_is_undefined(manifest) {
    raise bridge_error("Cost model: the installation's manifest is needed")
  }
  let resources : Map[Int32, JsValue] = Map([])
  let list = js_get(manifest, "meshes")
  for index in 0..<js_array_length(list) {
    let resource = js_array_get(list, index)
    resources.set(js_int(resource, "id"), resource)
  }
  resources
}

///|
priv struct CostProjector {
  vp : FixedArray[Float]
  width : Int32
  height : Int32
  // how far a world unit reaches on screen at unit depth, across and down
  reach_x : Float
  reach_y : Float
  // two clip-space polygons of at most eight places
  clip_a : FixedArray[Float]
  clip_b : FixedArray[Float]
}

///|
fn cost_projector(
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> CostProjector {
  let source = camera_view_projection(plan)
  let vp : FixedArray[Float] = FixedArray::make(16, 0.0F)
  for index in 0..<16 {
    vp[index] = float_get(source, index)
  }
  cost_projector_of(vp, width, height)
}

///|
// the key light's shadow map, in pixels a side
const COST_SHADOW_SIZE : Int32 = 1024

///|
// the same through the key light's eye, at the shadow map's own size
fn cost_shadow_projector(plan : JsValue) -> CostProjector {
  let words = light_view_projection_words(plan)
  let vp : FixedArray[Float] = FixedArray::make(16, 0.0F)
  for index in 0..<16 {
    vp[index] = words[index]
  }
  cost_projector_of(vp, COST_SHADOW_SIZE, COST_SHADOW_SIZE)
}

///|
fn cost_projector_of(
  vp : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> CostProjector {
  let reach_x = (vp[0] * vp[0] + vp[4] * vp[4] + vp[8] * vp[8]).sqrt()
  let reach_y = (vp[1] * vp[1] + vp[5] * vp[5] + vp[9] * vp[9]).sqrt()
  let clip_a : FixedArray[Float] = FixedArray::make(32, 0.0F)
  let clip_b : FixedArray[Float] = FixedArray::make(32, 0.0F)
  CostProjector::{ vp, width, height, reach_x, reach_y, clip_a, clip_b, }
}

///|
// what the draws before a draw left on screen: the nearest depth at one place in every
// COST_DEPTH_PITCH square of it. A fragment is shaded when its depth passes the test against
// what stands there and refused when it does not, which is the hardware's early depth test,
// read at the coarsest pitch that still tells a wall behind a wall from one in front of it
priv struct CostDepth {
  across : Int32
  down : Int32
  nearest : FixedArray[Float]
  // the places of the polygon being read, on screen and in depth
  places_x : FixedArray[Float]
  places_y : FixedArray[Float]
  places_z : FixedArray[Float]
  // the places where a draw wrote its depth over a draw that stood there already
  overwritten : FixedArray[Bool]
}

///|
fn CostDepth::new(width : Int32, height : Int32) -> CostDepth {
  let across = (width + COST_DEPTH_PITCH - 1) / COST_DEPTH_PITCH
  let down = (height + COST_DEPTH_PITCH - 1) / COST_DEPTH_PITCH
  CostDepth::{
    across,
    down,
    nearest: FixedArray::make(across * down, 1.0e30F),
    places_x: FixedArray::make(16, 0.0F),
    places_y: FixedArray::make(16, 0.0F),
    places_z: FixedArray::make(16, 0.0F),
    overwritten: FixedArray::make(across * down, false),
  }
}

///|
// the area on screen, in pixels, that the draws covered: what the depth buffer holds at the
// end of the frame, one surface a place
fn CostDepth::covered(self : CostDepth) -> Float {
  let pitch = Float::from_int(COST_DEPTH_PITCH)
  let mut places = 0
  for standing in self.nearest {
    if standing < 1.0e29F {
      places += 1
    }
  }
  Float::from_int(places) * pitch * pitch
}

///|
// the area on screen, in pixels, where some draw wrote its depth over another's
fn CostDepth::overwritten(self : CostDepth) -> Float {
  let pitch = Float::from_int(COST_DEPTH_PITCH)
  let mut places = 0
  for place in self.overwritten {
    if place {
      places += 1
    }
  }
  Float::from_int(places) * pitch * pitch
}

///|
// what a probe face spends on a fragment its depth test refuses, as a share of one it shades:
// the scene's own shader runs before the test there (a wall behind seven walls cost 0.7 of
// one the face shades)
const COST_PROBE_REFUSED : Float = 0.7

///|
// the scene's probe as the renderer draws it: six views from where the probe stands, along
// the axes its faces look in, each a face of the size it is drawn at and read against its
// own depths. The probe stands in the middle of the scene, not where the camera does, so what
// it shades is its own to read: a stack of walls fills the frame eight times over and a face
// of it twice
priv struct CostProbe {
  faces : Array[(CostProjector, CostDepth)]
  // the share of the six faces a frame of a changed scene draws: all of them on a stride of
  // one, one on a longer stride
  share : Float
}

///|
// a draw's mesh: from the meshes already read, the installation, or the built-in shapes; a
// mesh the installation does not hold is read as a unit box
fn cost_mesh_quiet(
  shape : Int32,
  mesh_id : Int32,
  resources : Map[Int32, JsValue],
  meshes : Map[Int32, CostMesh],
) -> CostMesh {
  if shape != @core.SHAPE_MESH {
    return cost_builtin(if shape < 0 || shape > 3 { 0 } else { shape })
  }
  match meshes.get(mesh_id) {
    Some(known) => known
    None =>
      match resources.get(mesh_id) {
        Some(resource) => {
          let loaded = cost_mesh_of(resource, COST_RESOURCE_STRIDE)
          meshes.set(mesh_id, loaded)
          loaded
        }
        None => cost_builtin(0)
      }
  }
}

///|
fn cost_probe(
  plan : JsValue,
  groups : Array[DrawGroup],
  batch : Int32,
  size : Int32,
  stride : Int32,
  resources : Map[Int32, JsValue],
  meshes : Map[Int32, CostMesh],
) -> CostProbe {
  // where the probe stands: at the structure's, or in the middle of what the frame shows
  let position = if plan_has_structure(plan) {
    js_vec3(js_get(js_get(plan, "spaceTime"), "position"))
  } else {
    scene_probe_centre(plan, groups, batch, fn(
      shape : Int32,
      mesh_id : Int32,
    ) -> (Float, Float, Float) {
      let bounds = cost_mesh_quiet(shape, mesh_id, resources, meshes).bounds
      (
        (bounds[3] - bounds[0]) * 0.5F,
        (bounds[4] - bounds[1]) * 0.5F,
        (bounds[5] - bounds[2]) * 0.5F,
      )
    })
  }
  // each face looks straight down its axis with a focal of one: a square of the face's size
  let near = @core.CAMERA_NEAR
  let far = @core.CAMERA_FAR
  let projection = [
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    (far + near) / (far - near),
    1.0F,
    0.0F,
    0.0F,
    -2.0F * far * near / (far - near),
    0.0F,
  ]
  let eye = [position.x, position.y, position.z]
  let faces : Array[(CostProjector, CostDepth)] = []
  for face in 0..<PROBE_FACES {
    let (x, y, z) = probe_axis(face)
    let words = multiply(
      projection,
      look_at(eye, [position.x + x, position.y + y, position.z + z], [
        0.0F, 1.0F, 0.0F,
      ]),
    )
    let vp : FixedArray[Float] = FixedArray::make(16, 0.0F)
    for index in 0..<16 {
      vp[index] = words[index]
    }
    faces.push((cost_projector_of(vp, size, size), CostDepth::new(size, size)))
  }
  let share = if stride <= 1 { 1.0F } else { 1.0F / 6.0F }
  CostProbe::{ faces, share, }
}

///|
// one world place through the view-projection, in clip space
fn CostProjector::vertex_world(
  self : CostProjector,
  x : Float,
  y : Float,
  z : Float,
  out : FixedArray[Float],
  at : Int32,
) -> Unit {
  let vp = self.vp
  out[at] = vp[0] * x + vp[4] * y + vp[8] * z + vp[12]
  out[at + 1] = vp[1] * x + vp[5] * y + vp[9] * z + vp[13]
  out[at + 2] = vp[2] * x + vp[6] * y + vp[10] * z + vp[14]
  out[at + 3] = vp[3] * x + vp[7] * y + vp[11] * z + vp[15]
}

///|
fn CostProjector::vertex(
  self : CostProjector,
  model : FixedArray[Float],
  x : Float,
  y : Float,
  z : Float,
  out : FixedArray[Float],
  at : Int32,
) -> Unit {
  self.vertex_world(
    model[0] * x + model[4] * y + model[8] * z + model[12],
    model[1] * x + model[5] * y + model[9] * z + model[13],
    model[2] * x + model[6] * y + model[10] * z + model[14],
    out,
    at,
  )
}

///|
// a clip-space polygon against one plane of the view frustum: plane 3 is the near one (w
// at least COST_NEAR), planes 0 and 1 a side one (sign times the axis at most w). What is
// left is written to dst, and its count returned
fn cost_clip(
  src : FixedArray[Float],
  count : Int32,
  dst : FixedArray[Float],
  plane : Int32,
  sign : Float,
) -> Int32 {
  let mut out = 0
  for index in 0..<count {
    let next = (index + 1) % count
    let here = index * 4
    let there = next * 4
    let fa = if plane == 3 {
      src[here + 3] - COST_NEAR
    } else {
      src[here + 3] - sign * src[here + plane]
    }
    let fb = if plane == 3 {
      src[there + 3] - COST_NEAR
    } else {
      src[there + 3] - sign * src[there + plane]
    }
    let in_a = fa >= 0.0F
    let in_b = fb >= 0.0F
    if in_a {
      for word in 0..<4 {
        dst[out * 4 + word] = src[here + word]
      }
      out += 1
    }
    if in_a != in_b {
      let share = fa / (fa - fb)
      for word in 0..<4 {
        dst[out * 4 + word] = src[here + word] +
          share * (src[there + word] - src[here + word])
      }
      out += 1
    }
  }
  out
}

///|
// the area on screen, in pixels, of a clip-space polygon that lies whole inside the frustum
fn CostProjector::area(
  self : CostProjector,
  poly : FixedArray[Float],
  count : Int32,
) -> Float {
  let width = Float::from_int(self.width)
  let height = Float::from_int(self.height)
  let x0 = (poly[0] / poly[3] * 0.5F + 0.5F) * width
  let y0 = (poly[1] / poly[3] * 0.5F + 0.5F) * height
  let mut total : Float = 0.0F
  for index in 1..<(count - 1) {
    let at = index * 4
    let ahead = at + 4
    let x1 = (poly[at] / poly[at + 3] * 0.5F + 0.5F) * width
    let y1 = (poly[at + 1] / poly[at + 3] * 0.5F + 0.5F) * height
    let x2 = (poly[ahead] / poly[ahead + 3] * 0.5F + 0.5F) * width
    let y2 = (poly[ahead + 1] / poly[ahead + 3] * 0.5F + 0.5F) * height
    total += (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
  }
  cost_min(total.abs() * 0.5F, width * height)
}

///|
// the triangle whose three places are in clip_b against the five planes: what is left, and
// how many places it has (the buffer is one of the projector's two)
fn CostProjector::clip_triangle(
  self : CostProjector,
) -> (FixedArray[Float], Int32) {
  let mut polygon = self.clip_b
  let mut other = self.clip_a
  let mut count = 3
  for plane in 0..<5 {
    let axis = if plane == 0 {
      3
    } else if plane == 1 || plane == 2 {
      0
    } else {
      1
    }
    let sign = if plane == 2 || plane == 4 { -1.0F } else { 1.0F }
    count = cost_clip(polygon, count, other, axis, sign)
    let swap = polygon
    polygon = other
    other = swap
    if count == 0 {
      return (polygon, 0)
    }
  }
  (polygon, count)
}

///|
// the area on screen, in pixels, that a mesh's triangles cover under a matrix, and the part
// of it the depth test leaves: every triangle against the depths the draws before it left,
// which it then stands in. Without depths the two are the same
fn CostProjector::cover(
  self : CostProjector,
  mesh : CostMesh,
  model : FixedArray[Float],
  depth : CostDepth?,
  cover_only~ : Bool = false,
) -> (Float, Float) {
  let bounds = mesh.bounds
  let corners = self.clip_a
  let mut inside = true
  let mut behind = true
  for corner in 0..<8 {
    let x = if (corner & 1) == 1 { bounds[3] } else { bounds[0] }
    let y = if (corner & 2) == 2 { bounds[4] } else { bounds[1] }
    let z = if (corner & 4) == 4 { bounds[5] } else { bounds[2] }
    self.vertex(model, x, y, z, corners, corner * 4)
    let w = corners[corner * 4 + 3]
    if w < COST_NEAR ||
      corners[corner * 4].abs() > w ||
      corners[corner * 4 + 1].abs() > w {
      inside = false
    }
    if w >= COST_NEAR {
      behind = false
    }
  }
  if behind {
    return (0.0F, 0.0F)
  }
  let places = mesh.positions
  let indices = mesh.indices
  let clip = self.clip_b
  let mut total : Float = 0.0F
  let mut seen : Float = 0.0F
  let limit = places.length() - 3
  for triangle in 0..<(indices.length() / 3) {
    let a = indices[triangle * 3] * 3
    let b = indices[triangle * 3 + 1] * 3
    let c = indices[triangle * 3 + 2] * 3
    // an index past the mesh's vertices names no triangle to measure
    if a < 0 || b < 0 || c < 0 || a > limit || b > limit || c > limit {
      continue
    }
    self.vertex(model, places[a], places[a + 1], places[a + 2], clip, 0)
    self.vertex(model, places[b], places[b + 1], places[b + 2], clip, 4)
    self.vertex(model, places[c], places[c + 1], places[c + 2], clip, 8)
    let (polygon, count) = if inside { (clip, 3) } else { self.clip_triangle() }
    if count == 0 {
      continue
    }
    total += self.area(polygon, count)
    if depth is Some(standing) {
      seen += standing.shade(
        polygon,
        count,
        self.width,
        self.height,
        cover_only~,
      )
    }
  }
  if depth is None {
    seen = total
  }
  (total, seen)
}

///|
// a clipped polygon against the depths so far, as the depth test reads it: its area in
// pixels that is shaded, each place being one square of the pitch. A place is read once, by
// the first of the polygon's fan triangles that holds it, and one exactly on an edge belongs
// to one of the two polygons sharing it, so no place is shaded twice for a seam
fn CostDepth::shade(
  self : CostDepth,
  poly : FixedArray[Float],
  count : Int32,
  width : Int32,
  height : Int32,
  cover_only~ : Bool = false,
) -> Float {
  let across = Float::from_int(width)
  let down = Float::from_int(height)
  let places_x = self.places_x
  let places_y = self.places_y
  let places_z = self.places_z
  let mut left = 1.0e30F
  let mut right = -1.0e30F
  let mut low = 1.0e30F
  let mut high = -1.0e30F
  for index in 0..<count {
    let at = index * 4
    let w = poly[at + 3]
    let x = (poly[at] / w * 0.5F + 0.5F) * across
    let y = (poly[at + 1] / w * 0.5F + 0.5F) * down
    places_x[index] = x
    places_y[index] = y
    places_z[index] = poly[at + 2] / w
    left = cost_min(left, x)
    right = cost_max(right, x)
    low = cost_min(low, y)
    high = cost_max(high, y)
  }
  let pitch = Float::from_int(COST_DEPTH_PITCH)
  let columns = self.across
  let rows = self.down
  left = cost_max(left, 0.0F)
  right = cost_min(right, Float::from_int(columns) * pitch)
  low = cost_max(low, 0.0F)
  high = cost_min(high, Float::from_int(rows) * pitch)
  if right <= left || high <= low {
    return 0.0F
  }
  let column = (left / pitch).to_int()
  let edge = ((right - 0.0001F) / pitch).to_int()
  let line = (low / pitch).to_int()
  let rim = ((high - 0.0001F) / pitch).to_int()
  let first_column = if column > 0 { column } else { 0 }
  let last_column = if edge < columns - 1 { edge } else { columns - 1 }
  let first_row = if line > 0 { line } else { 0 }
  let last_row = if rim < rows - 1 { rim } else { rows - 1 }
  if last_column < first_column || last_row < first_row {
    return 0.0F
  }
  let x0 = places_x[0]
  let y0 = places_y[0]
  let z0 = places_z[0]
  let mut places = 0
  for row in first_row..<=last_row {
    let py = (Float::from_int(row) + 0.5F) * pitch
    let base = row * columns
    for column in first_column..<=last_column {
      let px = (Float::from_int(column) + 0.5F) * pitch
      for index in 1..<(count - 1) {
        let ahead = index + 1
        // against the depths, or only against what is covered already: the area a set of
        // triangles covers between them, whatever the order they come in
        let passed = if cover_only {
          self.holds(
            x0,
            y0,
            z0,
            places_x[index],
            places_y[index],
            places_z[index],
            places_x[ahead],
            places_y[ahead],
            places_z[ahead],
            px,
            py,
            base + column,
          )
        } else {
          self.passes(
            x0,
            y0,
            z0,
            places_x[index],
            places_y[index],
            places_z[index],
            places_x[ahead],
            places_y[ahead],
            places_z[ahead],
            px,
            py,
            base + column,
          )
        }
        if passed {
          places += 1
          break
        }
      }
    }
  }
  Float::from_int(places) * pitch * pitch
}

///|
// one screen-space triangle at one place that is covered by nothing yet: it is then marked,
// whatever its depth, so that a box's faces read as the area they cover between them whether
// the eye is outside the box, on its boundary or in it
fn CostDepth::holds(
  self : CostDepth,
  x0 : Float,
  y0 : Float,
  z0 : Float,
  x1 : Float,
  y1 : Float,
  z1 : Float,
  x2 : Float,
  y2 : Float,
  z2 : Float,
  px : Float,
  py : Float,
  at : Int32,
) -> Bool {
  let den = (x2 - x1) * (y0 - y1) - (y2 - y1) * (x0 - x1)
  if den.abs() < 1.0e-12F {
    return false
  }
  let sign = if den > 0.0F { 1.0F } else { -1.0F }
  let w0 = (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)
  let w1 = (x0 - x2) * (py - y2) - (y0 - y2) * (px - x2)
  let w2 = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
  if !(cost_side(w0, sign, x1, y1, x2, y2) &&
    cost_side(w1, sign, x2, y2, x0, y0) &&
    cost_side(w2, sign, x0, y0, x1, y1)) {
    return false
  }
  ignore(z0)
  ignore(z1)
  ignore(z2)
  if self.nearest[at] < 1.0e29F {
    return false
  }
  self.nearest[at] = 0.0F
  true
}

///|
// whether a place is inside a screen-space triangle's edge or exactly on it in the one
// direction that makes an edge belong to a single one of the two triangles sharing it
fn cost_side(
  w : Float,
  sign : Float,
  from_x : Float,
  from_y : Float,
  to_x : Float,
  to_y : Float,
) -> Bool {
  let side = w * sign
  side > 0.0F ||
  (side == 0.0F && (to_x > from_x || (to_x == from_x && to_y > from_y)))
}

///|
// one screen-space triangle at one place: its depth is linear across the screen, so it is
// read right there. A place the triangle is not nearer than is already covered; one it is
// nearer than is shaded, and the triangle stands there from now on
fn CostDepth::passes(
  self : CostDepth,
  x0 : Float,
  y0 : Float,
  z0 : Float,
  x1 : Float,
  y1 : Float,
  z1 : Float,
  x2 : Float,
  y2 : Float,
  z2 : Float,
  px : Float,
  py : Float,
  at : Int32,
) -> Bool {
  let den = (x2 - x1) * (y0 - y1) - (y2 - y1) * (x0 - x1)
  if den.abs() < 1.0e-12F {
    return false
  }
  let sign = if den > 0.0F { 1.0F } else { -1.0F }
  let w0 = (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)
  let w1 = (x0 - x2) * (py - y2) - (y0 - y2) * (px - x2)
  let w2 = (x1 - x0) * (py - y0) - (y1 - y0) * (px - x0)
  if !(cost_side(w0, sign, x1, y1, x2, y2) &&
    cost_side(w1, sign, x2, y2, x0, y0) &&
    cost_side(w2, sign, x0, y0, x1, y1)) {
    return false
  }
  let z = (w0 * z0 + w1 * z1 + w2 * z2) / den
  let standing = self.nearest[at]
  if z < standing {
    if standing < 1.0e29F {
      self.overwritten[at] = true
    }
    self.nearest[at] = z
    true
  } else {
    z <= standing + COST_DEPTH_EPSILON
  }
}

///|
// a box of half-extent one about the origin, to stand for a field's box under a matrix
fn cost_unit_box() -> CostMesh {
  let positions : FixedArray[Float] = FixedArray::make(24, 0.0F)
  let bounds : FixedArray[Float] = FixedArray::make(6, 1.0F)
  for corner in 0..<8 {
    positions[corner * 3] = if (corner & 1) == 1 { 1.0F } else { -1.0F }
    positions[corner * 3 + 1] = if (corner & 2) == 2 { 1.0F } else { -1.0F }
    positions[corner * 3 + 2] = if (corner & 4) == 4 { 1.0F } else { -1.0F }
  }
  for index in 0..<3 {
    bounds[index] = -1.0F
  }
  // three corners a triangle, for the twelve of a box (both windings of its six faces)
  let order = [
    0, 1, 3, 0, 3, 2, 4, 6, 7, 4, 7, 5, 0, 4, 5, 0, 5, 1, 2, 3, 7, 2, 7, 6, 0, 2,
    6, 0, 6, 4, 1, 5, 7, 1, 7, 3,
  ]
  let indices : FixedArray[Int32] = FixedArray::make(36, 0)
  for index in 0..<36 {
    indices[index] = order[index]
  }
  CostMesh::{
    positions,
    indices,
    bounds,
    radius: 1.7320508F,
    triangles: 12.0F,
  }
}

///|
// the area on screen, in pixels, of one particle: a small copy of its mesh standing where
// its matrix puts it and as wide as its longest axis
fn CostProjector::particle(
  self : CostProjector,
  matrices : JsValue,
  base : Int32,
  radius : Float,
) -> (Float, Bool) {
  let read = fn(offset : Int32) -> Float {
    let number : Float = from_js(js_array_get(matrices, base + offset))
    number
  }
  let across = (read(0) * read(0) + read(1) * read(1) + read(2) * read(2)).sqrt()
  let up = (read(4) * read(4) + read(5) * read(5) + read(6) * read(6)).sqrt()
  let deep = (read(8) * read(8) + read(9) * read(9) + read(10) * read(10)).sqrt()
  let reach = cost_max(cost_max(across, up), deep)
  self.vertex_world(read(12), read(13), read(14), self.clip_b, 0)
  let w = self.clip_b[3]
  if w < COST_NEAR {
    return (0.0F, false)
  }
  let width = Float::from_int(self.width)
  let height = Float::from_int(self.height)
  let cx = (self.clip_b[0] / w * 0.5F + 0.5F) * width
  let cy = (self.clip_b[1] / w * 0.5F + 0.5F) * height
  let framed = cx >= 0.0F && cx <= width && cy >= 0.0F && cy <= height
  let rx = radius * reach * self.reach_x / w * width * 0.5F
  let ry = radius * reach * self.reach_y / w * height * 0.5F
  let left = cost_max(cx - rx, 0.0F)
  let right = cost_min(cx + rx, width)
  let low = cost_max(cy - ry, 0.0F)
  let high = cost_min(cy + ry, height)
  let disc = COST_PI * rx * ry
  if right <= left || high <= low {
    return (0.0F, framed)
  }
  (disc * (right - left) / (2.0F * rx) * (high - low) / (2.0F * ry), framed)
}

///|
// more vertices to a mesh than this, and its vertices are the unit its drawing is metered
// in: the calibration's dense planes (eight thousand vertices an instance) and its orbs of a
// thousand and two hundred and eighty triangles (six hundred and forty-two) read alike by the
// vertex and three times apart by the triangle, and its orbs of eighty (forty-two vertices)
// read beside a particle's price almost nothing, like its cubes
const COST_CACHED_VERTICES : Int32 = 256

///|
// whether a draw stands in the opaque batch, is drawn through a discard, and casts a
// shadow: the renderers' own rules
fn cost_flags(draw : JsValue) -> (Bool, Bool, Bool) {
  let mode = js_string(draw, "opacityMode")
  let shell = draw_is_shell(draw)
  let opacity = js_float(draw, "opacity")
  let transmission = js_float(draw, "transmission")
  let blends = mode == "additive" ||
    (mode == "auto" && (opacity < 0.9999F || transmission > 0.0001F || shell))
  let solid = mode != "hidden" && !blends
  let cutout = mode == "cutout"
  let caster = mode != "hidden" &&
    !blends &&
    transmission <= 0.0001F &&
    !(mode != "opaque" && shell)
  (solid, cutout, caster)
}

///|
priv struct CostDraw {
  solid : Bool
  cutout : Bool
  caster : Bool
  transmissive : Bool
  glossy : Bool
  // megapixels on screen, instances included, and the megapixels of them the depth test
  // leaves shaded (a draw through a discard, or a particle's, is all of them)
  screens : Float
  seen : Float
  // megapixels of the key light's shadow map it covers, and of the probe's faces it shades
  // (what they refuse counted at the probe's share)
  shadow : Float
  through : Float
  // thousands of particle instances
  particles : Float
  // the thousands of triangles the triangle unit counts, of a mesh of few vertices
  triangles : Float
  // the thousands of a particle's instances' triangles: the calibration's orbs of eighty and
  // its cubes of twelve are both so many instances, and not the same price
  particle_triangles : Float
  // the thousands of vertex passes of a mesh of many vertices, none for a particle's
  vertices : Float
  // the side of what its triangles cover times their count, in thousands: what a triangle
  // spends on the pixels along its edges, which grow with its perimeter and not its area
  edge : Float
  // the triangles it draws, a particle's with those of its instances
  drawn : Float
  classes : FixedArray[Bool]
  // the same two in the shadow passes, where a draw may keep other blocks of
  // its mesh than in the frame's (clusters.mbt)
  cast_triangles : Float
  cast_vertices : Float
}

///|
fn cost_draw(
  draw : JsValue,
  projector : CostProjector,
  resources : Map[Int32, JsValue],
  meshes : Map[Int32, CostMesh],
  depth : CostDepth,
  shadow : CostProjector,
  shadow_depth : CostDepth,
  probe : CostProbe?,
  group~ : DrawGroup? = None,
) -> CostDraw raise {
  let (solid, cutout, caster) = cost_flags(draw)
  let transmission = js_float(draw, "transmission")
  let mode = js_string(draw, "opacityMode")
  let shape = js_int(draw, "shape")
  let matrices = js_get(draw, "particleMatrices")
  let count = if js_is_null(matrices) || js_is_undefined(matrices) {
    0
  } else {
    js_int(draw, "particleCount")
  }
  let mesh : CostMesh = if shape == @core.SHAPE_MESH {
    let id = js_int(draw, "meshId")
    match meshes.get(id) {
      Some(known) => known
      None =>
        match resources.get(id) {
          Some(resource) => {
            let loaded = cost_mesh_of(resource, COST_RESOURCE_STRIDE)
            meshes.set(id, loaded)
            loaded
          }
          None =>
            raise bridge_error(
              "Cost model: mesh \{id} is not in the installation",
            )
        }
    }
  } else if shape == @core.SHAPE_ORB && count > 0 {
    cost_builtin(COST_PARTICLE_ORB)
  } else {
    cost_builtin(if shape < 0 || shape > 3 { 0 } else { shape })
  }
  let classes : FixedArray[Bool] = FixedArray::make(COST_CLASSES, false)
  classes[COST_TEXTURED] = js_int(draw, "textureId") > 0
  classes[COST_NORMAL] = js_int(draw, "normalTextureId") > 0
  classes[COST_PARALLAX] = js_float(draw, "heightScale") > 0.0F
  classes[COST_EMISSIVE_MAP] = js_int(draw, "emissiveTextureId") > 0
  classes[COST_CLEARCOAT] = js_float(draw, "clearcoat") > 0.0F
  classes[COST_METAL] = js_float(draw, "metallic") >= 0.99F
  classes[COST_ANISOTROPIC] = js_float(draw, "anisotropy") > 0.0F
  classes[COST_TOON] = js_int(draw, "shading") == @core.SHADING_TOON
  let instances = if count > 0 { count } else { 1 }
  let mut cast : Float = 0.0F
  let mut through : Float = 0.0F
  // the share of the mesh's triangles each class of passes draws (clusters.mbt):
  // whole for a particle's, for a group of several draws and for a plan without
  // the words
  let indices = (mesh.triangles * 3.0F).to_int()
  let (view, casting) = match group {
    Some(group) =>
      (
        group_share(group, @core.CLUSTER_VIEW, indices),
        group_share(group, @core.CLUSTER_CAST, indices),
      )
    None => (1.0F, 1.0F)
  }
  // the triangles the triangle units count: a particle's instance is its unit's whole, and
  // its triangles are not counted again
  let whole = if mode == "hidden" {
    0.0F
  } else {
    mesh.triangles * Float::from_int(instances)
  }
  let drawn = whole * view
  let cast_drawn = whole * casting
  let counted = drawn
  // a mesh of many vertices is metered by its vertices, one of few by its triangles
  let many = mesh.positions.length() > 3 * COST_CACHED_VERTICES
  let (triangles, vertices) = if count > 0 {
    (0.0F, 0.0F)
  } else if many {
    (
      0.0F,
      counted / mesh.triangles * Float::from_int(mesh.positions.length() / 3),
    )
  } else {
    (counted, 0.0F)
  }
  let (cast_triangles, cast_vertices) = if count > 0 {
    (0.0F, 0.0F)
  } else if many {
    (
      0.0F,
      cast_drawn / mesh.triangles * Float::from_int(mesh.positions.length() / 3),
    )
  } else {
    (cast_drawn, 0.0F)
  }
  // the share of a particle's instances that stand in the frame: one beside it has its
  // vertices drawn and none of its triangles set up
  let mut held : Float = 0.0F
  let (pixels, seen) = if mode == "hidden" {
    (0.0F, 0.0F)
  } else if count > 0 {
    let mut total : Float = 0.0F
    let mut framed = 0
    for particle in 0..<count {
      let (area, inside) = projector.particle(
        matrices,
        particle * INSTANCE_FLOATS,
        mesh.radius,
      )
      total += area
      if inside {
        framed += 1
      }
    }
    held = Float::from_int(framed) / Float::from_int(count)
    (total, total)
  } else {
    let model = js_get(draw, "model")
    let matrix : FixedArray[Float] = FixedArray::make(16, 0.0F)
    for index in 0..<16 {
      matrix[index] = from_js(js_array_get(model, index))
    }
    // what it covers in the shadow map is read through the light's eye against the casters
    // drawn before it, as the shadow pass's own depth test leaves it, and does not depend on
    // what the frame covers of it
    if caster {
      cast = shadow.cover(mesh, matrix, Some(shadow_depth)).1 / 1000000.0F
    }
    // and what it covers in the probe's faces, each against its own depths
    if probe is Some(scene) {
      if solid {
        for face in scene.faces {
          let (whole, left) = face.0.cover(mesh, matrix, Some(face.1))
          through += left + COST_PROBE_REFUSED * (whole - left)
        }
      }
    }
    // what the frame shades of it is read against what the draws before it left, and stands
    // there for the draws after it
    projector.cover(mesh, matrix, if solid { Some(depth) } else { None })
  }
  CostDraw::{
    solid,
    cutout,
    caster,
    transmissive: transmission > 0.0001F,
    glossy: js_float(draw, "roughness") <= 0.6F,
    triangles,
    screens: pixels / 1000000.0F,
    seen: seen / 1000000.0F,
    shadow: cast,
    through: through / 1000000.0F,
    particles: Float::from_int(count) / 1000.0F,
    vertices,
    particle_triangles: if count > 0 {
      counted * held / 1000.0F
    } else {
      0.0F
    },
    // a particle's instance is its unit's whole here too: the calibration's orbs of eighty
    // triangles read nothing along their edges where its planes of eight thousand vertices
    // read half again
    edge: if count > 0 {
      0.0F
    } else {
      (pixels * drawn).sqrt() / 1000.0F
    },
    drawn,
    classes,
    cast_triangles,
    cast_vertices,
  }
}

///|
priv struct CostFacts {
  width : Int32
  height : Int32
  megapixels : Float
  draws : Array[CostDraw]
  solid_groups : Int32
  alpha_groups : Int32
  caster_groups : Int32
  // and all the thousands of triangles the frame draws, a particle's instances with theirs
  solid_drawn : Float
  // the thousands of triangles a mesh of few vertices draws, in the batch and among the
  // casters, and the thousands of vertex passes a mesh of many vertices takes
  solid_shapes : Float
  alpha_shapes : Float
  caster_shapes : Float
  solid_vertices : Float
  alpha_vertices : Float
  caster_vertices : Float
  particle_triangles : Float
  particle_casters : Float
  // and the thousands on the side of what the triangles cover times their count
  edge : Float
  particles : Float
  // megapixels, and the megapixels of solid cover the depth test leaves shaded, whole and
  // by class (a cutout draw's cover is all of it left)
  solid_screens : Float
  cutout_screens : Float
  // megapixels of the cutout cover the depth test leaves
  cutout_seen : Float
  seen_screens : Float
  caster_screens : Float
  // megapixels the probe's faces shade in a frame of a changed scene
  probe_screens : Float
  // megapixels the draws cover in all, one surface a place (what a depth pre-pass leaves
  // the main pass to shade), and megapixels where a draw's depth was written over another's
  covered_screens : Float
  overwritten_screens : Float
  class_screens : FixedArray[Float]
  class_seen : FixedArray[Float]
  alpha_screens : Float
  soft : Float
  lamps : Int32
  shadow_lamps : Int32
  ao : Float
  bloom : Float
  lens : Float
  ssr : Float
  sky : Float
  stars : Float
  haze : Float
  grading : Bool
  auto_exposure : Bool
  indirect : Bool
  structure : Bool
  energy : Bool
  srgb : Bool
  refractive : Bool
  transmissive : Bool
  glossy : Bool
  antialias : Bool
  refraction : Bool
  ssr_denoise : Bool
  parallax_occlusion : Bool
  hdr : Bool
  volume_resolution : Float
  volume_steps : Float
  probe_stride : Int32
  casting_fields : Int32
  // light steps, octaves, whether it casts a shadow, whether it is noise
  // a field's light steps, octaves, whether it casts a shadow, whether it is noise, the
  // megapixels its march reads, its coverage and its frequency
  // ... and how far a view ray crosses the box: the march's empty skips are capped in world
  // units, so a small box skips more of itself in one go
  fields : Array[(Float, Float, Bool, Bool, Float, Float, Float, Float)]
}

///|
fn cost_facts(
  plan : JsValue,
  manifest : JsValue,
  tier : JsValue,
) -> CostFacts raise {
  let width = js_int(plan, "width")
  let height = js_int(plan, "height")
  let environment = js_get(plan, "environment")
  let levers : JsValue = if js_is_null(tier) || js_is_undefined(tier) {
    to_js(js_object_new())
  } else {
    tier
  }
  let projector = cost_projector(plan, width, height)
  let resources = cost_resources(manifest)
  let meshes : Map[Int32, CostMesh] = Map([])
  let draws : Array[CostDraw] = []
  // in the order the renderers draw: the opaque groups as the plan lists them, the blending
  // ones behind them, each group's draws in turn, so a draw is read against what is drawn
  // before it and not against what the plan merely lists before it
  let depth = CostDepth::new(width, height)
  let shadow = cost_shadow_projector(plan)
  let shadow_depth = CostDepth::new(COST_SHADOW_SIZE, COST_SHADOW_SIZE)
  let groups = ordered_groups(plan, group_draws(plan))
  let indirect = cost_lever(levers, "sceneIndirect", 0.0F) > 0.5F
  let stride = cost_lever(levers, "sceneIndirectStride", 1.0F).to_int()
  let structure = js_get(plan, "spaceTime")
  let has_structure = !js_is_null(structure) && !js_is_undefined(structure)
  let mut batch = 0
  for group in groups {
    if cost_flags(group.first).0 {
      batch += 1
    }
  }
  // the probe is read only where the scene's indirect light is on
  let probe = if indirect {
    let size = probe_face_size(height, structure=has_structure)
    Some(cost_probe(plan, groups, batch, size, stride, resources, meshes))
  } else {
    None
  }
  for group in groups {
    for draw in group_draw_objects(group) {
      draws.push(
        cost_draw(
          draw,
          projector,
          resources,
          meshes,
          depth,
          shadow,
          shadow_depth,
          probe,
          group=Some(group),
        ),
      )
    }
  }
  let mut solid_groups = 0
  let mut alpha_groups = 0
  let mut caster_groups = 0
  let mut refractive = false
  for group in ordered_groups(plan, group_draws(plan)) {
    let (solid, _, caster) = cost_flags(group.first)
    if solid {
      solid_groups += 1
    } else if js_string(group.first, "opacityMode") != "hidden" {
      alpha_groups += 1
      if group_refractive(group) {
        refractive = true
      }
    }
    if caster {
      caster_groups += 1
    }
  }
  let class_screens : FixedArray[Float] = FixedArray::make(COST_CLASSES, 0.0F)
  let class_seen : FixedArray[Float] = FixedArray::make(COST_CLASSES, 0.0F)
  let mut solid_drawn : Float = 0.0F
  let mut solid_shapes : Float = 0.0F
  let mut alpha_shapes : Float = 0.0F
  let mut caster_shapes : Float = 0.0F
  let mut solid_vertices : Float = 0.0F
  let mut alpha_vertices : Float = 0.0F
  let mut caster_vertices : Float = 0.0F
  let mut particle_triangles : Float = 0.0F
  let mut particle_casters : Float = 0.0F
  let mut edge : Float = 0.0F
  let mut particles : Float = 0.0F
  let mut solid_screens : Float = 0.0F
  let mut cutout_screens : Float = 0.0F
  let mut cutout_seen : Float = 0.0F
  let mut seen_screens : Float = 0.0F
  let mut caster_screens : Float = 0.0F
  let mut probe_screens : Float = 0.0F
  let mut alpha_screens : Float = 0.0F
  let mut transmissive = false
  let mut glossy = false
  for draw in draws {
    particles += draw.particles
    if probe is Some(scene) {
      probe_screens += draw.through * scene.share
    }
    if draw.caster {
      caster_shapes += draw.cast_triangles
      caster_vertices += draw.cast_vertices
      particle_casters += draw.particle_triangles
      caster_screens += draw.shadow
    }
    if draw.solid {
      solid_shapes += draw.triangles
      solid_vertices += draw.vertices
      solid_screens += draw.screens
      seen_screens += draw.seen
      // a cutout draw is a class of its own: its colour map is what it decides by, not a
      // second class on top
      if draw.cutout {
        cutout_screens += draw.screens
        cutout_seen += draw.seen
      } else {
        for class in 0..<COST_CLASSES {
          if draw.classes[class] {
            class_screens[class] += draw.screens
            class_seen[class] += draw.seen
          }
        }
      }
    } else {
      alpha_shapes += draw.triangles
      alpha_vertices += draw.vertices
      alpha_screens += draw.screens
    }
    // a cutout is drawn with the opaque batch; the edges are the frame's own pass's
    edge += draw.edge
    particle_triangles += draw.particle_triangles
    if draw.solid {
      solid_drawn += draw.drawn
    }
    transmissive = transmissive || draw.transmissive
    glossy = glossy || draw.glossy
  }
  let scatters = js_get(plan, "scatters")
  let fields : Array[(Float, Float, Bool, Bool, Float, Float, Float, Float)] = []
  let mut casting_fields = 0
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let casts = js_float(field, "castShadow") > 0.0001F
    if casts {
      casting_fields += 1
    }
    let noise = js_string(field, "source") == "noise"
    // a noise field covers the view and is marched at the tier's resolution; an emitter's
    // field is marched whole, but only over the box it is drawn in
    // the box's silhouette on screen: its six faces cover it twice over, front and back
    let centre = js_get(field, "centre")
    let extent = js_get(field, "halfExtent")
    let matrix : FixedArray[Float] = FixedArray::make(16, 0.0F)
    matrix[0] = js_float(extent, "x")
    matrix[5] = js_float(extent, "y")
    matrix[10] = js_float(extent, "z")
    matrix[12] = js_float(centre, "x")
    matrix[13] = js_float(centre, "y")
    matrix[14] = js_float(centre, "z")
    matrix[15] = 1.0F
    // the area the box covers on screen, its faces read between them and not two over: the
    // eye may stand outside it, on its boundary (the calibration's own box) or in it
    let mask = CostDepth::new(projector.width, projector.height)
    let silhouette = projector.cover(
        cost_unit_box(),
        matrix,
        Some(mask),
        cover_only=true,
      ).1 /
      1000000.0F
    // what a view ray through the box's centre crosses, as the march takes it: the whole
    // box when the eye is outside it, the way out when the eye stands in it
    let eye = js_get(js_get(plan, "camera"), "position")
    let hx = js_float(extent, "x")
    let hy = js_float(extent, "y")
    let hz = js_float(extent, "z")
    let dx = js_float(centre, "x") - js_float(eye, "x")
    let dy = js_float(centre, "y") - js_float(eye, "y")
    let dz = js_float(centre, "z") - js_float(eye, "z")
    let reach = (dx * dx + dy * dy + dz * dz).sqrt()
    let (ux, uy, uz) = if reach < 0.000001F {
      (0.0F, 0.0F, -1.0F)
    } else {
      (dx / reach, dy / reach, dz / reach)
    }
    let ox = -dx
    let oy = -dy
    let oz = -dz
    let inside = ox.abs() <= hx && oy.abs() <= hy && oz.abs() <= hz
    let crossing = if inside {
      // the nearest of the three faces the ray leaves by
      let tx = if ux > 0.000001F {
        (hx - ox) / ux
      } else if ux < -0.000001F {
        (-hx - ox) / ux
      } else {
        1.0e9F
      }
      let ty = if uy > 0.000001F {
        (hy - oy) / uy
      } else if uy < -0.000001F {
        (-hy - oy) / uy
      } else {
        1.0e9F
      }
      let tz = if uz > 0.000001F {
        (hz - oz) / uz
      } else if uz < -0.000001F {
        (-hz - oz) / uz
      } else {
        1.0e9F
      }
      cost_min(cost_min(tx, ty), tz)
    } else {
      2.0F * (hx * ux.abs() + hy * uy.abs() + hz * uz.abs())
    }
    // a noise field covers its box at the tier's resolution; an emitter's field is marched
    // whole, but only over the box it is drawn in
    let read = if noise {
      let resolution = cost_lever(levers, "volumeResolution", 1.0F)
      silhouette * resolution * resolution
    } else {
      silhouette
    }
    fields.push(
      (
        js_float(field, "lightSteps"),
        js_float(field, "scatterOctaves"),
        casts,
        noise,
        read,
        js_float(field, "coverage"),
        js_float(field, "frequency"),
        crossing,
      ),
    )
  }
  let lamps = js_array_length(js_get(plan, "lamps"))
  let shadow_lamps = if js_float(environment, "lampShadows") > 0.0001F {
    lamps
  } else {
    0
  }
  let grading = js_float(environment, "gradeSaturation") != 1.0F ||
    js_float(environment, "gradeContrast") != 1.0F ||
    js_float(environment, "gradeVignette") > 0.0F ||
    js_float(environment, "gradeLift") != 0.0F ||
    js_float(environment, "gradeGamma") != 1.0F ||
    js_float(environment, "gradeGain") != 1.0F ||
    js_float(environment, "gradeTone") > 0.0F
  CostFacts::{
    width,
    height,
    megapixels: Float::from_int(width * height) / 1000000.0F,
    draws,
    solid_groups,
    alpha_groups,
    caster_groups,
    solid_drawn: solid_drawn / 1000.0F,
    solid_shapes: solid_shapes / 1000.0F,
    alpha_shapes: alpha_shapes / 1000.0F,
    caster_shapes: caster_shapes / 1000.0F,
    solid_vertices: solid_vertices / 1000.0F,
    alpha_vertices: alpha_vertices / 1000.0F,
    caster_vertices: caster_vertices / 1000.0F,
    particle_triangles,
    particle_casters,
    edge,
    particles,
    solid_screens,
    cutout_screens,
    cutout_seen,
    seen_screens,
    caster_screens,
    probe_screens,
    covered_screens: depth.covered() / 1000000.0F,
    overwritten_screens: depth.overwritten() / 1000000.0F,
    class_screens,
    class_seen,
    alpha_screens,
    soft: js_float(environment, "shadowSoftness") *
    cost_lever(levers, "softShadows", 1.0F),
    lamps,
    shadow_lamps,
    ao: js_float(environment, "aoStrength") * cost_lever(levers, "ao", 1.0F),
    bloom: js_float(environment, "bloomStrength") *
    cost_lever(levers, "bloom", 1.0F),
    lens: js_float(environment, "aperture"),
    ssr: js_float(environment, "ssrStrength") * cost_lever(levers, "ssr", 1.0F),
    sky: js_float(environment, "skyBackground"),
    stars: js_float(environment, "starField"),
    haze: js_float(environment, "haze"),
    grading,
    auto_exposure: js_float(environment, "autoExposure") > 0.0001F,
    indirect,
    structure: has_structure,
    energy: js_string(environment, "brdfModel") == "energy",
    srgb: js_string(environment, "colourSpace") == "srgb",
    refractive,
    transmissive,
    glossy,
    antialias: cost_lever(levers, "antialias", 0.0F) > 0.5F,
    refraction: cost_lever(levers, "refraction", 0.0F) > 0.5F,
    ssr_denoise: cost_lever(levers, "ssrDenoise", 0.0F) > 0.5F,
    parallax_occlusion: cost_lever(levers, "parallaxOcclusion", 0.0F) > 0.5F,
    hdr: cost_lever(levers, "hdr", 1.0F) > 0.5F,
    volume_resolution: cost_lever(levers, "volumeResolution", 1.0F),
    volume_steps: cost_lever(levers, "volumeSteps", 48.0F),
    probe_stride: stride,
    casting_fields,
    fields,
  }
}
