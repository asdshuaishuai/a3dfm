///|
fn build_params(values : Array[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(MESH_BUILD_PARAM_WORDS, fn(index : Int32) -> Int32 {
    if index < values.length() {
      values[index]
    } else {
      0
    }
  })
}

///|
fn fixed(value : Float) -> Int32 {
  (value * 65_536.0F).to_int()
}

///|
fn no_data() -> FixedArray[Float] {
  FixedArray::makei(0, fn(_ : Int32) -> Float { 0.0F })
}

///|
fn floats(values : Array[Float]) -> FixedArray[Float] {
  FixedArray::makei(values.length(), fn(index : Int32) -> Float {
    values[index]
  })
}

///|
fn build_ok(
  store : MeshStore,
  kind : Int32,
  values : Array[Int32],
  data : FixedArray[Float],
) -> Mesh raise {
  let id = store.build(kind, build_params(values), data)
  assert_true(id > 0)
  match store.get(id) {
    Some(mesh) => mesh
    None => abort("missing built mesh")
  }
}

///|
fn mesh_volume(mesh : Mesh) -> Float {
  let mut volume = 0.0F
  for index in 0..<(mesh.indices.length() / 3) {
    let a = mesh.indices[index * 3].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let b = mesh.indices[index * 3 + 1].reinterpret_as_int() *
      MESH_VERTEX_FLOATS
    let c = mesh.indices[index * 3 + 2].reinterpret_as_int() *
      MESH_VERTEX_FLOATS
    volume += (
        mesh.vertices[a] *
        (
          mesh.vertices[b + 1] * mesh.vertices[c + 2] -
          mesh.vertices[b + 2] * mesh.vertices[c + 1]
        ) +
        mesh.vertices[a + 1] *
        (
          mesh.vertices[b + 2] * mesh.vertices[c] -
          mesh.vertices[b] * mesh.vertices[c + 2]
        ) +
        mesh.vertices[a + 2] *
        (
          mesh.vertices[b] * mesh.vertices[c + 1] -
          mesh.vertices[b + 1] * mesh.vertices[c]
        )
      ) /
      6.0F
  }
  volume
}

///|
fn assert_unit_normals(mesh : Mesh) -> Unit raise {
  for vertex in 0..<mesh.vertex_count() {
    let base = vertex * MESH_VERTEX_FLOATS
    let length = mesh_length(
      mesh.vertices[base + 3],
      mesh.vertices[base + 4],
      mesh.vertices[base + 5],
    )
    assert_true(mesh_abs(length - 1.0F) < 0.001F)
  }
}

///|
fn assert_outward(
  mesh : Mesh,
  cx : Float,
  cy : Float,
  cz : Float,
) -> Unit raise {
  for vertex in 0..<mesh.vertex_count() {
    let base = vertex * MESH_VERTEX_FLOATS
    let facing = mesh.vertices[base + 3] * (mesh.vertices[base] - cx) +
      mesh.vertices[base + 4] * (mesh.vertices[base + 1] - cy) +
      mesh.vertices[base + 5] * (mesh.vertices[base + 2] - cz)
    assert_true(facing > 0.0F)
  }
}

///|
fn assert_bounds(
  mesh : Mesh,
  min_x : Float,
  min_y : Float,
  min_z : Float,
  max_x : Float,
  max_y : Float,
  max_z : Float,
) -> Unit raise {
  let bounds = mesh.bounds()
  assert_true(mesh_abs(bounds.min_x - min_x) < 0.001F)
  assert_true(mesh_abs(bounds.min_y - min_y) < 0.001F)
  assert_true(mesh_abs(bounds.min_z - min_z) < 0.001F)
  assert_true(mesh_abs(bounds.max_x - max_x) < 0.001F)
  assert_true(mesh_abs(bounds.max_y - max_y) < 0.001F)
  assert_true(mesh_abs(bounds.max_z - max_z) < 0.001F)
}

///|
fn near(actual : Float, expected : Float, tolerance : Float) -> Bool {
  mesh_abs(actual - expected) < tolerance
}

///|
test "closed primitives face outward with unit normals" {
  let store = MeshStore::new()
  let box = build_ok(
    store,
    MESH_BOX,
    [fixed(2.0F), fixed(2.0F), fixed(2.0F), 1, 1, 1],
    no_data(),
  )
  assert_eq(box.vertex_count(), 24)
  assert_eq(box.index_count(), 36)
  assert_true(near(mesh_volume(box), 8.0F, 0.001F))
  assert_bounds(box, -1.0F, -1.0F, -1.0F, 1.0F, 1.0F, 1.0F)
  assert_outward(box, 0.0F, 0.0F, 0.0F)

  let sphere = build_ok(store, MESH_SPHERE, [fixed(1.0F), 24, 12], no_data())
  assert_eq(sphere.vertex_count(), 25 * 13)
  assert_true(mesh_volume(sphere) > 3.9F && mesh_volume(sphere) < 4.19F)
  assert_bounds(sphere, -1.0F, -1.0F, -1.0F, 1.0F, 1.0F, 1.0F)

  let cylinder = build_ok(
    store,
    MESH_CYLINDER,
    [fixed(1.0F), fixed(1.0F), fixed(2.0F), 24, 1, 1],
    no_data(),
  )
  assert_eq(cylinder.vertex_count(), 100)
  assert_eq(cylinder.index_count(), 288)
  assert_true(mesh_volume(cylinder) > 6.2F && mesh_volume(cylinder) < 6.3F)
  assert_bounds(cylinder, -1.0F, -1.0F, -1.0F, 1.0F, 1.0F, 1.0F)

  let cone = build_ok(
    store,
    MESH_CYLINDER,
    [fixed(1.0F), 0, fixed(2.0F), 24, 1, 1],
    no_data(),
  )
  assert_true(mesh_volume(cone) > 2.0F && mesh_volume(cone) < 2.1F)
  assert_eq(cone.vertex_count(), 75)

  let capsule = build_ok(
    store,
    MESH_CAPSULE,
    [fixed(0.5F), fixed(1.0F), 24, 6],
    no_data(),
  )
  assert_eq(capsule.vertex_count(), 13 * 25)
  assert_true(mesh_volume(capsule) > 1.2F && mesh_volume(capsule) < 1.35F)
  assert_bounds(capsule, -0.5F, -1.0F, -0.5F, 0.5F, 1.0F, 0.5F)

  let torus = build_ok(
    store,
    MESH_TORUS,
    [fixed(1.0F), fixed(0.3F), 32, 12],
    no_data(),
  )
  assert_eq(torus.vertex_count(), 33 * 13)
  assert_true(mesh_volume(torus) > 1.65F && mesh_volume(torus) < 1.75F)
  assert_bounds(torus, -1.3F, -0.3F, -1.3F, 1.3F, 0.3F, 1.3F)
  for mesh in [box, sphere, cylinder, cone, capsule, torus] {
    assert_unit_normals(mesh)
  }
  assert_outward(sphere, 0.0F, 0.0F, 0.0F)
  assert_outward(cylinder, 0.0F, 0.0F, 0.0F)
  assert_outward(cone, 0.0F, 0.0F, 0.0F)
  assert_outward(capsule, 0.0F, 0.0F, 0.0F)
  for vertex in 0..<torus.vertex_count() {
    let base = vertex * MESH_VERTEX_FLOATS
    let radial = mesh_length(
      torus.vertices[base],
      0.0F,
      torus.vertices[base + 2],
    )
    let cx = torus.vertices[base] / radial
    let cz = torus.vertices[base + 2] / radial
    let facing = torus.vertices[base + 3] * (torus.vertices[base] - cx) +
      torus.vertices[base + 5] * (torus.vertices[base + 2] - cz) +
      torus.vertices[base + 4] * torus.vertices[base + 1]
    assert_true(facing > 0.29F)
  }
}

///|
test "primitives reject invalid parameters and oversized output" {
  let store = MeshStore::new()
  let none = no_data()
  assert_eq(
    store.build(MESH_SPHERE, build_params([fixed(1.0F), 2, 12]), none),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(MESH_SPHERE, build_params([0, 24, 12]), none),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_BOX,
      build_params([fixed(1.0F), fixed(-1.0F), fixed(1.0F), 1, 1, 1]),
      none,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_CYLINDER,
      build_params([0, 0, fixed(1.0F), 24, 1, 1]),
      none,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_TORUS,
      build_params([fixed(1.0F), fixed(0.5F), 3, 2]),
      none,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(MESH_SPHERE, build_params([fixed(1.0F), 256, 256]), none),
    ERR_CAPACITY,
  )
  assert_eq(store.build(99, build_params([]), none), ERR_UNKNOWN_COMMAND)
  assert_eq(
    store.build(
      MESH_SPHERE,
      FixedArray::makei(4, fn(_ : Int32) -> Int32 { 0 }),
      none,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(store.count(), 0)
}

///|
test "planes and heightfields face up" {
  let store = MeshStore::new()
  let plane = build_ok(
    store,
    MESH_PLANE,
    [fixed(4.0F), fixed(6.0F), 2, 3],
    no_data(),
  )
  assert_eq(plane.vertex_count(), 12)
  assert_eq(plane.index_count(), 36)
  assert_bounds(plane, -2.0F, 0.0F, -3.0F, 2.0F, 0.0F, 3.0F)
  let grid = build_ok(
    store,
    MESH_GRID,
    [3, 2, fixed(2.0F), fixed(1.0F), fixed(1.0F)],
    floats([0.0F, 0.5F, 1.0F, 0.0F, 0.5F, 1.0F]),
  )
  assert_eq(grid.vertex_count(), 6)
  assert_eq(grid.index_count(), 12)
  assert_bounds(grid, -1.0F, 0.0F, -0.5F, 1.0F, 1.0F, 0.5F)
  for vertex in 0..<grid.vertex_count() {
    let base = vertex * MESH_VERTEX_FLOATS
    assert_true(grid.vertices[base + 3] < -0.4F)
    assert_true(grid.vertices[base + 4] > 0.85F)
    assert_true(grid.vertices[base + 5] == 0.0F)
  }
  for vertex in 0..<plane.vertex_count() {
    let base = vertex * MESH_VERTEX_FLOATS
    assert_eq(plane.vertices[base + 4], 1.0F)
  }
  assert_eq(
    store.build(
      MESH_GRID,
      build_params([3, 2, fixed(2.0F), fixed(1.0F), fixed(1.0F)]),
      floats([0.0F, 0.0F, 0.0F]),
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "lathe revolves profiles with hard creases and caps partial sweeps" {
  let store = MeshStore::new()
  let profile = floats([0.0F, -1.0F, 1.0F, -1.0F, 1.0F, 1.0F, 0.0F, 1.0F])
  let lathe = build_ok(store, MESH_LATHE, [48, 0, 0], profile)
  assert_eq(lathe.vertex_count(), 6 * 49)
  assert_true(mesh_volume(lathe) > 6.2F && mesh_volume(lathe) < 6.3F)
  assert_outward(lathe, 0.0F, 0.0F, 0.0F)
  assert_unit_normals(lathe)
  let upside_down = floats([0.0F, 1.0F, 1.0F, 1.0F, 1.0F, -1.0F, 0.0F, -1.0F])
  let flipped = build_ok(store, MESH_LATHE, [48, 0, 0], upside_down)
  assert_eq(flipped.parameter_hash(), lathe.parameter_hash())
  let quarter = build_ok(
    store,
    MESH_LATHE,
    [24, fixed(HALF_TURN / 2.0F), 1],
    profile,
  )
  assert_true(mesh_volume(quarter) > 1.4F && mesh_volume(quarter) < 1.6F)
  assert_eq(
    store.build(MESH_LATHE, build_params([24, 0, 0]), floats([1.0F, 0.0F])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_LATHE,
      build_params([24, 0, 0]),
      floats([0.0F, 0.0F, -1.0F, 1.0F]),
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "tubes sweep paths and close their ends" {
  let store = MeshStore::new()
  let straight = floats([0.0F, -1.0F, 0.0F, 0.0F, 1.0F, 0.0F])
  let open = build_ok(store, MESH_TUBE, [fixed(0.5F), 24, 0, 0], straight)
  assert_eq(open.vertex_count(), 50)
  assert_unit_normals(open)
  for vertex in 0..<open.vertex_count() {
    assert_eq(open.vertices[vertex * MESH_VERTEX_FLOATS + 4], 0.0F)
  }
  let capped = build_ok(store, MESH_TUBE, [fixed(0.5F), 48, 0, 1], straight)
  assert_eq(capped.vertex_count(), 2 * 49 + 2)
  assert_true(mesh_volume(capped) > 1.5F && mesh_volume(capped) < 1.6F)
  let square = floats([
    1.0F,
    0.0F,
    1.0F,
    -1.0F,
    0.0F,
    1.0F,
    -1.0F,
    0.0F,
    -1.0F,
    1.0F,
    0.0F,
    -1.0F,
  ])
  let circuit = build_ok(store, MESH_TUBE, [fixed(0.2F), 12, 1, 0], square)
  assert_eq(circuit.vertex_count(), 5 * 13)
  assert_unit_normals(circuit)
  assert_bounds(circuit, -1.1415F, -0.2F, -1.1415F, 1.1415F, 0.2F, 1.1415F)
  let bent = build_ok(
    store,
    MESH_TUBE,
    [fixed(0.2F), 12, 0, 1],
    floats([0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 1.0F, 1.0F, 0.0F]),
  )
  assert_eq(bent.vertex_count(), 3 * 13 + 2)
  assert_true(mesh_volume(bent) > 0.0F)
  assert_unit_normals(bent)
  assert_eq(
    store.build(
      MESH_TUBE,
      build_params([fixed(0.2F), 12, 0, 1]),
      floats([0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]),
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "extrusion triangulates concave outlines and closes both ends" {
  let store = MeshStore::new()
  let outline = floats([
    0.0F, 0.0F, 2.0F, 0.0F, 2.0F, 1.0F, 1.0F, 1.0F, 1.0F, 2.0F, 0.0F, 2.0F,
  ])
  let solid = build_ok(store, MESH_EXTRUDE, [fixed(1.0F)], outline)
  assert_eq(solid.vertex_count(), 48)
  assert_eq(solid.index_count(), 60)
  assert_true(near(mesh_volume(solid), 3.0F, 0.0001F))
  assert_bounds(solid, 0.0F, 0.0F, -0.5F, 2.0F, 2.0F, 0.5F)
  assert_unit_normals(solid)
  let clockwise = floats([
    0.0F, 2.0F, 1.0F, 2.0F, 1.0F, 1.0F, 2.0F, 1.0F, 2.0F, 0.0F, 0.0F, 0.0F,
  ])
  let wound = build_ok(store, MESH_EXTRUDE, [fixed(1.0F)], clockwise)
  assert_true(near(mesh_volume(wound), 3.0F, 0.0001F))
  assert_eq(
    store.build(
      MESH_EXTRUDE,
      build_params([fixed(1.0F)]),
      floats([0.0F, 0.0F, 2.0F, 2.0F, 2.0F, 0.0F, 0.0F, 2.0F]),
    ),
    ERR_INVALID_VALUE,
  )
}

///|
fn part(
  id : Int32,
  tx : Float,
  ty : Float,
  tz : Float,
  sx : Float,
  sy : Float,
  sz : Float,
) -> Array[Float] {
  [
    Float::from_int(id),
    Float::from_int(fixed(tx)),
    Float::from_int(fixed(ty)),
    Float::from_int(fixed(tz)),
    Float::from_int(fixed(sx)),
    Float::from_int(fixed(sy)),
    Float::from_int(fixed(sz)),
    0.0F,
    0.0F,
    0.0F,
  ]
}

///|
test "merge bakes transforms and keeps mirrored parts outward" {
  let store = MeshStore::new()
  let unit = store.build(
    MESH_BOX,
    build_params([fixed(1.0F), fixed(1.0F), fixed(1.0F), 1, 1, 1]),
    no_data(),
  )
  let values = part(unit, 2.5F, 0.0F, 0.0F, 1.0F, 1.0F, 1.0F) +
    part(unit, -2.5F, 0.0F, 0.0F, 1.0F, 2.0F, 1.0F) +
    part(unit, 0.0F, 0.0F, 3.0F, -1.0F, 1.0F, 1.0F)
  let merged = build_ok(store, MESH_MERGE, [], floats(values))
  assert_eq(merged.vertex_count(), 72)
  assert_true(near(mesh_volume(merged), 4.0F, 0.001F))
  assert_bounds(merged, -3.0F, -1.0F, -0.5F, 3.0F, 1.0F, 3.5F)
  assert_unit_normals(merged)
  // A quarter turn about Y moves the long axis from x onto z.
  let quarter = Float::from_int(fixed(HALF_TURN / 2.0F))
  let spun = build_ok(
    store,
    MESH_MERGE,
    [],
    floats([
      Float::from_int(unit),
      0.0F,
      0.0F,
      0.0F,
      Float::from_int(fixed(2.0F)),
      Float::from_int(fixed(1.0F)),
      Float::from_int(fixed(1.0F)),
      0.0F,
      quarter,
      0.0F,
    ]),
  )
  assert_bounds(spun, -0.5F, -0.5F, -1.0F, 0.5F, 0.5F, 1.0F)
  assert_true(near(mesh_volume(spun), 2.0F, 0.001F))
  assert_eq(
    store.build(
      MESH_MERGE,
      build_params([]),
      floats(part(unit, 0.0F, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F)),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_MERGE,
      build_params([]),
      floats(part(99, 0.0F, 0.0F, 0.0F, 1.0F, 1.0F, 1.0F)),
    ),
    ERR_NOT_FOUND,
  )
}

///|
fn sdf_step(
  op : Int32,
  shape : Array[Float],
  tx : Float,
  ty : Float,
  tz : Float,
) -> Array[Float] {
  let values : Array[Float] = [Float::from_int(op)]
  for value in shape {
    values.push(value)
  }
  values.push(tx)
  values.push(ty)
  values.push(tz)
  values.push(1.0F)
  values.push(0.0F)
  values.push(0.0F)
  values.push(0.0F)
  values
}

///|
fn sdf_bounds(resolution : Int32, half : Float) -> Array[Int32] {
  [
    resolution,
    fixed(-half),
    fixed(-half),
    fixed(-half),
    fixed(half),
    fixed(half),
    fixed(half),
  ]
}

///|
fn assert_closed_surface(mesh : Mesh) -> Unit raise {
  assert_eq(mesh.index_count() / 3, 2 * mesh.vertex_count() - 4)
}

///|
test "implicit spheres extract closed outward surfaces" {
  let store = MeshStore::new()
  let bounds = sdf_bounds(24, 1.2F)
  let ball = build_ok(
    store,
    MESH_SDF,
    bounds,
    floats(sdf_step(SDF_SPHERE, [0.8F], 0.0F, 0.0F, 0.0F)),
  )
  assert_true(ball.vertex_count() > 300)
  assert_true(mesh_volume(ball) > 2.0F && mesh_volume(ball) < 2.3F)
  assert_closed_surface(ball)
  assert_unit_normals(ball)
  assert_outward(ball, 0.0F, 0.0F, 0.0F)
  let moved = build_ok(
    store,
    MESH_SDF,
    bounds,
    floats(sdf_step(SDF_SPHERE, [0.4F], 0.5F, -0.3F, 0.2F)),
  )
  assert_true(mesh_volume(moved) > 0.2F && mesh_volume(moved) < 0.33F)
  // Vertices sit at edge crossings, so an extremum can fall up to half a cell short.
  let moved_bounds = moved.bounds()
  assert_true(near(moved_bounds.min_x, 0.1F, 0.06F))
  assert_true(near(moved_bounds.max_x, 0.9F, 0.06F))
  assert_true(near(moved_bounds.min_y, -0.7F, 0.001F))
  assert_true(near(moved_bounds.min_z, -0.2F, 0.001F))
  assert_true(near(moved_bounds.max_y, 0.1F, 0.001F))
  assert_true(near(moved_bounds.max_z, 0.6F, 0.001F))
  assert_closed_surface(moved)
}

///|
test "boolean fields combine subtract and blend" {
  let store = MeshStore::new()
  let bounds = sdf_bounds(24, 1.2F)
  let cube = sdf_step(SDF_BOX, [0.6F, 0.6F, 0.6F], 0.0F, 0.0F, 0.0F)
  let bite = sdf_step(SDF_SPHERE, [0.45F], 0.45F, 0.45F, 0.45F)
  let solid = build_ok(store, MESH_SDF, bounds, floats(cube))
  let carved = build_ok(
    store,
    MESH_SDF,
    bounds,
    floats(cube + bite + [Float::from_int(SDF_SUBTRACT)]),
  )
  assert_true(near(mesh_volume(solid), 1.728F, 0.06F))
  assert_true(mesh_volume(carved) < mesh_volume(solid) - 0.1F)
  assert_closed_surface(carved)
  let left = sdf_step(SDF_SPHERE, [0.5F], -0.3F, 0.0F, 0.0F)
  let right = sdf_step(SDF_SPHERE, [0.5F], 0.3F, 0.0F, 0.0F)
  let hard = build_ok(
    store,
    MESH_SDF,
    bounds,
    floats(left + right + [Float::from_int(SDF_UNION)]),
  )
  let soft = build_ok(
    store,
    MESH_SDF,
    bounds,
    floats(left + right + [Float::from_int(SDF_SMOOTH_UNION), 0.3F]),
  )
  assert_true(mesh_volume(hard) > 0.8F && mesh_volume(hard) < 1.1F)
  assert_true(mesh_volume(soft) > mesh_volume(hard) + 0.03F)
  assert_closed_surface(hard)
  assert_closed_surface(soft)
  assert_unit_normals(soft)
}

///|
test "implicit fields reject malformed programs and bounds" {
  let store = MeshStore::new()
  let ball = floats(sdf_step(SDF_SPHERE, [0.8F], 0.0F, 0.0F, 0.0F))
  assert_eq(
    store.build(MESH_SDF, build_params(sdf_bounds(24, 1.2F)), floats([])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_SDF,
      build_params(sdf_bounds(24, 1.2F)),
      floats([Float::from_int(SDF_UNION)]),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(MESH_SDF, build_params(sdf_bounds(24, 1.2F)), floats([7.0F])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_SDF,
      build_params(sdf_bounds(24, 1.2F)),
      floats([Float::from_int(SDF_SPHERE), 0.8F]),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_SDF,
      build_params([
        24,
        0,
        fixed(-1.2F),
        fixed(-1.2F),
        0,
        fixed(1.2F),
        fixed(1.2F),
      ]),
      ball,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(MESH_SDF, build_params(sdf_bounds(3, 1.2F)), ball),
    ERR_INVALID_VALUE,
  )
  assert_eq(store.count(), 0)
}

///|
fn assert_edge_manifold(mesh : Mesh) -> Unit raise {
  let edges : Array[Int64] = []
  for index in 0..<(mesh.indices.length() / 3) {
    for corner in 0..<3 {
      let a = mesh.indices[index * 3 + corner].reinterpret_as_int().to_int64()
      let b = mesh.indices[index * 3 + (corner + 1) % 3]
        .reinterpret_as_int()
        .to_int64()
      let low = if a < b { a } else { b }
      let high = if a < b { b } else { a }
      edges.push(low * 65536L + high)
    }
  }
  edges.sort()
  let mut index = 0
  while index < edges.length() {
    let mut uses = 1
    while index + uses < edges.length() && edges[index + uses] == edges[index] {
      uses += 1
    }
    assert_eq(uses, 2)
    index += uses
  }
}

///|
test "petal shells are closed manifolds with outward faces" {
  let store = MeshStore::new()
  let params = [
    32,
    12,
    fixed(0.3F),
    fixed(0.25F),
    fixed(1.0F),
    fixed(HALF_TURN / 3.0F),
    fixed(0.2F),
    fixed(0.05F),
    fixed(0.012F),
    7,
    fixed(0.2F),
    fixed(0.1F),
    fixed(0.4F),
  ]
  let petal = build_ok(store, MESH_PETAL, params, no_data())
  assert_eq(petal.vertex_count(), 2 * 33 * 13)
  assert_eq(
    petal.index_count(),
    (2 * 32 * 12 * 2 + 2 * 32 * 2 + 2 * 12 * 2) * 3,
  )
  assert_edge_manifold(petal)
  assert_true(mesh_volume(petal) > 0.0F)
  assert_unit_normals(petal)
  let bounds = petal.bounds()
  assert_true(bounds.max_y > 0.8F && bounds.max_y < 1.3F)
  assert_true(bounds.min_y > -0.05F && bounds.min_y < 0.05F)
  assert_true(bounds.min_x > -0.05F && bounds.max_x < 0.95F)
  let twin = build_ok(store, MESH_PETAL, params, no_data())
  assert_eq(twin.parameter_hash(), petal.parameter_hash())
  let other = params.copy()
  other[9] = 8
  let seeded = build_ok(store, MESH_PETAL, other, no_data())
  assert_true(seeded.parameter_hash() != petal.parameter_hash())
  assert_eq(
    store.build(
      MESH_PETAL,
      build_params([4, 2, 0, 0, 0, fixed(HALF_TURN), 0, 0, 0, 1, 0, 0]),
      no_data(),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(
      MESH_PETAL,
      build_params([
        256,
        256,
        fixed(0.3F),
        0,
        fixed(1.0F),
        fixed(0.5F),
        0,
        0,
        fixed(0.01F),
        1,
        0,
        0,
      ]),
      no_data(),
    ),
    ERR_CAPACITY,
  )
}

///|
test "ripple discs rise to the mound and fall into the ring" {
  let store = MeshStore::new()
  let field = floats([
    0.12F, 0.2F, 0.34F, 0.07F, 0.06F, 0.006F, 60.0F, 0.5F, 0.003F, 9.0F, 3.0F,
  ])
  let water = build_ok(store, MESH_RIPPLE, [48, 20, fixed(0.95F), ONE], field)
  assert_eq(water.vertex_count(), 49 * 21)
  assert_eq(water.index_count(), (48 * 20 * 2 - 48) * 3)
  let centre = water.vertices[1]
  assert_true(mesh_abs(centre - ripple_height(0.0F, 0.0F, field)) < 0.00001F)
  let edge = water.vertices[20 * 49 * 8 + 1]
  assert_true(mesh_abs(edge - ripple_height(0.95F, 0.0F, field)) < 0.00001F)
  assert_true(mesh_abs(centre - edge) > 0.1F)
  for vertex in 0..<water.vertex_count() {
    let base = vertex * 8
    assert_true(water.vertices[base + 4] > 0.5F)
    assert_true(
      water.vertices[base + 1] < 0.2F && water.vertices[base + 1] > -0.2F,
    )
  }
  let bounds = water.bounds()
  assert_true(near(bounds.min_x, -0.95F, 0.001F))
  assert_true(near(bounds.max_x, 0.95F, 0.001F))
  assert_true(near(bounds.min_z, -0.95F, 0.001F))
  assert_true(near(bounds.max_z, 0.95F, 0.001F))
  let twin = build_ok(store, MESH_RIPPLE, [48, 20, fixed(0.95F), ONE], field)
  assert_eq(twin.parameter_hash(), water.parameter_hash())
  assert_eq(
    store.build(MESH_RIPPLE, build_params([8, 4, fixed(1.0F)]), floats([0.1F])),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.build(MESH_RIPPLE, build_params([8, 4, 0]), field),
    ERR_INVALID_VALUE,
  )
}

///|
test "tileable noise wraps on its period and matches unwrapped noise" {
  for seed in [3, 11, 29] {
    for index in 0..<96 {
      let x = Float::from_int(index) / 8.0F
      let y = Float::from_int(index * 5) / 16.0F
      let value = tile_noise(x, y, 12, 8, seed)
      assert_true(value >= -1.0F && value <= 1.0F)
      assert_true(near(value, tile_noise(x + 12.0F, y, 12, 8, seed), 0.000001F))
      assert_true(near(value, tile_noise(x, y + 8.0F, 12, 8, seed), 0.000001F))
      assert_true(
        near(value, tile_noise(x - 24.0F, y - 16.0F, 12, 8, seed), 0.000001F),
      )
    }
  }
  assert_true(
    near(
      tile_noise(0.25F, 0.5F, 0, 0, 7),
      mesh_noise(0.25F, 0.5F, 7),
      0.000001F,
    ),
  )
  assert_true(
    near(
      tile_noise(-3.25F, 2.5F, 0, 0, 7),
      mesh_noise(-3.25F, 2.5F, 7),
      0.000001F,
    ),
  )
}

///|
test "ripple ring power packs rings toward the centre" {
  let store = MeshStore::new()
  let field = floats([
    0.0F, 0.2F, 0.34F, 0.07F, 0.0F, 0.0F, 60.0F, 0.5F, 0.0F, 9.0F, 3.0F,
  ])
  let water = build_ok(
    store,
    MESH_RIPPLE,
    [8, 8, fixed(0.8F), fixed(2.0F)],
    field,
  )
  for ring in 0..<=8 {
    let ratio = Float::from_int(ring) / 8.0F
    let x = water.vertices[ring * 9 * 8]
    assert_true(near(x, 0.8F * ratio * ratio, 0.0001F))
  }
  assert_eq(
    store.build(MESH_RIPPLE, build_params([8, 8, fixed(0.8F), 0]), field),
    ERR_INVALID_VALUE,
  )
}

///|
test "rebuilding an identical mesh returns the stored resource" {
  let store = MeshStore::new()
  let values = [
    12,
    6,
    fixed(0.2F),
    0,
    fixed(0.5F),
    fixed(0.3F),
    0,
    0,
    fixed(0.01F),
    4,
    0,
    0,
    fixed(0.3F),
    fixed(0.3F),
    0,
    0,
  ]
  let first = build_ok(store, MESH_PETAL, values, no_data())
  assert_eq(store.count(), 1)
  let again = build_ok(store, MESH_PETAL, values, no_data())
  assert_eq(again.id, first.id)
  assert_eq(store.count(), 1)
  let other = build_params(values)
  other[9] = 5
  let seeded = match store.build(MESH_PETAL, other, no_data()) {
    id if id > 0 => store.get(id).unwrap()
    code => fail("seeded rebuild failed with \{code}")
  }
  assert_true(seeded.id != first.id)
  assert_eq(store.count(), 2)
  let uploaded = store.upload(first.vertices, first.indices)
  assert_eq(uploaded, seeded.id + 1)
  assert_eq(store.count(), 3)
}

///|
test "tube supports long paths, Catmull-Rom subdivision, and mitered 90-degree corners" {
  let store = MeshStore::new()
  let long_path : Array[Float] = []
  for i in 0..<320 {
    let t = Float::from_int(i) * 0.02F
    long_path.push(t)
    long_path.push(Float::from_double(@math.sin(t.to_double())) * 0.2F)
    long_path.push(0.0F)
  }
  let long_tube = build_ok(
    store,
    MESH_TUBE,
    [fixed(0.05F), 4, 0, 0, 0, 0],
    floats(long_path),
  )
  assert_eq(long_tube.vertex_count(), 320 * 5)
  let bend_data = floats([0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 1.0F, 1.0F, 0.0F])
  let plain = build_ok(
    store,
    MESH_TUBE,
    [fixed(0.1F), 8, 0, 0, 0, 0],
    bend_data,
  )
  let mitered = build_ok(
    store,
    MESH_TUBE,
    [fixed(0.1F), 8, 0, 0, 0, 1],
    bend_data,
  )
  let mut plain_reach = 0.0F
  let mut miter_reach = 0.0F
  for col in 0..<=8 {
    let v_idx = (1 * 9 + col) * MESH_VERTEX_FLOATS
    let px = plain.vertices[v_idx] - 1.0F
    let py = plain.vertices[v_idx + 1]
    let pr = (px * px + py * py).sqrt()
    if pr > plain_reach {
      plain_reach = pr
    }
    let mx = mitered.vertices[v_idx] - 1.0F
    let my = mitered.vertices[v_idx + 1]
    let mr = (mx * mx + my * my).sqrt()
    if mr > miter_reach {
      miter_reach = mr
    }
  }
  assert_true((plain_reach - 0.1F).abs() < 0.005F)
  assert_true((miter_reach - 0.1414F).abs() < 0.006F)
  let smooth = build_ok(
    store,
    MESH_TUBE,
    [fixed(0.05F), 6, 0, 0, 4, 0],
    bend_data,
  )
  assert_eq(smooth.vertex_count(), 9 * 7)
  assert_eq(
    store.build(
      MESH_TUBE,
      build_params([fixed(0.05F), 6, 0, 0, 17, 0]),
      bend_data,
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "polyline and lines build native line-topology meshes and reject baking" {
  let store = MeshStore::new()
  let open_points = floats([
    -1.0F,
    0.0F,
    0.0F,
    0.0F,
    0.5F,
    0.0F,
    1.0F,
    0.0F,
    0.0F,
  ])
  let open_line = build_ok(store, MESH_POLYLINE, [0], open_points)
  assert_eq(open_line.topology(), MESH_TOPOLOGY_LINE_STRIP)
  assert_true(open_line.is_lines())
  assert_eq(open_line.vertex_count(), 3)
  assert_eq(open_line.index_count(), 3)
  assert_eq(open_line.vertices[6], 0.0F)
  assert_true(near(open_line.vertices[2 * 8 + 6], 1.0F, 0.001F))
  let again = build_ok(store, MESH_POLYLINE, [0], open_points)
  assert_eq(again.id, open_line.id)
  let closed = build_ok(store, MESH_POLYLINE, [1], open_points)
  assert_eq(closed.topology(), MESH_TOPOLOGY_LINE_STRIP)
  assert_eq(closed.vertex_count(), 3)
  assert_eq(closed.index_count(), 4)
  assert_eq(closed.indices[3], 0U)
  assert_true(closed.parameter_hash() != open_line.parameter_hash())
  assert_eq(store.bake(open_line.id, 1, 8, 1, 1.0F), ERR_INVALID_VALUE)
  assert_eq(
    store.build(
      MESH_POLYLINE,
      build_params([1]),
      floats([0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F]),
    ),
    ERR_INVALID_VALUE,
  )
  let seg_points = floats([
    0.0F, 0.0F, 0.0F, 1.0F, 0.0F, 0.0F, 0.5F, 0.5F, 0.0F, 0.5F, 0.5F, 0.0F, 0.0F,
    1.0F, 0.0F, 0.0F, 2.0F, 0.0F,
  ])
  let segs = build_ok(store, MESH_LINES, [], seg_points)
  assert_eq(segs.topology(), MESH_TOPOLOGY_LINES)
  assert_true(segs.is_lines())
  assert_eq(segs.vertex_count(), 6)
  assert_eq(segs.index_count(), 4)
  assert_eq(
    store.build(MESH_LINES, build_params([]), open_points),
    ERR_INVALID_VALUE,
  )
}
