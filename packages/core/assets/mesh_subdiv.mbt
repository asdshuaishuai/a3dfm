///|
// Catmull-Clark subdivision over the faces a mesh holds: the built-in
// builders store triangles, so their three sides are the faces of the first
// step, and every step turns each n-gon into n quads. The quad count is kept
// beside the mesh (MeshStore.quads) for the topology report and for editing;
// the renderer still reads only the triangulated indices.
pub const MAX_SUBDIVISION_LEVELS : Int32 = 3

///|
pub(all) struct MeshTopology {
  vertices : Int32
  triangles : Int32
  quads : Int32
  edges : Int32
  boundary_edges : Int32
  nonmanifold_edges : Int32
  valence_max : Int32
  valence_sum : Int32
  watertight : Bool
  manifold : Bool
}

///|
fn subdiv_edge_key(a : Int32, b : Int32) -> Int64 {
  let low = if a < b { a } else { b }
  let high = if a < b { b } else { a }
  (low.to_int64() << 32) | high.to_int64()
}

///|
fn subdiv_edge_index(edges : Map[Int64, Int32], a : Int32, b : Int32) -> Int32 {
  match edges.get(subdiv_edge_key(a, b)) {
    Some(index) => index
    None => -1
  }
}

///|
priv struct SubdivMesh {
  px : Array[Float]
  py : Array[Float]
  pz : Array[Float]
  u : Array[Float]
  v : Array[Float]
  faces : Array[Int32]
  sizes : Array[Int32]
}

///|
fn subdiv_zero_floats(count : Int32) -> Array[Float] {
  let values : Array[Float] = []
  for _ in 0..<count {
    values.push(0.0F)
  }
  values
}

///|
fn subdiv_zero_ints(count : Int32) -> Array[Int32] {
  let values : Array[Int32] = []
  for _ in 0..<count {
    values.push(0)
  }
  values
}

///|
fn subdiv_from_triangles(mesh : Mesh) -> SubdivMesh {
  let vertices = mesh.vertices
  let count = vertices.length() / MESH_VERTEX_FLOATS
  let px : Array[Float] = []
  let py : Array[Float] = []
  let pz : Array[Float] = []
  let u : Array[Float] = []
  let v : Array[Float] = []
  for index in 0..<count {
    let base = index * MESH_VERTEX_FLOATS
    px.push(vertices[base])
    py.push(vertices[base + 1])
    pz.push(vertices[base + 2])
    u.push(vertices[base + 6])
    v.push(vertices[base + 7])
  }
  let faces : Array[Int32] = []
  let sizes : Array[Int32] = []
  for index in 0..<(mesh.indices.length() / 3) {
    faces.push(mesh.indices[index * 3].reinterpret_as_int())
    faces.push(mesh.indices[index * 3 + 1].reinterpret_as_int())
    faces.push(mesh.indices[index * 3 + 2].reinterpret_as_int())
    sizes.push(3)
  }
  SubdivMesh::{ px, py, pz, u, v, faces, sizes, }
}

///|
fn subdiv_face_starts(sizes : Array[Int32]) -> Array[Int32] {
  let starts : Array[Int32] = []
  let mut at = 0
  for size in sizes {
    starts.push(at)
    at += size
  }
  starts
}

///|
fn subdiv_step(mesh : SubdivMesh) -> SubdivMesh {
  let vertex_count = mesh.px.length()
  let face_count = mesh.sizes.length()
  let starts = subdiv_face_starts(mesh.sizes)
  let face_px : Array[Float] = []
  let face_py : Array[Float] = []
  let face_pz : Array[Float] = []
  let face_u : Array[Float] = []
  let face_v : Array[Float] = []
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    let mut x = 0.0F
    let mut y = 0.0F
    let mut z = 0.0F
    let mut u = 0.0F
    let mut v = 0.0F
    for corner in 0..<size {
      let vertex = mesh.faces[start + corner]
      x += mesh.px[vertex]
      y += mesh.py[vertex]
      z += mesh.pz[vertex]
      u += mesh.u[vertex]
      v += mesh.v[vertex]
    }
    let divisor = Float::from_int(size)
    face_px.push(x / divisor)
    face_py.push(y / divisor)
    face_pz.push(z / divisor)
    face_u.push(u / divisor)
    face_v.push(v / divisor)
  }
  let edges : Map[Int64, Int32] = Map([])
  let edge_a : Array[Int32] = []
  let edge_b : Array[Int32] = []
  let edge_faces : Array[Int32] = []
  let edge_face0 : Array[Int32] = []
  let edge_face1 : Array[Int32] = []
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 0..<size {
      let a = mesh.faces[start + corner]
      let b = mesh.faces[start + (corner + 1) % size]
      let key = subdiv_edge_key(a, b)
      match edges.get(key) {
        Some(index) => {
          edge_faces[index] += 1
          if edge_faces[index] == 2 {
            edge_face1[index] = face
          }
        }
        None => {
          edges[key] = edge_a.length()
          edge_a.push(a)
          edge_b.push(b)
          edge_faces.push(1)
          edge_face0.push(face)
          edge_face1.push(face)
        }
      }
    }
  }
  let edge_count = edge_a.length()
  let edge_px : Array[Float] = []
  let edge_py : Array[Float] = []
  let edge_pz : Array[Float] = []
  let edge_u : Array[Float] = []
  let edge_v : Array[Float] = []
  for edge in 0..<edge_count {
    let a = edge_a[edge]
    let b = edge_b[edge]
    let count = edge_faces[edge]
    let mx = (mesh.px[a] + mesh.px[b]) * 0.5F
    let my = (mesh.py[a] + mesh.py[b]) * 0.5F
    let mz = (mesh.pz[a] + mesh.pz[b]) * 0.5F
    let mu = (mesh.u[a] + mesh.u[b]) * 0.5F
    let mv = (mesh.v[a] + mesh.v[b]) * 0.5F
    if count == 2 {
      let f0 = edge_face0[edge]
      let f1 = edge_face1[edge]
      edge_px.push((mx * 2.0F + face_px[f0] + face_px[f1]) * 0.25F)
      edge_py.push((my * 2.0F + face_py[f0] + face_py[f1]) * 0.25F)
      edge_pz.push((mz * 2.0F + face_pz[f0] + face_pz[f1]) * 0.25F)
      edge_u.push((mu * 2.0F + face_u[f0] + face_u[f1]) * 0.25F)
      edge_v.push((mv * 2.0F + face_v[f0] + face_v[f1]) * 0.25F)
    } else {
      edge_px.push(mx)
      edge_py.push(my)
      edge_pz.push(mz)
      edge_u.push(mu)
      edge_v.push(mv)
    }
  }
  let face_sum_x : Array[Float] = subdiv_zero_floats(vertex_count)
  let face_sum_y : Array[Float] = subdiv_zero_floats(vertex_count)
  let face_sum_z : Array[Float] = subdiv_zero_floats(vertex_count)
  let face_sum_u : Array[Float] = subdiv_zero_floats(vertex_count)
  let face_sum_v : Array[Float] = subdiv_zero_floats(vertex_count)
  let face_adj : Array[Int32] = subdiv_zero_ints(vertex_count)
  let edge_sum_x : Array[Float] = subdiv_zero_floats(vertex_count)
  let edge_sum_y : Array[Float] = subdiv_zero_floats(vertex_count)
  let edge_sum_z : Array[Float] = subdiv_zero_floats(vertex_count)
  let edge_sum_u : Array[Float] = subdiv_zero_floats(vertex_count)
  let edge_sum_v : Array[Float] = subdiv_zero_floats(vertex_count)
  let edge_adj : Array[Int32] = subdiv_zero_ints(vertex_count)
  let boundary_sum_x : Array[Float] = subdiv_zero_floats(vertex_count)
  let boundary_sum_y : Array[Float] = subdiv_zero_floats(vertex_count)
  let boundary_sum_z : Array[Float] = subdiv_zero_floats(vertex_count)
  let boundary_sum_u : Array[Float] = subdiv_zero_floats(vertex_count)
  let boundary_sum_v : Array[Float] = subdiv_zero_floats(vertex_count)
  let boundary_adj : Array[Int32] = subdiv_zero_ints(vertex_count)
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 0..<size {
      let vertex = mesh.faces[start + corner]
      face_sum_x[vertex] += face_px[face]
      face_sum_y[vertex] += face_py[face]
      face_sum_z[vertex] += face_pz[face]
      face_sum_u[vertex] += face_u[face]
      face_sum_v[vertex] += face_v[face]
      face_adj[vertex] += 1
    }
  }
  for edge in 0..<edge_count {
    let a = edge_a[edge]
    let b = edge_b[edge]
    let mx = (mesh.px[a] + mesh.px[b]) * 0.5F
    let my = (mesh.py[a] + mesh.py[b]) * 0.5F
    let mz = (mesh.pz[a] + mesh.pz[b]) * 0.5F
    let mu = (mesh.u[a] + mesh.u[b]) * 0.5F
    let mv = (mesh.v[a] + mesh.v[b]) * 0.5F
    for vertex in [a, b] {
      edge_sum_x[vertex] += mx
      edge_sum_y[vertex] += my
      edge_sum_z[vertex] += mz
      edge_sum_u[vertex] += mu
      edge_sum_v[vertex] += mv
      edge_adj[vertex] += 1
    }
    if edge_faces[edge] == 1 {
      boundary_sum_x[a] += mesh.px[b]
      boundary_sum_y[a] += mesh.py[b]
      boundary_sum_z[a] += mesh.pz[b]
      boundary_sum_u[a] += mesh.u[b]
      boundary_sum_v[a] += mesh.v[b]
      boundary_adj[a] += 1
      boundary_sum_x[b] += mesh.px[a]
      boundary_sum_y[b] += mesh.py[a]
      boundary_sum_z[b] += mesh.pz[a]
      boundary_sum_u[b] += mesh.u[a]
      boundary_sum_v[b] += mesh.v[a]
      boundary_adj[b] += 1
    }
  }
  let new_px : Array[Float] = []
  let new_py : Array[Float] = []
  let new_pz : Array[Float] = []
  let new_u : Array[Float] = []
  let new_v : Array[Float] = []
  for vertex in 0..<vertex_count {
    let faces = face_adj[vertex]
    let edges = edge_adj[vertex]
    let mut x = mesh.px[vertex]
    let mut y = mesh.py[vertex]
    let mut z = mesh.pz[vertex]
    let mut u = mesh.u[vertex]
    let mut v = mesh.v[vertex]
    if boundary_adj[vertex] == 2 {
      x = (mesh.px[vertex] * 6.0F + boundary_sum_x[vertex]) * 0.125F
      y = (mesh.py[vertex] * 6.0F + boundary_sum_y[vertex]) * 0.125F
      z = (mesh.pz[vertex] * 6.0F + boundary_sum_z[vertex]) * 0.125F
      u = (mesh.u[vertex] * 6.0F + boundary_sum_u[vertex]) * 0.125F
      v = (mesh.v[vertex] * 6.0F + boundary_sum_v[vertex]) * 0.125F
    } else if faces > 0 && edges > 0 {
      let n = Float::from_int(edges)
      let fx = face_sum_x[vertex] / Float::from_int(faces)
      let fy = face_sum_y[vertex] / Float::from_int(faces)
      let fz = face_sum_z[vertex] / Float::from_int(faces)
      let fu = face_sum_u[vertex] / Float::from_int(faces)
      let fv = face_sum_v[vertex] / Float::from_int(faces)
      let rx = edge_sum_x[vertex] / n
      let ry = edge_sum_y[vertex] / n
      let rz = edge_sum_z[vertex] / n
      let ru = edge_sum_u[vertex] / n
      let rv = edge_sum_v[vertex] / n
      let w = (n - 3.0F) / n
      x = (fx + 2.0F * rx) / n + w * mesh.px[vertex]
      y = (fy + 2.0F * ry) / n + w * mesh.py[vertex]
      z = (fz + 2.0F * rz) / n + w * mesh.pz[vertex]
      u = (fu + 2.0F * ru) / n + w * mesh.u[vertex]
      v = (fv + 2.0F * rv) / n + w * mesh.v[vertex]
    }
    new_px.push(x)
    new_py.push(y)
    new_pz.push(z)
    new_u.push(u)
    new_v.push(v)
  }
  for edge in 0..<edge_count {
    new_px.push(edge_px[edge])
    new_py.push(edge_py[edge])
    new_pz.push(edge_pz[edge])
    new_u.push(edge_u[edge])
    new_v.push(edge_v[edge])
  }
  for face in 0..<face_count {
    new_px.push(face_px[face])
    new_py.push(face_py[face])
    new_pz.push(face_pz[face])
    new_u.push(face_u[face])
    new_v.push(face_v[face])
  }
  let new_faces : Array[Int32] = []
  let new_sizes : Array[Int32] = []
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 0..<size {
      let current = mesh.faces[start + corner]
      let next = mesh.faces[start + (corner + 1) % size]
      let previous = mesh.faces[start + (corner + size - 1) % size]
      let edge_next = subdiv_edge_index(edges, current, next)
      let edge_previous = subdiv_edge_index(edges, previous, current)
      new_faces.push(current)
      new_faces.push(vertex_count + edge_next)
      new_faces.push(vertex_count + edge_count + face)
      new_faces.push(vertex_count + edge_previous)
      new_sizes.push(4)
    }
  }
  SubdivMesh::{
    px: new_px,
    py: new_py,
    pz: new_pz,
    u: new_u,
    v: new_v,
    faces: new_faces,
    sizes: new_sizes,
  }
}

///|
fn subdiv_triangulate(
  mesh : SubdivMesh,
) -> (FixedArray[Float], FixedArray[UInt32]) {
  let vertex_count = mesh.px.length()
  let positions : FixedArray[Float] = FixedArray::make(vertex_count * 3, 0.0F)
  for index in 0..<vertex_count {
    positions[index * 3] = mesh.px[index]
    positions[index * 3 + 1] = mesh.py[index]
    positions[index * 3 + 2] = mesh.pz[index]
  }
  let indices : Array[Int32] = []
  let starts = subdiv_face_starts(mesh.sizes)
  for face in 0..<mesh.sizes.length() {
    let start = starts[face]
    let size = mesh.sizes[face]
    let first = mesh.faces[start]
    for corner in 1..<(size - 1) {
      indices.push(first)
      indices.push(mesh.faces[start + corner])
      indices.push(mesh.faces[start + corner + 1])
    }
  }
  let normals : FixedArray[Float] = FixedArray::make(vertex_count * 3, 0.0F)
  for triangle in 0..<(indices.length() / 3) {
    let ia = indices[triangle * 3]
    let ib = indices[triangle * 3 + 1]
    let ic = indices[triangle * 3 + 2]
    let ax = positions[ic * 3] - positions[ia * 3]
    let ay = positions[ic * 3 + 1] - positions[ia * 3 + 1]
    let az = positions[ic * 3 + 2] - positions[ia * 3 + 2]
    let bx = positions[ib * 3] - positions[ia * 3]
    let by = positions[ib * 3 + 1] - positions[ia * 3 + 1]
    let bz = positions[ib * 3 + 2] - positions[ia * 3 + 2]
    let nx = ay * bz - az * by
    let ny = az * bx - ax * bz
    let nz = ax * by - ay * bx
    for vertex in [ia, ib, ic] {
      normals[vertex * 3] += nx
      normals[vertex * 3 + 1] += ny
      normals[vertex * 3 + 2] += nz
    }
  }
  let vertices : FixedArray[Float] = FixedArray::make(
    vertex_count * MESH_VERTEX_FLOATS,
    0.0F,
  )
  for index in 0..<vertex_count {
    let nx = normals[index * 3]
    let ny = normals[index * 3 + 1]
    let nz = normals[index * 3 + 2]
    let length = (nx * nx + ny * ny + nz * nz).sqrt()
    let divisor = if length == 0.0F { 1.0F } else { length }
    let base = index * MESH_VERTEX_FLOATS
    vertices[base] = positions[index * 3]
    vertices[base + 1] = positions[index * 3 + 1]
    vertices[base + 2] = positions[index * 3 + 2]
    vertices[base + 3] = nx / divisor
    vertices[base + 4] = ny / divisor
    vertices[base + 5] = nz / divisor
    vertices[base + 6] = mesh.u[index]
    vertices[base + 7] = mesh.v[index]
  }
  let packed : FixedArray[UInt32] = FixedArray::make(indices.length(), 0U)
  for index in 0..<indices.length() {
    packed[index] = indices[index].reinterpret_as_uint()
  }
  (vertices, packed)
}

///|
pub fn MeshStore::subdivide(
  self : MeshStore,
  id : Int32,
  levels : Int32,
) -> Int32 {
  if levels < 1 || levels > MAX_SUBDIVISION_LEVELS {
    return ERR_INVALID_VALUE
  }
  match self.get(id) {
    None => ERR_NOT_FOUND
    Some(mesh) =>
      if mesh.topology != MESH_TOPOLOGY_TRIANGLES {
        ERR_INVALID_VALUE
      } else {
        let mut current = subdiv_from_triangles(mesh)
        for _ in 0..<levels {
          current = subdiv_step(current)
          if current.px.length() > MAX_MESH_VERTICES ||
            current.faces.length() * 3 > MAX_MESH_INDICES {
            return ERR_CAPACITY
          }
        }
        let (vertices, indices) = subdiv_triangulate(current)
        self.insert(vertices, indices, quads=current.sizes.length())
      }
  }
}

///|
pub fn MeshStore::quads(self : MeshStore, id : Int32) -> Int32 {
  if id < 1 || id > MAX_MESHES {
    0
  } else {
    self.quads[id - 1]
  }
}

///|
pub fn MeshStore::topology(self : MeshStore, id : Int32) -> MeshTopology? {
  match self.get(id) {
    None => None
    Some(mesh) => {
      let vertex_count = mesh.vertices.length() / MESH_VERTEX_FLOATS
      let triangle_count = mesh.indices.length() / 3
      let quad_count = self.quads(id)
      let edges : Map[Int64, Int32] = Map([])
      let valence : Array[Int32] = subdiv_zero_ints(vertex_count)
      for triangle in 0..<triangle_count {
        let a = mesh.indices[triangle * 3].reinterpret_as_int()
        let b = mesh.indices[triangle * 3 + 1].reinterpret_as_int()
        let c = mesh.indices[triangle * 3 + 2].reinterpret_as_int()
        for pair in [(a, b), (b, c), (c, a)] {
          let key = subdiv_edge_key(pair.0, pair.1)
          match edges.get(key) {
            Some(count) => edges[key] = count + 1
            None => edges[key] = 1
          }
        }
      }
      let mut boundary_edges = 0
      let mut nonmanifold_edges = 0
      let mut edge_count = 0
      edges.each(fn(_key, count) -> Unit {
        edge_count += 1
        if count == 1 {
          boundary_edges += 1
        }
        if count > 2 {
          nonmanifold_edges += 1
        }
      })
      edges.each(fn(key, _count) -> Unit {
        let low = (key >> 32).to_int()
        let high = (key & 0xFFFF_FFFFL).to_int()
        valence[low] += 1
        valence[high] += 1
      })
      let mut valence_max = 0
      let mut valence_sum = 0
      for value in valence {
        if value > valence_max {
          valence_max = value
        }
        valence_sum += value
      }
      Some(MeshTopology::{
        vertices: vertex_count,
        triangles: triangle_count,
        quads: quad_count,
        edges: edge_count,
        boundary_edges,
        nonmanifold_edges,
        valence_max,
        valence_sum,
        watertight: boundary_edges == 0 && nonmanifold_edges == 0,
        manifold: nonmanifold_edges == 0,
      })
    }
  }
}
