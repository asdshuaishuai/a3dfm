///|
const MAX_BATCH_OPS : Int32 = 512

///|
let batch_methods : Array[String] = [
  "absorption", "aoTexture", "bakeMesh", "buildMesh", "camera", "cameraFocal", "celestial",
  "clearCelestial", "clearEmitter", "clearLamp", "clearScatter", "clearSkin", "clearSpaceTime",
  "anchor", "clearTrack", "collider", "color", "delete", "emissiveTexture", "emitter",
  "environment", "heightScale", "heightTexture", "ior", "label", "lamp", "light",
  "lineWidth", "lightRamp", "material", "metallicTexture", "move", "normalTexture",
  "opacity", "opacityMode", "outline", "paint", "bakeTexture", "parent", "releaseMesh",
  "releaseTexture", "rotate", "roughnessTexture", "scale", "scatter", "shell", "skin",
  "spaceTime", "spawn", "spawnMesh", "specular", "texture", "track", "transmission",
  "uploadMesh", "uploadProceduralTexture", "uploadTexture", "uvTransform", "vertexColours",
  "worldBudget", "assetBudget", "skeleton", "bind", "subdivide", "strand", "drape",
]

///|
fn batch_unknown(candidate : String) -> String {
  if candidate == "reset" {
    "reset is what applyScene does first; a batch cannot reset on its own"
  } else if candidate == "frameSize" ||
    candidate == "updateMesh" ||
    candidate == "sculpt" ||
    candidate == "unwrap" {
    "\{candidate} changes runtime state that a rolled-back batch would leave behind, so it is not a scene command"
  } else {
    "method \{candidate} is not a scene command\{suggest(candidate, batch_methods)}"
  }
}

///|
fn batch_finding(
  code : String,
  severity : String,
  command : String,
  param : String,
  op : Int32,
  message : String,
) -> JsObject {
  let object = finding_object(Finding::{
    code,
    severity,
    command,
    param,
    message,
  })
  js_set(object, "op", to_js(op))
  object
}

///|
fn batch_check(
  name : String,
  ops : JsValue,
  findings : Array[JsObject],
) -> Result[Int32, (Int32, String)] {
  let malformed = "ops must be an array of { method, args }"
  if js_is_undefined(ops) || js_is_null(ops) || !js_is_array(ops) {
    findings.push(batch_finding("AF202", "error", name, "ops", -1, malformed))
    return Err((@core.ERR_INVALID_VALUE, malformed))
  }
  let count = js_array_length(ops)
  let oversized = "a batch carries at most \{MAX_BATCH_OPS} ops; got \{count}"
  if count > MAX_BATCH_OPS {
    findings.push(batch_finding("AF301", "error", name, "ops", -1, oversized))
    return Err((@core.ERR_CAPACITY, oversized))
  }
  let mut code = 0
  let mut message = ""
  for index in 0..<count {
    let op = js_array_get(ops, index)
    if js_is_undefined(op) ||
      js_is_null(op) ||
      js_is_array(op) ||
      js_is_string(op) ||
      js_is_number(op) ||
      js_is_bool(op) {
      let text = "op \{index} must be an object { method, args }"
      findings.push(batch_finding("AF102", "error", name, "ops", index, text))
      if code == 0 {
        code = @core.ERR_MALFORMED
        message = text
      }
      continue
    }
    let keys = js_keys(op)
    for key_index in 0..<js_array_length(keys) {
      let key : String = from_js(js_array_get(keys, key_index))
      if key == "method" || key == "args" {
        continue
      }
      findings.push(
        batch_finding(
          "AF201",
          "warning",
          name,
          key,
          index,
          "op \{index}: unknown key \{key}; it is ignored\{suggest(key, ["args", "method"])}",
        ),
      )
    }
    let raw = js_get(op, "method")
    if !js_is_string(raw) {
      let text = "op \{index} needs a method name"
      findings.push(
        batch_finding("AF102", "error", name, "method", index, text),
      )
      if code == 0 {
        code = @core.ERR_MALFORMED
        message = text
      }
      continue
    }
    let called : String = from_js(raw)
    if !batch_methods.contains(called) {
      let text = "op \{index}: \{batch_unknown(called)}"
      findings.push(
        batch_finding("AF101", "error", name, "method", index, text),
      )
      if code == 0 {
        code = @core.ERR_UNKNOWN_COMMAND
        message = text
      }
      continue
    }
    let args = js_get(op, "args")
    if !(js_is_undefined(args) || js_is_null(args)) && !js_is_array(args) {
      let text = "op \{index}: args must be an array, even for one argument"
      findings.push(batch_finding("AF102", "error", name, "args", index, text))
      if code == 0 {
        code = @core.ERR_MALFORMED
        message = text
      }
    }
  }
  if code == 0 {
    Ok(count)
  } else {
    Err((code, message))
  }
}

///|
fn batch_collect(diagnostics : JsArray, result : JsValue, op : Int32) -> Unit {
  let found = js_get(result, "diagnostics")
  if js_is_array(found) {
    for index in 0..<js_array_length(found) {
      let finding : JsObject = from_js(js_array_get(found, index))
      js_set(finding, "op", to_js(op))
      js_array_push(diagnostics, to_js(finding))
    }
  }
}

///|
fn batch_merge(first : Array[JsObject], second : JsArray) -> JsArray {
  let merged = js_array_new()
  for finding in first {
    js_array_push(merged, to_js(finding))
  }
  for index in 0..<js_array_length(to_js(second)) {
    js_array_push(merged, js_array_get(to_js(second), index))
  }
  merged
}

///|
fn batch_rejected(
  api : JsObject,
  state : EngineState,
  code : Int32,
  message : String,
  declared : Int32,
  findings : Array[JsObject],
) -> SceneBatch {
  let command = state.last_command
  state.last_code = code
  let observation = observe_state(state, true)
  let own = diagnostics_for(state, 0)
  let merged = batch_merge(findings, own)
  state.last_diagnostics = merged
  note_failure(state, command)
  state.failed_message = message
  sync_last_code(api, state)
  SceneBatch::{
    code,
    ops: declared,
    failedOp: -1,
    failedMethod: "",
    joined: false,
    created: js_array_new(),
    canonical: js_null(),
    error: error_message(code),
    diagnostics: merged,
    state: Observation::{
      ..observation,
      lastError: code,
      error: error_message(code),
    },
  }
}

///|
priv struct BatchRun {
  mut failed : Int32
  mut called : String
  mut code : Int32
  mut threw : Bool
  mut error : JsValue
  mut result : JsValue
}

///|
// what an op made: the entity a spawn added or the resource a build or upload returned
fn batch_created(
  created : JsArray,
  result : JsValue,
  op : Int32,
  called : String,
) -> Unit {
  let raw = if called == "spawn" || called == "spawnMesh" {
    js_get(result, "lastSpawned")
  } else {
    js_get(result, "id")
  }
  if js_is_number(raw) {
    let entry = js_object_new()
    js_set(entry, "op", to_js(op))
    js_set(entry, "method", to_js(called))
    js_set(entry, "id", raw)
    js_array_push(created, to_js(entry))
  }
}

///|
fn batch_call(
  api : JsObject,
  state : EngineState,
  run : BatchRun,
  diagnostics : JsArray,
  created : JsArray,
  index : Int32,
  called : String,
  args : JsArray,
) -> Unit {
  run.threw = false
  js_try(
    to_js(fn() -> JsValue {
      let result = js_apply(js_get(to_js(api), called), to_js(api), args)
      run.result = result
      batch_collect(diagnostics, result, index)
      js_undefined()
    }),
    fn(_value : JsValue) -> Unit { run.threw = false },
    fn(error : JsValue) -> Unit {
      run.threw = true
      run.error = error
    },
  )
  if run.threw {
    let raw = js_get(run.error, "message")
    let message = if js_is_string(raw) {
      from_js(raw)
    } else {
      "a value was thrown"
    }
    run.failed = index
    run.called = called
    run.code = @core.ERR_MALFORMED
    js_array_push(
      diagnostics,
      to_js(
        batch_finding(
          "AF102",
          "error",
          called,
          "",
          index,
          "the call threw: \{message}",
        ),
      ),
    )
  } else if state.last_code < 0 {
    run.failed = index
    run.called = called
    run.code = state.last_code
  } else {
    batch_created(created, run.result, index, called)
  }
}

///|
fn run_scene_batch(
  api : JsObject,
  state : EngineState,
  name : String,
  value : JsValue,
  reset~ : Bool,
) -> Result[SceneBatch, String] {
  note_config(state, name, value)
  let config = config_object(value)
  let findings : Array[JsObject] = []
  let ops = js_get(to_js(config), "ops")
  let declared = if js_is_array(ops) { js_array_length(ops) } else { 0 }
  let count = match batch_check(name, ops, findings) {
    Ok(count) => count
    Err((code, message)) =>
      return Ok(batch_rejected(api, state, code, message, declared, findings))
  }
  let begin = wasm_begin_revision(state.exports)
  state.last_code = begin
  sync_last_code(api, state)
  // transact owns its revision: its callback reports a failure by throwing
  if begin != 0 && state.tx_open {
    return Err("revision already active")
  }
  let joined = begin != 0
  if !joined {
    stage_revision_state(state)
    state.tx_error = 0
    state.tx_message = ""
  }
  let diagnostics = js_array_new()
  for finding in findings {
    js_array_push(diagnostics, to_js(finding))
  }
  let created = js_array_new()
  let run = BatchRun::{
    failed: -1,
    called: "",
    code: 0,
    threw: false,
    error: js_undefined(),
    result: js_undefined(),
  }
  if reset {
    let seed = js_int_or(js_get(to_js(config), "seed"), 1)
    if seed == outside_every_range {
      run.failed = 0
      run.called = "reset"
      run.code = @core.ERR_INVALID_VALUE
      js_array_push(
        diagnostics,
        to_js(
          batch_finding(
            "AF202", "error", name, "seed", -1, "seed must be an integer",
          ),
        ),
      )
    } else {
      batch_call(
        api,
        state,
        run,
        diagnostics,
        created,
        0,
        "reset",
        js_array_from([to_js(seed)]),
      )
    }
  }
  let mut index = 0
  while run.failed < 0 && index < count {
    let op = js_array_get(ops, index)
    let called : String = from_js(js_get(op, "method"))
    let raw_args = js_get(op, "args")
    let args : JsArray = if js_is_undefined(raw_args) || js_is_null(raw_args) {
      js_array_new()
    } else {
      from_js(raw_args)
    }
    batch_call(api, state, run, diagnostics, created, index, called, args)
    index += 1
  }
  if run.failed < 0 {
    if joined {
      state.last_code = 0
    } else {
      state.last_code = wasm_commit_revision(state.exports)
      if state.last_code == 0 {
        commit_revision_state(state)
      }
    }
    state.failed_command = ""
    state.last_diagnostics = diagnostics
    sync_last_code(api, state)
    // the receipt of a committed batch, when it was asked for. The ops were
    // accepted whatever the plan did: a plan the engine could not render in
    // one call keeps its code in the receipt, and its finding joins the batch's
    let asked = js_get(to_js(config), "canonical")
    let canonical = if js_is_bool(asked) && (from_js(asked) : Bool) {
      let digest = canonical_digest_state(state)
      if digest.code < 0 {
        note_config(state, "canonicalDigest", js_undefined())
        let found = diagnostics_for(state, digest.code)
        for index in 0..<js_array_length(to_js(found)) {
          js_array_push(diagnostics, js_array_get(to_js(found), index))
        }
        state.last_diagnostics = diagnostics
      }
      to_js(digest)
    } else {
      js_null()
    }
    return Ok(SceneBatch::{
      code: state.last_code,
      ops: count,
      failedOp: -1,
      failedMethod: "",
      joined,
      created,
      canonical,
      error: error_message(state.last_code),
      diagnostics,
      state: observe_state(state, joined),
    })
  }
  // a joined batch cannot undo its own ops alone, so the revision it joined goes whole
  let _ = wasm_rollback_revision(state.exports)
  rollback_revision_state(state)
  state.last_code = run.code
  state.failed_command = "\{name} op \{run.failed} (\{run.called})"
  state.failed_code = run.code
  state.last_diagnostics = diagnostics
  sync_last_code(api, state)
  Ok(SceneBatch::{
    code: run.code,
    ops: count,
    failedOp: run.failed,
    failedMethod: run.called,
    joined,
    created: js_array_new(),
    canonical: js_null(),
    error: error_message(run.code),
    diagnostics,
    state: observe_state(state, false),
  })
}

///|
fn register_scene_batch(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "applyScene",
    to_js(fn(value : JsValue) -> JsValue {
      match run_scene_batch(api, state, "applyScene", value, reset=true) {
        Ok(batch) => to_js(batch)
        Err(message) => {
          js_throw(js_error(message))
          ignore(js_undefined())
          js_undefined()
        }
      }
    }),
  )
  js_set(
    api,
    "patchScene",
    to_js(fn(value : JsValue) -> JsValue {
      match run_scene_batch(api, state, "patchScene", value, reset=false) {
        Ok(batch) => to_js(batch)
        Err(message) => {
          js_throw(js_error(message))
          ignore(js_undefined())
          js_undefined()
        }
      }
    }),
  )
}
