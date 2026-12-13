///|
fn subdiv_build(
  store : MeshStore,
  kind : Int32,
  values : Array[Int32],
) -> Int32 raise {
  let id = store.build(kind, build_params(values), no_data())
  assert_true(id > 0)
  id
}

///|
fn subdiv_mesh(store : MeshStore, id : Int32) -> Mesh {
  match store.get(id) {
    Some(mesh) => mesh
    None => abort("missing mesh")
  }
}

///|
fn subdiv_report(store : MeshStore, id : Int32) -> MeshTopology {
  match store.topology(id) {
    Some(report) => report
    None => abort("missing topology")
  }
}

///|
fn subdiv_place(mesh : Mesh, vertex : Int32, axis : Int32) -> Float {
  mesh.vertices[vertex * MESH_VERTEX_FLOATS + axis]
}

///|
test "the weld joins a builder's seam copies and keeps apart what is apart" {
  let store = MeshStore::new()
  let sphere = subdiv_mesh(
    store,
    subdiv_build(store, MESH_SPHERE, [fixed(1.0F), 8, 4]),
  )
  let count = sphere.vertex_count()
  assert_eq(count, 5 * 9)
  let (weld, classes) = mesh_weld(sphere.vertices, count)
  assert_eq(classes, 3 * 8 + 2)
  for column in 0..<=8 {
    assert_eq(weld[column], weld[0])
    assert_eq(weld[4 * 9 + column], weld[4 * 9])
  }
  for row in 1..<4 {
    assert_eq(weld[row * 9 + 8], weld[row * 9])
    for column in 1..<8 {
      assert_not_eq(weld[row * 9 + column], weld[row * 9])
    }
  }

  // a tenth of the tolerance apart on either side of a cell edge is one place,
  // a hundredth of the extent apart is two
  let places = floats([
    0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.999995F, 0.0F, 0.0F, 0.0F,
    0.0F, 0.0F, 0.0F, 0.0F, 0.999F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.9999955F,
    0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F,
  ])
  let (joined, apart) = mesh_weld(places, 4)
  assert_eq(apart, 3)
  assert_eq(joined[0], 0)
  assert_eq(joined[1], 1)
  assert_eq(joined[2], 2)
  assert_eq(joined[3], 1)

  // a small mesh far from the origin: two copies the format keeps one step
  // apart are still one place, and a hundredth away is another
  let far = floats([
    16.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F, 16.000002F, 0.0F, 0.0F, 0.0F,
    1.0F, 0.0F, 0.0F, 1.0F, 0.0F, 16.01F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.5F, 0.0F,
  ])
  let (reached, far_classes) = mesh_weld(far, 3)
  assert_eq(far_classes, 2)
  assert_eq(reached[0], reached[1])
  assert_not_eq(reached[0], reached[2])
}

///|
test "a closed primitive reports closed and stays closed through subdivision" {
  let store = MeshStore::new()
  let cube = subdiv_build(store, MESH_BOX, [
    fixed(2.0F),
    fixed(2.0F),
    fixed(2.0F),
    1,
    1,
    1,
  ])
  let box_before = subdiv_report(store, cube)
  assert_true(box_before.watertight)
  assert_true(box_before.manifold)
  assert_eq(box_before.vertices, 8)
  assert_eq(box_before.edges, 18)
  assert_eq(box_before.triangles, 12)
  assert_eq(box_before.valence_max, 6)

  let ball = subdiv_build(store, MESH_SPHERE, [fixed(1.0F), 8, 4])
  let ring = subdiv_build(store, MESH_TORUS, [fixed(1.0F), fixed(0.25F), 8, 4])
  let cylinder = subdiv_build(store, MESH_CYLINDER, [
    fixed(1.0F),
    fixed(1.0F),
    fixed(2.0F),
    8,
    1,
    1,
  ])
  for (cage, genus) in [(cube, 2), (ball, 2), (ring, 0), (cylinder, 2)] {
    let before = subdiv_report(store, cage)
    assert_true(before.watertight)
    assert_true(before.manifold)
    assert_eq(before.boundary_edges, 0)
    assert_eq(before.nonmanifold_edges, 0)
    for levels in 1..<=3 {
      let made = store.subdivide(cage, levels)
      assert_true(made > 0)
      let after = subdiv_report(store, made)
      assert_true(after.watertight)
      assert_true(after.manifold)
      assert_eq(after.boundary_edges, 0)
      assert_eq(after.nonmanifold_edges, 0)
      // every triangle of the cage becomes three quads, and every step turns
      // a face into as many quads as it has sides
      let growth = match levels {
        1 => 3
        2 => 12
        _ => 48
      }
      assert_eq(after.quads, before.triangles * growth)
      assert_eq(after.triangles, after.quads * 2)
      // Euler on the quads: the diagonals are not edges of the quad mesh
      assert_eq(
        after.quads - (after.edges - after.triangles / 2) + after.vertices,
        genus,
      )
    }
  }
}

///|
test "a subdivided sphere stays inside its cage and flat stays flat" {
  let store = MeshStore::new()
  let ball = subdiv_build(store, MESH_SPHERE, [fixed(1.0F), 8, 4])
  for levels in 1..<=3 {
    let mesh = subdiv_mesh(store, store.subdivide(ball, levels))
    let mut worst = 0.0F
    for vertex in 0..<mesh.vertex_count() {
      let x = subdiv_place(mesh, vertex, 0)
      let y = subdiv_place(mesh, vertex, 1)
      let z = subdiv_place(mesh, vertex, 2)
      let radius = (x * x + y * y + z * z).sqrt()
      // every rule is a convex combination, so no vertex leaves the cage's ball
      worst = if radius > worst { radius } else { worst }
      assert_true(radius <= 1.0F + 0.00001F)
      let normal = (subdiv_place(mesh, vertex, 3) *
      subdiv_place(mesh, vertex, 3) +
      subdiv_place(mesh, vertex, 4) * subdiv_place(mesh, vertex, 4) +
      subdiv_place(mesh, vertex, 5) * subdiv_place(mesh, vertex, 5)).sqrt()
      assert_true(near(normal, 1.0F, 0.0001F))
      // the normal points out of the cage, the way the builders' own do
      assert_true(
        x * subdiv_place(mesh, vertex, 3) +
        y * subdiv_place(mesh, vertex, 4) +
        z * subdiv_place(mesh, vertex, 5) >
        0.0F,
      )
    }
    assert_true(worst > 0.5F && worst < 1.0F)
  }

  let sheet = subdiv_build(store, MESH_PLANE, [fixed(2.0F), fixed(2.0F), 4, 4])
  let flat = subdiv_mesh(store, store.subdivide(sheet, 3))
  let report = subdiv_report(store, store.subdivide(sheet, 3))
  assert_eq(report.boundary_edges, 4 * (4 * 8))
  for vertex in 0..<flat.vertex_count() {
    let x = subdiv_place(flat, vertex, 0)
    let y = subdiv_place(flat, vertex, 1)
    let z = subdiv_place(flat, vertex, 2)
    assert_true(mesh_abs(y) < 0.000001F)
    assert_true(mesh_abs(x) <= 1.0F + 0.000001F)
    assert_true(mesh_abs(z) <= 1.0F + 0.000001F)
  }
}

///|
fn subdiv_on_ring(v : Float) -> Bool {
  near(v, 0.25F, 0.000001F) ||
  near(v, 0.5F, 0.000001F) ||
  near(v, 0.75F, 0.000001F)
}

///|
test "a seam stays in uv and leaves the surface" {
  let store = MeshStore::new()
  let ball = subdiv_build(store, MESH_SPHERE, [fixed(1.0F), 8, 4])
  let made = store.subdivide(ball, 1)
  let mesh = subdiv_mesh(store, made)
  let count = mesh.vertex_count()
  let report = subdiv_report(store, made)
  assert_true(report.watertight)
  assert_true(report.vertices < count)
  let mut seams = 0
  let mut copies = 0
  for vertex in 0..<count {
    let u = subdiv_place(mesh, vertex, 6)
    let v = subdiv_place(mesh, vertex, 7)
    // a ring's vertex on the meridian: the seam's two sides meet here
    let on_seam = subdiv_on_ring(v) &&
      (near(u, 0.0F, 0.000001F) || near(u, 1.0F, 0.000001F))
    let mut twin = 0
    for candidate in 0..<count {
      let same_place = candidate != vertex &&
        subdiv_place(mesh, candidate, 0) == subdiv_place(mesh, vertex, 0) &&
        subdiv_place(mesh, candidate, 1) == subdiv_place(mesh, vertex, 1) &&
        subdiv_place(mesh, candidate, 2) == subdiv_place(mesh, vertex, 2)
      if !same_place {
        continue
      }
      copies += 1
      // one normal per place, so the seam does not shade as a crease
      for axis in 3..<=5 {
        assert_true(
          subdiv_place(mesh, candidate, axis) ==
          subdiv_place(mesh, vertex, axis),
        )
      }
      if on_seam {
        // the fan at a pole takes its last wedge from u 0.875 to 1, so the ring
        // next to it lands a sixty-fourth short of the far side; the middle
        // ring has the far side exactly
        let slack = if near(v, 0.5F, 0.000001F) { 0.000001F } else { 0.015626F }
        assert_true(near(subdiv_place(mesh, candidate, 6), 1.0F - u, slack))
        assert_true(near(subdiv_place(mesh, candidate, 7), v, 0.000001F))
        twin += 1
      }
    }
    if on_seam {
      assert_eq(twin, 1)
      seams += 1
    }
  }
  // one stored vertex on each ring's far side, and two on the middle ring
  assert_eq(seams, 4)
  assert_true(copies > seams)
}

///|
test "the same cage gives the same mesh twice, welded or not" {
  let tetrahedron = floats([
    1.0F,
    1.0F,
    1.0F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    0.0F,
    1.0F,
    -1.0F,
    -1.0F,
    0.0F,
    1.0F,
    0.0F,
    0.25F,
    0.0F,
    -1.0F,
    1.0F,
    -1.0F,
    0.0F,
    1.0F,
    0.0F,
    0.5F,
    0.0F,
    -1.0F,
    -1.0F,
    1.0F,
    0.0F,
    1.0F,
    0.0F,
    0.75F,
    0.0F,
  ])
  let faces = FixedArray::makei(12, fn(index : Int32) -> UInt32 {
    [0, 2, 1, 0, 1, 3, 0, 3, 2, 1, 2, 3][index].reinterpret_as_uint()
  })
  let first = MeshStore::new()
  let second = MeshStore::new()
  let left = first.upload(tetrahedron, faces)
  let right = second.upload(tetrahedron, faces)
  let a = subdiv_mesh(first, first.subdivide(left, 2))
  let b = subdiv_mesh(second, second.subdivide(right, 2))
  assert_eq(a.vertex_count(), b.vertex_count())
  assert_eq(a.index_count(), b.index_count())
  for index in 0..<a.vertices.length() {
    assert_eq(
      a.vertices[index].reinterpret_as_uint(),
      b.vertices[index].reinterpret_as_uint(),
    )
  }
  for index in 0..<a.indices.length() {
    assert_eq(a.indices[index], b.indices[index])
  }
  let report = subdiv_report(first, first.subdivide(left, 2))
  assert_true(report.watertight)
  assert_eq(report.boundary_edges, 0)
  assert_eq(report.vertices, a.vertex_count())
}
