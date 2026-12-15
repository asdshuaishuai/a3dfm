///|
extern "js" fn wasm_field_bake(exports : JsObject, spec_words : Int32) -> Int32 =
  #| (exports, specWords) => exports.field_bake(specWords)

///|
fn field_failure(state : EngineState, code : Int32) -> PaintResult {
  state.last_code = code
  if code < 0 && state.tx_error == 0 {
    state.tx_error = code
    state.tx_message = state.last_message
  }
  PaintResult::{
    code,
    id: 0,
    hashHex: "0000000000000000",
    width: 0,
    height: 0,
    diagnostics: diagnostics_for(state, code),
    ms: 0.0,
  }
}

///|
// engine.bakeTexture: a texture from a field program. The words go to the engine,
// the engine shades every texel into the texture input region, and the result is
// uploaded from there like any other texture, so the texture store stays the
// only authority on texture content
fn bake_texture(state : EngineState, config : JsObject) -> PaintResult {
  let width = cfg_int(config, "width", 0)
  let height = cfg_int(config, "height", 0)
  let program = js_get(to_js(config), "program")
  if !js_is_array(program) ||
    js_array_length(program) < 1 ||
    js_array_length(program) > @core.FIELD_MAX_WORDS {
    return field_failure(state, @core.ERR_MALFORMED)
  }
  let count = js_array_length(program)
  let spec_words = count + 2
  let view = memory_bytes(
    state.memory,
    wasm_model_address(state.exports),
    spec_words * 4,
  )
  let put = fn(offset : Int32, value : Int32) -> Unit {
    u8_set(view, offset * 4, value & 0xFF)
    u8_set(view, offset * 4 + 1, (value >> 8) & 0xFF)
    u8_set(view, offset * 4 + 2, (value >> 16) & 0xFF)
    u8_set(view, offset * 4 + 3, (value >> 24) & 0xFF)
  }
  put(0, width)
  put(1, height)
  for index in 0..<count {
    // a word that is not a whole number is read as none
    put(index + 2, js_int_or(js_array_get(program, index), 0))
  }
  let started = performance_now()
  let byte_count = wasm_field_bake(state.exports, spec_words)
  let spent = performance_now() - started
  if byte_count < 0 {
    return field_failure(state, byte_count)
  }
  let id = wasm_texture_upload(
    state.exports,
    width,
    height,
    @core.TEXTURE_WRAP_CLAMP,
    @core.TEXTURE_FILTER_LINEAR,
    byte_count,
  )
  if id < 0 {
    return field_failure(state, id)
  }
  let pixels : Array[Int32] = []
  let bytes = memory_bytes(
    state.memory,
    wasm_texture_address(state.exports),
    byte_count,
  )
  for index in 0..<byte_count {
    pixels.push(u8_get(bytes, index))
  }
  let hash = texture_hash_hex(state, id)
  cache_host_texture(state, TextureResource::{
    id,
    hashHex: hash,
    width,
    height,
    wrap: @core.TEXTURE_WRAP_CLAMP,
    filter: @core.TEXTURE_FILTER_LINEAR,
    pixels: js_array_from(pixels),
  })
  state.last_code = 0
  PaintResult::{
    code: 0,
    id,
    hashHex: hash,
    width,
    height,
    diagnostics: diagnostics_for(state, 0),
    ms: spent,
  }
}

///|
fn register_field(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "bakeTexture",
    to_js(fn(value : JsValue) -> PaintResult {
      note_config(state, "bakeTexture", value)
      let result = bake_texture(state, config_object(value))
      sync_last_code(api, state)
      result
    }),
  )
  js_set(api, "fieldOpcodes", to_js(fn() -> JsObject { field_opcode_table() }))
}

///|
// the opcodes by name, for a page or a tool that writes a program
fn field_opcode_table() -> JsObject {
  let names = [
    "MAX_WORDS", "CONST", "U", "V", "ACROSS", "ALONG", "ADD", "SUB", "MUL", "DIV",
    "MOD", "MIN", "MAX", "POW", "ATAN2", "STEP", "LT", "GT", "NEG", "ABS", "FLOOR",
    "CEIL", "FRACT", "SQRT", "SIN", "COS", "EXP", "SMOOTH", "CLAMP01", "MIX", "CLAMP",
    "SSTEP", "SELECT", "NOISE", "PLATE", "SINHASH", "FBM", "HASH_WRAP", "HASH_UNSIGNED",
    "HASH_SINE", "BLEND_ROWS", "BLEND_TERMS",
  ]
  let codes = [
    @core.FIELD_MAX_WORDS,
    @core.FIELD_CONST,
    @core.FIELD_U,
    @core.FIELD_V,
    @core.FIELD_ACROSS,
    @core.FIELD_ALONG,
    @core.FIELD_ADD,
    @core.FIELD_SUB,
    @core.FIELD_MUL,
    @core.FIELD_DIV,
    @core.FIELD_MOD,
    @core.FIELD_MIN,
    @core.FIELD_MAX,
    @core.FIELD_POW,
    @core.FIELD_ATAN2,
    @core.FIELD_STEP,
    @core.FIELD_LT,
    @core.FIELD_GT,
    @core.FIELD_NEG,
    @core.FIELD_ABS,
    @core.FIELD_FLOOR,
    @core.FIELD_CEIL,
    @core.FIELD_FRACT,
    @core.FIELD_SQRT,
    @core.FIELD_SIN,
    @core.FIELD_COS,
    @core.FIELD_EXP,
    @core.FIELD_SMOOTH,
    @core.FIELD_CLAMP01,
    @core.FIELD_MIX,
    @core.FIELD_CLAMP,
    @core.FIELD_SSTEP,
    @core.FIELD_SELECT,
    @core.FIELD_NOISE,
    @core.FIELD_PLATE,
    @core.FIELD_SINHASH,
    @core.FIELD_FBM,
    @core.FIELD_HASH_WRAP,
    @core.FIELD_HASH_UNSIGNED,
    @core.FIELD_HASH_SINE,
    @core.FIELD_BLEND_ROWS,
    @core.FIELD_BLEND_TERMS,
  ]
  let table = js_object_new()
  for index in 0..<names.length() {
    js_set(table, names[index], to_js(codes[index]))
  }
  table
}
