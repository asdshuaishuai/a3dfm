///|
fn hash_u64(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn f32_bits_q(value : Int32) -> Int32 {
  (Float::from_int(value) * 0.0000152587890625F).reinterpret_as_int()
}

///|
fn hash_i32(hash : UInt64, value : Int32) -> UInt64 {
  hash_u64(hash, value.reinterpret_as_uint().to_uint64())
}

///|
// a world position axis on the install and plan hashes: inside an Int32 it is
// the f32 word it always was; wider, a word no narrow axis spells (the bits of
// a negative zero, which a scaled integer never yields), then its two words
fn hash_place(hash : UInt64, value : Int64) -> UInt64 {
  if value > -2_147_483_648L && value <= 2_147_483_647L {
    hash_i32(hash, f32_bits_q(value.to_int()))
  } else {
    let marked = hash_i32(hash, -2_147_483_648)
    hash_i32(hash_i32(marked, place_low(value)), place_high(value))
  }
}

///|
// the low and the high word of a world position axis
fn place_low(value : Int64) -> Int32 {
  (value & 0xFFFF_FFFFL).to_int()
}

///|
fn place_high(value : Int64) -> Int32 {
  ((value >> 32) & 0xFFFF_FFFFL).to_int()
}

///|
// a difference taken in an Int64, held at the ends of the 32-bit frame when it
// is farther than that
fn shift_word(value : Int64) -> Int32 {
  if value < -2_147_483_648L {
    -2_147_483_648
  } else if value > 2_147_483_647L {
    2_147_483_647
  } else {
    value.to_int()
  }
}

///|
fn place_is_zero(place : @core.Vec3L) -> Bool {
  place.x == 0L && place.y == 0L && place.z == 0L
}

///|
fn hash_float_array(hash : UInt64, values : FixedArray[Float]) -> UInt64 {
  let mut result = hash
  for value in values {
    result = hash_i32(result, value.reinterpret_as_int())
  }
  result
}

///|
fn hash_lo(hash : UInt64) -> Int32 {
  (hash.reinterpret_as_int64() & 0xFFFF_FFFFL).to_int()
}

///|
fn hash_hi(hash : UInt64) -> Int32 {
  ((hash.reinterpret_as_int64() >> 32) & 0xFFFF_FFFFL).to_int()
}

///|
fn write_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(PLAN_ADDRESS + index * 4, value)
}

///|
fn load_word(index : Int32) -> Int32 {
  memory_load_u32(PLAN_ADDRESS + index * 4).reinterpret_as_int()
}

///|
// one word into the low half of a pair: the bijection the bridge's grouping
// has always mixed a key through, spelled here with the same constants
fn mix_low(low : Int32, value : Int32) -> Int32 {
  let mut x = low ^ value
  x = x ^ (x >> 16)
  x = x * 0x7FEB352D
  x = x ^ (x >> 15)
  x = x * 0x746CA68B
  x ^ (x >> 16)
}

///|
// the words of a record that decide how its draw is shaded besides its shape
// or its mesh, in the order the bridge's grouping has always mixed them in;
// the uv transform follows them, as the floats its Q16.16 words name
let key_fields : FixedArray[Int32] = [
  @core.ENT_TEX_COLOR,
  @core.ENT_TEX_NORMAL,
  @core.ENT_TEX_ROUGHNESS,
  @core.ENT_TEX_EMISSIVE,
  @core.ENT_TEX_METALLIC,
  @core.ENT_TEX_AO,
  @core.ENT_TEX_HEIGHT,
  @core.ENT_TEX_LIGHT_RAMP,
  @core.ENT_BONE_BASE,
  @core.ENT_COLOR,
  @core.ENT_METALLIC,
  @core.ENT_ROUGHNESS,
  @core.ENT_EMISSIVE,
  @core.ENT_OPACITY,
  @core.ENT_TRANSMISSION,
  @core.ENT_ABSORPTION,
  @core.ENT_PATTERN,
  @core.ENT_PATTERN_SCALE,
  @core.ENT_CLEARCOAT,
  @core.ENT_SPECULAR,
  @core.ENT_OPACITY_MODE,
  @core.ENT_HEIGHT_SCALE,
  @core.ENT_SCATTER,
  @core.ENT_SHELL_EDGE,
  @core.ENT_SHELL_RIM,
  @core.ENT_LINE_WIDTH,
  @core.ENT_SHADING,
  @core.ENT_TOON_SOFTNESS,
  @core.ENT_OUTLINE_WIDTH,
  @core.ENT_OUTLINE_COLOR,
  @core.ENT_ANISOTROPY,
  @core.ENT_ANISOTROPY_ROTATION,
]

///|
let key_places : FixedArray[Int32] = [
  @core.ENT_UV_SCALE_X,
  @core.ENT_UV_SCALE_Y,
  @core.ENT_UV_OFFSET_X,
  @core.ENT_UV_OFFSET_Y,
]

///|
// the key of an instanced group, mixed from a record as it stands in the
// plan (plan_group_key in the bridge, with its constants). A built-in shape
// never shares a key with a mesh
fn record_key(record : Int32) -> (Int32, Int32) {
  let shape = load_word(record + @core.ENT_SHAPE)
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  let first = if shape == @core.SHAPE_MESH {
    load_word(record + @core.ENT_MESH_ID)
  } else {
    shape - 1000
  }
  lo = mix_low(lo, first)
  hi = hi * 0x1E3779B1 + first
  for field in key_fields {
    let word = load_word(record + field)
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  let ior = load_word(record + @core.ENT_IOR)
  if ior != f32_bits_q(@core.IOR_DEFAULT) {
    lo = mix_low(lo, ior)
    hi = hi * 0x1E3779B1 + ior
  }
  for field in key_places {
    let word = f32_bits_q(load_word(record + field))
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  (lo, hi)
}

///|
// what became of a draw's matrices: its sixteen model floats and nine
// normal-matrix floats, mixed into two words as the bridge mixed them
fn record_matrix_key(record : Int32) -> (Int32, Int32) {
  let mut lo = 0x6A09E667
  let mut hi = 0x3C6EF372
  for index in 0..<25 {
    let word = load_word(record + @core.ENT_MODEL + index)
    lo = mix_low(lo, word)
    hi = hi * 0x1E3779B1 + word
  }
  (lo, hi)
}

///|
// the four words a plan's record carries after an entity's own: written once,
// with the record, and kept with it from frame to frame while the entity
// stands still
fn write_record_keys(record : Int32) -> Unit {
  let (lo, hi) = record_key(record)
  let (matrix_lo, matrix_hi) = record_matrix_key(record)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_KEY_LO) * 4, lo)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_KEY_HI) * 4, hi)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_MATRIX_LO) * 4, matrix_lo)
  memory_store_i32(PLAN_ADDRESS + (record + @core.ENT_MATRIX_HI) * 4, matrix_hi)
}

///|
// a record from where the frame before left it to where this frame lays it
// out. The words go up when the record moves down and down when it moves up,
// so a record may overlap where it came from
fn move_record(from : Int32, to : Int32) -> Unit {
  if to < from {
    for offset in 0..<PLAN_RECORD_WORDS {
      memory_store_i32(
        PLAN_ADDRESS + (to + offset) * 4,
        load_word(from + offset),
      )
    }
  } else {
    let mut offset = PLAN_RECORD_WORDS - 1
    while offset >= 0 {
      memory_store_i32(
        PLAN_ADDRESS + (to + offset) * 4,
        load_word(from + offset),
      )
      offset -= 1
    }
  }
}

///|
// the structure and the matter in it as words: eight for the structure, carried by
// its entity's model, twelve for the matter, carried by its own
fn structure_words(
  structure : @core.SpaceTime,
  model : @core.Mat4,
  matter : @core.Celestial,
  matter_model : @core.Mat4,
) -> FixedArray[Int32] {
  let words = FixedArray::make(@core.STRUCTURE_WORDS, 0)
  if structure.alive() {
    words[0] = structure.id()
    words[1] = (model.values[12] * 65536.0F).to_int()
    words[2] = (model.values[13] * 65536.0F).to_int()
    words[3] = (model.values[14] * 65536.0F).to_int()
    words[4] = structure.radius()
    words[5] = structure.extent()
    words[6] = structure.metric()
  }
  if matter.alive() {
    let base = @core.SPACE_TIME_WORDS
    let mut axis_x = matter_model.values[4]
    let mut axis_y = matter_model.values[5]
    let mut axis_z = matter_model.values[6]
    let length = (axis_x * axis_x + axis_y * axis_y + axis_z * axis_z).sqrt()
    if length > 0.000001F {
      axis_x = axis_x / length
      axis_y = axis_y / length
      axis_z = axis_z / length
    } else {
      axis_y = 1.0F
    }
    words[base] = matter.id()
    words[base + 1] = (axis_x * 65536.0F).to_int()
    words[base + 2] = (axis_y * 65536.0F).to_int()
    words[base + 3] = (axis_z * 65536.0F).to_int()
    words[base + 4] = matter.inner()
    words[base + 5] = matter.outer()
    words[base + 6] = matter.temperature()
    words[base + 7] = matter.brightness()
    words[base + 8] = matter.time_scale()
    words[base + 9] = matter.loop_ticks()
    words[base + 10] = matter.turbulence()
    words[base + 11] = matter.kind()
  }
  words
}

///|
fn world_structure_words(
  world : @core.World,
  model : (Int32) -> @core.Mat4,
) -> FixedArray[Int32] {
  let matter_index = world.celestial_index()
  let at = fn(index : Int32) -> @core.Mat4 {
    if index < 0 {
      @core.Mat4::identity()
    } else {
      model(index)
    }
  }
  structure_words(
    world.space_time(),
    at(world.space_time_index()),
    world.celestial(),
    at(matter_index),
  )
}

///|
// one skinned draw's palette: a matrix per bone, written at its run of slots
fn emit_palette(
  world : @core.World,
  authored : FixedArray[@core.Mat4],
  posed : FixedArray[@core.Mat4],
  root : Int32,
  mesh : @core.Mesh,
  base : Int32,
) -> Int32 {
  let palette = @core.bone_palette(
    root,
    mesh.bones(),
    fn(id : Int32) -> Int32 { world.index_of(id) },
    posed,
    authored,
  )
  let count = palette.length()
  for slot in 0..<count {
    let address = BONE_ADDRESS + (base + slot) * 64
    for word in 0..<16 {
      memory_store_f32(address + word * 4, palette[slot].values[word])
    }
  }
  count
}

///|
#export_name("render_at")
pub fn render_at(tick : Int32) -> Int32 {
  if tick < 0 || tick > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let previous = runtime.tick
  runtime.tick = tick
  let code = render()
  if code < 0 {
    runtime.tick = previous
  }
  code
}

///|
const TIME_MAGIC : Int32 = @core.TIME_MAGIC

///|
const TIME_VERSION : Int32 = 2

///|
const TIME_ADDRESS : Int32 = @core.TIME_ADDRESS

///|
fn write_time_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(TIME_ADDRESS + index * 4, value)
}

///|
#export_name("time_address")
pub fn time_address() -> Int32 {
  TIME_ADDRESS
}

///|
const PARTICLE_MAGIC : Int32 = @core.PARTICLE_MAGIC

///|
const PARTICLE_VERSION : Int32 = 1

///|
const PARTICLE_ADDRESS : Int32 = @core.PARTICLE_ADDRESS

///|
const PARTICLE_CAPACITY : Int32 = 5 +
  2 * @core.MAX_ENTITIES +
  4 * @core.MAX_PARTICLE_TOTAL * @core.PARTICLE_FLOATS

///|
#export_name("particles_address")
pub fn particles_address() -> Int32 {
  PARTICLE_ADDRESS
}

///|
#export_name("particles_length")
pub fn particles_length() -> Int32 {
  runtime.particle_length
}

///|
const PHYSICS_MAGIC : Int32 = @core.PHYSICS_MAGIC

///|
const PHYSICS_ADDRESS : Int32 = @core.PHYSICS_ADDRESS

///|
#export_name("physics_address")
pub fn physics_address() -> Int32 {
  PHYSICS_ADDRESS
}

///|
#export_name("physics_report")
pub fn physics_report(tick : Int32) -> Int32 {
  let moment = if tick < 0 { runtime.tick } else { tick }
  let world = evaluated_copy(moment)
  let matrices = world.world_matrices_from(world.anchor())
  let output = FixedArray::make(
    @core.MAX_PHYSICS_FINDINGS * @core.PHYS_WORDS,
    0,
  )
  let count = world.physics_report(
    moment,
    matrices,
    Some(runtime.meshes),
    output,
  )
  memory_store_i32(PHYSICS_ADDRESS, PHYSICS_MAGIC)
  memory_store_i32(PHYSICS_ADDRESS + 4, 1)
  memory_store_i32(PHYSICS_ADDRESS + 8, count)
  for index in 0..<(count * @core.PHYS_WORDS) {
    memory_store_i32(PHYSICS_ADDRESS + 12 + index * 4, output[index])
  }
  (3 + count * @core.PHYS_WORDS) * 4
}

///|
const SCATTER_MAGIC : Int32 = @core.SCATTER_MAGIC

///|
const SCATTER_ADDRESS : Int32 = @core.SCATTER_ADDRESS

///|
#export_name("noise_address")
pub fn noise_address() -> Int32 {
  @core.NOISE_ADDRESS
}

///|
#export_name("scatter_address")
pub fn scatter_address() -> Int32 {
  SCATTER_ADDRESS
}

///|
fn scatter_slots(world : @core.World) -> FixedArray[Int32] {
  let count = world.scatter_count()
  let slots = FixedArray::make(count, 0)
  let mut found = 0
  for slot in 0..<world.used() {
    if found < count && world.scatter(slot).alive() {
      slots[found] = slot
      found += 1
    }
  }
  slots
}

///|

///|
fn noise_slot_address(slot : Int32) -> Int32 {
  @core.NOISE_ADDRESS + slot * @core.NOISE_SLOT_STRIDE
}

///|
fn emit_noise(seed : Int32) -> Int32 {
  let seeds = runtime.noise_seeds
  let mut slot = -1
  for index in 0..<@core.NOISE_SLOTS {
    if seeds[index] == seed {
      slot = index
    }
  }
  if slot < 0 {
    slot = runtime.noise_next % @core.NOISE_SLOTS
    runtime.noise_next += 1
    let texture = @core.build_noise_texture(@core.NOISE_SIDE, seed)
    runtime.noise_textures[slot] = texture
    seeds[slot] = seed
    let key = @core.noise_texture_hash(@core.NOISE_SIDE, seed)
    let base = noise_slot_address(slot)
    memory_store_i32(base, @core.NOISE_MAGIC)
    memory_store_i32(base + 4, seed)
    memory_store_i32(base + 8, hash_lo(key))
    memory_store_i32(base + 12, hash_hi(key))
    for index in 0..<(@core.NOISE_SLOT_BYTES / 4) {
      let word = texture[index * 4].to_int() |
        (texture[index * 4 + 1].to_int() << 8) |
        (texture[index * 4 + 2].to_int() << 16) |
        (texture[index * 4 + 3].to_int() << 24)
      memory_store_i32(base + 16 + index * 4, word)
    }
  }
  slot
}

///|
fn emit_scatter(world : @core.World, moment : Int32, sampling : Bool) -> UInt64 {
  let slots = scatter_slots(world)
  runtime.scatter_length = 0
  let mut hash = 0x8F3C2A71D54B9E60UL
  if slots.length() == 0 {
    return hash
  }
  let side = @core.MAX_SCATTER_RESOLUTION
  let field = FixedArray::make(
    side * side * side * @core.SCATTER_CHANNELS,
    0.0F,
  )
  memory_store_i32(SCATTER_ADDRESS, SCATTER_MAGIC)
  // the field boxes are written in the render frame; the origin they are
  // relative to rides in the header, so a reader finds the world place again
  let origin = world.render_origin()
  memory_store_i32(SCATTER_ADDRESS + 4, 7)
  memory_store_i32(SCATTER_ADDRESS + 8, moment)
  memory_store_i32(SCATTER_ADDRESS + 12, slots.length())
  memory_store_i32(SCATTER_ADDRESS + 16, place_low(origin.x))
  memory_store_i32(SCATTER_ADDRESS + 20, place_high(origin.x))
  memory_store_i32(SCATTER_ADDRESS + 24, place_low(origin.y))
  memory_store_i32(SCATTER_ADDRESS + 28, place_high(origin.y))
  memory_store_i32(SCATTER_ADDRESS + 32, place_low(origin.z))
  memory_store_i32(SCATTER_ADDRESS + 36, place_high(origin.z))
  let mut cursor = SCATTER_ADDRESS + 40
  for slot in slots {
    let scatter = world.scatter(slot)
    let entity = world.entity(slot)
    let centre = scatter.centre()
    let extent = scatter.half_extent()
    let anchor = world.anchor()
    let frame_x = shift_word(anchor.x + centre.x.to_int64() - origin.x)
    let frame_y = shift_word(anchor.y + centre.y.to_int64() - origin.y)
    let frame_z = shift_word(anchor.z + centre.z.to_int64() - origin.z)
    let noise = scatter.source() == @core.SCATTER_SOURCE_NOISE
    let noise_slot = if noise { emit_noise(scatter.noise_seed()) } else { -1 }
    let cells = if noise && !sampling {
      0
    } else if noise {
      world.scatter_sample(
        slot,
        moment,
        field,
        runtime.noise_textures[noise_slot],
      )
    } else {
      world.scatter_field(slot, moment, field)
    }
    let words = cells * @core.SCATTER_CHANNELS
    let mut field_hash = 0xcbf29ce484222325UL
    let mut peak = 0.0F
    for index in 0..<words {
      let value = field[index]
      field_hash = hash_i32(field_hash, value.reinterpret_as_int())
      if index % @core.SCATTER_CHANNELS == 0 && value > peak {
        peak = value
      }
    }
    let noise_key = if noise {
      @core.noise_texture_hash(@core.NOISE_SIDE, scatter.noise_seed())
    } else {
      0UL
    }
    hash = hash_i32(hash, entity.id())
    if noise {
      hash = hash_i32(hash, hash_lo(noise_key))
      hash = hash_i32(hash, hash_hi(noise_key))
    } else {
      hash = hash_i32(hash, hash_lo(field_hash))
      hash = hash_i32(hash, hash_hi(field_hash))
    }
    let header = [
      entity.id(),
      scatter.resolution(),
      scatter.iterations(),
      scatter.diffusivity(),
      frame_x,
      frame_y,
      frame_z,
      extent.x,
      extent.y,
      extent.z,
      cells,
      hash_lo(field_hash),
      hash_hi(field_hash),
      (peak * 65536.0F).to_int(),
      scatter.extinction(),
      scatter.emission(),
      scatter.operator(),
      scatter.anisotropy(),
      scatter.light_steps(),
      scatter.edge_fade(),
      scatter.source(),
      scatter.noise_octaves(),
      scatter.noise_frequency(),
      scatter.noise_seed(),
      scatter.coverage(),
      scatter.detail(),
      scatter.warp(),
      scatter.base_feather(),
      scatter.density(),
      hash_lo(noise_key),
      hash_hi(noise_key),
      scatter.scatter_octaves(),
      scatter.powder(),
      scatter.ambient_gradient(),
      entity.uv_offset_x(),
      entity.uv_offset_y(),
      entity.color(),
      scatter.normal_shading(),
      scatter.rim(),
      scatter.receive_shadow(),
      scatter.cast_shadow(),
      scatter.carry(),
    ]
    for index in 0..<@core.SCATTER_HEADER_WORDS {
      memory_store_i32(cursor + index * 4, header[index])
    }
    cursor += @core.SCATTER_HEADER_WORDS * 4
    for index in 0..<words {
      memory_store_i32(cursor + index * 4, field[index].reinterpret_as_int())
    }
    cursor += words * 4
  }
  runtime.scatter_length = cursor - SCATTER_ADDRESS
  hash
}

///|
#export_name("scatter_evaluate")
pub fn scatter_evaluate(tick : Int32) -> Int32 {
  let moment = if tick < 0 { runtime.tick } else { tick }
  if moment > @core.MAX_TICK {
    return @core.ERR_INVALID_VALUE
  }
  let world = match read_evaluated(moment) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  ignore(emit_scatter(world, moment, true))
  runtime.scatter_length
}

///|
#export_name("scatter_length")
pub fn scatter_length() -> Int32 {
  runtime.scatter_length
}

///|
// The density a noise-source field has at one place of the world: what
// sampleScatter computes for each of its points, asked for one. The field is
// the nth of the plan's and a tick of -1 is the current one; the place is
// read in single precision, as the recipe reads it. Zero for a field that is
// not there or is not read from noise, a tick out of range, or a world that
// will not evaluate
#export_name("scatter_density")
pub fn scatter_density(
  tick : Int32,
  nth : Int32,
  x : Double,
  y : Double,
  z : Double,
) -> Double {
  let moment = if tick < 0 { runtime.tick } else { tick }
  if moment > @core.MAX_TICK {
    return 0
  }
  let world = match read_evaluated(moment) {
    Ok(evaluated) => evaluated
    Err(_) => return 0
  }
  let slots = scatter_slots(world)
  if nth < 0 || nth >= slots.length() {
    return 0
  }
  let slot = slots[nth]
  let scatter = world.scatter(slot)
  if scatter.source() != @core.SCATTER_SOURCE_NOISE {
    return 0
  }
  let noise_slot = emit_noise(scatter.noise_seed())
  world
  .scatter_density(
    slot,
    runtime.noise_textures[noise_slot],
    Float::from_double(x),
    Float::from_double(y),
    Float::from_double(z),
  )
  .to_double()
}

///|
// whether the field of an entity repeats with its emitter's period, and so is remembered
// phase by phase: 1 or 0
#export_name("scatter_repeats")
pub fn scatter_repeats(id : Int32) -> Int32 {
  let world = runtime.world
  let slot = world.index_of(id)
  if slot < 0 || !world.scatters[slot].alive {
    0
  } else if world.field_repeats(slot) {
    1
  } else {
    0
  }
}

///|
#export_name("ambient_model")
pub fn ambient_model() -> Int32 {
  match runtime.candidate {
    Some(world) => world.ambient_model()
    None => runtime.world.ambient_model()
  }
}

///|
#export_name("colour_space")
pub fn colour_space() -> Int32 {
  match runtime.candidate {
    Some(world) => world.colour_space()
    None => runtime.world.colour_space()
  }
}

///|
#export_name("brdf_model")
pub fn brdf_model() -> Int32 {
  match runtime.candidate {
    Some(world) => world.brdf_model()
    None => runtime.world.brdf_model()
  }
}

///|
// the frozen table into linear memory, where the bridge reads it with the
// sky's own
#export_name("brdf_table_address")
pub fn brdf_table_address() -> Int32 {
  let table = @core.brdf_split_table()
  for index in 0..<@core.BRDF_TABLE_BYTES {
    memory_store_u8(@core.BRDF_TABLE_ADDRESS + index, table[index])
  }
  @core.BRDF_TABLE_ADDRESS
}

///|
#export_name("lamp_shadows")
pub fn lamp_shadows() -> Int32 {
  match runtime.candidate {
    Some(world) => world.lamp_shadows()
    None => runtime.world.lamp_shadows()
  }
}

///|
#export_name("sky_background")
pub fn sky_background() -> Int32 {
  match runtime.candidate {
    Some(world) => world.sky_background()
    None => runtime.world.sky_background()
  }
}

///|
#export_name("aperture")
pub fn aperture() -> Int32 {
  match runtime.candidate {
    Some(world) => world.aperture()
    None => runtime.world.aperture()
  }
}

///|
#export_name("focus")
pub fn focus() -> Int32 {
  match runtime.candidate {
    Some(world) => world.focus()
    None => runtime.world.focus()
  }
}

///|
#export_name("auto_exposure")
pub fn auto_exposure() -> Int32 {
  match runtime.candidate {
    Some(world) => world.auto_exposure()
    None => runtime.world.auto_exposure()
  }
}

///|
// the entity budget of the world commands reach: one of the four tiers
#export_name("entity_capacity")
pub fn entity_capacity() -> Int32 {
  active_world().capacity()
}

///|
// the asset budget declared by the active world: the default or the hero tier
#export_name("asset_budget")
pub fn asset_budget() -> Int32 {
  active_world().asset_budget()
}

///|
// one past the last slot of that world that holds an alive entity
#export_name("entity_slots_used")
pub fn entity_slots_used() -> Int32 {
  active_world().used()
}

///|
#export_name("haze")
pub fn haze() -> Int32 {
  match runtime.candidate {
    Some(world) => world.haze()
    None => runtime.world.haze()
  }
}

///|
#export_name("haze_distance")
pub fn haze_distance() -> Int32 {
  match runtime.candidate {
    Some(world) => world.haze_distance()
    None => runtime.world.haze_distance()
  }
}

///|
#export_name("star_field")
pub fn star_field() -> Int32 {
  match runtime.candidate {
    Some(world) => world.star_field()
    None => runtime.world.star_field()
  }
}

///|
const SKY_TABLE_MAGIC : Int32 = @core.SKY_TABLE_MAGIC

///|
const SKY_TABLE_ADDRESS : Int32 = @core.SKY_TABLE_ADDRESS

///|
fn emit_sky_table(world : @core.World) -> Unit {
  // the frame texture carries the BRDF's table beside the sky's, so it is
  // asked for when the sky's is read or the energy model shades
  let sky = world.ambient_model() == 1
  if !sky && world.brdf_model() == 0 {
    runtime.sky_table_length = 0
    return
  }
  let colour = world.ambient_color()
  let light_colour = world.light_color()
  // the table is indexed by the light's azimuth as the camera sees it: where
  // the light stands relative to the camera, which is the same wherever the
  // scene is placed. Both are render-frame positions, so their difference is
  // too
  let light = world.light_position_framed()
  let camera = world.camera_position_framed()
  let view = @core.Vec3::{
    x: light.x - camera.x,
    y: light.y - camera.y,
    z: light.z - camera.z,
  }
  let dome = Float::from_int(world.sky_strength()) / 65536.0F
  let mut key = 0x51E1A7C3D90B4F62UL
  let mut key_words = [colour, world.ambient_intensity(), world.sky_strength()]
  if dome > 0.0F {
    key_words = [
      colour,
      world.ambient_intensity(),
      world.sky_strength(),
      light_colour,
      view.x.to_int(),
      view.y.to_int(),
      view.z.to_int(),
    ]
  }
  for word in key_words {
    key = hash_i32(key, word)
  }
  // the colours are read by the scene's colour space
  key = hash_i32(key, world.colour_space())
  // and the model says whether the cells hold the sky at all: the table is
  // there under the energy model with the hemisphere for the ambient light,
  // and the sky must be integrated when the scene comes to ask for it
  key = hash_i32(key, world.ambient_model())
  if key == runtime.sky_table_key && runtime.sky_table_length > 0 {
    return
  }
  runtime.sky_table_key = key
  runtime.sky_table_length = 0
  let cells = @core.SKY_CELLS
  let mut peak = 1.0F
  if sky {
    runtime.sky.emit(
      colour,
      world.ambient_intensity(),
      world.sky_strength(),
      light_colour,
      view.x.to_int(),
      view.y.to_int(),
      view.z.to_int(),
      world.colour_space(),
    )
    peak = runtime.sky.peak()
    for index in 0..<(cells * 3) {
      memory_store_i32(
        SKY_TABLE_ADDRESS + 24 + index * 4,
        runtime.sky.value(index).reinterpret_as_int(),
      )
    }
  } else {
    // the ambient light is the hemisphere's or one constant, which the shader
    // works out itself: the cells hold nothing, and only the BRDF's half is read
    for index in 0..<(cells * 3) {
      memory_store_i32(SKY_TABLE_ADDRESS + 24 + index * 4, 0)
    }
  }
  memory_store_i32(SKY_TABLE_ADDRESS, SKY_TABLE_MAGIC)
  memory_store_i32(SKY_TABLE_ADDRESS + 4, 1)
  memory_store_i32(SKY_TABLE_ADDRESS + 8, @core.SKY_COLUMNS + 1)
  memory_store_i32(SKY_TABLE_ADDRESS + 12, @core.SKY_ROWS)
  memory_store_i32(SKY_TABLE_ADDRESS + 16, (peak * 65536.0F).to_int())
  memory_store_i32(SKY_TABLE_ADDRESS + 20, cells)
  runtime.sky_table_length = (6 + cells * 3) * 4
  runtime.sky_table_serial = runtime.sky_table_serial + 1
}

///|
#export_name("sky_table_address")
pub fn sky_table_address() -> Int32 {
  SKY_TABLE_ADDRESS
}

///|
#export_name("sky_table_length")
pub fn sky_table_length() -> Int32 {
  runtime.sky_table_length
}

///|
#export_name("sky_table_serial")
pub fn sky_table_serial() -> Int32 {
  runtime.sky_table_serial
}

///|
fn write_particle_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(PARTICLE_ADDRESS + index * 4, value)
}

///|
fn write_particle_matrix(
  cursor : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  size : Float,
) -> Int32 {
  let mut column = cursor
  for
    value in [
      size, 0.0F, 0.0F, 0.0F, 0.0F, size, 0.0F, 0.0F, 0.0F, 0.0F, size, 0.0F,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  for value in [x, y, z] {
    write_particle_word(column, f32_bits_q(value))
    column += 1
  }
  write_particle_word(column, 1.0F.reinterpret_as_int())
  column += 1
  let inverse = if size > 0.0F { 1.0F / size } else { 1.0F }
  for value in [inverse, 0.0F, 0.0F, 0.0F, inverse, 0.0F, 0.0F, 0.0F, inverse] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  column
}

///|
fn write_particle_oriented(
  cursor : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
  across : Float,
  along : Float,
  dx : Float,
  dy : Float,
  dz : Float,
) -> Int32 {
  let squared = 1.0F - dy * dy
  let sine = (if squared > 0.0F { squared } else { 0.0F }).sqrt()
  let (ux, uz) = if sine < 0.0001F {
    (0.0F, 0.0F)
  } else {
    (dz / sine, -dx / sine)
  }
  let cosine = dy
  let rest = 1.0F - cosine
  let r00 = cosine + rest * ux * ux
  let r01 = -sine * uz
  let r02 = rest * ux * uz
  let r10 = sine * uz
  let r12 = -sine * ux
  let r20 = rest * ux * uz
  let r21 = sine * ux
  let r22 = cosine + rest * uz * uz
  let mut column = cursor
  for
    value in [
      r00 * across,
      r10 * across,
      r20 * across,
      0.0F,
      r01 * along,
      cosine * along,
      r21 * along,
      0.0F,
      r02 * across,
      r12 * across,
      r22 * across,
      0.0F,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  for value in [x, y, z] {
    write_particle_word(column, f32_bits_q(value))
    column += 1
  }
  write_particle_word(column, 1.0F.reinterpret_as_int())
  column += 1
  let inverse = if across > 0.0F { 1.0F / across } else { 1.0F }
  let inverse_along = if along > 0.0F { 1.0F / along } else { 1.0F }
  for
    value in [
      r00 * inverse,
      r10 * inverse,
      r20 * inverse,
      r01 * inverse_along,
      cosine * inverse_along,
      r21 * inverse_along,
      r02 * inverse,
      r12 * inverse,
      r22 * inverse,
    ] {
    write_particle_word(column, value.reinterpret_as_int())
    column += 1
  }
  column
}

///|
fn entity_triangles(entity : @core.Entity) -> Int32 {
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => if mesh.is_lines() { 0 } else { mesh.index_count() / 3 }
      None => 0
    }
  } else {
    @core.shape_triangles(entity.shape())
  }
}

///|
fn emit_particles(world : @core.World, tick : Int32) -> Int32 {
  runtime.particle_length = 0
  let mut systems = 0
  for slot in 0..<world.used() {
    if world.entities[slot].alive() && world.emitter(slot).alive() {
      systems += 1
    }
  }
  if systems == 0 {
    return 0
  }
  // the particles fly in the anchor frame and the plan is written in the
  // render frame: the way from one origin to the other moves them across
  let anchor = world.anchor()
  let origin = world.render_origin()
  let shift = (anchor.x - origin.x, anchor.y - origin.y, anchor.z - origin.z)
  let framed = fn(x : Int32, y : Int32, z : Int32) -> (Int32, Int32, Int32) {
    (
      shift_word(shift.0 + x.to_int64()),
      shift_word(shift.1 + y.to_int64()),
      shift_word(shift.2 + z.to_int64()),
    )
  }
  write_particle_word(0, PARTICLE_MAGIC)
  write_particle_word(1, PARTICLE_VERSION)
  write_particle_word(2, tick)
  write_particle_word(3, systems)
  let mut system = 0
  let mut cursor = 5 + 2 * systems
  let mut written = 0
  let mut total = 0
  let mut triangles = 0
  for slot in 0..<world.used() {
    let entity = world.entities[slot]
    let emitter = world.emitter(slot)
    if !entity.alive() || !emitter.alive() {
      continue
    }
    let layers = emitter.trail() + 1
    let before = written
    write_particle_word(5 + system, entity.id())
    system += 1
    let scale = Float::from_int(entity.scale().x) * 0.0000152587890625F
    let stretch = Float::from_int(emitter.stretch()) * 0.0000152587890625F
    let per = entity_triangles(entity)
    // what an emitter on a chain keeps for this pass: nothing for a root
    let frames = world.launch_frames(slot)
    for item in 0..<emitter.count() {
      if cursor + layers * 25 > PARTICLE_CAPACITY {
        break
      }
      for layer in 0..<layers {
        let moment = tick - layer
        let (raw_x, raw_y, raw_z, fade) = world.particle_from(
          slot,
          item,
          if moment < 0 {
            0
          } else {
            moment
          },
          frames,
        )
        let (x, y, z) = framed(raw_x, raw_y, raw_z)
        let ghost = Float::from_int(layer)
        let size = scale *
          Float::from_int(fade) *
          0.0000152587890625F *
          (1.0F - ghost * 0.28F)
        if stretch > 0.0F && fade > 0 {
          let (raw_px, raw_py, raw_pz, _) = world.particle_from(
            slot,
            item,
            if moment < 1 {
              0
            } else {
              moment - 1
            },
            frames,
          )
          let (px, py, pz) = framed(raw_px, raw_py, raw_pz)
          let dx = Float::from_int(x - px) * 0.0000152587890625F
          let dy = Float::from_int(y - py) * 0.0000152587890625F
          let dz = Float::from_int(z - pz) * 0.0000152587890625F
          let step = (dx * dx + dy * dy + dz * dz).sqrt()
          if step > 0.00001F {
            let speed = step * 60.0F
            let drive = speed / 1.6F
            let elongation = 1.0F +
              stretch * 1.8F * (if drive < 1.0F { drive } else { 1.0F })
            let across = size / elongation.sqrt()
            cursor = write_particle_oriented(
              cursor,
              x,
              y,
              z,
              across,
              size * elongation,
              dx / step,
              dy / step,
              dz / step,
            )
            written += 1
          } else {
            cursor = write_particle_matrix(cursor, x, y, z, size)
            written += 1
          }
        } else {
          cursor = write_particle_matrix(cursor, x, y, z, size)
          written += 1
        }
      }
    }
    write_particle_word(5 + systems + system - 1, written - before)
    total += written - before
    triangles += (written - before) * per
  }
  write_particle_word(4, total)
  runtime.particle_length = cursor * 4
  triangles
}

///|
#export_name("track_samples")
pub fn track_samples(tick : Int32) -> Int32 {
  if tick < 0 {
    return @core.ERR_INVALID_VALUE
  }
  let world = active_world()
  let output = FixedArray::make(@core.MAX_TRACKS * @core.TRACK_SAMPLE_WORDS, 0)
  let count = world.track_samples(tick, output)
  write_time_word(0, TIME_MAGIC)
  write_time_word(1, TIME_VERSION)
  write_time_word(2, tick)
  write_time_word(3, count)
  for index in 0..<(count * @core.TRACK_SAMPLE_WORDS) {
    write_time_word(4 + index, output[index])
  }
  (4 + count * @core.TRACK_SAMPLE_WORDS) * 4
}

///|
fn write_install_word(index : Int32, value : Int32) -> Unit {
  memory_store_i32(INSTALL_ADDRESS + index * 4, value)
}

///|
#export_name("install")
pub fn install() -> Int32 {
  let _ = emit_install()
  0
}

///|
// what a drawn entity adds to the plan hash: every word of it, folded in the
// order they always were, into one value. A frame folds the value, so an
// entity that stands still is folded from the frame before
fn drawn_contribution(
  entity : @core.Entity,
  framed : @core.Vec3,
  model : @core.Mat4,
  normal : FixedArray[Float],
) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  let scale = entity.scale()
  let rotation = entity.rotation()
  hash = hash_i32(hash, entity.id())
  hash = hash_i32(hash, entity.shape())
  hash = hash_i32(hash, f32_bits_q(framed.x))
  hash = hash_i32(hash, f32_bits_q(framed.y))
  hash = hash_i32(hash, f32_bits_q(framed.z))
  hash = hash_i32(hash, f32_bits_q(scale.x))
  hash = hash_i32(hash, f32_bits_q(scale.y))
  hash = hash_i32(hash, f32_bits_q(scale.z))
  hash = hash_i32(hash, f32_bits_q(rotation.x))
  hash = hash_i32(hash, f32_bits_q(rotation.y))
  hash = hash_i32(hash, f32_bits_q(rotation.z))
  hash = hash_i32(hash, entity.color())
  hash = hash_i32(hash, f32_bits_q(entity.metallic()))
  hash = hash_i32(hash, f32_bits_q(entity.roughness()))
  hash = hash_i32(hash, f32_bits_q(entity.emissive()))
  hash = hash_i32(hash, f32_bits_q(entity.opacity()))
  hash = hash_i32(hash, f32_bits_q(entity.transmission()))
  hash = hash_i32(hash, f32_bits_q(entity.absorption()))
  hash = hash_i32(hash, f32_bits_q(entity.specular()))
  if entity.ior() != @core.IOR_DEFAULT {
    hash = hash_i32(hash, f32_bits_q(entity.ior()))
  }
  hash = hash_i32(hash, entity.opacity_mode())
  if entity.ao_texture_id() > 0 {
    hash = hash_i32(hash, entity.ao_texture_id())
  }
  if entity.height_texture_id() > 0 {
    hash = hash_i32(hash, entity.height_texture_id())
  }
  if entity.height_scale() != 0 {
    hash = hash_i32(hash, entity.height_scale())
  }
  if entity.scatter() > 0 {
    hash = hash_i32(hash, entity.scatter())
  }
  if entity.shell_edge() > 0 || entity.shell_rim() > 0 {
    hash = hash_i32(hash, entity.shell_edge())
    hash = hash_i32(hash, entity.shell_rim())
  }
  if entity.line_width() != @core.ONE {
    hash = hash_i32(hash, entity.line_width())
  }
  if entity.shading() != @core.SHADING_PBR {
    hash = hash_i32(hash, entity.shading())
    if entity.toon_softness() != 0 {
      hash = hash_i32(hash, entity.toon_softness())
    }
  }
  if entity.outline_width() > 0 {
    hash = hash_i32(hash, entity.outline_width())
    hash = hash_i32(hash, entity.outline_color())
  }
  if entity.anisotropy() > 0 {
    hash = hash_i32(hash, entity.anisotropy())
    if entity.anisotropy_rotation() != 0 {
      hash = hash_i32(hash, entity.anisotropy_rotation())
    }
  }
  if entity.light_ramp_texture_id() > 0 {
    hash = hash_i32(hash, entity.light_ramp_texture_id())
  }
  hash = hash_i32(hash, entity.pattern())
  hash = hash_i32(hash, entity.pattern_scale())
  hash = hash_i32(hash, entity.clearcoat())
  hash = hash_i32(hash, entity.mesh_id())
  hash = hash_i32(hash, entity.texture_id())
  hash = hash_i32(hash, entity.normal_texture_id())
  hash = hash_i32(hash, entity.roughness_texture_id())
  hash = hash_i32(hash, entity.emissive_texture_id())
  hash = hash_i32(hash, entity.metallic_texture_id())
  for slot in 0..<@core.TEXTURE_SLOT_COUNT {
    let texture_id = entity.texture_slot(slot)
    if texture_id > 0 {
      match runtime.textures.get(texture_id) {
        Some(texture) => {
          hash = hash_i32(hash, hash_lo(texture.parameter_hash()))
          hash = hash_i32(hash, hash_hi(texture.parameter_hash()))
        }
        None => ()
      }
    }
  }
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => {
        hash = hash_i32(hash, hash_lo(mesh.parameter_hash()))
        hash = hash_i32(hash, hash_hi(mesh.parameter_hash()))
      }
      None => ()
    }
  }
  hash = hash_i32(hash, entity.parent_id())
  hash = hash_i32(hash, entity.uv_scale_x())
  hash = hash_i32(hash, entity.uv_scale_y())
  hash = hash_i32(hash, entity.uv_offset_x())
  hash = hash_i32(hash, entity.uv_offset_y())
  hash = hash_float_array(hash, model.values)
  hash = hash_float_array(hash, normal)
  hash
}

///|
// is the mesh a kept record was written against the one the entity draws
// now? Its whole content is hashed into the record's contribution, so a mesh
// pushed through updateMesh, baked, coloured or skinned since is told apart
// here, and costs its own record and no other. A skinned mesh is never kept
fn record_stands(
  entity : @core.Entity,
  cache : FrameCache,
  index : Int32,
) -> Bool {
  if entity.shape() != @core.SHAPE_MESH {
    return true
  }
  match runtime.meshes.get(entity.mesh_id()) {
    Some(mesh) =>
      !mesh.is_skinned() &&
      hash_lo(mesh.parameter_hash()) == cache.mesh_lo[index] &&
      hash_hi(mesh.parameter_hash()) == cache.mesh_hi[index]
    None => cache.mesh_lo[index] == 0 && cache.mesh_hi[index] == 0
  }
}

///|
// the hash of the mesh an entity draws, none for a shape or a mesh that is
// not there: what a kept record remembers of it
fn drawn_mesh_hash(entity : @core.Entity) -> UInt64 {
  if entity.shape() == @core.SHAPE_MESH {
    match runtime.meshes.get(entity.mesh_id()) {
      Some(mesh) => mesh.parameter_hash()
      None => 0UL
    }
  } else {
    0UL
  }
}

///|
#export_name("render")
pub fn render() -> Int32 {
  let world = match frame_evaluated(runtime.tick) {
    Ok(evaluated) => evaluated
    Err(code) => return code
  }
  let install_hash = emit_install()
  let particle_triangles = emit_particles(world, runtime.tick)
  let scatter_hash = emit_scatter(world, runtime.tick, false)
  emit_sky_table(world)
  // which slots a tick may move, read before the snapshot is hashed: a slot
  // it may move is hashed again, and the others only when an entity changed
  // since they were
  let frame_cache = runtime.frame_cache
  if frame_cache.tracks != runtime.track_changes ||
    frame_cache.used != world.used() {
    frame_cache.animated = world.frame_animated()
    frame_cache.tracks = runtime.track_changes
    if frame_cache.used > world.used() {
      for index in world.used()..<frame_cache.used {
        frame_cache.at[index] = -1
      }
    }
    frame_cache.used = world.used()
  }
  let snapshot = if runtime.cache_on {
    let fresh = frame_cache.snap_epoch != runtime.entity_changes
    frame_cache.snap_epoch = runtime.entity_changes
    world.snapshot_hash_kept(
      runtime.tick,
      frame_cache.snap,
      frame_cache.animated,
      fresh,
    )
  } else {
    world.snapshot_hash(runtime.tick)
  }
  let is_staged = staged()
  let camera = world.camera()
  let light = world.light_position()
  // every position a plan carries is relative to the render origin, and the
  // origin itself rides in the header: a frame means the same wherever in the
  // world its scene stands
  let origin = world.render_origin()
  let camera_at = world.camera_position_framed()
  let target_at = world.camera_target_framed()
  let light_at = world.light_position_framed()
  // every matrix and every normal matrix is written into the slots this host
  // keeps: nothing is made per entity per frame
  frame_slots(world.capacity)
  let matrices = runtime.plan_matrices
  let normals = runtime.plan_normals
  // where every entity stands comes first, before a matrix is made for any
  // entity's own sake (V2 work package 3.3 step 5): a root's place is its own
  // position, a child's takes its chain's matrices. The frame does the full
  // work of a record only for what it draws; the rest it names by four words
  let (places, written) = world.frame_places(origin, matrices)
  // the shadow box is the frame before's unless a track can reach an entity,
  // and then it is fitted
  let view = world.frame_view_kept(
    places,
    runtime.frame_width,
    runtime.frame_height,
    Some(runtime.meshes),
    runtime.shadow_fit,
    frame_cache.animated,
    runtime.entity_changes,
    runtime.cache_on && runtime.fit_on,
  )
  let matters = world.frame_matters_by(places, view, runtime.shadow_fit.radii)
  // the palettes of a frame share one budget of slots; it is counted before a
  // word of the plan is written, so a frame that does not fit leaves the last
  // plan whole
  if world.frame_palette_slots(runtime.meshes) > world.palette_slot_limit() {
    return @core.ERR_CAPACITY
  }
  let mut hash = 14_694_088_237_337_031_017UL
  hash = hash_i32(hash, PLAN_VERSION)
  hash = hash_i32(hash, runtime.tick)
  hash = hash_i32(hash, hash_lo(snapshot))
  hash = hash_i32(hash, hash_hi(snapshot))
  hash = hash_i32(hash, world.sequence())
  hash = hash_i32(hash, hash_lo(install_hash))
  hash = hash_i32(hash, hash_hi(install_hash))
  hash = hash_i32(hash, runtime.frame_width)
  hash = hash_i32(hash, runtime.frame_height)
  hash = hash_i32(hash, if is_staged { 1 } else { 0 })
  hash = hash_i32(hash, world.query_id())
  hash = hash_i32(hash, camera_at.x)
  hash = hash_i32(hash, camera_at.y)
  hash = hash_i32(hash, camera_at.z)
  hash = hash_i32(hash, target_at.x)
  hash = hash_i32(hash, target_at.y)
  hash = hash_i32(hash, target_at.z)
  if !place_is_zero(origin) {
    hash = hash_place(hash, origin.x)
    hash = hash_place(hash, origin.y)
    hash = hash_place(hash, origin.z)
    hash = hash_place(hash, light.x)
    hash = hash_place(hash, light.y)
    hash = hash_place(hash, light.z)
  }
  hash = hash_i32(hash, world.exposure())
  hash = hash_i32(hash, world.ambient_color())
  hash = hash_i32(hash, world.ambient_intensity())
  hash = hash_i32(hash, world.ao_strength())
  hash = hash_i32(hash, world.ao_radius())
  hash = hash_i32(hash, world.bloom_strength())
  hash = hash_i32(hash, world.bloom_threshold())
  hash = hash_i32(hash, world.grade_saturation())
  hash = hash_i32(hash, world.grade_contrast())
  hash = hash_i32(hash, world.grade_vignette())
  hash = hash_i32(hash, world.grade_lift())
  hash = hash_i32(hash, world.grade_gamma())
  hash = hash_i32(hash, world.grade_gain())
  hash = hash_i32(hash, world.grade_tone())
  if world.sky_strength() > 0 {
    hash = hash_i32(hash, world.sky_strength())
  }
  if world.shadow_softness() > 0 {
    hash = hash_i32(hash, world.shadow_softness())
  }
  if world.ssr_strength() > 0 {
    hash = hash_i32(hash, world.ssr_strength())
  }
  if world.scatter_count() > 0 {
    hash = hash_i32(hash, hash_lo(scatter_hash))
    hash = hash_i32(hash, hash_hi(scatter_hash))
  }
  if world.ambient_model() > 0 {
    hash = hash_i32(hash, world.ambient_model())
  }
  if world.lamp_shadows() > 0 {
    hash = hash_i32(hash, world.lamp_shadows())
  }
  if world.sky_background() > 0 {
    hash = hash_i32(hash, world.sky_background())
  }
  if world.haze() > 0 {
    hash = hash_i32(hash, world.haze())
    hash = hash_i32(hash, world.haze_distance())
  }
  if world.star_field() > 0 {
    hash = hash_i32(hash, world.star_field())
  }
  if world.aperture() > 0 {
    hash = hash_i32(hash, world.aperture())
    hash = hash_i32(hash, world.focus())
  }
  if world.auto_exposure() > 0 {
    hash = hash_i32(hash, world.auto_exposure())
  }
  if world.colour_space() > 0 {
    hash = hash_i32(hash, world.colour_space())
  }
  if world.brdf_model() > 0 {
    hash = hash_i32(hash, world.brdf_model())
  }
  hash = hash_i32(hash, camera.focal())
  // the shadow box is the frame's own: what it drew decided it, and it decides
  // in turn what else the next frame of this state and camera draws
  let shadow = view.shadow
  hash = hash_i32(hash, shadow.cx.reinterpret_as_int())
  hash = hash_i32(hash, shadow.cy.reinterpret_as_int())
  hash = hash_i32(hash, shadow.half.reinterpret_as_int())
  hash = hash_i32(hash, shadow.near.reinterpret_as_int())
  hash = hash_i32(hash, shadow.far.reinterpret_as_int())
  let lamps = lamp_slots(world)
  hash = hash_i32(hash, lamps.length())
  for slot in lamps {
    let lamp = world.lamps[slot]
    let translation = (places[slot * 3] * 65536.0F).to_int()
    hash = hash_i32(hash, translation)
    hash = hash_i32(hash, (places[slot * 3 + 1] * 65536.0F).to_int())
    hash = hash_i32(hash, (places[slot * 3 + 2] * 65536.0F).to_int())
    hash = hash_i32(hash, lamp.color)
    hash = hash_i32(hash, lamp.intensity)
  }
  // what this frame may keep of the frame before: the records of the entities
  // that stand still, while no change reached an entity, no texture was put up
  // or taken down and the frame is laid out from the same origin. A mesh is
  // compared where it is drawn. The cache is a speed-up and nothing else: with
  // it switched off every record is written whole and the plan is the same
  let cache = runtime.frame_cache
  let textures = runtime.textures.changes()
  let keep = runtime.cache_on &&
    cache.valid &&
    cache.epoch == runtime.entity_changes &&
    cache.textures == textures &&
    cache.origin.x == origin.x &&
    cache.origin.y == origin.y &&
    cache.origin.z == origin.z
  let animated = cache.animated
  // where the record of every drawn entity lands; the rest are named after
  // them. A record the frame does not draw is dead wherever it lay
  let offsets = runtime.plan_offsets
  let mut count = 0
  let mut culled = 0
  let mut cursor = REQUEST_HEADER_WORDS
  for index in 0..<world.used() {
    let entity = world.entity(index)
    let shown = entity.alive() && entity.opacity_mode() != @core.OPACITY_HIDDEN
    if shown {
      if matters[index] {
        offsets[index] = cursor
        cursor += PLAN_RECORD_WORDS
        count += 1
      } else {
        culled += 1
      }
    }
    if cache.at[index] >= 0 && !(shown && matters[index]) {
      cache.at[index] = -1
    }
  }
  if keep {
    // the records that stay, from where the frame before left them to where
    // this one lays them out. Those that move down go first, in slot order:
    // where one lands was a record of an entity before it in the order, and
    // of those, one that stays has already moved or never had to, and the
    // rest are dead. Then those that move up, against the order, for the
    // mirror reason
    for index in 0..<world.used() {
      let from = cache.at[index]
      if from >= 0 && offsets[index] < from {
        move_record(from, offsets[index])
        cache.at[index] = offsets[index]
      }
    }
    let mut index = world.used() - 1
    while index >= 0 {
      let from = cache.at[index]
      if from >= 0 && offsets[index] > from {
        move_record(from, offsets[index])
        cache.at[index] = offsets[index]
      }
      index -= 1
    }
  }
  let mut triangles = 0
  let mut kept = 0
  let mut slots = 0
  let mut authored : FixedArray[@core.Mat4] = FixedArray::make(
    0,
    @core.Mat4::identity(),
  )
  for index in 0..<world.used() {
    let entity = world.entity(index)
    if entity.alive() && entity.opacity_mode() != @core.OPACITY_HIDDEN {
      if matters[index] {
        let at = offsets[index]
        if keep && cache.at[index] >= 0 && record_stands(entity, cache, index) {
          // what it added to the hash the frame before
          hash = hash_i32(hash, cache.lo[index])
          hash = hash_i32(hash, cache.hi[index])
          kept += 1
        } else {
          // the matrix of what the frame draws: written now unless the places
          // wrote it with a chain
          world.frame_matrix(index, origin, matrices, written)
          let model = matrices[index]
          let mut bone_base = -1
          let mut skinned = false
          if entity.shape() == @core.SHAPE_MESH {
            match runtime.meshes.get(entity.mesh_id()) {
              Some(mesh) =>
                if mesh.is_skinned() {
                  skinned = true
                  if authored.length() == 0 {
                    authored = active_world().world_matrices_from(origin)
                  }
                  // a bone is not drawn and may be hidden or out of the
                  // picture: its evaluated matrix is made for the palette all
                  // the same
                  for id in mesh.bones() {
                    world.frame_matrix(
                      world.index_of(id),
                      origin,
                      matrices,
                      written,
                    )
                  }
                  bone_base = slots
                  slots += emit_palette(
                    world, authored, matrices, index, mesh, bone_base,
                  )
                }
              None => ()
            }
          }
          // the normal matrix is written into the slot's own nine floats
          model.normal_matrix_into(normals[index])
          write_entity_at(
            PLAN_ADDRESS,
            at,
            entity,
            Some(model),
            Some(normals[index]),
            bone_base,
            world_position=false,
            origin~,
          )
          write_record_keys(at)
          let pair = drawn_contribution(
            entity,
            world.entities[index].position.offset(origin),
            model,
            normals[index],
          )
          hash = hash_i32(hash, hash_lo(pair))
          hash = hash_i32(hash, hash_hi(pair))
          // kept for the next frame unless the tick can reach the record: a
          // track, a field, or a palette whose place in the frame is counted
          // as the frame goes
          if animated[index] || skinned || world.scatter(index).alive() {
            cache.at[index] = -1
          } else {
            cache.at[index] = at
            cache.lo[index] = hash_lo(pair)
            cache.hi[index] = hash_hi(pair)
            let mesh_hash = drawn_mesh_hash(entity)
            cache.mesh_lo[index] = hash_lo(mesh_hash)
            cache.mesh_hi[index] = hash_hi(mesh_hash)
          }
        }
        // the header counts and sizes what the frame draws
        if !world.emitter(index).alive() {
          triangles += if entity.shape() == @core.SHAPE_MESH {
            match runtime.meshes.get(entity.mesh_id()) {
              Some(mesh) =>
                if mesh.is_lines() {
                  0
                } else {
                  mesh.index_count() / 3
                }
              None => 0
            }
          } else {
            @core.shape_triangles(entity.shape())
          }
        }
      } else {
        // named, not written: its id and where it stands, the words a record
        // of it would carry (its own position, as a record's is)
        let named_at = world.entities[index].position.offset(origin)
        let id = entity.id()
        let x = f32_bits_q(named_at.x)
        let y = f32_bits_q(named_at.y)
        let z = f32_bits_q(named_at.z)
        write_word(cursor, id)
        write_word(cursor + 1, x)
        write_word(cursor + 2, y)
        write_word(cursor + 3, z)
        hash = hash_i32(hash, id)
        hash = hash_i32(hash, x)
        hash = hash_i32(hash, y)
        hash = hash_i32(hash, z)
        cursor += @core.CULLED_WORDS
      }
    }
  }
  runtime.frame_kept = kept
  write_word(0, PLAN_MAGIC)
  write_word(1, PLAN_VERSION)
  write_word(2, world.sequence())
  write_word(3, hash_lo(install_hash))
  write_word(4, hash_hi(install_hash))
  write_word(5, runtime.frame_width)
  write_word(6, runtime.frame_height)
  write_word(7, world.query_id())
  write_word(8, if is_staged { 1 } else { 0 })
  write_word(9, camera_at.x)
  write_word(10, camera_at.y)
  write_word(11, camera_at.z)
  write_word(12, target_at.x)
  write_word(13, target_at.y)
  write_word(14, target_at.z)
  write_word(15, light_at.x)
  write_word(16, light_at.y)
  write_word(17, light_at.z)
  write_word(18, world.light_color())
  write_word(19, count)
  write_word(20, triangles + particle_triangles)
  write_word(21, camera.focal())
  write_word(@core.REQUEST_CULLED, culled)
  write_word(22, hash_lo(hash))
  write_word(23, hash_hi(hash))
  write_word(24, world.exposure())
  write_word(25, world.ambient_color())
  write_word(26, world.ambient_intensity())
  write_word(27, world.ao_strength())
  write_word(28, world.ao_radius())
  write_word(29, world.bloom_strength())
  write_word(30, world.bloom_threshold())
  write_word(31, world.grade_saturation())
  write_word(32, world.grade_contrast())
  write_word(33, world.grade_vignette())
  write_word(34, world.grade_lift())
  write_word(35, world.grade_gamma())
  write_word(36, world.grade_gain())
  write_word(37, world.grade_tone())
  write_word(38, runtime.tick)
  write_word(39, @core.TICK_RATE)
  write_word(40, hash_lo(snapshot))
  write_word(41, hash_hi(snapshot))
  write_word(42, world.sky_strength())
  write_word(43, world.shadow_softness())
  write_word(44, lamps.length())
  for index in 0..<lamps.length() {
    let slot = lamps[index]
    let lamp = world.lamps[slot]
    write_word(45 + index * 6, world.entities[slot].id())
    write_word(46 + index * 6, (places[slot * 3] * 65536.0F).to_int())
    write_word(47 + index * 6, (places[slot * 3 + 1] * 65536.0F).to_int())
    write_word(48 + index * 6, (places[slot * 3 + 2] * 65536.0F).to_int())
    write_word(49 + index * 6, lamp.color)
    write_word(50 + index * 6, lamp.intensity)
  }
  // the rest of the lamp words are written too, as in the install: what a
  // frame without a lamp in a slot leaves there must not be the last frame's
  for index in lamps.length()..<@core.MAX_LAMPS {
    for word in 0..<6 {
      write_word(45 + index * 6 + word, 0)
    }
  }
  write_word(63, world.ssr_strength())
  write_word(64, world.ambient_model())
  write_word(65, world.lamp_shadows())
  write_word(66, world.sky_background())
  write_word(67, world.haze())
  write_word(68, world.haze_distance())
  write_word(@core.REQUEST_APERTURE, world.aperture())
  write_word(@core.REQUEST_FOCUS, world.focus())
  write_word(@core.REQUEST_STAR_FIELD, world.star_field())
  write_word(@core.REQUEST_VIEW, place_low(origin.x))
  write_word(@core.REQUEST_VIEW + 1, place_high(origin.x))
  write_word(@core.REQUEST_VIEW + 2, place_low(origin.y))
  write_word(@core.REQUEST_VIEW + 3, place_high(origin.y))
  write_word(@core.REQUEST_VIEW + 4, place_low(origin.z))
  write_word(@core.REQUEST_VIEW + 5, place_high(origin.z))
  write_word(@core.REQUEST_LIGHT, place_low(light.x))
  write_word(@core.REQUEST_LIGHT + 1, place_high(light.x))
  write_word(@core.REQUEST_LIGHT + 2, place_low(light.y))
  write_word(@core.REQUEST_LIGHT + 3, place_high(light.y))
  write_word(@core.REQUEST_LIGHT + 4, place_low(light.z))
  write_word(@core.REQUEST_LIGHT + 5, place_high(light.z))
  write_word(@core.REQUEST_SHADOW, shadow.cx.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 1, shadow.cy.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 2, shadow.half.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 3, shadow.near.reinterpret_as_int())
  write_word(@core.REQUEST_SHADOW + 4, shadow.far.reinterpret_as_int())
  write_word(@core.REQUEST_AUTO_EXPOSURE, world.auto_exposure())
  write_word(@core.REQUEST_COLOUR_SPACE, world.colour_space())
  write_word(@core.REQUEST_BRDF_MODEL, world.brdf_model())
  // the carriers of a structure are poses before they are draws: a carrier may
  // be hidden or out of the picture, and its evaluated matrix is made all the same
  if world.space_time_index() >= 0 {
    world.frame_matrix(world.space_time_index(), origin, matrices, written)
  }
  if world.celestial_index() >= 0 {
    world.frame_matrix(world.celestial_index(), origin, matrices, written)
  }
  let structure = world_structure_words(world, fn(index : Int32) -> @core.Mat4 {
    matrices[index]
  })
  // the hash the header's own words carry (written above): what the bridge
  // reads a plan's hash as, and what its block words are held to
  let stamped = hash
  for offset in 0..<@core.STRUCTURE_WORDS {
    hash = hash_i32(hash, structure[offset])
    write_word(REQUEST_STRUCTURE + offset, structure[offset])
  }
  // which blocks of what the frame draws each class of its passes needs, once
  // the plan's records all stand; the header stamps them with the plan's own
  // hash, the one its words carry
  emit_clusters(
    world, view, matters, offsets, places, matrices, written, origin, count, stamped,
  )
  // the plan holds a frame the next one may keep of
  cache.valid = true
  cache.epoch = runtime.entity_changes
  cache.textures = textures
  cache.origin = origin
  runtime.palette_length = slots * 16 * 4
  runtime.plan_hash = hash
  runtime.plan_length = cursor * 4
  0
}

///|
// the frame cache, for the tests and the benchmarks: switched off, every
// record of every frame is written whole and the plan is the same. What a
// frame keeps is still noted, so a frame that follows may keep it
#export_name("frame_cache")
pub fn frame_cache(on : Int32) -> Int32 {
  runtime.cache_on = on != 0
  0
}

///|
// how many records the last frame kept from the one before
#export_name("frame_kept")
pub fn frame_kept() -> Int32 {
  runtime.frame_kept
}

///|
// the shadow box's own reuse, for the tests and the benchmarks: switched
// off, every entity is fitted again every frame and the plan is the same
#export_name("fit_cache")
pub fn fit_cache(on : Int32) -> Int32 {
  runtime.fit_on = on != 0
  0
}

///|
// how many entities the last frame's fit of the shadow box left as the frame
// before took them, for the tests and the benchmarks
#export_name("fit_kept")
pub fn fit_kept() -> Int32 {
  runtime.shadow_fit.reused()
}

///|
// the frame's evaluated world, kept from the frame before: switched off (for
// the tests and the benchmarks), every frame copies the world afresh and the
// plan is the same
#export_name("world_cache")
pub fn world_cache(on : Int32) -> Int32 {
  runtime.world_on = on != 0
  0
}

///|
// how the last frame came by its world: 2 a new copy, 1 the kept one put
// back whole, 0 the kept one put back where a tick can write
#export_name("world_restored")
pub fn world_restored() -> Int32 {
  runtime.world_restored
}
