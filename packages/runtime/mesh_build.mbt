///|
fn cfg_fixed(config : JsObject, key : String, default : Float) -> Int32 {
  fixed(js_float_or(js_get(to_js(config), key), default))
}

///|
fn cfg_int(config : JsObject, key : String, default : Int32) -> Int32 {
  js_int_or(js_get(to_js(config), key), default)
}

///|
// A flag is 0 or 1, or the boolean that reads the same. Anything else stays the
// reserved word, which the spec then refuses: until 2026-12-17 another whole
// number read as on, which the schema's "an integer from 0 to 1" never said.
fn cfg_flag(config : JsObject, key : String, default : Int32) -> Int32 {
  let value = cfg_int(config, key, default)
  if value == outside_every_range || value < 0 || value > 1 {
    outside_every_range
  } else {
    value
  }
}

///|
fn nested_numbers(value : JsValue, item : Int32) -> Result[Array[Float], Int32] {
  if !js_is_array(value) || js_array_length(value) == 0 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let flat : Array[Float] = []
  for index in 0..<js_array_length(value) {
    let point = js_array_get(value, index)
    if !js_is_array(point) || js_array_length(point) != item {
      return Err(@core.ERR_INVALID_VALUE)
    }
    for component in 0..<item {
      flat.push(from_js(js_array_get(point, component)))
    }
  }
  Ok(flat)
}

///|
fn line_points(value : JsValue) -> Result[Array[Float], Int32] {
  if !js_is_array(value) || js_array_length(value) == 0 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let first = js_array_get(value, 0)
  if js_is_array(first) {
    nested_numbers(value, 3)
  } else {
    let numbers = js_numbers(value)
    if numbers.length() < 6 || numbers.length() % 3 != 0 {
      Err(@core.ERR_INVALID_VALUE)
    } else {
      Ok(numbers)
    }
  }
}

///|
fn mesh_topology_name(code : Int32) -> String {
  if code == @core.MESH_TOPOLOGY_LINES {
    "lines"
  } else if code == @core.MESH_TOPOLOGY_LINE_STRIP {
    "line-strip"
  } else {
    "triangles"
  }
}

///|
fn required(config : JsObject, key : String) -> Result[JsValue, Int32] {
  let value = js_get(to_js(config), key)
  if js_is_undefined(value) || js_is_null(value) {
    Err(@core.ERR_INVALID_VALUE)
  } else {
    Ok(value)
  }
}

///|
fn merge_parts(value : JsValue) -> Result[Array[Float], Int32] {
  if !js_is_array(value) || js_array_length(value) == 0 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let flat : Array[Float] = []
  for index in 0..<js_array_length(value) {
    let part = config_object(js_array_get(value, index))
    let mesh_id = cfg_int(part, "meshId", 0)
    if mesh_id < 1 {
      return Err(@core.ERR_INVALID_VALUE)
    }
    let position = config_vec3(part, "position", Vec3F::zero())
    let scale = config_vec3(part, "scale", Vec3F::one())
    let rotation = config_vec3(part, "rotation", Vec3F::zero())
    flat.push(Float::from_int(mesh_id))
    for
      value in [
        fixed(position.x),
        fixed(position.y),
        fixed(position.z),
        fixed(scale.x),
        fixed(scale.y),
        fixed(scale.z),
        fixed(rotation.x),
        fixed(rotation.y),
        fixed(rotation.z),
      ] {
      flat.push(Float::from_int(value))
    }
  }
  Ok(flat)
}

///|
fn mesh_build_spec(
  value : JsValue,
) -> Result[(Int32, FixedArray[Int32], Array[Float]), Int32] {
  let config = config_object(value)
  let kind_name = js_string_or(js_get(to_js(config), "kind"), "")
  let params = FixedArray::makei(@core.MESH_BUILD_PARAM_WORDS, fn(
    _ : Int32,
  ) -> Int32 {
    0
  })
  let data : Array[Float] = []
  let uv_layout = js_string_or(js_get(to_js(config), "uvLayout"), "legacy")
  if uv_layout != "legacy" && uv_layout != "atlas" {
    return Err(@core.ERR_INVALID_VALUE)
  }
  if uv_layout == "atlas" && kind_name != "box" && kind_name != "cylinder" {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let kind = match kind_name {
    "plane" => {
      params[0] = cfg_fixed(config, "width", 1.0F)
      params[1] = cfg_fixed(config, "depth", 1.0F)
      params[2] = cfg_int(config, "segmentsX", 1)
      params[3] = cfg_int(config, "segmentsZ", 1)
      @core.MESH_PLANE
    }
    "box" => {
      params[0] = cfg_fixed(config, "width", 1.0F)
      params[1] = cfg_fixed(config, "height", 1.0F)
      params[2] = cfg_fixed(config, "depth", 1.0F)
      params[3] = cfg_int(config, "segmentsX", 1)
      params[4] = cfg_int(config, "segmentsY", 1)
      params[5] = cfg_int(config, "segmentsZ", 1)
      if uv_layout == "atlas" {
        params[15] = 1
      }
      @core.MESH_BOX
    }
    "sphere" => {
      params[0] = cfg_fixed(config, "radius", 0.5F)
      params[1] = cfg_int(config, "segments", 32)
      params[2] = cfg_int(config, "rings", 16)
      @core.MESH_SPHERE
    }
    "cylinder" => {
      params[0] = cfg_fixed(config, "radiusBottom", 0.5F)
      params[1] = cfg_fixed(config, "radiusTop", 0.5F)
      params[2] = cfg_fixed(config, "height", 1.0F)
      params[3] = cfg_int(config, "segments", 32)
      params[4] = cfg_int(config, "rows", 1)
      params[5] = cfg_flag(config, "caps", 1)
      if uv_layout == "atlas" {
        params[15] = 1
      }
      @core.MESH_CYLINDER
    }
    "capsule" => {
      params[0] = cfg_fixed(config, "radius", 0.5F)
      params[1] = cfg_fixed(config, "length", 1.0F)
      params[2] = cfg_int(config, "segments", 32)
      params[3] = cfg_int(config, "capSegments", 8)
      @core.MESH_CAPSULE
    }
    "torus" => {
      params[0] = cfg_fixed(config, "majorRadius", 0.75F)
      params[1] = cfg_fixed(config, "minorRadius", 0.25F)
      params[2] = cfg_int(config, "majorSegments", 32)
      params[3] = cfg_int(config, "minorSegments", 12)
      @core.MESH_TORUS
    }
    "lathe" => {
      params[0] = cfg_int(config, "segments", 32)
      params[1] = cfg_fixed(config, "sweep", 0.0F)
      params[2] = cfg_flag(config, "caps", 0)
      let profile = match
        nested_numbers(
          match required(config, "profile") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
          2,
        ) {
        Ok(points) => points
        Err(code) => return Err(code)
      }
      for value in profile {
        data.push(value)
      }
      @core.MESH_LATHE
    }
    "tube" => {
      params[0] = cfg_fixed(config, "radius", 0.1F)
      params[1] = cfg_int(config, "segments", 12)
      params[2] = cfg_flag(config, "closed", 0)
      params[3] = cfg_flag(config, "caps", 0)
      params[4] = cfg_int(config, "subdivide", 0)
      params[5] = cfg_flag(config, "miter", 0)
      let path = match
        nested_numbers(
          match required(config, "path") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
          3,
        ) {
        Ok(points) => points
        Err(code) => return Err(code)
      }
      for value in path {
        data.push(value)
      }
      @core.MESH_TUBE
    }
    "extrude" => {
      params[0] = cfg_fixed(config, "height", 1.0F)
      let polygon = match
        nested_numbers(
          match required(config, "polygon") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
          2,
        ) {
        Ok(points) => points
        Err(code) => return Err(code)
      }
      for value in polygon {
        data.push(value)
      }
      @core.MESH_EXTRUDE
    }
    "grid" => {
      params[0] = cfg_int(config, "columns", 2)
      params[1] = cfg_int(config, "rows", 2)
      params[2] = cfg_fixed(config, "width", 1.0F)
      params[3] = cfg_fixed(config, "depth", 1.0F)
      params[4] = cfg_fixed(config, "heightScale", 1.0F)
      let heights = js_numbers(
        match required(config, "heights") {
          Ok(value) => value
          Err(code) => return Err(code)
        },
      )
      if heights.length() != params[0] * params[1] {
        return Err(@core.ERR_INVALID_VALUE)
      }
      for value in heights {
        data.push(value)
      }
      @core.MESH_GRID
    }
    "merge" => {
      let parts = match
        merge_parts(
          match required(config, "parts") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
        ) {
        Ok(values) => values
        Err(code) => return Err(code)
      }
      for value in parts {
        data.push(value)
      }
      @core.MESH_MERGE
    }
    "sdf" => {
      params[0] = cfg_int(config, "resolution", 24)
      let bounds = match
        nested_numbers(
          match required(config, "bounds") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
          3,
        ) {
        Ok(points) => points
        Err(code) => return Err(code)
      }
      if bounds.length() != 6 {
        return Err(@core.ERR_INVALID_VALUE)
      }
      for axis in 0..<6 {
        params[1 + axis] = fixed(bounds[axis])
      }
      let steps = match
        sdf_steps(
          match required(config, "program") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
        ) {
        Ok(values) => values
        Err(code) => return Err(code)
      }
      for value in steps {
        data.push(value)
      }
      @core.MESH_SDF
    }
    "petal" => {
      params[0] = cfg_int(config, "columns", 24)
      params[1] = cfg_int(config, "rows", 10)
      params[2] = cfg_fixed(config, "baseRadius", 0.2)
      params[3] = cfg_fixed(config, "lean", 0.2)
      params[4] = cfg_fixed(config, "height", 1.0)
      params[5] = cfg_fixed(config, "halfAngle", 0.6)
      params[6] = cfg_fixed(config, "curl", 0.2)
      params[7] = cfg_fixed(config, "noiseAmplitude", 0.03)
      params[8] = cfg_fixed(config, "thickness", 0.01)
      params[9] = cfg_int(config, "seed", 1)
      params[10] = cfg_fixed(config, "spread", 0.0)
      params[11] = cfg_fixed(config, "twist", 0.0)
      params[12] = cfg_fixed(config, "peakShift", 0.0)
      params[13] = cfg_fixed(config, "ragged", 0.22)
      @core.MESH_PETAL
    }
    "ripple" => {
      params[0] = cfg_int(config, "segments", 64)
      params[1] = cfg_int(config, "rings", 24)
      params[2] = cfg_fixed(config, "radius", 1.0)
      params[3] = cfg_fixed(config, "ringPower", 1.0)
      for
        field in [
          ("moundHeight", 0.1),
          ("moundRadius", 0.2),
          ("ringRadius", 0.5),
          ("ringWidth", 0.1),
          ("ringDepth", 0.05),
          ("waveAmplitude", 0.01),
          ("waveFrequency", 40.0),
          ("waveDecay", 0.6),
          ("noiseAmplitude", 0.003),
          ("noiseScale", 8.0),
        ] {
        data.push(
          js_float_or(
            js_get(to_js(config), field.0),
            Float::from_double(field.1),
          ),
        )
      }
      data.push(Float::from_int(cfg_int(config, "seed", 3)))
      let field = js_get(to_js(config), "field")
      if !js_is_undefined(field) && !js_is_null(field) {
        let values = js_numbers(field)
        if values.length() != @core.RIPPLE_FIELDS {
          return Err(@core.ERR_INVALID_VALUE)
        }
        for index in 0..<values.length() {
          data[index] = values[index]
        }
      }
      @core.MESH_RIPPLE
    }
    "polyline" => {
      params[0] = cfg_flag(config, "closed", 0)
      let points = match
        line_points(
          match required(config, "points") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
        ) {
        Ok(values) => values
        Err(code) => return Err(code)
      }
      for value in points {
        data.push(value)
      }
      @core.MESH_POLYLINE
    }
    "lines" => {
      let points = match
        line_points(
          match required(config, "points") {
            Ok(value) => value
            Err(code) => return Err(code)
          },
        ) {
        Ok(values) => values
        Err(code) => return Err(code)
      }
      for value in points {
        data.push(value)
      }
      @core.MESH_LINES
    }
    _ => return Err(@core.ERR_UNKNOWN_COMMAND)
  }
  for word in params {
    if word == outside_every_range {
      return Err(@core.ERR_INVALID_VALUE)
    }
  }
  for value in data {
    if value == Float::from_int(outside_every_range) {
      return Err(@core.ERR_INVALID_VALUE)
    }
  }
  Ok((kind, params, data))
}

///|
fn sdf_tail(step : JsObject, values : Array[Float]) -> Unit {
  let position = config_vec3(step, "position", Vec3F::zero())
  let scale = js_float_or(js_get(to_js(step), "scale"), 1.0F)
  let rotation = config_vec3(step, "rotation", Vec3F::zero())
  values.push(position.x)
  values.push(position.y)
  values.push(position.z)
  values.push(scale)
  values.push(rotation.x)
  values.push(rotation.y)
  values.push(rotation.z)
}

///|
fn sdf_shape_step(
  step : JsObject,
  shape : Int32,
) -> Result[Array[Float], Int32] {
  let values : Array[Float] = [Float::from_int(shape)]
  let keys : Array[String] = match shape {
    1 => ["radius"]
    2 => ["halfX", "halfY", "halfZ"]
    3 | 5 => ["radius", "halfHeight"]
    4 => ["majorRadius", "minorRadius"]
    _ => []
  }
  for key in keys {
    values.push(js_float_or(js_get(to_js(step), key), 0.5F))
  }
  sdf_tail(step, values)
  Ok(values)
}

///|
fn sdf_step_values(step : JsValue) -> Result[Array[Float], Int32] {
  if js_is_string(step) {
    let name : String = from_js(step)
    let values : Array[Float] = []
    if name == "union" {
      values.push(8.0F)
      return Ok(values)
    }
    if name == "subtract" {
      values.push(9.0F)
      return Ok(values)
    }
    if name == "intersect" {
      values.push(10.0F)
      return Ok(values)
    }
    return Err(@core.ERR_INVALID_VALUE)
  }
  if js_is_array(step) {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let config = config_object(step)
  let op = js_string_or(js_get(to_js(config), "op"), "")
  match op {
    "sphere" => sdf_shape_step(config, 1)
    "box" => sdf_shape_step(config, 2)
    "cylinder" => sdf_shape_step(config, 3)
    "torus" => sdf_shape_step(config, 4)
    "capsule" => sdf_shape_step(config, 5)
    "plane" => sdf_shape_step(config, 6)
    "union" | "subtract" | "intersect" => sdf_step_values(to_js(op))
    "smoothUnion" | "smoothSubtract" | "round" => {
      let key = if op == "round" { "radius" } else { "k" }
      let amount = js_float_or(js_get(to_js(config), key), -1.0F)
      if !(amount >= 0.0F) {
        return Err(@core.ERR_INVALID_VALUE)
      }
      let code = if op == "round" {
        13.0F
      } else if op == "smoothUnion" {
        11.0F
      } else {
        12.0F
      }
      Ok([code, amount])
    }
    _ => Err(@core.ERR_INVALID_VALUE)
  }
}

///|
fn sdf_steps(value : JsValue) -> Result[Array[Float], Int32] {
  if !js_is_array(value) || js_array_length(value) == 0 {
    return Err(@core.ERR_INVALID_VALUE)
  }
  let flat : Array[Float] = []
  for index in 0..<js_array_length(value) {
    let step = match sdf_step_values(js_array_get(value, index)) {
      Ok(values) => values
      Err(code) => return Err(code)
    }
    for value in step {
      flat.push(value)
    }
  }
  Ok(flat)
}

///|
fn mesh_bounds_view(view : JsDataView) -> JsArray {
  js_array_from([
    float_word(view, 2),
    float_word(view, 3),
    float_word(view, 4),
    float_word(view, 5),
    float_word(view, 6),
    float_word(view, 7),
  ])
}

///|
fn mesh_build_failure(code : Int32) -> MeshBuildResult {
  MeshBuildResult::{
    code,
    id: 0,
    hashHex: "0000000000000000",
    topology: "triangles",
    vertexCount: 0,
    indexCount: 0,
    triangles: 0,
    bounds: js_array_from([0.0F, 0.0F, 0.0F, 0.0F, 0.0F, 0.0F]),
    diagnostics: js_array_new(),
  }
}

///|
fn mesh_info_state(state : EngineState, id : Int32) -> MeshBuildResult {
  let length = wasm_mesh_read(state.exports, id)
  if length <= 0 {
    return mesh_build_failure(@core.ERR_NOT_FOUND)
  }
  let view = memory_data_view(
    state.memory,
    wasm_mesh_address(state.exports),
    length,
  )
  let index_count = view_u32(view, 4)
  let topology_code = wasm_mesh_topology(state.exports, id)
  MeshBuildResult::{
    code: 0,
    id,
    hashHex: mesh_hash_hex(state, id),
    topology: mesh_topology_name(topology_code),
    vertexCount: view_u32(view, 0),
    indexCount: index_count,
    triangles: if topology_code == @core.MESH_TOPOLOGY_TRIANGLES {
      index_count / 3
    } else {
      0
    },
    bounds: mesh_bounds_view(view),
    diagnostics: js_array_new(),
  }
}

///|
// the store hands back the mesh it built before, so a host record with that
// id is brought up to date where it stands: pushed a second time, the
// manifest and the renderers read the first record while a skin or vertex
// colours written later landed on the last
fn cache_built_mesh(state : EngineState, id : Int32) -> Unit {
  let length = wasm_mesh_read(state.exports, id)
  if length <= 0 {
    return
  }
  let view = memory_data_view(
    state.memory,
    wasm_mesh_address(state.exports),
    length,
  )
  let vertex_count = view_u32(view, 0)
  let index_count = view_u32(view, 4)
  let float_count = vertex_count * @core.MESH_VERTEX_FLOATS
  let vertices : Array[Float] = []
  for index in 0..<float_count {
    vertices.push(float_word(view, 8 + index))
  }
  let indices : Array[Float] = []
  for index in 0..<index_count {
    indices.push(Float::from_int(word(view, 8 + float_count + index)))
  }
  let bake = mesh_bake_view(state, id, vertex_count, index_count)
  let (colours, bones, skin) = mesh_attributes(state, id)
  let found = host_mesh_index(state, id)
  let mesh = MeshResource::{
    id,
    hashHex: mesh_hash_hex(state, id),
    topology: mesh_topology_name(wasm_mesh_topology(state.exports, id)),
    vertices: js_array_from(vertices),
    indices: js_array_from(indices),
    vertexCount: vertex_count,
    indexCount: index_count,
    bake,
    colours,
    bones,
    skin,
  }
  if found >= 0 {
    state.host.meshes[found] = mesh
  } else {
    host_mesh_store(state, mesh)
  }
}

///|
// The baked fields of a mesh as the manifest carries them, or null when the
// mesh was never baked: `mesh_read` appends them to the geometry, four words
// of header and then one value per vertex per channel.
fn mesh_bake_view(
  state : EngineState,
  id : Int32,
  vertex_count : Int32,
  index_count : Int32,
) -> JsValue {
  let length = wasm_mesh_read(state.exports, id)
  let plain = 8 + vertex_count * @core.MESH_VERTEX_FLOATS + index_count
  if length <= plain * 4 {
    return js_null()
  }
  let view = memory_data_view(
    state.memory,
    wasm_mesh_address(state.exports),
    length,
  )
  let base = plain
  let arrays : Array[JsArray] = []
  for channel in 0..<3 {
    let values : Array[Float] = []
    for index in 0..<vertex_count {
      values.push(float_word(view, base + 4 + channel * vertex_count + index))
    }
    arrays.push(js_array_from(values))
  }
  let bake = js_object_new()
  js_set(bake, "channels", to_js(word(view, base)))
  js_set(bake, "rays", to_js(word(view, base + 1)))
  js_set(bake, "seed", to_js(word(view, base + 2)))
  js_set(bake, "maxThickness", to_js(float_word(view, base + 3)))
  js_set(bake, "vertexCount", to_js(vertex_count))
  js_set(bake, "ao", to_js(arrays[0]))
  js_set(bake, "curvature", to_js(arrays[1]))
  js_set(bake, "thickness", to_js(arrays[2]))
  to_js(bake)
}

///|
fn mesh_bake_channels(config : JsObject) -> Result[Int32, Int32] {
  let mut channels = 0
  for index in 0..<3 {
    let key = ["ao", "curvature", "thickness"][index]
    let value = js_get(to_js(config), key)
    if js_is_undefined(value) || js_is_null(value) {
      continue
    }
    let enabled : Bool = if js_is_bool(value) {
      from_js(value)
    } else if js_is_number(value) {
      let number : Float = from_js(value)
      if number != number {
        return Err(@core.ERR_INVALID_VALUE)
      }
      number != 0.0F
    } else {
      return Err(@core.ERR_INVALID_VALUE)
    }
    if enabled {
      channels = channels | (1 << index)
    }
  }
  Ok(channels)
}

///|
// Bakes geometry-derived fields per vertex, or clears them when no channel is
// asked for. The bake is part of the mesh's content hash and follows updateMesh.
fn mesh_bake_state(
  state : EngineState,
  id : Int32,
  config : JsObject,
) -> Observation {
  let channels = match mesh_bake_channels(config) {
    Ok(value) => value
    Err(code) => return failed_command(state, code)
  }
  let rays = cfg_int(config, "rays", 16)
  let seed = cfg_int(config, "seed", 1)
  let max_thickness = cfg_fixed(config, "maxThickness", 1.0F)
  if rays == outside_every_range ||
    seed == outside_every_range ||
    max_thickness == outside_every_range {
    return failed_command(state, @core.ERR_INVALID_VALUE)
  }
  let started = performance_now()
  state.last_code = wasm_mesh_bake(
    state.exports,
    id,
    channels,
    rays,
    seed,
    max_thickness,
  )
  state.bake_ms = performance_now() - started
  if state.last_code >= 0 {
    let mut found = -1
    for index in 0..<state.host.meshes.length() {
      if state.host.meshes[index].id == id {
        found = index
      }
    }
    if found >= 0 {
      let previous = state.host.meshes[found]
      state.host.meshes[found] = MeshResource::{
        ..previous,
        hashHex: mesh_hash_hex(state, id),
        bake: mesh_bake_view(
          state,
          id,
          previous.vertexCount,
          previous.indexCount,
        ),
      }
    }
    // the bake is part of the install manifest
    state.manifest_revision = -1
    state.plan_valid = false
  }
  let observation = observe_state(state, true)
  let diagnostics = diagnostics_for(state, state.last_code)
  if state.last_code < 0 && state.tx_error == 0 {
    state.tx_error = state.last_code
    state.tx_message = state.last_message
  }
  // the bake is not a protocol command, so the observation's error slot holds
  // the last command's code; a failed bake carries its own instead
  if state.last_code < 0 {
    Observation::{
      ..observation,
      lastError: state.last_code,
      error: error_message(state.last_code),
      diagnostics,
    }
  } else {
    Observation::{ ..observation, diagnostics, }
  }
}

///|
fn build_mesh_state(
  state : EngineState,
  kind : Int32,
  params : FixedArray[Int32],
  data : Array[Float],
) -> MeshBuildResult {
  if data.length() > @core.MAX_MESH_BUILD_DATA {
    state.last_code = @core.ERR_INVALID_VALUE
    return mesh_build_failure(state.last_code)
  }
  let input = memory_floats(state.memory, MODEL_INPUT_ADDRESS, data.length())
  for index in 0..<data.length() {
    float_set(input, index, data[index])
  }
  let command = command_buffer(@core.MESH_BUILD_BYTES)
  put_u8(command, 0, @core.CMD_MESH_BUILD)
  put_u8(command, 1, kind)
  for index in 0..<@core.MESH_BUILD_PARAM_WORDS {
    put_i32(command, 2 + index * 4, params[index])
  }
  put_i32(command, 2 + @core.MESH_BUILD_PARAM_WORDS * 4, data.length())
  write_command(state, command)
  let code = wasm_apply(state.exports, @core.MESH_BUILD_BYTES)
  state.manifest_revision = -1
  state.plan_valid = false
  ignore(observe_state(state, true))
  if code < 0 {
    state.last_code = code
    return mesh_build_failure(code)
  }
  cache_built_mesh(state, code)
  state.last_code = 0
  mesh_info_state(state, code)
}

///|
// What a mesh tool came to, with the findings of the call attached. These tools
// are not protocol commands, so a refusal is explained here the way a refused
// command is — out of the keys its schema entry or its kind lists — and is
// recorded for the transaction the same way.
fn mesh_tool_result(
  api : JsObject,
  state : EngineState,
  command : String,
  result : MeshBuildResult,
) -> MeshBuildResult {
  state.last_message = ""
  let diagnostics = diagnostics_for(state, state.last_code)
  state.last_diagnostics = diagnostics
  if state.last_code < 0 {
    note_failure(state, command)
    if state.tx_error == 0 {
      state.tx_error = state.last_code
      state.tx_message = state.last_message
    }
  }
  sync_last_code(api, state)
  MeshBuildResult::{ ..result, diagnostics, }
}

///|
fn register_mesh_build(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "buildMesh",
    to_js(fn(value : JsValue) -> MeshBuildResult {
      note_config(state, "buildMesh", value)
      let result = match mesh_build_spec(value) {
        Ok(spec) => build_mesh_state(state, spec.0, spec.1, spec.2)
        Err(code) => {
          state.last_code = code
          mesh_build_failure(code)
        }
      }
      mesh_tool_result(api, state, "buildMesh", result)
    }),
  )
  js_set(
    api,
    "meshInfo",
    to_js(fn(id_raw : JsValue) -> MeshBuildResult {
      let id = js_whole(id_raw)
      mesh_info_state(state, id)
    }),
  )
  js_set(
    api,
    "bakeMesh",
    to_js(fn(id_raw : JsValue, value : JsValue) -> Observation {
      let id = js_whole(id_raw)
      note_config(state, "bakeMesh", value)
      let config = config_object(value)
      let observation = mesh_bake_state(state, id, config)
      sync_last_code(api, state)
      observation
    }),
  )
  js_set(
    api,
    "meshBake",
    to_js(fn(id_raw : JsValue) -> JsValue {
      let id = js_whole(id_raw)
      let mut found = -1
      for index in 0..<state.host.meshes.length() {
        if state.host.meshes[index].id == id {
          found = index
        }
      }
      if found < 0 {
        js_null()
      } else {
        state.host.meshes[found].bake
      }
    }),
  )
}
