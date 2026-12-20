///|
fn readiness_entry(
  ruler : String,
  status : String,
  detail : String,
) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "ruler", to_js(ruler))
  js_set(entry, "status", to_js(status))
  js_set(entry, "detail", to_js(detail))
  entry
}

///|
fn readiness_mesh_topology(
  state : EngineState,
  mesh : JsValue,
) -> (Bool, Bool, Bool, Bool) {
  let id = js_int(mesh, "id")
  let count = wasm_mesh_topology_report(state.exports, id)
  if count < 0 {
    return (false, false, false, false)
  }
  let view = memory_data_view(
    state.memory,
    wasm_model_address(state.exports),
    count * 4,
  )
  (
    view_i32(view, 8 * 4) == 1,
    view_i32(view, 9 * 4) == 1,
    // no edge run twice the same way
    view_i32(view, 10 * 4) == 0,
    // no triangle with two corners at one place
    view_i32(view, 12 * 4) == 0,
  )
}

///|
fn readiness_uv_overlaps(mesh : JsValue) -> Bool {
  let vertices = js_get(mesh, "vertices")
  let count = js_int(mesh, "vertexCount")
  let indices = js_get(mesh, "indices")
  let stride = if count > 0 { js_array_length(vertices) / count } else { 0 }
  if stride < 8 || count == 0 {
    return false
  }
  let parent : Array[Int32] = []
  for index in 0..<count {
    parent.push(index)
  }
  let find = fn(start : Int32) -> Int32 {
    let mut index = start
    while parent[index] != index {
      parent[index] = parent[parent[index]]
      index = parent[index]
    }
    index
  }
  for triangle in 0..<(js_array_length(indices) / 3) {
    let a = js_whole(js_array_get(indices, triangle * 3))
    let b = js_whole(js_array_get(indices, triangle * 3 + 1))
    let c = js_whole(js_array_get(indices, triangle * 3 + 2))
    let ra = find(a)
    let rb = find(b)
    if ra != rb {
      parent[rb] = ra
    }
    let rc = find(c)
    let rd = find(a)
    if rc != rd {
      parent[rd] = rc
    }
  }
  let boxes : Array[Array[Float]] = []
  for vertex in 0..<count {
    let root = find(vertex)
    let mut chart = -1
    for index in 0..<boxes.length() {
      if boxes[index][4] == Float::from_int(root) {
        chart = index
      }
    }
    if chart < 0 {
      chart = boxes.length()
      boxes.push([1.0e9F, 1.0e9F, -1.0e9F, -1.0e9F, Float::from_int(root)])
    }
    let u = js_float_or(js_array_get(vertices, vertex * stride + 6), 0.0F)
    let v = js_float_or(js_array_get(vertices, vertex * stride + 7), 0.0F)
    if u < boxes[chart][0] {
      boxes[chart][0] = u
    }
    if v < boxes[chart][1] {
      boxes[chart][1] = v
    }
    if u > boxes[chart][2] {
      boxes[chart][2] = u
    }
    if v > boxes[chart][3] {
      boxes[chart][3] = v
    }
  }
  for first in 0..<boxes.length() {
    for second in (first + 1)..<boxes.length() {
      let a = boxes[first]
      let b = boxes[second]
      if a[0] < b[2] - 0.0001F &&
        b[0] < a[2] - 0.0001F &&
        a[1] < b[3] - 0.0001F &&
        b[1] < a[3] - 0.0001F {
        return true
      }
    }
  }
  false
}

///|
// the worst relative area stretch of a mesh as installed, and whether the uv square gives
// its charts area, read once for every content a mesh has: the reading is a function of the
// mesh alone, and a mesh which changes every tick would otherwise be read every tick
fn readiness_mesh_stretch(state : EngineState, mesh : JsValue) -> (Float, Bool) {
  let hash = js_string(mesh, "hashHex")
  match state.uv_stretches.get(hash) {
    Some(value) => value
    None => {
      let vertex_count = js_int(mesh, "vertexCount")
      let source = js_get(mesh, "vertices")
      let vertices : Array[Float] = []
      for index in 0..<(vertex_count * 8) {
        vertices.push(js_float_or(js_array_get(source, index), 0.0F))
      }
      let index_source = js_get(mesh, "indices")
      let indices : Array[Int32] = []
      for index in 0..<js_array_length(index_source) {
        indices.push(js_whole(js_array_get(index_source, index)))
      }
      let value = uv_mesh_area_stretch(vertices, indices, vertex_count)
      if state.uv_stretches.length() >= 256 {
        state.uv_stretches = Map([])
      }
      state.uv_stretches[hash] = value
      value
    }
  }
}

///|
fn readiness_state(
  state : EngineState,
  manifest : InstallManifest,
  plan : RenderPlan,
  budget : Int32,
  stretch_budget : Float,
) -> JsArray {
  let meshes = to_js(manifest.meshes)
  let mesh_count = js_array_length(meshes)
  let draws = to_js(plan.draws)
  let draw_count = js_array_length(draws)
  let entries = js_array_new()
  let mut manifold = true
  let mut watertight = true
  let mut wound = true
  let mut whole = true
  let mut uv_ok = true
  let mut stretched = false
  let mut stretched_id = 0
  let mut stretched_by = 1.0F
  let mut worst_stretch = 1.0F
  let mut budget_ok = true
  let vertex_limit = @core.budget_mesh_vertices(budget)
  let index_limit = @core.budget_mesh_indices(budget)
  for index in 0..<mesh_count {
    let mesh = js_array_get(meshes, index)
    let (is_watertight, is_manifold, is_wound, is_whole) = readiness_mesh_topology(
      state, mesh,
    )
    if !is_watertight {
      watertight = false
    }
    if !is_manifold {
      manifold = false
    }
    if !is_wound {
      wound = false
    }
    if !is_whole {
      whole = false
    }
    if !uv_ok || readiness_uv_overlaps(mesh) {
      uv_ok = false
    }
    if stretch_budget > 0.0F {
      let (stretch, domain) = readiness_mesh_stretch(state, mesh)
      if stretch > worst_stretch {
        worst_stretch = stretch
      }
      if domain && stretch > stretch_budget && !stretched {
        stretched = true
        stretched_id = js_int(mesh, "id")
        stretched_by = stretch
      } else if !domain {
        stretched = true
        stretched_id = js_int(mesh, "id")
        stretched_by = 0.0F
      }
    }
    if js_int(mesh, "vertexCount") > vertex_limit ||
      js_int(mesh, "indexCount") > index_limit {
      budget_ok = false
    }
  }
  let no_meshes = mesh_count == 0
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "topology",
        if no_meshes {
          "not-applicable"
        } else if manifold && watertight && wound && whole {
          "present"
        } else {
          "missing"
        },
        if no_meshes {
          "no meshes to report"
        } else if manifold && watertight && wound && whole {
          "every mesh is a closed manifold whose faces agree in winding, with no triangle without area"
        } else if !manifold {
          "a mesh has a non-manifold edge (more than two faces) or a place with two fans of faces"
        } else if !wound {
          "a mesh has an edge two faces run the same way: a face is wound against its neighbours"
        } else if !whole {
          "a mesh has triangles with two corners at one place"
        } else {
          "a mesh has boundary edges; it is open rather than watertight"
        },
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "faceBudget",
        if no_meshes {
          "not-applicable"
        } else if budget_ok {
          "present"
        } else {
          "missing"
        },
        if no_meshes {
          "no meshes to report"
        } else if budget_ok {
          "every mesh fits the \{@core.budget_name(budget)} vertex and index budget"
        } else {
          "a mesh is over the \{@core.budget_name(budget)} vertex or index budget (AF318)"
        },
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "uv",
        if no_meshes {
          "not-applicable"
        } else if uv_ok && !stretched {
          "present"
        } else {
          "missing"
        },
        if no_meshes {
          "no meshes to report"
        } else if !uv_ok {
          "two parts of one mesh overlap in the uv square; run unwrap or build with uvLayout atlas"
        } else if stretched_by <= 0.0F {
          "mesh \{stretched_id} has a chart the uv square gives no area to; run unwrap on it"
        } else if stretched {
          "mesh \{stretched_id} has a chart stretched \{uv_show(stretched_by)} times, over the stretch budget \{uv_show(stretch_budget)}; run unwrap on it with stretchBudget"
        } else if stretch_budget > 0.0F {
          "no two vertex-connected charts share uv space, and no chart stretches more than the budget \{uv_show(stretch_budget)} (the worst \{uv_show(worst_stretch)})"
        } else {
          "no two vertex-connected charts share uv space; unwrap or an atlas layout supplies the parameter domain"
        },
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "pbr",
        if draw_count == 0 {
          "not-applicable"
        } else {
          "present"
        },
        if draw_count == 0 {
          "no entities to shade"
        } else {
          "material parameters are per entity and lighting is evaluated from the light and environment, not baked into the base colour"
        },
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "engineImport", "present", "the scene was built through the engine's typed commands and lint ran on its manifest",
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "lod", "not-applicable", "this version has one draw level; no LOD command exists",
      ),
    ),
  )
  let mut rigged = false
  for index in 0..<draw_count {
    if js_int(js_array_get(draws, index), "boneBase") >= 0 {
      rigged = true
    }
  }
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "rigging",
        if rigged {
          "present"
        } else {
          "not-applicable"
        },
        if rigged {
          "at least one draw carries a bone palette"
        } else {
          "no skinned mesh is in the scene"
        },
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "editable", "present", "geometry, material and the skeleton are typed engine objects, and revisions can be rolled back",
      ),
    ),
  )
  js_array_push(
    entries,
    to_js(
      readiness_entry(
        "physicsMetadata", "not-applicable", "colliders are advisory and carry no mass or friction; checkPhysics reads the ones declared",
      ),
    ),
  )
  entries
}

///|
// a stretch or a budget in three significant digits
fn uv_show(value : Float) -> String {
  let (digits, places) = if value < 10.0F {
    (100.0F, 2)
  } else if value < 100.0F {
    (10.0F, 1)
  } else {
    (1.0F, 0)
  }
  let scaled = (value * digits).round().to_int()
  let unit = if places == 2 { 100 } else if places == 1 { 10 } else { 1 }
  if places == 0 {
    "\{scaled}"
  } else {
    let rest = scaled % unit
    let padded = if places == 2 && rest < 10 { "0\{rest}" } else { "\{rest}" }
    "\{scaled / unit}.\{padded}"
  }
}
