///|
fn reset_command(seed : Int32) -> FixedArray[Byte] {
  let command = command_buffer(5)
  put_u8(command, 0, @core.CMD_RESET)
  put_u32(command, 1, seed.reinterpret_as_uint())
  command
}

///|
fn ping_command() -> FixedArray[Byte] {
  let command = command_buffer(1)
  put_u8(command, 0, @core.CMD_PING)
  command
}

///|
fn spawn_command(
  shape : Int32,
  position : Vec3D,
  scale : Vec3F,
  rotation : Vec3F,
  color : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(53)
  put_u8(command, 0, @core.CMD_SPAWN)
  put_u8(command, 1, shape)
  put_place(command, 2, position)
  put_vec3(command, 26, scale)
  put_vec3(command, 38, rotation)
  put_color(command, 50, color)
  command
}

///|
fn spawn_mesh_command(
  mesh_id : Int32,
  position : Vec3D,
  scale : Vec3F,
  rotation : Vec3F,
  color : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(56)
  put_u8(command, 0, @core.CMD_SPAWN_MESH)
  put_i32(command, 1, mesh_id)
  put_place(command, 5, position)
  put_vec3(command, 29, scale)
  put_vec3(command, 41, rotation)
  put_color(command, 53, color)
  command
}

///|
// a move carries a world position, the other transforms a 32-bit quantity
fn move_command(id : Int32, position : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(29)
  put_u8(command, 0, @core.CMD_MOVE)
  put_i32(command, 1, id)
  put_place(command, 5, position)
  command
}

///|
fn transform_command(
  opcode : Int32,
  id : Int32,
  value : Vec3F,
) -> FixedArray[Byte] {
  let command = command_buffer(17)
  put_u8(command, 0, opcode)
  put_i32(command, 1, id)
  put_vec3(command, 5, value)
  command
}

///|
fn color_command(id : Int32, color : Int32) -> FixedArray[Byte] {
  let command = command_buffer(8)
  put_u8(command, 0, @core.CMD_COLOR)
  put_i32(command, 1, id)
  put_color(command, 5, color)
  command
}

///|
fn delete_command(id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(5)
  put_u8(command, 0, @core.CMD_DELETE)
  put_i32(command, 1, id)
  command
}

///|
fn camera_command(position : Vec3D, target : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(49)
  put_u8(command, 0, @core.CMD_CAMERA)
  put_place(command, 1, position)
  put_place(command, 25, target)
  command
}

///|
fn camera_focal_command(
  position : Vec3D,
  target : Vec3D,
  focal : Float,
) -> FixedArray[Byte] {
  let command = command_buffer(53)
  put_u8(command, 0, @core.CMD_CAMERA_FOCAL)
  put_place(command, 1, position)
  put_place(command, 25, target)
  put_i32(command, 49, fixed(focal))
  command
}

///|
fn anchor_command(position : Vec3D) -> FixedArray[Byte] {
  let command = command_buffer(@core.ANCHOR_BYTES)
  put_u8(command, 0, @core.CMD_ANCHOR)
  put_place(command, 1, position)
  command
}

///|
fn light_command(position : Vec3D, color : Int32) -> FixedArray[Byte] {
  let command = command_buffer(28)
  put_u8(command, 0, @core.CMD_LIGHT)
  put_place(command, 1, position)
  put_color(command, 25, color)
  command
}

///|
fn material_command(
  id : Int32,
  metallic : Float,
  roughness : Float,
  emissive : Float,
  pattern : Int32,
  pattern_scale : Float,
  clearcoat : Float,
  scatter : Float,
  shading : Int32,
  toon_softness : Float,
  anisotropy : Float,
  anisotropy_rotation : Float,
) -> FixedArray[Byte] {
  let command = command_buffer(49)
  put_u8(command, 0, @core.CMD_MATERIAL)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(metallic))
  put_i32(command, 9, fixed(roughness))
  put_i32(command, 13, fixed(emissive))
  put_i32(command, 17, pattern)
  put_i32(command, 21, fixed(pattern_scale))
  put_i32(command, 25, fixed(clearcoat))
  put_i32(command, 29, fixed(scatter))
  put_i32(command, 33, shading)
  put_i32(command, 37, fixed(toon_softness))
  put_i32(command, 41, fixed(anisotropy))
  put_i32(command, 45, fixed(anisotropy_rotation))
  command
}

///|
fn environment_command(
  exposure : Float,
  ambient_color : Int32,
  ambient_intensity : Float,
  ao_strength : Float,
  ao_radius : Float,
  bloom_strength : Float,
  bloom_threshold : Float,
  grade_saturation : Float,
  grade_contrast : Float,
  grade_vignette : Float,
  grade_lift : Float,
  grade_gamma : Float,
  grade_gain : Float,
  grade_tone : Float,
  sky_strength : Float,
  shadow_softness : Float,
  ssr_strength : Float,
  ambient_model : Int32,
  lamp_shadows : Float,
  sky_background : Float,
  haze : Float,
  haze_distance : Float,
  star_field : Float,
  aperture : Float,
  focus : Float,
  auto_exposure : Float,
  colour_space : Int32,
  brdf_model : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(112)
  put_u8(command, 0, @core.CMD_ENVIRONMENT)
  put_i32(command, 1, fixed(exposure))
  put_color(command, 5, ambient_color)
  put_i32(command, 8, fixed(ambient_intensity))
  put_i32(command, 12, fixed(ao_strength))
  put_i32(command, 16, fixed(ao_radius))
  put_i32(command, 20, fixed(bloom_strength))
  put_i32(command, 24, fixed(bloom_threshold))
  put_i32(command, 28, fixed(grade_saturation))
  put_i32(command, 32, fixed(grade_contrast))
  put_i32(command, 36, fixed(grade_vignette))
  put_i32(command, 40, fixed(grade_lift))
  put_i32(command, 44, fixed(grade_gamma))
  put_i32(command, 48, fixed(grade_gain))
  put_i32(command, 52, fixed(grade_tone))
  put_i32(command, 56, fixed(sky_strength))
  put_i32(command, 60, fixed(shadow_softness))
  put_i32(command, 64, fixed(ssr_strength))
  put_i32(command, 68, ambient_model)
  put_i32(command, 72, fixed(lamp_shadows))
  put_i32(command, 76, fixed(sky_background))
  put_i32(command, 80, fixed(haze))
  put_i32(command, 84, fixed(haze_distance))
  put_i32(command, 88, fixed(star_field))
  put_i32(command, 92, fixed(aperture))
  put_i32(command, 96, fixed(focus))
  put_i32(command, 100, fixed(auto_exposure))
  put_i32(command, 104, colour_space)
  put_i32(command, 108, brdf_model)
  command
}

///|
fn texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn normal_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_NORMAL_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn parent_command(id : Int32, parent_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_PARENT)
  put_i32(command, 1, id)
  put_i32(command, 5, parent_id)
  command
}

///|
fn roughness_texture_command(
  id : Int32,
  texture_id : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_ROUGHNESS_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn emissive_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_EMISSIVE_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn metallic_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_METALLIC_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn opacity_command(id : Int32, opacity : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_OPACITY)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(opacity))
  command
}

///|
fn transmission_command(id : Int32, transmission : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_TRANSMISSION)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(transmission))
  command
}

///|
fn absorption_command(id : Int32, absorption : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_ABSORPTION)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(absorption))
  command
}

///|
fn frame_command(width : Int32, height : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_FRAME)
  put_i32(command, 1, width)
  put_i32(command, 5, height)
  command
}

///|
fn specular_command(id : Int32, specular : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_SPECULAR)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(specular))
  command
}

///|
fn ior_command(id : Int32, ior : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_IOR)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(ior))
  command
}

///|
fn ao_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_AO_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn light_ramp_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_LIGHT_RAMP)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn height_texture_command(id : Int32, texture_id : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_HEIGHT_TEXTURE)
  put_i32(command, 1, id)
  put_i32(command, 5, texture_id)
  command
}

///|
fn height_scale_command(id : Int32, scale : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_HEIGHT_SCALE)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(scale))
  command
}

///|
fn shell_command(id : Int32, edge : Float, rim : Float) -> FixedArray[Byte] {
  let command = command_buffer(13)
  put_u8(command, 0, @core.CMD_SHELL)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(edge))
  put_i32(command, 9, fixed(rim))
  command
}

///|
fn line_width_command(id : Int32, width : Float) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_LINE_WIDTH)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(width))
  command
}

///|
fn outline_command(
  id : Int32,
  width : Float,
  color : Int32,
) -> FixedArray[Byte] {
  let command = command_buffer(13)
  put_u8(command, 0, @core.CMD_OUTLINE)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(width))
  put_i32(command, 9, color)
  command
}

///|
fn opacity_mode_command(id : Int32, mode : Int32) -> FixedArray[Byte] {
  let command = command_buffer(9)
  put_u8(command, 0, @core.CMD_OPACITY_MODE)
  put_i32(command, 1, id)
  put_i32(command, 5, mode)
  command
}

///|
fn uv_transform_command(
  id : Int32,
  scale : Vec3F,
  offset : Vec3F,
) -> FixedArray[Byte] {
  let command = command_buffer(21)
  put_u8(command, 0, @core.CMD_UV_TRANSFORM)
  put_i32(command, 1, id)
  put_i32(command, 5, fixed(scale.x))
  put_i32(command, 9, fixed(scale.y))
  put_i32(command, 13, fixed(offset.x))
  put_i32(command, 17, fixed(offset.y))
  command
}

///|
fn mesh_hash_hex(state : EngineState, id : Int32) -> String {
  if id < 1 {
    "0000000000000000"
  } else {
    hash_hex(
      hash_u64(
        wasm_mesh_hash_low(state.exports, id),
        wasm_mesh_hash_high(state.exports, id),
      ),
    )
  }
}

///|
// `strict` as it is given: true or false, 1 or 0, in an options object after the
// two arrays or on its own. Anything else is outside what the flag takes
fn upload_strict(options : JsValue) -> Result[Bool, Int32] {
  if js_is_undefined(options) {
    return Ok(false)
  }
  let asked = js_get(options, "strict")
  if js_is_undefined(asked) {
    return Ok(false)
  }
  if js_is_bool(asked) {
    return Ok(from_js(asked))
  }
  let whole = js_whole(asked)
  if whole == 1 {
    Ok(true)
  } else if whole == 0 {
    Ok(false)
  } else {
    Err(@core.ERR_INVALID_VALUE)
  }
}

///|
// What the surface of a mesh has that an author should know of before a scene
// draws it: a triangle without area, more than two faces on an edge or two
// fans on one place, and a face wound against its neighbours. Warnings, unless
// the upload was strict, when they are the refusal
fn upload_findings(
  command : String,
  strict : Bool,
  degenerate : Int32,
  edges : Int32,
  places : Int32,
  winding : Int32,
) -> Array[Finding] {
  let findings : Array[Finding] = []
  let severity = if strict { "error" } else { "warning" }
  let counted = fn(count : Int32, one : String, many : String) -> String {
    "\{count} \{if count == 1 { one } else { many }}"
  }
  if degenerate > 0 {
    findings.push(Finding::{
      code: "AF207",
      severity,
      command,
      param: "vertices",
      message: "\{counted(degenerate, "triangle has", "triangles have")} two corners at one place, so no area: \{if degenerate == 1 { "it is" } else { "they are" }} left out of the surface",
    })
  }
  if edges > 0 || places > 0 {
    let what : Array[String] = []
    if edges > 0 {
      what.push(counted(edges, "non-manifold edge", "non-manifold edges"))
    }
    if places > 0 {
      what.push(counted(places, "non-manifold vertex", "non-manifold vertices"))
    }
    findings.push(Finding::{
      code: "AF208",
      severity,
      command,
      param: "indices",
      message: "\{what.join(" and ")}: more than two faces meet on an edge, or two fans share one place",
    })
  }
  if winding > 0 {
    findings.push(Finding::{
      code: "AF209",
      severity,
      command,
      param: "indices",
      message: "\{counted(winding, "edge is", "edges are")} run twice the same way: a face is wound against the faces around it",
    })
  }
  findings
}

///|
fn mesh_upload_state(
  state : EngineState,
  vertices : JsValue,
  indices : JsValue,
  options : JsValue,
) -> MeshUploadResult {
  // the flag on its own is read as the one-key object it stands for, so that a
  // refusal names it
  let options = if js_is_bool(options) || js_is_number(options) {
    let wrapped = js_object_new()
    js_set(wrapped, "strict", options)
    to_js(wrapped)
  } else {
    options
  }
  note_config(state, "uploadMesh", options)
  state.last_message = ""
  let strict = match upload_strict(options) {
    Err(code) => {
      state.last_code = code
      let diagnostics = diagnostics_for(state, code)
      state.last_diagnostics = diagnostics
      note_failure(state, "uploadMesh")
      return MeshUploadResult::{
        code,
        id: 0,
        hashHex: "0000000000000000",
        diagnostics,
      }
    }
    Ok(value) => value
  }
  let vertex_count = js_array_length(vertices) / 8
  let index_count = js_array_length(indices)
  // one native pass validates and one copies; typed arrays are accepted too
  if !js_array_finite_numbers(vertices) ||
    !js_array_whole_numbers(indices) ||
    js_array_length(vertices) % 8 != 0 ||
    vertex_count < 3 ||
    vertex_count > asset_mesh_vertices(state) ||
    index_count < 3 ||
    index_count % 3 != 0 ||
    index_count > asset_mesh_indices(state) {
    state.last_code = @core.ERR_INVALID_VALUE
    let diagnostics = diagnostics_for(state, state.last_code)
    state.last_diagnostics = diagnostics
    note_failure(state, "uploadMesh")
    return MeshUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      diagnostics,
    }
  }
  let address = wasm_mesh_address(state.exports)
  let vertex_view = memory_floats(state.memory, address, vertex_count * 8)
  floats_set_array(vertex_view, vertices)
  let index_address = address + vertex_count * 8 * 4
  let index_view = memory_u32(state.memory, index_address, index_count)
  let index_values = js_ints(indices)
  for index in 0..<index_count {
    u32_set(index_view, index, index_values[index].reinterpret_as_uint())
  }
  state.last_code = wasm_mesh_upload(state.exports, vertex_count, index_count)
  if state.last_code < 0 {
    let diagnostics = diagnostics_for(state, state.last_code)
    state.last_diagnostics = diagnostics
    note_failure(state, "uploadMesh")
    return MeshUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      diagnostics,
    }
  }
  let id = state.last_code
  // the surface is read as the mesh arrives, and kept by the store: the report
  // is the same one meshTopology gives
  let count = wasm_mesh_topology_report(state.exports, id)
  let found = if count < 0 {
    []
  } else {
    let view = memory_data_view(
      state.memory,
      wasm_model_address(state.exports),
      count * 4,
    )
    let word = fn(index : Int32) -> Int32 { view_i32(view, index * 4) }
    upload_findings("uploadMesh", strict, word(12), word(5), word(11), word(10))
  }
  let objects : Array[JsValue] = []
  for finding in found {
    objects.push(to_js(finding_object(finding)))
  }
  let findings = js_array_from(objects)
  if strict && found.length() > 0 {
    // the mesh goes as releaseMesh would take it, and nothing is left behind
    let released = wasm_mesh_release(state.exports, id)
    state.last_code = if released == 0 {
      @core.ERR_INVALID_VALUE
    } else {
      released
    }
    state.manifest_revision = -1
    if state.staged_host_meshes is Some(_) {
      state.staged_release = true
    }
    state.last_message = found[0].message
    note_failure(state, "uploadMesh")
    if state.tx_error == 0 {
      state.tx_error = state.last_code
      state.tx_message = state.last_message
    }
    return MeshUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      diagnostics: findings,
    }
  }
  let result = MeshUploadResult::{
    code: 0,
    id,
    hashHex: mesh_hash_hex(state, id),
    diagnostics: findings,
  }
  state.last_diagnostics = findings
  host_mesh_store(state, MeshResource::{
    id: result.id,
    hashHex: result.hashHex,
    topology: "triangles",
    vertices: js_numbers_copy(vertices),
    indices: js_numbers_copy(indices),
    vertexCount: vertex_count,
    indexCount: index_count,
    bake: js_null(),
    colours: js_null(),
    bones: js_null(),
    skin: js_null(),
  })
  result
}

///|
fn mesh_update_state(
  state : EngineState,
  id : Int32,
  vertices : JsValue,
) -> Int32 {
  let mut found = -1
  for index in 0..<state.host.meshes.length() {
    if state.host.meshes[index].id == id {
      found = index
    }
  }
  if found < 0 {
    state.last_code = @core.ERR_NOT_FOUND
    return state.last_code
  }
  // one native pass validates and one copies; typed arrays are accepted too
  let length = state.host.meshes[found].vertexCount * 8
  if js_array_length(vertices) != length || !js_array_finite_numbers(vertices) {
    state.last_code = @core.ERR_INVALID_VALUE
    return state.last_code
  }
  let address = wasm_mesh_address(state.exports)
  let view = memory_floats(state.memory, address, length)
  floats_set_array(view, vertices)
  state.last_code = wasm_mesh_update(state.exports, id)
  if state.last_code < 0 {
    return state.last_code
  }
  let previous = state.host.meshes[found]
  let mesh_hash = hash_u64(
    wasm_mesh_hash_low(state.exports, id),
    wasm_mesh_hash_high(state.exports, id),
  )
  state.host.meshes[found] = MeshResource::{
    id,
    hashHex: hash_hex(mesh_hash),
    topology: previous.topology,
    vertices: js_numbers_copy(vertices),
    indices: previous.indices,
    vertexCount: previous.vertexCount,
    indexCount: previous.indexCount,
    bake: mesh_bake_view(state, id, previous.vertexCount, previous.indexCount),
    colours: previous.colours,
    bones: previous.bones,
    skin: previous.skin,
  }
  note_external_mesh_update(state, id, mesh_hash)
  state.manifest_revision = -1
  state.plan_valid = false
  0
}

///|
fn texture_hash_hex(state : EngineState, id : Int32) -> String {
  if id < 1 {
    "0000000000000000"
  } else {
    hash_hex(
      hash_u64(
        wasm_texture_hash_low(state.exports, id),
        wasm_texture_hash_high(state.exports, id),
      ),
    )
  }
}

///|
// the texture store is content-addressed, so an upload can hand back a
// texture it already holds: its host record is replaced where it stands
// rather than listed a second time
fn cache_host_texture(state : EngineState, texture : TextureResource) -> Unit {
  let mut found = -1
  for index in 0..<state.host.textures.length() {
    if state.host.textures[index].id == texture.id {
      found = index
    }
  }
  if found >= 0 {
    state.host.textures[found] = texture
  } else {
    host_texture_store(state, texture)
  }
}

///|
fn texture_upload_state(
  state : EngineState,
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  pixels : JsValue,
) -> TextureUploadResult {
  let byte_count = width * height * 4
  // the total budget is a capacity, not a malformed value: a valid texture that
  // does not fit is refused the way the store refuses it
  if byte_count > 0 &&
    wasm_texture_total_bytes(state.exports) + byte_count >
    asset_texture_total_bytes(state) {
    state.last_code = @core.ERR_CAPACITY
    return TextureUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      width: 0,
      height: 0,
    }
  }
  // a typed byte array is copied natively; a plain array is checked byte by byte
  let typed = js_is_byte_array(pixels)
  if width < 1 ||
    width > asset_texture_dimension(state) ||
    height < 1 ||
    height > asset_texture_dimension(state) ||
    (wrap != @core.TEXTURE_WRAP_REPEAT && wrap != @core.TEXTURE_WRAP_CLAMP) ||
    (
      filter != @core.TEXTURE_FILTER_NEAREST &&
      filter != @core.TEXTURE_FILTER_LINEAR
    ) ||
    byte_count > asset_texture_bytes(state) ||
    (!typed && !js_array_bytes(pixels)) ||
    js_array_length(pixels) != byte_count {
    state.last_code = @core.ERR_INVALID_VALUE
    return TextureUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      width: 0,
      height: 0,
    }
  }
  let address = wasm_texture_address(state.exports)
  let view = memory_bytes(state.memory, address, byte_count)
  if typed {
    bytes_set_array(view, pixels)
  } else {
    let values = js_ints(pixels)
    for index in 0..<byte_count {
      u8_set(view, index, values[index])
    }
  }
  state.last_code = wasm_texture_upload(
    state.exports,
    width,
    height,
    wrap,
    filter,
    byte_count,
  )
  if state.last_code < 0 {
    TextureUploadResult::{
      code: state.last_code,
      id: 0,
      hashHex: "0000000000000000",
      width: 0,
      height: 0,
    }
  } else {
    let result = TextureUploadResult::{
      code: 0,
      id: state.last_code,
      hashHex: texture_hash_hex(state, state.last_code),
      width,
      height,
    }
    cache_host_texture(state, TextureResource::{
      id: result.id,
      hashHex: result.hashHex,
      width,
      height,
      wrap,
      filter,
      pixels: js_numbers_copy(pixels),
    })
    result
  }
}

///|
fn query_state(state : EngineState, x : Float, y : Float) -> QueryResult {
  let id = wasm_query(
    state.exports,
    @math.round(x.to_double()).to_int(),
    @math.round(y.to_double()).to_int(),
  )
  // picking selects inside the engine, and the selection is in the plan
  state.plan_valid = false
  QueryResult::{ id, observation: observe_state(state, true), }
}

///|
fn write_float_field(state : EngineState, values : Array[Float]) -> Unit {
  let input = memory_floats(state.memory, ML_INPUT_ADDRESS, values.length())
  for index in 0..<values.length() {
    float_set(input, index, values[index])
  }
}

///|
fn write_reference_field(state : EngineState, values : Array[Float]) -> Unit {
  let reference = memory_floats(
    state.memory,
    ML_REFERENCE_ADDRESS,
    values.length(),
  )
  for index in 0..<values.length() {
    float_set(reference, index, values[index])
  }
}

///|
fn diffusion_hash_hex(state : EngineState) -> String {
  hash_hex(
    hash_u64(
      wasm_diffusion_hash_low(state.exports),
      wasm_diffusion_hash_high(state.exports),
    ),
  )
}

///|
fn diffusion_checkpoint_state(state : EngineState) -> JsArray {
  let length = wasm_diffusion_checkpoint(state.exports)
  let checkpoint = memory_floats(state.memory, ML_CHECKPOINT_ADDRESS, length)
  let values : Array[Float] = []
  for index in 0..<length {
    values.push(float_get(checkpoint, index))
  }
  js_array_from(values)
}

///|
fn diffusion_restore_state(state : EngineState, values : Array[Float]) -> Int32 {
  if values.length() != DIFFUSION_PARAMETERS {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_restore(state.exports, values.length())
  }
  state.last_code
}

///|
fn diffusion_learn_state(
  state : EngineState,
  values : Array[Float],
  width : Int32,
  height : Int32,
  epochs : Int32,
  seed : Int32,
) -> DiffusionResult {
  // a seed, a size or an epoch count that was not a number never reaches the network
  if rejected([width, height, epochs, seed]) || !finite_field(values) {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_learn(
      state.exports,
      values.length(),
      width,
      height,
      epochs,
      seed,
    )
  }
  DiffusionResult::{
    code: state.last_code,
    loss: wasm_diffusion_loss(state.exports),
    initialLoss: wasm_diffusion_initial_loss(state.exports),
    bestLoss: wasm_diffusion_best_loss(state.exports),
    finalLoss: wasm_diffusion_final_loss(state.exports),
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn find_texture(state : EngineState, id : Int32) -> TextureResource? {
  for texture in state.host.textures {
    if texture.id == id {
      return Some(texture)
    }
  }
  None
}

///|
fn texture_luminance_field(texture : TextureResource) -> Array[Float] {
  let pixels = js_ints(to_js(texture.pixels))
  let field : Array[Float] = []
  let length = texture.width * texture.height
  for index in 0..<length {
    let r = Float::from_int(pixels[index * 4])
    let g = Float::from_int(pixels[index * 4 + 1])
    let b = Float::from_int(pixels[index * 4 + 2])
    field.push((0.2126F * r + 0.7152F * g + 0.0722F * b) / 255.0F)
  }
  field
}

///|
fn texture_channel_field(
  texture : TextureResource,
  channel : Int32,
) -> Array[Float]? {
  if channel < 0 || channel > 4 {
    return None
  }
  let pixels = js_ints(to_js(texture.pixels))
  let field : Array[Float] = []
  let length = texture.width * texture.height
  for index in 0..<length {
    let value = if channel == 0 {
      let r = Float::from_int(pixels[index * 4])
      let g = Float::from_int(pixels[index * 4 + 1])
      let b = Float::from_int(pixels[index * 4 + 2])
      (0.2126F * r + 0.7152F * g + 0.0722F * b) / 255.0F
    } else {
      Float::from_int(pixels[index * 4 + channel - 1]) / 255.0F
    }
    field.push(value)
  }
  Some(field)
}

///|
fn diffusion_texture_result(
  state : EngineState,
  code : Int32,
) -> DiffusionResult {
  DiffusionResult::{
    code,
    loss: 0.0F,
    initialLoss: 0.0F,
    bestLoss: 0.0F,
    finalLoss: 0.0F,
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn diffusion_learn_texture_state(
  state : EngineState,
  texture_id : Int32,
  epochs : Int32,
  seed : Int32,
  channel : Int32,
) -> DiffusionResult {
  match find_texture(state, texture_id) {
    Some(texture) =>
      match texture_channel_field(texture, channel) {
        Some(field) =>
          if field.length() > MAX_DIFFUSION_VALUES {
            state.last_code = @core.ERR_INVALID_VALUE
            diffusion_texture_result(state, state.last_code)
          } else {
            diffusion_learn_state(
              state,
              field,
              texture.width,
              texture.height,
              epochs,
              seed,
            )
          }
        None => {
          state.last_code = @core.ERR_INVALID_VALUE
          diffusion_texture_result(state, state.last_code)
        }
      }
    None => {
      state.last_code = @core.ERR_NOT_FOUND
      diffusion_texture_result(state, state.last_code)
    }
  }
}

///|
fn diffusion_learn_textures_state(
  state : EngineState,
  texture_ids : Array[Int32],
  epochs : Int32,
  seed : Int32,
) -> DiffusionResult {
  let count = texture_ids.length()
  if count < 1 ||
    count > MAX_TEXTURE_SET ||
    epochs < 1 ||
    epochs > 4_096 ||
    rejected([seed]) {
    state.last_code = @core.ERR_INVALID_VALUE
    return diffusion_texture_result(state, state.last_code)
  }
  let fields : Array[Array[Float]] = []
  let widths : Array[Int32] = []
  let heights : Array[Int32] = []
  for id in texture_ids {
    match find_texture(state, id) {
      Some(texture) => {
        let field = texture_luminance_field(texture)
        if field.length() > MAX_DIFFUSION_VALUES {
          state.last_code = @core.ERR_INVALID_VALUE
          return diffusion_texture_result(state, state.last_code)
        }
        fields.push(field)
        widths.push(texture.width)
        heights.push(texture.height)
      }
      None => {
        state.last_code = @core.ERR_NOT_FOUND
        return diffusion_texture_result(state, state.last_code)
      }
    }
  }
  let mut total = 0.0F
  let mut initial_loss = 0.0F
  let mut best_loss = -1.0F
  let mut final_loss = 0.0F
  for epoch in 0..<epochs {
    let mut epoch_total = 0.0F
    for index in 0..<count {
      let step = diffusion_learn_state(
        state,
        fields[index],
        widths[index],
        heights[index],
        1,
        seed + epoch * count + index,
      )
      epoch_total += step.finalLoss
    }
    final_loss = epoch_total / Float::from_int(count)
    if epoch == 0 {
      initial_loss = final_loss
    }
    if best_loss < 0.0F || final_loss < best_loss {
      best_loss = final_loss
    }
    total += final_loss
  }
  state.last_code = 0
  DiffusionResult::{
    code: 0,
    loss: total / Float::from_int(epochs),
    initialLoss: initial_loss,
    bestLoss: best_loss,
    finalLoss: final_loss,
    parameterHash: wasm_diffusion_hash(state.exports),
    parameterHashHex: diffusion_hash_hex(state),
  }
}

///|
fn diffusion_denoise_state(
  state : EngineState,
  values : Array[Float],
  width : Int32,
  height : Int32,
  passes : Int32,
  strength : Float,
) -> DenoiseResult {
  if rejected([width, height, passes]) ||
    strength != strength ||
    !finite_field(values) {
    state.last_code = @core.ERR_INVALID_VALUE
  } else {
    write_float_field(state, values)
    state.last_code = wasm_diffusion_denoise(
      state.exports,
      values.length(),
      width,
      height,
      passes,
      fixed(strength),
    )
  }
  let output = memory_floats(state.memory, ML_OUTPUT_ADDRESS, values.length())
  let denoised : Array[Float] = []
  for index in 0..<values.length() {
    denoised.push(float_get(output, index))
  }
  DenoiseResult::{ code: state.last_code, values: js_array_from(denoised), }
}

///|
fn diffusion_evaluate_state(
  state : EngineState,
  values : Array[Float],
  reference : Array[Float],
) -> DiffusionEvaluation {
  if values.length() < 1 ||
    values.length() > MAX_DIFFUSION_VALUES ||
    values.length() != reference.length() ||
    !finite_field(values) ||
    !finite_field(reference) {
    state.last_code = @core.ERR_INVALID_VALUE
    DiffusionEvaluation::{ code: state.last_code, mse: 1.0F, }
  } else {
    write_float_field(state, values)
    write_reference_field(state, reference)
    state.last_code = 0
    DiffusionEvaluation::{
      code: 0,
      mse: wasm_diffusion_evaluate(state.exports, values.length()),
    }
  }
}
