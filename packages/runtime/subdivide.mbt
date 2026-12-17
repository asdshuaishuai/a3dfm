///|
// Catmull-Clark subdivision of an existing mesh. The faces of the built-in
// builders are triangles: a triangle is a valid Catmull-Clark face, and every
// step turns each n-gon into n quads. The new mesh is a normal store mesh;
// the quad count rides beside it for meshTopology and for editing later.

///|
fn subdivide_state(state : EngineState, value : JsValue) -> MeshBuildResult {
  let config = config_object(value)
  let mesh_id = cfg_int(config, "meshId", 0)
  let levels = cfg_int(config, "levels", 1)
  if mesh_id == outside_every_range ||
    levels == outside_every_range ||
    levels < 1 ||
    levels > 3 {
    state.last_code = @core.ERR_INVALID_VALUE
    return mesh_build_failure(@core.ERR_INVALID_VALUE)
  }
  let id = wasm_mesh_subdivide(state.exports, mesh_id, levels)
  if id <= 0 {
    state.last_code = id
    return mesh_build_failure(id)
  }
  cache_built_mesh(state, id)
  let info = mesh_info_state(state, id)
  if info.vertexCount > asset_mesh_vertices(state) ||
    info.indexCount > asset_mesh_indices(state) {
    ignore(wasm_mesh_release(state.exports, id))
    state.last_code = @core.ERR_CAPACITY
    return mesh_build_failure(@core.ERR_CAPACITY)
  }
  state.last_code = 0
  info
}

///|
fn mesh_topology_state(state : EngineState, value : JsValue) -> JsValue {
  let id = js_int_or(value, outside_every_range)
  let object = js_object_new()
  if id == outside_every_range || id < 1 {
    state.last_code = @core.ERR_INVALID_VALUE
    js_set(object, "code", to_js(@core.ERR_INVALID_VALUE))
    return to_js(object)
  }
  let count = wasm_mesh_topology_report(state.exports, id)
  if count < 0 {
    state.last_code = count
    js_set(object, "code", to_js(count))
    return to_js(object)
  }
  let view = memory_data_view(
    state.memory,
    wasm_model_address(state.exports),
    count * 4,
  )
  let word = fn(index : Int32) -> Int32 { view_i32(view, index * 4) }
  let vertices = word(0)
  let triangles = word(1)
  let quads = word(2)
  let other_faces = if triangles >= 2 * quads {
    triangles - 2 * quads
  } else {
    0
  }
  let face_total = quads + other_faces
  let quad_ratio = if face_total > 0 {
    Float::from_int(quads) / Float::from_int(face_total)
  } else {
    0.0F
  }
  let valence_average = if vertices > 0 {
    Float::from_int(word(7)) / Float::from_int(vertices)
  } else {
    0.0F
  }
  js_set(object, "code", to_js(0))
  js_set(object, "vertices", to_js(vertices))
  js_set(object, "triangles", to_js(triangles))
  js_set(object, "quads", to_js(quads))
  js_set(object, "edges", to_js(word(3)))
  js_set(object, "boundaryEdges", to_js(word(4)))
  js_set(object, "nonManifoldEdges", to_js(word(5)))
  js_set(object, "valenceMax", to_js(word(6)))
  js_set(object, "valenceAverage", to_js(valence_average))
  js_set(object, "watertight", to_js(word(8) == 1))
  js_set(object, "manifold", to_js(word(9) == 1))
  js_set(object, "windingConflicts", to_js(word(10)))
  js_set(object, "nonManifoldVertices", to_js(word(11)))
  js_set(object, "degenerateTriangles", to_js(word(12)))
  js_set(object, "sliverTriangles", to_js(word(13)))
  js_set(object, "worstQuality", to_js(view_f32(view, 14 * 4)))
  js_set(object, "components", to_js(word(15)))
  js_set(object, "closedComponents", to_js(word(16)))
  js_set(object, "genus", to_js(word(17)))
  js_set(object, "signedVolume", to_js(view_f32(view, 18 * 4)))
  js_set(object, "tolerance", to_js(view_f32(view, 19 * 4)))
  js_set(object, "quadRatio", to_js(quad_ratio))
  state.last_code = 0
  to_js(object)
}

///|
fn register_subdivide(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "subdivide",
    to_js(fn(value : JsValue) -> MeshBuildResult {
      note_config(state, "subdivide", value)
      mesh_tool_result(api, state, "subdivide", subdivide_state(state, value))
    }),
  )
  js_set(
    api,
    "meshTopology",
    to_js(fn(value : JsValue) -> JsValue {
      note_config(state, "meshTopology", js_undefined())
      let result = mesh_topology_state(state, value)
      sync_last_code(api, state)
      result
    }),
  )
}
