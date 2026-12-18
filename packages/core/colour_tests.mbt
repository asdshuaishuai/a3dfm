///|
test "the sRGB curve is the standard's at its knee and its ends, and round-trips every byte" {
  // the two pieces meet where the standard says they do
  let knee = colour_to_linear(0.04045F, 1)
  assert_true((knee - 0.04045F / 12.92F).abs() < 1.0e-7F)
  assert_true((colour_to_linear(0.04045F - 1.0e-6F, 1) - knee).abs() < 1.0e-6F)
  // the linear piece is the identity scaled
  assert_true((colour_to_linear(0.02F, 1) - 0.02F / 12.92F).abs() < 1.0e-8F)
  // white is white and black is black
  assert_eq(colour_to_linear(1.0F, 1), 1.0F)
  assert_eq(colour_to_linear(0.0F, 1), 0.0F)
  // the mid-grey a display holds as 128 is 21.6% of the radiance of white
  let mid = colour_to_linear(128.0F / 255.0F, 1)
  assert_true((mid - 0.2158F).abs() < 2.0e-4F)
  // against the double precision reference on every byte
  let mut worst : Double = 0.0
  for byte in 0..<=255 {
    let value = Float::from_int(byte) / 255.0F
    let exact = value.to_double()
    let reference : Double = if exact <= 0.04045 {
      exact / 12.92
    } else {
      @math.pow((exact + 0.055) / 1.055, 2.4)
    }
    let read : Double = colour_to_linear(value, 1).to_double()
    let scale : Double = if reference > 0.0 { reference } else { 1.0 }
    let error : Double = (read - reference).abs() / scale
    if error > worst {
      worst = error
    }
  }
  assert_true(worst < 3.0e-5)
}

///|
test "encoding puts every byte back where it was, and the gamma path is what it always was" {
  let mut worst = 0.0F
  for byte in 0..<=255 {
    let value = Float::from_int(byte) / 255.0F
    let linear = colour_to_linear(value, 1)
    // a byte goes to radiance and comes back within a step of the last bit
    let back = colour_to_encoded(linear, 1)
    let error = (back - value).abs()
    if error > worst {
      worst = error
    }
  }
  // one byte is 1/255 wide: the round trip stays well inside it
  assert_true(worst < 1.0F / 510.0F)
  // the two pieces of the encode meet too
  let knee = colour_to_encoded(0.0031308F, 1)
  assert_true((knee - 0.0031308F * 12.92F).abs() < 1.0e-6F)
  // the default space reads and writes a pure gamma of 2.2, to the bit
  assert_eq(colour_to_linear(0.5F, 0), @math.powf(0.5F, 2.2F))
  assert_eq(colour_to_encoded(0.25F, 0), @math.powf(0.25F, 1.0F / 2.2F))
  // and the two spaces disagree most in the dark: the eighth level
  let eighth = 8.0F / 255.0F
  let gamma = colour_to_linear(eighth, 0)
  let srgb = colour_to_linear(eighth, 1)
  assert_true(srgb / gamma > 4.9F && srgb / gamma < 5.0F)
}

///|
// the environment command with the world's own values and the colour space asked for
fn colour_environment(world : World, colour_space : Int32) -> Command {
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
    colour_space,
    world.brdf_model(),
  )
}

///|
test "the colour space is scene state: out of range is refused, the default mixes no word, and a bundle carries it" {
  let world = World::new()
  world.reset(5U)
  let base = world.state_hash()
  assert_eq(apply(world, colour_environment(world, -1)), ERR_INVALID_VALUE)
  assert_eq(apply(world, colour_environment(world, 2)), ERR_INVALID_VALUE)
  assert_eq(world.state_hash(), base)
  // gamma22 is the default: the state is the one of a world that never asked.
  // The twin is asked the same number of times, so that the two count alike
  let twin = world.copy()
  assert_eq(apply(world, colour_environment(world, 0)), ERR_NONE)
  assert_eq(apply(twin, colour_environment(twin, 0)), ERR_NONE)
  assert_eq(world.state_hash(), twin.state_hash())
  // srgb is in the scalars, the state and the canonical digest
  assert_eq(apply(world, colour_environment(world, 1)), ERR_NONE)
  assert_eq(apply(twin, colour_environment(twin, 0)), ERR_NONE)
  assert_eq(world.colour_space(), 1)
  assert_not_eq(world.scalars_hash(), twin.scalars_hash())
  assert_not_eq(world.state_hash(), twin.state_hash())
  assert_not_eq(
    Sha256::hex(world.canonical_sha256()),
    Sha256::hex(twin.canonical_sha256()),
  )
  // and out of them again
  assert_eq(apply(world, colour_environment(world, 0)), ERR_NONE)
  assert_eq(apply(twin, colour_environment(twin, 0)), ERR_NONE)
  assert_eq(world.scalars_hash(), twin.scalars_hash())
  assert_eq(world.state_hash(), twin.state_hash())
  assert_eq(
    Sha256::hex(world.canonical_sha256()),
    Sha256::hex(twin.canonical_sha256()),
  )
  // a world written out and read back keeps it
  let kept = World::new()
  kept.reset(5U)
  assert_eq(apply(kept, colour_environment(kept, 1)), ERR_NONE)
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
  assert_eq(fresh.colour_space(), 1)
  assert_eq(fresh.state_hash(), kept.state_hash())
}
