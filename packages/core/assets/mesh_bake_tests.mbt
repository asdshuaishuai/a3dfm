///|
fn bake_at(mesh : Mesh, index : Int32, axis : Int32) -> Float {
  mesh.vertices[index * MESH_VERTEX_FLOATS + axis]
}

///|
// every triangle in turn, by the intersection the cast uses: what the bvh's
// traversal has to agree with
fn bake_brute(
  hit : RayHit,
  mesh : Mesh,
  ox : Float,
  oy : Float,
  oz : Float,
  dx : Float,
  dy : Float,
  dz : Float,
  max : Float,
) -> Float {
  let mut best = max
  for triangle in 0..<(mesh.index_count() / 3) {
    let a = mesh.indices[triangle * 3].reinterpret_as_int()
    let b = mesh.indices[triangle * 3 + 1].reinterpret_as_int()
    let c = mesh.indices[triangle * 3 + 2].reinterpret_as_int()
    if ray_triangle(
        hit,
        ox,
        oy,
        oz,
        dx,
        dy,
        dz,
        bake_at(mesh, a, 0),
        bake_at(mesh, a, 1),
        bake_at(mesh, a, 2),
        bake_at(mesh, b, 0),
        bake_at(mesh, b, 1),
        bake_at(mesh, b, 2),
        bake_at(mesh, c, 0),
        bake_at(mesh, c, 1),
        bake_at(mesh, c, 2),
        0.0001F,
        best,
        0.00001F,
      ) {
      best = hit.t
    }
  }
  if best < max {
    best
  } else {
    -1.0F
  }
}

///|
// a wall in the z = 0 plane, a unit wider than the floor on each side, and
// a floor from z = 0.1 to z = 2.1: the floor stops a tenth of a unit short of
// the wall, so its near edge looks at a wall that towers over it and spans
// its whole width, and its far edge is out in the open
fn bake_corner_store() -> MeshStore {
  let builder = MeshBuilder::new()
  let f0 = builder.vertex(0.0F, 0.0F, 0.1F, 0.0F, 1.0F, 0.0F, 0.0F, 0.0F)
  let f1 = builder.vertex(2.0F, 0.0F, 0.1F, 0.0F, 1.0F, 0.0F, 1.0F, 0.0F)
  let f2 = builder.vertex(2.0F, 0.0F, 2.1F, 0.0F, 1.0F, 0.0F, 1.0F, 1.0F)
  let f3 = builder.vertex(0.0F, 0.0F, 2.1F, 0.0F, 1.0F, 0.0F, 0.0F, 1.0F)
  builder.quad(f0, f1, f2, f3)
  let w0 = builder.vertex(-1.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F)
  let w1 = builder.vertex(3.0F, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 3.0F, 0.0F)
  let w2 = builder.vertex(3.0F, 2.1F, 0.0F, 0.0F, 0.0F, 1.0F, 3.0F, 1.0F)
  let w3 = builder.vertex(-1.0F, 2.1F, 0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 1.0F)
  builder.quad(w0, w3, w2, w1)
  let (vertices, indices) = match builder.finish() {
    Ok(built) => built
    Err(code) => abort("corner mesh rejected: \{code}")
  }
  let store = MeshStore::new()
  ignore(store.upload(vertices, indices))
  store
}

///|
test "the bvh finds what a brute-force cast finds" {
  let store = MeshStore::new()
  let box = build_ok(
    store,
    MESH_BOX,
    [fixed(2.0F), fixed(2.0F), fixed(2.0F), 4, 4, 4],
    no_data(),
  )
  let sphere = build_ok(store, MESH_SPHERE, [fixed(1.0F), 24, 12], no_data())
  let stack : FixedArray[Int32] = FixedArray::make(BAKE_STACK, 0)
  let hit = RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
  for mesh in [box, sphere] {
    let bvh = bake_bvh(mesh)
    assert_true(bvh.count * BAKE_LEAF >= mesh.index_count() / 3)
    assert_true(bvh.count <= 2 * (mesh.index_count() / 3) - 1)
    let mut hits = 0
    for sample in 0..<400 {
      let ox = bake_random(7, sample, 0) * 6.0F - 3.0F
      let oy = bake_random(7, sample, 1) * 6.0F - 3.0F
      let oz = bake_random(7, sample, 2) * 6.0F - 3.0F
      let dx = bake_random(7, sample, 3) - 0.5F
      let dy = bake_random(7, sample, 4) - 0.5F
      let dz = bake_random(7, sample, 5) - 0.5F
      let length = (dx * dx + dy * dy + dz * dz).sqrt()
      let fast = bake_cast(
        mesh,
        bvh,
        stack,
        hit,
        ox,
        oy,
        oz,
        dx / length,
        dy / length,
        dz / length,
        8.0F,
      )
      let slow = bake_brute(
        hit,
        mesh,
        ox,
        oy,
        oz,
        dx / length,
        dy / length,
        dz / length,
        8.0F,
      )
      if slow < 0.0F {
        assert_true(fast < 0.0F)
      } else {
        hits += 1
        assert_true((fast - slow).abs() < 0.0001F)
      }
    }
    assert_true(hits > 10)
  }
}

///|
test "a ray along a face is stopped by the far side on its very edge, and not a step above it" {
  let store = MeshStore::new()
  let box = build_ok(
    store,
    MESH_BOX,
    [fixed(2.0F), fixed(2.0F), fixed(2.0F), 4, 4, 4],
    no_data(),
  )
  let mesh = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  let bvh = bake_bvh(mesh)
  let stack : FixedArray[Int32] = FixedArray::make(BAKE_STACK, 0)
  let hit = RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
  // along the top face toward the opposite face: it is met exactly on the edge
  // that face shares with the top
  let along = bake_cast(
    mesh,
    bvh,
    stack,
    hit,
    -1.0F,
    1.0F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    8.0F,
  )
  assert_true((along - 2.0F).abs() < 0.0001F)
  // a last bit above the top face is outside the box altogether: the bounds of
  // the tree stop that ray before any triangle is asked, as they should, since
  // the bake's tolerance is for the edges and vertices inside a mesh (a ray that
  // lands on a vertex by the symmetry of a mesh), not for its silhouette
  let hair = bake_cast(
    mesh,
    bvh,
    stack,
    hit,
    -1.0F,
    1.0000001F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    8.0F,
  )
  assert_true(hair < 0.0F)
  // a ten-thousandth above the top face there is nothing to meet
  let above = bake_cast(
    mesh,
    bvh,
    stack,
    hit,
    -1.0F,
    1.0001F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
    8.0F,
  )
  assert_true(above < 0.0F)
}

///|
test "occlusion is open on a plane and closed in a concave corner" {
  let store = MeshStore::new()
  let plane = build_ok(
    store,
    MESH_PLANE,
    [fixed(4.0F), fixed(4.0F), 8, 8],
    no_data(),
  )
  let plain = match store.get(plane.id) {
    Some(mesh) => mesh
    None => abort("plane missing")
  }
  let flat = bake_mesh(plain, BAKE_AO, 32, 3, 1.0F)
  for index in 0..<plain.vertex_count() {
    assert_true(flat.ao[index] > 0.97F)
    assert_true(flat.curvature[index] == 0.0F)
  }
  let corner = bake_corner_store()
  assert_eq(corner.bake(1, BAKE_AO, 32, 3, 1.0F), ERR_NONE)
  let baked = match corner.get(1) {
    Some(mesh) => mesh
    None => abort("corner mesh missing")
  }
  let fields = match baked.bake() {
    Some(fields) => fields
    None => abort("bake missing")
  }
  // the floor vertices 0.1 in front of the wall (0 and 1) see it; the far ones (2 and 3) do not
  // a tenth of a unit from a wall 2.1 high walls off half the hemisphere; 2.1
  // away the wall subtends less, about a seventh of it. To the resolution of 32 rays.
  assert_true(fields.ao[0] < 0.7F)
  assert_true(fields.ao[1] < 0.7F)
  assert_true(fields.ao[2] > 0.75F)
  assert_true(fields.ao[3] > 0.75F)
  // the same bake twice is the same bake
  ignore(corner.bake(1, BAKE_AO, 32, 3, 1.0F))
  let again = match corner.get(1) {
    Some(mesh) => mesh
    None => abort("corner mesh missing")
  }
  assert_eq(again.parameter_hash(), baked.parameter_hash())
  let other = match again.bake() {
    Some(fields) => fields
    None => abort("bake missing")
  }
  assert_eq(other.ao[0], fields.ao[0])
}

///|
test "thickness measures the way to the far side and curvature the sharpness" {
  let store = MeshStore::new()
  let box = build_ok(
    store,
    MESH_BOX,
    [fixed(1.0F), fixed(1.0F), fixed(1.0F), 4, 4, 4],
    no_data(),
  )
  assert_eq(
    store.bake(box.id, BAKE_THICKNESS | BAKE_CURVATURE, 8, 1, 2.0F),
    ERR_NONE,
  )
  let baked = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  let fields = match baked.bake() {
    Some(fields) => fields
    None => abort("bake missing")
  }
  let mut sharpest = 0.0F
  let mut flattest = 1.0F
  for index in 0..<box.vertex_count() {
    // the box is one unit wide, so the far side is one unit away through the solid
    assert_true((fields.thickness[index] - 1.0F).abs() < 0.05F)
    assert_true(fields.ao[index] == 1.0F)
    if fields.curvature[index] > sharpest {
      sharpest = fields.curvature[index]
    }
    if fields.curvature[index] < flattest {
      flattest = fields.curvature[index]
    }
  }
  assert_true(sharpest > 0.6F)
  assert_true(flattest < 0.01F)
  // a cap shorter than the way reports the cap
  ignore(store.bake(box.id, BAKE_THICKNESS, 8, 1, 0.5F))
  let capped = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  let capped_fields = match capped.bake() {
    Some(fields) => fields
    None => abort("bake missing")
  }
  assert_true(capped_fields.thickness[0] == 0.5F)
}

///|
test "the bake is part of the mesh content and follows an update" {
  let store = MeshStore::new()
  let box = build_ok(
    store,
    MESH_BOX,
    [fixed(1.0F), fixed(1.0F), fixed(1.0F), 2, 2, 2],
    no_data(),
  )
  let plain = box.parameter_hash()
  assert_eq(store.bake(box.id, 99, 8, 1, 1.0F), ERR_INVALID_VALUE)
  assert_eq(store.bake(box.id, BAKE_AO, 0, 1, 1.0F), ERR_INVALID_VALUE)
  assert_eq(store.bake(box.id, BAKE_AO, 8, 1, 0.0F), ERR_INVALID_VALUE)
  assert_eq(
    store.bake(box.id, BAKE_AO, MAX_BAKE_RAYS + 1, 1, 1.0F),
    ERR_INVALID_VALUE,
  )
  assert_eq(store.bake(64, BAKE_AO, 8, 1, 1.0F), ERR_NOT_FOUND)
  assert_eq(box.parameter_hash(), plain)
  assert_eq(store.bake(box.id, BAKE_THICKNESS, 8, 1, 2.0F), ERR_NONE)
  let baked = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  assert_not_eq(baked.parameter_hash(), plain)
  // the same bake again is the same content, a different one is not
  ignore(store.bake(box.id, BAKE_THICKNESS, 8, 1, 2.0F))
  let same = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  assert_eq(same.parameter_hash(), baked.parameter_hash())
  ignore(store.bake(box.id, BAKE_THICKNESS, 8, 2, 2.0F))
  let other = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  assert_not_eq(other.parameter_hash(), baked.parameter_hash())
  // doubling the geometry doubles the thickness it is baked with
  let moved = FixedArray::makei(box.vertices.length(), fn(
    index : Int32,
  ) -> Float {
    if index % MESH_VERTEX_FLOATS < 3 {
      box.vertices[index] * 2.0F
    } else {
      box.vertices[index]
    }
  })
  assert_eq(store.update(box.id, moved), ERR_NONE)
  let grown = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  let fields = match grown.bake() {
    Some(fields) => fields
    None => abort("bake missing after update")
  }
  assert_true(fields.rays == 8)
  assert_true((fields.thickness[0] - 2.0F).abs() < 0.05F)
  // clearing the bake clears it from the content hash
  assert_eq(store.bake(box.id, 0, 8, 2, 2.0F), ERR_NONE)
  let cleared = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  assert_true(cleared.bake() is None)
  assert_eq(cleared.parameter_hash(), mesh_hash(moved, box.indices))
}

///|
test "a rebuilt spec finds the mesh it baked, coloured or skinned" {
  let store = MeshStore::new()
  let params = [fixed(1.0F), fixed(1.0F), fixed(1.0F), 2, 2, 2]
  let box = build_ok(store, MESH_BOX, params, no_data())
  assert_eq(store.build(MESH_BOX, build_params(params), no_data()), box.id)
  ignore(store.bake(box.id, BAKE_THICKNESS, 8, 1, 2.0F))
  let colours = FixedArray::makei(box.vertex_count(), fn(_ : Int32) -> Int32 {
    0xFF0000FF
  })
  assert_eq(store.set_colours(box.id, colours), ERR_NONE)
  let bones : FixedArray[Int32] = [7]
  let skin = FixedArray::makei(2 * box.vertex_count(), fn(
    index : Int32,
  ) -> Int32 {
    if index % 2 == 0 {
      0
    } else {
      0x01
    }
  })
  assert_eq(store.set_skin(box.id, bones, skin), ERR_NONE)
  // the record's own hash moved with every one of them: the spec still finds it
  let again = build_ok(store, MESH_BOX, params, no_data())
  assert_eq(again.id, box.id)
  assert_eq(store.count, 1)
  assert_true(again.bake() is Some(_))
  assert_eq(again.colours.length(), box.vertex_count())
  assert_eq(again.bones()[0], 7)
  // geometry that moved is its own mesh
  let moved = FixedArray::makei(box.vertices.length(), fn(
    index : Int32,
  ) -> Float {
    if index % MESH_VERTEX_FLOATS < 3 {
      box.vertices[index] * 2.0F
    } else {
      box.vertices[index]
    }
  })
  assert_eq(store.update(box.id, moved), ERR_NONE)
  let other = build_ok(store, MESH_BOX, params, no_data())
  assert_true(other.id != box.id)
}

///|
test "clearing the skins lets every skin go and leaves the rest of what a mesh wears" {
  let store = MeshStore::new()
  let params = [fixed(1.0F), fixed(1.0F), fixed(1.0F), 2, 2, 2]
  let box = build_ok(store, MESH_BOX, params, no_data())
  ignore(store.bake(box.id, BAKE_THICKNESS, 8, 1, 2.0F))
  let colours = FixedArray::makei(box.vertex_count(), fn(_ : Int32) -> Int32 {
    0xFF0000FF
  })
  assert_eq(store.set_colours(box.id, colours), ERR_NONE)
  let skin = FixedArray::makei(2 * box.vertex_count(), fn(
    index : Int32,
  ) -> Int32 {
    if index % 2 == 0 {
      0
    } else {
      0x01
    }
  })
  assert_eq(store.set_skin(box.id, [7], skin), ERR_NONE)
  // a second mesh, skinned too, and a third that never was
  let bar = build_ok(
    store,
    MESH_BOX,
    [fixed(0.5F), fixed(2.0F), fixed(0.5F), 2, 2, 2],
    no_data(),
  )
  assert_eq(
    store.set_skin(
      bar.id,
      [7],
      FixedArray::makei(2 * bar.vertex_count(), fn(index : Int32) -> Int32 {
        if index % 2 == 0 {
          0
        } else {
          0x01
        }
      }),
    ),
    ERR_NONE,
  )
  let plain = build_ok(store, MESH_SPHERE, [fixed(1.0F), 24, 12], no_data())
  // the same box, worn the same way but rigid, in a store of its own
  let reference = MeshStore::new()
  let twin = build_ok(reference, MESH_BOX, params, no_data())
  ignore(reference.bake(twin.id, BAKE_THICKNESS, 8, 1, 2.0F))
  assert_eq(reference.set_colours(twin.id, colours), ERR_NONE)
  let changes = store.changes()
  assert_eq(store.clear_skins(), 2)
  assert_true(store.changes() > changes)
  for id in [box.id, bar.id, plain.id] {
    let mesh = match store.get(id) {
      Some(mesh) => mesh
      None => abort("mesh missing")
    }
    assert_false(mesh.is_skinned())
  }
  let after = match store.get(box.id) {
    Some(mesh) => mesh
    None => abort("box missing")
  }
  // the bake and the colours are what the mesh wears by content, and stay
  assert_true(after.bake() is Some(_))
  assert_eq(after.colours().length(), box.vertex_count())
  assert_eq(after.parameter_hash(), mesh_hash_of(reference, twin.id))
  // nothing left to let go
  assert_eq(store.clear_skins(), 0)
}

///|
fn mesh_hash_of(store : MeshStore, id : Int32) -> UInt64 {
  match store.get(id) {
    Some(mesh) => mesh.parameter_hash()
    None => 0UL
  }
}
