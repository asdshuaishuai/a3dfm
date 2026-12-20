///|
// "AFB1": a scene as it stands, version 1
pub const BUNDLE_MAGIC : Int32 = 0x31424641

///|
pub const BUNDLE_VERSION : Int32 = 1

///|
// a reader's place in a stream of words: one past the last word taken, and
// whether a word was asked for past the end, which every later take repeats
pub(all) struct BundleCursor {
  mut at : Int32
  mut failed : Bool
}

///|
pub fn BundleCursor::new() -> BundleCursor {
  { at: 0, failed: false, }
}

///|
// where a reader takes its words from: an array a test hands, or a window of linear
// memory the engine's own stream is read back through, which keeps a scene's stream
// off the heap
pub(all) struct BundleSource {
  length : Int32
  load : (Int32) -> Int32
}

///|
pub fn BundleSource::of(words : ArrayView[Int32]) -> BundleSource {
  { length: words.length(), load: fn(at : Int32) -> Int32 { words[at] }, }
}

///|
pub fn BundleCursor::word(self : BundleCursor, source : BundleSource) -> Int32 {
  if self.failed || self.at < 0 || self.at >= source.length {
    self.failed = true
    0
  } else {
    let loader = source.load
    let value = loader(self.at)
    self.at += 1
    value
  }
}

///|
// an axis of the world frame on the stream: inside an Int32 it is the one word it
// always was, any other is the marker word (Int32's least value, never a narrow
// axis) followed by its low and high words
pub fn bundle_put_wide(put : (Int32) -> Unit, value : Int64) -> Unit {
  if value > -2_147_483_648L && value <= 2_147_483_647L {
    put(value.to_int())
  } else {
    put(-2_147_483_648)
    put((value & 0xFFFF_FFFFL).to_int())
    put((value >> 32).to_int())
  }
}

///|
pub fn BundleCursor::wide(self : BundleCursor, source : BundleSource) -> Int64 {
  let first = self.word(source)
  if first != -2_147_483_648 {
    first.to_int64()
  } else {
    let low = self.word(source).to_int64() & 0xFFFF_FFFFL
    let high = self.word(source).to_int64() << 32
    high | low
  }
}

///|
// a single-precision number's bit pattern as a word, and back
pub fn bundle_float_word(value : Float) -> Int32 {
  value.reinterpret_as_uint().reinterpret_as_int()
}

///|
// a count a stream names for an array: negative or past the ceiling is a stream
// that cannot be read
fn bundle_length(length : Int32, ceiling : Int32) -> Bool {
  length >= 0 && length <= ceiling
}

///|
// the meshes the store holds as words, in id order: the count, then per mesh its
// id, its topology and quad count, its vertices, its indices, its vertex colours,
// bones, skin, bake and charts, each array by its length. The hashes are left out:
// a reader works them out again from the content
pub fn MeshStore::write_bundle(
  self : MeshStore,
  put : (Int32) -> Unit,
) -> Int32 {
  let mut count = 1
  put(self.live())
  for id in 1..<=self.count {
    match self.meshes[id - 1] {
      Some(mesh) => {
        put(id)
        put(mesh.topology)
        put(self.quads[id - 1])
        put(mesh.vertices.length())
        for value in mesh.vertices {
          put(bundle_float_word(value))
        }
        put(mesh.indices.length())
        for index in mesh.indices {
          put(index.reinterpret_as_int())
        }
        put(mesh.colours.length())
        for colour in mesh.colours {
          put(colour)
        }
        put(mesh.bones.length())
        for bone in mesh.bones {
          put(bone)
        }
        put(mesh.skin.length())
        for word in mesh.skin {
          put(word)
        }
        let mut held = 5 +
          mesh.vertices.length() +
          mesh.indices.length() +
          mesh.colours.length() +
          mesh.bones.length() +
          mesh.skin.length()
        match mesh.bake {
          Some(bake) => {
            put(1)
            put(bake.channels)
            put(bake.rays)
            put(bake.seed)
            put(bundle_float_word(bake.max_thickness))
            for field in [bake.ao, bake.curvature, bake.thickness] {
              put(field.length())
              for value in field {
                put(bundle_float_word(value))
              }
            }
            held = held +
              8 +
              bake.ao.length() +
              bake.curvature.length() +
              bake.thickness.length()
          }
          None => put(0)
        }
        let charts = self.charts[id - 1]
        put(charts.length())
        for chart in charts {
          put(chart)
        }
        count = count + held + 1 + charts.length()
      }
      None => ()
    }
  }
  count
}

///|
pub fn MeshStore::bundle_words(self : MeshStore) -> Array[Int32] {
  let words : Array[Int32] = []
  ignore(self.write_bundle(fn(word : Int32) -> Unit { words.push(word) }))
  words
}

///|
// every mesh forgotten, the store as it was made
pub fn MeshStore::clear(self : MeshStore) -> Unit {
  self.changes += 1
  for index in 0..<MAX_MESHES {
    self.meshes[index] = None
    self.quads[index] = 0
    self.charts[index] = FixedArray::make(0, 0)
    self.trees[index] = None
    self.clusters[index] = None
  }
  self.count = 0
}

///|
// a mesh into the slot its id names, with the face and chart metadata and the bake
// it carries: what a stream hands back. The content is checked as an upload checks
// it and the hashes are worked out again, so nothing a stream says about itself
// is believed
pub fn MeshStore::install(
  self : MeshStore,
  id : Int32,
  vertices : FixedArray[Float],
  indices : FixedArray[UInt32],
  bake : MeshBake?,
  colours : FixedArray[Int32],
  bones : FixedArray[Int32],
  skin : FixedArray[Int32],
  topology~ : Int32 = MESH_TOPOLOGY_TRIANGLES,
  quads~ : Int32 = 0,
  charts~ : FixedArray[Int32] = FixedArray::make(0, 0),
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_MESHES || self.meshes[id - 1] is Some(_) {
    return ERR_INVALID_VALUE
  }
  let vertex_count = vertices.length() / MESH_VERTEX_FLOATS
  let min_count = if topology == MESH_TOPOLOGY_TRIANGLES { 3 } else { 2 }
  let bad_stride = if topology == MESH_TOPOLOGY_TRIANGLES {
    indices.length() % 3 != 0
  } else if topology == MESH_TOPOLOGY_LINES {
    indices.length() % 2 != 0
  } else {
    false
  }
  let attributes_ok = (
      colours.length() == 0 || colours.length() == vertex_count
    ) &&
    bones.length() <= MAX_SKIN_BONES &&
    (skin.length() == 0 || skin.length() == vertex_count * 2) &&
    (bones.length() == 0) == (skin.length() == 0) &&
    charts.length() % 4 == 0
  let bake_ok = match bake {
    Some(held) =>
      held.ao.length() == vertex_count &&
      held.curvature.length() == vertex_count &&
      held.thickness.length() == vertex_count
    None => true
  }
  if vertices.length() < min_count * MESH_VERTEX_FLOATS ||
    vertices.length() % MESH_VERTEX_FLOATS != 0 ||
    vertex_count > MAX_MESH_VERTICES ||
    indices.length() < min_count ||
    bad_stride ||
    indices.length() > MAX_MESH_INDICES ||
    !attributes_ok ||
    !bake_ok ||
    !mesh_vertices_finite(vertices) {
    return ERR_INVALID_VALUE
  }
  for index in indices {
    if index.reinterpret_as_int() >= vertex_count {
      return ERR_INVALID_VALUE
    }
  }
  if id > self.count {
    self.count = id
  }
  self.quads[id - 1] = quads
  self.charts[id - 1] = charts
  let geometry = mesh_hash(vertices, indices, topology~)
  self.meshes[id - 1] = Some(Mesh::{
    id,
    vertices,
    indices,
    hash: mesh_full_hash(
      vertices,
      indices,
      bake,
      colours,
      bones,
      skin,
      topology~,
    ),
    geometry,
    bounds: mesh_bounds(vertices),
    bake,
    colours,
    bones,
    skin,
    topology,
  })
  ERR_NONE
}

///|
// the meshes of a stream into the slots their ids name, what the store held
// forgotten first. ERR_MALFORMED when the stream ends early or says what a mesh
// cannot be; the store is then left as the stream's sound part made it
pub fn MeshStore::read_bundle(
  self : MeshStore,
  source : BundleSource,
  cursor : BundleCursor,
) -> Int32 {
  let count = cursor.word(source)
  if count < 0 || count > MAX_MESHES {
    return ERR_MALFORMED
  }
  self.clear()
  for _ in 0..<count {
    let id = cursor.word(source)
    let topology = cursor.word(source)
    let quads = cursor.word(source)
    let vertex_length = cursor.word(source)
    if cursor.failed ||
      !bundle_length(vertex_length, MAX_MESH_VERTICES * MESH_VERTEX_FLOATS) ||
      quads < 0 {
      return ERR_MALFORMED
    }
    let vertices = FixedArray::makei(vertex_length, fn(_ : Int32) -> Float {
      field_word_float(cursor.word(source))
    })
    let index_length = cursor.word(source)
    if cursor.failed || !bundle_length(index_length, MAX_MESH_INDICES) {
      return ERR_MALFORMED
    }
    let indices = FixedArray::makei(index_length, fn(_ : Int32) -> UInt32 {
      cursor.word(source).reinterpret_as_uint()
    })
    let colours = bundle_int_array(source, cursor, MAX_MESH_VERTICES)
    let bones = bundle_int_array(source, cursor, MAX_SKIN_BONES)
    let skin = bundle_int_array(source, cursor, MAX_MESH_VERTICES * 2)
    let baked = cursor.word(source)
    let bake : MeshBake? = if cursor.failed {
      None
    } else if baked == 1 {
      let channels = cursor.word(source)
      let rays = cursor.word(source)
      let seed = cursor.word(source)
      let max_thickness = field_word_float(cursor.word(source))
      let ao = bundle_float_array(source, cursor, MAX_MESH_VERTICES)
      let curvature = bundle_float_array(source, cursor, MAX_MESH_VERTICES)
      let thickness = bundle_float_array(source, cursor, MAX_MESH_VERTICES)
      Some({ channels, rays, seed, max_thickness, ao, curvature, thickness, })
    } else if baked == 0 {
      None
    } else {
      return ERR_MALFORMED
    }
    let charts = bundle_int_array(source, cursor, MAX_MESH_INDICES)
    if cursor.failed {
      return ERR_MALFORMED
    }
    if self.install(
        id,
        vertices,
        indices,
        bake,
        colours,
        bones,
        skin,
        topology~,
        quads~,
        charts~,
      ) !=
      ERR_NONE {
      return ERR_MALFORMED
    }
  }
  ERR_NONE
}

///|
fn bundle_int_array(
  source : BundleSource,
  cursor : BundleCursor,
  ceiling : Int32,
) -> FixedArray[Int32] {
  let length = cursor.word(source)
  if !bundle_length(length, ceiling) {
    cursor.failed = true
    return FixedArray::make(0, 0)
  }
  FixedArray::makei(length, fn(_ : Int32) -> Int32 { cursor.word(source) })
}

///|
fn bundle_float_array(
  source : BundleSource,
  cursor : BundleCursor,
  ceiling : Int32,
) -> FixedArray[Float] {
  let length = cursor.word(source)
  if !bundle_length(length, ceiling) {
    cursor.failed = true
    return FixedArray::make(0, 0.0F)
  }
  FixedArray::makei(length, fn(_ : Int32) -> Float {
    field_word_float(cursor.word(source))
  })
}

///|
// the textures the store holds as words, in id order: the count, then per texture
// its id, size, wrap, filter and pixels, four bytes a word
pub fn TextureStore::write_bundle(
  self : TextureStore,
  put : (Int32) -> Unit,
) -> Int32 {
  let mut count = 1
  put(self.live())
  for id in 1..<=self.count {
    match self.textures[id - 1] {
      Some(texture) => {
        put(id)
        put(texture.width)
        put(texture.height)
        put(texture.wrap)
        put(texture.filter)
        put(texture.pixels.length())
        let bytes = texture.pixels
        for at in 0..<(bytes.length() / 4) {
          put(
            (bytes[at * 4].to_int().reinterpret_as_uint() |
            (bytes[at * 4 + 1].to_int().reinterpret_as_uint() << 8) |
            (bytes[at * 4 + 2].to_int().reinterpret_as_uint() << 16) |
            (bytes[at * 4 + 3].to_int().reinterpret_as_uint() << 24)).reinterpret_as_int(),
          )
        }
        count = count + 6 + bytes.length() / 4
      }
      None => ()
    }
  }
  count
}

///|
pub fn TextureStore::bundle_words(self : TextureStore) -> Array[Int32] {
  let words : Array[Int32] = []
  ignore(self.write_bundle(fn(word : Int32) -> Unit { words.push(word) }))
  words
}

///|
// every texture forgotten, the store as it was made
pub fn TextureStore::clear(self : TextureStore) -> Unit {
  self.changes += 1
  for index in 0..<MAX_TEXTURES {
    self.textures[index] = None
  }
  self.count = 0
  self.total_bytes = 0
}

///|
// a texture into the slot its id names, its hash worked out again from the pixels
pub fn TextureStore::install(
  self : TextureStore,
  id : Int32,
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  pixels : FixedArray[Byte],
) -> Int32 {
  self.changes += 1
  if id < 1 || id > MAX_TEXTURES || self.textures[id - 1] is Some(_) {
    return ERR_INVALID_VALUE
  }
  let byte_count = width * height * 4
  if width < 1 ||
    width > MAX_TEXTURE_DIMENSION ||
    height < 1 ||
    height > MAX_TEXTURE_DIMENSION ||
    (wrap != TEXTURE_WRAP_REPEAT && wrap != TEXTURE_WRAP_CLAMP) ||
    (filter != TEXTURE_FILTER_NEAREST && filter != TEXTURE_FILTER_LINEAR) ||
    pixels.length() != byte_count ||
    self.total_bytes + byte_count > MAX_TEXTURE_TOTAL_BYTES {
    return ERR_INVALID_VALUE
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
  ERR_NONE
}

///|
// the textures of a stream into the slots their ids name, what the store held
// forgotten first; ERR_MALFORMED as the meshes' reader gives it
pub fn TextureStore::read_bundle(
  self : TextureStore,
  source : BundleSource,
  cursor : BundleCursor,
) -> Int32 {
  let count = cursor.word(source)
  if count < 0 || count > MAX_TEXTURES {
    return ERR_MALFORMED
  }
  self.clear()
  for _ in 0..<count {
    let id = cursor.word(source)
    let width = cursor.word(source)
    let height = cursor.word(source)
    let wrap = cursor.word(source)
    let filter = cursor.word(source)
    let byte_count = cursor.word(source)
    if cursor.failed ||
      !bundle_length(byte_count, MAX_TEXTURE_BYTES) ||
      byte_count % 4 != 0 ||
      byte_count / 4 > source.length - cursor.at {
      return ERR_MALFORMED
    }
    let pixels = FixedArray::make(byte_count, b'\x00')
    for at in 0..<(byte_count / 4) {
      let word = cursor.word(source)
      pixels[at * 4] = (word & 0xFF).to_byte()
      pixels[at * 4 + 1] = ((word >> 8) & 0xFF).to_byte()
      pixels[at * 4 + 2] = ((word >> 16) & 0xFF).to_byte()
      pixels[at * 4 + 3] = ((word >> 24) & 0xFF).to_byte()
    }
    if cursor.failed {
      return ERR_MALFORMED
    }
    if self.install(id, width, height, wrap, filter, pixels) != ERR_NONE {
      return ERR_MALFORMED
    }
  }
  ERR_NONE
}

///|
pub fn Texture::id(self : Texture) -> Int32 {
  self.id
}

///|
pub fn MeshStore::quads_of(self : MeshStore, id : Int32) -> Int32 {
  if id < 1 || id > MAX_MESHES {
    0
  } else {
    self.quads[id - 1]
  }
}
