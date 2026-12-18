///|
extern "js" fn wasm_mesh_paint(exports : JsObject, spec_words : Int32) -> Int32 =
  #| (exports, specWords) => exports.mesh_paint(specWords)

///|
fn paint_channel_code(name : String) -> Int32 {
  if name == "color" {
    @core.PAINT_COLOR
  } else if name == "roughness" {
    @core.PAINT_ROUGHNESS
  } else if name == "height" {
    @core.PAINT_HEIGHT
  } else if name == "ao" {
    @core.PAINT_AO
  } else if name == "curvature" {
    @core.PAINT_CURVATURE
  } else if name == "thickness" {
    @core.PAINT_THICKNESS
  } else {
    -1
  }
}

///|
fn paint_failure(state : EngineState, code : Int32) -> PaintResult {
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
fn paint_seed_finding(
  index : Int32,
  key : String,
  rule : String,
  got : String,
) -> JsObject {
  finding_object(Finding::{
    code: "AF202",
    severity: "error",
    command: "paint",
    param: "seeds[\{index}].\{key}",
    message: "seeds[\{index}].\{key} must be \{rule}; got \{got}",
  })
}

///|
// engine.paint: a texture over a mesh's parameter domain. The spec goes to
// the engine word by word, the engine paints into the texture input region
// and the result is uploaded from there like any other texture, so the
// texture store stays the only authority on texture content.
fn paint_state(state : EngineState, config : JsObject) -> PaintResult {
  let mesh_id = cfg_int(config, "meshId", 0)
  let channel = paint_channel_code(
    js_string_or(js_get(to_js(config), "channel"), "color"),
  )
  let resolution = cfg_int(config, "resolution", 64)
  let iterations = cfg_int(config, "iterations", 8)
  let diffusivity = cfg_fixed(config, "diffusivity", 1.0F)
  let edge = cfg_fixed(config, "edge", 0.25F)
  let seam = cfg_fixed(config, "seamAngle", @core.PAINT_SEAM_ANGLE)
  let seeds_value = js_get(to_js(config), "seeds")
  let seeds : Array[JsObject] = []
  if !js_is_undefined(seeds_value) && !js_is_null(seeds_value) {
    for index in 0..<js_array_length(seeds_value) {
      seeds.push(from_js(js_array_get(seeds_value, index)))
    }
  }
  if channel >= 0 && seeds.length() > 0 {
    let diagnostics : Array[JsObject] = []
    for index in 0..<seeds.length() {
      let seed = seeds[index]
      for key in ["u", "v"] {
        let value = js_float_or(js_get(to_js(seed), key), 0.0F)
        if !(value >= 0.0F) || !(value < 1.0F) {
          diagnostics.push(
            paint_seed_finding(index, key, "from 0 to 1", "\{value}"),
          )
        }
      }
      for key in ["roughness", "height"] {
        let value = js_float_or(js_get(to_js(seed), key), 0.5F)
        if !(value >= 0.0F) || !(value <= 1.0F) {
          diagnostics.push(
            paint_seed_finding(index, key, "from 0 to 1", "\{value}"),
          )
        }
      }
      let colour = js_int_or(js_get(to_js(seed), "color"), 0x808080)
      if !colour_ok(colour) {
        diagnostics.push(
          paint_seed_finding(index, "color", "0x000000..0xFFFFFF", "\{colour}"),
        )
      }
    }
    if diagnostics.length() > 0 {
      let failed = paint_failure(state, @core.ERR_INVALID_VALUE)
      let list = js_array_new()
      for entry in diagnostics {
        js_array_push(list, to_js(entry))
      }
      return PaintResult::{ ..failed, diagnostics: list, }
    }
  }
  let spec_words = 8 + seeds.length() * 5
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
  put(0, mesh_id)
  put(1, resolution)
  put(2, iterations)
  put(3, diffusivity)
  put(4, edge)
  put(5, channel)
  put(6, seeds.length())
  put(7, seam)
  for index in 0..<seeds.length() {
    let seed = seeds[index]
    let base = 8 + index * 5
    put(base, fixed(js_float_or(js_get(to_js(seed), "u"), 0.0F)))
    put(base + 1, fixed(js_float_or(js_get(to_js(seed), "v"), 0.0F)))
    put(base + 2, js_int_or(js_get(to_js(seed), "color"), 0x808080))
    put(base + 3, fixed(js_float_or(js_get(to_js(seed), "roughness"), 0.5F)))
    put(base + 4, fixed(js_float_or(js_get(to_js(seed), "height"), 0.5F)))
  }
  let started = performance_now()
  let byte_count = wasm_mesh_paint(state.exports, spec_words)
  state.paint_ms = performance_now() - started
  if byte_count < 0 {
    return paint_failure(state, byte_count)
  }
  let id = wasm_texture_upload(
    state.exports,
    resolution,
    resolution,
    @core.TEXTURE_WRAP_CLAMP,
    @core.TEXTURE_FILTER_LINEAR,
    byte_count,
  )
  if id < 0 {
    return paint_failure(state, id)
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
    width: resolution,
    height: resolution,
    wrap: @core.TEXTURE_WRAP_CLAMP,
    filter: @core.TEXTURE_FILTER_LINEAR,
    pixels: js_array_from(pixels),
  })
  state.last_code = 0
  PaintResult::{
    code: 0,
    id,
    hashHex: hash,
    width: resolution,
    height: resolution,
    diagnostics: diagnostics_for(state, 0),
    ms: state.paint_ms,
  }
}

///|
fn register_paint(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "paint",
    to_js(fn(value : JsValue) -> PaintResult {
      note_config(state, "paint", value)
      let config = config_object(value)
      let mesh_id = cfg_int(config, "meshId", 0)
      // the same spec over the same mesh content is the same texture; a colour's
      // is also the space it was filled under
      let space = if paint_channel_code(
          js_string_or(js_get(to_js(config), "channel"), "color"),
        ) ==
        @core.PAINT_COLOR {
        wasm_colour_space(state.exports)
      } else {
        0
      }
      let key = "\{mesh_hash_hex(state, mesh_id)}|\{space}|\{json_stringify(to_js(config))}"
      let cached = js_get(to_js(state.paint_specs), key)
      if !js_is_undefined(cached) {
        let id : Int32 = from_js(cached)
        if wasm_texture_hash_low(state.exports, id) != 0 ||
          wasm_texture_hash_high(state.exports, id) != 0 {
          state.last_code = 0
          let found = state.host.textures.any(fn(
            texture : TextureResource,
          ) -> Bool {
            texture.id == id
          })
          if found {
            sync_last_code(api, state)
            return PaintResult::{
              code: 0,
              id,
              hashHex: texture_hash_hex(state, id),
              width: cfg_int(config, "resolution", 64),
              height: cfg_int(config, "resolution", 64),
              diagnostics: diagnostics_for(state, 0),
              ms: 0.0,
            }
          }
        }
      }
      let result = paint_state(state, config)
      if result.code == 0 {
        js_set(state.paint_specs, key, to_js(result.id))
      }
      sync_last_code(api, state)
      result
    }),
  )
}
