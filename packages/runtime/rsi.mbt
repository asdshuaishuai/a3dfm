///|
// Controlled improvement (design doc §11) as an engine mechanism, so a page, a
// script and the agent tools run the same loop. A spec names the metrics, the
// hard constraints, the allowed mutations, the acceptance policy and the
// budget, and none of it changes during the run. Every candidate is evaluated
// on a staged revision: an accepted one is committed as a new revision, a
// rejected one is rolled back and never reaches the published world. The
// metrics read structure only (the authored entities, the evaluated plan,
// picking, lint and the physics report), never a pixel, so a run needs no
// renderer and is the same everywhere.
const RSI_BASE : Int32 = 100_000

///|
const RSI_MAX_CANDIDATES : Int32 = 512

///|
const RSI_MAX_METRICS : Int32 = 16

///|
const RSI_MAX_MUTATIONS : Int32 = 64

///|
const RSI_MAX_STEPS : Int32 = 32

///|
// the largest term a metric contributes, in thousandths, so sixteen of them
// with the widest weight still fit an Int32
const RSI_MAX_TERM : Int32 = 1_000_000

///|
const RSI_TURN : Float = 6.2831853F

///|
const RSI_HALF_TURN : Float = 3.1415927F

///|
let rsi_kinds : Array[String] = [
  "distance", "field", "picking", "lint", "coverage", "physics", "clearance",
]

///|
let rsi_points : Array[String] = ["target", "camera", "cameraTarget", "light"]

///|
let rsi_entity_fields : Array[String] = [
  "scaleAverage", "scaleX", "scaleY", "scaleZ", "rotationX", "rotationY", "rotationZ",
  "metallic", "roughness", "emissive", "pattern", "patternScale", "clearcoat", "opacity",
  "transmission",
]

///|
let rsi_environment_fields : Array[String] = ["exposure", "ambientIntensity"]

///|
let rsi_all_fields : Array[String] = [
  "scaleAverage", "scaleX", "scaleY", "scaleZ", "rotationX", "rotationY", "rotationZ",
  "metallic", "roughness", "emissive", "pattern", "patternScale", "clearcoat", "opacity",
  "transmission", "exposure", "ambientIntensity",
]

///|
// what a sweep can move: one scalar that has a setter of its own
let rsi_scalar_fields : Array[String] = [
  "scaleAverage", "rotationY", "roughness", "metallic", "clearcoat", "emissive",
  "patternScale", "exposure", "ambientIntensity",
]

///|
let rsi_jitter_fields : Array[String] = [
  "position", "scaleAverage", "rotationY", "roughness", "metallic", "clearcoat",
  "emissive", "patternScale", "exposure", "ambientIntensity",
]

///|
let rsi_operator_names : Array[String] = [
  "cameraFocus", "move", "scale", "rotate", "material", "light", "environment", "sweep",
  "jitter", "set",
]

///|
let rsi_hard_names : Array[String] = ["lint", "inView", "physics", "targetHit"]

///|
priv struct RsiMetric {
  name : String
  kind : String
  weight : Int32
  goal : Int32
  from : String
  to : String
  from_at : Vec3F
  to_at : Vec3F
  offset : Vec3F
  field : String
  of_environment : Bool
  value : Float
  columns : Int32
  rows : Int32
  miss : Float
  off_target : Float
  centre : Float
  minimum : Float
}

///|
priv struct RsiMutation {
  op : String
  rate : Float
  to : String
  to_at : Vec3F
  full : Bool
  offset : Vec3F
  values : Array[(String, Float)]
  field : String
  of_environment : Bool
  first : Float
  last : Float
  steps : Int32
  ops : JsArray
  amount : Float
}

///|
priv struct RsiSpec {
  target : Int32
  needs_target : Bool
  tick : Int32
  seed : Int32
  metrics : Array[RsiMetric]
  hard : Array[String]
  mutations : Array[RsiMutation]
  schedule : Array[(Int32, Int32)]
  rounds : Int32
  candidates : Int32
  ms : Int32
  policy : String
  tolerance : Int32
  slack : Int32
  threshold : Int32
  has_threshold : Bool
}

///|
// the first refusal of a spec, with the warnings found on the way
priv struct RsiParse {
  mut code : Int32
  mut message : String
  findings : Array[JsObject]
}

///|
// what one evaluation reads of the candidate: its authored entities and
// hashes, and the camera, light and environment of its plan
priv struct RsiScene {
  entities : JsArray
  state_hash : String
  plan_hash : String
  selected : Int32
  camera : Vec3F
  camera_target : Vec3F
  width : Int32
  height : Int32
  light : Vec3F
  light_color : Int32
  ambient_color : Int32
  environment : JsObject
}

///|
// the numbers that are not a plain difference: lint, physics and the probes
priv struct RsiFrame {
  mut lint_errors : Int32
  mut out_of_view : Int32
  mut coverage : Float
  mut physics : Int32
  mut misses : Int32
  mut off_target : Int32
  mut centre_off : Bool
}

///|
priv struct RsiValue {
  name : String
  value : Float
  term : Int32
  goal : Int32
}

///|
priv struct RsiScore {
  score : Int32
  values : Array[RsiValue]
  state_hash : String
  plan_hash : String
}

///|
priv struct RsiScored {
  score : RsiScore
  violation : String
}

///|
// one candidate's verdict: accepted, or why not
priv struct RsiTry {
  mut accepted : Bool
  mut rejected : String
  mut code : Int32
  mut message : String
  mut score : RsiScore?
}

///|
// what a candidate came to before the verdict: refused by the engine, or
// evaluated
priv struct RsiAttempt {
  mut refused : Bool
  mut code : Int32
  mut message : String
  mut scored : RsiScored?
}

///|
// what a run finds in the bridge's bookkeeping and puts back: its own outcome
// is the result, not the last op it tried
priv struct RsiKept {
  tx_error : Int32
  tx_message : String
  failed_command : String
  failed_message : String
  failed_code : Int32
  tick : Int32
  selection : Int32
}

///|
// a candidate that an op threw on is refused like one the engine rejected
priv struct RsiRun {
  mut threw : Bool
  mut error : JsValue
}

///|
fn rsi_add(a : Vec3F, b : Vec3F) -> Vec3F {
  Vec3F::{ x: a.x + b.x, y: a.y + b.y, z: a.z + b.z, }
}

///|
fn rsi_sub(a : Vec3F, b : Vec3F) -> Vec3F {
  Vec3F::{ x: a.x - b.x, y: a.y - b.y, z: a.z - b.z, }
}

///|
fn rsi_scaled(a : Vec3F, factor : Float) -> Vec3F {
  Vec3F::{ x: a.x * factor, y: a.y * factor, z: a.z * factor, }
}

///|
fn rsi_length(value : Vec3F) -> Float {
  (value.x * value.x + value.y * value.y + value.z * value.z).sqrt()
}

///|
// the radius of the sphere that holds a built-in shape of this scale: they are
// two units wide, so the half-size is the scale
fn rsi_reach(scale : Vec3F) -> Float {
  let mut reach = rsi_absolute(scale.x)
  if rsi_absolute(scale.y) > reach {
    reach = rsi_absolute(scale.y)
  }
  if rsi_absolute(scale.z) > reach {
    reach = rsi_absolute(scale.z)
  }
  reach
}

///|
fn rsi_absolute(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn rsi_toward(from : Vec3F, to : Vec3F, rate : Float) -> Vec3F {
  rsi_add(from, rsi_scaled(rsi_sub(to, from), rate))
}

///|
fn rsi_toward_number(from : Float, to : Float, rate : Float) -> Float {
  from + (to - from) * rate
}

///|
// an angle difference folded into half a turn, so a rotation steps the short way
fn rsi_wrap(angle : Float) -> Float {
  let turns = @math.floor(
    (angle + RSI_HALF_TURN).to_double() / RSI_TURN.to_double(),
  )
  angle - RSI_TURN * Float::from_double(turns)
}

///|
// a metric in thousandths of its unit: integers compare and repeat exactly
fn rsi_term(value : Float) -> Int32 {
  if value != value {
    return RSI_MAX_TERM
  }
  let term = @math.round((value * 1000.0F).to_double()).to_int()
  if term > RSI_MAX_TERM {
    RSI_MAX_TERM
  } else if term < 0 {
    0
  } else {
    term
  }
}

///|
fn rsi_show(value : JsValue) -> String {
  if js_is_undefined(value) {
    "undefined"
  } else if js_is_null(value) {
    "null"
  } else if js_is_string(value) {
    let text : String = from_js(value)
    text
  } else if js_is_number(value) {
    let number : Float = from_js(value)
    "\{number}"
  } else if js_is_array(value) {
    let parts : Array[String] = []
    for index in 0..<js_array_length(value) {
      parts.push(rsi_show(js_array_get(value, index)))
    }
    "[" + parts.join(", ") + "]"
  } else if js_is_bool(value) {
    "a boolean"
  } else {
    "an object"
  }
}

///|
fn rsi_is_object(value : JsValue) -> Bool {
  !(js_is_undefined(value) ||
  js_is_null(value) ||
  js_is_array(value) ||
  js_is_string(value) ||
  js_is_number(value) ||
  js_is_bool(value))
}

///|
fn rsi_number_at(object : JsValue, key : String) -> Float {
  let raw = js_get(object, key)
  if js_is_number(raw) {
    let number : Float = from_js(raw)
    number
  } else {
    0.0F
  }
}

///|
fn rsi_af_code(code : Int32) -> String {
  if code == @core.ERR_UNKNOWN_COMMAND {
    "AF101"
  } else if code == @core.ERR_MALFORMED {
    "AF102"
  } else if code == @core.ERR_CAPACITY {
    "AF301"
  } else if code == @core.ERR_NOT_FOUND {
    "AF204"
  } else if code == @core.ERR_BUSY {
    "AF302"
  } else {
    "AF202"
  }
}

///|
fn rsi_finding(
  code : String,
  severity : String,
  param : String,
  message : String,
) -> JsObject {
  finding_object(Finding::{ code, severity, command: "rsi", param, message, })
}

///|
// the first refusal is kept and the parse goes on with the default, so one
// spec reports every mistake it has
fn rsi_reject(
  parse : RsiParse,
  code : Int32,
  param : String,
  message : String,
) -> Unit {
  if parse.code == 0 {
    parse.code = code
    parse.message = message
    parse.findings.push(rsi_finding(rsi_af_code(code), "error", param, message))
  }
}

///|
fn rsi_unknown(
  parse : RsiParse,
  object : JsValue,
  known : Array[String],
  place : String,
) -> Unit {
  if !rsi_is_object(object) {
    return
  }
  let keys = js_keys(object)
  for index in 0..<js_array_length(keys) {
    let key : String = from_js(js_array_get(keys, index))
    if known.contains(key) {
      continue
    }
    parse.findings.push(
      rsi_finding(
        "AF201",
        "warning",
        key,
        "\{place}: unknown key \{key}; it is ignored\{suggest(key, known)}",
      ),
    )
  }
}

///|
fn rsi_number(
  parse : RsiParse,
  object : JsValue,
  key : String,
  default : Float,
  place : String,
) -> Float {
  let raw = rsi_member(object, key)
  if js_is_undefined(raw) {
    return default
  }
  if !js_is_number(raw) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      key,
      "\{place}: \{key} must be a number; got \{rsi_show(raw)}",
    )
    return default
  }
  let number : Float = from_js(raw)
  if number != number {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      key,
      "\{place}: \{key} must be a number; got NaN",
    )
    return default
  }
  number
}

///|
fn rsi_whole(
  parse : RsiParse,
  object : JsValue,
  key : String,
  default : Int32,
  low : Int32,
  high : Int32,
  place : String,
) -> Int32 {
  let raw = rsi_member(object, key)
  if js_is_undefined(raw) {
    return default
  }
  let whole = js_whole(raw)
  if !js_is_number(raw) ||
    whole == outside_every_range ||
    whole < low ||
    whole > high {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      key,
      "\{place}: \{key} must be an integer from \{low} to \{high}; got \{rsi_show(raw)}",
    )
    return default
  }
  whole
}

///|
fn rsi_named(
  parse : RsiParse,
  raw : JsValue,
  key : String,
  default : String,
  choices : Array[String],
  place : String,
) -> String {
  if js_is_undefined(raw) {
    return default
  }
  if js_is_string(raw) {
    let text : String = from_js(raw)
    if choices.contains(text) {
      return text
    }
    rsi_reject(
      parse,
      @core.ERR_UNKNOWN_COMMAND,
      key,
      "\{place}: \{key} must be one of \{choices.join(", ")}; got \{text}\{suggest(text, choices)}",
    )
    return default
  }
  rsi_reject(
    parse,
    @core.ERR_INVALID_VALUE,
    key,
    "\{place}: \{key} must be one of \{choices.join(", ")}; got \{rsi_show(raw)}",
  )
  default
}

///|
fn rsi_choice(
  parse : RsiParse,
  object : JsValue,
  key : String,
  default : String,
  choices : Array[String],
  place : String,
) -> String {
  rsi_named(parse, rsi_member(object, key), key, default, choices, place)
}

///|
// a key of a sub-object the spec may leave out altogether
fn rsi_member(object : JsValue, key : String) -> JsValue {
  if js_is_undefined(object) || js_is_null(object) {
    js_undefined()
  } else {
    js_get(object, key)
  }
}

///|
fn rsi_numbers_only(value : JsValue) -> Bool {
  let mut finite = true
  for index in 0..<js_array_length(value) {
    if !js_is_number(js_array_get(value, index)) {
      finite = false
    }
  }
  finite
}

///|
fn rsi_vector(
  parse : RsiParse,
  raw : JsValue,
  key : String,
  place : String,
) -> Vec3F {
  if js_is_array(raw) && js_array_length(raw) == 3 && rsi_numbers_only(raw) {
    return js_vec3(raw)
  }
  rsi_reject(
    parse,
    @core.ERR_INVALID_VALUE,
    key,
    "\{place}: \{key} must be [x, y, z]; got \{rsi_show(raw)}",
  )
  Vec3F::zero()
}

///|
// a point of the spec: a literal [x, y, z], or the name of one of the candidate
fn rsi_point(
  parse : RsiParse,
  object : JsValue,
  key : String,
  default_name : String,
  place : String,
) -> (String, Vec3F) {
  let raw = js_get(object, key)
  if js_is_undefined(raw) {
    return (default_name, Vec3F::zero())
  }
  if js_is_array(raw) {
    return ("literal", rsi_vector(parse, raw, key, place))
  }
  (rsi_named(parse, raw, key, default_name, rsi_points, place), Vec3F::zero())
}

///|
fn rsi_metric_keys(kind : String) -> Array[String] {
  let keys : Array[String] = ["name", "kind", "weight", "goal"]
  if kind == "distance" {
    keys.push("from")
    keys.push("to")
    keys.push("offset")
  } else if kind == "field" {
    keys.push("field")
    keys.push("of")
    keys.push("to")
  } else if kind == "picking" {
    keys.push("columns")
    keys.push("rows")
    keys.push("miss")
    keys.push("offTarget")
    keys.push("centre")
  } else if kind == "coverage" || kind == "clearance" {
    keys.push("min")
  }
  keys
}

///|
fn rsi_metric(parse : RsiParse, raw : JsValue, index : Int32) -> RsiMetric {
  let place = "metrics[\{index}]"
  let metric = RsiMetric::{
    name: "distance",
    kind: "distance",
    weight: 1,
    goal: 0,
    from: "target",
    to: "cameraTarget",
    from_at: Vec3F::zero(),
    to_at: Vec3F::zero(),
    offset: Vec3F::zero(),
    field: "",
    of_environment: false,
    value: 0.0F,
    columns: 3,
    rows: 3,
    miss: 0.01F,
    off_target: 0.025F,
    centre: 1.0F,
    minimum: 0.0F,
  }
  if !rsi_is_object(raw) {
    rsi_reject(
      parse,
      @core.ERR_MALFORMED,
      "metrics",
      "\{place} must be an object",
    )
    return metric
  }
  let kind = rsi_choice(parse, raw, "kind", "distance", rsi_kinds, place)
  rsi_unknown(parse, raw, rsi_metric_keys(kind), place)
  let weight = rsi_whole(parse, raw, "weight", 1, -100, 100, place)
  let goal = rsi_number(parse, raw, "goal", 0.0F, place)
  if goal < 0.0F {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "goal",
      "\{place}: goal is a distance from the objective and cannot be below 0; got \{goal}",
    )
  }
  let field = rsi_choice(
    parse, raw, "field", "roughness", rsi_all_fields, place,
  )
  let of = rsi_choice(
    parse,
    raw,
    "of",
    "target",
    ["target", "environment"],
    place,
  )
  let named = js_is_string(js_get(raw, "name"))
  let name = if named {
    js_string(raw, "name")
  } else if kind == "field" {
    "\{of}.\{field}"
  } else {
    kind
  }
  if named && name == "" {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "name",
      "\{place}: name cannot be empty",
    )
  }
  let mut from = "target"
  let mut to = "cameraTarget"
  let mut from_at = Vec3F::zero()
  let mut to_at = Vec3F::zero()
  let mut offset = Vec3F::zero()
  let mut value = 0.0F
  let mut minimum = 0.0F
  let mut columns = 3
  let mut rows = 3
  let mut miss = 0.01F
  let mut off_target = 0.025F
  let mut centre = 1.0F
  if kind == "distance" {
    let (named_from, literal_from) = rsi_point(
      parse, raw, "from", "target", place,
    )
    let (named_to, literal_to) = rsi_point(
      parse, raw, "to", "cameraTarget", place,
    )
    from = named_from
    to = named_to
    from_at = literal_from
    to_at = literal_to
    let offset_raw = js_get(raw, "offset")
    if !js_is_undefined(offset_raw) {
      offset = rsi_vector(parse, offset_raw, "offset", place)
    }
  } else if kind == "field" {
    if of == "environment" && !rsi_environment_fields.contains(field) {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "field",
        "\{place}: the environment has no field \{field}\{suggest(field, rsi_environment_fields)}",
      )
    }
    if of == "target" && !rsi_entity_fields.contains(field) {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "field",
        "\{place}: an entity has no field \{field}\{suggest(field, rsi_entity_fields)}",
      )
    }
    if js_is_undefined(js_get(raw, "to")) {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "to",
        "\{place}: to is missing: the number the field should reach",
      )
    }
    value = rsi_number(parse, raw, "to", 0.0F, place)
  } else if kind == "picking" {
    columns = rsi_whole(parse, raw, "columns", 3, 1, 9, place)
    rows = rsi_whole(parse, raw, "rows", 3, 1, 9, place)
    miss = rsi_number(parse, raw, "miss", 0.01F, place)
    off_target = rsi_number(parse, raw, "offTarget", 0.025F, place)
    centre = rsi_number(parse, raw, "centre", 1.0F, place)
    if miss < 0.0F || off_target < 0.0F || centre < 0.0F {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "miss",
        "\{place}: miss, offTarget and centre are penalties and cannot be below 0",
      )
    }
  } else if kind == "coverage" {
    minimum = rsi_number(parse, raw, "min", 0.02F, place)
    if minimum < 0.0F || minimum > 1.0F {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "min",
        "\{place}: min is a share of the frame, from 0 to 1; got \{minimum}",
      )
    }
  } else if kind == "clearance" {
    minimum = rsi_number(parse, raw, "min", 0.0F, place)
    if minimum < 0.0F || minimum > 16.0F {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "min",
        "\{place}: min is a gap in world units, from 0 to 16; got \{minimum}",
      )
    }
  }
  RsiMetric::{
    name,
    kind,
    weight,
    goal: rsi_term(goal),
    from,
    to,
    from_at,
    to_at,
    offset,
    field,
    of_environment: of == "environment",
    value,
    columns,
    rows,
    miss,
    off_target,
    centre,
    minimum,
  }
}

///|
fn rsi_mutation(parse : RsiParse, raw : JsValue, index : Int32) -> RsiMutation {
  let place = "mutations[\{index}]"
  let mutation = RsiMutation::{
    op: "set",
    rate: 0.35F,
    to: "",
    to_at: Vec3F::zero(),
    full: false,
    offset: Vec3F::zero(),
    values: [],
    field: "",
    of_environment: false,
    first: 0.0F,
    last: 0.0F,
    steps: 1,
    ops: js_array_new(),
    amount: 0.1F,
  }
  if !rsi_is_object(raw) {
    rsi_reject(
      parse,
      @core.ERR_MALFORMED,
      "mutations",
      "\{place} must be an object",
    )
    return mutation
  }
  rsi_unknown(
    parse,
    raw,
    [
      "op", "rate", "to", "offset", "amount", "field", "of", "from", "steps", "ops",
      "roughness", "metallic", "clearcoat", "emissive", "pattern", "patternScale",
      "exposure", "ambientIntensity", "ambientColor",
    ],
    place,
  )
  if js_is_undefined(js_get(raw, "op")) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "op",
      "\{place}: op is missing: one of \{rsi_operator_names.join(", ")}",
    )
    return mutation
  }
  let op = rsi_choice(parse, raw, "op", "set", rsi_operator_names, place)
  let rate = rsi_number(parse, raw, "rate", 0.35F, place)
  if rate <= 0.0F || rate > 1.0F {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "rate",
      "\{place}: rate is the share of the way a candidate goes, above 0 and at most 1; got \{rate}",
    )
  }
  let offset_raw = js_get(raw, "offset")
  let offset = if js_is_undefined(offset_raw) {
    if op == "light" {
      Vec3F::{ x: -3.0F, y: 6.0F, z: 4.0F, }
    } else {
      Vec3F::zero()
    }
  } else {
    rsi_vector(parse, offset_raw, "offset", place)
  }
  let values : Array[(String, Float)] = []
  if op == "material" {
    for
      key in ["roughness", "metallic", "clearcoat", "emissive", "patternScale"] {
      if js_is_undefined(js_get(raw, key)) {
        continue
      }
      values.push((key, rsi_number(parse, raw, key, 0.0F, place)))
    }
    if !js_is_undefined(js_get(raw, "pattern")) {
      values.push(
        (
          "pattern",
          Float::from_int(rsi_whole(parse, raw, "pattern", 0, 0, 3, place)),
        ),
      )
    }
    if values.length() == 0 {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "roughness",
        "\{place}: a material mutation names the parameters it steps: roughness, metallic, clearcoat, emissive, pattern, patternScale",
      )
    }
  } else if op == "environment" {
    for key in ["exposure", "ambientIntensity"] {
      if js_is_undefined(js_get(raw, key)) {
        continue
      }
      values.push((key, rsi_number(parse, raw, key, 0.0F, place)))
    }
    if !js_is_undefined(js_get(raw, "ambientColor")) {
      values.push(
        (
          "ambientColor",
          Float::from_int(
            rsi_whole(parse, raw, "ambientColor", 0xFFFFFF, 0, 0xFFFFFF, place),
          ),
        ),
      )
    }
    if values.length() == 0 {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "exposure",
        "\{place}: an environment mutation names the parameters it steps: exposure, ambientIntensity, ambientColor",
      )
    }
  }
  let mut to = ""
  let mut to_at = Vec3F::zero()
  if op == "move" || op == "light" {
    let (named, literal) = rsi_point(
      parse,
      raw,
      "to",
      if op == "light" {
        "target"
      } else {
        "cameraTarget"
      },
      place,
    )
    to = named
    to_at = literal
  }
  let to_raw = js_get(raw, "to")
  let mut last = 0.0F
  let mut full = false
  if op == "scale" {
    last = rsi_number(parse, raw, "to", 1.0F, place)
    if last <= 0.0F || last > 16.0F {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "to",
        "\{place}: to is the scale the average reaches, above 0 and at most 16; got \{last}",
      )
    }
  } else if op == "rotate" {
    if js_is_number(to_raw) {
      let number : Float = from_js(to_raw)
      last = number
    } else if js_is_array(to_raw) {
      full = true
      to_at = rsi_vector(parse, to_raw, "to", place)
    }
  } else if op == "sweep" || op == "jitter" {
    last = rsi_number(parse, raw, "to", 1.0F, place)
  }
  let field = rsi_choice(
    parse,
    raw,
    "field",
    if op == "jitter" {
      "position"
    } else {
      "roughness"
    },
    if op == "jitter" {
      rsi_jitter_fields
    } else {
      rsi_scalar_fields
    },
    place,
  )
  let of = rsi_choice(
    parse,
    raw,
    "of",
    "target",
    ["target", "environment"],
    place,
  )
  let first = rsi_number(parse, raw, "from", 0.0F, place)
  let mut steps = 1
  if op == "sweep" || op == "jitter" {
    steps = rsi_whole(
      parse,
      raw,
      "steps",
      if op == "sweep" {
        2
      } else {
        1
      },
      if op == "sweep" {
        2
      } else {
        1
      },
      RSI_MAX_STEPS,
      place,
    )
    if of == "environment" && !rsi_environment_fields.contains(field) {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "field",
        "\{place}: the environment has no field \{field}\{suggest(field, rsi_environment_fields)}",
      )
    }
    if of == "target" && rsi_environment_fields.contains(field) {
      rsi_reject(
        parse,
        @core.ERR_INVALID_VALUE,
        "field",
        "\{place}: an entity has no field \{field}\{suggest(field, rsi_entity_fields)}",
      )
    }
  }
  let amount = rsi_number(parse, raw, "amount", 0.1F, place)
  if op == "jitter" && (amount <= 0.0F || amount > 16.0F) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "amount",
      "\{place}: amount is the largest offset of a jitter, above 0 and at most 16; got \{amount}",
    )
  }
  let ops = js_array_new()
  if op == "set" {
    let raw_ops = js_get(raw, "ops")
    let before = parse.findings.length()
    match batch_check("rsi", raw_ops, parse.findings) {
      Ok(_) => ()
      Err((code, message)) =>
        rsi_reject(parse, code, "ops", "\{place}.ops: \{message}")
    }
    for at in before..<parse.findings.length() {
      js_set(parse.findings[at], "param", to_js("mutations[\{index}].ops"))
    }
    if js_is_array(raw_ops) {
      for at in 0..<js_array_length(raw_ops) {
        js_array_push(ops, js_array_get(raw_ops, at))
      }
    }
  }
  RsiMutation::{
    op,
    rate,
    to,
    to_at,
    full,
    offset,
    values,
    field,
    of_environment: of == "environment",
    first,
    last,
    steps,
    ops,
    amount,
  }
}

///|
fn rsi_spec(parse : RsiParse, config : JsObject) -> RsiSpec {
  let object = to_js(config)
  rsi_unknown(
    parse,
    object,
    [
      "target", "tick", "seed", "metrics", "hard", "mutations", "rounds", "budget",
      "acceptance",
    ],
    "spec",
  )
  let target = rsi_whole(
    parse,
    object,
    "target",
    0,
    0,
    @core.MAX_ENTITIES,
    "spec",
  )
  let tick = rsi_whole(parse, object, "tick", -1, -1, @core.MAX_TICK, "spec")
  let seed = rsi_whole(parse, object, "seed", 1, 0, 65_535, "spec")
  let rounds = rsi_whole(
    parse,
    object,
    "rounds",
    1,
    1,
    RSI_MAX_CANDIDATES,
    "spec",
  )
  let metrics : Array[RsiMetric] = []
  let raw_metrics = js_get(object, "metrics")
  if !js_is_array(raw_metrics) || js_array_length(raw_metrics) == 0 {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "metrics",
      "spec: metrics is missing: at least one of \{rsi_kinds.join(", ")}",
    )
  } else if js_array_length(raw_metrics) > RSI_MAX_METRICS {
    rsi_reject(
      parse,
      @core.ERR_CAPACITY,
      "metrics",
      "spec: at most \{RSI_MAX_METRICS} metrics; got \{js_array_length(raw_metrics)}",
    )
  } else {
    let names : Array[String] = []
    for index in 0..<js_array_length(raw_metrics) {
      let metric = rsi_metric(parse, js_array_get(raw_metrics, index), index)
      if names.contains(metric.name) {
        rsi_reject(
          parse,
          @core.ERR_INVALID_VALUE,
          "metrics",
          "spec: two metrics are named \{metric.name}; give one of them its own name",
        )
      }
      names.push(metric.name)
      metrics.push(metric)
    }
  }
  let hard : Array[String] = []
  let raw_hard = js_get(object, "hard")
  if js_is_array(raw_hard) {
    for index in 0..<js_array_length(raw_hard) {
      let name = rsi_named(
        parse,
        js_array_get(raw_hard, index),
        "hard",
        "",
        rsi_hard_names,
        "spec.hard[\{index}]",
      )
      if name != "" && !hard.contains(name) {
        hard.push(name)
      }
    }
  } else if !js_is_undefined(raw_hard) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "hard",
      "spec: hard must be an array of names: \{rsi_hard_names.join(", ")}",
    )
  }
  let mutations : Array[RsiMutation] = []
  let raw_mutations = js_get(object, "mutations")
  if !js_is_array(raw_mutations) || js_array_length(raw_mutations) == 0 {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "mutations",
      "spec: mutations is missing: at least one of \{rsi_operator_names.join(", ")}",
    )
  } else if js_array_length(raw_mutations) > RSI_MAX_MUTATIONS {
    rsi_reject(
      parse,
      @core.ERR_CAPACITY,
      "mutations",
      "spec: at most \{RSI_MAX_MUTATIONS} mutations; got \{js_array_length(raw_mutations)}",
    )
  } else {
    for index in 0..<js_array_length(raw_mutations) {
      mutations.push(
        rsi_mutation(parse, js_array_get(raw_mutations, index), index),
      )
    }
  }
  let raw_budget = js_get(object, "budget")
  if !js_is_undefined(raw_budget) && !rsi_is_object(raw_budget) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "budget",
      "spec: budget must be an object",
    )
  }
  rsi_unknown(parse, raw_budget, ["candidates", "ms"], "budget")
  let candidates = rsi_whole(
    parse,
    raw_budget,
    "candidates",
    16,
    1,
    RSI_MAX_CANDIDATES,
    "budget",
  )
  let ms = rsi_whole(parse, raw_budget, "ms", 0, 0, 3_600_000, "budget")
  let raw_acceptance = js_get(object, "acceptance")
  if !js_is_undefined(raw_acceptance) && !rsi_is_object(raw_acceptance) {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "acceptance",
      "spec: acceptance must be an object",
    )
  }
  rsi_unknown(
    parse,
    raw_acceptance,
    ["policy", "tolerance", "slack", "threshold"],
    "acceptance",
  )
  let policy = rsi_choice(
    parse,
    raw_acceptance,
    "policy",
    "score",
    ["score", "pareto"],
    "acceptance",
  )
  let tolerance = rsi_whole(
    parse,
    raw_acceptance,
    "tolerance",
    0,
    0,
    RSI_MAX_TERM,
    "acceptance",
  )
  let slack = rsi_whole(
    parse,
    raw_acceptance,
    "slack",
    0,
    0,
    RSI_MAX_TERM,
    "acceptance",
  )
  let has_threshold = js_is_number(rsi_member(raw_acceptance, "threshold"))
  let threshold = rsi_whole(
    parse, raw_acceptance, "threshold", 0, -2_000_000_000, 2_000_000_000, "acceptance",
  )
  let mut needs_target = hard.contains("targetHit")
  for metric in metrics {
    if metric.kind == "picking" || metric.kind == "clearance" {
      needs_target = true
    }
    if metric.kind == "distance" &&
      (metric.from == "target" || metric.to == "target") {
      needs_target = true
    }
    if metric.kind == "field" && !metric.of_environment {
      needs_target = true
    }
  }
  for mutation in mutations {
    let op = mutation.op
    if op == "cameraFocus" ||
      op == "move" ||
      op == "scale" ||
      op == "rotate" ||
      op == "material" ||
      op == "light" {
      needs_target = true
    }
    if (op == "sweep" || op == "jitter") && !mutation.of_environment {
      needs_target = true
    }
  }
  if needs_target && target == 0 {
    rsi_reject(
      parse,
      @core.ERR_INVALID_VALUE,
      "target",
      "spec: target is missing: the entity the metrics and mutations are about",
    )
  }
  let schedule : Array[(Int32, Int32)] = []
  for index in 0..<mutations.length() {
    let op = mutations[index].op
    let steps = if op == "sweep" || op == "jitter" {
      mutations[index].steps
    } else {
      1
    }
    for step in 0..<steps {
      schedule.push((index, step))
    }
  }
  {
    target,
    needs_target,
    tick,
    seed,
    metrics,
    hard,
    mutations,
    schedule,
    rounds,
    candidates,
    ms,
    policy,
    tolerance,
    slack,
    threshold,
    has_threshold,
  }
}

///|
fn rsi_find(entities : JsArray, id : Int32) -> JsValue {
  let listed = to_js(entities)
  for index in 0..<js_array_length(listed) {
    let entity = js_array_get(listed, index)
    if js_int(entity, "id") == id {
      return entity
    }
  }
  js_null()
}

///|
// "#rrggbb" as the integer the commands take
fn rsi_colour(text : String, fallback : Int32) -> Int32 {
  let digits = text.to_array()
  if digits.length() != 7 || digits[0] != '#' {
    return fallback
  }
  let mut value = 0
  for index in 1..<7 {
    let code = digits[index].to_int()
    let digit = if code >= 48 && code <= 57 {
      code - 48
    } else if code >= 97 && code <= 102 {
      code - 87
    } else if code >= 65 && code <= 90 {
      code - 55
    } else {
      return fallback
    }
    value = value * 16 + digit
  }
  value
}

///|
// the plan of the candidate at the tick the spec names, or at the current one
fn rsi_plan(state : EngineState, spec : RsiSpec) -> RenderPlan raise {
  if spec.tick < 0 {
    render_plan(state)
  } else {
    render_at(state, spec.tick)
  }
}

///|
// a plan position back in the Float the metrics are computed in
fn rsi_place(place : Vec3D) -> Vec3F {
  Vec3F::{
    x: Float::from_double(place.x),
    y: Float::from_double(place.y),
    z: Float::from_double(place.z),
  }
}

///|
fn rsi_scene(state : EngineState, spec : RsiSpec) -> RsiScene raise {
  let observation = observe_state(state, true)
  let plan = rsi_plan(state, spec)
  let environment : JsObject = from_js(to_js(plan.environment))
  RsiScene::{
    entities: observation.entities,
    state_hash: observation.stateHashHex,
    plan_hash: plan.hashHex,
    selected: plan.selectedId,
    camera: rsi_place(plan.camera.position),
    camera_target: rsi_place(plan.camera.target),
    width: plan.width,
    height: plan.height,
    light: rsi_place(plan.light.position),
    light_color: rsi_colour(plan.light.color, 0xFFF1D6),
    ambient_color: rsi_colour(plan.environment.ambientColor, 0xFFFFFF),
    environment,
  }
}

///|
// the numbers that are not a plain difference: lint, physics and the probes.
// Only what a metric or a hard constraint asks for is computed
fn rsi_frame(
  spec : RsiSpec,
  state : EngineState,
  scene : RsiScene,
  plan : RenderPlan,
) -> RsiFrame raise {
  let frame = RsiFrame::{
    lint_errors: 0,
    out_of_view: 0,
    coverage: 0.0F,
    physics: 0,
    misses: 0,
    off_target: 0,
    centre_off: false,
  }
  let mut needs_lint = spec.hard.contains("lint") ||
    spec.hard.contains("inView")
  let mut needs_physics = spec.hard.contains("physics")
  let mut needs_probes = spec.hard.contains("targetHit")
  let mut columns = 3
  let mut rows = 3
  for metric in spec.metrics {
    if metric.kind == "lint" || metric.kind == "coverage" {
      needs_lint = true
    }
    if metric.kind == "physics" {
      needs_physics = true
    }
    if metric.kind == "picking" {
      needs_probes = true
      columns = metric.columns
      rows = metric.rows
    }
  }
  if needs_lint {
    let report = lint_scene(
      install_manifest(state),
      plan,
      plan_draws(state, plan),
      plan_culled(state, plan),
      wasm_asset_budget(state.exports),
      js_array_new(),
      false,
    )
    frame.coverage = rsi_number_at(report, "coverage")
    let findings = js_get(report, "findings")
    for index in 0..<js_array_length(findings) {
      let finding = js_array_get(findings, index)
      let code = js_string(finding, "code")
      if js_string(finding, "severity") == "error" {
        frame.lint_errors = frame.lint_errors + 1
      }
      if code == "AF313" {
        frame.out_of_view = frame.out_of_view +
          js_array_length(js_get(finding, "entities"))
      } else if code == "AF314" {
        // nothing is in view: everything there is lies outside
        frame.out_of_view = frame.out_of_view + 1
      }
    }
  }
  if needs_physics {
    frame.physics = js_array_length(physics_state(state))
  }
  if needs_probes {
    // a grid over the frame, a probe at the middle of each cell
    for row in 0..<rows {
      for column in 0..<columns {
        let x = scene.width * (column + 1) / (columns + 1)
        let y = scene.height * (row + 1) / (rows + 1)
        let hit = wasm_query(state.exports, x, y)
        if hit == 0 {
          frame.misses = frame.misses + 1
        } else if hit != spec.target {
          frame.off_target = frame.off_target + 1
        }
        if row == rows / 2 && column == columns / 2 {
          frame.centre_off = hit != spec.target
        }
      }
    }
    // the probes selected what they hit: the candidate gets its selection back
    ignore(wasm_note_query(state.exports, scene.selected))
  }
  frame
}

///|
// where a named point of the candidate is, plus the spec's offset
fn rsi_point_at(
  point : String,
  at : Vec3F,
  offset : Vec3F,
  target : Vec3F,
  scene : RsiScene,
) -> Vec3F {
  let base = if point == "target" {
    target
  } else if point == "camera" {
    scene.camera
  } else if point == "cameraTarget" {
    scene.camera_target
  } else if point == "light" {
    scene.light
  } else {
    at
  }
  rsi_add(base, offset)
}

///|
fn rsi_entity_field(entity : JsValue, field : String) -> Float {
  if field == "scaleAverage" {
    let scale = js_vec3(js_get(entity, "scale"))
    (scale.x + scale.y + scale.z) / 3.0F
  } else if field == "scaleX" {
    js_vec3(js_get(entity, "scale")).x
  } else if field == "scaleY" {
    js_vec3(js_get(entity, "scale")).y
  } else if field == "scaleZ" {
    js_vec3(js_get(entity, "scale")).z
  } else if field == "rotationX" {
    js_vec3(js_get(entity, "rotation")).x
  } else if field == "rotationY" {
    js_vec3(js_get(entity, "rotation")).y
  } else if field == "rotationZ" {
    js_vec3(js_get(entity, "rotation")).z
  } else if field == "pattern" {
    Float::from_int(js_int(entity, "pattern"))
  } else {
    js_float(entity, field)
  }
}

///|
fn rsi_field_now(scene : RsiScene, target : JsValue, field : String) -> Float {
  if rsi_environment_fields.contains(field) {
    rsi_number_at(to_js(scene.environment), field)
  } else {
    rsi_entity_field(target, field)
  }
}

///|
// a metric as a distance from its objective, in the metric's own unit
fn rsi_metric_value(
  metric : RsiMetric,
  scene : RsiScene,
  target : JsValue,
  target_id : Int32,
  frame : RsiFrame,
) -> Float {
  if metric.kind == "distance" {
    let target_at = js_vec3(js_get(target, "position"))
    let from = rsi_point_at(
      metric.from,
      metric.from_at,
      Vec3F::zero(),
      target_at,
      scene,
    )
    let to = rsi_point_at(
      metric.to,
      metric.to_at,
      metric.offset,
      target_at,
      scene,
    )
    rsi_length(rsi_sub(from, to))
  } else if metric.kind == "field" {
    let mut difference = rsi_field_now(scene, target, metric.field) -
      metric.value
    if metric.field == "rotationX" ||
      metric.field == "rotationY" ||
      metric.field == "rotationZ" {
      difference = rsi_wrap(difference)
    }
    rsi_absolute(difference)
  } else if metric.kind == "picking" {
    Float::from_int(frame.misses) * metric.miss +
    Float::from_int(frame.off_target) * metric.off_target +
    (if frame.centre_off { metric.centre } else { 0.0F })
  } else if metric.kind == "lint" {
    Float::from_int(frame.lint_errors + frame.out_of_view)
  } else if metric.kind == "coverage" {
    let shortfall = metric.minimum - frame.coverage
    if shortfall > 0.0F {
      shortfall
    } else {
      0.0F
    }
  } else if metric.kind == "physics" {
    Float::from_int(frame.physics)
  } else {
    let position = js_vec3(js_get(target, "position"))
    let reach = rsi_reach(js_vec3(js_get(target, "scale")))
    let mut shortfall = 0.0F
    let listed = to_js(scene.entities)
    for index in 0..<js_array_length(listed) {
      let other = js_array_get(listed, index)
      let id = js_int(other, "id")
      if id == target_id || js_string(other, "opacityMode") == "hidden" {
        continue
      }
      let other_at = js_vec3(js_get(other, "position"))
      let gap = rsi_length(rsi_sub(position, other_at)) -
        reach -
        rsi_reach(js_vec3(js_get(other, "scale")))
      if metric.minimum - gap > 0.0F {
        shortfall = shortfall + (metric.minimum - gap)
      }
    }
    shortfall
  }
}

///|
// the score is a base minus the weighted metrics in thousandths: a better
// candidate scores higher, and equal work gives equal integers
fn rsi_scored(
  spec : RsiSpec,
  scene : RsiScene,
  target : JsValue,
  frame : RsiFrame,
) -> RsiScore {
  let mut score = RSI_BASE
  let values : Array[RsiValue] = []
  for metric in spec.metrics {
    let value = rsi_metric_value(metric, scene, target, spec.target, frame)
    let term = rsi_term(value)
    score = score - metric.weight * term
    values.push(RsiValue::{ name: metric.name, value, term, goal: metric.goal, })
  }
  RsiScore::{
    score,
    values,
    state_hash: scene.state_hash,
    plan_hash: scene.plan_hash,
  }
}

///|
// the first hard constraint the candidate breaks, or none
fn rsi_hard_violation(spec : RsiSpec, frame : RsiFrame) -> String {
  for name in spec.hard {
    if name == "lint" && frame.lint_errors > 0 {
      return name
    }
    if name == "inView" && frame.out_of_view > 0 {
      return name
    }
    if name == "physics" && frame.physics > 0 {
      return name
    }
    if name == "targetHit" && frame.centre_off {
      return name
    }
  }
  ""
}

///|
// at goal: every metric sits at or under the goal it was given
fn rsi_at_goal(best : RsiScore) -> Bool {
  let mut reached = true
  for value in best.values {
    if value.term > value.goal {
      reached = false
    }
  }
  reached
}

///|
// score: better than the incumbent by more than the tolerance; pareto: that,
// and no metric worse than the incumbent's by more than the slack
fn rsi_accepts(spec : RsiSpec, score : RsiScore, best : RsiScore) -> Bool {
  if score.score <= best.score + spec.tolerance {
    return false
  }
  if spec.policy == "pareto" {
    for index in 0..<score.values.length() {
      if score.values[index].term > best.values[index].term + spec.slack {
        return false
      }
    }
  }
  true
}

///|
// the candidate as it stands: what the metrics read of it, its score, and the
// hard constraint it breaks if any
fn rsi_evaluate(
  spec : RsiSpec,
  state : EngineState,
) -> Result[RsiScored, String] raise {
  let scene = rsi_scene(state, spec)
  let target = rsi_find(scene.entities, spec.target)
  if spec.needs_target && js_is_null(target) {
    return Err("there is no entity \{spec.target} in the scene")
  }
  let plan = rsi_plan(state, spec)
  let frame = rsi_frame(spec, state, scene, plan)
  Ok(RsiScored::{
    score: rsi_scored(spec, scene, target, frame),
    violation: rsi_hard_violation(spec, frame),
  })
}

///|
fn rsi_array(vector : Vec3F) -> JsValue {
  to_js(js_array_from([to_js(vector.x), to_js(vector.y), to_js(vector.z)]))
}

///|
fn rsi_op(called : String, args : Array[JsValue]) -> JsArray {
  let op = js_object_new()
  js_set(op, "method", to_js(called))
  js_set(op, "args", to_js(js_array_from(args)))
  js_array_from([to_js(op)])
}

///|
// a material op carries every parameter the entity has, so stepping one does
// not return the others to their defaults; the pattern is an integer, so it
// moves one step towards the one asked for
fn rsi_material_op(
  id : Int32,
  entity : JsValue,
  values : Array[(String, Float)],
  rate : Float,
) -> JsArray {
  let config = js_object_new()
  js_set(config, "metallic", to_js(js_float(entity, "metallic")))
  js_set(config, "roughness", to_js(js_float(entity, "roughness")))
  js_set(config, "emissive", to_js(js_float(entity, "emissive")))
  js_set(config, "pattern", to_js(js_int(entity, "pattern")))
  js_set(config, "patternScale", to_js(js_float(entity, "patternScale")))
  js_set(config, "clearcoat", to_js(js_float(entity, "clearcoat")))
  js_set(config, "scatter", to_js(js_float(entity, "scatter")))
  for index in 0..<values.length() {
    let key = values[index].0
    let value = values[index].1
    if key == "pattern" {
      let pattern = js_int(entity, "pattern")
      let next = if value > Float::from_int(pattern) {
        pattern + 1
      } else if value < Float::from_int(pattern) {
        pattern - 1
      } else {
        pattern
      }
      js_set(config, "pattern", to_js(next))
    } else {
      js_set(
        config,
        key,
        to_js(rsi_toward_number(js_float(entity, key), value, rate)),
      )
    }
  }
  rsi_op("material", [to_js(id), to_js(config)])
}

///|
// an environment op carries every key the plan reports, for the same reason
fn rsi_environment_op(
  scene : RsiScene,
  values : Array[(String, Float)],
  rate : Float,
) -> JsArray {
  let config = js_clone_object(scene.environment)
  js_set(config, "ambientColor", to_js(scene.ambient_color))
  for index in 0..<values.length() {
    let key = values[index].0
    let value = values[index].1
    if key == "ambientColor" {
      js_set(
        config,
        "ambientColor",
        to_js(@math.round(value.to_double()).to_int()),
      )
    } else {
      js_set(
        config,
        key,
        to_js(rsi_toward_number(rsi_number_at(to_js(config), key), value, rate)),
      )
    }
  }
  rsi_op("environment", [to_js(config)])
}

///|
// the entity scaled as a whole, so its average reaches the level
fn rsi_level_op(id : Int32, target : JsValue, level : Float) -> JsArray {
  let scale = js_vec3(js_get(target, "scale"))
  let average = (scale.x + scale.y + scale.z) / 3.0F
  let ratio = if rsi_absolute(average) > 0.000001F {
    level / average
  } else {
    1.0F
  }
  rsi_op("scale", [to_js(id), rsi_array(rsi_scaled(scale, ratio))])
}

///|
fn rsi_yaw_op(id : Int32, target : JsValue, yaw : Float) -> JsArray {
  let rotation = js_vec3(js_get(target, "rotation"))
  rsi_op("rotate", [
    to_js(id),
    rsi_array(Vec3F::{ x: rotation.x, y: yaw, z: rotation.z, }),
  ])
}

///|
// sets one scalar where it lives: the entity's average scale or yaw, a
// material parameter, or an environment parameter
fn rsi_field_op(
  id : Int32,
  target : JsValue,
  field : String,
  value : Float,
  scene : RsiScene,
) -> JsArray {
  if field == "scaleAverage" {
    rsi_level_op(id, target, value)
  } else if field == "rotationY" {
    rsi_yaw_op(id, target, value)
  } else if rsi_environment_fields.contains(field) {
    rsi_environment_op(scene, [(field, value)], 1.0F)
  } else {
    rsi_material_op(id, target, [(field, value)], 1.0F)
  }
}

///|
// a deterministic offset in -1..1 from the seed and the place the candidate
// has in the schedule
fn rsi_unit(
  seed : Int32,
  a : Int32,
  b : Int32,
  c : Int32,
  channel : Int32,
) -> Float {
  let mut mixed = @core.hash_u64(seed.to_uint64(), a.to_uint64())
  mixed = @core.hash_u64(mixed, b.to_uint64())
  mixed = @core.hash_u64(mixed, c.to_uint64())
  mixed = @core.hash_u64(mixed, channel.to_uint64())
  Float::from_double((mixed >> 11).to_double() / 9007199254740992.0) * 2.0F -
  1.0F
}

///|
// the ops of one candidate, read off the candidate as it stands: a mutation
// steps what is there
fn rsi_mutation_ops(
  spec : RsiSpec,
  mutation : RsiMutation,
  index : Int32,
  step : Int32,
  round : Int32,
  scene : RsiScene,
) -> Result[JsArray, String] {
  let op = mutation.op
  if op == "set" {
    return Ok(mutation.ops)
  }
  if op == "environment" {
    return Ok(rsi_environment_op(scene, mutation.values, mutation.rate))
  }
  let mut target = js_null()
  if !((op == "sweep" || op == "jitter") && mutation.of_environment) {
    target = rsi_find(scene.entities, spec.target)
    if js_is_null(target) {
      return Err("there is no entity \{spec.target} in the scene")
    }
  }
  let id = spec.target
  if op == "cameraFocus" {
    let position = js_vec3(js_get(target, "position"))
    return Ok(
      rsi_op("camera", [
        rsi_array(scene.camera),
        rsi_array(rsi_toward(scene.camera_target, position, mutation.rate)),
      ]),
    )
  }
  if op == "move" {
    let position = js_vec3(js_get(target, "position"))
    let to = rsi_point_at(
      mutation.to,
      mutation.to_at,
      mutation.offset,
      position,
      scene,
    )
    return Ok(
      rsi_op("move", [
        to_js(id),
        rsi_array(rsi_toward(position, to, mutation.rate)),
      ]),
    )
  }
  if op == "scale" {
    let average = rsi_entity_field(target, "scaleAverage")
    let level = rsi_toward_number(average, mutation.last, mutation.rate)
    return Ok(rsi_level_op(id, target, level))
  }
  if op == "rotate" {
    let rotation = js_vec3(js_get(target, "rotation"))
    let next = if mutation.full {
      Vec3F::{
        x: rotation.x + rsi_wrap(mutation.to_at.x - rotation.x) * mutation.rate,
        y: rotation.y + rsi_wrap(mutation.to_at.y - rotation.y) * mutation.rate,
        z: rotation.z + rsi_wrap(mutation.to_at.z - rotation.z) * mutation.rate,
      }
    } else {
      Vec3F::{
        x: rotation.x,
        y: rotation.y + rsi_wrap(mutation.last - rotation.y) * mutation.rate,
        z: rotation.z,
      }
    }
    return Ok(rsi_op("rotate", [to_js(id), rsi_array(next)]))
  }
  if op == "material" {
    return Ok(rsi_material_op(id, target, mutation.values, mutation.rate))
  }
  if op == "light" {
    let position = js_vec3(js_get(target, "position"))
    let to = rsi_point_at(
      mutation.to,
      mutation.to_at,
      mutation.offset,
      position,
      scene,
    )
    return Ok(
      rsi_op("light", [
        rsi_array(rsi_toward(scene.light, to, mutation.rate)),
        to_js(scene.light_color),
      ]),
    )
  }
  if op == "sweep" {
    let share = Float::from_int(step).to_double() /
      Float::from_int(mutation.steps - 1).to_double()
    let value = mutation.first +
      (mutation.last - mutation.first) * Float::from_double(share)
    return Ok(rsi_field_op(id, target, mutation.field, value, scene))
  }
  if op == "jitter" {
    if mutation.field == "position" {
      let position = js_vec3(js_get(target, "position"))
      let offset = Vec3F::{
        x: rsi_unit(spec.seed, index, round, step, 0) * mutation.amount,
        y: rsi_unit(spec.seed, index, round, step, 1) * mutation.amount,
        z: rsi_unit(spec.seed, index, round, step, 2) * mutation.amount,
      }
      return Ok(
        rsi_op("move", [to_js(id), rsi_array(rsi_add(position, offset))]),
      )
    }
    let value = rsi_field_now(scene, target, mutation.field) +
      rsi_unit(spec.seed, index, round, step, 0) * mutation.amount
    return Ok(rsi_field_op(id, target, mutation.field, value, scene))
  }
  Err("\{op} is not a mutation")
}

///|
// the ops of a candidate on the staged revision; the engine's own refusal is
// the verdict
fn rsi_apply(
  api : JsObject,
  state : EngineState,
  run : RsiRun,
  ops : JsArray,
) -> Result[Int32, String] {
  let listed = to_js(ops)
  for index in 0..<js_array_length(listed) {
    let op = js_array_get(listed, index)
    let called = js_string(op, "method")
    let raw_args = js_get(op, "args")
    let args : JsArray = if js_is_undefined(raw_args) || js_is_null(raw_args) {
      js_array_new()
    } else {
      from_js(raw_args)
    }
    run.threw = false
    js_try(
      to_js(fn() -> JsValue {
        ignore(js_apply(js_get(to_js(api), called), to_js(api), args))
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
        let text : String = from_js(raw)
        text
      } else {
        "a value was thrown"
      }
      return Err("\{called} threw: \{message}")
    }
    if state.last_code < 0 {
      return Err("\{called} was refused: \{state.last_message}")
    }
  }
  Ok(0)
}

///|
// a revision the run opened goes back whole
fn rsi_undo(state : EngineState) -> Unit {
  ignore(wasm_rollback_revision(state.exports))
  rollback_revision_state(state)
  // what was rendered was the candidate's, staged or not
  state.plan_valid = false
  state.last_code = 0
}

///|
// the candidate's ops on a staged revision and its evaluation; a refusal of
// the engine is reported, not raised
fn rsi_attempt(
  api : JsObject,
  state : EngineState,
  spec : RsiSpec,
  mutation : RsiMutation,
  index : Int32,
  step : Int32,
  round : Int32,
  run : RsiRun,
) -> RsiAttempt {
  let attempt = RsiAttempt::{
    refused: false,
    code: 0,
    message: "",
    scored: None,
  }
  let scene : Result[RsiScene, String] = Ok(rsi_scene(state, spec)) catch {
    error => Err(error.to_string())
  }
  match scene {
    Err(message) => {
      attempt.code = @core.ERR_INVALID_VALUE
      attempt.message = message
      return attempt
    }
    Ok(scene) =>
      match rsi_mutation_ops(spec, mutation, index, step, round, scene) {
        Err(message) => {
          attempt.code = @core.ERR_INVALID_VALUE
          attempt.message = message
          return attempt
        }
        Ok(ops) =>
          match rsi_apply(api, state, run, ops) {
            Err(message) => {
              attempt.refused = true
              attempt.code = if state.last_code < 0 {
                state.last_code
              } else {
                @core.ERR_INVALID_VALUE
              }
              attempt.message = message
              return attempt
            }
            Ok(_) => ()
          }
      }
  }
  let evaluated : Result[RsiScored, String] = rsi_evaluate(spec, state) catch {
    error => Err(error.to_string())
  }
  match evaluated {
    Err(message) => {
      attempt.code = @core.ERR_INVALID_VALUE
      attempt.message = message
    }
    Ok(scored) => attempt.scored = Some(scored)
  }
  attempt
}

///|
// one candidate: its ops on a staged revision, the evaluation, the verdict,
// and the revision committed or rolled back. A candidate that keeps the hard
// constraints beats an incumbent that breaks them; otherwise the policy decides
fn rsi_try(
  api : JsObject,
  state : EngineState,
  spec : RsiSpec,
  mutation : RsiMutation,
  index : Int32,
  step : Int32,
  round : Int32,
  best : RsiScore,
  best_violation : String,
  run : RsiRun,
) -> RsiTry {
  let verdict = RsiTry::{
    accepted: false,
    rejected: "invalid",
    code: 0,
    message: "",
    score: None,
  }
  if wasm_begin_revision(state.exports) != 0 {
    verdict.message = "a revision is already staged"
    return verdict
  }
  stage_revision_state(state)
  state.tx_error = 0
  state.tx_message = ""
  let attempt = rsi_attempt(api, state, spec, mutation, index, step, round, run)
  match attempt.scored {
    None => {
      rsi_undo(state)
      verdict.rejected = if attempt.refused { "refused" } else { "invalid" }
      verdict.code = attempt.code
      verdict.message = attempt.message
    }
    Some(scored) => {
      verdict.score = Some(scored.score)
      let take = if scored.violation != "" {
        false
      } else if best_violation != "" {
        true
      } else {
        rsi_accepts(spec, scored.score, best)
      }
      if take {
        state.last_code = wasm_commit_revision(state.exports)
        if state.last_code == 0 {
          commit_revision_state(state)
          verdict.accepted = true
          verdict.rejected = ""
        } else {
          rsi_undo(state)
          verdict.code = state.last_code
          verdict.message = "the revision did not commit"
        }
      } else {
        rsi_undo(state)
        verdict.rejected = if scored.violation != "" {
          "hard: \{scored.violation}"
        } else if spec.policy == "pareto" {
          "pareto"
        } else {
          "score"
        }
      }
    }
  }
  verdict
}

///|
fn rsi_metric_objects(score : RsiScore) -> JsArray {
  let metrics = js_array_new()
  for value in score.values {
    let entry = js_object_new()
    js_set(entry, "name", to_js(value.name))
    js_set(entry, "value", to_js(value.value))
    js_set(entry, "term", to_js(value.term))
    js_set(entry, "goal", to_js(value.goal))
    js_array_push(metrics, to_js(entry))
  }
  metrics
}

///|
// the same score, tied to another plan: the published one a staged candidate became
fn rsi_with_plan(score : RsiScore, plan_hash : String) -> RsiScore {
  RsiScore::{
    score: score.score,
    values: score.values,
    state_hash: score.state_hash,
    plan_hash,
  }
}

///|
fn rsi_score_object(score : RsiScore) -> JsValue {
  let object = js_object_new()
  js_set(object, "score", to_js(score.score))
  js_set(object, "metrics", to_js(rsi_metric_objects(score)))
  js_set(object, "stateHash", to_js(score.state_hash))
  js_set(object, "planHash", to_js(score.plan_hash))
  to_js(object)
}

///|
fn rsi_entry(
  index : Int32,
  mutation : Int32,
  op : String,
  step : Int32,
  verdict : RsiTry,
) -> JsValue {
  let entry = js_object_new()
  js_set(entry, "index", to_js(index))
  js_set(entry, "mutation", to_js(mutation))
  js_set(entry, "op", to_js(op))
  js_set(entry, "step", to_js(step))
  js_set(entry, "accepted", to_js(verdict.accepted))
  js_set(entry, "rejected", to_js(verdict.rejected))
  js_set(entry, "code", to_js(verdict.code))
  if verdict.message != "" {
    js_set(entry, "message", to_js(verdict.message))
  }
  match verdict.score {
    Some(score) => {
      js_set(entry, "score", to_js(score.score))
      js_set(entry, "metrics", to_js(rsi_metric_objects(score)))
      js_set(entry, "stateHash", to_js(score.state_hash))
      js_set(entry, "planHash", to_js(score.plan_hash))
    }
    None => ()
  }
  to_js(entry)
}

///|
fn rsi_refused(
  state : EngineState,
  code : Int32,
  _message : String,
  findings : Array[JsObject],
  ms : Float,
) -> RsiResult {
  RsiResult::{
    code,
    error: error_message(code),
    candidates: 0,
    accepted: 0,
    rounds: 0,
    stopped: "refused",
    baseline: js_null(),
    best: js_null(),
    history: js_array_new(),
    state: observe_state(state, false),
    diagnostics: js_array_from(findings),
    ms,
  }
}

///|
fn rsi_finish(
  api : JsObject,
  state : EngineState,
  kept : RsiKept,
  result : RsiResult,
) -> RsiResult {
  if state.tx_open && result.code < 0 {
    // inside a transaction a refusal is the transaction's to quote
    let message = rsi_first_error(result.diagnostics)
    state.failed_command = "rsi"
    state.failed_message = message
    state.failed_code = result.code
    if state.tx_error == 0 {
      state.tx_error = result.code
      state.tx_message = message
    }
  } else {
    state.tx_error = kept.tx_error
    state.tx_message = kept.tx_message
    state.failed_command = kept.failed_command
    state.failed_message = kept.failed_message
    state.failed_code = kept.failed_code
  }
  state.last_code = result.code
  state.last_diagnostics = result.diagnostics
  sync_last_code(api, state)
  result
}

///|
fn rsi_first_error(diagnostics : JsArray) -> String {
  let listed = to_js(diagnostics)
  for index in 0..<js_array_length(listed) {
    let finding = js_array_get(listed, index)
    if js_string(finding, "severity") == "error" {
      return js_string(finding, "message")
    }
  }
  ""
}

///|
fn run_rsi(api : JsObject, state : EngineState, value : JsValue) -> RsiResult {
  let started = performance_now()
  note_config(state, "rsi", value)
  let config = config_object(value)
  let parse = RsiParse::{ code: 0, message: "", findings: [], }
  let spec = rsi_spec(parse, config)
  let published = observe_state(state, false)
  let kept = RsiKept::{
    tx_error: state.tx_error,
    tx_message: state.tx_message,
    failed_command: state.failed_command,
    failed_message: state.failed_message,
    failed_code: state.failed_code,
    tick: wasm_tick(state.exports),
    selection: published.queryId,
  }
  if parse.code != 0 {
    return rsi_finish(
      api,
      state,
      kept,
      rsi_refused(
        state,
        parse.code,
        parse.message,
        parse.findings,
        performance_now() - started,
      ),
    )
  }
  // a run owns its revisions: one that is open belongs to someone else
  let begin = wasm_begin_revision(state.exports)
  state.last_code = begin
  if begin != 0 {
    let text = "a revision is open, so a run cannot own its revisions: end it with commitRevision or rollbackRevision first (inside transact there is no way to run)"
    parse.findings.push(rsi_finding("AF302", "error", "", text))
    return rsi_finish(
      api,
      state,
      kept,
      rsi_refused(
        state,
        begin,
        text,
        parse.findings,
        performance_now() - started,
      ),
    )
  }
  // the baseline is read off a throwaway revision, like every candidate
  stage_revision_state(state)
  state.tx_error = 0
  state.tx_message = ""
  let baseline : Result[RsiScored, String] = rsi_evaluate(spec, state) catch {
    error => Err(error.to_string())
  }
  rsi_undo(state)
  let opening = match baseline {
    Err(message) => {
      let code = if message.has_prefix("there is no entity") {
        @core.ERR_NOT_FOUND
      } else {
        @core.ERR_INVALID_VALUE
      }
      parse.findings.push(
        rsi_finding(rsi_af_code(code), "error", "target", message),
      )
      return rsi_finish(
        api,
        state,
        kept,
        rsi_refused(
          state,
          code,
          message,
          parse.findings,
          performance_now() - started,
        ),
      )
    }
    Ok(scored) => scored
  }
  // the baseline's plan hash is the published one, so it compares with what
  // the caller rendered before the run; a candidate's own is its staged identity
  let start : Result[RenderPlan, String] = Ok(rsi_plan(state, spec)) catch {
    error => Err(error.to_string())
  }
  let start_hash = match start {
    Ok(plan) => plan.hashHex
    Err(_) => opening.score.plan_hash
  }
  let history = js_array_new()
  let mut best = rsi_with_plan(opening.score, start_hash)
  let mut best_violation = opening.violation
  let mut candidates = 0
  let mut accepted = 0
  let mut round = 0
  let mut cursor = 0
  let mut stopped = ""
  let total = spec.schedule.length()
  let run = RsiRun::{ threw: false, error: js_undefined(), }
  while stopped == "" {
    if best_violation == "" && rsi_at_goal(best) {
      stopped = "goal"
    } else if best_violation == "" &&
      spec.has_threshold &&
      best.score >= spec.threshold {
      stopped = "threshold"
    } else if candidates >= spec.candidates {
      stopped = "budget"
    } else if spec.ms > 0 &&
      performance_now() - started >= Float::from_int(spec.ms) {
      // a time budget makes the stop depend on the machine: the candidate budget is the one that repeats
      stopped = "time"
    } else if cursor >= total {
      if round + 1 >= spec.rounds {
        stopped = "done"
      } else {
        round = round + 1
        cursor = 0
      }
    } else {
      let (index, step) = spec.schedule[cursor]
      cursor = cursor + 1
      candidates = candidates + 1
      let verdict = rsi_try(
        api,
        state,
        spec,
        spec.mutations[index],
        index,
        step,
        round,
        best,
        best_violation,
        run,
      )
      if verdict.accepted {
        accepted = accepted + 1
        match verdict.score {
          Some(score) => {
            best = score
            best_violation = ""
          }
          None => ()
        }
      }
      js_array_push(
        history,
        rsi_entry(
          candidates - 1,
          index,
          spec.mutations[index].op,
          step,
          verdict,
        ),
      )
    }
  }
  // the probes selected what they hit and a tick was asked for: both go back
  ignore(wasm_note_query(state.exports, kept.selection))
  if wasm_tick(state.exports) != kept.tick {
    ignore(wasm_render_at(state.exports, kept.tick))
    state.plan_valid = false
  }
  // a commit clears the hashes the runtime reports, so the published plan is
  // rendered once: the state the run returns carries its own, and the best
  // score the hash the caller will read back
  let rendered : Result[RenderPlan, String] = Ok(render_plan(state)) catch {
    error => Err(error.to_string())
  }
  let best_hash = match rendered {
    Ok(plan) => plan.hashHex
    Err(_) => best.plan_hash
  }
  note_config(state, "rsi", value)
  rsi_finish(api, state, kept, RsiResult::{
    code: 0,
    error: None,
    candidates,
    accepted,
    rounds: if candidates > 0 {
      round + 1
    } else {
      0
    },
    stopped,
    baseline: rsi_score_object(rsi_with_plan(opening.score, start_hash)),
    best: rsi_score_object(rsi_with_plan(best, best_hash)),
    history,
    state: observe_state(state, false),
    diagnostics: js_array_from(parse.findings),
    ms: performance_now() - started,
  })
}

///|
fn register_rsi(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "rsi",
    to_js(fn(value : JsValue) -> JsValue {
      js_result(Ok(run_rsi(api, state, value)))
    }),
  )
}
