///|
// a vertex on the GPU: position, normal and uv, then a packed colour, four
// bone indices and four weights
const VERTEX_FLOATS : Int32 = 11

///|
const VERTEX_STRIDE : Int32 = VERTEX_FLOATS * 4

///|
// every bone slot of every palette is four texels in one row of a 512-wide
// texture: 128 slots to a row, 32 rows
const PALETTE_TEXELS_PER_ROW : Int32 = 512

///|
const PALETTE_SLOTS_PER_ROW : Int32 = PALETTE_TEXELS_PER_ROW / 4

///|
fn mesh_vertices(mesh : JsValue, source_stride : Int32) -> JsFloat32Array {
  let value = js_get(mesh, "vertices")
  let source_length = js_array_length(value)
  let vertex_count = source_length / source_stride
  let output = js_f32_array_new(vertex_count * VERTEX_FLOATS)
  for vertex in 0..<vertex_count {
    let source = vertex * source_stride
    let target = vertex * VERTEX_FLOATS
    for component in 0..<6 {
      let number : Float = if js_is_array(value) {
        from_js(js_array_get(value, source + component))
      } else {
        float_get(from_js(value), source + component)
      }
      float_set(output, target + component, number)
    }
    if source_stride >= 8 {
      for component in 0..<2 {
        let number : Float = if js_is_array(value) {
          from_js(js_array_get(value, source + 6 + component))
        } else {
          float_get(from_js(value), source + 6 + component)
        }
        float_set(output, target + 6 + component, number)
      }
    } else {
      let x = float_get(output, target)
      let y = float_get(output, target + 1)
      let z = float_get(output, target + 2)
      let nx = float_get(output, target + 3)
      let ny = float_get(output, target + 4)
      let nz = float_get(output, target + 5)
      let ax = if nx < 0.0F { -nx } else { nx }
      let ay = if ny < 0.0F { -ny } else { ny }
      let az = if nz < 0.0F { -nz } else { nz }
      if ay >= ax && ay >= az {
        float_set(output, target + 6, x * 0.5F + 0.5F)
        float_set(output, target + 7, z * 0.5F + 0.5F)
      } else if ax >= az {
        float_set(output, target + 6, z * 0.5F + 0.5F)
        float_set(output, target + 7, y * 0.5F + 0.5F)
      } else {
        float_set(output, target + 6, x * 0.5F + 0.5F)
        float_set(output, target + 7, y * 0.5F + 0.5F)
      }
    }
  }
  mesh_attributes_into(output, mesh, vertex_count)
  output
}

///|
// the attributes behind the uv of every vertex: its packed colour (opaque
// white without vertex colours) and, on a skinned mesh, its bone indices and
// weights
fn mesh_attributes_into(
  output : JsFloat32Array,
  mesh : JsValue,
  vertex_count : Int32,
) -> Unit {
  let words = f32_words_view(output)
  let colours = js_get(mesh, "colours")
  let has_colours = !js_is_null(colours) &&
    !js_is_undefined(colours) &&
    js_array_length(colours) == vertex_count
  let skin = js_get(mesh, "skin")
  let has_skin = !js_is_null(skin) &&
    !js_is_undefined(skin) &&
    js_array_length(skin) == 2 * vertex_count
  for vertex in 0..<vertex_count {
    let target = vertex * VERTEX_FLOATS
    u32_set(
      words,
      target + 8,
      if has_colours {
        js_u32_at(colours, vertex)
      } else {
        0xFFFFFFFFU
      },
    )
    u32_set(
      words,
      target + 9,
      if has_skin {
        js_u32_at(skin, 2 * vertex)
      } else {
        0U
      },
    )
    u32_set(
      words,
      target + 10,
      if has_skin {
        js_u32_at(skin, 2 * vertex + 1)
      } else {
        0U
      },
    )
  }
}

///|
// how far a mesh's vertices reach from its origin on each axis: the half-extent of the box
// a probe is kept out of
fn mesh_half(vertices : JsFloat32Array) -> (Float, Float, Float) {
  let reach = [0.0F, 0.0F, 0.0F]
  for vertex in 0..<(js_array_length(to_js(vertices)) / VERTEX_FLOATS) {
    for axis in 0..<3 {
      let value = float_get(vertices, vertex * VERTEX_FLOATS + axis)
      let magnitude = if value < 0.0F { -value } else { value }
      if magnitude > reach[axis] {
        reach[axis] = magnitude
      }
    }
  }
  (reach[0], reach[1], reach[2])
}

///|
// whether a mesh uses line topology (lines or line-strip)
fn mesh_is_lines(mesh : JsValue) -> Bool {
  let value = js_get(mesh, "topology")
  if js_is_undefined(value) || js_is_null(value) {
    return false
  }
  let name = js_string(mesh, "topology")
  name == "lines" || name == "line-strip"
}

///|
// expands each line segment (A, B) into a four-vertex, two-triangle ribbon using
// the standard 11-float vertex layout: position = own endpoint, normal = other
// endpoint, uv = (u, sideSign), colour = own vertex colour. B flips its side sign
// because normalize(A - B) reverses the perpendicular relative to normalize(B - A)
fn line_ribbon_geometry(mesh : JsValue) -> (JsFloat32Array, JsUint32Array) {
  let raw_vertices = js_get(mesh, "vertices")
  let raw_indices = js_get(mesh, "indices")
  let index_count = js_array_length(raw_indices)
  let vertex_count = js_array_length(raw_vertices) / 8
  let is_strip = js_string(mesh, "topology") == "line-strip"
  let segments = if is_strip {
    if index_count > 1 {
      index_count - 1
    } else {
      0
    }
  } else {
    index_count / 2
  }
  let output = js_f32_array_new(segments * 4 * VERTEX_FLOATS)
  let words = f32_words_view(output)
  let indices = js_u32_array_new(segments * 6)
  let colours = js_get(mesh, "colours")
  let has_colours = !js_is_null(colours) &&
    !js_is_undefined(colours) &&
    js_array_length(colours) == vertex_count
  let v_at = fn(index : Int32) -> Float {
    if js_is_array(raw_vertices) {
      from_js(js_array_get(raw_vertices, index))
    } else {
      float_get(from_js(raw_vertices), index)
    }
  }
  let i_at = fn(index : Int32) -> Int32 {
    if js_is_array(raw_indices) {
      let value : Int32 = from_js(js_array_get(raw_indices, index))
      value
    } else {
      js_u32_at(raw_indices, index).reinterpret_as_int()
    }
  }
  let write_corner = fn(
    slot : Int32,
    own : Int32,
    other : Int32,
    side : Float,
  ) -> Unit {
    let base = slot * VERTEX_FLOATS
    let own_off = own * 8
    let other_off = other * 8
    float_set(output, base, v_at(own_off))
    float_set(output, base + 1, v_at(own_off + 1))
    float_set(output, base + 2, v_at(own_off + 2))
    float_set(output, base + 3, v_at(other_off))
    float_set(output, base + 4, v_at(other_off + 1))
    float_set(output, base + 5, v_at(other_off + 2))
    float_set(output, base + 6, v_at(own_off + 6))
    float_set(output, base + 7, side)
    u32_set(
      words,
      base + 8,
      if has_colours {
        js_u32_at(colours, own)
      } else {
        0xFFFFFFFFU
      },
    )
    u32_set(words, base + 9, 0U)
    u32_set(words, base + 10, 0U)
  }
  for segment in 0..<segments {
    let ia = if is_strip { i_at(segment) } else { i_at(segment * 2) }
    let ib = if is_strip { i_at(segment + 1) } else { i_at(segment * 2 + 1) }
    let vbase = segment * 4
    write_corner(vbase, ia, ib, -1.0F)
    write_corner(vbase + 1, ia, ib, 1.0F)
    write_corner(vbase + 2, ib, ia, 1.0F)
    write_corner(vbase + 3, ib, ia, -1.0F)
    let ibase = segment * 6
    let vb = vbase.reinterpret_as_uint()
    u32_set(indices, ibase, vb)
    u32_set(indices, ibase + 1, vb + 1U)
    u32_set(indices, ibase + 2, vb + 3U)
    u32_set(indices, ibase + 3, vb)
    u32_set(indices, ibase + 4, vb + 3U)
    u32_set(indices, ibase + 5, vb + 2U)
  }
  (output, indices)
}

///|
// whether a mesh carries vertex colours
fn mesh_coloured(mesh : JsValue) -> Bool {
  let colours = js_get(mesh, "colours")
  !js_is_null(colours) &&
  !js_is_undefined(colours) &&
  js_array_length(colours) > 0
}

///|
// a draw's first palette slot, -1 when it is rigid
fn draw_bone_base(draw : JsValue) -> Int32 {
  js_int(draw, "boneBase")
}

///|
fn mesh_indices(mesh : JsValue) -> JsUint32Array {
  let value = js_get(mesh, "indices")
  if js_is_array(value) {
    let output = js_u32_array_new(js_array_length(value))
    for index in 0..<js_array_length(value) {
      let number : Float = from_js(js_array_get(value, index))
      u32_set(output, index, number.to_int().reinterpret_as_uint())
    }
    output
  } else {
    from_js(value)
  }
}

///|
fn add_face(
  vertices : Array[Float],
  indices : Array[UInt32],
  normal : Array[Float],
  corners : Array[Array[Float]],
) -> Unit {
  let offset = vertices.length() / 6
  for corner in corners {
    vertices.push(corner[0])
    vertices.push(corner[1])
    vertices.push(corner[2])
    vertices.push(normal[0])
    vertices.push(normal[1])
    vertices.push(normal[2])
  }
  indices.push(offset.reinterpret_as_uint())
  indices.push((offset + 1).reinterpret_as_uint())
  indices.push((offset + 2).reinterpret_as_uint())
  indices.push(offset.reinterpret_as_uint())
  indices.push((offset + 2).reinterpret_as_uint())
  indices.push((offset + 3).reinterpret_as_uint())
}

///|
fn cube_mesh() -> JsObject {
  let vertices : Array[Float] = []
  let indices : Array[UInt32] = []
  add_face(vertices, indices, [0.0F, 0.0F, 1.0F], [
    [-1.0F, -1.0F, 1.0F],
    [1.0F, -1.0F, 1.0F],
    [1.0F, 1.0F, 1.0F],
    [-1.0F, 1.0F, 1.0F],
  ])
  add_face(vertices, indices, [0.0F, 0.0F, -1.0F], [
    [1.0F, -1.0F, -1.0F],
    [-1.0F, -1.0F, -1.0F],
    [-1.0F, 1.0F, -1.0F],
    [1.0F, 1.0F, -1.0F],
  ])
  add_face(vertices, indices, [1.0F, 0.0F, 0.0F], [
    [1.0F, -1.0F, 1.0F],
    [1.0F, -1.0F, -1.0F],
    [1.0F, 1.0F, -1.0F],
    [1.0F, 1.0F, 1.0F],
  ])
  add_face(vertices, indices, [-1.0F, 0.0F, 0.0F], [
    [-1.0F, -1.0F, -1.0F],
    [-1.0F, -1.0F, 1.0F],
    [-1.0F, 1.0F, 1.0F],
    [-1.0F, 1.0F, -1.0F],
  ])
  add_face(vertices, indices, [0.0F, 1.0F, 0.0F], [
    [-1.0F, 1.0F, 1.0F],
    [1.0F, 1.0F, 1.0F],
    [1.0F, 1.0F, -1.0F],
    [-1.0F, 1.0F, -1.0F],
  ])
  add_face(vertices, indices, [0.0F, -1.0F, 0.0F], [
    [-1.0F, -1.0F, -1.0F],
    [1.0F, -1.0F, -1.0F],
    [1.0F, -1.0F, 1.0F],
    [-1.0F, -1.0F, 1.0F],
  ])
  mesh_object(vertices, indices)
}

///|
fn icosphere_mesh(subdivisions : Int32) -> JsObject {
  let t = (1.0F + 5.0F.sqrt()) / 2.0F
  let raw : Array[Array[Float]] = [
    [-1.0F, t, 0.0F],
    [1.0F, t, 0.0F],
    [-1.0F, -t, 0.0F],
    [1.0F, -t, 0.0F],
    [0.0F, -1.0F, t],
    [0.0F, 1.0F, t],
    [0.0F, -1.0F, -t],
    [0.0F, 1.0F, -t],
    [t, 0.0F, -1.0F],
    [t, 0.0F, 1.0F],
    [-t, 0.0F, -1.0F],
    [-t, 0.0F, 1.0F],
  ]
  let points : Array[(Float, Float, Float)] = []
  for position in raw {
    let length = (position[0] * position[0] +
    position[1] * position[1] +
    position[2] * position[2]).sqrt()
    points.push(
      (position[0] / length, position[1] / length, position[2] / length),
    )
  }
  let mut faces : Array[(Int32, Int32, Int32)] = [
    (0, 11, 5),
    (0, 5, 1),
    (0, 1, 7),
    (0, 7, 10),
    (0, 10, 11),
    (1, 5, 9),
    (5, 11, 4),
    (11, 10, 2),
    (10, 7, 6),
    (7, 1, 8),
    (3, 9, 4),
    (3, 4, 2),
    (3, 2, 6),
    (3, 6, 8),
    (3, 8, 9),
    (4, 9, 5),
    (2, 4, 11),
    (6, 2, 10),
    (8, 6, 7),
    (9, 8, 1),
  ]
  // midpoint subdivisions of the unit icosahedron: 1 -> 42 vertices / 80 triangles,
  // 3 -> 642 vertices / 1280 triangles, with the six axis poles at exact +-1
  for _ in 0..<subdivisions {
    let midpoints : Map[Int32, Int32] = Map([])
    let midpoint = fn(a : Int32, b : Int32) -> Int32 {
      let low = if a < b { a } else { b }
      let high = if a < b { b } else { a }
      let key = low * 4096 + high
      match midpoints.get(key) {
        Some(index) => index
        None => {
          let (ax, ay, az) = points[low]
          let (bx, by, bz) = points[high]
          let mx = ax + bx
          let my = ay + by
          let mz = az + bz
          let length = (mx * mx + my * my + mz * mz).sqrt()
          let index = points.length()
          points.push((mx / length, my / length, mz / length))
          midpoints.set(key, index)
          index
        }
      }
    }
    let next : Array[(Int32, Int32, Int32)] = []
    for face in faces {
      let (i0, i1, i2) = face
      let m01 = midpoint(i0, i1)
      let m12 = midpoint(i1, i2)
      let m20 = midpoint(i2, i0)
      next.push((i0, m01, m20))
      next.push((i1, m12, m01))
      next.push((i2, m20, m12))
      next.push((m01, m12, m20))
    }
    faces = next
  }
  let vertices : Array[Float] = []
  let indices : Array[UInt32] = []
  for point in points {
    let (x, y, z) = point
    vertices.push(x)
    vertices.push(y)
    vertices.push(z)
    vertices.push(x)
    vertices.push(y)
    vertices.push(z)
  }
  for face in faces {
    let (i0, i1, i2) = face
    indices.push(i0.reinterpret_as_uint())
    indices.push(i1.reinterpret_as_uint())
    indices.push(i2.reinterpret_as_uint())
  }
  mesh_object(vertices, indices)
}

///|
pub fn orb_mesh() -> JsObject {
  icosphere_mesh(3)
}

///|
// a lighter unit sphere (level 1, 80 triangles) for emitter particle instances, which cover
// only a few pixels each and would multiply vertex work sixty-four fold at level 3
fn particle_orb_mesh() -> JsObject {
  icosphere_mesh(1)
}

///|
fn torus_mesh() -> JsObject {
  let major_segments = 32
  let minor_segments = 12
  let major_radius = 0.75F
  let minor_radius = 0.25F
  let vertices : Array[Float] = []
  let indices : Array[UInt32] = []
  for major in 0..<major_segments {
    let u = major.to_double() * 6.283185307179586 / major_segments.to_double()
    let cos_u = Float::from_double(@core.dcos(u))
    let sin_u = Float::from_double(@core.dsin(u))
    for minor in 0..<minor_segments {
      let v = minor.to_double() * 6.283185307179586 / minor_segments.to_double()
      let cos_v = Float::from_double(@core.dcos(v))
      let sin_v = Float::from_double(@core.dsin(v))
      let radius = major_radius + minor_radius * cos_v
      vertices.push(radius * cos_u)
      vertices.push(minor_radius * sin_v)
      vertices.push(radius * sin_u)
      vertices.push(cos_v * cos_u)
      vertices.push(sin_v)
      vertices.push(cos_v * sin_u)
    }
  }
  for major in 0..<major_segments {
    for minor in 0..<minor_segments {
      let next_major = (major + 1) % major_segments
      let next_minor = (minor + 1) % minor_segments
      let a = major * minor_segments + minor
      let b = next_major * minor_segments + minor
      let c = next_major * minor_segments + next_minor
      let d = major * minor_segments + next_minor
      indices.push(a.reinterpret_as_uint())
      indices.push(b.reinterpret_as_uint())
      indices.push(c.reinterpret_as_uint())
      indices.push(a.reinterpret_as_uint())
      indices.push(c.reinterpret_as_uint())
      indices.push(d.reinterpret_as_uint())
    }
  }
  mesh_object(vertices, indices)
}

///|
fn cylinder_mesh() -> JsObject {
  let segments = 32
  let vertices : Array[Float] = []
  let indices : Array[UInt32] = []
  for index in 0..<segments {
    let angle = index.to_double() * 6.283185307179586 / segments.to_double()
    let x = Float::from_double(@core.dcos(angle))
    let z = Float::from_double(@core.dsin(angle))
    vertices.push(x)
    vertices.push(-1.0F)
    vertices.push(z)
    vertices.push(x)
    vertices.push(0.0F)
    vertices.push(z)
    vertices.push(x)
    vertices.push(1.0F)
    vertices.push(z)
    vertices.push(x)
    vertices.push(0.0F)
    vertices.push(z)
  }
  for index in 0..<segments {
    let next = (index + 1) % segments
    let a = index * 2
    let b = next * 2
    indices.push(a.reinterpret_as_uint())
    indices.push((a + 1).reinterpret_as_uint())
    indices.push((b + 1).reinterpret_as_uint())
    indices.push(a.reinterpret_as_uint())
    indices.push((b + 1).reinterpret_as_uint())
    indices.push(b.reinterpret_as_uint())
  }
  let bottom_center = vertices.length() / 6
  vertices.push(0.0F)
  vertices.push(-1.0F)
  vertices.push(0.0F)
  vertices.push(0.0F)
  vertices.push(-1.0F)
  vertices.push(0.0F)
  let bottom_start = vertices.length() / 6
  for index in 0..<segments {
    let angle = index.to_double() * 6.283185307179586 / segments.to_double()
    let x = Float::from_double(@core.dcos(angle))
    let z = Float::from_double(@core.dsin(angle))
    vertices.push(x)
    vertices.push(-1.0F)
    vertices.push(z)
    vertices.push(0.0F)
    vertices.push(-1.0F)
    vertices.push(0.0F)
  }
  let top_center = vertices.length() / 6
  vertices.push(0.0F)
  vertices.push(1.0F)
  vertices.push(0.0F)
  vertices.push(0.0F)
  vertices.push(1.0F)
  vertices.push(0.0F)
  let top_start = vertices.length() / 6
  for index in 0..<segments {
    let angle = index.to_double() * 6.283185307179586 / segments.to_double()
    let x = Float::from_double(@core.dcos(angle))
    let z = Float::from_double(@core.dsin(angle))
    vertices.push(x)
    vertices.push(1.0F)
    vertices.push(z)
    vertices.push(0.0F)
    vertices.push(1.0F)
    vertices.push(0.0F)
  }
  for index in 0..<segments {
    let next = (index + 1) % segments
    indices.push(bottom_center.reinterpret_as_uint())
    indices.push((bottom_start + next).reinterpret_as_uint())
    indices.push((bottom_start + index).reinterpret_as_uint())
    indices.push(top_center.reinterpret_as_uint())
    indices.push((top_start + index).reinterpret_as_uint())
    indices.push((top_start + next).reinterpret_as_uint())
  }
  mesh_object(vertices, indices)
}

///|
fn js_u32_array(values : Array[UInt32]) -> JsUint32Array {
  let output = js_u32_array_new(values.length())
  for index in 0..<values.length() {
    u32_set(output, index, values[index])
  }
  output
}

///|
fn mesh_object(vertices : Array[Float], indices : Array[UInt32]) -> JsObject {
  let mesh = js_object_new()
  js_set(mesh, "vertices", to_js(js_f32_array(vertices)))
  js_set(mesh, "indices", to_js(js_u32_array(indices)))
  mesh
}

///|
pub fn create_meshes() -> JsArray {
  js_array_from([cube_mesh(), orb_mesh(), torus_mesh(), cylinder_mesh()])
}
