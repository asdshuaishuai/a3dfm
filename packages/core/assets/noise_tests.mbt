///|
test "tile value noise is periodic, bounded and continuous across lattice lines" {
  for seed in [3, 91, 4096] {
    let near = tile_value_noise3(0.3F, 1.7F, 4.2F, 6, seed)
    let far = tile_value_noise3(6.3F, 7.7F, 10.2F, 6, seed)
    assert_true((near - far).abs() < 0.0001F)
    let wrapped = tile_value_noise3(5.9F, 0.1F, 2.5F, 6, seed)
    let negative = tile_value_noise3(-0.1F, 6.1F, 8.5F, 6, seed)
    assert_true((wrapped - negative).abs() < 0.0001F)
    for step in 0..<200 {
      let t = Float::from_int(step) / 200.0F * 6.0F
      let value = tile_value_noise3(t, 1.0F, 2.0F, 6, seed)
      assert_true(value >= -1.0F && value <= 1.0F)
    }
    let left = tile_value_noise3(4.0F - 0.0005F, 2.0F, 3.0F, 6, seed)
    let right = tile_value_noise3(4.0F + 0.0005F, 2.0F, 3.0F, 6, seed)
    assert_true((left - right).abs() < 0.002F)
    let seam_left = tile_value_noise3(5.995F, 2.0F, 3.0F, 6, seed)
    let seam_right = tile_value_noise3(0.005F, 2.0F, 3.0F, 6, seed)
    assert_true((seam_left - seam_right).abs() < 0.01F)
  }
}

///|
test "tile worley noise is periodic, bounded and peaks near cell centres" {
  for seed in [5, 77] {
    let near = tile_worley3(1.3F, 2.7F, 0.4F, 6, seed)
    let far = tile_worley3(7.3F, 8.7F, 6.4F, 6, seed)
    assert_true((near - far).abs() < 0.0001F)
    for a in 0..<6 {
      for b in 0..<6 {
        for c in 0..<6 {
          let value = tile_worley3(
            Float::from_int(a) + 0.5F,
            Float::from_int(b) + 0.5F,
            Float::from_int(c) + 0.5F,
            6,
            seed,
          )
          assert_true(value >= 0.0F && value <= 1.0F)
          assert_true(value > 0.4F)
        }
      }
    }
  }
}

///|
test "the noise texture is deterministic, seed dependent and matches its generators" {
  let side = 12
  let first = build_noise_texture(side, 11)
  let second = build_noise_texture(side, 11)
  assert_eq(first.length(), side * side * side * 4)
  for index in 0..<first.length() {
    assert_eq(first[index], second[index])
  }
  let changed = build_noise_texture(side, 12)
  let mut differing = 0
  for index in 0..<first.length() {
    if first[index] != changed[index] {
      differing += 1
    }
  }
  assert_true(differing > first.length() / 2)
  let at = fn(i : Int32, j : Int32, k : Int32, channel : Int32) -> Int32 {
    first[((k * side + j) * side + i) * 4 + channel].to_int()
  }
  let u = 3.5F / 12.0F
  let v = 5.5F / 12.0F
  let w = 7.5F / 12.0F
  let coarse = Float::from_int(NOISE_VALUE_PERIOD)
  let fine = Float::from_int(NOISE_CELL_PERIOD)
  assert_eq(
    at(3, 5, 7, 0),
    ((
      tile_value_noise3(
        u * coarse,
        v * coarse,
        w * coarse,
        NOISE_VALUE_PERIOD,
        11,
      ) +
      1.0F
    ) *
    127.5F)
    .round()
    .to_int(),
  )
  assert_eq(
    at(3, 5, 7, 1),
    (tile_worley3(u * coarse, v * coarse, w * coarse, NOISE_VALUE_PERIOD, 112) *
    255.0F)
    .round()
    .to_int(),
  )
  assert_eq(
    at(3, 5, 7, 2),
    ((
      tile_value_noise3(u * fine, v * fine, w * fine, NOISE_CELL_PERIOD, 18) +
      1.0F
    ) *
    127.5F)
    .round()
    .to_int(),
  )
  assert_eq(
    at(3, 5, 7, 3),
    (tile_worley3(u * fine, v * fine, w * fine, NOISE_CELL_PERIOD, 314) * 255.0F)
    .round()
    .to_int(),
  )
  assert_eq(noise_texture_hash(side, 11), noise_texture_hash(side, 11))
  assert_true(noise_texture_hash(side, 11) != noise_texture_hash(side, 12))
}
