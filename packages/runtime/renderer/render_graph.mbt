///|
const RENDER_GRAPH_VERSION : Int32 = 2

///|
fn graph_mix(hash : UInt64, value : UInt64) -> UInt64 {
  (hash ^ value) * 10_995_951_162_821UL
}

///|
fn graph_pass(
  name : String,
  kind : String,
  draw_count : Int32,
  sample_count : Int32,
  load_op : String,
  store_op : String,
  attachments : String,
) -> JsObject {
  let pass = js_object_new()
  js_set(pass, "name", to_js(name))
  js_set(pass, "kind", to_js(kind))
  js_set(pass, "drawCount", to_js(draw_count))
  js_set(pass, "sampleCount", to_js(sample_count))
  js_set(pass, "loadOp", to_js(load_op))
  js_set(pass, "storeOp", to_js(store_op))
  js_set(pass, "attachments", to_js(attachments))
  pass
}

///|
fn lamp_shadow_count(plan : JsValue) -> Int32 {
  let environment = js_get(plan, "environment")
  if js_is_undefined(environment) || js_is_null(environment) {
    return 0
  }
  let lamp_shadows : Float = from_js(js_get(environment, "lampShadows"))
  if lamp_shadows > 0.0001 {
    js_array_length(js_get(plan, "lamps"))
  } else {
    0
  }
}

///|
// the fields that throw their shadow onto geometry: the pass that draws what
// the key light loses in them exists only when there is one
fn field_shadow_count(plan : JsValue) -> Int32 {
  let scatters = js_get(plan, "scatters")
  if js_is_undefined(scatters) || js_is_null(scatters) {
    return 0
  }
  let mut count = 0
  for index in 0..<js_array_length(scatters) {
    if js_float(js_array_get(scatters, index), "castShadow") > 0.0001F {
      count += 1
    }
  }
  count
}

///|
pub fn build_render_graph(plan : JsValue) -> JsObject {
  // the count, not the objects: reading the draws of a plan the engine made
  // would make an object per entity. A plan written by hand counts its draws
  let count = js_get(plan, "entityCount")
  let draw_count = if js_is_undefined(count) {
    js_array_length(js_get(plan, "draws"))
  } else {
    js_int(plan, "entityCount")
  }
  let revision = js_int(plan, "revision")
  let install_hash : UInt64 = from_js(js_get(plan, "installHash"))
  let width = js_int(plan, "width")
  let height = js_int(plan, "height")
  let selected_id = js_int(plan, "selectedId")
  let mut hash = 14_694_088_237_337_031_017UL
  hash = graph_mix(hash, RENDER_GRAPH_VERSION.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, revision.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, install_hash)
  hash = graph_mix(hash, width.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, height.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, selected_id.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, draw_count.reinterpret_as_uint().to_uint64())
  hash = graph_mix(hash, 1U.to_uint64())
  hash = graph_mix(hash, 2U.to_uint64())
  let lamp_count = lamp_shadow_count(plan)
  hash = graph_mix(hash, lamp_count.reinterpret_as_uint().to_uint64())
  let field_count = field_shadow_count(plan)
  hash = graph_mix(hash, field_count.reinterpret_as_uint().to_uint64())
  // the scene probe exists where a space-time structure stands and the scene
  // has something to show behind it: six faces of the opaque draws
  let structure = js_get(plan, "spaceTime")
  let probed = if (!js_is_null(structure) && !js_is_undefined(structure)) &&
    draw_count > 0 {
    1
  } else {
    0
  }
  hash = graph_mix(hash, probed.reinterpret_as_uint().to_uint64())
  let graph = js_object_new()
  js_set(graph, "version", to_js(RENDER_GRAPH_VERSION))
  js_set(graph, "revision", to_js(revision))
  js_set(graph, "installHashHex", to_js(js_string(plan, "installHashHex")))
  js_set(graph, "width", to_js(width))
  js_set(graph, "height", to_js(height))
  js_set(graph, "selectedId", to_js(selected_id))
  js_set(graph, "drawCount", to_js(draw_count))
  js_set(graph, "hashHex", to_js(hash_hex(hash)))
  let passes : Array[JsObject] = [
    graph_pass("shadow", "shadow", draw_count, 1, "clear", "store", "depth"),
  ]
  for lamp in 0..<lamp_count {
    let pass = graph_pass(
      "lampShadow\{lamp}",
      "lampShadow",
      draw_count,
      1,
      "clear",
      "store",
      "depth",
    )
    js_set(pass, "lamp", to_js(lamp))
    passes.push(pass)
  }
  if field_count > 0 {
    passes.push(
      graph_pass(
        "fieldShadow", "fieldShadow", field_count, 1, "clear", "store", "color",
      ),
    )
  }
  if probed > 0 {
    passes.push(
      graph_pass(
        "probe",
        "probe",
        draw_count * 6,
        1,
        "clear",
        "store",
        "color+depth",
      ),
    )
  }
  passes.push(
    graph_pass(
      "color", "color", draw_count, 4, "clear", "discard", "color+depth",
    ),
  )
  js_set(graph, "passes", to_js(js_array_from(passes)))
  graph
}
