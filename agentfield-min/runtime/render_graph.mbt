///|
const RENDER_GRAPH_VERSION : Int32 = 1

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
#export_name("build_render_graph")
pub fn build_render_graph(plan : JsValue) -> JsObject {
  let draw_count = js_array_length(js_get(plan, "draws"))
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
  let graph = js_object_new()
  js_set(graph, "version", to_js(RENDER_GRAPH_VERSION))
  js_set(graph, "revision", to_js(revision))
  js_set(graph, "installHashHex", to_js(js_string(plan, "installHashHex")))
  js_set(graph, "width", to_js(width))
  js_set(graph, "height", to_js(height))
  js_set(graph, "selectedId", to_js(selected_id))
  js_set(graph, "drawCount", to_js(draw_count))
  js_set(graph, "hashHex", to_js(hash_hex(hash)))
  js_set(
    graph,
    "passes",
    to_js(
      js_array_from([
        graph_pass("shadow", "shadow", draw_count, 1, "clear", "store", "depth"),
        graph_pass(
          "color", "color", draw_count, 4, "clear", "discard", "color+depth",
        ),
      ]),
    ),
  )
  graph
}
