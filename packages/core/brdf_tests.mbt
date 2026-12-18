///|
// the environment command with the world's own values, its colour space, and
// the BRDF model asked for
fn model_environment(world : World, brdf_model : Int32) -> Command {
  Command::Environment(
    world.exposure(),
    world.ambient_color(),
    world.ambient_intensity(),
    world.ao_strength(),
    world.ao_radius(),
    world.bloom_strength(),
    world.bloom_threshold(),
    world.grade_saturation(),
    world.grade_contrast(),
    world.grade_vignette(),
    world.grade_lift(),
    world.grade_gamma(),
    world.grade_gain(),
    world.grade_tone(),
    world.sky_strength(),
    world.shadow_softness(),
    world.ssr_strength(),
    world.ambient_model(),
    world.lamp_shadows(),
    world.sky_background(),
    world.haze(),
    world.haze_distance(),
    world.star_field(),
    world.aperture(),
    world.focus(),
    world.auto_exposure(),
    world.colour_space(),
    brdf_model,
  )
}

///|
// the same with the ambient model asked for and the BRDF the world has
fn ambient_environment(world : World, ambient_model : Int32) -> Command {
  Command::Environment(
    world.exposure(),
    world.ambient_color(),
    world.ambient_intensity(),
    world.ao_strength(),
    world.ao_radius(),
    world.bloom_strength(),
    world.bloom_threshold(),
    world.grade_saturation(),
    world.grade_contrast(),
    world.grade_vignette(),
    world.grade_lift(),
    world.grade_gamma(),
    world.grade_gain(),
    world.grade_tone(),
    world.sky_strength(),
    world.shadow_softness(),
    world.ssr_strength(),
    ambient_model,
    world.lamp_shadows(),
    world.sky_background(),
    world.haze(),
    world.haze_distance(),
    world.star_field(),
    world.aperture(),
    world.focus(),
    world.auto_exposure(),
    world.colour_space(),
    world.brdf_model(),
  )
}

///|
test "the BRDF model is scene state: out of range is refused, the default mixes no word, and a bundle carries it" {
  let world = World::new()
  world.reset(5U)
  let base = world.state_hash()
  assert_eq(apply(world, model_environment(world, -1)), ERR_INVALID_VALUE)
  assert_eq(apply(world, model_environment(world, 2)), ERR_INVALID_VALUE)
  assert_eq(world.state_hash(), base)
  // legacy is the default: the state is the one of a world that never asked.
  // The twin is asked the same number of times, so that the two count alike
  let twin = world.copy()
  assert_eq(apply(world, model_environment(world, 0)), ERR_NONE)
  assert_eq(apply(twin, model_environment(twin, 0)), ERR_NONE)
  assert_eq(world.state_hash(), twin.state_hash())
  // energy is in the scalars, the state and the canonical digest
  assert_eq(apply(world, model_environment(world, 1)), ERR_NONE)
  assert_eq(apply(twin, model_environment(twin, 0)), ERR_NONE)
  assert_eq(world.brdf_model(), 1)
  assert_not_eq(world.scalars_hash(), twin.scalars_hash())
  assert_not_eq(world.state_hash(), twin.state_hash())
  assert_not_eq(
    Sha256::hex(world.canonical_sha256()),
    Sha256::hex(twin.canonical_sha256()),
  )
  // and out of them again
  assert_eq(apply(world, model_environment(world, 0)), ERR_NONE)
  assert_eq(apply(twin, model_environment(twin, 0)), ERR_NONE)
  assert_eq(world.scalars_hash(), twin.scalars_hash())
  assert_eq(world.state_hash(), twin.state_hash())
  assert_eq(
    Sha256::hex(world.canonical_sha256()),
    Sha256::hex(twin.canonical_sha256()),
  )
  // a world written out and read back keeps it
  let kept = World::new()
  kept.reset(5U)
  assert_eq(apply(kept, model_environment(kept, 1)), ERR_NONE)
  let words = kept.bundle_words()
  let fresh = World::new()
  fresh.reset(99U)
  let view : ArrayView[Int32] = words
  assert_eq(
    fresh.read_bundle(
      @assets.BundleSource::of(view),
      @assets.BundleCursor::new(),
    ),
    ERR_NONE,
  )
  assert_eq(fresh.brdf_model(), 1)
  assert_eq(fresh.state_hash(), kept.state_hash())
}

///|
test "a constant ambient light is a third model: one word in the state, apart from the other two" {
  let world = World::new()
  world.reset(5U)
  let twin = world.copy()
  assert_eq(apply(world, ambient_environment(world, 3)), ERR_INVALID_VALUE)
  assert_eq(world.state_hash(), twin.state_hash())
  // hemisphere and constant are two states, and so are sky and constant
  assert_eq(apply(world, ambient_environment(world, 2)), ERR_NONE)
  assert_eq(apply(twin, ambient_environment(twin, 0)), ERR_NONE)
  assert_eq(world.ambient_model(), 2)
  assert_not_eq(world.state_hash(), twin.state_hash())
  assert_eq(apply(twin, ambient_environment(twin, 1)), ERR_NONE)
  assert_not_eq(world.state_hash(), twin.state_hash())
  // the same model asked twice is the state of a world that was asked twice:
  // the hash carries the count of commands, so the two are compared alike
  let again = World::new()
  again.reset(5U)
  assert_eq(apply(again, ambient_environment(again, 2)), ERR_NONE)
  assert_eq(apply(again, ambient_environment(again, 2)), ERR_NONE)
  assert_eq(apply(world, ambient_environment(world, 2)), ERR_NONE)
  assert_eq(world.state_hash(), again.state_hash())
}
