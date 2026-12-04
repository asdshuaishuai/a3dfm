///|
// a host record goes where its id keeps the list in slot order, so a record
// that refills a released slot stands where a fresh one would
fn host_mesh_store(state : EngineState, mesh : MeshResource) -> Unit {
  let mut at = state.host.meshes.length()
  for index in 0..<state.host.meshes.length() {
    if state.host.meshes[index].id > mesh.id {
      at = index
      break
    }
  }
  state.host.meshes.insert(at, mesh)
}

///|
fn host_texture_store(state : EngineState, texture : TextureResource) -> Unit {
  let mut at = state.host.textures.length()
  for index in 0..<state.host.textures.length() {
    if state.host.textures[index].id > texture.id {
      at = index
      break
    }
  }
  state.host.textures.insert(at, texture)
}

///|
// the list as the revision started from it: every record of it, in its order
fn[T] host_restore(target : Array[T], source : Array[T]) -> Unit {
  target.clear()
  for value in source {
    target.push(value)
  }
}

///|
fn host_mesh_forget(state : EngineState, id : Int32) -> Unit {
  let mut index = 0
  while index < state.host.meshes.length() {
    if state.host.meshes[index].id == id {
      ignore(state.host.meshes.remove(index))
    } else {
      index += 1
    }
  }
}

///|
fn host_texture_forget(state : EngineState, id : Int32) -> Unit {
  let mut index = 0
  while index < state.host.textures.length() {
    if state.host.textures[index].id == id {
      ignore(state.host.textures.remove(index))
    } else {
      index += 1
    }
  }
  // the entries of the spec caches that answer with this texture would else
  // hand out an id that now holds something else, or nothing
  forget_texture_specs(state.texture_specs, id)
  forget_texture_specs(state.paint_specs, id)
}

///|
fn forget_texture_specs(specs : JsObject, id : Int32) -> Unit {
  let keys = js_keys(to_js(specs))
  for index in 0..<js_array_length(keys) {
    let key : String = from_js(js_array_get(keys, index))
    let held = js_get(to_js(specs), key)
    if js_is_number(held) {
      let held_id : Int32 = from_js(held)
      if held_id == id {
        js_delete(specs, key)
      }
    }
  }
}

///|
// what a release came to, with the finding that names the entity that keeps
// the resource when one does: the id is positional, so there is no config for
// the table to quote
fn release_result(
  state : EngineState,
  command : String,
  what : String,
  id : Int32,
  referrer : Int32,
) -> ReleaseResult {
  state.last_message = ""
  let diagnostics = if state.last_code == @core.ERR_BUSY {
    state.last_command = ""
    state.last_config = js_undefined()
    state.last_message = "\{what} \{id} is still used by entity \{referrer}: delete that entity, or point it at another \{what}, first"
    js_array_from([
      finding_object(Finding::{
        code: "AF302",
        severity: "error",
        command,
        param: "id",
        message: state.last_message,
      }),
    ])
  } else {
    diagnostics_for(state, state.last_code)
  }
  state.last_diagnostics = diagnostics
  if state.last_code < 0 {
    note_failure(state, command)
    if state.tx_error == 0 {
      state.tx_error = state.last_code
      state.tx_message = state.last_message
    }
  }
  ReleaseResult::{ code: state.last_code, diagnostics, }
}

///|
fn register_release(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "releaseMesh",
    to_js(fn(id_raw : JsValue) -> ReleaseResult {
      let id = js_whole(id_raw)
      note_config(state, "releaseMesh", js_undefined())
      state.last_code = if id == outside_every_range {
        @core.ERR_INVALID_VALUE
      } else {
        wasm_mesh_release(state.exports, id)
      }
      let mut referrer = 0
      if state.last_code == @core.ERR_BUSY {
        referrer = wasm_mesh_referrer(state.exports, id)
      }
      if state.last_code == 0 {
        // the host's copy goes with the store's, and a revision that rolls
        // back has to be told it released something
        host_mesh_forget(state, id)
        state.manifest_revision = -1
        if state.staged_host_meshes is Some(_) {
          state.staged_release = true
        }
      }
      let result = release_result(state, "releaseMesh", "mesh", id, referrer)
      sync_last_code(api, state)
      result
    }),
  )
  js_set(
    api,
    "releaseTexture",
    to_js(fn(id_raw : JsValue) -> ReleaseResult {
      let id = js_whole(id_raw)
      note_config(state, "releaseTexture", js_undefined())
      state.last_code = if id == outside_every_range {
        @core.ERR_INVALID_VALUE
      } else {
        wasm_texture_release(state.exports, id)
      }
      let mut referrer = 0
      if state.last_code == @core.ERR_BUSY {
        referrer = wasm_texture_referrer(state.exports, id)
      }
      if state.last_code == 0 {
        host_texture_forget(state, id)
        state.manifest_revision = -1
        if state.staged_host_meshes is Some(_) {
          state.staged_release = true
        }
      }
      let result = release_result(
        state, "releaseTexture", "texture", id, referrer,
      )
      sync_last_code(api, state)
      result
    }),
  )
}
