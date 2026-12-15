///|
fn field_bits(value : Float) -> Int32 {
  value.reinterpret_as_int()
}

///|
fn field_byte(value : Float) -> Int32 {
  let cut = if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
  (cut * 255.0F + 0.5F).floor().to_int() & 0xFF
}

///|
fn field_program(words : Array[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(words.length(), fn(index : Int32) -> Int32 { words[index] })
}

///|
// what a program came to: its error code, or none
fn field_verdict(words : FixedArray[Int32]) -> Int32 {
  match field_compile(words) {
    Err(code) => code
    Ok(_compiled) => ERR_NONE
  }
}

///|
// four constants: a texture of one colour, alpha included
fn field_flat(
  red : Float,
  green : Float,
  blue : Float,
  alpha : Float,
) -> FixedArray[Int32] {
  field_program([
    FIELD_CONST,
    field_bits(red),
    FIELD_CONST,
    field_bits(green),
    FIELD_CONST,
    field_bits(blue),
    FIELD_CONST,
    field_bits(alpha),
  ])
}

///|
// one noise over the texel's u and v, then alpha
fn field_noise_program(
  cells : Float,
  seed : Float,
  hash : Int32,
  blend : Int32,
) -> FixedArray[Int32] {
  field_program([
    FIELD_U,
    FIELD_V,
    FIELD_NOISE,
    0,
    1,
    field_bits(cells),
    field_bits(seed),
    hash,
    blend,
    FIELD_CONST,
    field_bits(1.0F),
    FIELD_CONST,
    field_bits(1.0F),
    FIELD_CONST,
    field_bits(1.0F),
  ])
}

///|
test "a word names the single-precision number whose bits it is" {
  assert_eq(field_word_float(0x3F800000), 1.0F)
  assert_eq(field_word_float(0x3F000000), 0.5F)
  assert_eq(field_word_float(0xC0000000), -2.0F)
  // and a number typed the way a page types one, round trip
  assert_eq(
    field_bits(field_word_float(field_bits(12.9898F))),
    field_bits(12.9898F),
  )
  assert_eq(field_bits(field_word_float(0x41200000)), field_bits(10.0F))
  // the smallest there is, and the largest fraction of the unit square
  assert_eq(field_bits(field_word_float(0x00000001)), 0x00000001)
  assert_eq(field_bits(field_word_float(0x3F7FFFFF)), 0x3F7FFFFF)
  // infinity, both ways
  assert_true(field_word_float(0x7F800000) > 1.0e30F)
  assert_true(field_word_float(0xFF800000) < -1.0e30F)
}

///|
test "a program is refused when a word is not what its opcode says" {
  // fewer than four nodes
  assert_eq(
    field_verdict(
      field_program([FIELD_CONST, 0, FIELD_CONST, 0, FIELD_CONST, 0]),
    ),
    ERR_MALFORMED,
  )
  // an opcode that is not one
  assert_eq(
    field_verdict(
      field_program([
        99,
        0,
        0,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
      ]),
    ),
    ERR_MALFORMED,
  )
  // a node named before it exists
  assert_eq(
    field_verdict(
      field_program([
        FIELD_ADD,
        3,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
      ]),
    ),
    ERR_MALFORMED,
  )
  // a node cut short by the end of the program
  assert_eq(
    field_verdict(field_program([FIELD_CONST, 0, FIELD_ADD, 0])),
    ERR_MALFORMED,
  )
  // a lattice under one cell, and a hash and a blend that are not one of theirs
  assert_eq(
    field_verdict(
      field_noise_program(0.5F, 3.0F, FIELD_HASH_WRAP, FIELD_BLEND_ROWS),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    field_verdict(field_noise_program(4.0F, 3.0F, 7, FIELD_BLEND_ROWS)),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    field_verdict(field_noise_program(4.0F, 3.0F, FIELD_HASH_WRAP, 5)),
    ERR_INVALID_VALUE,
  )
  // plates of no cells, and a channel that is not one of the three
  assert_eq(
    field_verdict(
      field_program([
        FIELD_U,
        FIELD_V,
        FIELD_PLATE,
        0,
        1,
        0,
        4,
        field_bits(1.0F),
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
      ]),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    field_verdict(
      field_program([
        FIELD_U,
        FIELD_V,
        FIELD_PLATE,
        0,
        1,
        4,
        4,
        field_bits(1.0F),
        3,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
        FIELD_CONST,
        0,
      ]),
    ),
    ERR_INVALID_VALUE,
  )
}

///|
test "the same program bakes the same texture twice, four bytes a texel, red first" {
  let words = field_flat(0.25F, 0.5F, 1.0F, 1.0F)
  let first = field_bake(4, 3, words)
  let second = field_bake(4, 3, words)
  assert_true(first is Ok(_))
  assert_eq(first.unwrap().length(), 48)
  assert_eq(first.unwrap().length(), second.unwrap().length())
  for index in 0..<48 {
    assert_eq(first.unwrap()[index], second.unwrap()[index])
  }
  // 0.25, 0.5 and 1 of the way to 255, rounded
  assert_eq(field_byte(0.25F), 64)
  assert_eq(field_byte(0.5F), 128)
  let pixel = first.unwrap()
  assert_eq(pixel[0].to_int(), 64)
  assert_eq(pixel[1].to_int(), 128)
  assert_eq(pixel[2].to_int(), 255)
  assert_eq(pixel[3].to_int(), 255)
  assert_eq(pixel[44].to_int(), 64)
}

///|
test "a value outside 0..1 is cut to it before it is a byte" {
  let words = field_program([
    FIELD_CONST,
    field_bits(-3.0F),
    FIELD_CONST,
    field_bits(7.0F),
    FIELD_CONST,
    field_bits(0.996F),
    FIELD_CONST,
    field_bits(1.0F),
  ])
  let pixel = field_bake(1, 1, words).unwrap()
  assert_eq(pixel[0].to_int(), 0)
  assert_eq(pixel[1].to_int(), 255)
  assert_eq(pixel[2].to_int(), field_byte(0.996F))
}

///|
test "u and v run from half a texel in to half a texel short of the side" {
  let words = field_program([
    FIELD_U,
    FIELD_V,
    FIELD_CONST,
    field_bits(0.0F),
    FIELD_CONST,
    field_bits(1.0F),
  ])
  let pixel = field_bake(4, 2, words).unwrap()
  // (across + 0.5) / 4: an eighth, three eighths, five, seven
  for across in 0..<4 {
    assert_eq(
      pixel[across * 4].to_int(),
      field_byte((Float::from_int(across) + 0.5F) / 4.0F),
    )
  }
  // (along + 0.5) / 2: a quarter, three quarters
  assert_eq(pixel[1].to_int(), field_byte(0.25F))
  assert_eq(pixel[4 * 4 + 1].to_int(), field_byte(0.75F))
}

///|
test "the noise tiles over the unit square and stays under one" {
  for cells in [1, 2, 3, 8, 16, 61] {
    for hash in [FIELD_HASH_WRAP, FIELD_HASH_UNSIGNED, FIELD_HASH_SINE] {
      for blend in [FIELD_BLEND_ROWS, FIELD_BLEND_TERMS] {
        for step in 0..<=16 {
          let along = Float::from_int(step) / 16.0F
          let left = field_noise(
            0.0F,
            along,
            Float::from_int(cells),
            11.0F,
            hash,
            blend,
          )
          let right = field_noise(
            1.0F,
            along,
            Float::from_int(cells),
            11.0F,
            hash,
            blend,
          )
          assert_eq(field_bits(left), field_bits(right))
          let low = field_noise(
            along,
            0.0F,
            Float::from_int(cells),
            11.0F,
            hash,
            blend,
          )
          let high = field_noise(
            along,
            1.0F,
            Float::from_int(cells),
            11.0F,
            hash,
            blend,
          )
          assert_eq(field_bits(low), field_bits(high))
          assert_true(left >= 0.0F && left < 1.0F)
        }
      }
    }
  }
}

///|
test "a baked texel is the noise at the texel's centre" {
  for hash in [FIELD_HASH_WRAP, FIELD_HASH_UNSIGNED, FIELD_HASH_SINE] {
    for blend in [FIELD_BLEND_ROWS, FIELD_BLEND_TERMS] {
      let words = field_noise_program(6.0F, 29.0F, hash, blend)
      let pixel = field_bake(5, 4, words).unwrap()
      for along in 0..<4 {
        for across in 0..<5 {
          let u = (Float::from_int(across) + 0.5F) / 5.0F
          let v = (Float::from_int(along) + 0.5F) / 4.0F
          let expected = field_byte(field_noise(u, v, 6.0F, 29.0F, hash, blend))
          assert_eq(pixel[(along * 5 + across) * 4].to_int(), expected)
        }
      }
    }
  }
}

///|
test "a node two nodes read is one node, and the last four are the channels" {
  // red and green both half of the same noise, blue its double, alpha one
  let words = field_program([
    FIELD_U,
    FIELD_V,
    FIELD_NOISE,
    0,
    1,
    field_bits(5.0F),
    field_bits(2.0F),
    FIELD_HASH_WRAP,
    FIELD_BLEND_ROWS,
    FIELD_CONST,
    field_bits(0.5F),
    FIELD_MUL,
    2,
    3,
    FIELD_MUL,
    2,
    3,
    FIELD_ADD,
    4,
    4,
    FIELD_CONST,
    field_bits(1.0F),
  ])
  let pixel = field_bake(3, 3, words).unwrap()
  for along in 0..<3 {
    for across in 0..<3 {
      let u = (Float::from_int(across) + 0.5F) / 3.0F
      let v = (Float::from_int(along) + 0.5F) / 3.0F
      let noise = field_noise(
        u,
        v,
        5.0F,
        2.0F,
        FIELD_HASH_WRAP,
        FIELD_BLEND_ROWS,
      )
      let at = (along * 3 + across) * 4
      assert_eq(pixel[at].to_int(), field_byte(noise * 0.5F))
      assert_eq(pixel[at + 1].to_int(), field_byte(noise * 0.5F))
      assert_eq(pixel[at + 2].to_int(), field_byte(noise * 0.5F * 2.0F))
      assert_eq(pixel[at + 3].to_int(), 255)
    }
  }
}

///|
test "a texture the engine could not hold is refused before a texel is shaded" {
  let words = field_flat(0.0F, 0.0F, 0.0F, 1.0F)
  assert_eq(field_bake(0, 4, words), Err(ERR_INVALID_VALUE))
  assert_eq(field_bake(4, 0, words), Err(ERR_INVALID_VALUE))
  assert_eq(field_bake(4097, 4, words), Err(ERR_INVALID_VALUE))
}

///|
test "the plates of a lattice: the nearest distance, the gap to the second, a number of the plate" {
  // the middle of a plate is nearer than its corner is to any other
  let near = field_plate(0.5F, 0.5F, 1, 1, 3.0F, 0)
  assert_true(near >= 0.0F && near < 1.5F)
  // on a lattice of one plate the second is as far as the first: the gap closes
  let gap = field_plate(0.5F, 0.5F, 1, 1, 3.0F, 1)
  assert_true(gap >= 0.0F)
  // the plate's own number is a fraction under one
  let plate = field_plate(0.5F, 0.5F, 1, 1, 3.0F, 2)
  assert_true(plate >= 0.0F && plate < 1.0F)
  // the same point gives the same plate however it is asked
  assert_eq(
    field_bits(field_plate(0.25F, 0.75F, 4, 4, 7.0F, 2)),
    field_bits(field_plate(0.25F, 0.75F, 4, 4, 7.0F, 2)),
  )
}
