///|
// The triangle test as it was before the mesh's box and the scalars: every
// triangle, in arrays. It stays as the reference the pick is held to
fn query_mesh_scan(
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
  mesh : Mesh,
) -> Int32 {
  let mut nearest = 100 * ONE
  for triangle in 0..<(mesh.index_count() / 3) {
    let cursor = triangle * 3
    let a = mesh.indices[cursor].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let b = mesh.indices[cursor + 1].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let c = mesh.indices[cursor + 2].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let v0 = [mesh.vertices[a], mesh.vertices[a + 1], mesh.vertices[a + 2]]
    let v1 = [mesh.vertices[b], mesh.vertices[b + 1], mesh.vertices[b + 2]]
    let v2 = [mesh.vertices[c], mesh.vertices[c + 1], mesh.vertices[c + 2]]
    let edge1 = [v1[0] - v0[0], v1[1] - v0[1], v1[2] - v0[2]]
    let edge2 = [v2[0] - v0[0], v2[1] - v0[1], v2[2] - v0[2]]
    let p = [
      local_direction[1] * edge2[2] - local_direction[2] * edge2[1],
      local_direction[2] * edge2[0] - local_direction[0] * edge2[2],
      local_direction[0] * edge2[1] - local_direction[1] * edge2[0],
    ]
    let determinant = edge1[0] * p[0] + edge1[1] * p[1] + edge1[2] * p[2]
    if determinant > -0.000001F && determinant < 0.000001F {
      continue
    }
    let inverse = 1.0F / determinant
    let offset = [
      local_origin[0] - v0[0],
      local_origin[1] - v0[1],
      local_origin[2] - v0[2],
    ]
    let u = (offset[0] * p[0] + offset[1] * p[1] + offset[2] * p[2]) * inverse
    if u < 0.0F || u > 1.0F {
      continue
    }
    let q = [
      offset[1] * edge1[2] - offset[2] * edge1[1],
      offset[2] * edge1[0] - offset[0] * edge1[2],
      offset[0] * edge1[1] - offset[1] * edge1[0],
    ]
    let v = (
        local_direction[0] * q[0] +
        local_direction[1] * q[1] +
        local_direction[2] * q[2]
      ) *
      inverse
    if v < 0.0F || u + v > 1.0F {
      continue
    }
    let distance = (edge2[0] * q[0] + edge2[1] * q[1] + edge2[2] * q[2]) *
      inverse
    if distance <= 0.0F {
      continue
    }
    let hit = [
      v0[0] + edge1[0] * u + edge2[0] * v,
      v0[1] + edge1[1] * u + edge2[1] * v,
      v0[2] + edge1[2] * u + edge2[2] * v,
    ]
    let hit_distance = world_distance(model, world_origin, hit)
    if hit_distance > 0 && hit_distance < nearest {
      nearest = hit_distance
    }
  }
  if nearest == 100 * ONE {
    0
  } else {
    nearest
  }
}

///|
fn query_build_params(values : Array[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(MESH_BUILD_PARAM_WORDS, fn(index : Int32) -> Int32 {
    if index < values.length() {
      values[index]
    } else {
      0
    }
  })
}

///|
fn query_unit(x : Float, y : Float, z : Float) -> Array[Float] {
  let length = (x * x + y * y + z * z).sqrt()
  [x / length, y / length, z / length]
}

///|
test "a pick meets a mesh at the same place with the box and the scalars as with every triangle in arrays" {
  let store = MeshStore::new()
  let no_data = FixedArray::make(0, 0.0F)
  let sphere = store.build(
    MESH_SPHERE,
    query_build_params([ONE, 48, 24]),
    no_data,
  )
  let torus = store.build(
    MESH_TORUS,
    query_build_params([ONE, ONE * 3 / 10, 40, 16]),
    no_data,
  )
  // a sheet with no thickness at all: its box is a plane, so the box is what
  // has to let an edge-on ray through
  let sheet = store.upload(
    FixedArray::makei(24, fn(index : Int32) -> Float {
      let corner = index / 8
      let axis = index % 8
      if axis == 0 {
        Float::from_int(corner - 1)
      } else if axis == 1 {
        0.2F
      } else if axis == 2 {
        if corner == 2 {
          1.0F
        } else {
          -0.4F
        }
      } else if axis == 3 {
        0.0F
      } else if axis == 4 {
        1.0F
      } else {
        0.0F
      }
    }),
    FixedArray::makei(3, fn(index : Int32) -> UInt32 {
      index.reinterpret_as_uint()
    }),
  )
  assert_true(sphere > 0 && torus > 0 && sheet > 0)
  let meshes = [sphere, torus, sheet]
  // a model that is no box of its own: turned, scaled differently on every
  // axis, and moved
  let model = Mat4::compose(
    (0.3F, -0.7F, 1.1F),
    (1.3F, 0.6F, 2.0F),
    (0.4F, 0.9F, 0.2F),
  )
  let inverse = match model.inverse() {
    Some(matrix) => matrix
    None => abort("the model has no inverse")
  }
  let world_origin = [2.0F, 1.5F, 3.0F]
  let forward = query_unit(0.3F - 2.0F, -0.7F - 1.5F, 1.1F - 3.0F)
  let right = query_unit(
    forward[1] * 0.0F - forward[2] * 1.0F,
    forward[2] * 0.0F - forward[0] * 0.0F,
    forward[0] * 1.0F - forward[1] * 0.0F,
  )
  let up = query_unit(
    right[1] * forward[2] - right[2] * forward[1],
    right[2] * forward[0] - right[0] * forward[2],
    right[0] * forward[1] - right[1] * forward[0],
  )
  let mut rays = 0
  let met_by : FixedArray[Int32] = FixedArray::make(3, 0)
  for pitch in -24..<=24 {
    for yaw in -28..<=28 {
      let across = Float::from_double(
        @math.tan(Float::from_int(yaw).to_double() * 0.015),
      )
      let steep = Float::from_double(
        @math.tan(Float::from_int(pitch).to_double() * 0.015),
      )
      let world_direction = query_unit(
        forward[0] + right[0] * across + up[0] * steep,
        forward[1] + right[1] * across + up[1] * steep,
        forward[2] + right[2] * across + up[2] * steep,
      )
      let local_origin = inverse.transform_point(world_origin)
      let local_direction = inverse.transform_direction(world_direction)
      for id in meshes {
        let mesh = match store.get(id) {
          Some(mesh) => mesh
          None => abort("a built mesh is gone")
        }
        let picked = query_mesh(
          store, model, world_origin, local_origin, local_direction, id,
        )
        let scanned = query_mesh_scan(
          model, world_origin, local_origin, local_direction, mesh,
        )
        // the same ray meets the same triangle, to within the rounding of the
        // fixed point: the scan keeps the arithmetic the test always had, and
        // the intersection is the one the bake uses
        if picked == 0 || scanned == 0 {
          assert_eq(picked, scanned)
        } else {
          assert_true((picked - scanned).abs() <= 1)
        }
        rays += 1
        if picked > 0 {
          met_by[if id == sphere { 0 } else if id == torus { 1 } else { 2 }] += 1
        }
      }
    }
  }
  // the grid met something a good many times, or the comparison proved little
  assert_eq(rays, 49 * 57 * 3)
  // most rays meet the sphere and the torus, and some the sheet, or the
  // comparison would have proved little
  assert_true(met_by[0] > 1500)
  assert_true(met_by[1] > 800)
  assert_true(met_by[2] > 400)
}

///|
// The pick as it was before the tree over a mesh's triangles: every triangle in
// the order of the index buffer, each judged by the intersection the bake uses,
// the nearest kept. It stays as what a walk through the tree is held to, to the
// fixed point
fn query_mesh_every(
  model : Mat4,
  world_origin : Array[Float],
  local_origin : Array[Float],
  local_direction : Array[Float],
  mesh : Mesh,
) -> Int32 {
  let mut nearest = 100 * ONE
  let hit = RayHit::{ t: 0.0F, x: 0.0F, y: 0.0F, z: 0.0F, }
  for triangle in 0..<(mesh.index_count() / 3) {
    let cursor = triangle * 3
    let a = mesh.indices[cursor].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let b = mesh.indices[cursor + 1].reinterpret_as_int() * MESH_VERTEX_FLOATS
    let c = mesh.indices[cursor + 2].reinterpret_as_int() * MESH_VERTEX_FLOATS
    if ray_triangle(
        hit,
        local_origin[0],
        local_origin[1],
        local_origin[2],
        local_direction[0],
        local_direction[1],
        local_direction[2],
        mesh.vertices[a],
        mesh.vertices[a + 1],
        mesh.vertices[a + 2],
        mesh.vertices[b],
        mesh.vertices[b + 1],
        mesh.vertices[b + 2],
        mesh.vertices[c],
        mesh.vertices[c + 1],
        mesh.vertices[c + 2],
        0.0F,
        1.0e30F,
        0.0F,
      ) {
      let hit_distance = world_distance(model, world_origin, [
        hit.x,
        hit.y,
        hit.z,
      ])
      if hit_distance > 0 && hit_distance < nearest {
        nearest = hit_distance
      }
    }
  }
  if nearest == 100 * ONE {
    0
  } else {
    nearest
  }
}

///|
// sheets of two triangles each, one over another at the heights given, facing +z
fn query_sheets(heights : Array[Float]) -> FixedArray[Float] {
  let corners = [
    (-1.0F, -1.0F),
    (1.0F, -1.0F),
    (1.0F, 1.0F),
    (-1.0F, -1.0F),
    (1.0F, 1.0F),
    (-1.0F, 1.0F),
  ]
  FixedArray::makei(heights.length() * 48, fn(index : Int32) -> Float {
    let corner = corners[index / 8 % 6]
    match index % 8 {
      0 => corner.0
      1 => corner.1
      2 => heights[index / 48]
      5 => 1.0F
      _ => 0.0F
    }
  })
}

///|
test "a pick through the tree over a mesh's triangles is the pick that reads every triangle, to the fixed point" {
  let store = MeshStore::new()
  let no_data = FixedArray::make(0, 0.0F)
  let sphere = store.build(
    MESH_SPHERE,
    query_build_params([ONE, 48, 24]),
    no_data,
  )
  let torus = store.build(
    MESH_TORUS,
    query_build_params([ONE, ONE * 3 / 10, 40, 16]),
    no_data,
  )
  // at the mesh budget: 58 081 vertices and 114 720 triangles
  let dense = store.build(
    MESH_SPHERE,
    query_build_params([ONE, 240, 240]),
    no_data,
  )
  assert_true(sphere > 0 && torus > 0 && dense > 0)
  // a model that is no box of its own: turned, scaled differently on every axis, moved
  let model = Mat4::compose(
    (0.3F, -0.7F, 1.1F),
    (1.3F, 0.6F, 2.0F),
    (0.4F, 0.9F, 0.2F),
  )
  let inverse = match model.inverse() {
    Some(matrix) => matrix
    None => abort("the model has no inverse")
  }
  let world_origin = [2.0F, 1.5F, 3.0F]
  let forward = query_unit(0.3F - 2.0F, -0.7F - 1.5F, 1.1F - 3.0F)
  let right = query_unit(
    forward[1] * 0.0F - forward[2] * 1.0F,
    forward[2] * 0.0F - forward[0] * 0.0F,
    forward[0] * 1.0F - forward[1] * 0.0F,
  )
  let up = query_unit(
    right[1] * forward[2] - right[2] * forward[1],
    right[2] * forward[0] - right[0] * forward[2],
    right[0] * forward[1] - right[1] * forward[0],
  )
  let mut rays = 0
  let mut met = 0
  let mut read = 0
  let mut scanned = 0
  for id in [sphere, torus, dense] {
    let mesh = match store.get(id) {
      Some(mesh) => mesh
      None => abort("a built mesh is gone")
    }
    let tree = match store.tree(id) {
      Some(tree) => tree
      None => abort("a mesh of triangles has no tree")
    }
    for pitch in -24..<=24 {
      for yaw in -28..<=28 {
        // every ray for the small meshes, one in sixteen for the one at the
        // budget, which the reference reads whole for every ray
        if id == dense && (yaw + 28 + pitch + 24) % 16 != 0 {
          continue
        }
        let across = Float::from_double(
          @math.tan(Float::from_int(yaw).to_double() * 0.015),
        )
        let steep = Float::from_double(
          @math.tan(Float::from_int(pitch).to_double() * 0.015),
        )
        let world_direction = query_unit(
          forward[0] + right[0] * across + up[0] * steep,
          forward[1] + right[1] * across + up[1] * steep,
          forward[2] + right[2] * across + up[2] * steep,
        )
        let local_origin = inverse.transform_point(world_origin)
        let local_direction = inverse.transform_direction(world_direction)
        let (picked, triangles) = query_tree(
          mesh, tree, model, world_origin, local_origin, local_direction,
        )
        let every = query_mesh_every(
          model, world_origin, local_origin, local_direction, mesh,
        )
        assert_eq(picked, every)
        assert_eq(
          query_mesh(
            store, model, world_origin, local_origin, local_direction, id,
          ),
          every,
        )
        rays += 1
        read += triangles
        scanned += mesh.index_count() / 3
        if picked > 0 {
          met += 1
        }
      }
    }
  }
  // every ray of the grid was cast for the small meshes and one in sixteen for
  // the dense one, and the grid met something a good many times, or the
  // comparison proved little
  assert_eq(rays, 2 * 49 * 57 + 175)
  assert_true(met > 500)
  // and the walk read a small share of the triangles the reference did: 37 491
  // against 29 817 984 together, an eighth of a percent, so under a two
  // hundredth is held with room
  assert_true(read * 200 < scanned)

  // three sheets one over another, two at one place and the third a
  // hundred-thousandth in front of them, and a wall behind: which of them is
  // nearest is a matter of a rounding of the distance, and the walk has to
  // find the front one whatever order it reads them in
  let layered = store.upload(
    query_sheets([0.0F, 0.0F, 0.00001F, -0.5F]),
    FixedArray::makei(24, fn(index : Int32) -> UInt32 {
      index.reinterpret_as_uint()
    }),
  )
  assert_true(layered > 0)
  let sheets = match store.get(layered) {
    Some(mesh) => mesh
    None => abort("the sheets are gone")
  }
  let flat = Mat4::compose(
    (0.0F, 0.0F, 0.0F),
    (1.0F, 1.0F, 1.0F),
    (0.0F, 0.0F, 0.0F),
  )
  let flat_inverse = match flat.inverse() {
    Some(matrix) => matrix
    None => abort("the model has no inverse")
  }
  let straight = [0.0F, 0.0F, -1.0F]
  let sheet_tree = match store.tree(layered) {
    Some(tree) => tree
    None => abort("the sheets have no tree")
  }
  for
    origin in [
      [0.1F, 0.1F, 3.0F],
      [0.1F, 0.1F, 0.00001F],
      [0.1F, 0.1F, 0.0F],
      [-0.4F, 0.6F, 0.000001F],
    ] {
    let local_origin = flat_inverse.transform_point(origin)
    let local_direction = flat_inverse.transform_direction(straight)
    let (picked, _) = query_tree(
      sheets, sheet_tree, flat, origin, local_origin, local_direction,
    )
    let every = query_mesh_every(
      flat, origin, local_origin, local_direction, sheets,
    )
    assert_eq(picked, every)
    assert_eq(
      query_mesh(store, flat, origin, local_origin, local_direction, layered),
      every,
    )
    // an origin on the sheets picks the wall behind them: a hit that rounds
    // to nothing is not the pick and does not end the walk. From in front,
    // the sheet a hundred-thousandth before the other two is the pick: 3 less
    // 0.00001 is 196607 fixed points, where they read 196608
    if origin[2] < 0.001F {
      assert_eq(picked, 32768)
    } else {
      assert_eq(picked, 196607)
    }
  }

  // the tree is the geometry's: a mesh updated in place is picked by a tree of
  // what it is now, and the ray that met it where it stood meets nothing
  let before = match store.get(sphere) {
    Some(mesh) => mesh
    None => abort("the sphere is gone")
  }
  let moved = FixedArray::makei(before.vertices.length(), fn(
    index : Int32,
  ) -> Float {
    if index % 8 == 0 {
      before.vertices[index] + 1.5F
    } else {
      before.vertices[index]
    }
  })
  assert_eq(store.update(sphere, moved), ERR_NONE)
  let after = match store.get(sphere) {
    Some(mesh) => mesh
    None => abort("the sphere is gone")
  }
  let centre = inverse.transform_point(world_origin)
  let centre_direction = inverse.transform_direction(forward)
  assert_eq(
    query_mesh(store, model, world_origin, centre, centre_direction, sphere),
    query_mesh_every(model, world_origin, centre, centre_direction, after),
  )
  assert_eq(
    query_mesh_every(model, world_origin, centre, centre_direction, after),
    0,
  )
  let mut moved_met = 0
  let moved_tree = match store.tree(sphere) {
    Some(tree) => tree
    None => abort("the sphere has no tree")
  }
  for pitch in -12..<=12 {
    for yaw in -28..<=28 {
      let across = Float::from_double(
        @math.tan(Float::from_int(yaw).to_double() * 0.015),
      )
      let steep = Float::from_double(
        @math.tan(Float::from_int(pitch).to_double() * 0.015),
      )
      let world_direction = query_unit(
        forward[0] + right[0] * across + up[0] * steep,
        forward[1] + right[1] * across + up[1] * steep,
        forward[2] + right[2] * across + up[2] * steep,
      )
      let local_origin = inverse.transform_point(world_origin)
      let local_direction = inverse.transform_direction(world_direction)
      let (picked, _) = query_tree(
        after, moved_tree, model, world_origin, local_origin, local_direction,
      )
      assert_eq(
        picked,
        query_mesh_every(
          model, world_origin, local_origin, local_direction, after,
        ),
      )
      if picked > 0 {
        moved_met += 1
      }
    }
  }
  // the moved sphere is still on the grid, off to one side
  assert_true(moved_met > 100)

  // a mesh that changed shape altogether, with as many triangles, keeps the tree
  // it has and has its boxes taken from the places of now: the left half folded
  // onto the right and the whole squashed. The order the tree split by fits that
  // poorly and costs reads; the pick is still the reference's
  let reshaped = FixedArray::makei(after.vertices.length(), fn(
    index : Int32,
  ) -> Float {
    match index % 8 {
      0 => (after.vertices[index] - 1.5F).abs()
      1 => after.vertices[index] * 0.25F
      _ => after.vertices[index]
    }
  })
  assert_eq(store.update(sphere, reshaped), ERR_NONE)
  let shape = match store.get(sphere) {
    Some(mesh) => mesh
    None => abort("the sphere is gone")
  }
  let shape_tree = match store.tree(sphere) {
    Some(tree) => tree
    None => abort("the sphere has no tree")
  }
  assert_true(physical_equal(shape_tree, moved_tree))
  let mut shape_met = 0
  let mut shape_read = 0
  let mut shape_scanned = 0
  for pitch in -24..<=24 {
    for yaw in -28..<=28 {
      let across = Float::from_double(
        @math.tan(Float::from_int(yaw).to_double() * 0.015),
      )
      let steep = Float::from_double(
        @math.tan(Float::from_int(pitch).to_double() * 0.015),
      )
      let world_direction = query_unit(
        forward[0] + right[0] * across + up[0] * steep,
        forward[1] + right[1] * across + up[1] * steep,
        forward[2] + right[2] * across + up[2] * steep,
      )
      let local_origin = inverse.transform_point(world_origin)
      let local_direction = inverse.transform_direction(world_direction)
      let (picked, triangles) = query_tree(
        shape, shape_tree, model, world_origin, local_origin, local_direction,
      )
      shape_read += triangles
      shape_scanned += shape.index_count() / 3
      assert_eq(
        picked,
        query_mesh_every(
          model, world_origin, local_origin, local_direction, shape,
        ),
      )
      assert_eq(
        query_mesh(
          store, model, world_origin, local_origin, local_direction, sphere,
        ),
        picked,
      )
      if picked > 0 {
        shape_met += 1
      }
    }
  }
  assert_true(shape_met > 50)
  // the old order still serves it: 20 627 triangles read against the 6 166 944 the
  // reference read, a third of a percent
  assert_true(shape_read * 100 < shape_scanned)
}
