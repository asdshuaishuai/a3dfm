///|
const SCATTER_MAGIC : Int32 = @core.SCATTER_MAGIC

///|
const SKY_TABLE_MAGIC : Int32 = @core.SKY_TABLE_MAGIC

///|
fn scatter_command(value : JsValue) -> Result[FixedArray[Byte], Int32] {
  let config = config_object(value)
  let centre = config_vec3(config, "centre", Vec3F::{
    x: 0.0F,
    y: 0.0F,
    z: 0.0F,
  })
  let extent = config_vec3(config, "halfExtent", Vec3F::{
    x: 1.0F,
    y: 1.0F,
    z: 1.0F,
  })
  let seed = cfg_int(config, "seed", 0)
  if seed == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let command = command_buffer(@core.SCATTER_BYTES)
  put_u8(command, 0, @core.CMD_SCATTER)
  put_i32(command, 1, cfg_int(config, "target", 0))
  put_i32(command, 5, cfg_int(config, "resolution", 8))
  put_i32(command, 9, cfg_int(config, "iterations", 8))
  put_i32(command, 13, cfg_fixed(config, "diffusivity", 0.5F))
  put_vec3(command, 17, centre)
  put_vec3(command, 29, extent)
  put_i32(command, 41, cfg_fixed(config, "extinction", 1.0F))
  put_i32(command, 45, cfg_fixed(config, "emission", 1.0F))
  let operator = match js_string_or(js_get(value, "operator"), "isotropic") {
    "isotropic" => @core.SCATTER_ISOTROPIC
    "anisotropic" => @core.SCATTER_ANISOTROPIC
    "advect" => @core.SCATTER_ADVECT
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  put_i32(command, 49, operator)
  put_i32(command, 53, cfg_fixed(config, "anisotropy", 0.0F))
  put_i32(command, 57, cfg_int(config, "lightSteps", 0))
  put_i32(command, 61, cfg_fixed(config, "edgeFade", 0.0F))
  let source = match js_string_or(js_get(value, "source"), "emitter") {
    "emitter" => @core.SCATTER_SOURCE_EMITTER
    "noise" => @core.SCATTER_SOURCE_NOISE
    _ => return Err(@core.ERR_INVALID_VALUE)
  }
  put_i32(command, 65, source)
  put_i32(command, 69, cfg_int(config, "octaves", 1))
  put_i32(command, 73, cfg_fixed(config, "frequency", 1.0F))
  put_i32(command, 77, seed)
  put_i32(command, 81, cfg_fixed(config, "coverage", 0.5F))
  put_i32(command, 85, cfg_fixed(config, "detail", 0.0F))
  put_i32(command, 89, cfg_fixed(config, "warp", 0.0F))
  put_i32(command, 93, cfg_fixed(config, "baseFeather", 0.1F))
  put_i32(command, 97, cfg_fixed(config, "density", 1.0F))
  put_i32(command, 101, cfg_int(config, "scatterOctaves", 1))
  put_i32(command, 105, cfg_fixed(config, "powder", 0.0F))
  put_i32(command, 109, cfg_fixed(config, "ambientGradient", 0.0F))
  put_i32(command, 113, cfg_fixed(config, "normalShading", 0.0F))
  put_i32(command, 117, cfg_fixed(config, "rim", 0.0F))
  put_i32(command, 121, cfg_fixed(config, "receiveShadow", 0.0F))
  put_i32(command, 125, cfg_fixed(config, "castShadow", 0.0F))
  put_i32(command, 129, cfg_fixed(config, "carry", 0.0F))
  Ok(command)
}

///|
fn scatter_vector(view : JsDataView, index : Int32) -> JsObject {
  let vector = js_object_new()
  js_set(vector, "x", to_js(Float::from_int(word(view, index)) / 65536.0F))
  js_set(vector, "y", to_js(Float::from_int(word(view, index + 1)) / 65536.0F))
  js_set(vector, "z", to_js(Float::from_int(word(view, index + 2)) / 65536.0F))
  vector
}

///|
// the fields of the SCATTER region. A field's box is written relative to the
// render origin, which rides in the region's header; `world` adds it back on,
// for a reader that speaks of the world
fn scatter_fields(
  state : EngineState,
  length : Int32,
  world~ : Bool = false,
) -> Array[JsObject] {
  let address = wasm_scatter_address(state.exports)
  let view = memory_data_view(state.memory, address, length)
  let fields : Array[JsObject] = []
  let mut cursor = 10
  for _ in 0..<word(view, 3) {
    let id = word(view, cursor)
    let resolution = word(view, cursor + 1)
    let cells = word(view, cursor + 10)
    let peak = Float::from_int(word(view, cursor + 13)) / 65536.0F
    let data = memory_floats(
      state.memory,
      address + (cursor + @core.SCATTER_HEADER_WORDS) * 4,
      cells * @core.SCATTER_CHANNELS,
    )
    let density = js_u8_array_new(cells)
    let colour = js_u8_array_new(cells * 4)
    let inverse = if peak > 0.0F { 1.0F / peak } else { 0.0F }
    for cell in 0..<cells {
      let base = cell * @core.SCATTER_CHANNELS
      u8_set(density, cell, frame_texture_byte(float_get(data, base) * inverse))
      u8_set(colour, cell * 4, frame_texture_byte(float_get(data, base + 4)))
      u8_set(
        colour,
        cell * 4 + 1,
        frame_texture_byte(float_get(data, base + 5)),
      )
      u8_set(
        colour,
        cell * 4 + 2,
        frame_texture_byte(float_get(data, base + 6)),
      )
      u8_set(colour, cell * 4 + 3, 255)
    }
    let field = js_object_new()
    js_set(field, "id", to_js(id))
    js_set(field, "resolution", to_js(resolution))
    js_set(field, "iterations", to_js(word(view, cursor + 2)))
    js_set(
      field,
      "diffusivity",
      to_js(Float::from_int(word(view, cursor + 3)) / 65536.0F),
    )
    let centre = if world {
      let moved = js_object_new()
      for axis in 0..<3 {
        js_set(
          moved,
          ["x", "y", "z"][axis],
          to_js(
            Float::from_double(
              fixed_point(word(view, cursor + 4 + axis)).to_double() +
              wide_point(word(view, 4 + axis * 2), word(view, 5 + axis * 2)),
            ),
          ),
        )
      }
      moved
    } else {
      scatter_vector(view, cursor + 4)
    }
    js_set(field, "centre", to_js(centre))
    js_set(field, "halfExtent", to_js(scatter_vector(view, cursor + 7)))
    js_set(field, "cells", to_js(cells))
    js_set(field, "maxDensity", to_js(peak))
    js_set(
      field,
      "extinction",
      to_js(Float::from_int(word(view, cursor + 14)) / 65536.0F),
    )
    js_set(
      field,
      "emission",
      to_js(Float::from_int(word(view, cursor + 15)) / 65536.0F),
    )
    js_set(
      field,
      "operator",
      to_js(scatter_operator_name(word(view, cursor + 16))),
    )
    js_set(
      field,
      "anisotropy",
      to_js(Float::from_int(word(view, cursor + 17)) / 65536.0F),
    )
    js_set(field, "lightSteps", to_js(word(view, cursor + 18)))
    js_set(
      field,
      "edgeFade",
      to_js(Float::from_int(word(view, cursor + 19)) / 65536.0F),
    )
    let source = word(view, cursor + 20)
    let noise = source == @core.SCATTER_SOURCE_NOISE
    js_set(field, "source", to_js(if noise { "noise" } else { "emitter" }))
    // a field over a still closed-form emitter repeats with the emitter's period and is
    // remembered phase by phase; a noise field is a function of position and does not repeat
    js_set(
      field,
      "repeats",
      to_js(
        if noise {
          false
        } else {
          wasm_scatter_repeats(state.exports, id) == 1
        },
      ),
    )
    js_set(field, "octaves", to_js(word(view, cursor + 21)))
    js_set(
      field,
      "frequency",
      to_js(Float::from_int(word(view, cursor + 22)) / 65536.0F),
    )
    js_set(field, "seed", to_js(word(view, cursor + 23)))
    js_set(
      field,
      "coverage",
      to_js(Float::from_int(word(view, cursor + 24)) / 65536.0F),
    )
    js_set(
      field,
      "detail",
      to_js(Float::from_int(word(view, cursor + 25)) / 65536.0F),
    )
    js_set(
      field,
      "warp",
      to_js(Float::from_int(word(view, cursor + 26)) / 65536.0F),
    )
    js_set(
      field,
      "baseFeather",
      to_js(Float::from_int(word(view, cursor + 27)) / 65536.0F),
    )
    js_set(
      field,
      "densityScale",
      to_js(Float::from_int(word(view, cursor + 28)) / 65536.0F),
    )
    let noise_key = hash_hex(
      hash_u64(word(view, cursor + 29), word(view, cursor + 30)),
    )
    js_set(field, "noiseKey", to_js(noise_key))
    js_set(field, "scatterOctaves", to_js(word(view, cursor + 31)))
    js_set(
      field,
      "powder",
      to_js(Float::from_int(word(view, cursor + 32)) / 65536.0F),
    )
    js_set(
      field,
      "ambientGradient",
      to_js(Float::from_int(word(view, cursor + 33)) / 65536.0F),
    )
    js_set(
      field,
      "normalShading",
      to_js(Float::from_int(word(view, cursor + 37)) / 65536.0F),
    )
    js_set(
      field,
      "rim",
      to_js(Float::from_int(word(view, cursor + 38)) / 65536.0F),
    )
    js_set(
      field,
      "receiveShadow",
      to_js(Float::from_int(word(view, cursor + 39)) / 65536.0F),
    )
    js_set(
      field,
      "castShadow",
      to_js(Float::from_int(word(view, cursor + 40)) / 65536.0F),
    )
    js_set(
      field,
      "carry",
      to_js(Float::from_int(word(view, cursor + 41)) / 65536.0F),
    )
    let offset = js_array_new()
    js_array_push(
      offset,
      to_js(Float::from_int(word(view, cursor + 34)) / 65536.0F),
    )
    js_array_push(
      offset,
      to_js(Float::from_int(word(view, cursor + 35)) / 65536.0F),
    )
    js_set(field, "offset", to_js(offset))
    js_set(field, "color", to_js(color_hex(word(view, cursor + 36))))
    js_set(field, "channels", to_js(@core.SCATTER_CHANNELS))
    js_set(
      field,
      "hashHex",
      to_js(
        hash_hex(hash_u64(word(view, cursor + 11), word(view, cursor + 12))),
      ),
    )
    js_set(field, "data", to_js(data))
    js_set(
      field,
      "density",
      to_js(
        frame_texture(
          "scatter-\{id}-density",
          resolution,
          resolution,
          resolution,
          "r8",
          density,
        ),
      ),
    )
    js_set(
      field,
      "colour",
      to_js(
        frame_texture(
          "scatter-\{id}-colour",
          resolution,
          resolution,
          resolution,
          "rgba8",
          colour,
        ),
      ),
    )
    if noise {
      js_set(field, "noise", to_js(noise_frame_texture(state, noise_key)))
    }
    fields.push(field)
    cursor += @core.SCATTER_HEADER_WORDS + cells * @core.SCATTER_CHANNELS
  }
  fields
}

///|
fn noise_frame_texture(state : EngineState, key : String) -> JsObject {
  for index in 0..<state.noise_keys.length() {
    if state.noise_keys[index] == key {
      return state.noise_textures[index]
    }
  }
  let base = wasm_noise_address(state.exports)
  let mut found = -1
  for slot in 0..<@core.NOISE_SLOTS {
    let header = memory_data_view(
      state.memory,
      base + slot * @core.NOISE_SLOT_STRIDE,
      16,
    )
    let slot_key = hash_hex(hash_u64(word(header, 2), word(header, 3)))
    if word(header, 0) == @core.NOISE_MAGIC && slot_key == key {
      found = slot
    }
  }
  if found < 0 {
    js_throw(js_error("the noise texture for field key \{key} is not emitted"))
    return js_object_new()
  }
  let pixels = u8_array_copy(
    memory_bytes(
      state.memory,
      base + found * @core.NOISE_SLOT_STRIDE + 16,
      @core.NOISE_SLOT_BYTES,
    ),
  )
  let texture = frame_texture_sampled(
    "noise-\{key}",
    @core.NOISE_SIDE,
    @core.NOISE_SIDE,
    @core.NOISE_SIDE,
    "rgba8",
    pixels,
    "repeat",
    true,
  )
  state.noise_keys.push(key)
  state.noise_textures.push(texture)
  texture
}

///|
fn read_scatter(state : EngineState) -> (JsArray, JsArray) raise {
  let scatters = js_array_new()
  let frame_textures = js_array_new()
  let length = wasm_scatter_length(state.exports)
  if length <= 0 {
    return (scatters, frame_textures)
  }
  let view = memory_data_view(
    state.memory,
    wasm_scatter_address(state.exports),
    length,
  )
  if word(view, 0) != SCATTER_MAGIC || word(view, 1) != 7 {
    raise bridge_error("Invalid scatter buffer")
  }
  let emitted : Array[String] = []
  for field in scatter_fields(state, length) {
    if js_string(to_js(field), "source") == "noise" {
      let noise = js_get(to_js(field), "noise")
      let key = js_string(noise, "key")
      if !emitted.any(fn(item : String) -> Bool { item == key }) {
        emitted.push(key)
        js_array_push(frame_textures, noise)
      }
    } else {
      js_array_push(frame_textures, js_get(to_js(field), "density"))
      js_array_push(frame_textures, js_get(to_js(field), "colour"))
    }
    js_array_push(scatters, to_js(field))
  }
  (scatters, frame_textures)
}

///|
fn read_sky_table(
  state : EngineState,
  frame_textures : JsArray,
) -> (JsValue, Float) raise {
  let length = wasm_sky_table_length(state.exports)
  if length <= 0 {
    return (js_null(), 1.0F)
  }
  let address = wasm_sky_table_address(state.exports)
  let view = memory_data_view(state.memory, address, length)
  if word(view, 0) != SKY_TABLE_MAGIC || word(view, 1) != 1 {
    raise bridge_error("Invalid sky table buffer")
  }
  let columns = word(view, 2)
  let rows = word(view, 3)
  let scale = fixed_point(word(view, 4))
  let cells = word(view, 5)
  if columns != @core.SKY_COLUMNS + 1 ||
    rows != @core.SKY_ROWS ||
    cells != columns * rows {
    raise bridge_error("Invalid sky table shape")
  }
  let serial = wasm_sky_table_serial(state.exports)
  if serial != state.sky_table_serial ||
    js_is_null(state.sky_table_atlas) ||
    js_is_undefined(state.sky_table_atlas) {
    // the sky's table in the first columns, peak-normalised as the shader
    // reads it with `skyScale`; the BRDF's, frozen, in the last thirty-two
    let width = @core.TABLE_ATLAS_WIDTH
    let pixels = js_u8_array_new(width * rows * 4)
    let data = memory_floats(state.memory, address + 24, cells * 3)
    let inverse = if scale > 0.0F { 1.0F / scale } else { 0.0F }
    for cell in 0..<cells {
      let row = cell / columns
      let column = cell - row * columns
      let at = (row * width + column) * 4
      u8_set(
        pixels,
        at,
        frame_texture_byte(float_get(data, cell * 3) * inverse),
      )
      u8_set(
        pixels,
        at + 1,
        frame_texture_byte(float_get(data, cell * 3 + 1) * inverse),
      )
      u8_set(
        pixels,
        at + 2,
        frame_texture_byte(float_get(data, cell * 3 + 2) * inverse),
      )
      u8_set(pixels, at + 3, 255)
    }
    let side = @core.BRDF_TABLE_SIDE
    let table = memory_bytes(
      state.memory,
      wasm_brdf_table_address(state.exports),
      @core.BRDF_TABLE_BYTES,
    )
    let column0 = @core.TABLE_BRDF_COLUMN
    for index in 0..<@core.BRDF_TABLE_BYTES {
      let node = index / 4
      let row = node / side
      let column = node - row * side
      u8_set(
        pixels,
        (row * width + column0 + column) * 4 + index - node * 4,
        u8_get(table, index),
      )
    }
    state.sky_table_atlas = to_js(
      frame_texture("sky-irradiance", width, rows, 1, "rgba8", pixels),
    )
    state.sky_table_serial = serial
    state.sky_table_scale = scale
  }
  let texture = state.sky_table_atlas
  js_array_push(frame_textures, from_js(texture))
  (texture, state.sky_table_scale)
}

///|
fn scatter_operator_name(code : Int32) -> String {
  if code == @core.SCATTER_ANISOTROPIC {
    "anisotropic"
  } else if code == @core.SCATTER_ADVECT {
    "advect"
  } else {
    "isotropic"
  }
}

///|
fn scatter_state(state : EngineState, tick : JsValue) -> JsValue {
  if js_is_undefined(tick) {
    js_throw(
      js_error(
        "sampleScatter needs a tick: pass engine.observe().tick for the current one",
      ),
    )
    return js_undefined()
  }
  let moment = js_whole(tick)
  let length = wasm_scatter_evaluate(state.exports, moment)
  // a field that carries is state time: a tick one call's budget does not reach
  // is refused like renderAt refuses it, and is warmed for the same way
  if length == @core.ERR_SIM_BUDGET {
    js_throw(
      js_error(
        "AF206: simulation jump to tick \{moment} exceeds the single-call step budget (\{@core.MAX_SIM_STEPS_PER_CALL}); call warmSimulation first",
      ),
    )
    return js_undefined()
  }
  if length < 0 {
    js_throw(js_error("Invalid tick: \{moment}"))
    return js_undefined()
  }
  if length == 0 {
    return to_js(js_array_new())
  }
  to_js(js_array_from(scatter_fields(state, length, world=true)))
}

///|
fn register_scatter(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "scatter",
    to_js(fn(value : JsValue) -> Observation {
      note_config(state, "scatter", value)
      let observation = match scatter_command(value) {
        Ok(command) => execute_command(state, command)
        Err(code) => failed_command(state, code)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearScatter",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearScatter", js_undefined())
      let command = command_buffer(5)
      put_u8(command, 0, @core.CMD_SCATTER_CLEAR)
      put_i32(command, 1, id)
      let observation = execute_command(state, command)
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "sampleScatter",
    to_js(fn(tick : JsValue) -> JsValue { scatter_state(state, tick) }),
  )
}
