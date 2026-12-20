///|
// What the store keeps of a mesh's surface for as long as the mesh's geometry is
// what it was read from: the report, and the hash of the geometry it describes
pub(all) struct TopologyCache {
  geometry : UInt64
  report : MeshTopology
}

///|
// the root of the set a node belongs to, with the way up to it flattened
fn surface_root(parent : FixedArray[Int32], node : Int32) -> Int32 {
  let mut at = node
  while parent[at] != at {
    at = parent[at]
  }
  let mut walk = node
  while parent[walk] != walk {
    let next = parent[walk]
    parent[walk] = at
    walk = next
  }
  at
}

///|
fn surface_union(
  parent : FixedArray[Int32],
  left : Int32,
  right : Int32,
) -> Unit {
  let a = surface_root(parent, left)
  let b = surface_root(parent, right)
  if a == b {
    return
  }
  // the smaller index is the root: nothing hangs on which one it is, but it is
  // the same one every time
  if a < b {
    parent[b] = a
  } else {
    parent[a] = b
  }
}

///|
// `count` words of `values` sorted by the bits from `from_bit` up, as
// `passes` digits of eight bits each: a radix sort, every pass a counting sort
// on one digit from the least significant on. The words hold small numbers in
// their high bits, so a handful of passes puts them in order where comparing
// them two by two would take the logarithm of the count for each
fn surface_radix(
  values : FixedArray[Int64],
  count : Int32,
  from_bit : Int32,
  passes : Int32,
) -> Unit {
  let spare = FixedArray::make(count, 0L)
  let offsets = FixedArray::make(256, 0)
  let mut from = values
  let mut to = spare
  for pass in 0..<passes {
    let shift = from_bit + pass * 8
    for digit in 0..<256 {
      offsets[digit] = 0
    }
    for index in 0..<count {
      let digit = ((from[index] >> shift) & 0xFFL).to_int()
      offsets[digit] = offsets[digit] + 1
    }
    let mut total = 0
    for digit in 0..<256 {
      let held = offsets[digit]
      offsets[digit] = total
      total = total + held
    }
    for index in 0..<count {
      let digit = ((from[index] >> shift) & 0xFFL).to_int()
      to[offsets[digit]] = from[index]
      offsets[digit] = offsets[digit] + 1
    }
    let swapped = from
    from = to
    to = swapped
  }
}

///|
// the cell a vertex is in, hashed to sixteen bits. Two cells may share a hash:
// that only costs a distance test the tolerance then refuses
fn surface_cell_hash(x : Int32, y : Int32, z : Int32) -> Int64 {
  (
    (
      (x.to_int64() * 0x9E3779B1L) ^
      (y.to_int64() * 0x85EBCA77L) ^
      (z.to_int64() * 0xC2B2AE3DL)
    ) >>
    24
  ) &
  0xFFFFL
}

///|
// One place per class of vertices. Two vertices within the tolerance of each
// other are one, and so is everything that relation connects: a class is not
// the first representative a walk over the vertices happens to meet, which is
// why the classes of a mesh are the same in whichever order its vertices come.
// A class is named by the smallest index in it. The vertices lie in cells twice
// the tolerance wide, so the tolerance around one reaches two cells on each
// axis: every vertex comes in one list by the hash of its cell, and once more
// in each of the eight cells around it, and the two lists, both sorted, are
// read together. Nothing is made per vertex and nothing is looked up through a
// map
// The cells the tolerance round a vertex reaches are counted before anything is made for
// them: two on each axis, unless the tolerance either way lies on a boundary and the rounding
// of the sum and of the difference takes a side each, which is so for a vertex in the middle
// of a cell (a regular mesh's rows are: a tube 4.8 high with its rows 0.15 apart has its
// fourth row in the middle of one, and the probes of that vertex were written past the eight
// kept for it — past the array, when it was the last vertex of a mesh)
fn surface_weld(
  vertices : FixedArray[Float],
  count : Int32,
  low_x : Float,
  low_y : Float,
  low_z : Float,
  tolerance : Float,
) -> (Array[Int32], Int32) {
  let parent = FixedArray::makei(count, fn(index : Int32) { index })
  let width = tolerance * 2.0F
  let limit = tolerance * tolerance
  let homes = FixedArray::make(count, 0L)
  // the first and the last cell reached on each axis, a vertex at a time
  let reach = FixedArray::make(count * 6, 0)
  let mut probe_total = 0
  for index in 0..<count {
    let base = index * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    let (from_x, to_x) = mesh_weld_reach(x, low_x, tolerance, width)
    let (from_y, to_y) = mesh_weld_reach(y, low_y, tolerance, width)
    let (from_z, to_z) = mesh_weld_reach(z, low_z, tolerance, width)
    reach[index * 6] = from_x
    reach[index * 6 + 1] = to_x
    reach[index * 6 + 2] = from_y
    reach[index * 6 + 3] = to_y
    reach[index * 6 + 4] = from_z
    reach[index * 6 + 5] = to_z
    probe_total = probe_total +
      (to_x - from_x + 1) * (to_y - from_y + 1) * (to_z - from_z + 1)
  }
  let probes = FixedArray::make(probe_total, 0L)
  let mut probe = 0
  for index in 0..<count {
    let base = index * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    homes[index] = (
        surface_cell_hash(
          mesh_weld_cell(x, low_x, width),
          mesh_weld_cell(y, low_y, width),
          mesh_weld_cell(z, low_z, width),
        ) <<
        16
      ) |
      index.to_int64()
    for cx in reach[index * 6]..<=reach[index * 6 + 1] {
      for cy in reach[index * 6 + 2]..<=reach[index * 6 + 3] {
        for cz in reach[index * 6 + 4]..<=reach[index * 6 + 5] {
          probes[probe] = (surface_cell_hash(cx, cy, cz) << 16) |
            index.to_int64()
          probe += 1
        }
      }
    }
  }
  surface_radix(homes, count, 16, 2)
  surface_radix(probes, probe_total, 16, 2)
  let mut home = 0
  for probe in 0..<probe_total {
    let hash = probes[probe] >> 16
    while home < count && homes[home] >> 16 < hash {
      home += 1
    }
    let base = (probes[probe] & 0xFFFFL).to_int() * MESH_VERTEX_FLOATS
    let x = vertices[base]
    let y = vertices[base + 1]
    let z = vertices[base + 2]
    let mut at = home
    while at < count && homes[at] >> 16 == hash {
      let other = (homes[at] & 0xFFFFL).to_int()
      let there = other * MESH_VERTEX_FLOATS
      let dx = vertices[there] - x
      let dy = vertices[there + 1] - y
      let dz = vertices[there + 2] - z
      if dx * dx + dy * dy + dz * dz <= limit {
        surface_union(parent, (probes[probe] & 0xFFFFL).to_int(), other)
      }
      at += 1
    }
  }
  let label = FixedArray::make(count, -1)
  let weld : Array[Int32] = []
  let mut classes = 0
  for index in 0..<count {
    let root = surface_root(parent, index)
    if label[root] < 0 {
      label[root] = classes
      classes += 1
    }
    weld.push(label[root])
  }
  (weld, classes)
}

///|
// the first and the last cell the tolerance round a value reaches on one axis
fn mesh_weld_reach(
  value : Float,
  low : Float,
  tolerance : Float,
  width : Float,
) -> (Int32, Int32) {
  (
    mesh_weld_cell(value - tolerance, low, width),
    mesh_weld_cell(value + tolerance, low, width),
  )
}

///|
// One use of an edge as a single word, so that the uses are sorted as plain
// numbers: the edge's smaller end, its larger end (the two make every use of
// one edge sort together), then which way the face runs along it, then the
// corner the face leaves. The corner it enters is the next of the same face.
// Under the hero budget a place is under 65536 and a corner under 2^19: 52
// bits hold all of it
fn surface_edge_word(
  low : Int32,
  high : Int32,
  forward : Bool,
  leave : Int32,
) -> Int64 {
  (low.to_int64() << 36) |
  (high.to_int64() << 20) |
  (if forward { 0L } else { 1L << 19 }) |
  leave.to_int64()
}

///|
// the corner a face enters from the corner it leaves: the next one round
fn surface_enter(leave : Int32) -> Int32 {
  leave - leave % 3 + (leave + 1) % 3
}

///|
fn surface_forward(word : Int64) -> Bool {
  (word & 0x8_0000L) == 0L
}

///|
// The surface a triangle mesh describes. A triangle whose corners are not three
// different places after the welding has no area of its own and is counted and
// left out of the rest: the triangles a lathe makes at a point of its profile
// that lies on the axis are those. Every other triangle gives its three edges,
// and an edge is met once (a boundary), twice (the two faces that share it) or
// more (a non-manifold edge); used twice the same way round, it is a winding
// conflict, the mark of a face turned inside out in a surface. Around every
// place the faces are joined through the edges they share, and a place whose
// faces form more than one fan is a non-manifold vertex, a bow tie's knot. The
// components are what the edges connect; a component with no boundary is
// closed, and for the closed ones the genus is read off Euler's characteristic
// where the surface is orientable. The quality of a triangle is
// 4 sqrt(3) A / (a^2 + b^2 + c^2): 1 for an equilateral one, towards 0 for a
// sliver. The volume is signed: positive where the faces are wound outward
fn mesh_surface(mesh : Mesh, quads : Int32) -> MeshTopology {
  let stored_count = mesh.vertices.length() / MESH_VERTEX_FLOATS
  let triangle_count = mesh.indices.length() / 3
  let (low_x, low_y, low_z, tolerance) = mesh_weld_span(
    mesh.vertices,
    stored_count,
  )
  let (weld, places) = surface_weld(
    mesh.vertices,
    stored_count,
    low_x,
    low_y,
    low_z,
    tolerance,
  )
  if mesh.is_lines() || triangle_count == 0 {
    return MeshTopology::{
      vertices: places,
      triangles: 0,
      quads: 0,
      edges: 0,
      boundary_edges: 0,
      nonmanifold_edges: 0,
      valence_max: 0,
      valence_sum: 0,
      watertight: false,
      manifold: false,
      winding_conflicts: 0,
      nonmanifold_vertices: 0,
      degenerate_triangles: 0,
      sliver_triangles: 0,
      worst_quality: 1.0F,
      components: 0,
      closed_components: 0,
      genus: -1,
      signed_volume: 0.0F,
      tolerance,
    }
  }
  // every use of an edge, at most one per corner, and the place every corner
  // sits on (a corner is a face's vertex: face * 3 + its place in the face).
  // The faces that have area are packed from the first corner on
  let corner_total = triangle_count * 3
  let uses = FixedArray::make(corner_total, 0L)
  let corner_place = FixedArray::make(corner_total, -1)
  let mut corner_count = 0
  let mut use_count = 0
  let mut degenerate = 0
  let mut slivers = 0
  let mut worst = 1.0F
  let mut volume = 0.0
  for triangle in 0..<triangle_count {
    let ia = mesh.indices[triangle * 3].reinterpret_as_int()
    let ib = mesh.indices[triangle * 3 + 1].reinterpret_as_int()
    let ic = mesh.indices[triangle * 3 + 2].reinterpret_as_int()
    let a = weld[ia]
    let b = weld[ib]
    let c = weld[ic]
    if a == b || b == c || c == a {
      degenerate += 1
      continue
    }
    let corner = corner_count
    corner_place[corner] = a
    corner_place[corner + 1] = b
    corner_place[corner + 2] = c
    corner_count += 3
    for side in 0..<3 {
      let from = corner_place[corner + side]
      let to = corner_place[corner + (side + 1) % 3]
      uses[use_count] = surface_edge_word(
        if from < to {
          from
        } else {
          to
        },
        if from < to {
          to
        } else {
          from
        },
        from < to,
        corner + side,
      )
      use_count += 1
    }
    let va = ia * MESH_VERTEX_FLOATS
    let vb = ib * MESH_VERTEX_FLOATS
    let vc = ic * MESH_VERTEX_FLOATS
    let ax = mesh.vertices[va]
    let ay = mesh.vertices[va + 1]
    let az = mesh.vertices[va + 2]
    let bx = mesh.vertices[vb]
    let by = mesh.vertices[vb + 1]
    let bz = mesh.vertices[vb + 2]
    let cx = mesh.vertices[vc]
    let cy = mesh.vertices[vc + 1]
    let cz = mesh.vertices[vc + 2]
    let ux = bx - ax
    let uy = by - ay
    let uz = bz - az
    let wx = cx - ax
    let wy = cy - ay
    let wz = cz - az
    let nx = uy * wz - uz * wy
    let ny = uz * wx - ux * wz
    let nz = ux * wy - uy * wx
    let twice_area = (nx * nx + ny * ny + nz * nz).sqrt()
    let dx = ux - wx
    let dy = uy - wy
    let dz = uz - wz
    let sides = ux * ux +
      uy * uy +
      uz * uz +
      wx * wx +
      wy * wy +
      wz * wz +
      dx * dx +
      dy * dy +
      dz * dz
    let quality = 3.4641016F * twice_area / sides
    if quality < 0.1F {
      slivers += 1
    }
    if quality < worst {
      worst = quality
    }
    // six times the signed volume of the tetrahedron the face and the origin
    // make: summed over a closed surface, the volume it encloses
    volume += (
        ax.to_double() *
        (by.to_double() * cz.to_double() - bz.to_double() * cy.to_double()) +
        ay.to_double() *
        (bz.to_double() * cx.to_double() - bx.to_double() * cz.to_double()) +
        az.to_double() *
        (bx.to_double() * cy.to_double() - by.to_double() * cx.to_double())
      ) /
      6.0
  }
  if corner_count == 0 {
    return MeshTopology::{
      vertices: places,
      triangles: triangle_count,
      quads: 0,
      edges: 0,
      boundary_edges: 0,
      nonmanifold_edges: 0,
      valence_max: 0,
      valence_sum: 0,
      watertight: false,
      manifold: false,
      winding_conflicts: 0,
      nonmanifold_vertices: 0,
      degenerate_triangles: degenerate,
      sliver_triangles: 0,
      worst_quality: 1.0F,
      components: 0,
      closed_components: 0,
      genus: -1,
      signed_volume: 0.0F,
      tolerance,
    }
  }
  // the uses of one edge come together
  surface_radix(uses, use_count, 20, 4)
  let valence = FixedArray::make(places, 0)
  // the places an edge connects, for the components
  let joined = FixedArray::makei(places, fn(index : Int32) -> Int32 { index })
  // the corners a face shares an edge with, for the fans around a place
  let fans = FixedArray::makei(corner_count, fn(index : Int32) -> Int32 {
    index
  })
  let mut start = 0
  let mut edge_count = 0
  let mut boundary_edges = 0
  let mut nonmanifold_edges = 0
  let mut winding_conflicts = 0
  while start < use_count {
    let edge = uses[start] >> 20
    let mut end = start + 1
    while end < use_count && uses[end] >> 20 == edge {
      end += 1
    }
    let low = (edge >> 16).to_int()
    let high = (edge & 0xFFFFL).to_int()
    // how many of them run from the smaller end to the larger
    let mut forwards = 0
    for at in start..<end {
      if surface_forward(uses[at]) {
        forwards += 1
      }
    }
    edge_count += 1
    valence[low] += 1
    valence[high] += 1
    surface_union(joined, low, high)
    if end - start == 1 {
      boundary_edges += 1
    }
    if end - start > 2 {
      nonmanifold_edges += 1
    }
    if forwards > 1 || end - start - forwards > 1 {
      winding_conflicts += 1
    }
    // the two faces that share the edge are one fan around each of its ends
    if end - start == 2 {
      let first = uses[start]
      let second = uses[start + 1]
      let first_leave = (first & 0x7FFFFL).to_int()
      let second_leave = (second & 0x7FFFFL).to_int()
      let first_enter = surface_enter(first_leave)
      let second_enter = surface_enter(second_leave)
      if surface_forward(first) == surface_forward(second) {
        // run the same way: both leave at the smaller end
        surface_union(fans, first_leave, second_leave)
        surface_union(fans, first_enter, second_enter)
      } else {
        surface_union(fans, first_leave, second_enter)
        surface_union(fans, first_enter, second_leave)
      }
    }
    start = end
  }
  // what every component has, now that the edges have joined the places: its
  // places, edges, boundary edges and faces, each counted at its root
  let faces_of = FixedArray::make(places, 0)
  let edges_of = FixedArray::make(places, 0)
  let boundary_of = FixedArray::make(places, 0)
  let places_of = FixedArray::make(places, 0)
  for face in 0..<(corner_count / 3) {
    faces_of[surface_root(joined, corner_place[face * 3])] += 1
  }
  start = 0
  while start < use_count {
    let edge = uses[start] >> 20
    let mut end = start + 1
    while end < use_count && uses[end] >> 20 == edge {
      end += 1
    }
    let root = surface_root(joined, (edge >> 16).to_int())
    edges_of[root] += 1
    if end - start == 1 {
      boundary_of[root] += 1
    }
    start = end
  }
  for place in 0..<places {
    places_of[surface_root(joined, place)] += 1
  }
  let mut components = 0
  let mut closed_components = 0
  let mut genus = 0
  let mut orientable = true
  for root in 0..<places {
    if faces_of[root] == 0 {
      continue
    }
    components += 1
    if boundary_of[root] == 0 {
      closed_components += 1
      // twice the genus of a closed orientable component: Euler's
      // characteristic taken from two
      let doubled = 2 - places_of[root] + edges_of[root] - faces_of[root]
      if doubled < 0 || doubled % 2 != 0 {
        orientable = false
      } else {
        genus += doubled / 2
      }
    } else {
      orientable = false
    }
  }
  if closed_components != components || !orientable {
    genus = -1
  }
  // the fans around every place: the first fan met at a place is remembered
  // by its root, and a corner of another fan there makes it a bow tie's knot,
  // which is remembered instead (-2, never a root)
  let first_fan = FixedArray::make(places, -1)
  let mut valence_max = 0
  let mut valence_sum = 0
  for corner in 0..<corner_count {
    let place = corner_place[corner]
    let root = surface_root(fans, corner)
    let met = first_fan[place]
    if met == -1 {
      first_fan[place] = root
    } else if met != root && met != -2 {
      first_fan[place] = -2
    }
  }
  let mut nonmanifold_vertices = 0
  for place in 0..<places {
    if valence[place] > valence_max {
      valence_max = valence[place]
    }
    valence_sum += valence[place]
    if first_fan[place] == -2 {
      nonmanifold_vertices += 1
    }
  }
  MeshTopology::{
    vertices: places,
    triangles: triangle_count,
    quads,
    edges: edge_count,
    boundary_edges,
    nonmanifold_edges,
    valence_max,
    valence_sum,
    watertight: boundary_edges == 0 && nonmanifold_edges == 0,
    manifold: nonmanifold_edges == 0 && nonmanifold_vertices == 0,
    winding_conflicts,
    nonmanifold_vertices,
    degenerate_triangles: degenerate,
    sliver_triangles: slivers,
    worst_quality: worst,
    components,
    closed_components,
    genus,
    signed_volume: Float::from_double(volume),
    tolerance,
  }
}

///|
// The surface's topology on welded vertices: a seam a builder made for uv or
// for normals is not a boundary, and vertices count places. Read once for a
// geometry and kept until the geometry is another one
pub fn MeshStore::topology(self : MeshStore, id : Int32) -> MeshTopology? {
  match self.get(id) {
    None => None
    Some(mesh) =>
      match self.surface[id - 1] {
        Some(cached) if cached.geometry == mesh.geometry && mesh.geometry != 0UL =>
          Some(cached.report)
        _ => {
          let report = mesh_surface(mesh, self.quads[id - 1])
          if mesh.geometry != 0UL {
            self.surface[id - 1] = Some(TopologyCache::{
              geometry: mesh.geometry,
              report,
            })
          }
          Some(report)
        }
      }
  }
}
