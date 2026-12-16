///|
fn bundle_scene() -> World raise {
  let world = World::new()
  world.reset(7U)
  ignore(world.set_capacity(256))
  ignore(world.set_asset_budget(1))
  let id = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  let child = world.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let _ = world.move_entity(id, Vec3::{ x: 2 * ONE, y: ONE, z: 0, })
  ignore(world.set_opacity(child, ONE / 2))
  ignore(world.set_parent(child, id))
  ignore(world.set_light(Vec3::{ x: ONE, y: 4 * ONE, z: 2 * ONE, }, 0xFFEEDD))
  ignore(
    world.set_camera(
      Vec3::{ x: 4 * ONE, y: 3 * ONE, z: 6 * ONE, },
      Vec3::zero(),
    ),
  )
  let keys : FixedArray[Int32] = FixedArray::makei(8, fn(
    index : Int32,
  ) -> Int32 {
    if index == 4 {
      60
    } else if index == 5 {
      ONE
    } else {
      0
    }
  })
  assert_eq(
    world.set_track(
      1,
      id,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_eq(world.set_lamp(id, 0xFFAA00, 2 * ONE), ERR_NONE)
  assert_eq(world.set_collider(id, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
  assert_eq(
    world.set_space_time(id, METRIC_SCHWARZSCHILD, ONE, 8 * ONE),
    ERR_NONE,
  )
  assert_eq(
    world.set_emitter(
      child,
      8,
      2 * ONE,
      ONE / 4,
      0,
      ONE / 4,
      90,
      120,
      5,
      -8 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  world
}

///|
fn bundle_read(world : World, words : Array[Int32]) -> Int32 {
  let view : ArrayView[Int32] = words
  world.read_bundle(@assets.BundleSource::of(view), @assets.BundleCursor::new())
}

///|
fn same_words(left : Array[Int32], right : Array[Int32]) -> Bool {
  left.length() == right.length() &&
  ({
    let mut same = true
    for index in 0..<left.length() {
      if left[index] != right[index] {
        same = false
      }
    }
    same
  })
}

///|
test "a world written out and read back is the same world, by every hash and by what the hashes leave out" {
  let world = bundle_scene()
  let words = world.bundle_words()
  let fresh = World::new()
  fresh.reset(99U)
  assert_eq(bundle_read(fresh, words), ERR_NONE)
  assert_eq(
    Sha256::hex(fresh.canonical_sha256()),
    Sha256::hex(world.canonical_sha256()),
  )
  assert_eq(fresh.state_hash(), world.state_hash())
  assert_eq(fresh.next_id, world.next_id)
  assert_eq(fresh.used, world.used)
  assert_eq(fresh.capacity, 256)
  assert_eq(fresh.asset_budget, 1)
  assert_eq(fresh.sequence, world.sequence)
  assert_eq(fresh.last_spawned, world.last_spawned)
  assert_eq(fresh.lamp_count(), world.lamp_count())
  assert_eq(fresh.emitter_count(), world.emitter_count())
  assert_eq(fresh.collider_count(), world.collider_count())
  assert_eq(fresh.track_count(), world.track_count())
  // and written again, the same stream
  assert_true(same_words(fresh.bundle_words(), words))
  // what a tick makes of it is the same too
  world.evaluate(30)
  fresh.evaluate(30)
  assert_eq(fresh.snapshot_hash(30), world.snapshot_hash(30))
}

///|
test "a world's stream that is cut, foreign or names a capacity outside the tiers is refused" {
  let words = bundle_scene().bundle_words()
  for length in [0, 1, 7, 40, words.length() / 2, words.length() - 1] {
    let cut : Array[Int32] = []
    for index in 0..<length {
      cut.push(words[index])
    }
    assert_eq(bundle_read(World::new(), cut), ERR_MALFORMED)
  }
  let foreign = bundle_scene().bundle_words()
  foreign[0] = foreign[0] + 1
  assert_eq(bundle_read(World::new(), foreign), ERR_MALFORMED)
  let outside = bundle_scene().bundle_words()
  outside[3] = 1_000_000
  assert_eq(bundle_read(World::new(), outside), ERR_MALFORMED)
  let old = bundle_scene().bundle_words()
  old[2] = old[2] - 1
  assert_eq(bundle_read(World::new(), old), ERR_MALFORMED)
}

///|
fn bundle_mesh_store() -> MeshStore raise {
  let store = MeshStore::new()
  let triangle : FixedArray[Float] = FixedArray::makei(24, fn(
    index : Int32,
  ) -> Float {
    Float::from_int(index % 8) * 0.125F
  })
  let order : FixedArray[UInt32] = FixedArray::makei(3, fn(
    index : Int32,
  ) -> UInt32 {
    index.reinterpret_as_uint()
  })
  assert_eq(store.insert(triangle, order), 1)
  let skinned : FixedArray[Float] = FixedArray::makei(32, fn(
    index : Int32,
  ) -> Float {
    Float::from_int(index) * 0.03125F - 0.5F
  })
  let quad : FixedArray[UInt32] = FixedArray::makei(6, fn(
    index : Int32,
  ) -> UInt32 {
    (index % 4).reinterpret_as_uint()
  })
  let bake = MeshBake::{
    channels: 7,
    rays: 16,
    seed: 3,
    max_thickness: 1.5F,
    ao: FixedArray::makei(4, fn(index : Int32) -> Float {
      Float::from_int(index) * 0.25F
    }),
    curvature: FixedArray::makei(4, fn(_ : Int32) -> Float { 0.5F }),
    thickness: FixedArray::makei(4, fn(_ : Int32) -> Float { 0.125F }),
  }
  assert_eq(
    store.install(
      2,
      skinned,
      quad,
      Some(bake),
      FixedArray::makei(4, fn(index : Int32) -> Int32 {
        0xFF000000U.reinterpret_as_int() + index
      }),
      FixedArray::makei(2, fn(index : Int32) -> Int32 { index + 10 }),
      FixedArray::makei(8, fn(index : Int32) -> Int32 { index }),
      quads=3,
      charts=FixedArray::makei(8, fn(index : Int32) -> Int32 { index }),
    ),
    ERR_NONE,
  )
  assert_eq(store.live(), 2)
  store
}

///|
test "the stores' streams carry every record and give its hashes back" {
  let meshes = bundle_mesh_store()
  let first = meshes.get(1).unwrap()
  let second = meshes.get(2).unwrap()
  let words = meshes.bundle_words()
  let read = MeshStore::new()
  let cursor = @assets.BundleCursor::new()
  let view : ArrayView[Int32] = words
  assert_eq(read.read_bundle(@assets.BundleSource::of(view), cursor), ERR_NONE)
  assert_false(cursor.failed)
  assert_eq(cursor.at, words.length())
  assert_eq(read.live(), 2)
  assert_eq(read.get(1).unwrap().parameter_hash(), first.parameter_hash())
  assert_eq(read.get(2).unwrap().parameter_hash(), second.parameter_hash())
  assert_eq(read.get(2).unwrap().bake.unwrap().channels, 7)
  assert_eq(read.get(2).unwrap().colours.length(), 4)
  assert_eq(read.get(2).unwrap().bones()[1], 11)
  assert_eq(read.get(2).unwrap().skin()[7], 7)
  assert_eq(read.quads_of(2), 3)
  assert_eq(read.charts(2).length(), 8)
  assert_true(same_words(read.bundle_words(), words))

  let textures = TextureStore::new()
  let pixels : FixedArray[Byte] = FixedArray::makei(16, fn(
    index : Int32,
  ) -> Byte {
    (index * 17).to_byte()
  })
  assert_eq(
    textures.upload(2, 2, TEXTURE_WRAP_CLAMP, TEXTURE_FILTER_LINEAR, pixels),
    1,
  )
  let texture = textures.get(1).unwrap()
  let words = textures.bundle_words()
  let read = TextureStore::new()
  let cursor = @assets.BundleCursor::new()
  let view : ArrayView[Int32] = words
  assert_eq(read.read_bundle(@assets.BundleSource::of(view), cursor), ERR_NONE)
  assert_eq(cursor.at, words.length())
  assert_eq(read.get(1).unwrap().parameter_hash(), texture.parameter_hash())
  assert_eq(read.get(1).unwrap().pixels()[15].to_int(), 255)
  assert_eq(read.total_bytes(), 16)

  // a cut stream is refused, and one that asks for more than a record can hold
  let cut : Array[Int32] = []
  for index in 0..<(words.length() - 1) {
    cut.push(words[index])
  }
  let cut_view : ArrayView[Int32] = cut
  assert_eq(
    TextureStore::new().read_bundle(
      @assets.BundleSource::of(cut_view),
      @assets.BundleCursor::new(),
    ),
    ERR_MALFORMED,
  )
  let huge = textures.bundle_words()
  huge[6] = 2_000_000_000
  let huge_view : ArrayView[Int32] = huge
  assert_eq(
    TextureStore::new().read_bundle(
      @assets.BundleSource::of(huge_view),
      @assets.BundleCursor::new(),
    ),
    ERR_MALFORMED,
  )
}
