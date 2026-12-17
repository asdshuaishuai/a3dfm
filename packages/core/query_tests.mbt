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
