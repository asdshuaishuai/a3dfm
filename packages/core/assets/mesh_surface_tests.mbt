///|
fn surface_report(store : MeshStore, id : Int32) -> MeshTopology {
  match store.topology(id) {
    Some(report) => report
    None => abort("the mesh has no topology")
  }
}

///|
// eight floats a vertex, with its normal up
fn surface_vertex(x : Float, y : Float, z : Float) -> Array[Float] {
  [x, y, z, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F]
}

///|
fn surface_upload(
  store : MeshStore,
  vertices : Array[Array[Float]],
  indices : Array[Int32],
) -> Int32 raise {
  let flat = FixedArray::makei(vertices.length() * 8, fn(
    index : Int32,
  ) -> Float {
    vertices[index / 8][index % 8]
  })
  let corners = FixedArray::makei(indices.length(), fn(
    index : Int32,
  ) -> UInt32 {
    indices[index].reinterpret_as_uint()
  })
  let id = store.upload(flat, corners)
  assert_true(id > 0)
  id
}

///|
// a cube of two units with its faces wound outward; the last one is wound the
// other way when `flip_last` is set
fn surface_cube(flip_last : Bool) -> (Array[Array[Float]], Array[Int32]) {
  let p = [
    [-1.0F, -1.0F, -1.0F],
    [1.0F, -1.0F, -1.0F],
    [1.0F, 1.0F, -1.0F],
    [-1.0F, 1.0F, -1.0F],
    [-1.0F, -1.0F, 1.0F],
    [1.0F, -1.0F, 1.0F],
    [1.0F, 1.0F, 1.0F],
    [-1.0F, 1.0F, 1.0F],
  ]
  let faces = [
    [0, 3, 2, 1],
    [4, 5, 6, 7],
    [0, 1, 5, 4],
    [1, 2, 6, 5],
    [2, 3, 7, 6],
    [3, 0, 4, 7],
  ]
  let indices : Array[Int32] = []
  for at in 0..<faces.length() {
    let f = faces[at]
    if flip_last && at == faces.length() - 1 {
      indices.push(f[0])
      indices.push(f[2])
      indices.push(f[1])
      indices.push(f[0])
      indices.push(f[3])
      indices.push(f[2])
    } else {
      indices.push(f[0])
      indices.push(f[1])
      indices.push(f[2])
      indices.push(f[0])
      indices.push(f[2])
      indices.push(f[3])
    }
  }
  (p.map(fn(q) { surface_vertex(q[0], q[1], q[2]) }), indices)
}

///|
fn surface_close(a : Float, b : Float) -> Bool {
  let larger = if a.abs() > b.abs() { a.abs() } else { b.abs() }
  (a - b).abs() <= 0.0001F * (if larger > 1.0F { larger } else { 1.0F })
}

///|
// every field of two reports against each other
fn surface_same(left : MeshTopology, right : MeshTopology) -> Unit raise {
  assert_eq(left.vertices, right.vertices)
  assert_eq(left.triangles, right.triangles)
  assert_eq(left.quads, right.quads)
  assert_eq(left.edges, right.edges)
  assert_eq(left.boundary_edges, right.boundary_edges)
  assert_eq(left.nonmanifold_edges, right.nonmanifold_edges)
  assert_eq(left.valence_max, right.valence_max)
  assert_eq(left.valence_sum, right.valence_sum)
  assert_eq(left.watertight, right.watertight)
  assert_eq(left.manifold, right.manifold)
  assert_eq(left.winding_conflicts, right.winding_conflicts)
  assert_eq(left.nonmanifold_vertices, right.nonmanifold_vertices)
  assert_eq(left.degenerate_triangles, right.degenerate_triangles)
  assert_eq(left.sliver_triangles, right.sliver_triangles)
  assert_eq(left.worst_quality, right.worst_quality)
  assert_eq(left.components, right.components)
  assert_eq(left.closed_components, right.closed_components)
  assert_eq(left.genus, right.genus)
  assert_eq(left.signed_volume, right.signed_volume)
  assert_eq(left.tolerance, right.tolerance)
}

///|
test "the closed built-in shapes close into the genus they have" {
  let store = MeshStore::new()
  let square = floats([
    1.0F,
    0.0F,
    1.0F,
    1.0F,
    0.0F,
    -1.0F,
    -1.0F,
    0.0F,
    -1.0F,
    -1.0F,
    0.0F,
    1.0F,
  ])
  let outline = floats([
    0.0F, 0.0F, 1.5F, 0.0F, 1.5F, 0.8F, 0.8F, 0.8F, 0.8F, 1.6F, 0.0F, 1.6F,
  ])
  let shapes = [
    (
      "a box",
      MESH_BOX,
      [fixed(1.0F), fixed(1.0F), fixed(1.0F), 2, 2, 2],
      no_data(),
      0,
    ),
    ("a sphere", MESH_SPHERE, [fixed(1.0F), 16, 8], no_data(), 0),
    ("a torus", MESH_TORUS, [fixed(1.0F), fixed(0.35F), 16, 8], no_data(), 1),
    ("a capsule", MESH_CAPSULE, [fixed(0.5F), fixed(1.2F), 16, 4], no_data(), 0),
    (
      "a tube that closes on itself",
      MESH_TUBE,
      [fixed(0.2F), 12, 1, 0],
      square,
      1,
    ),
    ("an extrusion", MESH_EXTRUDE, [fixed(0.5F)], outline, 0),
  ]
  for (_name, kind, values, data, genus) in shapes {
    let mesh = build_ok(store, kind, values, data)
    let report = surface_report(store, mesh.id)
    assert_true(report.watertight)
    assert_true(report.manifold)
    assert_eq(report.winding_conflicts, 0)
    assert_eq(report.degenerate_triangles, 0)
    assert_eq(report.boundary_edges, 0)
    assert_eq(report.components, 1)
    assert_eq(report.closed_components, 1)
    assert_eq(report.genus, genus)
  }
  // the extrusion is its polygon times its height, to the last bit of the sum
  let extrusion = build_ok(store, MESH_EXTRUDE, [fixed(0.5F)], outline)
  assert_true(
    surface_close(surface_report(store, extrusion.id).signed_volume, 0.92F),
  )
  // a cube from its eight corners is eight units inside
  let (corners, indices) = surface_cube(false)
  let cube = surface_upload(store, corners, indices)
  let report = surface_report(store, cube)
  assert_eq(report.genus, 0)
  assert_true(surface_close(report.signed_volume, 8.0F))
  assert_eq(report.vertices, 8)
  assert_eq(report.edges, 18)
}

///|
test "an open shape has no genus, and every closed component counts" {
  let store = MeshStore::new()
  let plane = build_ok(
    store,
    MESH_PLANE,
    [fixed(2.0F), fixed(2.0F), 2, 2],
    no_data(),
  )
  let open = surface_report(store, plane.id)
  assert_eq(open.genus, -1)
  assert_eq(open.closed_components, 0)
  assert_eq(open.components, 1)
  assert_true(open.boundary_edges > 0)
  assert_false(open.watertight)
  let cylinder = build_ok(
    store,
    MESH_CYLINDER,
    [fixed(0.6F), fixed(0.6F), fixed(1.4F), 16, 2, 0],
    no_data(),
  )
  let tube = surface_report(store, cylinder.id)
  assert_eq(tube.genus, -1)
  assert_eq(tube.closed_components, 0)
  assert_eq(tube.boundary_edges, 32)
  // two cubes in one mesh: two closed components of no genus
  let (corners, indices) = surface_cube(false)
  let far = corners.map(fn(v) {
    [v[0] + 5.0F, v[1], v[2], v[3], v[4], v[5], v[6], v[7]]
  })
  let all : Array[Array[Float]] = []
  let all_indices : Array[Int32] = []
  for v in corners {
    all.push(v)
  }
  for v in far {
    all.push(v)
  }
  for i in indices {
    all_indices.push(i)
  }
  for i in indices {
    all_indices.push(i + 8)
  }
  let both = surface_upload(store, all, all_indices)
  let pair = surface_report(store, both)
  assert_eq(pair.components, 2)
  assert_eq(pair.closed_components, 2)
  assert_eq(pair.genus, 0)
  assert_true(surface_close(pair.signed_volume, 16.0F))
}

///|
test "a face turned inside out, a bow tie, a book's spine and slivers are told apart" {
  let store = MeshStore::new()
  let flat = [
    surface_vertex(0.0F, 0.0F, 0.0F),
    surface_vertex(1.0F, 0.0F, 0.0F),
    surface_vertex(1.0F, 0.0F, 1.0F),
    surface_vertex(0.0F, 0.0F, 1.0F),
  ]
  // a square of two triangles wound the same way, and one of them turned
  let sound = surface_upload(store, flat, [0, 1, 2, 0, 2, 3])
  let quad = surface_report(store, sound)
  assert_eq(quad.winding_conflicts, 0)
  assert_eq(quad.boundary_edges, 4)
  assert_eq(quad.edges, 5)
  let turned = surface_upload(store, flat, [0, 1, 2, 0, 3, 2])
  assert_eq(surface_report(store, turned).winding_conflicts, 1)
  // copies of the two places the triangles share are one place each
  let copied = [
    surface_vertex(0.0F, 0.0F, 0.0F),
    surface_vertex(1.0F, 0.0F, 0.0F),
    surface_vertex(1.0F, 0.0F, 1.0F),
    surface_vertex(0.0F, 0.0F, 0.0F),
    surface_vertex(1.0F, 0.0F, 1.0F),
    surface_vertex(0.0F, 0.0F, 1.0F),
  ]
  let welded = surface_upload(store, copied, [0, 1, 2, 3, 4, 5])
  surface_same(surface_report(store, welded), quad)
  // a cube with one face wound inward: the four edges of that face are run
  // twice the same way
  let (flipped, indices) = surface_cube(true)
  let cube = surface_upload(store, flipped, indices)
  let report = surface_report(store, cube)
  assert_eq(report.winding_conflicts, 4)
  assert_eq(report.genus, 0)
  assert_true(report.signed_volume < 6.0F)
  // a bow tie: two triangles that share a place and no edge
  let bow = surface_upload(
    store,
    [
      surface_vertex(0.0F, 0.0F, 0.0F),
      surface_vertex(1.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 0.0F, 1.0F),
      surface_vertex(-1.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 0.0F, -1.0F),
    ],
    [0, 1, 2, 0, 3, 4],
  )
  let knot = surface_report(store, bow)
  assert_eq(knot.nonmanifold_vertices, 1)
  assert_eq(knot.nonmanifold_edges, 0)
  assert_false(knot.manifold)
  assert_eq(knot.genus, -1)
  // three pages on one spine
  let book = surface_upload(
    store,
    [
      surface_vertex(0.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 0.0F, 1.0F),
      surface_vertex(1.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 1.0F, 0.0F),
      surface_vertex(0.0F, -1.0F, 1.0F),
    ],
    [0, 1, 2, 1, 0, 3, 0, 1, 4],
  )
  let spine = surface_report(store, book)
  assert_eq(spine.nonmanifold_edges, 1)
  assert_eq(spine.nonmanifold_vertices, 2)
  // two slivers, a hundredth wide
  let thin = surface_upload(
    store,
    [
      surface_vertex(0.0F, 0.0F, 0.0F),
      surface_vertex(1.0F, 0.0F, 0.0F),
      surface_vertex(0.5F, 0.0F, 0.01F),
      surface_vertex(2.0F, 0.0F, 0.0F),
      surface_vertex(2.5F, 0.0F, 0.01F),
    ],
    [0, 1, 2, 1, 3, 4],
  )
  let slivers = surface_report(store, thin)
  assert_eq(slivers.sliver_triangles, 2)
  assert_true(slivers.worst_quality < 0.01F)
  // a triangle with two corners at one place has no area and is not an edge
  let collapsed = surface_upload(
    store,
    [
      surface_vertex(0.0F, 0.0F, 0.0F),
      surface_vertex(1.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 1.0F, 0.0F),
      surface_vertex(0.0F, 0.0F, 0.0F),
    ],
    [0, 1, 2, 0, 3, 2],
  )
  let flat_triangle = surface_report(store, collapsed)
  assert_eq(flat_triangle.degenerate_triangles, 1)
  assert_eq(flat_triangle.edges, 3)
  assert_eq(flat_triangle.boundary_edges, 3)
  assert_eq(flat_triangle.winding_conflicts, 0)
}

///|
test "the classes of a weld do not depend on the order the vertices come in" {
  let store = MeshStore::new()
  // three places in a line, each within the tolerance of the next and the
  // first not within it of the last: one class either way round
  let forward = floats([
    0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.75F, 0.0F, 0.0F, 0.0F, 0.0F,
    0.0F, 0.0F, 0.0F, 1.5F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F,
  ])
  let backward = floats([
    1.5F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.75F, 0.0F, 0.0F, 0.0F, 0.0F,
    0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F,
  ])
  let (a, classes) = surface_weld(forward, 3, 0.0F, 0.0F, 0.0F, 1.0F)
  let (b, again) = surface_weld(backward, 3, 0.0F, 0.0F, 0.0F, 1.0F)
  assert_eq(classes, 1)
  assert_eq(again, 1)
  assert_eq(a[0], a[1])
  assert_eq(a[1], a[2])
  assert_eq(b[0], b[1])
  assert_eq(b[1], b[2])
  // the report of a built mesh with seams, read again from the same vertices
  // in another order
  let sphere = build_ok(store, MESH_SPHERE, [fixed(1.0F), 16, 8], no_data())
  let torus = build_ok(
    store,
    MESH_TORUS,
    [fixed(1.0F), fixed(0.35F), 16, 8],
    no_data(),
  )
  let lathe = build_ok(
    store,
    MESH_LATHE,
    [16, fixed(6.28F), 1],
    floats([
      0.0F, 0.0F, 0.5F, 0.0F, 0.9F, 0.5F, 0.6F, 1.0F, 0.1F, 1.2F, 0.0F, 1.2F,
    ]),
  )
  for mesh in [sphere, torus, lathe] {
    let count = mesh.vertex_count()
    // every vertex to another place: the last one first
    let order = FixedArray::makei(count, fn(index : Int32) -> Int32 {
      count - 1 - index
    })
    let seen = FixedArray::make(count, 0)
    for index in 0..<count {
      seen[order[index]] += 1
    }
    for index in 0..<count {
      assert_eq(seen[index], 1)
    }
    let vertices = FixedArray::makei(count * MESH_VERTEX_FLOATS, fn(
      index : Int32,
    ) -> Float {
      mesh.vertices[order[index / MESH_VERTEX_FLOATS] * MESH_VERTEX_FLOATS +
      index % MESH_VERTEX_FLOATS]
    })
    let place_of = FixedArray::makei(count, fn(_ : Int32) -> Int32 { 0 })
    for index in 0..<count {
      place_of[order[index]] = index
    }
    let indices = FixedArray::makei(mesh.index_count(), fn(
      index : Int32,
    ) -> UInt32 {
      place_of[mesh.indices[index].reinterpret_as_int()].reinterpret_as_uint()
    })
    let id = store.upload(vertices, indices)
    assert_true(id > 0)
    surface_same(surface_report(store, id), surface_report(store, mesh.id))
  }
}

///|
test "the report is read once for a geometry, and again for the next one" {
  let store = MeshStore::new()
  let (corners, indices) = surface_cube(false)
  let id = surface_upload(store, corners, indices)
  let first = surface_report(store, id)
  surface_same(surface_report(store, id), first)
  // the same cube again is the same report
  let again = surface_upload(store, corners, indices)
  surface_same(surface_report(store, again), first)
  // two corners brought onto one place: a different geometry, a different report
  let moved = FixedArray::makei(corners.length() * 8, fn(
    index : Int32,
  ) -> Float {
    corners[index / 8][index % 8]
  })
  for axis in 0..<8 {
    moved[7 * 8 + axis] = moved[6 * 8 + axis]
  }
  assert_eq(store.update(id, moved), ERR_NONE)
  let collapsed = surface_report(store, id)
  assert_true(collapsed.degenerate_triangles > 0)
  // two faces have collapsed onto an edge, and the cube is still closed
  assert_eq(collapsed.degenerate_triangles, 2)
  assert_eq(collapsed.vertices, 7)
  assert_true(collapsed.watertight)
  // the other copy was not touched
  surface_same(surface_report(store, again), first)
}

///|
// A vertex in the middle of a welding cell reaches three cells on that axis, not two: the
// tolerance either way lies on a boundary, and the rounding of the sum and of the difference
// takes a side each. The probes of such a vertex were written past the eight kept for it —
// past the array, when it was the last vertex of a mesh (a chart cut from a tube 4.8 high
// with its rows 0.15 apart has trapped here)
test "a vertex in the middle of a welding cell reaches three cells, and welds all the same" {
  // 4.8 high: the tolerance is 0.000048 and a cell 0.000096 wide, so 0.45 is the middle of
  // one, and a vertex there reaches from one cell to the one two beyond it
  let line = floats([
    0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 4.8F, 0.0F, 0.0F, 1.0F,
    0.0F, 0.0F, 0.0F,
  ])
  let (low_x, low_y, low_z, tolerance) = mesh_weld_span(line, 2)
  let width = tolerance * 2.0F
  let (from_y, to_y) = mesh_weld_reach(0.45F, low_y, tolerance, width)
  assert_eq(to_y - from_y, 2)
  let (from_x, to_x) = mesh_weld_reach(0.1F, low_x, tolerance, width)
  assert_eq(to_x - from_x, 1)
  // a copy of that vertex a little below it is one place with it, whichever cells each
  // reaches
  let (weld, classes) = surface_weld(
    floats([
      0.1F, 0.44998F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 0.1F, 0.45F, 0.0F, 0.0F,
      1.0F, 0.0F, 0.0F, 0.0F,
    ]),
    2,
    low_x,
    low_y,
    low_z,
    tolerance,
  )
  assert_eq(classes, 1)
  assert_eq(weld[0], weld[1])
  // and through the store, with the vertex in the middle of the cell the last of the mesh
  let store = MeshStore::new()
  let id = surface_upload(
    store,
    [
      surface_vertex(0.0F, 0.0F, 0.0F),
      surface_vertex(1.0F, 0.0F, 0.0F),
      surface_vertex(0.0F, 4.8F, 0.0F),
      surface_vertex(0.1F, 0.44998F, 0.0F),
      surface_vertex(0.25F, 0.1F, 0.0F),
      surface_vertex(0.1F, 0.45F, 0.0F),
    ],
    [0, 1, 2, 3, 4, 5],
  )
  let report = surface_report(store, id)
  // the second face has two corners on one place: it is counted, and left out of the rest
  assert_eq(report.vertices, 5)
  assert_eq(report.triangles, 2)
  assert_eq(report.degenerate_triangles, 1)
  assert_eq(report.edges, 3)
  assert_eq(report.boundary_edges, 3)
}
