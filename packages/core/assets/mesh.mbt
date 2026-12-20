///|
pub const MAX_MESHES : Int32 = 128

///|
pub const MAX_MESH_VERTICES : Int32 = 60_000

///|
pub const MAX_MESH_INDICES : Int32 = 360_000

///|
pub const MESH_VERTEX_FLOATS : Int32 = 8

///|
pub const MESH_TOPOLOGY_TRIANGLES : Int32 = 0

///|
pub const MESH_TOPOLOGY_LINES : Int32 = 1

///|
pub const MESH_TOPOLOGY_LINE_STRIP : Int32 = 2

///|
pub const MAX_SKIN_BONES : Int32 = 150

///|
// every skinned draw of a frame takes a run of palette slots: this is how many
// draws a frame may carry one for, whatever the entity budget is
pub const MAX_PALETTES : Int32 = 256

///|
// the slots all the palettes of a frame share: one per bone of as many draws
pub const MAX_PALETTE_SLOTS : Int32 = MAX_PALETTES * MAX_SKIN_BONES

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
pub(all) struct Mesh {
  id : Int32
  vertices : FixedArray[Float]
  indices : FixedArray[UInt32]
  hash : UInt64
  geometry : UInt64
  bounds : MeshBounds
  bake : MeshBake?
  colours : FixedArray[Int32]
  bones : FixedArray[Int32]
  skin : FixedArray[Int32]
  topology : Int32
}

///|
pub struct MeshStore {
  meshes : FixedArray[Mesh?]
  // how many of a mesh's faces are quads: zero for the triangle builders, the
  // face count for a Catmull-Clark result. Editing metadata, not a render
  // input; the vertices and indices stay the only geometry the renderer reads
  quads : FixedArray[Int32]
  // four words per uv chart: first face, face count, first vertex, vertex
  // count. Empty for a mesh no unwrap split; part of the mesh content hash.
  charts : FixedArray[FixedArray[Int32]]
  mut count : Int32
  // counts every call that may change what the store holds: a cache keyed on
  // it is stale the moment a new such call forgets to count
  mut changes : Int32
  // the surface of each mesh as it was last read, good for as long as the
  // mesh's geometry is the one it was read from
  surface : FixedArray[TopologyCache?]
  // the tree over each mesh's triangles as it was last walked for a pick, good
  // for as long as the mesh's geometry is the one it was built from
  trees : FixedArray[MeshTree?]
  // the blocks of each mesh a frame culls by (mesh_clusters.mbt), good for as
  // long as the mesh's geometry is the one they were made from
  clusters : FixedArray[MeshClusters?]
  // the blocks the last `cluster_count` found a mesh by: a frame reads them
  // through this, and makes nothing per draw
  mut held : MeshClusters
}

///|
fn mesh_hash_float(hash : UInt64, value : Float) -> UInt64 {
  (hash ^ value.reinterpret_as_uint().to_uint64()) * 10_995_951_162_821UL
}

///|
fn mesh_hash(
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
  topology~ : Int32 = MESH_TOPOLOGY_TRIANGLES,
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
  if topology != MESH_TOPOLOGY_TRIANGLES {
    hash = mesh_mix_u64(hash, topology.reinterpret_as_uint().to_uint64())
  }
  hash
}

///|
// the baked fields and the per-vertex attributes are part of the mesh's content:
// the same geometry baked differently, coloured or skinned is a different resource
fn mesh_full_hash(
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
  bake : MeshBake?,
  colours : FixedArray[Int32],
  bones : FixedArray[Int32],
  skin : FixedArray[Int32],
  topology~ : Int32 = MESH_TOPOLOGY_TRIANGLES,
) -> UInt64 {
  let mut hash = mesh_hash(vertices, indices, topology~)
  match bake {
    None => ()
    Some(baked) => {
      hash = mesh_mix_u64(
        hash,
        baked.channels.reinterpret_as_uint().to_uint64(),
      )
      hash = mesh_mix_u64(hash, baked.rays.reinterpret_as_uint().to_uint64())
      hash = mesh_mix_u64(hash, baked.seed.reinterpret_as_uint().to_uint64())
      hash = mesh_hash_float(hash, baked.max_thickness)
      for value in baked.ao {
        hash = mesh_hash_float(hash, value)
      }
      for value in baked.curvature {
        hash = mesh_hash_float(hash, value)
      }
      for value in baked.thickness {
        hash = mesh_hash_float(hash, value)
      }
    }
  }
  for word in colours {
    hash = mesh_mix_u64(hash, word.reinterpret_as_uint().to_uint64())
  }
  for word in bones {
    hash = mesh_mix_u64(hash, word.reinterpret_as_uint().to_uint64())
  }
  for word in skin {
    hash = mesh_mix_u64(hash, word.reinterpret_as_uint().to_uint64())
  }
  hash
}

///|
fn mesh_charts_hash(hash : UInt64, charts : FixedArray[Int32]) -> UInt64 {
  let mut value = hash
  for word in charts {
    value = mesh_mix_u64(value, word.reinterpret_as_uint().to_uint64())
  }
  value
}

///|
let no_attributes : FixedArray[Int32] = FixedArray::make(0, 0)

///|
fn mesh_mix_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
pub fn MeshStore::new() -> MeshStore {
  MeshStore::{
    meshes: FixedArray::make(MAX_MESHES, None),
    quads: FixedArray::make(MAX_MESHES, 0),
    charts: FixedArray::make(MAX_MESHES, FixedArray::make(0, 0)),
    count: 0,
    changes: 0,
    surface: FixedArray::make(MAX_MESHES, None),
    trees: FixedArray::make(MAX_MESHES, None),
    clusters: FixedArray::make(MAX_MESHES, None),
    held: MeshClusters::none(),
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
  let existing = self.find(vertices, indices, topology=builder.topology)
  if existing > 0 {
    return existing
  }
  self.insert(vertices, indices, topology=builder.topology)
}

///|
fn MeshStore::find(
  self : MeshStore,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
  topology~ : Int32 = MESH_TOPOLOGY_TRIANGLES,
) -> Int32 {
  let hash = mesh_hash(vertices, indices, topology~)
  for slot in self.meshes {
    if slot is None {
      continue
    }
    let mesh = slot.unwrap()
    // the geometry alone: a bake, colours or a skin change the record's own
    // hash, and a rebuilt scene must still find the mesh it dressed before
    if mesh.topology != topology ||
      mesh.geometry != hash ||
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
// NaN and infinities poison bounds and hashes; finite is value - value == 0
fn mesh_vertices_finite(vertices : FixedArray[Float]) -> Bool {
  for value in vertices {
    if value - value != 0.0F {
      return false
    }
  }
  true
}

///|
pub fn MeshStore::insert(
  self : MeshStore,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
  topology~ : Int32 = MESH_TOPOLOGY_TRIANGLES,
  quads~ : Int32 = 0,
) -> Int32 {
  self.changes += 1
  let min_verts = if topology == MESH_TOPOLOGY_TRIANGLES { 3 } else { 2 }
  let min_indices = if topology == MESH_TOPOLOGY_TRIANGLES { 3 } else { 2 }
  let bad_stride = if topology == MESH_TOPOLOGY_TRIANGLES {
    indices.length() % 3 != 0
  } else if topology == MESH_TOPOLOGY_LINES {
    indices.length() % 2 != 0
  } else {
    false
  }
  if vertices.length() < min_verts * MESH_VERTEX_FLOATS ||
    vertices.length() % MESH_VERTEX_FLOATS != 0 ||
    vertices.length() / MESH_VERTEX_FLOATS > MAX_MESH_VERTICES ||
    indices.length() < min_indices ||
    bad_stride ||
    indices.length() > MAX_MESH_INDICES ||
    !mesh_vertices_finite(vertices) {
    return ERR_INVALID_VALUE
  }
  for index in indices {
    if index.reinterpret_as_int() >= vertices.length() / MESH_VERTEX_FLOATS {
      return ERR_INVALID_VALUE
    }
  }
  // the lowest free id, so a released slot is used again before a new one
  let mut id = 0
  for index in 0..<MAX_MESHES {
    if self.meshes[index] is None {
      id = index + 1
      break
    }
  }
  if id == 0 {
    return ERR_CAPACITY
  }
  if id > self.count {
    self.count = id
  }
  self.quads[id - 1] = quads
  let digest = mesh_hash(vertices, indices, topology~)
  self.meshes[id - 1] = Some(Mesh::{
    id,
    vertices,
    indices,
    hash: digest,
    geometry: digest,
    bounds: mesh_bounds(vertices),
    bake: None,
    colours: no_attributes,
    bones: no_attributes,
    skin: no_attributes,
    topology,
  })
  id
}

///|
pub fn MeshStore::update(
  self : MeshStore,
  id : Int32,
  vertices : FixedArray[Float],
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) =>
      if vertices.length() != mesh.vertices.length() ||
        !mesh_vertices_finite(vertices) {
        ERR_INVALID_VALUE
      } else {
        // updated geometry is baked again with the configuration it carried
        let bake = match mesh.bake {
          None => None
          Some(baked) => {
            let moved = Mesh::{
              id,
              vertices,
              indices: mesh.indices,
              hash: 0UL,
              geometry: 0UL,
              bounds: mesh.bounds,
              bake: None,
              colours: no_attributes,
              bones: no_attributes,
              skin: no_attributes,
              topology: mesh.topology,
            }
            Some(
              bake_mesh(
                moved,
                baked.channels,
                baked.rays,
                baked.seed,
                baked.max_thickness,
              ),
            )
          }
        }
        self.meshes[id - 1] = Some(Mesh::{
          id,
          vertices,
          indices: mesh.indices,
          hash: mesh_full_hash(
            vertices,
            mesh.indices,
            bake,
            mesh.colours,
            mesh.bones,
            mesh.skin,
            topology=mesh.topology,
          ),
          geometry: mesh_hash(vertices, mesh.indices, topology=mesh.topology),
          bounds: mesh_bounds(vertices),
          bake,
          colours: mesh.colours,
          bones: mesh.bones,
          skin: mesh.skin,
          topology: mesh.topology,
        })
        self.charts[id - 1] = FixedArray::make(0, 0)
        ERR_NONE
      }
  }
}

///|
// Bakes geometry-derived fields per vertex: ambient occlusion (channel 1),
// curvature (2) and thickness (4); 0 clears them. Rays and seed only matter
// to the occlusion.
pub fn MeshStore::bake(
  self : MeshStore,
  id : Int32,
  channels : Int32,
  rays : Int32,
  seed : Int32,
  max_thickness : Float,
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  if channels < 0 ||
    channels > BAKE_ALL_CHANNELS ||
    rays < 1 ||
    rays > MAX_BAKE_RAYS ||
    seed < 0 ||
    !(max_thickness > 0.0F) ||
    max_thickness > 16.0F {
    return ERR_INVALID_VALUE
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) => {
      if mesh.topology != MESH_TOPOLOGY_TRIANGLES {
        return ERR_INVALID_VALUE
      }
      let bake = if channels == 0 {
        None
      } else {
        Some(bake_mesh(mesh, channels, rays, seed, max_thickness))
      }
      self.meshes[id - 1] = Some(Mesh::{
        ..mesh,
        hash: mesh_charts_hash(
          mesh_full_hash(
            mesh.vertices,
            mesh.indices,
            bake,
            mesh.colours,
            mesh.bones,
            mesh.skin,
            topology=mesh.topology,
          ),
          self.charts[id - 1],
        ),
        bake,
      })
      ERR_NONE
    }
  }
}

///|
// copies a source mesh's baked fields onto a target whose vertices were split:
// map[v] is the source vertex the target vertex v was copied from. The fields,
// their channels and their parameters stay exactly what the source baked, so a
// seam split does not rerun the rays.
pub fn MeshStore::copy_bake(
  self : MeshStore,
  source_id : Int32,
  target_id : Int32,
  map : FixedArray[Int32],
) -> Int32 {
  self.changes += 1
  if source_id < 1 ||
    source_id > MAX_MESHES ||
    target_id < 1 ||
    target_id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  let source = match self.meshes[source_id - 1] {
    Some(mesh) => mesh
    None => return ERR_NOT_FOUND
  }
  let target = match self.meshes[target_id - 1] {
    Some(mesh) => mesh
    None => return ERR_NOT_FOUND
  }
  let baked = match source.bake {
    Some(value) => value
    None => return ERR_NOT_FOUND
  }
  let target_count = target.vertex_count()
  if map.length() != target_count {
    return ERR_INVALID_VALUE
  }
  let source_count = source.vertex_count()
  let ao = FixedArray::make(target_count, 0.0F)
  let curvature = FixedArray::make(target_count, 0.0F)
  let thickness = FixedArray::make(target_count, 0.0F)
  for vertex in 0..<target_count {
    let from = map[vertex]
    if from < 0 || from >= source_count {
      return ERR_INVALID_VALUE
    }
    if baked.ao.length() == source_count {
      ao[vertex] = baked.ao[from]
    }
    if baked.curvature.length() == source_count {
      curvature[vertex] = baked.curvature[from]
    }
    if baked.thickness.length() == source_count {
      thickness[vertex] = baked.thickness[from]
    }
  }
  let copy = MeshBake::{
    channels: baked.channels,
    rays: baked.rays,
    seed: baked.seed,
    max_thickness: baked.max_thickness,
    ao,
    curvature,
    thickness,
  }
  self.meshes[target_id - 1] = Some(Mesh::{
    ..target,
    hash: mesh_charts_hash(
      mesh_full_hash(
        target.vertices,
        target.indices,
        Some(copy),
        target.colours,
        target.bones,
        target.skin,
        topology=target.topology,
      ),
      self.charts[target_id - 1],
    ),
    bake: Some(copy),
  })
  ERR_NONE
}

///|
// per-vertex colour as packed RGBA8 words, one per vertex; none clears them
pub fn MeshStore::set_colours(
  self : MeshStore,
  id : Int32,
  colours : FixedArray[Int32],
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) =>
      if colours.length() != 0 && colours.length() != mesh.vertex_count() {
        ERR_INVALID_VALUE
      } else {
        let stored = if colours.length() == 0 { no_attributes } else { colours }
        self.meshes[id - 1] = Some(Mesh::{
          ..mesh,
          hash: mesh_charts_hash(
            mesh_full_hash(
              mesh.vertices,
              mesh.indices,
              mesh.bake,
              stored,
              mesh.bones,
              mesh.skin,
              topology=mesh.topology,
            ),
            self.charts[id - 1],
          ),
          colours: stored,
        })
        ERR_NONE
      }
  }
}

///|
// copies per-vertex packed colours onto a split target: map[v] is the source
// vertex the target vertex v was copied from.
pub fn MeshStore::copy_colours(
  self : MeshStore,
  source_id : Int32,
  target_id : Int32,
  map : FixedArray[Int32],
) -> Int32 {
  self.changes += 1
  if source_id < 1 ||
    source_id > MAX_MESHES ||
    target_id < 1 ||
    target_id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  let source = match self.meshes[source_id - 1] {
    Some(mesh) => mesh
    None => return ERR_NOT_FOUND
  }
  let target = match self.meshes[target_id - 1] {
    Some(mesh) => mesh
    None => return ERR_NOT_FOUND
  }
  if source.colours.length() == 0 {
    return ERR_NONE
  }
  let source_count = source.vertex_count()
  if source.colours.length() != source_count ||
    map.length() != target.vertex_count() {
    return ERR_INVALID_VALUE
  }
  let colours = FixedArray::make(target.vertex_count(), 0)
  for vertex in 0..<target.vertex_count() {
    let from = map[vertex]
    if from < 0 || from >= source_count {
      return ERR_INVALID_VALUE
    }
    colours[vertex] = source.colours[from]
  }
  self.meshes[target_id - 1] = Some(Mesh::{
    ..target,
    hash: mesh_charts_hash(
      mesh_full_hash(
        target.vertices,
        target.indices,
        target.bake,
        colours,
        target.bones,
        target.skin,
        topology=target.topology,
      ),
      self.charts[target_id - 1],
    ),
    colours,
  })
  ERR_NONE
}

///|
// the uv charts of a mesh, four words each: first face, face count, first
// vertex, vertex count. An empty table means the mesh was not divided into
// charts; the table joins the mesh content hash when it is not empty.
pub fn MeshStore::set_charts(
  self : MeshStore,
  id : Int32,
  charts : FixedArray[Int32],
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) =>
      if charts.length() % 4 != 0 {
        ERR_INVALID_VALUE
      } else {
        let face_count = mesh.indices.length() / 3
        let vertex_count = mesh.vertex_count()
        for index in 0..<(charts.length() / 4) {
          let face = charts[index * 4]
          let faces = charts[index * 4 + 1]
          let vertex = charts[index * 4 + 2]
          let vertices = charts[index * 4 + 3]
          if face < 0 ||
            faces < 0 ||
            face + faces > face_count ||
            vertex < 0 ||
            vertices < 0 ||
            vertex + vertices > vertex_count {
            return ERR_INVALID_VALUE
          }
        }
        self.meshes[id - 1] = Some(Mesh::{
          ..mesh,
          hash: mesh_charts_hash(
            mesh_full_hash(
              mesh.vertices,
              mesh.indices,
              mesh.bake,
              mesh.colours,
              mesh.bones,
              mesh.skin,
              topology=mesh.topology,
            ),
            charts,
          ),
        })
        self.charts[id - 1] = charts
        ERR_NONE
      }
  }
}

///|
pub fn MeshStore::charts(self : MeshStore, id : Int32) -> FixedArray[Int32] {
  if id < 1 || id > MAX_MESHES {
    FixedArray::make(0, 0)
  } else {
    self.charts[id - 1]
  }
}

///|
// a skin: the bone entities in palette order, and two packed words per vertex
// (four bone indices, four weights). Both empty makes the mesh rigid again
pub fn MeshStore::set_skin(
  self : MeshStore,
  id : Int32,
  bones : FixedArray[Int32],
  skin : FixedArray[Int32],
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES {
    return ERR_NOT_FOUND
  }
  match self.meshes[id - 1] {
    None => ERR_NOT_FOUND
    Some(mesh) => {
      let rigid = bones.length() == 0 && skin.length() == 0
      if !rigid {
        if bones.length() < 1 ||
          bones.length() > MAX_SKIN_BONES ||
          skin.length() != 2 * mesh.vertex_count() {
          return ERR_INVALID_VALUE
        }
        for vertex in 0..<mesh.vertex_count() {
          let packed = skin[2 * vertex]
          for corner in 0..<4 {
            if ((packed >> (8 * corner)) & 0xFF) >= bones.length() {
              return ERR_INVALID_VALUE
            }
          }
          let weights = skin[2 * vertex + 1]
          let total = (weights & 0xFF) +
            ((weights >> 8) & 0xFF) +
            ((weights >> 16) & 0xFF) +
            ((weights >> 24) & 0xFF)
          if total == 0 || total > 255 {
            return ERR_INVALID_VALUE
          }
        }
      }
      let stored_bones = if rigid { no_attributes } else { bones }
      let stored_skin = if rigid { no_attributes } else { skin }
      self.meshes[id - 1] = Some(Mesh::{
        ..mesh,
        hash: mesh_charts_hash(
          mesh_full_hash(
            mesh.vertices,
            mesh.indices,
            mesh.bake,
            mesh.colours,
            stored_bones,
            stored_skin,
            topology=mesh.topology,
          ),
          self.charts[id - 1],
        ),
        bones: stored_bones,
        skin: stored_skin,
      })
      ERR_NONE
    }
  }
}

///|
// every skin the store holds is let go and the meshes stay: a skin names the
// entities of a world, and the world a reset leaves has none of them. What is
// dressed by content alone, a bake or the vertex colours, is not touched. How
// many skins went
pub fn MeshStore::clear_skins(self : MeshStore) -> Int32 {
  let mut cleared = 0
  for id in 1..<=self.count {
    match self.meshes[id - 1] {
      Some(mesh) =>
        if mesh.is_skinned() {
          ignore(self.set_skin(id, no_attributes, no_attributes))
          cleared += 1
        }
      None => ()
    }
  }
  cleared
}

///|
pub fn Mesh::bake(self : Mesh) -> MeshBake? {
  self.bake
}

///|
pub fn Mesh::topology(self : Mesh) -> Int32 {
  self.topology
}

///|
pub fn Mesh::is_lines(self : Mesh) -> Bool {
  self.topology != MESH_TOPOLOGY_TRIANGLES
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
// put back a mesh as an earlier revision left it; one the revision created is gone
pub fn MeshStore::restore(self : MeshStore, mesh : Mesh) -> Unit {
  self.changes += 1
  if mesh.id >= 1 && mesh.id <= self.count {
    let clean = Mesh::{
      ..mesh,
      hash: mesh_full_hash(
        mesh.vertices,
        mesh.indices,
        mesh.bake,
        mesh.colours,
        mesh.bones,
        mesh.skin,
        topology=mesh.topology,
      ),
    }
    self.meshes[mesh.id - 1] = Some(clean)
    // the face and chart metadata are not part of a Mesh copy; a restored mesh
    // starts without them rather than inheriting another mesh's metadata
    self.quads[mesh.id - 1] = 0
    self.charts[mesh.id - 1] = FixedArray::make(0, 0)
  }
}

///|
pub fn MeshStore::release(self : MeshStore, id : Int32) -> Int32 {
  self.changes += 1
  if id < 1 || id > self.count || self.meshes[id - 1] is None {
    ERR_NOT_FOUND
  } else {
    self.meshes[id - 1] = None
    self.quads[id - 1] = 0
    self.charts[id - 1] = FixedArray::make(0, 0)
    self.trees[id - 1] = None
    self.clusters[id - 1] = None
    ERR_NONE
  }
}

///|
// empty a slot whatever it holds: what a rolled-back revision put into a hole
pub fn MeshStore::forget(self : MeshStore, id : Int32) -> Unit {
  self.changes += 1
  if id >= 1 && id <= MAX_MESHES {
    self.meshes[id - 1] = None
    self.quads[id - 1] = 0
    self.charts[id - 1] = FixedArray::make(0, 0)
    self.trees[id - 1] = None
    self.clusters[id - 1] = None
  }
}

///|
// the meshes the store holds, a released slot not counted
pub fn MeshStore::live(self : MeshStore) -> Int32 {
  let mut total = 0
  for slot in self.meshes {
    if slot is Some(_) {
      total += 1
    }
  }
  total
}

///|
pub fn MeshStore::count(self : MeshStore) -> Int32 {
  self.count
}

///|
pub fn MeshStore::changes(self : MeshStore) -> Int32 {
  self.changes
}

///|
pub fn MeshStore::truncate(self : MeshStore, keep_count : Int32) -> Unit {
  self.changes += 1
  let target = if keep_count < 0 {
    0
  } else if keep_count > self.count {
    self.count
  } else {
    keep_count
  }
  for index in target..<self.count {
    self.meshes[index] = None
    self.quads[index] = 0
    self.charts[index] = FixedArray::make(0, 0)
    self.trees[index] = None
    self.clusters[index] = None
  }
  self.count = target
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
pub fn Mesh::colours(self : Mesh) -> FixedArray[Int32] {
  self.colours
}

///|
pub fn Mesh::bones(self : Mesh) -> FixedArray[Int32] {
  self.bones
}

///|
pub fn Mesh::skin(self : Mesh) -> FixedArray[Int32] {
  self.skin
}

///|
pub fn Mesh::is_skinned(self : Mesh) -> Bool {
  self.bones.length() > 0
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
