///|
fn mesh_config(kind : String) -> JsObject {
  let config = js_object_new()
  js_set(config, "kind", to_js(kind))
  config
}

///|
fn point2(x : Float, y : Float) -> JsArray {
  js_array_from([x, y])
}

///|
fn point3(x : Float, y : Float, z : Float) -> JsArray {
  js_array_from([x, y, z])
}

///|
fn place_mesh(
  state : AppState,
  mesh : JsValue,
  position : Vec3F,
  rotation : Vec3F,
  color : Int32,
  metallic : Float,
  roughness : Float,
  emissive : Float,
  clearcoat~ : Float = 0.0F,
) -> Unit {
  let config = js_object_new()
  js_set(config, "meshId", js_get(mesh, "id"))
  js_set(config, "position", to_js(vec3_array(position)))
  js_set(config, "rotation", to_js(vec3_array(rotation)))
  js_set(config, "color", to_js(color))
  let spawned = call_engine(state, "spawnMesh", [to_js(config)])
  engine_do(state, "material", [
    js_get(spawned, "lastSpawned"),
    to_js(
      material_config(
        metallic,
        roughness,
        emissive,
        @core.PATTERN_SOLID,
        1.0F,
        clearcoat~,
      ),
    ),
  ])
}

///|
fn model_mesh(
  state : AppState,
  label : String,
  config : JsObject,
  report : JsObject,
) -> JsValue {
  let mesh = call_engine(state, "buildMesh", [to_js(config)])
  let summary = js_object_new()
  js_set(summary, "id", js_get(mesh, "id"))
  js_set(summary, "code", js_get(mesh, "code"))
  js_set(summary, "vertices", js_get(mesh, "vertexCount"))
  js_set(summary, "triangles", js_get(mesh, "triangles"))
  js_set(summary, "hash", js_get(mesh, "hashHex"))
  js_set(report, label, to_js(summary))
  mesh
}

///|
fn build_model_scene(state : AppState, report : JsObject) -> Unit {
  engine_do(state, "reset", [to_js(11)])
  let environment = js_object_new()
  js_set(environment, "shadowSoftness", to_js(0.5))
  engine_do(state, "environment", [to_js(environment)])
  let back = -1.9F
  let front = 1.9F
  let floor = -0.75F
  let terrain = mesh_config("grid")
  js_set(terrain, "columns", to_js(37))
  js_set(terrain, "rows", to_js(35))
  js_set(terrain, "width", to_js(18.0F))
  js_set(terrain, "depth", to_js(17.0F))
  js_set(terrain, "heightScale", to_js(0.22F))
  let heights : Array[Float] = []
  for row in 0..<35 {
    for column in 0..<37 {
      let ridge = @math.sin(column.to_double() * 0.42) *
        @math.cos(row.to_double() * 0.55)
      let swell = @math.sin((column.to_double() + row.to_double()) * 0.21)
      heights.push(Float::from_double(ridge * 0.6 + swell * 0.4))
    }
  }
  js_set(terrain, "heights", to_js(js_array_from(heights)))
  let ground = model_mesh(state, "terrain", terrain, report)
  place_mesh(
    state,
    ground,
    Vec3F::{ x: 0.0F, y: floor, z: 0.0F, },
    Vec3F::zero(),
    0x33473A,
    0.0F,
    0.95F,
    0.0F,
  )
  let sphere = mesh_config("sphere")
  js_set(sphere, "radius", to_js(0.78F))
  js_set(sphere, "segments", to_js(48))
  js_set(sphere, "rings", to_js(24))
  place_mesh(
    state,
    model_mesh(state, "sphere", sphere, report),
    Vec3F::{ x: -7.6F, y: floor + 0.8F, z: back, },
    Vec3F::zero(),
    0xE3E9F0,
    0.9F,
    0.16F,
    0.0F,
  )
  let capsule = mesh_config("capsule")
  js_set(capsule, "radius", to_js(0.42F))
  js_set(capsule, "length", to_js(1.0F))
  js_set(capsule, "segments", to_js(36))
  js_set(capsule, "capSegments", to_js(10))
  place_mesh(
    state,
    model_mesh(state, "capsule", capsule, report),
    Vec3F::{ x: -4.6F, y: floor + 0.5F, z: back, },
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.95F, },
    0x79D8FF,
    0.1F,
    0.22F,
    0.05F,
    clearcoat=0.6F,
  )
  let cone = mesh_config("cylinder")
  js_set(cone, "radiusBottom", to_js(0.8F))
  js_set(cone, "radiusTop", to_js(0.0F))
  js_set(cone, "height", to_js(1.7F))
  js_set(cone, "segments", to_js(40))
  place_mesh(
    state,
    model_mesh(state, "cone", cone, report),
    Vec3F::{ x: -1.7F, y: floor + 0.85F, z: back, },
    Vec3F::zero(),
    0xFFB86B,
    0.05F,
    0.5F,
    0.0F,
  )
  let torus = mesh_config("torus")
  js_set(torus, "majorRadius", to_js(0.68F))
  js_set(torus, "minorRadius", to_js(0.27F))
  js_set(torus, "majorSegments", to_js(48))
  js_set(torus, "minorSegments", to_js(20))
  place_mesh(
    state,
    model_mesh(state, "torus", torus, report),
    Vec3F::{ x: 1.5F, y: floor + 0.9F, z: back, },
    Vec3F::{ x: 0.4F, y: 0.3F, z: 0.0F, },
    0xFF7AA2,
    0.15F,
    0.2F,
    0.06F,
  )
  let vase = mesh_config("lathe")
  js_set(vase, "segments", to_js(48))
  js_set(
    vase,
    "profile",
    to_js(
      js_array_from([
        point2(0.0F, -0.8F),
        point2(0.42F, -0.76F),
        point2(0.68F, -0.25F),
        point2(0.52F, 0.3F),
        point2(0.3F, 0.6F),
        point2(0.36F, 0.88F),
        point2(0.5F, 1.0F),
      ]),
    ),
  )
  place_mesh(
    state,
    model_mesh(state, "vase", vase, report),
    Vec3F::{ x: 4.7F, y: floor + 0.8F, z: back, },
    Vec3F::zero(),
    0x9CF27D,
    0.05F,
    0.12F,
    0.0F,
    clearcoat=0.8F,
  )
  let prism = mesh_config("cylinder")
  js_set(prism, "radiusBottom", to_js(0.62F))
  js_set(prism, "radiusTop", to_js(0.62F))
  js_set(prism, "height", to_js(1.25F))
  js_set(prism, "segments", to_js(6))
  place_mesh(
    state,
    model_mesh(state, "hexagonal prism", prism, report),
    Vec3F::{ x: 7.6F, y: floor + 0.65F, z: back, },
    Vec3F::{ x: 0.0F, y: 0.5F, z: 0.0F, },
    0x55DDFF,
    0.3F,
    0.28F,
    0.0F,
  )
  let pipe = mesh_config("tube")
  js_set(pipe, "radius", to_js(0.19F))
  js_set(pipe, "segments", to_js(18))
  js_set(pipe, "caps", to_js(1))
  js_set(
    pipe,
    "path",
    to_js(
      js_array_from([
        point3(-0.8F, -0.45F, 0.1F),
        point3(-0.3F, -0.45F, 0.1F),
        point3(0.1F, 0.1F, -0.1F),
        point3(0.6F, 0.1F, -0.1F),
        point3(0.7F, 0.7F, 0.0F),
      ]),
    ),
  )
  place_mesh(
    state,
    model_mesh(state, "pipe", pipe, report),
    Vec3F::{ x: -7.0F, y: floor + 0.5F, z: front, },
    Vec3F::zero(),
    0xFFD166,
    0.7F,
    0.3F,
    0.0F,
  )
  let star : Array[JsArray] = []
  for index in 0..<16 {
    let angle = index.to_double() * 6.283185307179586 / 16.0
    let radius = if index % 2 == 0 { 0.95 } else { 0.55 }
    star.push(
      point2(
        Float::from_double(@math.cos(angle) * radius),
        Float::from_double(@math.sin(angle) * radius),
      ),
    )
  }
  let tile = mesh_config("extrude")
  js_set(tile, "height", to_js(0.22F))
  js_set(tile, "polygon", to_js(js_array_from(star)))
  place_mesh(
    state,
    model_mesh(state, "star tile", tile, report),
    Vec3F::{ x: -3.9F, y: floor + 0.4F, z: front, },
    Vec3F::{ x: 1.5707964F, y: 0.0F, z: 0.0F, },
    0xF4A261,
    0.45F,
    0.25F,
    0.0F,
  )
  let pebble = mesh_config("sdf")
  js_set(pebble, "resolution", to_js(36))
  js_set(
    pebble,
    "bounds",
    to_js(
      js_array_from([point3(-1.3F, -1.3F, -1.3F), point3(1.3F, 1.3F, 1.3F)]),
    ),
  )
  js_set(
    pebble,
    "program",
    to_js(
      js_array_from([
        to_js(shape_step("sphere", "radius", 0.6F, -0.28F, 0.0F, 0.0F)),
        to_js(shape_step("sphere", "radius", 0.42F, 0.36F, 0.16F, 0.12F)),
        to_js(amount_step("smoothUnion", 0.35F)),
        to_js(shape_step("cylinder", "radius", 0.17F, 0.1F, 0.12F, 0.0F)),
        to_js("subtract"),
      ]),
    ),
  )
  place_mesh(
    state,
    model_mesh(state, "implicit pebble", pebble, report),
    Vec3F::{ x: -0.9F, y: floor + 0.75F, z: front, },
    Vec3F::zero(),
    0xC9A7FF,
    0.05F,
    0.18F,
    0.04F,
    clearcoat=0.5F,
  )
  let unit_box = mesh_config("box")
  js_set(unit_box, "width", to_js(0.9F))
  js_set(unit_box, "height", to_js(0.5F))
  js_set(unit_box, "depth", to_js(0.5F))
  let box = model_mesh(state, "box", unit_box, report)
  let pin = mesh_config("cylinder")
  js_set(pin, "radiusBottom", to_js(0.14F))
  js_set(pin, "radiusTop", to_js(0.14F))
  js_set(pin, "height", to_js(0.9F))
  js_set(pin, "segments", to_js(20))
  let pin_mesh = model_mesh(state, "pin", pin, report)
  let merged = mesh_config("merge")
  js_set(
    merged,
    "parts",
    to_js(
      js_array_from([
        to_js(part_step(box, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F)),
        to_js(part_step(box, 0.95F, 0.0F, 0.0F, 1.0F, 0.0F, 1.5707964F)),
        to_js(part_step(pin_mesh, 0.5F, 0.45F, 0.0F, 0.0F, 0.0F, 0.0F)),
      ]),
    ),
  )
  place_mesh(
    state,
    model_mesh(state, "merged part", merged, report),
    Vec3F::{ x: 2.1F, y: floor + 0.5F, z: front, },
    Vec3F::{ x: 0.0F, y: -0.5F, z: 0.0F, },
    0x66AAFF,
    0.6F,
    0.3F,
    0.0F,
  )
  let ring = mesh_config("torus")
  js_set(ring, "majorRadius", to_js(0.62F))
  js_set(ring, "minorRadius", to_js(0.2F))
  js_set(ring, "majorSegments", to_js(12))
  js_set(ring, "minorSegments", to_js(12))
  place_mesh(
    state,
    model_mesh(state, "faceted ring", ring, report),
    Vec3F::{ x: 5.6F, y: floor + 0.85F, z: front, },
    Vec3F::{ x: 0.55F, y: 0.0F, z: 0.0F, },
    0xFF6F91,
    0.2F,
    0.16F,
    0.08F,
  )
  engine_do(state, "camera", [
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 4.2F, z: 10.2F, })),
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: 0.0F, z: -0.6F, })),
  ])
  engine_do(state, "light", [
    to_js(vec3_array(Vec3F::{ x: -5.0F, y: 9.0F, z: 6.0F, })),
    to_js(0xFFF1D6),
  ])
}

///|
fn shape_step(
  op : String,
  key : String,
  radius : Float,
  x : Float,
  y : Float,
  z : Float,
) -> JsObject {
  let step = js_object_new()
  js_set(step, "op", to_js(op))
  js_set(step, key, to_js(radius))
  js_set(step, "position", to_js(vec3_array(Vec3F::{ x, y, z, })))
  step
}

///|
fn amount_step(op : String, amount : Float) -> JsObject {
  let step = js_object_new()
  js_set(step, "op", to_js(op))
  js_set(step, "k", to_js(amount))
  step
}

///|
fn part_step(
  mesh : JsValue,
  x : Float,
  y : Float,
  z : Float,
  rx : Float,
  ry : Float,
  rz : Float,
) -> JsObject {
  let part = js_object_new()
  js_set(part, "meshId", js_get(mesh, "id"))
  js_set(part, "position", to_js(vec3_array(Vec3F::{ x, y, z, })))
  js_set(part, "rotation", to_js(vec3_array(Vec3F::{ x: rx, y: ry, z: rz, })))
  part
}

///|
fn run_modeling_demo(state : AppState) -> JsValue {
  let report = js_object_new()
  ignore(transact(state, fn() -> Unit { build_model_scene(state, report) }))
  ignore(draw_state(state, false))
  let observation = call_engine(state, "observe", [])
  let totals = js_object_new()
  js_set(totals, "entities", js_get(observation, "entityCount"))
  js_set(totals, "meshes", to_js(js_array_length(to_js(report))))
  let mut vertices = 0
  let mut triangles = 0
  let lines : Array[String] = []
  for
    label in [
      "terrain", "sphere", "capsule", "cone", "torus", "vase", "hexagonal prism",
      "pipe", "star tile", "implicit pebble", "box", "pin", "merged part", "faceted ring",
    ] {
    let entry = js_get(to_js(report), label)
    if js_is_undefined(entry) {
      continue
    }
    vertices += js_int(entry, "vertices")
    triangles += js_int(entry, "triangles")
    lines.push(
      "\{label}  #\{js_int(entry, "id")}  \{js_int(entry, "vertices")} 顶点  \{js_int(entry, "triangles")} 三角形  \{js_string(entry, "hash")}",
    )
  }
  js_set(totals, "vertices", to_js(vertices))
  js_set(totals, "triangles", to_js(triangles))
  let mut text = "\{lines.length()} 个网格  \{vertices} 顶点  \{triangles} 三角形"
  for line in lines {
    text += "\n\{line}"
  }
  dom_set_text(state.model_text, text)
  to_js(totals)
}
