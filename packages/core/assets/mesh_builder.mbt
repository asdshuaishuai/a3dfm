///|
pub const MESH_PLANE : Int32 = 1

///|
pub const MESH_BOX : Int32 = 2

///|
pub const MESH_SPHERE : Int32 = 3

///|
pub const MESH_CYLINDER : Int32 = 4

///|
pub const MESH_CAPSULE : Int32 = 5

///|
pub const MESH_TORUS : Int32 = 6

///|
pub const MESH_LATHE : Int32 = 7

///|
pub const MESH_TUBE : Int32 = 8

///|
pub const MESH_EXTRUDE : Int32 = 9

///|
pub const MESH_GRID : Int32 = 10

///|
pub const MESH_MERGE : Int32 = 11

///|
pub const MESH_POLYLINE : Int32 = 15

///|
pub const MESH_LINES : Int32 = 16

///|
pub const MAX_MESH_BUILD_DATA : Int32 = 16_384

///|
pub const MAX_MESH_BUILD_POINTS : Int32 = 256

///|
pub const MESH_BUILD_PARAM_WORDS : Int32 = 16

///|
const HALF_TURN : Float = 3.141592653589793F

///|
const TWO_PI : Float = 6.283185307179586F

///|
const COLLINEAR : Float = 0.0000000001F

///|
const COINCIDENT : Float = 0.000001F

///|
const CREASE_COSINE : Float = 0.8660254F

///|
const MERGE_PART_FLOATS : Int32 = 10

///|
priv struct MeshBuilder {
  positions : Array[Float]
  normals : Array[Float]
  uvs : Array[Float]
  indices : Array[UInt32]
  mut topology : Int32
}

///|
fn mesh_abs(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn mesh_finite(value : Float) -> Bool {
  value - value == 0.0F
}

///|
fn mesh_ratio(value : Int32, total : Int32) -> Float {
  Float::from_int(value) / Float::from_int(total)
}

///|
fn mesh_param(params : FixedArray[Int32], index : Int32) -> Float {
  Float::from_int(params[index]) / 65_536.0F
}

///|
fn mesh_cos(angle : Float) -> Float {
  Float::from_double(@fixed.dcos(angle.to_double()))
}

///|
fn mesh_sin(angle : Float) -> Float {
  Float::from_double(@fixed.dsin(angle.to_double()))
}

///|
// The angle of a column round a whole turn. The column that closes the turn is the one
// that opened it, to the bit: the sine of a whole turn is not zero in floating point, and
// the two copies a builder writes for a seam stood one or two ulps apart — closed by the
// welding tolerance, not by their own bits
fn mesh_round(column : Int32, segments : Int32) -> Float {
  if column == segments {
    0.0F
  } else {
    TWO_PI * mesh_ratio(column, segments)
  }
}

///|
// the sine and the cosine of a polar angle counted ring by ring from one pole to the
// other: exactly nothing and one at the poles, where the sine of a half turn is not zero
// in floating point and a pole stood as a ring of copies
fn mesh_polar(ring : Int32, rings : Int32) -> (Float, Float) {
  if ring == 0 {
    (0.0F, 1.0F)
  } else if ring == rings {
    (0.0F, -1.0F)
  } else {
    let theta = HALF_TURN * mesh_ratio(ring, rings)
    (mesh_sin(theta), mesh_cos(theta))
  }
}

///|
fn mesh_unit(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let length = (x * x + y * y + z * z).sqrt()
  if length < COLLINEAR {
    (0.0F, 0.0F, 0.0F)
  } else {
    (x / length, y / length, z / length)
  }
}

///|
fn mesh_length(x : Float, y : Float, z : Float) -> Float {
  (x * x + y * y + z * z).sqrt()
}

///|
fn[T] reversed(values : Array[T]) -> Array[T] {
  let output : Array[T] = []
  let mut index = values.length() - 1
  while index >= 0 {
    output.push(values[index])
    index -= 1
  }
  output
}

///|
fn valid_segments(value : Int32, minimum : Int32) -> Bool {
  value >= minimum && value <= MAX_MESH_BUILD_POINTS
}

///|
fn valid_flag(value : Int32) -> Bool {
  value == 0 || value == 1
}

///|
fn valid_data(data : FixedArray[Float], item : Int32, minimum : Int32) -> Bool {
  if data.length() % item != 0 ||
    data.length() / item < minimum ||
    data.length() / item > MAX_MESH_BUILD_POINTS {
    return false
  }
  for value in data {
    if !mesh_finite(value) {
      return false
    }
  }
  true
}

///|
fn MeshBuilder::new() -> MeshBuilder {
  MeshBuilder::{
    positions: [],
    normals: [],
    uvs: [],
    indices: [],
    topology: MESH_TOPOLOGY_TRIANGLES,
  }
}

///|
fn MeshBuilder::count(self : MeshBuilder) -> Int32 {
  self.positions.length() / 3
}

///|
fn MeshBuilder::vertex(
  self : MeshBuilder,
  x : Float,
  y : Float,
  z : Float,
  nx : Float,
  ny : Float,
  nz : Float,
  u : Float,
  v : Float,
) -> Int32 {
  self.positions.push(x)
  self.positions.push(y)
  self.positions.push(z)
  self.normals.push(nx)
  self.normals.push(ny)
  self.normals.push(nz)
  self.uvs.push(u)
  self.uvs.push(v)
  self.count() - 1
}

///|
fn MeshBuilder::triangle(
  self : MeshBuilder,
  a : Int32,
  b : Int32,
  c : Int32,
) -> Unit {
  self.indices.push(a.reinterpret_as_uint())
  self.indices.push(b.reinterpret_as_uint())
  self.indices.push(c.reinterpret_as_uint())
}

///|
fn MeshBuilder::quad(
  self : MeshBuilder,
  a : Int32,
  b : Int32,
  c : Int32,
  d : Int32,
) -> Unit {
  self.triangle(a, b, c)
  self.triangle(a, c, d)
}

///|
fn MeshBuilder::same_position(self : MeshBuilder, a : Int32, b : Int32) -> Bool {
  let pa = a * 3
  let pb = b * 3
  mesh_abs(self.positions[pa] - self.positions[pb]) < COINCIDENT &&
  mesh_abs(self.positions[pa + 1] - self.positions[pb + 1]) < COINCIDENT &&
  mesh_abs(self.positions[pa + 2] - self.positions[pb + 2]) < COINCIDENT
}

///|
fn MeshBuilder::grid(
  self : MeshBuilder,
  start : Int32,
  columns : Int32,
  rows : Int32,
  flip : Bool,
) -> Unit {
  let stride = columns + 1
  for row in 0..<rows {
    for column in 0..<columns {
      let a = start + row * stride + column
      let b = a + 1
      let c = a + stride
      let d = c + 1
      if flip {
        self.quad(a, c, d, b)
      } else {
        self.quad(a, b, d, c)
      }
    }
  }
}

///|
fn MeshBuilder::fan(
  self : MeshBuilder,
  center : Int32,
  first : Int32,
  count : Int32,
  reverse : Bool,
) -> Unit {
  for index in 0..<count {
    let a = first + index
    let b = first + (index + 1) % count
    if reverse {
      self.triangle(center, b, a)
    } else {
      self.triangle(center, a, b)
    }
  }
}

///|
fn MeshBuilder::finish(
  self : MeshBuilder,
) -> Result[(FixedArray[Float], FixedArray[UInt32]), Int32] {
  let count = self.count()
  let index_count = self.indices.length()
  if count > MAX_MESH_VERTICES || index_count > MAX_MESH_INDICES {
    return Err(ERR_CAPACITY)
  }
  let min_verts = if self.topology == MESH_TOPOLOGY_TRIANGLES { 3 } else { 2 }
  let min_indices = if self.topology == MESH_TOPOLOGY_TRIANGLES { 3 } else { 2 }
  if count < min_verts || index_count < min_indices {
    return Err(ERR_INVALID_VALUE)
  }
  let vertices = FixedArray::make(count * MESH_VERTEX_FLOATS, 0.0F)
  for index in 0..<count {
    let source = index * 3
    let target = index * MESH_VERTEX_FLOATS
    for component in 0..<3 {
      let position = self.positions[source + component]
      let normal = self.normals[source + component]
      if !mesh_finite(position) || !mesh_finite(normal) {
        return Err(ERR_INVALID_VALUE)
      }
      vertices[target + component] = position
      vertices[target + 3 + component] = normal
    }
    vertices[target + 6] = self.uvs[index * 2]
    vertices[target + 7] = self.uvs[index * 2 + 1]
  }
  let indices : Array[UInt32] = []
  if self.topology == MESH_TOPOLOGY_TRIANGLES {
    for index in 0..<(index_count / 3) {
      let a = self.indices[index * 3].reinterpret_as_int()
      let b = self.indices[index * 3 + 1].reinterpret_as_int()
      let c = self.indices[index * 3 + 2].reinterpret_as_int()
      if self.same_position(a, b) ||
        self.same_position(b, c) ||
        self.same_position(a, c) {
        continue
      }
      indices.push(self.indices[index * 3])
      indices.push(self.indices[index * 3 + 1])
      indices.push(self.indices[index * 3 + 2])
    }
  } else if self.topology == MESH_TOPOLOGY_LINES {
    for index in 0..<(index_count / 2) {
      let a = self.indices[index * 2].reinterpret_as_int()
      let b = self.indices[index * 2 + 1].reinterpret_as_int()
      if self.same_position(a, b) {
        continue
      }
      indices.push(self.indices[index * 2])
      indices.push(self.indices[index * 2 + 1])
    }
  } else {
    for index in 0..<index_count {
      indices.push(self.indices[index])
    }
  }
  if indices.length() < min_indices {
    return Err(ERR_INVALID_VALUE)
  }
  Ok(
    (
      vertices,
      FixedArray::makei(indices.length(), fn(index : Int32) -> UInt32 {
        indices[index]
      }),
    ),
  )
}
