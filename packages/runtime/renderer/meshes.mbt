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
pub fn orb_mesh() -> JsObject {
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
  let faces : Array[Array[Int32]] = [
    [0, 11, 5],
    [0, 5, 1],
    [0, 1, 7],
    [0, 7, 10],
    [0, 10, 11],
    [1, 5, 9],
    [5, 11, 4],
    [11, 10, 2],
    [10, 7, 6],
    [7, 1, 8],
    [3, 9, 4],
    [3, 4, 2],
    [3, 2, 6],
    [3, 6, 8],
    [3, 8, 9],
    [4, 9, 5],
    [2, 4, 11],
    [6, 2, 10],
    [8, 6, 7],
    [9, 8, 1],
  ]
  let vertices : Array[Float] = []
  let indices : Array[UInt32] = []
  for position in raw {
    let length = (position[0] * position[0] +
    position[1] * position[1] +
    position[2] * position[2]).sqrt()
    let x = position[0] / length
    let y = position[1] / length
    let z = position[2] / length
    vertices.push(x)
    vertices.push(y)
    vertices.push(z)
    vertices.push(x)
    vertices.push(y)
    vertices.push(z)
  }
  for face in faces {
    for index in face {
      indices.push(index.reinterpret_as_uint())
    }
  }
  mesh_object(vertices, indices)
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
    let cos_u = Float::from_double(@math.cos(u))
    let sin_u = Float::from_double(@math.sin(u))
    for minor in 0..<minor_segments {
      let v = minor.to_double() * 6.283185307179586 / minor_segments.to_double()
      let cos_v = Float::from_double(@math.cos(v))
      let sin_v = Float::from_double(@math.sin(v))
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
    let x = Float::from_double(@math.cos(angle))
    let z = Float::from_double(@math.sin(angle))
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
    let x = Float::from_double(@math.cos(angle))
    let z = Float::from_double(@math.sin(angle))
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
    let x = Float::from_double(@math.cos(angle))
    let z = Float::from_double(@math.sin(angle))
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
