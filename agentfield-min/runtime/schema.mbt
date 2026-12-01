///|
priv struct Param {
  name : String
  low : Float
  high : Float
  open_low : Bool
  whole : Bool
  vector : Bool
  needed : Bool
  when_kind : String
  choices : Array[String]
}

///|
priv struct CommandSchema {
  name : String
  summary : String
  rule : String
  params : Array[Param]
}

///|
fn range(name : String, low : Float, high : Float) -> Param {
  Param::{
    name,
    low,
    high,
    open_low: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices: [],
  }
}

///|
fn count(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), whole: true, }
}

///|
fn above(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), open_low: true, }
}

///|
fn vector(name : String, low : Float, high : Float) -> Param {
  Param::{ ..range(name, low, high), vector: true, }
}

///|
fn choice(name : String, choices : Array[String]) -> Param {
  Param::{
    name,
    low: 0.0F,
    high: 0.0F,
    open_low: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices,
  }
}

///|
fn free(name : String) -> Param {
  Param::{
    name,
    low: 1.0F,
    high: 0.0F,
    open_low: false,
    whole: false,
    vector: false,
    needed: false,
    when_kind: "",
    choices: [],
  }
}

///|
fn needed(param : Param) -> Param {
  Param::{ ..param, needed: true, }
}

///|
fn needed_when(param : Param, kind : String) -> Param {
  Param::{ ..param, needed: true, when_kind: kind, }
}

///|
fn open_vector(name : String, low : Float, high : Float) -> Param {
  Param::{ ..above(name, low, high), vector: true, }
}

///|
fn bounded(param : Param) -> Bool {
  param.choices.length() > 0 || param.low <= param.high
}

///|
let coordinate_span : Float = 16.0F

///|
let maximum_tick : Float = 5_184_000.0F

///|
let half_turn : Float = 3.1415927F

///|
fn spawn_params(mesh : Bool) -> Array[Param] {
  let params : Array[Param] = []
  if mesh {
    params.push(free("meshId"))
  } else {
    params.push(choice("shape", ["cube", "orb", "torus", "cylinder"]))
  }
  params.push(vector("position", -coordinate_span, coordinate_span))
  params.push(open_vector("scale", 0.0F, coordinate_span))
  params.push(vector("rotation", -coordinate_span, coordinate_span))
  params.push(count("color", 0.0F, 16_777_215.0))
  params
}

///|
fn api_schema() -> Array[CommandSchema] {
  let spawn_rule = "scale components must be above zero; built-in shapes are two units wide, so a scale of 1 is a 2x2x2 cube"
  let place = "id, [x, y, z]: every component within -16..16"
  [
    CommandSchema::{
      name: "spawn",
      summary: "adds a built-in shape and returns lastSpawned",
      rule: spawn_rule,
      params: spawn_params(false),
    },
    CommandSchema::{
      name: "spawnMesh",
      summary: "adds an entity that draws a built or uploaded mesh",
      rule: spawn_rule,
      params: spawn_params(true),
    },
    CommandSchema::{
      name: "move",
      summary: "sets an entity position",
      rule: place,
      params: [],
    },
    CommandSchema::{
      name: "scale",
      summary: "sets an entity scale",
      rule: "id, [x, y, z]: every component above 0 and at most 16",
      params: [],
    },
    CommandSchema::{
      name: "rotate",
      summary: "sets an entity rotation in radians",
      rule: place,
      params: [],
    },
    CommandSchema::{
      name: "material",
      summary: "sets the material of an entity: id, config",
      rule: "pattern is 0 solid, 1 checker, 2 grid, 3 slope",
      params: [
        free("id"),
        range("metallic", 0.0F, 1.0F),
        range("roughness", 0.0F, 1.0F),
        range("emissive", 0.0F, 4.0F),
        count("pattern", 0.0F, 3.0F),
        above("patternScale", 0.0F, coordinate_span),
        range("clearcoat", 0.0F, 1.0F),
      ],
    },
    CommandSchema::{
      name: "opacity",
      summary: "sets entity opacity: id, 0..1",
      rule: "",
      params: [free("id"), range("opacity", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "transmission",
      summary: "sets entity transmission: id, 0..1",
      rule: "",
      params: [free("id"), range("transmission", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "frameSize",
      summary: "sets the frame the plans are laid out for: width and height in pixels, multiples of 4 from 64 up to 768 by 480; a smaller frame renders at a lower internal resolution and the page scales it up",
      rule: "the frame size is runtime state, not scene state: reset keeps it and it is not in the state hash, but it is in the plan hash",
      params: [count("width", 64.0F, 768.0F), count("height", 64.0F, 480.0F)],
    },
    CommandSchema::{
      name: "still",
      summary: "renders one tick on the bound renderer as a still frame: samples jittered frames of that tick averaged into a float target, with a thin lens of the given aperture focused at the focus distance",
      rule: "changes no state and needs setRenderer first; the tick defaults to the current one and is validated like renderAt; the blur disc of a point at depth d has the radius aperture * focal / focus * |1 - focus / d| in world units, so the frame stays sharp at the focus distance; 16 samples take about 16 frames of time",
      params: [
        count("tick", 0.0F, maximum_tick),
        count("samples", 1.0F, 64.0F),
        range("aperture", 0.0F, 1.0F),
        range("focus", 0.25F, 200.0F),
      ],
    },
    CommandSchema::{
      name: "aoTexture",
      summary: "binds an ambient-occlusion map: id, texture id; the map's red channel caps the screen-space occlusion, so only indirect diffuse light darkens where the map is dark",
      rule: "0 unbinds; an unknown texture id is -4",
      params: [free("id"), free("textureId")],
    },
    CommandSchema::{
      name: "heightTexture",
      summary: "binds a height map: id, texture id; with heightScale above zero every texture lookup of the entity is offset along the view ray by the map's red channel times the scale (parallax offset mapping)",
      rule: "0 unbinds; an unknown texture id is -4; the map does not perturb the normal",
      params: [free("id"), free("textureId")],
    },
    CommandSchema::{
      name: "heightScale",
      summary: "sets how far the height map displaces lookups: id, 0..1 in world units (0 is the default and leaves the frame unchanged)",
      rule: "",
      params: [free("id"), range("scale", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "specular",
      summary: "sets the dielectric specular level: id, 0..1 (1 is the default 0.04 reflectance, 0 leaves no specular lobe)",
      rule: "",
      params: [free("id"), range("specular", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "opacityMode",
      summary: "sets how opacity is applied: id, auto (blend below 1), opaque (ignore opacity), cutout (discard below half, depth written)",
      rule: "",
      params: [free("id"), choice("mode", ["auto", "opaque", "cutout"])],
    },
    CommandSchema::{
      name: "absorption",
      summary: "sets entity absorption: id, 0..1",
      rule: "",
      params: [free("id"), range("absorption", 0.0F, 1.0F)],
    },
    CommandSchema::{
      name: "lamp",
      summary: "hangs a fill light on an entity",
      rule: "at most 3 lamps; deleting the entity needs clearLamp first",
      params: [
        free("target"),
        count("color", 0.0F, 16_777_215.0),
        range("intensity", 0.0F, 8.0F),
      ],
    },
    CommandSchema::{
      name: "scatter",
      summary: "turns an emitter's particles into a density, normal, colour and velocity field over a box, diffused or advected",
      rule: "the target must carry an emitter; at most 2 scatter fields; deleting the entity needs clearScatter first; the field is a pure function of the tick",
      params: [
        free("target"),
        count("resolution", 2.0F, 16.0F),
        count("iterations", 0.0F, 64.0F),
        range("diffusivity", 0.0F, 1.0F),
        free("centre"),
        free("halfExtent"),
        range("extinction", 0.0F, 8.0F),
        range("emission", 0.0F, 4.0F),
        choice("operator", ["isotropic", "anisotropic", "advect"]),
      ],
    },
    CommandSchema::{
      name: "emitter",
      summary: "attaches a closed-form particle emitter to an entity",
      rule: "period must be at least life, burst at most period and phase below period; at most 256 particles per emitter and 1024 in total; deleting the entity needs clearEmitter first",
      params: [
        free("target"),
        count("count", 1.0F, 256.0),
        range("speed", 0.0F, 16.0F),
        range("spread", 0.0F, half_turn),
        range("tilt", -half_turn, half_turn),
        range("gravity", 0.0F, 64.0F),
        count("life", 1.0F, maximum_tick),
        count("period", 1.0F, maximum_tick),
        free("seed"),
        range("floor", -coordinate_span, coordinate_span),
        count("trail", 0.0F, 3.0),
        count("burst", 0.0F, maximum_tick),
        range("stretch", 0.0F, 1.0F),
        count("phase", 0.0F, maximum_tick),
      ],
    },
    CommandSchema::{
      name: "track",
      summary: "defines or replaces a time track bound to an entity property",
      rule: "keys are [tick, x, y, z] with ticks non-negative, at most length and strictly increasing; start plus length stays within 5184000; a lampIntensity track needs a lamp on its target, a scatterIterations or scatterDiffusivity track a scatter field (iterations 0-64 whole steps, diffusivity 0-1); noise and spring values are validated over the whole range they can reach; relative tracks add to the absolute result",
      params: [
        needed(count("id", 1.0F, 64.0)),
        free("target"),
        choice("property", [
          "position", "scale", "rotation", "opacity", "emissive", "uvOffset", "roughness",
          "metallic", "transmission", "clearcoat", "color", "lampIntensity", "scatterIterations",
          "scatterDiffusivity", "cameraPosition", "cameraTarget", "lightPosition",
        ]),
        choice("kind", ["keys", "orbit", "spring", "noise"]),
        choice("mode", ["clamp", "loop", "pingpong"]),
        choice("interp", ["linear", "smooth"]),
        count("start", 0.0F, maximum_tick),
        needed(count("length", 1.0F, maximum_tick)),
        count("offset", -maximum_tick, maximum_tick),
        free("relative"),
        free("keys"),
        free("centre"),
        free("radii"),
        free("period"),
        free("phase"),
        free("yaw"),
        free("from"),
        free("to"),
        needed_when(range("omega", 0.0625F, 64.0F), "spring"),
        needed_when(range("damping", 0.0F, 4.0F), "spring"),
        free("base"),
        free("amplitude"),
        needed_when(above("frequency", 0.0F, 64.0F), "noise"),
        needed_when(count("octaves", 1.0F, 4.0), "noise"),
        free("seed"),
      ],
    },
    CommandSchema::{
      name: "environment",
      summary: "replaces the whole environment",
      rule: "replaces the whole set: keys you leave out return to their defaults",
      params: [
        range("exposure", 0.25F, 4.0F),
        count("ambientColor", 0.0F, 16_777_215.0),
        range("ambientIntensity", 0.0F, 2.0F),
        range("aoStrength", 0.0F, 1.0F),
        range("aoRadius", 0.0F, 4.0F),
        range("bloomStrength", 0.0F, 1.0F),
        range("bloomThreshold", 0.0F, 4.0F),
        range("gradeSaturation", 0.0F, 2.0F),
        range("gradeContrast", 0.0F, 2.0F),
        range("gradeVignette", 0.0F, 1.0F),
        range("gradeLift", -0.5F, 0.5F),
        range("gradeGamma", 0.25F, 4.0F),
        range("gradeGain", 0.0F, 2.0F),
        range("gradeTone", 0.0F, 1.0F),
        range("skyStrength", 0.0F, 1.0F),
        range("shadowSoftness", 0.0F, 1.0F),
        range("ssrStrength", 0.0F, 1.0F),
        choice("ambientModel", ["hemisphere", "sky"]),
        range("lampShadows", 0.0F, 1.0F),
      ],
    },
    CommandSchema::{
      name: "collider",
      summary: "declares an entity as a physics body for checkPhysics",
      rule: "deleting the entity needs a none collider first",
      params: [
        free("target"),
        choice("kind", ["box", "sphere", "none"]),
        free("isStatic"),
      ],
    },
    CommandSchema::{
      name: "camera",
      summary: "sets the camera: position, target",
      rule: "both positions within -16..16",
      params: [],
    },
    CommandSchema::{
      name: "cameraFocal",
      summary: "sets the camera and its focal length: position, target, focal",
      rule: "focal within 0.25..12",
      params: [],
    },
    CommandSchema::{
      name: "light",
      summary: "sets the key light: position, color",
      rule: "the position is within -16..16; the key light is the only shadow caster",
      params: [],
    },
    CommandSchema::{
      name: "buildMesh",
      summary: "builds a procedural mesh inside the engine",
      rule: "kinds: plane, box, sphere, cylinder, capsule, torus, lathe, tube, extrude, grid, merge, sdf, petal, ripple; at most 4096 vertices and 12288 indices; the same spec returns the mesh that already exists",
      params: [
        choice("kind", [
          "plane", "box", "sphere", "cylinder", "capsule", "torus", "lathe", "tube",
          "extrude", "grid", "merge", "sdf", "petal", "ripple",
        ]),
      ],
    },
  ]
}

///|
fn command_schema(name : String) -> CommandSchema? {
  for entry in api_schema() {
    if entry.name == name {
      return Some(entry)
    }
  }
  None
}

///|
fn schema_object(entry : CommandSchema) -> JsObject {
  let object = js_object_new()
  js_set(object, "name", to_js(entry.name))
  js_set(object, "summary", to_js(entry.summary))
  js_set(object, "rule", to_js(entry.rule))
  let params : Array[JsObject] = []
  for param in entry.params {
    let item = js_object_new()
    js_set(item, "name", to_js(param.name))
    if param.choices.length() > 0 {
      js_set(item, "choices", to_js(js_array_from(param.choices)))
    } else if bounded(param) {
      js_set(item, "low", to_js(param.low))
      js_set(item, "high", to_js(param.high))
      js_set(item, "openLow", to_js(param.open_low))
      js_set(item, "whole", to_js(param.whole))
      js_set(item, "vector", to_js(param.vector))
    }
    params.push(item)
  }
  js_set(object, "params", to_js(js_array_from(params)))
  object
}

///|
fn show_number(value : Float) -> String {
  let whole = value.to_int()
  if Float::from_int(whole) == value {
    "\{whole}"
  } else {
    "\{value}"
  }
}

///|
fn param_rule(param : Param) -> String {
  if param.choices.length() > 0 {
    "one of " + param.choices.join(", ")
  } else if param.whole {
    let low = show_number(param.low)
    let high = show_number(param.high)
    if param.open_low {
      "an integer above \{low} and at most \{high}"
    } else {
      "an integer from \{low} to \{high}"
    }
  } else {
    let low = show_number(param.low)
    let high = show_number(param.high)
    if param.open_low {
      "above \{low} and at most \{high}"
    } else {
      "from \{low} to \{high}"
    }
  }
}
