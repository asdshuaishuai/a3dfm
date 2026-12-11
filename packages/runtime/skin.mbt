///|
fn host_mesh_index(state : EngineState, id : Int32) -> Int32 {
  let mut found = -1
  for index in 0..<state.host.meshes.length() {
    if state.host.meshes[index].id == id {
      found = index
    }
  }
  found
}

///|
// the attributes wasm just wrote to the mesh input region, as the manifest
// carries them: the packed colour words, or the bone entities and the two
// words per vertex of the skin
fn mesh_attributes(
  state : EngineState,
  id : Int32,
) -> (JsValue, JsValue, JsValue) {
  let address = wasm_mesh_address(state.exports)
  let colour_count = wasm_mesh_colours_read(state.exports, id)
  let colours : JsValue = if colour_count > 0 {
    let view = memory_data_view(state.memory, address, colour_count * 4)
    let words : Array[UInt32] = []
    for index in 0..<colour_count {
      words.push(view_u32(view, index * 4).reinterpret_as_uint())
    }
    to_js(js_array_from(words))
  } else {
    js_null()
  }
  let length = wasm_mesh_skin_read(state.exports, id)
  let (bones, skin) : (JsValue, JsValue) = if length > 0 {
    let view = memory_data_view(state.memory, address, length * 4)
    let bone_count = word(view, 0)
    let vertex_count = word(view, 1)
    let named : Array[Int32] = []
    for index in 0..<bone_count {
      named.push(view_i32(view, (2 + index) * 4))
    }
    let packed : Array[UInt32] = []
    for index in 0..<(2 * vertex_count) {
      packed.push(
        view_u32(view, (2 + bone_count + index) * 4).reinterpret_as_uint(),
      )
    }
    (to_js(js_array_from(named)), to_js(js_array_from(packed)))
  } else {
    (js_null(), js_null())
  }
  (colours, bones, skin)
}

///|
// after wasm changed a mesh's attributes the host copy follows: its hash is
// what the renderers re-upload by, and the manifest lists the attributes
fn mesh_attributes_refresh(state : EngineState, id : Int32) -> Unit {
  let found = host_mesh_index(state, id)
  if found >= 0 {
    let previous = state.host.meshes[found]
    let (colours, bones, skin) = mesh_attributes(state, id)
    state.host.meshes[found] = MeshResource::{
      ..previous,
      hashHex: mesh_hash_hex(state, id),
      colours,
      bones,
      skin,
    }
  }
  state.manifest_revision = -1
  state.plan_valid = false
}

///|
fn attribute_observation(state : EngineState) -> Observation {
  let observation = observe_state(state, true)
  let diagnostics = diagnostics_for(state, state.last_code)
  if state.last_code < 0 && state.tx_error == 0 {
    state.tx_error = state.last_code
    state.tx_message = state.last_message
  }
  // neither attribute is a protocol command, so the observation's error slot
  // holds the last command's code; a failure carries its own instead
  if state.last_code < 0 {
    Observation::{
      ..observation,
      lastError: state.last_code,
      error: error_message(state.last_code),
      diagnostics,
    }
  } else {
    Observation::{ ..observation, diagnostics, }
  }
}

///|
// per-vertex colour, rgb in 0..1 for every vertex of the mesh; none clears
fn mesh_colours_state(
  state : EngineState,
  id : Int32,
  colours : JsValue,
) -> Observation {
  let found = host_mesh_index(state, id)
  let count = js_array_length(colours)
  if found < 0 {
    return failed_command(state, @core.ERR_NOT_FOUND)
  }
  let vertex_count = state.host.meshes[found].vertexCount
  if !js_array_finite_numbers(colours) ||
    (count != 0 && count != 3 * vertex_count) {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let words = memory_u32(
    state.memory,
    wasm_model_address(state.exports),
    count / 3,
  )
  if colours_pack(words, colours) < 0 {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  state.last_code = wasm_mesh_colours(state.exports, id, count / 3)
  if state.last_code >= 0 {
    mesh_attributes_refresh(state, id)
  }
  attribute_observation(state)
}

///|
// a skin binds the mesh to bone entities: `bones` names them in palette order
// and every vertex takes four indices into that list with four weights
fn mesh_skin_state(
  state : EngineState,
  id : Int32,
  config : JsObject,
) -> Observation {
  let found = host_mesh_index(state, id)
  if found < 0 {
    return failed_command(state, @core.ERR_NOT_FOUND)
  }
  let vertex_count = state.host.meshes[found].vertexCount
  let bones = js_get(to_js(config), "bones")
  let indices = js_get(to_js(config), "indices")
  let weights = js_get(to_js(config), "weights")
  // a missing key is refused with its diagnostic, not thrown: the lengths
  // of undefined arrays cannot be read
  if js_is_undefined(bones) ||
    js_is_undefined(indices) ||
    js_is_undefined(weights) {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let bone_count = js_array_length(bones)
  if bone_count < 1 ||
    bone_count > asset_skin_bones(state) ||
    js_array_length(indices) != 4 * vertex_count ||
    js_array_length(weights) != 4 * vertex_count {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  for index in 0..<bone_count {
    let bone = js_whole(js_array_get(bones, index))
    if bone == outside_every_range || bone < 1 {
      return failed_command(state, @core.ERR_INVALID_VALUE)
    }
    // the bones come first, then the packed words of the skin
    u32_set(
      memory_u32(state.memory, wasm_model_address(state.exports), bone_count),
      index,
      bone.reinterpret_as_uint(),
    )
  }
  let words = memory_u32(
    state.memory,
    wasm_model_address(state.exports) + bone_count * 4,
    2 * vertex_count,
  )
  let packed = skin_pack(words, indices, weights, bone_count, vertex_count)
  if packed < 0 {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  state.last_code = wasm_mesh_skin(state.exports, id, bone_count, vertex_count)
  if state.last_code >= 0 {
    mesh_attributes_refresh(state, id)
  }
  attribute_observation(state)
}

///|
fn clear_skin_state(state : EngineState, id : Int32) -> Observation {
  state.last_code = wasm_mesh_skin(state.exports, id, 0, 0)
  if state.last_code >= 0 {
    mesh_attributes_refresh(state, id)
  }
  attribute_observation(state)
}

///|
fn register_skin(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "vertexColours",
    to_js(fn(id_raw : JsValue, colours : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "vertexColours", js_undefined())
      let observation = if id == outside_every_range {
        failed_command(state, @core.ERR_INVALID_VALUE)
      } else {
        mesh_colours_state(state, id, colours)
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "skin",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "skin", value)
      let observation = if id == outside_every_range {
        failed_command(state, @core.ERR_INVALID_VALUE)
      } else {
        mesh_skin_state(state, id, config_object(value))
      }
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "clearSkin",
    to_js(fn(id_raw : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "clearSkin", js_undefined())
      let observation = clear_skin_state(state, id)
      sync_last_code(api, state)
      observation
    }),
  )
}
