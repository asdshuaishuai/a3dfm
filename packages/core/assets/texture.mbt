///|
pub const MAX_TEXTURES : Int32 = 64

///|
pub const MAX_TEXTURE_DIMENSION : Int32 = 4_096

///|
pub const MAX_TEXTURE_BYTES : Int32 = 67_108_864

///|
pub const MAX_TEXTURE_TOTAL_BYTES : Int32 = 100_663_296

///|
pub const TEXTURE_WRAP_REPEAT : Int32 = 0

///|
pub const TEXTURE_WRAP_CLAMP : Int32 = 1

///|
pub const TEXTURE_FILTER_NEAREST : Int32 = 0

///|
pub const TEXTURE_FILTER_LINEAR : Int32 = 1

///|
pub struct Texture {
  id : Int32
  width : Int32
  height : Int32
  wrap : Int32
  filter : Int32
  pixels : FixedArray[Byte]
  hash : UInt64
}

///|
pub struct TextureStore {
  textures : FixedArray[Texture?]
  mut count : Int32
  mut total_bytes : Int32
  // counts every call that may change what the store holds, as the mesh store does
  mut changes : Int32
}

///|
fn texture_mix(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn texture_hash(
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  pixels : FixedArray[Byte],
) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  hash = texture_mix(hash, width.reinterpret_as_uint().to_uint64())
  hash = texture_mix(hash, height.reinterpret_as_uint().to_uint64())
  hash = texture_mix(hash, wrap.reinterpret_as_uint().to_uint64())
  hash = texture_mix(hash, filter.reinterpret_as_uint().to_uint64())
  for pixel in pixels {
    hash = texture_mix(hash, pixel.to_int().reinterpret_as_uint().to_uint64())
  }
  hash
}

///|
pub fn TextureStore::new() -> TextureStore {
  TextureStore::{
    textures: FixedArray::make(MAX_TEXTURES, None),
    count: 0,
    total_bytes: 0,
    changes: 0,
  }
}

///|
pub fn TextureStore::upload(
  self : TextureStore,
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  pixels : FixedArray[Byte],
) -> Int32 {
  self.changes += 1
  if width < 1 ||
    width > MAX_TEXTURE_DIMENSION ||
    height < 1 ||
    height > MAX_TEXTURE_DIMENSION ||
    (wrap != TEXTURE_WRAP_REPEAT && wrap != TEXTURE_WRAP_CLAMP) ||
    (filter != TEXTURE_FILTER_NEAREST && filter != TEXTURE_FILTER_LINEAR) {
    return ERR_INVALID_VALUE
  }
  let byte_count = width * height * 4
  if pixels.length() != byte_count {
    return ERR_INVALID_VALUE
  }
  if self.total_bytes + byte_count > MAX_TEXTURE_TOTAL_BYTES {
    return ERR_CAPACITY
  }
  // the lowest free id, so a released slot is used again before a new one
  let mut id = 0
  for index in 0..<MAX_TEXTURES {
    if self.textures[index] is None {
      id = index + 1
      break
    }
  }
  if id == 0 {
    return ERR_CAPACITY
  }
  if id > self.count {
    self.count = id
  }
  self.textures[id - 1] = Some(Texture::{
    id,
    width,
    height,
    wrap,
    filter,
    pixels,
    hash: texture_hash(width, height, wrap, filter, pixels),
  })
  self.total_bytes += byte_count
  id
}

///|
pub fn TextureStore::get(self : TextureStore, id : Int32) -> Texture? {
  if id < 1 || id > MAX_TEXTURES {
    None
  } else {
    self.textures[id - 1]
  }
}

///|
pub fn TextureStore::count(self : TextureStore) -> Int32 {
  self.count
}

///|
pub fn TextureStore::changes(self : TextureStore) -> Int32 {
  self.changes
}

///|
pub fn TextureStore::total_bytes(self : TextureStore) -> Int32 {
  self.total_bytes
}

///|
pub fn TextureStore::release(self : TextureStore, id : Int32) -> Int32 {
  self.changes += 1
  if id < 1 || id > self.count || self.textures[id - 1] is None {
    ERR_NOT_FOUND
  } else {
    match self.textures[id - 1] {
      Some(texture) => {
        self.textures[id - 1] = None
        self.total_bytes -= texture.pixels.length()
        ERR_NONE
      }
      None => ERR_NOT_FOUND
    }
  }
}

///|
// empty a slot whatever it holds, its bytes leaving with it: what a rolled-back
// revision put into a hole
pub fn TextureStore::forget(self : TextureStore, id : Int32) -> Unit {
  self.changes += 1
  if id >= 1 && id <= MAX_TEXTURES {
    match self.textures[id - 1] {
      Some(texture) => {
        self.textures[id - 1] = None
        self.total_bytes -= texture.pixels.length()
      }
      None => ()
    }
  }
}

///|
// put back a texture as an earlier revision left it
pub fn TextureStore::restore(self : TextureStore, texture : Texture) -> Unit {
  self.changes += 1
  if texture.id >= 1 && texture.id <= self.count {
    // the revision may have put a new texture into the released slot
    match self.textures[texture.id - 1] {
      Some(held) => self.total_bytes -= held.pixels.length()
      None => ()
    }
    self.textures[texture.id - 1] = Some(texture)
    self.total_bytes += texture.pixels.length()
  }
}

///|
// the textures the store holds, a released slot not counted
pub fn TextureStore::live(self : TextureStore) -> Int32 {
  let mut total = 0
  for slot in self.textures {
    if slot is Some(_) {
      total += 1
    }
  }
  total
}

///|
pub fn TextureStore::truncate(self : TextureStore, keep_count : Int32) -> Unit {
  self.changes += 1
  let target = if keep_count < 0 {
    0
  } else if keep_count > self.count {
    self.count
  } else {
    keep_count
  }
  for index in target..<self.count {
    match self.textures[index] {
      Some(texture) => self.total_bytes -= texture.pixels.length()
      None => ()
    }
    self.textures[index] = None
  }
  self.count = target
}

///|
pub fn Texture::width(self : Texture) -> Int32 {
  self.width
}

///|
pub fn Texture::height(self : Texture) -> Int32 {
  self.height
}

///|
pub fn Texture::wrap(self : Texture) -> Int32 {
  self.wrap
}

///|
pub fn Texture::filter(self : Texture) -> Int32 {
  self.filter
}

///|
pub fn Texture::pixels(self : Texture) -> FixedArray[Byte] {
  self.pixels
}

///|
pub fn Texture::parameter_hash(self : Texture) -> UInt64 {
  self.hash
}

///|
test "texture upload assigns stable deterministic identities" {
  let store = TextureStore::new()
  let pixels = (
    [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255] :
    FixedArray[Byte])
  let first = store.upload(
    2,
    2,
    TEXTURE_WRAP_REPEAT,
    TEXTURE_FILTER_LINEAR,
    pixels,
  )
  let second = store.upload(
    2,
    2,
    TEXTURE_WRAP_REPEAT,
    TEXTURE_FILTER_LINEAR,
    pixels,
  )
  assert_eq(first, 1)
  assert_eq(second, 2)
  assert_eq(store.count(), 2)
  assert_eq(store.total_bytes(), 32)
  let first_texture = match store.get(first) {
    Some(texture) => texture
    None => abort("missing first texture")
  }
  let second_texture = match store.get(second) {
    Some(texture) => texture
    None => abort("missing second texture")
  }
  assert_eq(first_texture.parameter_hash(), second_texture.parameter_hash())
}

///|
test "texture upload validates dimensions sampling and byte count" {
  let store = TextureStore::new()
  let pixels = FixedArray::make(16, b'\xff')
  assert_eq(
    store.upload(2, 2, TEXTURE_WRAP_REPEAT, TEXTURE_FILTER_LINEAR, pixels),
    1,
  )
  assert_eq(
    store.upload(0, 2, TEXTURE_WRAP_REPEAT, TEXTURE_FILTER_LINEAR, pixels),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.upload(2, 2, 2, TEXTURE_FILTER_LINEAR, pixels),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.upload(2, 2, TEXTURE_WRAP_REPEAT, 2, pixels),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    store.upload(
      2,
      2,
      TEXTURE_WRAP_REPEAT,
      TEXTURE_FILTER_LINEAR,
      FixedArray::make(15, 0),
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(store.count(), 1)
}
