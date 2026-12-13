///|
pub(all) struct Finding {
  code : String
  severity : String
  command : String
  param : String
  message : String
}

///|
pub fn finding_object(finding : Finding) -> JsObject {
  let object = js_object_new()
  js_set(object, "code", to_js(finding.code))
  js_set(object, "severity", to_js(finding.severity))
  js_set(object, "command", to_js(finding.command))
  js_set(object, "param", to_js(finding.param))
  js_set(object, "message", to_js(finding.message))
  object
}

///|
fn config_value(config : JsValue, key : String) -> JsValue {
  if js_is_undefined(config) ||
    js_is_array(config) ||
    js_is_string(config) ||
    js_is_number(config) {
    js_undefined()
  } else {
    js_get(config, key)
  }
}

///|
pub fn colour_ok(color : Int32) -> Bool {
  color >= 0 && color <= 0xFFFFFF
}

///|
pub fn note_config(state : EngineState, name : String, value : JsValue) -> Unit {
  state.last_command = name
  state.last_config = value
}

///|
fn edit_distance(a : String, b : String) -> Int32 {
  let left = a.to_array()
  let right = b.to_array()
  let width = right.length() + 1
  let mut previous : FixedArray[Int32] = FixedArray::make(width, 0)
  for j in 0..<width {
    previous[j] = j
  }
  for i in 1..<=left.length() {
    let current : FixedArray[Int32] = FixedArray::make(width, 0)
    current[0] = i
    for j in 1..<width {
      let cost = if left[i - 1] == right[j - 1] { 0 } else { 1 }
      let mut best = previous[j] + 1
      if current[j - 1] + 1 < best {
        best = current[j - 1] + 1
      }
      if previous[j - 1] + cost < best {
        best = previous[j - 1] + cost
      }
      current[j] = best
    }
    previous = current
  }
  previous[right.length()]
}

///|
fn closest(word : String, candidates : Array[String]) -> String? {
  let mut best : String? = None
  let mut distance = 3
  for candidate in candidates {
    if candidate == word {
      continue
    }
    let far = edit_distance(word, candidate)
    let limit = if candidate.length() > 4 { 2 } else { 1 }
    if far <= limit && far < distance {
      best = Some(candidate)
      distance = far
    }
  }
  best
}

///|
fn known_param(params : Array[Param], name : String) -> Bool {
  for param in params {
    if param.name == name {
      return true
    }
  }
  false
}

///|
fn param_names(params : Array[Param]) -> Array[String] {
  let names : Array[String] = []
  for param in params {
    names.push(param.name)
  }
  names
}

///|
fn outside(param : Param, number : Float) -> Bool {
  number != number ||
  number < param.low ||
  (param.open_low && number == param.low) ||
  number > param.high ||
  (param.open_high && number == param.high)
}

///|
fn value_violates(param : Param, value : JsValue) -> Bool {
  violates(param, value, false)
}

///|
// A parameter that is not a number is never accepted: NaN anywhere, and a
// string, null or object where a number belongs. Inside a free array (keys,
// seeds, texture ids) only NaN is reported, because the elements may nest.
fn violates(param : Param, value : JsValue, nested : Bool) -> Bool {
  if js_is_undefined(value) {
    return false
  }
  if param.choices.length() > 0 {
    if js_is_string(value) {
      let text : String = from_js(value)
      return !param.choices.contains(text)
    }
    return false
  }
  if js_is_array(value) {
    for index in 0..<js_array_length(value) {
      if violates(param, js_array_get(value, index), true) {
        return true
      }
    }
    return false
  }
  if js_is_number(value) {
    let number : Float = from_js(value)
    // a number outside an Int32, or a fraction where the schema says integer,
    // is what js_whole() refuses as well
    return number != number ||
      !(number >= -2_147_483_648.0F && number < 2_147_483_647.0F) ||
      (param.whole && number != Float::from_int(number.to_int())) ||
      (bounded(param) && outside(param, number))
  }
  !js_is_bool(value) && (bounded(param) || !nested)
}

///|
fn range_finding(command : String, param : Param, value : JsValue) -> Finding {
  Finding::{
    code: "AF202",
    severity: "error",
    command,
    param: param.name,
    message: "\{param.name} must be \{param_rule(param)}; got \{show_value(value)}",
  }
}

///|
pub fn suggest(word : String, choices : Array[String]) -> String {
  let near = closest(word, choices)
  match near {
    Some(found) => "; did you mean \{found}?"
    None => ""
  }
}

///|
fn show_value(value : JsValue) -> String {
  if js_is_string(value) {
    let text : String = from_js(value)
    text
  } else if js_is_number(value) {
    let number : Float = from_js(value)
    show_number(number)
  } else if js_is_array(value) {
    let parts : Array[String] = []
    for number in js_numbers(value) {
      parts.push(show_number(number))
    }
    "[" + parts.join(", ") + "]"
  } else {
    "an unsupported value"
  }
}

///|
fn capacity_rule(state : EngineState, command : String) -> String {
  if command == "track" {
    "all 64 track ids are in use: clear one with clearTrack, or reuse an id"
  } else if command == "lamp" {
    "all 3 lamps are in use: clear one with clearLamp"
  } else if command == "emitter" {
    "the particle budget is full: 256 per emitter and 1024 in total"
  } else if command == "spawn" || command == "spawnMesh" {
    // the entity table is the only thing a spawn can find full
    let capacity = wasm_entity_capacity(state.exports)
    if capacity < @core.MAX_ENTITIES {
      "the entity table is full at \{capacity}: raise it first with worldBudget({ entities: \{capacity + 1} }) or more, up to \{@core.MAX_ENTITIES}"
    } else {
      "the entity table is full at \{@core.MAX_ENTITIES}, the largest budget a world can be given"
    }
  } else {
    "a resource limit is full"
  }
}

///|
// whether what was asked for is a whole count inside the parameter's range:
// only then is the engine's refusal about the slots in use
fn budget_in_range(config : JsValue) -> Bool {
  let value = config_value(config, "entities")
  if !js_is_number(value) {
    return false
  }
  let number : Float = from_js(value)
  number >= 1.0F &&
  number <= Float::from_int(@core.MAX_ENTITIES) &&
  number == Float::from_int(number.to_int())
}

///|
// a budget that is in range but smaller than the slots in use: the slots are
// kept when the table is resized, so the last entity in them decides
fn budget_rule(state : EngineState, config : JsValue) -> String {
  let used = wasm_entity_slots_used(state.exports)
  let shown = if used > 0 {
    "an entity sits in slot \{used - 1}, so"
  } else {
    "nothing is alive, so"
  }
  let smallest = if used > 0 {
    @core.entity_tier(used)
  } else {
    @core.ENTITY_CAPACITY_DEFAULT
  }
  let asked = show_value(config_value(config, "entities"))
  "\{shown} entities \{smallest} is the smallest budget that keeps what is alive; got \{asked}"
}

///|
// An oscillate track in loop mode holds a whole number of cycles, or its value
// jumps at the seam; the core refuses one that does not, with every parameter
// in range, so the pair is named here. The product is the same fixed-point one
// the track is written with.
fn oscillate_loop_misses(config : JsValue) -> Bool {
  let kind = config_value(config, "kind")
  let mode = config_value(config, "mode")
  let frequency = config_value(config, "frequency")
  let length = config_value(config, "length")
  if !js_is_string(kind) ||
    (from_js(kind) : String) != "oscillate" ||
    !js_is_string(mode) ||
    (from_js(mode) : String) != "loop" ||
    !js_is_number(frequency) ||
    !js_is_number(length) {
    return false
  }
  (js_float(config, "frequency") * 65_536.0F).to_int().to_int64() *
  js_int(config, "length").to_int64() %
  (60L * 65_536L) !=
  0L
}

///|
fn oscillate_loop_rule(config : JsValue) -> String {
  let length = js_int(config, "length")
  let frequency = js_float(config, "frequency")
  let hundredths = (Float::from_int(length) * frequency / 60.0F * 100.0F).to_int()
  "an oscillate track in loop mode holds a whole number of cycles, or its value jumps at the seam: length \{length} at frequency \{show_value(config_value(config, "frequency"))} Hz holds \{hundredths / 100}.\{hundredths % 100} cycles, so make length times frequency a multiple of 60"
}

///|
pub fn diagnostics_for(state : EngineState, code : Int32) -> JsArray {
  let command = state.last_command
  let config = state.last_config
  state.last_command = ""
  state.last_config = js_undefined()
  if command == "" {
    return js_array_new()
  }
  let findings : Array[Finding] = []
  let params : Array[Param] = match command_schema(command) {
    Some(entry) => entry.params
    None => []
  }
  let names = param_names(params)
  if !js_is_undefined(config) &&
    !js_is_array(config) &&
    !js_is_string(config) &&
    !js_is_number(config) {
    let keys = js_keys(config)
    for index in 0..<js_array_length(keys) {
      let name : String = from_js(js_array_get(keys, index))
      if known_param(params, name) {
        continue
      }
      let hint = suggest(name, names)
      findings.push(Finding::{
        code: "AF201",
        severity: "warning",
        command,
        param: name,
        message: "unknown key \{name}; it is ignored\{hint}",
      })
    }
  }
  if code == @core.ERR_INVALID_VALUE {
    let mut explained = false
    for param in params {
      // the parts of a bind are a list of names, not a number: said below
      if command == "bind" && param.name == "parts" {
        continue
      }
      let kind : String = if js_is_undefined(config) {
        ""
      } else {
        from_js(config_value(config, "kind"))
      }
      if param.needed &&
        js_is_undefined(config_value(config, param.name)) &&
        (param.when_kind == "" || param.when_kind == kind) {
        explained = true
        findings.push(Finding::{
          code: "AF202",
          severity: "error",
          command,
          param: param.name,
          message: "\{param.name} is missing: it must be \{param_rule(param)}",
        })
        continue
      }
      let value = config_value(config, param.name)
      if value_violates(param, value) {
        explained = true
        findings.push(range_finding(command, param, value))
      }
    }
    if !explained && command == "bind" {
      let parts = config_value(config, "parts")
      if !js_is_undefined(parts) && !js_is_null(parts) && !js_is_array(parts) {
        explained = true
        findings.push(Finding::{
          code: "AF202",
          severity: "error",
          command,
          param: "parts",
          message: "parts must be a list of the bone part classes (\{bone_parts().join(", ")}) or left out; got \{show_value(parts)}",
        })
      } else if js_is_array(parts) {
        for index in 0..<js_array_length(parts) {
          let part = js_array_get(parts, index)
          if js_is_string(part) && bone_parts().contains(from_js(part)) {
            continue
          }
          explained = true
          let hint = if js_is_string(part) {
            suggest(from_js(part), bone_parts())
          } else {
            ""
          }
          findings.push(Finding::{
            code: "AF202",
            severity: "error",
            command,
            param: "parts",
            message: "every entry of parts is one of \{bone_parts().join(", ")}; got \{show_value(part)}\{hint}",
          })
          break
        }
      }
    }
    if !explained && command == "track" && oscillate_loop_misses(config) {
      explained = true
      findings.push(Finding::{
        code: "AF202",
        severity: "error",
        command,
        param: "frequency",
        message: oscillate_loop_rule(config),
      })
    }
    if !explained && command == "worldBudget" && budget_in_range(config) {
      explained = true
      findings.push(Finding::{
        code: "AF202",
        severity: "error",
        command,
        param: "entities",
        message: budget_rule(state, config),
      })
    }
    if !explained {
      let rules : Array[String] = []
      for param in params {
        if bounded(param) {
          rules.push("\{param.name}: \{param_rule(param)}")
        }
      }
      let rule = match command_schema(command) {
        Some(entry) => entry.rule
        None => ""
      }
      // a positional command has no keys to list and may have no rule either
      let accepted = if rules.length() > 0 {
        " Accepted: \{rules.join("; ")}"
      } else {
        ""
      }
      let spoken = if rule == "" { "" } else { " \{rule}." }
      findings.push(Finding::{
        code: "AF200",
        severity: "error",
        command,
        param: "",
        message: "a value is outside what \{command} accepts.\{spoken}\{accepted}",
      })
    }
  } else if code == @core.ERR_UNKNOWN_COMMAND {
    let mut explained = false
    for param in params {
      let value = config_value(config, param.name)
      if !value_violates(param, value) {
        continue
      }
      if param.choices.length() > 0 {
        explained = true
        let shown = show_value(value)
        let hint = suggest(shown, param.choices)
        findings.push(Finding::{
          code: "AF101",
          severity: "error",
          command,
          param: param.name,
          message: "\{param.name} must be one of \{param.choices.join(", ")}; got \{shown}\{hint}",
        })
      } else {
        findings.push(Finding::{
          code: "AF202",
          severity: "error",
          command,
          param: param.name,
          message: "\{param.name} must be \{param_rule(param)}; got \{show_value(value)}",
        })
      }
    }
    if !explained {
      findings.push(Finding::{
        code: "AF101",
        severity: "error",
        command,
        param: "",
        message: "\{command} does not know that command, kind or property",
      })
    }
  } else if code == @core.ERR_NOT_FOUND {
    let mut target = ""
    let mut named = false
    for param in params {
      // an integer given as a fraction or as something else is the parameter at
      // fault, not a missing id: name it instead of the id that was looked up
      let value = config_value(config, param.name)
      if param.whole && value_violates(param, value) {
        named = true
        findings.push(range_finding(command, param, value))
        continue
      }
      if param.name == "target" || param.name == "id" || param.name == "meshId" {
        // an id given positionally (material, opacity, bakeMesh) is not in the config
        if !js_is_undefined(value) {
          target = "\{param.name} \{show_value(value)}: "
        }
      }
    }
    if !named {
      findings.push(Finding::{
        code: "AF204",
        severity: "error",
        command,
        param: "",
        message: "there is no entity or resource with that id (\{target}ids come from lastSpawned, buildMesh or reset)",
      })
    }
  } else if code == @core.ERR_CAPACITY {
    findings.push(Finding::{
      code: "AF301",
      severity: "error",
      command,
      param: "",
      message: capacity_rule(state, command),
    })
  } else if code == @core.ERR_BUSY {
    findings.push(Finding::{
      code: "AF302",
      severity: "error",
      command,
      param: "target",
      message: "the entity is still referenced: clear its track, emitter, collider, lamp, scatter field, space-time structure or celestial matter first",
    })
  } else if code == @core.ERR_MALFORMED {
    findings.push(Finding::{
      code: "AF102",
      severity: "error",
      command,
      param: "",
      message: "the command could not be decoded",
    })
  } else if code == @core.ERR_CAMERA {
    findings.push(Finding::{
      code: "AF203",
      severity: "error",
      command,
      param: "",
      message: "the camera position and target must differ, and both lie within -1073741824..1073741824 (2^30 units)",
    })
  } else if code == @core.ERR_SIM_BUDGET {
    findings.push(Finding::{
      code: "AF206",
      severity: "error",
      command,
      param: "tick",
      message: "simulation requires more steps than the single-call budget (\{@core.MAX_SIM_STEPS_PER_CALL}); call warmSimulation in chunks first",
    })
  }
  let objects : Array[JsObject] = []
  for finding in findings {
    if finding.severity == "error" && state.last_message == "" {
      state.last_message = finding.message
    }
    objects.push(finding_object(finding))
  }
  js_array_from(objects)
}

///|
pub fn diagnostics_schema() -> JsArray {
  let rows : Array[JsObject] = []
  let codes = [
    ("AF101", "error", "unknown command, kind or property"),
    ("AF102", "error", "malformed command"),
    ("AF200", "error", "a value is outside what the command accepts"),
    ("AF201", "warning", "unknown key in a config object; it is ignored"),
    ("AF202", "error", "a parameter is outside its range or enum"),
    (
      "AF203", "error", "camera position and target coincide or leave the world (2^30 units to every side)",
    ),
    ("AF204", "error", "no entity or resource with that id"),
    (
      "AF205", "error", "external mesh feed digest diverged from the recorded replay envelope",
    ),
    (
      "AF206", "error", "simulation jump exceeds the single-call step budget; warmSimulation first",
    ),
    (
      "AF301", "error", "a resource limit is full (the entity table says how to raise it)",
    ),
    (
      "AF302", "error", "the entity is still referenced by a track, emitter, collider, lamp, scatter field or black hole, or a mesh or texture is still used by an entity",
    ),
    ("AF311", "error", "the scene has nothing to draw"),
    ("AF312", "warning", "the camera sits inside an entity"),
    ("AF313", "warning", "an entity is outside the camera frustum"),
    ("AF314", "error", "nothing is in view"),
    ("AF315", "warning", "the scene covers too little of the frame"),
    ("AF316", "warning", "the camera is too close to what it is looking at"),
    (
      "AF317", "warning", "the carrier of a space-time structure is drawn as a body: hide it with opacityMode hidden unless it is one",
    ),
    (
      "AF318", "warning", "a mesh is over the declared asset budget: release it or declare a larger assetBudget",
    ),
  ]
  for row in codes {
    let object = js_object_new()
    js_set(object, "code", to_js(row.0))
    js_set(object, "severity", to_js(row.1))
    js_set(object, "meaning", to_js(row.2))
    rows.push(object)
  }
  js_array_from(rows)
}
