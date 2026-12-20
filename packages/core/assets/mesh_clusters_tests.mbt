///|
// `count` triangles in a row along x, a hundredth apart and a unit tall, every vertex its
// own: the index buffer runs along the row, so a block is a stretch of it
fn cluster_strip(
  count : Int32,
  lift : Float,
) -> (FixedArray[Float], FixedArray[UInt32]) {
  let vertices = FixedArray::makei(count * 3 * MESH_VERTEX_FLOATS, fn(
    index : Int32,
  ) -> Float {
    let component = index % MESH_VERTEX_FLOATS
    let corner = index / MESH_VERTEX_FLOATS % 3
    let triangle = index / MESH_VERTEX_FLOATS / 3
    let across = if corner == 1 { 1.0F } else { 0.0F }
    let up = if corner == 2 { 1.0F } else { 0.0F }
    if component == 0 {
      (Float::from_int(triangle) + across) * 0.01F
    } else if component == 1 {
      lift + up
    } else if component == 5 {
      1.0F
    } else {
      0.0F
    }
  })
  let indices = FixedArray::makei(count * 3, fn(index : Int32) -> UInt32 {
    index.reinterpret_as_uint()
  })
  (vertices, indices)
}

///|
fn cluster_near(actual : Float, expected : Float) -> Bool {
  (actual - expected).abs() < 0.002F
}

///|
test "clusters: a mesh's blocks are made the first time two frames running ask by the same geometry, and kept while it stands still" {
  let store = MeshStore::new()
  let (vertices, indices) = cluster_strip(520, 0.0F)
  let id = store.upload(vertices, indices)
  // 1560 indices: two blocks, the second eight triangles long
  assert_eq(id, 1)
  // the frame that meets the geometry for the first time only notes it
  assert_eq(store.cluster_count(id), 0)
  // the next one reads them: two blocks, and their spheres
  assert_eq(store.cluster_count(id), 2)
  let blocks = store.clusters(id)
  assert_true(blocks is Some(_))
  let blocks = blocks.unwrap()
  assert_eq(blocks.blocks(), 2)
  // the second block is eight triangles long and half a unit tall: its sphere is the narrower
  assert_true(cluster_near(blocks.least(), 0.5016F))
  // as a frame reads them, through the store and without a thing made: two blocks, and their spheres
  assert_eq(store.cluster_count(id), 2)
  assert_eq(store.cluster_spheres().length(), 8)
  assert_true(cluster_near(store.cluster_least(), 0.5016F))
  assert_true(cluster_near(store.cluster_spheres()[7], 0.5016F))
  // the first block's box runs from x 0 to 5.12 and a unit up: its centre and half-diagonal
  let spheres = blocks.spheres()
  assert_true(cluster_near(spheres[0], 2.56F))
  assert_true(cluster_near(spheres[1], 0.5F))
  assert_true(cluster_near(spheres[2], 0.0F))
  assert_true(cluster_near(spheres[3], 2.6084F))
  // the second is the last eight triangles, from 5.12 to 5.20
  assert_true(cluster_near(spheres[4], 5.16F))
  assert_true(cluster_near(spheres[5], 0.5F))
  assert_true(cluster_near(spheres[7], 0.5016F))
  // kept while the geometry is the same
  assert_true(store.clusters(id) is Some(_))
  // moved, it is met for the first time again: noted, then taken
  let (moved, _) = cluster_strip(520, 0.5F)
  assert_eq(store.update(id, moved), ERR_NONE)
  assert_true(store.clusters(id) is None)
  let blocks = store.clusters(id)
  assert_true(blocks is Some(_))
  assert_true(cluster_near(blocks.unwrap().spheres()[1], 1.0F))
}

///|
test "clusters: a mesh that moves with every frame is never read by blocks, and one with less than two blocks never at all" {
  let store = MeshStore::new()
  let (vertices, indices) = cluster_strip(520, 0.0F)
  let id = store.upload(vertices, indices)
  for step in 0..<5 {
    // every frame meets a geometry for the first time, asks once, and the
    // next frame moves it
    assert_eq(store.cluster_count(id), 0)
    let (moved, _) = cluster_strip(520, Float::from_int(step + 1) * 0.25F)
    assert_eq(store.update(id, moved), ERR_NONE)
  }
  assert_eq(store.cluster_count(id), 0)
  let (few, order) = cluster_strip(3, 0.0F)
  let small = store.upload(few, order)
  assert_true(store.clusters(small) is None)
  assert_true(store.clusters(small) is None)
  assert_eq(store.cluster_count(small), 0)
}
