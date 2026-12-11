///|
fn triangle(lift : Float) -> (FixedArray[Float], FixedArray[UInt32]) {
  let vertices = FixedArray::makei(3 * MESH_VERTEX_FLOATS, fn(
    index : Int32,
  ) -> Float {
    let component = index % MESH_VERTEX_FLOATS
    let vertex = index / MESH_VERTEX_FLOATS
    if component == 0 {
      if vertex == 0 {
        lift
      } else if vertex == 1 {
        1.0F
      } else {
        0.0F
      }
    } else if component == 1 {
      if vertex == 2 {
        1.0F
      } else {
        0.0F
      }
    } else if component == 5 {
      1.0F
    } else {
      0.0F
    }
  })
  (
    vertices,
    FixedArray::makei(3, fn(index : Int32) -> UInt32 {
      index.reinterpret_as_uint()
    }),
  )
}

///|
fn texture_pixels(size : Int32) -> FixedArray[Byte] {
  FixedArray::makei(size * size * 4, fn(index : Int32) -> Byte {
    (index % 251).to_byte()
  })
}

///|
test "a released mesh frees its id, and the next upload takes the lowest free one" {
  let store = MeshStore::new()
  let (first, first_indices) = triangle(0.25F)
  let (second, second_indices) = triangle(0.5F)
  let (third, third_indices) = triangle(0.75F)
  assert_eq(store.upload(first, first_indices), 1)
  assert_eq(store.upload(second, second_indices), 2)
  assert_eq(store.upload(third, third_indices), 3)
  assert_eq(store.release(2), ERR_NONE)
  assert_true(store.get(2) is None)
  assert_eq(store.release(2), ERR_NOT_FOUND)
  assert_eq(store.release(0), ERR_NOT_FOUND)
  assert_eq(store.release(4), ERR_NOT_FOUND)
  // three ids were handed out, two meshes are held
  assert_eq(store.count(), 3)
  assert_eq(store.live(), 2)
  let (fourth, fourth_indices) = triangle(0.125F)
  assert_eq(store.upload(fourth, fourth_indices), 2)
  assert_eq(store.live(), 3)
  assert_eq(store.count(), 3)
  let (fifth, fifth_indices) = triangle(0.375F)
  assert_eq(store.upload(fifth, fifth_indices), 4)
  assert_eq(store.count(), 4)
}

///|
test "a released texture hands its bytes back and refills the same slot" {
  let store = TextureStore::new()
  assert_eq(
    store.upload(
      16,
      16,
      TEXTURE_WRAP_CLAMP,
      TEXTURE_FILTER_LINEAR,
      texture_pixels(16),
    ),
    1,
  )
  let wide = texture_pixels(64)
  assert_eq(
    store.upload(64, 64, TEXTURE_WRAP_CLAMP, TEXTURE_FILTER_LINEAR, wide),
    2,
  )
  assert_eq(store.total_bytes(), 16 * 16 * 4 + 64 * 64 * 4)
  assert_eq(store.release(1), ERR_NONE)
  assert_eq(store.total_bytes(), 64 * 64 * 4)
  assert_eq(store.release(1), ERR_NOT_FOUND)
  assert_eq(store.live(), 1)
  assert_eq(store.count(), 2)
  let again = texture_pixels(16)
  assert_eq(
    store.upload(16, 16, TEXTURE_WRAP_CLAMP, TEXTURE_FILTER_LINEAR, again),
    1,
  )
  assert_eq(store.live(), 2)
  assert_eq(store.total_bytes(), 16 * 16 * 4 + 64 * 64 * 4)
  // a forgotten or restored record carries its bytes with it
  let held = match store.get(1) {
    Some(texture) => texture
    None => abort("the texture is missing")
  }
  store.forget(1)
  assert_eq(store.total_bytes(), 64 * 64 * 4)
  store.restore(held)
  assert_eq(store.total_bytes(), 16 * 16 * 4 + 64 * 64 * 4)
  assert_true(store.get(1) is Some(_))
}

///|
test "a store with a released slot is full only when no slot is free" {
  let store = MeshStore::new()
  let (vertices, indices) = triangle(0.25F)
  let mut last = 0
  for _ in 0..<MAX_MESHES {
    last = store.upload(vertices, indices)
    assert_true(last > 0)
  }
  assert_eq(store.upload(vertices, indices), ERR_CAPACITY)
  assert_eq(store.release(last / 2), ERR_NONE)
  assert_eq(store.upload(vertices, indices), last / 2)
  assert_eq(store.upload(vertices, indices), ERR_CAPACITY)
  assert_eq(store.release(3), ERR_NONE)
  assert_eq(store.release(7), ERR_NONE)
  assert_eq(store.upload(vertices, indices), 3)
  assert_eq(store.upload(vertices, indices), 7)
}

///|
test "chart metadata joins the mesh hash and an empty table leaves it alone" {
  let store = MeshStore::new()
  let (vertices, indices) = triangle(0.25F)
  let id = store.upload(vertices, indices)
  let plain = store.get(id).unwrap().hash
  assert_eq(
    store.set_charts(
      id,
      FixedArray::makei(4, fn(index : Int32) -> Int32 {
        if index == 1 {
          1
        } else if index == 3 {
          3
        } else {
          0
        }
      }),
    ),
    ERR_NONE,
  )
  let charted = store.get(id).unwrap().hash
  assert_true(charted != plain)
  assert_eq(store.charts(id).length(), 4)
  assert_eq(store.set_charts(id, FixedArray::make(0, 0)), ERR_NONE)
  assert_eq(store.get(id).unwrap().hash, plain)
  assert_eq(store.set_charts(id, FixedArray::make(3, 0)), ERR_INVALID_VALUE)
  assert_eq(
    store.set_charts(
      id,
      FixedArray::makei(4, fn(_index : Int32) -> Int32 { 9 }),
    ),
    ERR_INVALID_VALUE,
  )
}
