///|
pub const MAX_MESHES : Int32 = 64

///|
pub const MAX_MESH_VERTICES : Int32 = 4_096

///|
pub const MAX_MESH_INDICES : Int32 = 12_288

///|
pub const MESH_VERTEX_FLOATS : Int32 = 8

///|
pub struct MeshBounds {
  min_x : Float
  min_y : Float
  min_z : Float
  max_x : Float
  max_y : Float
  max_z : Float
}

///|
pub struct Mesh {
  id : Int32
  vertices : FixedArray[Float]
  indices : FixedArray[UInt32]
  hash : UInt64
  bounds : MeshBounds
}

///|
pub struct MeshStore {
  meshes : FixedArray[Mesh?]
  mut next_id : Int32
  mut count : Int32
}

///|
fn mesh_hash_float(hash : UInt64, value : Float) -> UInt64 {
  (hash ^ value.reinterpret_as_uint().to_uint64()) * 10_995_951_162_821UL
}

///|
fn mesh_hash(
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  hash = mesh_hash_float(hash, Float::from_int(vertices.length()))
  for value in vertices {
    hash = mesh_hash_float(hash, value)
  }
  hash = mesh_hash_float(hash, Float::from_int(indices.length()))
  for value in indices {
    hash = mesh_mix_u64(hash, value.to_uint64())
  }
  hash
}

///|
fn mesh_mix_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
pub fn MeshStore::new() -> MeshStore {
  MeshStore::{
    meshes: FixedArray::make(MAX_MESHES, None),
    next_id: 1,
    count: 0,
  }
}

///|
pub fn MeshStore::upload(
  self : MeshStore,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
) -> Int32 {
  self.insert(vertices, indices)
}

///|
pub fn MeshStore::build(
  self : MeshStore,
  kind : Int32,
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Int32 {
  if params.length() != MESH_BUILD_PARAM_WORDS ||
    data.length() > MAX_MESH_BUILD_DATA {
    return ERR_INVALID_VALUE
  }
  let builder = match build_mesh(self, kind, params, data) {
    Ok(builder) => builder
    Err(code) => return code
  }
  let (vertices, indices) = match builder.finish() {
    Ok(built) => built
    Err(code) => return code
  }
  let existing = self.find(vertices, indices)
  if existing > 0 {
    return existing
  }
  self.insert(vertices, indices)
}

///|
fn MeshStore::find(
  self : MeshStore,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
) -> Int32 {
  let hash = mesh_hash(vertices, indices)
  for slot in self.meshes {
    if slot is None {
      continue
    }
    let mesh = slot.unwrap()
    if mesh.hash != hash ||
      mesh.vertices.length() != vertices.length() ||
      mesh.indices.length() != indices.length() {
      continue
    }
    let mut same = true
    for index in 0..<vertices.length() {
      if mesh.vertices[index] != vertices[index] {
        same = false
        break
      }
    }
    for index in 0..<indices.length() {
      if !same {
        break
      }
      if mesh.indices[index] != indices[index] {
        same = false
      }
    }
    if same {
      return mesh.id
    }
  }
  0
}

///|
fn mesh_bounds(vertices : FixedArray[Float]) -> MeshBounds {
  let mut min_x = vertices[0]
  let mut min_y = vertices[1]
  let mut min_z = vertices[2]
  let mut max_x = vertices[0]
  let mut max_y = vertices[1]
  let mut max_z = vertices[2]
  for index in 1..<(vertices.length() / MESH_VERTEX_FLOATS) {
    let base = index * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    if x < min_x {
      min_x = x
    }
    if y < min_y {
      min_y = y
    }
    if z < min_z {
      min_z = z
    }
    if x > max_x {
      max_x = x
    }
    if y > max_y {
      max_y = y
    }
    if z > max_z {
      max_z = z
    }
  }
  MeshBounds::{ min_x, min_y, min_z, max_x, max_y, max_z, }
}

///|
pub fn MeshStore::insert(
  self : MeshStore,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
) -> Int32 {
  if vertices.length() < 3 * MESH_VERTEX_FLOATS ||
    vertices.length() % MESH_VERTEX_FLOATS != 0 ||
    vertices.length() / MESH_VERTEX_FLOATS > MAX_MESH_VERTICES ||
    indices.length() < 3 ||
    indices.length() % 3 != 0 ||
    indices.length() > MAX_MESH_INDICES {
    return ERR_INVALID_VALUE
  }
  for index in indices {
    if index.reinterpret_as_int() >= vertices.length() / MESH_VERTEX_FLOATS {
      return ERR_INVALID_VALUE
    }
  }
  if self.count >= MAX_MESHES {
    return ERR_CAPACITY
  }
  let id = self.next_id
  self.next_id += 1
  self.meshes[id - 1] = Some(Mesh::{
    id,
    vertices,
    indices,
    hash: mesh_hash(vertices, indices),
    bounds: mesh_bounds(vertices),
  })
  self.count += 1
  id
}

///|
pub fn MeshStore::update(
  self : MeshStore,
  id : Int32,
  vertices : FixedArray[Float],
) -> Int32 {
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) =>
      if vertices.length() != mesh.vertices.length() {
        ERR_INVALID_VALUE
      } else {
        self.meshes[id - 1] = Some(Mesh::{
          id,
          vertices,
          indices: mesh.indices,
          hash: mesh_hash(vertices, mesh.indices),
          bounds: mesh_bounds(vertices),
        })
        ERR_NONE
      }
  }
}

///|
pub fn MeshStore::get(self : MeshStore, id : Int32) -> Mesh? {
  if id < 1 || id > MAX_MESHES {
    None
  } else {
    self.meshes[id - 1]
  }
}

///|
pub fn MeshStore::count(self : MeshStore) -> Int32 {
  self.count
}

///|
pub fn Mesh::vertex_count(self : Mesh) -> Int32 {
  self.vertices.length() / MESH_VERTEX_FLOATS
}

///|
pub fn Mesh::index_count(self : Mesh) -> Int32 {
  self.indices.length()
}

///|
pub fn Mesh::parameter_hash(self : Mesh) -> UInt64 {
  self.hash
}

///|
pub fn Mesh::bounds(self : Mesh) -> MeshBounds {
  self.bounds
}

///|
test "mesh upload assigns stable deterministic identities" {
  let store = MeshStore::new()
  let vertices = (
    [
      0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F,
      1.0F, 1.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 1.0F,
    ] : FixedArray[Float])
  let indices = ([0U, 1U, 2U] : FixedArray[UInt32])
  let first = store.upload(vertices, indices)
  let second = store.upload(vertices, indices)
  assert_eq(first, 1)
  assert_eq(second, 2)
  assert_eq(store.count(), 2)
  let first_mesh = match store.get(first) {
    Some(mesh) => mesh
    None => abort("missing first mesh")
  }
  let second_mesh = match store.get(second) {
    Some(mesh) => mesh
    None => abort("missing second mesh")
  }
  assert_eq(first_mesh.parameter_hash(), second_mesh.parameter_hash())
}

///|
test "mesh upload validates topology and bounds" {
  let store = MeshStore::new()
  let vertices = FixedArray::make(MESH_VERTEX_FLOATS * 3, 0.0F)
  assert_eq(
    store.upload(vertices, ([0U, 1U, 3U] : FixedArray[UInt32])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.upload(vertices, ([0U, 1U] : FixedArray[UInt32])),
    ERR_INVALID_VALUE,
  )
  assert_eq(store.count(), 0)
}
