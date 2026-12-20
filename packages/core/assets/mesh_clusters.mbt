///|
// a block is this many indices of a mesh's index buffer, in the order the buffer
// holds them: 512 triangles, about the triangles a draw call is worth on the
// hardware the frame time is read on
pub const CLUSTER_INDICES : Int32 = 1536

///|
// The blocks of a mesh: its index buffer cut into runs of CLUSTER_INDICES
// indices, in the order the buffer holds them, each with the sphere that holds
// the places its indices name. A draw covers a block by an index range alone, so
// no vertex moves and no triangle changes its place in the order: what a frame
// leaves out is whole blocks no pass of a class can show, and what it draws is
// the draw it always made without them. The spheres are the mesh's own frame,
// and a frame takes them into its own by the draw's matrix. Made the first
// time a frame asks a mesh for them and the frame before asked by the same
// geometry — a mesh that moves with every frame (updateMesh: a water surface, a
// cloth) is never read by blocks, and never pays to be —, kept while the
// geometry is the one they were made from, and taken again for another that
// stands still as long; none for a mesh that draws lines — a strip cut in two
// loses the segment that joins its parts —, is skinned, its places being a
// palette's, or holds less than two blocks
pub struct MeshClusters {
  // the geometry the spheres were made from, 0 while none were
  geometry : UInt64
  // the geometry the frame before asked this mesh by
  seen : UInt64
  blocks : Int32
  // four floats a block: the centre of the box that holds its vertices, and the box's half-diagonal
  spheres : FixedArray[Float]
  // the smallest radius of them and how far the farthest of their centres
  // stands from the mesh's origin: together they say how far past a side
  // through the origin a block can lie at all
  least : Float
  span : Float
}

///|
// no blocks: what a store holds before a frame asked any mesh
fn MeshClusters::none() -> MeshClusters {
  MeshClusters::{
    geometry: 0UL,
    seen: 0UL,
    blocks: 0,
    spheres: FixedArray::make(0, 0.0F),
    least: 0.0F,
    span: 0.0F,
  }
}

///|
// the sphere of one block: grown over the places its indices name
fn cluster_block(
  mesh : Mesh,
  first : Int32,
  past : Int32,
  spheres : FixedArray[Float],
  at : Int32,
) -> Unit {
  let mut low_x = 1.0e30F
  let mut low_y = 1.0e30F
  let mut low_z = 1.0e30F
  let mut high_x = -1.0e30F
  let mut high_y = -1.0e30F
  let mut high_z = -1.0e30F
  for index in first..<past {
    let base = mesh.indices[index].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let x = mesh.vertices[base]
    let y = mesh.vertices[base + 1]
    let z = mesh.vertices[base + 2]
    if x < low_x {
      low_x = x
    }
    if x > high_x {
      high_x = x
    }
    if y < low_y {
      low_y = y
    }
    if y > high_y {
      high_y = y
    }
    if z < low_z {
      low_z = z
    }
    if z > high_z {
      high_z = z
    }
  }
  let span_x = high_x - low_x
  let span_y = high_y - low_y
  let span_z = high_z - low_z
  spheres[at] = (low_x + high_x) * 0.5F
  spheres[at + 1] = (low_y + high_y) * 0.5F
  spheres[at + 2] = (low_z + high_z) * 0.5F
  spheres[at + 3] = (span_x * span_x + span_y * span_y + span_z * span_z).sqrt() *
    0.5F
}

///|
// the blocks of a mesh
fn mesh_clusters(mesh : Mesh) -> MeshClusters {
  let indices = mesh.index_count()
  let blocks = (indices + CLUSTER_INDICES - 1) / CLUSTER_INDICES
  let spheres = FixedArray::make(blocks * 4, 0.0F)
  let mut least = 1.0e30F
  let mut span = 0.0F
  for block in 0..<blocks {
    let first = block * CLUSTER_INDICES
    let past = if first + CLUSTER_INDICES < indices {
      first + CLUSTER_INDICES
    } else {
      indices
    }
    cluster_block(mesh, first, past, spheres, block * 4)
    let radius = spheres[block * 4 + 3]
    if radius < least {
      least = radius
    }
    let cx = spheres[block * 4]
    let cy = spheres[block * 4 + 1]
    let cz = spheres[block * 4 + 2]
    let off = (cx * cx + cy * cy + cz * cz).sqrt()
    if off > span {
      span = off
    }
  }
  MeshClusters::{
    geometry: mesh.geometry,
    seen: mesh.geometry,
    blocks,
    spheres,
    least,
    span,
  }
}

///|
// The blocks of a mesh for a frame to cull by: true and `held` is them; false
// for a mesh that is gone, draws lines, is skinned or holds less than two
// blocks; kept while its geometry is the same; taken again when the geometry
// is the one the frame before asked by; and false on a frame that meets a
// geometry for the first time, so that a mesh updated every frame costs
// nothing here
fn MeshStore::cluster_take(self : MeshStore, id : Int32) -> Bool {
  let mesh = match self.get(id) {
    Some(mesh) => mesh
    None => return false
  }
  let indices = mesh.index_count()
  if mesh.is_lines() ||
    mesh.is_skinned() ||
    indices <= CLUSTER_INDICES ||
    indices % 3 != 0 {
    return false
  }
  let cached = self.clusters[id - 1]
  if cached is Some(held) && held.geometry == mesh.geometry {
    self.held = held
    return true
  }
  if cached is None || cached.unwrap().seen != mesh.geometry {
    // a geometry met for the first time is only noted
    self.clusters[id - 1] = Some(MeshClusters::{
      geometry: 0UL,
      seen: mesh.geometry,
      blocks: 0,
      spheres: FixedArray::make(0, 0.0F),
      least: 0.0F,
      span: 0.0F,
    })
    return false
  }
  let made = mesh_clusters(mesh)
  self.clusters[id - 1] = Some(made)
  self.held = made
  true
}

///|
// the same, as a frame reads it without making a thing per draw: how many
// blocks it reads the mesh by, none for a mesh it reads whole
pub fn MeshStore::cluster_count(self : MeshStore, id : Int32) -> Int32 {
  if self.cluster_take(id) {
    self.held.blocks
  } else {
    0
  }
}

///|
// the spheres of the blocks `cluster_count` last found a mesh by, four floats
// a block in the mesh's own frame; of no mesh, none
pub fn MeshStore::cluster_spheres(self : MeshStore) -> FixedArray[Float] {
  self.held.spheres
}

///|
// the smallest radius of those blocks
pub fn MeshStore::cluster_least(self : MeshStore) -> Float {
  self.held.least
}

///|
// how far the farthest of their centres stands from the mesh's origin
pub fn MeshStore::cluster_span(self : MeshStore) -> Float {
  self.held.span
}

///|
// the blocks of a mesh, or none, as a tool reads them (the frame reads
// `cluster_count`, which makes nothing per draw)
pub fn MeshStore::clusters(self : MeshStore, id : Int32) -> MeshClusters? {
  if self.cluster_take(id) {
    Some(self.held)
  } else {
    None
  }
}

///|
pub fn MeshClusters::spheres(self : MeshClusters) -> FixedArray[Float] {
  self.spheres
}

///|
pub fn MeshClusters::blocks(self : MeshClusters) -> Int32 {
  self.blocks
}

///|
pub fn MeshClusters::least(self : MeshClusters) -> Float {
  self.least
}

///|
pub fn MeshClusters::span(self : MeshClusters) -> Float {
  self.span
}

///|
// how many triangles a block of a mesh with `indices` indices holds
pub fn cluster_block_triangles(indices : Int32, block : Int32) -> Int32 {
  let first = block * CLUSTER_INDICES
  if first + CLUSTER_INDICES < indices {
    CLUSTER_INDICES / 3
  } else {
    (indices - first) / 3
  }
}
