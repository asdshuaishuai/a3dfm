///|
// a scene as it stands, laid out in the texture input's window, which is outside
// the heap: a scene's stream is tens of MiB, and the heap a scene of that size
// leaves has not room for a second copy of it. The stream is the world, the two
// stores, the tick and the three canonical digests; read back, the digests are
// worked out again and a stream that does not reproduce the two that are the
// scene's is refused, which is what says a scene loaded from storage is the one
// that was modelled

///|
// the stream's sections, each a tag and a length in words
const BUNDLE_WORLD : Int32 = 10

///|
const BUNDLE_MESHES : Int32 = 11

///|
const BUNDLE_TEXTURES : Int32 = 12

///|
const BUNDLE_TICK : Int32 = 13

///|
const BUNDLE_DIGESTS : Int32 = 14

///|
// the words of the three digests, as canonical_digest writes them after its header
const BUNDLE_DIGEST_WORDS : Int32 = 24

///|
// the digests that judge a bundle: the world's and the install's, eight words each.
// The plan's eight words ride behind them as the baker's record and are not
// required: a plan is laid out for the frame the engine is in, and a visitor's
// frame is not the one the bundle was baked in
const BUNDLE_JUDGED_WORDS : Int32 = 16

///|
// the window's room: the texture input's 64 MiB
const BUNDLE_WINDOW_WORDS : Int32 = 16_777_216

///|
fn bundle_window_word(at : Int32) -> Int32 {
  memory_load_u32(TEXTURE_INPUT_ADDRESS + at * 4).reinterpret_as_int()
}

///|
// a word into the window, and none past it: what ran past is counted, not written,
// for beyond the window lie the noise textures and the model input
fn bundle_window_put(at : Int32, word : Int32) -> Unit {
  if at >= 0 && at < BUNDLE_WINDOW_WORDS {
    memory_store_i32(TEXTURE_INPUT_ADDRESS + at * 4, word)
  }
}

///|
// the window as a stream to read
fn bundle_source(length : Int32) -> @core.BundleSource {
  { length, load: fn(at : Int32) -> Int32 { bundle_window_word(at) }, }
}

///|
// where the stream is being written, and whether it ran past the window
priv struct BundleWriter {
  mut at : Int32
  mut overflow : Bool
}

///|
fn BundleWriter::put(self : BundleWriter, word : Int32) -> Unit {
  if self.at < BUNDLE_WINDOW_WORDS {
    bundle_window_put(self.at, word)
  } else {
    self.overflow = true
  }
  self.at += 1
}

///|
// a section's tag and a place for its length: the content follows, and `close`
// writes the length of it
fn BundleWriter::section(self : BundleWriter, tag : Int32) -> Int32 {
  self.put(tag)
  let length_at = self.at
  self.put(0)
  length_at
}

///|
fn BundleWriter::close(self : BundleWriter, length_at : Int32) -> Unit {
  bundle_window_put(length_at, self.at - length_at - 1)
}

///|
// the scene as a stream in the window: how many words it is, for the host to read
// out. The three canonical digests go last, so a reader judges the stream by them
#export_name("bundle_size")
pub fn bundle_size() -> Int32 {
  if staged() {
    return @core.ERR_BUSY
  }
  let writer = BundleWriter::{ at: 0, overflow: false, }
  writer.put(@core.BUNDLE_MAGIC)
  writer.put(@core.BUNDLE_VERSION)
  writer.put(PROTOCOL_VERSION)
  writer.put(PLAN_VERSION)
  let world = runtime.world.bundle_words()
  let world_at = writer.section(BUNDLE_WORLD)
  for word in world {
    writer.put(word)
  }
  writer.close(world_at)
  let mesh_at = writer.section(BUNDLE_MESHES)
  ignore(
    runtime.meshes.write_bundle(fn(word : Int32) -> Unit { writer.put(word) }),
  )
  writer.close(mesh_at)
  let texture_at = writer.section(BUNDLE_TEXTURES)
  ignore(
    runtime.textures.write_bundle(fn(word : Int32) -> Unit { writer.put(word) }),
  )
  writer.close(texture_at)
  writer.put(BUNDLE_TICK)
  writer.put(1)
  writer.put(runtime.tick)
  // the digests as canonical_digest lays them out: world, install, plan
  ignore(canonical_digest())
  writer.put(BUNDLE_DIGESTS)
  writer.put(BUNDLE_DIGEST_WORDS)
  for index in 8..<(BUNDLE_DIGEST_WORDS + 8) {
    writer.put(
      memory_load_u32(CANONICAL_ADDRESS + index * 4).reinterpret_as_int(),
    )
  }
  if writer.overflow {
    return @core.ERR_CAPACITY
  }
  writer.at
}

///|
// the window's stream becomes the scene, whole: `length` words of it. A stream
// that is not one, ends early, names a protocol or a plan this engine does not
// speak, or does not reproduce its own world and install digests is
// ERR_MALFORMED and the scene stays as it was, the one before coming back by
// reference; one longer than the window is ERR_CAPACITY; a staged revision is
// ERR_BUSY
#export_name("bundle_commit")
pub fn bundle_commit(length : Int32) -> Int32 {
  if staged() {
    return @core.ERR_BUSY
  }
  if length < 8 || length > BUNDLE_WINDOW_WORDS {
    return @core.ERR_CAPACITY
  }
  let source = bundle_source(length)
  let cursor = @core.bundle_cursor()
  let magic = cursor.word(source)
  let version = cursor.word(source)
  let protocol = cursor.word(source)
  let plan = cursor.word(source)
  if cursor.failed ||
    magic != @core.BUNDLE_MAGIC ||
    version != @core.BUNDLE_VERSION ||
    protocol != PROTOCOL_VERSION ||
    plan != PLAN_VERSION {
    return @core.ERR_MALFORMED
  }
  let world = @core.World::new()
  let code = bundle_section(source, cursor, BUNDLE_WORLD)
  if code < 0 {
    return if cursor.failed { @core.ERR_MALFORMED } else { code }
  }
  let world_end = cursor.at + code
  if world.read_bundle(source, cursor) != @core.ERR_NONE ||
    cursor.at != world_end {
    return @core.ERR_MALFORMED
  }
  let meshes = @core.MeshStore::new()
  let code = bundle_section(source, cursor, BUNDLE_MESHES)
  if code < 0 {
    return if cursor.failed { @core.ERR_MALFORMED } else { code }
  }
  let mesh_end = cursor.at + code
  if meshes.read_bundle(source, cursor) != @core.ERR_NONE ||
    cursor.at != mesh_end {
    return @core.ERR_MALFORMED
  }
  let textures = @core.TextureStore::new()
  let code = bundle_section(source, cursor, BUNDLE_TEXTURES)
  if code < 0 {
    return if cursor.failed { @core.ERR_MALFORMED } else { code }
  }
  let texture_end = cursor.at + code
  if textures.read_bundle(source, cursor) != @core.ERR_NONE ||
    cursor.at != texture_end {
    return @core.ERR_MALFORMED
  }
  let code = bundle_section(source, cursor, BUNDLE_TICK)
  if code != 1 {
    return if cursor.failed { @core.ERR_MALFORMED } else { -1 }
  }
  let tick = cursor.word(source)
  let code = bundle_section(source, cursor, BUNDLE_DIGESTS)
  if code != BUNDLE_DIGEST_WORDS {
    return if cursor.failed { @core.ERR_MALFORMED } else { -1 }
  }
  let expected = FixedArray::makei(code, fn(_ : Int32) -> Int32 {
    cursor.word(source)
  })
  if cursor.failed || cursor.at != length || tick < 0 {
    return @core.ERR_MALFORMED
  }
  // what the scene names has to be in it
  if world.bundle_references(meshes, textures) != @core.ERR_NONE {
    return @core.ERR_MALFORMED
  }
  // the scene whole: the world and the two stores are swapped in by reference,
  // the ones before kept, for the digests can only be worked out on what a frame
  // reads
  let kept_world = runtime.world
  let kept_meshes = runtime.meshes
  let kept_textures = runtime.textures
  let kept_tick = runtime.tick
  runtime.world = world
  runtime.meshes = meshes
  runtime.textures = textures
  runtime.tick = tick
  bundle_forget_frames()
  ignore(canonical_digest())
  for index in 8..<(BUNDLE_JUDGED_WORDS + 8) {
    if memory_load_u32(CANONICAL_ADDRESS + index * 4).reinterpret_as_int() !=
      expected[index - 8] {
      // not the scene it says it is: the one before comes back whole
      runtime.world = kept_world
      runtime.meshes = kept_meshes
      runtime.textures = kept_textures
      runtime.tick = kept_tick
      bundle_forget_frames()
      return @core.ERR_MALFORMED
    }
  }
  @core.ERR_NONE
}

///|
// what a frame keeps of the scene before is not true of the scene now
fn bundle_forget_frames() -> Unit {
  runtime.sim_cache.clear()
  runtime.plan_length = 0
  runtime.plan_hash = 0UL
  runtime.install_length = 0
  runtime.install_hash = 0UL
  runtime.install_revision = 0
  runtime.authored_changes += 1
  touch_entities()
  runtime.install_valid = false
  runtime.frame_cache.valid = false
}

///|
// the words of a section that follows: its tag and a length that lies inside
// what is left. ERR_MALFORMED otherwise, and -1 for a tag that is not the one
// asked for
fn bundle_section(
  source : @core.BundleSource,
  cursor : @core.BundleCursor,
  tag : Int32,
) -> Int32 {
  let held = cursor.word(source)
  let length = cursor.word(source)
  if cursor.failed {
    return @core.ERR_MALFORMED
  }
  if held != tag {
    return -1
  }
  if length < 0 || length > source.length - cursor.at {
    cursor.failed = true
    return @core.ERR_MALFORMED
  }
  length
}

///|
// a texture's width, height, wrap and filter, then its pixels, written to the
// texture input's window: the byte count, or ERR_NOT_FOUND
#export_name("texture_read")
pub fn texture_read(id : Int32) -> Int32 {
  match runtime.textures.get(id) {
    Some(texture) => {
      memory_store_i32(TEXTURE_INPUT_ADDRESS, texture.width)
      memory_store_i32(TEXTURE_INPUT_ADDRESS + 4, texture.height)
      memory_store_i32(TEXTURE_INPUT_ADDRESS + 8, texture.wrap)
      memory_store_i32(TEXTURE_INPUT_ADDRESS + 12, texture.filter)
      let pixels = texture.pixels
      // four bytes a word: a scene's textures are tens of MiB, and a byte at a
      // time is four times the stores
      for at in 0..<(pixels.length() / 4) {
        memory_store_i32(
          TEXTURE_INPUT_ADDRESS + 16 + at * 4,
          (pixels[at * 4].to_int().reinterpret_as_uint() |
          (pixels[at * 4 + 1].to_int().reinterpret_as_uint() << 8) |
          (pixels[at * 4 + 2].to_int().reinterpret_as_uint() << 16) |
          (pixels[at * 4 + 3].to_int().reinterpret_as_uint() << 24)).reinterpret_as_int(),
        )
      }
      16 + pixels.length()
    }
    None => @core.ERR_NOT_FOUND
  }
}
