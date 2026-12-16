///|
// SHA-256 (FIPS 180-4) over a stream of bytes and little-endian 32-bit words
pub struct Sha256 {
  state : FixedArray[UInt32]
  block : FixedArray[UInt32]
  buffer : FixedArray[Byte]
  mut buffered : Int32
  mut length : UInt64
}

///|
let sha256_k : FixedArray[UInt32] = [
  0x428a2f98U, 0x71374491U, 0xb5c0fbcfU, 0xe9b5dba5U, 0x3956c25bU, 0x59f111f1U, 0x923f82a4U,
  0xab1c5ed5U, 0xd807aa98U, 0x12835b01U, 0x243185beU, 0x550c7dc3U, 0x72be5d74U, 0x80deb1feU,
  0x9bdc06a7U, 0xc19bf174U, 0xe49b69c1U, 0xefbe4786U, 0x0fc19dc6U, 0x240ca1ccU, 0x2de92c6fU,
  0x4a7484aaU, 0x5cb0a9dcU, 0x76f988daU, 0x983e5152U, 0xa831c66dU, 0xb00327c8U, 0xbf597fc7U,
  0xc6e00bf3U, 0xd5a79147U, 0x06ca6351U, 0x14292967U, 0x27b70a85U, 0x2e1b2138U, 0x4d2c6dfcU,
  0x53380d13U, 0x650a7354U, 0x766a0abbU, 0x81c2c92eU, 0x92722c85U, 0xa2bfe8a1U, 0xa81a664bU,
  0xc24b8b70U, 0xc76c51a3U, 0xd192e819U, 0xd6990624U, 0xf40e3585U, 0x106aa070U, 0x19a4c116U,
  0x1e376c08U, 0x2748774cU, 0x34b0bcb5U, 0x391c0cb3U, 0x4ed8aa4aU, 0x5b9cca4fU, 0x682e6ff3U,
  0x748f82eeU, 0x78a5636fU, 0x84c87814U, 0x8cc70208U, 0x90befffaU, 0xa4506cebU, 0xbef9a3f7U,
  0xc67178f2U,
]

///|
let sha256_h : FixedArray[UInt32] = [
  0x6a09e667U, 0xbb67ae85U, 0x3c6ef372U, 0xa54ff53aU, 0x510e527fU, 0x9b05688cU, 0x1f83d9abU,
  0x5be0cd19U,
]

///|
pub fn Sha256::new() -> Sha256 {
  Sha256::{
    state: FixedArray::makei(8, fn(index : Int32) -> UInt32 { sha256_h[index] }),
    block: FixedArray::make(64, 0U),
    buffer: FixedArray::make(64, b'\x00'),
    buffered: 0,
    length: 0UL,
  }
}

///|
fn Sha256::compress(self : Sha256) -> Unit {
  for index in 0..<16 {
    let base = index * 4
    self.block[index] = (self.buffer[base].to_int().reinterpret_as_uint() << 24) |
      (self.buffer[base + 1].to_int().reinterpret_as_uint() << 16) |
      (self.buffer[base + 2].to_int().reinterpret_as_uint() << 8) |
      self.buffer[base + 3].to_int().reinterpret_as_uint()
  }
  self.rounds()
  self.buffered = 0
}

///|
// the sixty-four rounds over the block as it stands: what a run of whole blocks
// goes through without the buffer
fn Sha256::rounds(self : Sha256) -> Unit {
  let block = self.block
  let constants = sha256_k
  for index in 16..<64 {
    let late = block[index - 15]
    let soon = block[index - 2]
    let s0 = ((late >> 7) | (late << 25)) ^
      ((late >> 18) | (late << 14)) ^
      (late >> 3)
    let s1 = ((soon >> 17) | (soon << 15)) ^
      ((soon >> 19) | (soon << 13)) ^
      (soon >> 10)
    block[index] = block[index - 16] + s0 + block[index - 7] + s1
  }
  let mut a = self.state[0]
  let mut b = self.state[1]
  let mut c = self.state[2]
  let mut d = self.state[3]
  let mut e = self.state[4]
  let mut f = self.state[5]
  let mut g = self.state[6]
  let mut h = self.state[7]
  for index in 0..<64 {
    let s1 = ((e >> 6) | (e << 26)) ^
      ((e >> 11) | (e << 21)) ^
      ((e >> 25) | (e << 7))
    let choose = (e & f) ^ ((e ^ 0xFFFFFFFFU) & g)
    let temp1 = h + s1 + choose + constants[index] + block[index]
    let s0 = ((a >> 2) | (a << 30)) ^
      ((a >> 13) | (a << 19)) ^
      ((a >> 22) | (a << 10))
    let major = (a & b) ^ (a & c) ^ (b & c)
    let temp2 = s0 + major
    h = g
    g = f
    f = e
    e = d + temp1
    d = c
    c = b
    b = a
    a = temp1 + temp2
  }
  self.state[0] = self.state[0] + a
  self.state[1] = self.state[1] + b
  self.state[2] = self.state[2] + c
  self.state[3] = self.state[3] + d
  self.state[4] = self.state[4] + e
  self.state[5] = self.state[5] + f
  self.state[6] = self.state[6] + g
  self.state[7] = self.state[7] + h
}

///|
// a run of bytes, the same bytes as one at a time: on a block boundary whole
// 64-byte blocks go straight into the block, which is where a texture's pixels
// live, and the head and tail go through the buffer
pub fn Sha256::update_bytes(
  self : Sha256,
  bytes : FixedArray[Byte],
  start : Int32,
  count : Int32,
) -> Unit {
  let end = start + count
  let mut at = start
  while at < end && self.buffered != 0 {
    self.update_byte(bytes[at])
    at += 1
  }
  while at + 64 <= end {
    for index in 0..<16 {
      let base = at + index * 4
      self.block[index] = (bytes[base].to_int().reinterpret_as_uint() << 24) |
        (bytes[base + 1].to_int().reinterpret_as_uint() << 16) |
        (bytes[base + 2].to_int().reinterpret_as_uint() << 8) |
        bytes[base + 3].to_int().reinterpret_as_uint()
    }
    self.rounds()
    self.length += 64UL
    at += 64
  }
  while at < end {
    self.update_byte(bytes[at])
    at += 1
  }
}

///|
pub fn Sha256::update_byte(self : Sha256, byte : Byte) -> Unit {
  self.buffer[self.buffered] = byte
  self.buffered += 1
  self.length += 1UL
  if self.buffered == 64 {
    self.compress()
  }
}

///|
// the four bytes of a word, least significant first; on a word boundary the
// four go straight into the block, which is where every stream of words lives
pub fn Sha256::update_word(self : Sha256, word : Int32) -> Unit {
  let at = self.buffered
  let value = word.reinterpret_as_uint()
  if at % 4 == 0 && at <= 60 {
    self.buffer[at] = (value & 0xFFU).to_byte()
    self.buffer[at + 1] = ((value >> 8) & 0xFFU).to_byte()
    self.buffer[at + 2] = ((value >> 16) & 0xFFU).to_byte()
    self.buffer[at + 3] = ((value >> 24) & 0xFFU).to_byte()
    self.length += 4UL
    if at == 60 {
      self.compress()
    } else {
      self.buffered = at + 4
    }
  } else {
    self.update_byte((value & 0xFFU).to_byte())
    self.update_byte(((value >> 8) & 0xFFU).to_byte())
    self.update_byte(((value >> 16) & 0xFFU).to_byte())
    self.update_byte(((value >> 24) & 0xFFU).to_byte())
  }
}

///|
// the eight bytes of a double's IEEE 754 bit pattern, least significant first
pub fn Sha256::update_double(self : Sha256, value : Float) -> Unit {
  let bits = value.to_double().reinterpret_as_uint64()
  let words = bits.reinterpret_as_int64()
  self.update_word((words & 0xFFFF_FFFFL).to_int())
  self.update_word(((words >> 32) & 0xFFFF_FFFFL).to_int())
}

///|
pub fn Sha256::digest(self : Sha256) -> FixedArray[Byte] {
  let length = self.length
  self.update_byte(b'\x80')
  while self.buffered != 56 {
    self.update_byte(b'\x00')
  }
  let bits = length * 8UL
  for shift in [56, 48, 40, 32, 24, 16, 8, 0] {
    self.update_byte(((bits >> shift) & 0xFFUL).to_byte())
  }
  let output = FixedArray::make(32, b'\x00')
  for index in 0..<8 {
    let word = self.state[index]
    output[index * 4] = ((word >> 24) & 0xFFU).to_byte()
    output[index * 4 + 1] = ((word >> 16) & 0xFFU).to_byte()
    output[index * 4 + 2] = ((word >> 8) & 0xFFU).to_byte()
    output[index * 4 + 3] = (word & 0xFFU).to_byte()
  }
  output
}

///|
pub fn Sha256::hex(bytes : FixedArray[Byte]) -> String {
  let mut text = ""
  for index in 0..<bytes.length() {
    if bytes[index].to_int() < 16 {
      text = text + "0"
    }
    text = text + bytes[index].to_string(radix=16)
  }
  text
}
