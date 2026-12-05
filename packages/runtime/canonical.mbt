///|
// the 32 bytes of one digest in the canonical block, as lowercase hex
fn digest_hex(block : JsUint8Array, offset : Int32) -> String {
  let mut text = ""
  for index in 0..<32 {
    let value = u8_get(block, offset + index)
    if value < 16 {
      text = text + "0"
    }
    text = text + value.to_string(radix=16)
  }
  text
}

///|
// the three canonical digests of the active state; the wasm renders the plan
// once on the way, so this is a receipt's call and not a frame. The wasm
// re-rendered the plan region for the tick the bridge holds, so a cached plan
// of that tick still matches it and stays valid. `code` is the plan's: below
// 0 the plan did not render and its digest covers the header only
fn canonical_digest_state(state : EngineState) -> CanonicalDigest {
  let started = performance_now()
  let length = wasm_canonical_digest(state.exports)
  let address = wasm_canonical_address(state.exports)
  let words = memory_data_view(state.memory, address, length)
  let bytes = memory_bytes(state.memory, address, length)
  CanonicalDigest::{
    version: word(words, 1),
    protocol: word(words, 2),
    staged: word(words, 3) == 1,
    tick: word(words, 4),
    sequence: word(words, 5),
    code: word(words, 6),
    worldSha256: digest_hex(bytes, 32),
    installSha256: digest_hex(bytes, 64),
    planSha256: digest_hex(bytes, 96),
    ms: performance_now() - started,
  }
}

///|
fn register_canonical(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "canonicalDigest",
    to_js(fn() -> CanonicalDigest {
      note_config(state, "canonicalDigest", js_undefined())
      let digest = canonical_digest_state(state)
      state.last_code = digest.code
      // a plan that did not render is explained here, as a refused command is
      state.last_diagnostics = diagnostics_for(state, digest.code)
      sync_last_code(api, state)
      digest
    }),
  )
}
