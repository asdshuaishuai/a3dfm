///|
// Catmull-Clark subdivision over the faces a mesh holds: the built-in
// builders store triangles, so their three sides are the faces of the first
// step, and every step turns each n-gon into n quads. A builder writes one
// vertex more than once where its uv layout or its normals need a seam (a
// sphere's meridian and poles, a box's edges), so the surface is welded by
// position first: the copies are one vertex of the surface and each keeps its
// own texture coordinates, which leaves the seam in uv and takes the crease
// out of the surface. The quad count is kept beside the mesh (MeshStore.quads)
// for the topology report and for editing; the renderer still reads only the
// triangulated indices.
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
fn subdiv_pair_key(a : Int32, b : Int32) -> Int64 {
  (a.to_int64() << 32) | b.to_int64()
}

///|
priv struct SubdivMesh {
  px : Array[Float]
  py : Array[Float]
  pz : Array[Float]
  u : Array[Float]
  v : Array[Float]
  points : Array[Int32]
  corners : Array[Int32]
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
// One vertex of a surface per place. The copies a builder writes for a seam or
// a pole differ by the rounding of their trigonometric functions, far under a
// hundred-thousandth of the mesh's largest extent (and never by more than a
// few steps of the number format, which is the floor), and two vertices a model
// keeps apart are further apart than that. A class is represented by the first
// vertex that made it, so a vertex joins the class whose representative is
// within the tolerance of it.
fn mesh_weld_cell(value : Float, low : Float, width : Float) -> Int32 {
  ((value - low) / width).floor().to_int()
}

///|
fn mesh_weld_key(x : Int32, y : Int32, z : Int32) -> Int64 {
  ((x.to_int64() & 0x1F_FFFFL) << 42) |
  ((y.to_int64() & 0x1F_FFFFL) << 21) |
  (z.to_int64() & 0x1F_FFFFL)
}

///|
// A cell is twice the tolerance wide, so the tolerance around a vertex touches
// two cells on each axis: eight to look in, in a fixed order.
fn mesh_weld_find(
  cells : Map[Int64, Array[Int32]],
  x0 : Int32,
  x1 : Int32,
  y0 : Int32,
  y1 : Int32,
  z0 : Int32,
  z1 : Int32,
  x : Float,
  y : Float,
  z : Float,
  limit : Float,
  vertices : FixedArray[Float],
  weld : Array[Int32],
) -> Int32 {
  for cx in x0..<=x1 {
    for cy in y0..<=y1 {
      for cz in z0..<=z1 {
        match cells.get(mesh_weld_key(cx, cy, cz)) {
          Some(list) =>
            for index in 0..<list.length() {
              let base = list[index] * MESH_VERTEX_FLOATS
              let ex = vertices[base] - x
              let ey = vertices[base + 1] - y
              let ez = vertices[base + 2] - z
              if ex * ex + ey * ey + ez * ez <= limit {
                return weld[list[index]]
              }
            }
          None => ()
        }
      }
    }
  }
  -1
}

///|
fn mesh_weld(
  vertices : FixedArray[Float],
  count : Int32,
) -> (Array[Int32], Int32) {
  let weld : Array[Int32] = []
  if count == 0 {
    return (weld, 0)
  }
  let mut low_x = vertices[0]
  let mut low_y = vertices[1]
  let mut low_z = vertices[2]
  let mut high_x = low_x
  let mut high_y = low_y
  let mut high_z = low_z
  for index in 1..<count {
    let base = index * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    if x < low_x {
      low_x = x
    }
    if y < low_y {
      low_y = y
    }
    if z < low_z {
      low_z = z
    }
    if x > high_x {
      high_x = x
    }
    if y > high_y {
      high_y = y
    }
    if z > high_z {
      high_z = z
    }
  }
  let mut extent = high_x - low_x
  if high_y - low_y > extent {
    extent = high_y - low_y
  }
  if high_z - low_z > extent {
    extent = high_z - low_z
  }
  // a small mesh far from the origin is still welded where its copies differ
  // by no more than the format can represent
  let mut reach = mesh_abs(low_x)
  if mesh_abs(high_x) > reach {
    reach = mesh_abs(high_x)
  }
  if mesh_abs(low_y) > reach {
    reach = mesh_abs(low_y)
  }
  if mesh_abs(high_y) > reach {
    reach = mesh_abs(high_y)
  }
  if mesh_abs(low_z) > reach {
    reach = mesh_abs(low_z)
  }
  if mesh_abs(high_z) > reach {
    reach = mesh_abs(high_z)
  }
  let tolerance = if extent * 0.00001F > reach * 0.0000005F {
    extent * 0.00001F
  } else if reach * 0.0000005F > 0.0F {
    reach * 0.0000005F
  } else {
    1.0F
  }
  let width = tolerance * 2.0F
  let limit = tolerance * tolerance
  let cells : Map[Int64, Array[Int32]] = Map([])
  let mut classes = 0
  for index in 0..<count {
    let base = index * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    let found = mesh_weld_find(
      cells,
      mesh_weld_cell(x - tolerance, low_x, width),
      mesh_weld_cell(x + tolerance, low_x, width),
      mesh_weld_cell(y - tolerance, low_y, width),
      mesh_weld_cell(y + tolerance, low_y, width),
      mesh_weld_cell(z - tolerance, low_z, width),
      mesh_weld_cell(z + tolerance, low_z, width),
      x,
      y,
      z,
      limit,
      vertices,
      weld,
    )
    if found >= 0 {
      weld.push(found)
    } else {
      weld.push(classes)
      classes += 1
      let key = mesh_weld_key(
        mesh_weld_cell(x, low_x, width),
        mesh_weld_cell(y, low_y, width),
        mesh_weld_cell(z, low_z, width),
      )
      match cells.get(key) {
        Some(list) => list.push(index)
        None => cells[key] = [index]
      }
    }
  }
  (weld, classes)
}

///|
fn subdiv_from_triangles(mesh : Mesh) -> SubdivMesh {
  let vertices = mesh.vertices
  let count = vertices.length() / MESH_VERTEX_FLOATS
  let (weld, welded) = mesh_weld(vertices, count)
  let px = subdiv_zero_floats(welded)
  let py = subdiv_zero_floats(welded)
  let pz = subdiv_zero_floats(welded)
  let u : Array[Float] = []
  let v : Array[Float] = []
  for index in 0..<count {
    let base = index * MESH_VERTEX_FLOATS
    px[weld[index]] = vertices[base]
    py[weld[index]] = vertices[base + 1]
    pz[weld[index]] = vertices[base + 2]
    u.push(vertices[base + 6])
    v.push(vertices[base + 7])
  }
  let points : Array[Int32] = []
  let corners : Array[Int32] = []
  let sizes : Array[Int32] = []
  for index in 0..<(mesh.indices.length() / 3) {
    points.push(weld[mesh.indices[index * 3].reinterpret_as_int()])
    points.push(weld[mesh.indices[index * 3 + 1].reinterpret_as_int()])
    points.push(weld[mesh.indices[index * 3 + 2].reinterpret_as_int()])
    corners.push(mesh.indices[index * 3].reinterpret_as_int())
    corners.push(mesh.indices[index * 3 + 1].reinterpret_as_int())
    corners.push(mesh.indices[index * 3 + 2].reinterpret_as_int())
    sizes.push(3)
  }
  SubdivMesh::{ px, py, pz, u, v, points, corners, sizes, }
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
fn subdiv_face_points(
  x : Array[Float],
  y : Array[Float],
  z : Array[Float],
  faces : Array[Int32],
  sizes : Array[Int32],
) -> (Array[Float], Array[Float], Array[Float]) {
  let fx : Array[Float] = []
  let fy : Array[Float] = []
  let fz : Array[Float] = []
  let mut start = 0
  for size in sizes {
    let mut sx = 0.0F
    let mut sy = 0.0F
    let mut sz = 0.0F
    for corner in 0..<size {
      let vertex = faces[start + corner]
      sx += x[vertex]
      sy += y[vertex]
      sz += z[vertex]
    }
    let divisor = Float::from_int(size)
    fx.push(sx / divisor)
    fy.push(sy / divisor)
    fz.push(sz / divisor)
    start += size
  }
  (fx, fy, fz)
}

///|
fn subdiv_edge_points(
  x : Array[Float],
  y : Array[Float],
  z : Array[Float],
  edge_a : Array[Int32],
  edge_b : Array[Int32],
  edge_faces : Array[Int32],
  edge_face0 : Array[Int32],
  edge_face1 : Array[Int32],
  face_x : Array[Float],
  face_y : Array[Float],
  face_z : Array[Float],
) -> (Array[Float], Array[Float], Array[Float]) {
  let ex : Array[Float] = []
  let ey : Array[Float] = []
  let ez : Array[Float] = []
  for edge in 0..<edge_a.length() {
    let a = edge_a[edge]
    let b = edge_b[edge]
    let mx = (x[a] + x[b]) * 0.5F
    let my = (y[a] + y[b]) * 0.5F
    let mz = (z[a] + z[b]) * 0.5F
    if edge_faces[edge] == 2 {
      let f0 = edge_face0[edge]
      let f1 = edge_face1[edge]
      ex.push((mx * 2.0F + face_x[f0] + face_x[f1]) * 0.25F)
      ey.push((my * 2.0F + face_y[f0] + face_y[f1]) * 0.25F)
      ez.push((mz * 2.0F + face_z[f0] + face_z[f1]) * 0.25F)
    } else {
      ex.push(mx)
      ey.push(my)
      ez.push(mz)
    }
  }
  (ex, ey, ez)
}

///|
fn subdiv_vertex_points(
  x : Array[Float],
  y : Array[Float],
  z : Array[Float],
  faces : Array[Int32],
  sizes : Array[Int32],
  edge_a : Array[Int32],
  edge_b : Array[Int32],
  edge_faces : Array[Int32],
  face_x : Array[Float],
  face_y : Array[Float],
  face_z : Array[Float],
) -> (Array[Float], Array[Float], Array[Float]) {
  let vertex_count = x.length()
  let face_sx = subdiv_zero_floats(vertex_count)
  let face_sy = subdiv_zero_floats(vertex_count)
  let face_sz = subdiv_zero_floats(vertex_count)
  let face_adj = subdiv_zero_ints(vertex_count)
  let edge_sx = subdiv_zero_floats(vertex_count)
  let edge_sy = subdiv_zero_floats(vertex_count)
  let edge_sz = subdiv_zero_floats(vertex_count)
  let edge_adj = subdiv_zero_ints(vertex_count)
  let boundary_sx = subdiv_zero_floats(vertex_count)
  let boundary_sy = subdiv_zero_floats(vertex_count)
  let boundary_sz = subdiv_zero_floats(vertex_count)
  let boundary_adj = subdiv_zero_ints(vertex_count)
  let mut start = 0
  for face in 0..<sizes.length() {
    let size = sizes[face]
    for corner in 0..<size {
      let vertex = faces[start + corner]
      face_sx[vertex] += face_x[face]
      face_sy[vertex] += face_y[face]
      face_sz[vertex] += face_z[face]
      face_adj[vertex] += 1
    }
    start += size
  }
  for edge in 0..<edge_a.length() {
    let a = edge_a[edge]
    let b = edge_b[edge]
    let mx = (x[a] + x[b]) * 0.5F
    let my = (y[a] + y[b]) * 0.5F
    let mz = (z[a] + z[b]) * 0.5F
    edge_sx[a] += mx
    edge_sy[a] += my
    edge_sz[a] += mz
    edge_adj[a] += 1
    edge_sx[b] += mx
    edge_sy[b] += my
    edge_sz[b] += mz
    edge_adj[b] += 1
    if edge_faces[edge] == 1 {
      boundary_sx[a] += x[b]
      boundary_sy[a] += y[b]
      boundary_sz[a] += z[b]
      boundary_adj[a] += 1
      boundary_sx[b] += x[a]
      boundary_sy[b] += y[a]
      boundary_sz[b] += z[a]
      boundary_adj[b] += 1
    }
  }
  let nx : Array[Float] = []
  let ny : Array[Float] = []
  let nz : Array[Float] = []
  for vertex in 0..<vertex_count {
    let faces = face_adj[vertex]
    let edges = edge_adj[vertex]
    let mut vx = x[vertex]
    let mut vy = y[vertex]
    let mut vz = z[vertex]
    if boundary_adj[vertex] == 2 {
      vx = (x[vertex] * 6.0F + boundary_sx[vertex]) * 0.125F
      vy = (y[vertex] * 6.0F + boundary_sy[vertex]) * 0.125F
      vz = (z[vertex] * 6.0F + boundary_sz[vertex]) * 0.125F
    } else if faces > 0 && edges > 0 {
      let n = Float::from_int(edges)
      let fx = face_sx[vertex] / Float::from_int(faces)
      let fy = face_sy[vertex] / Float::from_int(faces)
      let fz = face_sz[vertex] / Float::from_int(faces)
      let rx = edge_sx[vertex] / n
      let ry = edge_sy[vertex] / n
      let rz = edge_sz[vertex] / n
      let w = (n - 3.0F) / n
      vx = (fx + 2.0F * rx) / n + w * x[vertex]
      vy = (fy + 2.0F * ry) / n + w * y[vertex]
      vz = (fz + 2.0F * rz) / n + w * z[vertex]
    }
    nx.push(vx)
    ny.push(vy)
    nz.push(vz)
  }
  (nx, ny, nz)
}

///|
fn subdiv_step(mesh : SubdivMesh) -> SubdivMesh {
  let starts = subdiv_face_starts(mesh.sizes)
  let face_count = mesh.sizes.length()
  let (face_px, face_py, face_pz) = subdiv_face_points(
    mesh.px,
    mesh.py,
    mesh.pz,
    mesh.points,
    mesh.sizes,
  )
  // the texture coordinates are two channels: the third column is blank, and
  // long enough to be read per vertex and per face
  let blank = subdiv_zero_floats(
    if mesh.u.length() > face_count {
      mesh.u.length()
    } else {
      face_count
    },
  )
  let (face_u, face_v, _) = subdiv_face_points(
    mesh.u,
    mesh.v,
    blank,
    mesh.corners,
    mesh.sizes,
  )
  let edges : Map[Int64, Int32] = Map([])
  let edge_a : Array[Int32] = []
  let edge_b : Array[Int32] = []
  let edge_faces : Array[Int32] = []
  let edge_face0 : Array[Int32] = []
  let edge_face1 : Array[Int32] = []
  let edge_slots : Array[Array[Int32]] = []
  let seams : Map[Int64, Int32] = Map([])
  let seam_a : Array[Int32] = []
  let seam_b : Array[Int32] = []
  let seam_faces : Array[Int32] = []
  let seam_face0 : Array[Int32] = []
  let seam_face1 : Array[Int32] = []
  let corner_edge = subdiv_zero_ints(mesh.points.length())
  let corner_slot = subdiv_zero_ints(mesh.points.length())
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 0..<size {
      let at = start + corner
      let next = start + (corner + 1) % size
      let key = subdiv_edge_key(mesh.points[at], mesh.points[next])
      let edge = match edges.get(key) {
        Some(index) => {
          edge_faces[index] += 1
          if edge_faces[index] == 2 {
            edge_face1[index] = face
          }
          index
        }
        None => {
          let index = edge_a.length()
          edges[key] = index
          edge_a.push(mesh.points[at])
          edge_b.push(mesh.points[next])
          edge_faces.push(1)
          edge_face0.push(face)
          edge_face1.push(face)
          edge_slots.push([])
          index
        }
      }
      let seam_key = subdiv_edge_key(mesh.corners[at], mesh.corners[next])
      let seam = match seams.get(seam_key) {
        Some(index) => {
          seam_faces[index] += 1
          if seam_faces[index] == 2 {
            seam_face1[index] = face
          }
          index
        }
        None => {
          let index = seam_a.length()
          seams[seam_key] = index
          seam_a.push(mesh.corners[at])
          seam_b.push(mesh.corners[next])
          seam_faces.push(1)
          seam_face0.push(face)
          seam_face1.push(face)
          index
        }
      }
      let slots = edge_slots[edge]
      let mut slot = -1
      for index in 0..<slots.length() {
        if slots[index] == seam {
          slot = index
        }
      }
      if slot < 0 {
        slot = slots.length()
        slots.push(seam)
      }
      corner_edge[at] = edge
      corner_slot[at] = slot
    }
  }
  let edge_count = edge_a.length()
  let (edge_px, edge_py, edge_pz) = subdiv_edge_points(
    mesh.px,
    mesh.py,
    mesh.pz,
    edge_a,
    edge_b,
    edge_faces,
    edge_face0,
    edge_face1,
    face_px,
    face_py,
    face_pz,
  )
  let (edge_u, edge_v, _) = subdiv_edge_points(
    mesh.u,
    mesh.v,
    blank,
    seam_a,
    seam_b,
    seam_faces,
    seam_face0,
    seam_face1,
    face_u,
    face_v,
    blank,
  )
  let (new_px, new_py, new_pz) = subdiv_vertex_points(
    mesh.px,
    mesh.py,
    mesh.pz,
    mesh.points,
    mesh.sizes,
    edge_a,
    edge_b,
    edge_faces,
    face_px,
    face_py,
    face_pz,
  )
  let (new_u, new_v, _) = subdiv_vertex_points(
    mesh.u,
    mesh.v,
    blank,
    mesh.corners,
    mesh.sizes,
    seam_a,
    seam_b,
    seam_faces,
    face_u,
    face_v,
    blank,
  )
  let point_count = mesh.px.length()
  let seam_count = mesh.u.length()
  let seam_edge_count = seam_a.length()
  for index in 0..<edge_count {
    new_px.push(edge_px[index])
    new_py.push(edge_py[index])
    new_pz.push(edge_pz[index])
  }
  for face in 0..<face_count {
    new_px.push(face_px[face])
    new_py.push(face_py[face])
    new_pz.push(face_pz[face])
  }
  for index in 0..<seam_edge_count {
    new_u.push(edge_u[index])
    new_v.push(edge_v[index])
  }
  for face in 0..<face_count {
    new_u.push(face_u[face])
    new_v.push(face_v[face])
  }
  let new_points : Array[Int32] = []
  let new_corners : Array[Int32] = []
  let new_sizes : Array[Int32] = []
  for face in 0..<face_count {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 0..<size {
      let at = start + corner
      let previous = start + (corner + size - 1) % size
      let edge_next = corner_edge[at]
      let edge_previous = corner_edge[previous]
      new_points.push(mesh.points[at])
      new_points.push(point_count + edge_next)
      new_points.push(point_count + edge_count + face)
      new_points.push(point_count + edge_previous)
      new_corners.push(mesh.corners[at])
      new_corners.push(seam_count + edge_slots[edge_next][corner_slot[at]])
      new_corners.push(seam_count + seam_edge_count + face)
      new_corners.push(
        seam_count + edge_slots[edge_previous][corner_slot[previous]],
      )
      new_sizes.push(4)
    }
  }
  SubdivMesh::{
    px: new_px,
    py: new_py,
    pz: new_pz,
    u: new_u,
    v: new_v,
    points: new_points,
    corners: new_corners,
    sizes: new_sizes,
  }
}

///|
fn subdiv_triangulate(
  mesh : SubdivMesh,
) -> (FixedArray[Float], FixedArray[UInt32]) {
  // one stored vertex per (place, texture corner) pair: a seam is two stored
  // vertices on one place, so the renderer keeps its uv split
  let pairs : Map[Int64, Int32] = Map([])
  let out_points : Array[Int32] = []
  let out_corners : Array[Int32] = []
  let indices : Array[Int32] = []
  let starts = subdiv_face_starts(mesh.sizes)
  for face in 0..<mesh.sizes.length() {
    let start = starts[face]
    let size = mesh.sizes[face]
    for corner in 1..<(size - 1) {
      for at in [start, start + corner, start + corner + 1] {
        let point = mesh.points[at]
        let texture = mesh.corners[at]
        let key = subdiv_pair_key(point, texture)
        let index = match pairs.get(key) {
          Some(found) => found
          None => {
            let found = out_points.length()
            pairs[key] = found
            out_points.push(point)
            out_corners.push(texture)
            found
          }
        }
        indices.push(index)
      }
    }
  }
  // stored in place order, and a place's texture corners in the order the
  // faces met them: a cage without seams comes out in its own vertex order
  let vertex_count = out_points.length()
  let point_total = mesh.px.length()
  let offsets = subdiv_zero_ints(point_total + 1)
  for meeting in 0..<vertex_count {
    offsets[out_points[meeting] + 1] += 1
  }
  for point in 1..<=point_total {
    offsets[point] += offsets[point - 1]
  }
  let stored_of = subdiv_zero_ints(vertex_count)
  for meeting in 0..<vertex_count {
    let point = out_points[meeting]
    stored_of[meeting] = offsets[point]
    offsets[point] += 1
  }
  for index in 0..<indices.length() {
    indices[index] = stored_of[indices[index]]
  }
  let stored_points = subdiv_zero_ints(vertex_count)
  let stored_corners = subdiv_zero_ints(vertex_count)
  for meeting in 0..<vertex_count {
    stored_points[stored_of[meeting]] = out_points[meeting]
    stored_corners[stored_of[meeting]] = out_corners[meeting]
  }
  let normals : FixedArray[Float] = FixedArray::makei(mesh.px.length() * 3, fn(
    _ : Int32,
  ) -> Float {
    0.0F
  })
  // normals are summed per place, so a seam does not shade as a crease
  for triangle in 0..<(indices.length() / 3) {
    let pa = stored_points[indices[triangle * 3]]
    let pb = stored_points[indices[triangle * 3 + 1]]
    let pc = stored_points[indices[triangle * 3 + 2]]
    // the builders wind a face counter-clockwise seen from outside, so the
    // outward normal is (b - a) x (c - a)
    let ax = mesh.px[pb] - mesh.px[pa]
    let ay = mesh.py[pb] - mesh.py[pa]
    let az = mesh.pz[pb] - mesh.pz[pa]
    let bx = mesh.px[pc] - mesh.px[pa]
    let by = mesh.py[pc] - mesh.py[pa]
    let bz = mesh.pz[pc] - mesh.pz[pa]
    let nx = ay * bz - az * by
    let ny = az * bx - ax * bz
    let nz = ax * by - ay * bx
    for point in [pa, pb, pc] {
      normals[point * 3] += nx
      normals[point * 3 + 1] += ny
      normals[point * 3 + 2] += nz
    }
  }
  let vertices : FixedArray[Float] = FixedArray::make(
    vertex_count * MESH_VERTEX_FLOATS,
    0.0F,
  )
  for index in 0..<vertex_count {
    let point = stored_points[index]
    let texture = stored_corners[index]
    let nx = normals[point * 3]
    let ny = normals[point * 3 + 1]
    let nz = normals[point * 3 + 2]
    let length = (nx * nx + ny * ny + nz * nz).sqrt()
    let divisor = if length == 0.0F { 1.0F } else { length }
    let base = index * MESH_VERTEX_FLOATS
    vertices[base] = mesh.px[point]
    vertices[base + 1] = mesh.py[point]
    vertices[base + 2] = mesh.pz[point]
    vertices[base + 3] = nx / divisor
    vertices[base + 4] = ny / divisor
    vertices[base + 5] = nz / divisor
    vertices[base + 6] = mesh.u[texture]
    vertices[base + 7] = mesh.v[texture]
  }
  let packed : FixedArray[UInt32] = FixedArray::makei(indices.length(), fn(
    index : Int32,
  ) -> UInt32 {
    indices[index].reinterpret_as_uint()
  })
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
            current.points.length() * 3 > MAX_MESH_INDICES {
            return ERR_CAPACITY
          }
        }
        let (vertices, indices) = subdiv_triangulate(current)
        if vertices.length() / MESH_VERTEX_FLOATS > MAX_MESH_VERTICES ||
          indices.length() > MAX_MESH_INDICES {
          return ERR_CAPACITY
        }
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
// The surface's topology on welded vertices: a seam a builder made for uv or
// for normals is not a boundary, and vertices counts places.
pub fn MeshStore::topology(self : MeshStore, id : Int32) -> MeshTopology? {
  match self.get(id) {
    None => None
    Some(mesh) => {
      let stored_count = mesh.vertices.length() / MESH_VERTEX_FLOATS
      let triangle_count = mesh.indices.length() / 3
      let quad_count = self.quads(id)
      let (weld, vertex_count) = mesh_weld(mesh.vertices, stored_count)
      let edges : Map[Int64, Int32] = Map([])
      let valence : Array[Int32] = subdiv_zero_ints(vertex_count)
      for triangle in 0..<triangle_count {
        let a = weld[mesh.indices[triangle * 3].reinterpret_as_int()]
        let b = weld[mesh.indices[triangle * 3 + 1].reinterpret_as_int()]
        let c = weld[mesh.indices[triangle * 3 + 2].reinterpret_as_int()]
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
