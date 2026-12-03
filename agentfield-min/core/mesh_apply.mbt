///|
pub fn apply_build(
  world : World,
  meshes : MeshStore,
  kind : Int32,
  params : FixedArray[Int32],
  data : FixedArray[Float],
) -> Int32 {
  let id = meshes.build(kind, params, data)
  if id < 0 {
    let _ = world.fail(id)
  } else {
    world.succeed()
  }
  id
}

///|
fn fixed(value : Float) -> Int32 {
  (value * Float::from_int(ONE)).to_int()
}

///|
fn apply_no_data() -> FixedArray[Float] {
  ([] : FixedArray[Float])
}

///|
test "apply_build publishes mesh identity and leaves failures unsequenced" {
  let world = World::new()
  let store = MeshStore::new()
  let before = world.sequence()
  let id = apply_build(
    world,
    store,
    MESH_SPHERE,
    apply_params([fixed(1.0F), 8, 4]),
    apply_no_data(),
  )
  assert_eq(id, 1)
  assert_eq(world.sequence(), before + 1)
  assert_eq(
    apply_build(
      world,
      store,
      MESH_SPHERE,
      apply_params([fixed(-1.0F), 8, 4]),
      apply_no_data(),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.sequence(), before + 1)
  assert_eq(world.last_error(), ERR_INVALID_VALUE)
  assert_eq(store.count(), 1)
}

///|
fn apply_params(values : Array[Int32]) -> FixedArray[Int32] {
  let params = FixedArray::make(MESH_BUILD_PARAM_WORDS, 0)
  for index in 0..<values.length() {
    params[index] = values[index]
  }
  params
}
