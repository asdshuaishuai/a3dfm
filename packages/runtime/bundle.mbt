///|
// A scene as it stands, written out and read back: `engine.exportBundle(note)`
// hands the bytes a page stores, `engine.importBundle(bytes)` makes them the
// scene. The engine's part is a stream of words the wasm lays out in its texture
// window and checks (the world, the two stores, the tick and the three canonical
// digests, worked out again on the way in); the host's part rides in front of it:
// the labels, which the state hash leaves out and the plans carry, and the note

///|
const CONTAINER_MAGIC : Int32 = 0x31484246

///|
const CONTAINER_VERSION : Int32 = 1

///|
// the engine's window, in words: the texture input's 64 MiB
const WINDOW_WORDS : Int32 = 16_777_216

///|
extern "js" fn wasm_bundle_size(exports : JsObject) -> Int32 =
  #| (exports) => exports.bundle_size()

///|
extern "js" fn wasm_bundle_commit(exports : JsObject, length : Int32) -> Int32 =
  #| (exports, length) => exports.bundle_commit(length)

///|
extern "js" fn wasm_texture_read(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.texture_read(id)

///|
extern "js" fn bundle_bytes_new(count : Int32) -> JsValue =
  #| (count) => new Uint8Array(count)

///|
extern "js" fn bundle_bytes_length(bytes : JsValue) -> Int32 =
  #| (bytes) => bytes.byteLength

///|
extern "js" fn bundle_data_view(bytes : JsValue) -> JsValue =
  #| (bytes) => new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength)

///|
extern "js" fn bundle_view_set(
  view : JsValue,
  at : Int32,
  word : Int32,
) -> Unit =
  #| (view, at, word) => { view.setUint32(at * 4, word, true); }

///|
extern "js" fn bundle_view_get(view : JsValue, at : Int32) -> Int32 =
  #| (view, at) => view.getUint32(at * 4, true)

///|
// a byte view of the engine's window, copied into a byte array from `at`
extern "js" fn bundle_window_take(
  memory : WasmMemory,
  address : Int32,
  bytes : Int32,
  into : JsValue,
  at : Int32,
) -> Unit =
  #| (memory, address, bytes, into, at) => { into.set(new Uint8Array(memory.buffer, address, bytes), at); }

///|
// `bytes` of a byte array from `at`, set into the engine's window
extern "js" fn bundle_window_give(
  memory : WasmMemory,
  address : Int32,
  from : JsValue,
  at : Int32,
  bytes : Int32,
) -> Unit =
  #| (memory, address, from, at, bytes) => { new Uint8Array(memory.buffer, address, bytes).set(from.subarray(at, at + bytes)); }

///|
// the bytes a caller hands, as the byte view the window takes: a typed one as it
// is, anything else number by number
extern "js" fn bundle_bytes_of(value : JsValue) -> JsValue =
  #| (value) => value instanceof Uint8Array ? value : Uint8Array.from(value)

///|
extern "js" fn js_string_units(text : String) -> JsValue =
  #| (text) => Array.from(text, (unit) => unit.codePointAt(0))

///|
extern "js" fn js_units_string(units : JsValue) -> String =
  #| (units) => String.fromCodePoint(...units)

///|
extern "js" fn js_units_length(units : JsValue) -> Int32 =
  #| (units) => units.length

///|
extern "js" fn js_units_new() -> JsValue =
  #| () => []

///|
extern "js" fn js_unit_push(units : JsValue, unit : Int32) -> Unit =
  #| (units, unit) => { units.push(unit); }

///|
extern "js" fn js_unit(units : JsValue, at : Int32) -> Int32 =
  #| (units, at) => units[at]

///|
pub(all) struct BundleExport {
  code : Int32
  // the whole bundle as bytes, null when the code is below zero
  bytes : JsValue
  words : Int32
  diagnostics : JsArray
  ms : Float
}

///|
// the host's part: the labels and the note, as words
fn bundle_host_words(state : EngineState, note : String) -> Array[Int32] {
  let words : Array[Int32] = []
  let put = fn(word : Int32) -> Unit { words.push(word) }
  let text = fn(value : String) -> Unit {
    let units = js_string_units(value)
    let length = js_units_length(units)
    put(length)
    for index in 0..<length {
      put(js_unit(units, index))
    }
  }
  let labels = active_labels(state, true)
  put(labels.length())
  labels.each(fn(id : Int32, value : String) -> Unit {
    put(id)
    text(value)
  })
  text(note)
  words
}

///|
fn bundle_export_failure(
  state : EngineState,
  code : Int32,
  started : Float,
) -> BundleExport {
  state.last_code = code
  let diagnostics = diagnostics_for(state, code)
  state.last_diagnostics = diagnostics
  if code < 0 && state.tx_error == 0 {
    state.tx_error = code
    state.tx_message = state.last_message
  }
  BundleExport::{
    code,
    bytes: js_null(),
    words: 0,
    diagnostics,
    ms: performance_now() - started,
  }
}

///|
// the scene as bytes: the host's part, then the engine's stream as the engine
// laid it out
fn export_bundle(state : EngineState, note : String) -> BundleExport {
  let started = performance_now()
  let size = wasm_bundle_size(state.exports)
  if size < 0 {
    return bundle_export_failure(state, size, started)
  }
  let host = bundle_host_words(state, note)
  let words = 3 + host.length() + size
  let bytes = bundle_bytes_new(words * 4)
  let view = bundle_data_view(bytes)
  bundle_view_set(view, 0, CONTAINER_MAGIC)
  bundle_view_set(view, 1, CONTAINER_VERSION)
  bundle_view_set(view, 2, host.length())
  for index in 0..<host.length() {
    bundle_view_set(view, 3 + index, host[index])
  }
  bundle_window_take(
    state.memory,
    wasm_texture_address(state.exports),
    size * 4,
    bytes,
    (3 + host.length()) * 4,
  )
  state.last_code = 0
  state.last_message = ""
  state.last_diagnostics = diagnostics_for(state, 0)
  BundleExport::{
    code: 0,
    bytes,
    words,
    diagnostics: state.last_diagnostics,
    ms: performance_now() - started,
  }
}

///|
pub(all) struct BundleImport {
  code : Int32
  // what the engine's part took, and what the host's copies of it took
  ms : Float
  hostMs : Float
  // the note the page kept with the scene when the bundle was made
  note : String
  observation : Observation
  diagnostics : JsArray
}

///|
fn import_failure(state : EngineState, code : Int32) -> BundleImport {
  let observation = failed_command(state, code)
  BundleImport::{
    code,
    ms: 0.0,
    hostMs: 0.0,
    note: "",
    observation,
    diagnostics: state.last_diagnostics,
  }
}

///|
// the host's part of a bundle: the labels go where a label command puts them,
// and the note is handed back
fn bundle_read_host(
  view : JsValue,
  count : Int32,
) -> (String, Array[(Int32, String)]) {
  let mut at = 3
  let take = fn() -> Int32 {
    let word = bundle_view_get(view, at)
    at += 1
    word
  }
  let text = fn() -> String {
    let units = js_units_new()
    let length = take()
    for _ in 0..<length {
      js_unit_push(units, take())
    }
    js_units_string(units)
  }
  let labels : Array[(Int32, String)] = []
  let label_count = take()
  for _ in 0..<label_count {
    let id = take()
    labels.push((id, text()))
  }
  let note = text()
  ignore(count)
  (note, labels)
}

///|
// the host's copies of what the engine now holds, read back from it: the manifest
// and the renderers read these
fn bundle_host_sync(state : EngineState) -> Unit {
  state.host.meshes.clear()
  // by id and not to the count of the living: a released slot leaves a hole below
  // the highest id, and mesh_count is the living ones
  for id in 1..<=@core.MAX_MESHES {
    cache_built_mesh(state, id)
  }
  state.host.textures.clear()
  let address = wasm_texture_address(state.exports)
  for id in 1..<=@core.MAX_TEXTURES {
    let length = wasm_texture_read(state.exports, id)
    if length > 16 {
      let view = memory_data_view(state.memory, address, length)
      let pixels = memory_bytes(state.memory, address + 16, length - 16)
      cache_host_texture(state, TextureResource::{
        id,
        hashHex: texture_hash_hex(state, id),
        width: word(view, 0),
        height: word(view, 1),
        wrap: word(view, 2),
        filter: word(view, 3),
        pixels: js_numbers_copy(to_js(pixels)),
      })
    }
  }
  state.texture_specs = js_object_new()
  state.paint_specs = js_object_new()
  state.skeletons = Map([])
  state.bind_reports = Map([])
  state.external_feed_hash = 14_695_981_039_346_656_037UL
  state.external_feed_count = 0
  state.manifest_revision = -1
  state.plan_valid = false
}

///|
// engine.importBundle: the bytes of a bundle become the scene, whole. A staged
// revision is refused, and so is a bundle that is not one, is cut short or does
// not reproduce its own world and install digests; the scene then stays as it was
fn import_bundle(state : EngineState, value : JsValue) -> BundleImport {
  note_config(state, "importBundle", js_undefined())
  let started = performance_now()
  let bytes = bundle_bytes_of(value)
  let length = bundle_bytes_length(bytes)
  if length < 32 || length % 4 != 0 {
    return import_failure(state, @core.ERR_MALFORMED)
  }
  let view = bundle_data_view(bytes)
  let host_count = bundle_view_get(view, 2)
  let total = length / 4
  if bundle_view_get(view, 0) != CONTAINER_MAGIC ||
    bundle_view_get(view, 1) != CONTAINER_VERSION ||
    host_count < 0 ||
    host_count + 4 > total {
    return import_failure(state, @core.ERR_MALFORMED)
  }
  let start = 3 + host_count
  let stream = total - start
  if stream > WINDOW_WORDS {
    return import_failure(state, @core.ERR_CAPACITY)
  }
  bundle_window_give(
    state.memory,
    wasm_texture_address(state.exports),
    bytes,
    start * 4,
    stream * 4,
  )
  let code = wasm_bundle_commit(state.exports, stream)
  if code < 0 {
    return import_failure(state, code)
  }
  let engine_ms = performance_now() - started
  let (note, labels) = bundle_read_host(view, host_count)
  let active = active_labels(state, true)
  active.clear()
  for entry in labels {
    active[entry.0] = entry.1
  }
  bundle_host_sync(state)
  state.last_code = 0
  state.last_message = ""
  state.failed_command = ""
  let observation = observe_state(state, true)
  let diagnostics = diagnostics_for(state, 0)
  state.last_diagnostics = diagnostics
  BundleImport::{
    code: 0,
    ms: engine_ms,
    hostMs: performance_now() - started - engine_ms,
    note,
    observation,
    diagnostics,
  }
}

///|
fn register_bundle(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "exportBundle",
    to_js(fn(note : JsValue) -> BundleExport {
      note_config(state, "exportBundle", note)
      let result = export_bundle(state, js_string_or(note, ""))
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "importBundle",
    to_js(fn(value : JsValue) -> BundleImport {
      let result = import_bundle(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}
