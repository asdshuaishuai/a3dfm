///|
fn sha256_of_text(text : String) -> String {
  let sha = Sha256::new()
  for index in 0..<text.length() {
    sha.update_byte(text[index].to_int().to_byte())
  }
  Sha256::hex(sha.digest())
}

///|
test "SHA-256 matches the vectors of FIPS 180-4" {
  assert_eq(
    sha256_of_text(""),
    "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855",
  )
  assert_eq(
    sha256_of_text("abc"),
    "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
  )
  assert_eq(
    sha256_of_text("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
    "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1",
  )
}

///|
test "SHA-256 pads every length around a block boundary the same way" {
  let expected = [
    (55, "9f4390f8d30c2dd92ec9f095b65e2b9ae9b0a925a5258e241c9f1e910f734318"),
    (56, "b35439a4ac6f0948b6d6f9e3c6af0f5f590ce20f1bde7090ef7970686ec6738a"),
    (57, "f13b2d724659eb3bf47f2dd6af1accc87b81f09f59f2b75e5c0bed6589dfe8c6"),
    (63, "7d3e74a05d7db15bce4ad9ec0658ea98e3f06eeecf16b4c6fff2da457ddc2f34"),
    (64, "ffe054fe7ae0cb6dc65c3af9b61d5209f439851db43d0ba5997337df154668eb"),
    (65, "635361c48bb9eab14198e76ea8ab7f1a41685d6ad62aa9146d301d4f17eb0ae0"),
    (119, "31eba51c313a5c08226adf18d4a359cfdfd8d2e816b13f4af952f7ea6584dcfb"),
    (120, "2f3d335432c70b580af0e8e1b3674a7c020d683aa5f73aaaedfdc55af904c21c"),
  ]
  for (count, digest) in expected {
    let mut text = ""
    for _ in 0..<count {
      text = text + "a"
    }
    assert_eq(sha256_of_text(text), digest)
  }
}

///|
test "a word is its four bytes least significant first, a double its eight" {
  let words = Sha256::new()
  words.update_word(0x03020100)
  words.update_word(0x07060504)
  assert_eq(
    Sha256::hex(words.digest()),
    "8a851ff82ee7048ad09ec3847f1ddf44944104d2cbd17ef4e3db22c6785a0d45",
  )
  let double = Sha256::new()
  double.update_double(1.0F)
  assert_eq(
    Sha256::hex(double.digest()),
    "6c3c396ed6b5c36dcae172271f462051b1266b851e92df3deea8ac65478fd712",
  )
  let negative = Sha256::new()
  negative.update_word(-1)
  negative.update_word(0x01020304)
  assert_eq(
    Sha256::hex(negative.digest()),
    "4b15cdcc82cb02dc0e44b5ea056cb32987fadf10596c1456ffdc2c9778010045",
  )
}

///|
test "a word after an odd number of bytes is the same four bytes" {
  let mixed = Sha256::new()
  mixed.update_byte(b'\x05')
  for index in 0..<80 {
    mixed.update_word(index * 0x01010101)
  }
  mixed.update_byte(b'\x06')
  let plain = Sha256::new()
  plain.update_byte(b'\x05')
  for index in 0..<80 {
    plain.update_byte(((index * 0x01010101) & 0xFF).to_byte())
    plain.update_byte((((index * 0x01010101) >> 8) & 0xFF).to_byte())
    plain.update_byte((((index * 0x01010101) >> 16) & 0xFF).to_byte())
    plain.update_byte((((index * 0x01010101) >> 24) & 0xFF).to_byte())
  }
  plain.update_byte(b'\x06')
  let digest = Sha256::hex(mixed.digest())
  assert_eq(digest, Sha256::hex(plain.digest()))
  assert_eq(
    digest, "8c4438ec38d1435e30956ff616ea0a9371999ad27460fb78c67a537701fb693d",
  )
}

///|
test "a run of bytes is the same bytes one at a time, wherever it starts and ends" {
  let bytes : FixedArray[Byte] = FixedArray::makei(1000, fn(
    index : Int32,
  ) -> Byte {
    ((index * 37 + 11) % 256).to_byte()
  })
  for
    (head, start, count) in [
      (0, 0, 1000),
      (1, 0, 999),
      (3, 5, 700),
      (64, 64, 64),
      (5, 990, 10),
      (63, 0, 65),
      (7, 3, 0),
    ] {
    let one = Sha256::new()
    let run = Sha256::new()
    for _ in 0..<head {
      one.update_byte(b'\x5A')
      run.update_byte(b'\x5A')
    }
    for index in start..<(start + count) {
      one.update_byte(bytes[index])
    }
    run.update_bytes(bytes, start, count)
    one.update_byte(b'\xA5')
    run.update_byte(b'\xA5')
    assert_eq(Sha256::hex(run.digest()), Sha256::hex(one.digest()))
  }
}
