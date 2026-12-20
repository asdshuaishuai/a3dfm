///|
#external
pub type JsObject

///|
#external
pub type JsPromise[_]

///|
#external
pub type JsValue

///|
#external
pub type JsUint8Array

///|
#external
pub type JsFloat32Array

///|
#external
pub type JsUint32Array

///|
#external
pub type JsInt32Array

///|
#external
pub type JsDataView

///|
#external
pub type JsArray

///|
#external
pub type WasmModule

///|
#external
pub type WasmInstance

///|
#external
pub type WasmMemory

///|
pub fn[T] to_js(value : T) -> JsValue = "%identity"

///|
pub fn[T] from_js(value : JsValue) -> T = "%identity"

///|
pub extern "js" fn js_undefined() -> JsValue = "() => undefined"

///|
pub extern "js" fn js_null() -> JsValue = "() => null"

///|
pub extern "js" fn js_is_undefined(value : JsValue) -> Bool = "(value) => value === undefined"

///|
pub extern "js" fn js_is_null(value : JsValue) -> Bool = "(value) => value === null"

///|
pub extern "js" fn js_object_new() -> JsObject = "() => ({})"

///|
pub extern "js" fn js_clone_object(value : JsObject) -> JsObject = "(value) => ({ ...value })"

///|
pub extern "js" fn js_delete(object : JsObject, key : String) -> Unit =
  #| (object, key) => { delete object[key]; }

///|
pub extern "js" fn js_same_object(left : JsValue, right : JsValue) -> Bool = "(left, right) => left === right"

///|
pub extern "js" fn js_set(
  object : JsObject,
  key : String,
  value : JsValue,
) -> Unit =
  #| (object, key, value) => { object[key] = value; }

///|
pub extern "js" fn js_get(object : JsValue, key : String) -> JsValue =
  #| (object, key) => object[key]

///|
pub extern "js" fn js_is_array(value : JsValue) -> Bool = "(value) => Array.isArray(value)"

///|
pub extern "js" fn js_keys(value : JsValue) -> JsValue = "(value) => Object.keys(value)"

///|
pub extern "js" fn js_is_number(value : JsValue) -> Bool =
  #| (value) => typeof value === "number"

///|
pub extern "js" fn js_is_bool(value : JsValue) -> Bool =
  #| (value) => typeof value === "boolean"

///|
pub extern "js" fn js_is_string(value : JsValue) -> Bool =
  #| (value) => typeof value === "string"

///|
pub extern "js" fn js_array_length(array : JsValue) -> Int32 =
  #| (array) => array.length

///|
pub extern "js" fn js_array_get(array : JsValue, index : Int32) -> JsValue =
  #| (array, index) => array[index]

///|
pub extern "js" fn js_array_new() -> JsArray = "() => []"

///|
pub extern "js" fn js_array_push(array : JsArray, value : JsValue) -> Unit =
  #| (array, value) => { array.push(value); }

///|
pub extern "js" fn js_call1(
  callback : JsValue,
  receiver : JsValue,
  argument : JsValue,
) -> JsValue =
  #| (callback, receiver, argument) => callback.call(receiver, argument)

///|
pub extern "js" fn js_try(
  action : JsValue,
  on_success : (JsValue) -> Unit,
  on_error : (JsValue) -> Unit,
) -> Unit =
  #| (action, onSuccess, onError) => {
  #|   try { onSuccess(action()); } catch (error) { onError(error); }
  #| }

///|
pub extern "js" fn js_throw(error : JsValue) -> Unit =
  #| (error) => { throw error; }

///|
pub extern "js" fn js_error(message : String) -> JsValue =
  #| (message) => new Error(message)

///|
pub extern "js" fn wasm_module(bytes : Bytes) -> WasmModule =
  #| (bytes) => new WebAssembly.Module(bytes)

///|
pub extern "js" fn wasm_instance(
  wasm_module_value : WasmModule,
  metric : (Int32, Int32) -> Unit,
) -> WasmInstance =
  #| (wasmModuleValue, metric) => new WebAssembly.Instance(wasmModuleValue, { agentfield: { metric } })

///|
pub extern "js" fn wasm_exports(instance : WasmInstance) -> JsObject =
  #| (instance) => instance.exports

///|
pub extern "js" fn wasm_memory(exports : JsObject) -> WasmMemory =
  #| (exports) => exports.memory

///|
pub extern "js" fn memory_bytes(
  memory : WasmMemory,
  offset : Int32,
  length : Int32,
) -> JsUint8Array =
  #| (memory, offset, length) => new Uint8Array(memory.buffer, offset, length)

///|
pub extern "js" fn memory_floats(
  memory : WasmMemory,
  offset : Int32,
  length : Int32,
) -> JsFloat32Array =
  #| (memory, offset, length) => new Float32Array(memory.buffer, offset, length)

///|
pub extern "js" fn memory_u32(
  memory : WasmMemory,
  offset : Int32,
  length : Int32,
) -> JsUint32Array =
  #| (memory, offset, length) => new Uint32Array(memory.buffer, offset, length)

///|
pub extern "js" fn memory_ints(
  memory : WasmMemory,
  offset : Int32,
  length : Int32,
) -> JsInt32Array =
  #| (memory, offset, length) => new Int32Array(memory.buffer, offset, length)

///|
// the words of a data view from one record on: a second view of the same bytes
pub extern "js" fn view_words(
  view : JsDataView,
  cursor : Int32,
  count : Int32,
) -> JsInt32Array =
  #| (view, cursor, count) => new Int32Array(view.buffer, view.byteOffset + cursor * 4, count)

///|
pub extern "js" fn i32_get(source : JsInt32Array, index : Int32) -> Int32 =
  #| (source, index) => source[index]

///|
pub extern "js" fn i32_array_copy(source : JsInt32Array) -> JsInt32Array =
  #| (source) => source.slice()

///|
// the same bytes as floats
pub extern "js" fn words_floats(words : JsInt32Array) -> JsFloat32Array =
  #| (words) => new Float32Array(words.buffer, words.byteOffset, words.length)

///|
// the same bytes as a data view
pub extern "js" fn words_view(words : JsInt32Array) -> JsDataView =
  #| (words) => new DataView(words.buffer, words.byteOffset, words.byteLength)

///|
// a view is good until the memory grows: the buffer it was made on is detached
// then, and a detached one has no bytes
pub extern "js" fn view_attached(view : JsValue) -> Bool =
  #| (view) => view.buffer.byteLength > 0

///|
// a plan as a plain object with the fields a tool reads: a copy of the record's
// own properties without the ones the renderer reads it through and the two
// that say whether its spans were made
pub extern "js" fn plan_public(plan : JsValue) -> JsObject =
  #|(plan) => {
  #|  const copy = { ...plan };
  #|  for (const name of ["words", "floats", "particleCounts", "particles", "clusters", "drawsReady", "culledReady"]) { delete copy[name]; }
  #|  return copy;
  #|}

///|
// a property that JSON.stringify, Object.keys and a spread leave out: what the
// renderer reads a plan through, not what a tool observes
pub extern "js" fn js_define_hidden(
  object : JsObject,
  name : String,
  value : JsValue,
) -> Unit =
  #| (object, name, value) => { Object.defineProperty(object, name, { value, writable: true, configurable: true }); }

///|
// a property that is computed the first time it is read
pub extern "js" fn js_define_getter(
  object : JsObject,
  name : String,
  read : () -> JsValue,
) -> Unit =
  #| (object, name, read) => { Object.defineProperty(object, name, { get: read, enumerable: true, configurable: true }); }

///|
pub extern "js" fn memory_data_view(
  memory : WasmMemory,
  offset : Int32,
  length : Int32,
) -> JsDataView =
  #| (memory, offset, length) => new DataView(memory.buffer, offset, length)

///|
pub extern "js" fn bytes_set(
  target : JsUint8Array,
  source : FixedArray[Byte],
) -> Unit =
  #| (target, source) => target.set(source)

///|
pub extern "js" fn float_set(
  target : JsFloat32Array,
  index : Int32,
  value : Float,
) -> Unit =
  #| (target, index, value) => { target[index] = value; }

///|
pub extern "js" fn js_array_finite_numbers(value : JsValue) -> Bool =
  #|(value) => {
  #|  if (!Array.isArray(value) && !ArrayBuffer.isView(value)) { return false; }
  #|  for (let i = 0; i < value.length; i++) { const v = value[i]; if (typeof v !== "number" || !Number.isFinite(v)) { return false; } }
  #|  return true;
  #|}

///|
pub extern "js" fn js_array_whole_numbers(value : JsValue) -> Bool =
  #|(value) => {
  #|  if (!Array.isArray(value) && !ArrayBuffer.isView(value)) { return false; }
  #|  for (let i = 0; i < value.length; i++) { const v = value[i]; if (!Number.isInteger(v) || v < 0 || v > 4294967295) { return false; } }
  #|  return true;
  #|}

///|
pub extern "js" fn js_is_byte_array(value : JsValue) -> Bool =
  #|(value) => value instanceof Uint8Array || value instanceof Uint8ClampedArray

///|
// a plain array whose every element is a byte
pub extern "js" fn js_array_bytes(value : JsValue) -> Bool =
  #|(value) => {
  #|  if (!Array.isArray(value)) { return false; }
  #|  for (let i = 0; i < value.length; i++) { const v = value[i]; if (!Number.isInteger(v) || v < 0 || v > 255) { return false; } }
  #|  return true;
  #|}

///|
pub extern "js" fn bytes_set_array(
  target : JsUint8Array,
  source : JsValue,
) -> Unit =
  #|(target, source) => target.set(source)

///|
pub extern "js" fn js_numbers_copy(value : JsValue) -> JsArray =
  #| (value) => value.slice()

///|
pub extern "js" fn floats_set_array(
  target : JsFloat32Array,
  source : JsValue,
) -> Unit =
  #| (target, source) => target.set(source)

///|
pub extern "js" fn float_get(source : JsFloat32Array, index : Int32) -> Float =
  #| (source, index) => source[index]

///|
pub extern "js" fn js_i32_array_new(length : Int32) -> JsInt32Array =
  #| (length) => new Int32Array(length)

///|
pub extern "js" fn i32_set(
  target : JsInt32Array,
  index : Int32,
  value : Int32,
) -> Unit =
  #| (target, index, value) => { target[index] = value; }

///|
pub extern "js" fn js_f32_array_new(length : Int32) -> JsFloat32Array =
  #| (length) => new Float32Array(length)

///|
pub extern "js" fn js_u32_array_new(length : Int32) -> JsUint32Array =
  #| (length) => new Uint32Array(length)

///|
pub extern "js" fn js_u8_array_new(length : Int32) -> JsUint8Array =
  #| (length) => new Uint8Array(length)

///|
pub extern "js" fn u8_get(source : JsUint8Array, index : Int32) -> Int32 =
  #| (source, index) => source[index]

///|
pub extern "js" fn u8_set(
  target : JsUint8Array,
  index : Int32,
  value : Int32,
) -> Unit =
  #| (target, index, value) => { target[index] = value & 255; }

///|
// one native pass validates and packs rgb in 0..1, three per vertex, as RGBA8
// words with red in the low byte; -1 names a value outside 0..1
pub extern "js" fn colours_pack(
  target : JsUint32Array,
  source : JsValue,
) -> Int32 =
  #|(target, source) => {
  #|  for (let i = 0; i < target.length; i++) {
  #|    const r = source[i * 3], g = source[i * 3 + 1], b = source[i * 3 + 2];
  #|    if (!(r >= 0 && r <= 1) || !(g >= 0 && g <= 1) || !(b >= 0 && b <= 1)) { return -1; }
  #|    target[i] = (Math.round(r * 255) | (Math.round(g * 255) << 8) | (Math.round(b * 255) << 16) | 0xFF000000) >>> 0;
  #|  }
  #|  return 0;
  #|}

///|
// one native pass validates and packs a skin: four bone indices and four
// weights per vertex, the weights scaled to sum to exactly 255. -1 names a
// bone index outside the skin, -2 a weight that is not a positive number or a
// vertex whose weights are all zero
pub extern "js" fn skin_pack(
  target : JsUint32Array,
  indices : JsValue,
  weights : JsValue,
  bone_count : Int32,
  vertex_count : Int32,
) -> Int32 =
  #|(target, indices, weights, boneCount, vertexCount) => {
  #|  for (let v = 0; v < vertexCount; v++) {
  #|    let total = 0;
  #|    for (let k = 0; k < 4; k++) {
  #|      const i = indices[v * 4 + k], w = weights[v * 4 + k];
  #|      if (!Number.isInteger(i) || i < 0 || i >= boneCount) { return -1; }
  #|      if (typeof w !== 'number' || !Number.isFinite(w) || w < 0) { return -2; }
  #|      total += w;
  #|    }
  #|    if (!(total > 0)) { return -2; }
  #|    const q = [0, 0, 0, 0];
  #|    let sum = 0, best = 0;
  #|    for (let k = 0; k < 4; k++) {
  #|      const w = weights[v * 4 + k];
  #|      q[k] = Math.round(w * 255 / total);
  #|      sum += q[k];
  #|      if (w > weights[v * 4 + best]) { best = k; }
  #|    }
  #|    q[best] += 255 - sum;
  #|    target[v * 2] = (indices[v * 4] | (indices[v * 4 + 1] << 8) | (indices[v * 4 + 2] << 16) | (indices[v * 4 + 3] << 24)) >>> 0;
  #|    target[v * 2 + 1] = (q[0] | (q[1] << 8) | (q[2] << 16) | (q[3] << 24)) >>> 0;
  #|  }
  #|  return 0;
  #|}

///|
pub extern "js" fn u32_set(
  target : JsUint32Array,
  index : Int32,
  value : UInt32,
) -> Unit =
  #| (target, index, value) => { target[index] = value; }

///|
pub extern "js" fn view_u32(view : JsDataView, byte_offset : Int32) -> Int32 =
  #| (view, byteOffset) => view.getUint32(byteOffset, true)

///|
pub extern "js" fn view_i32(view : JsDataView, byte_offset : Int32) -> Int32 =
  #| (view, byteOffset) => view.getInt32(byteOffset, true)

///|
pub extern "js" fn view_f32(view : JsDataView, byte_offset : Int32) -> Float =
  #| (view, byteOffset) => view.getFloat32(byteOffset, true)

///|
pub extern "js" fn wasm_apply(exports : JsObject, length : Int32) -> Int32 =
  #| (exports, length) => exports.apply(length)

///|
pub extern "js" fn wasm_begin_revision(exports : JsObject) -> Int32 =
  #| (exports) => exports.begin_revision()

///|
pub extern "js" fn wasm_commit_revision(exports : JsObject) -> Int32 =
  #| (exports) => exports.commit_revision()

///|
pub extern "js" fn wasm_rollback_revision(exports : JsObject) -> Int32 =
  #| (exports) => exports.rollback_revision()

///|
pub extern "js" fn wasm_observe(exports : JsObject) -> Unit =
  #| (exports) => exports.observe()

///|
pub extern "js" fn wasm_observe_active(exports : JsObject) -> Unit =
  #| (exports) => exports.observe_active()

///|
pub extern "js" fn wasm_observe_evaluated(
  exports : JsObject,
  tick : Int32,
) -> Int32 =
  #| (exports, tick) => exports.observe_evaluated(tick)

///|
pub extern "js" fn wasm_evaluated_snapshot_lo(exports : JsObject) -> Int32 =
  #| (exports) => exports.evaluated_snapshot_lo()

///|
pub extern "js" fn wasm_evaluated_snapshot_hi(exports : JsObject) -> Int32 =
  #| (exports) => exports.evaluated_snapshot_hi()

///|
pub extern "js" fn wasm_evaluated_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.evaluated_length()

///|
pub extern "js" fn wasm_observe_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.observe_address()

///|
pub extern "js" fn wasm_query(
  exports : JsObject,
  x : Int32,
  y : Int32,
) -> Int32 =
  #| (exports, x, y) => exports.query(x, y)

///|
pub extern "js" fn wasm_note_query(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.note_query(id)

///|
pub extern "js" fn wasm_install(exports : JsObject) -> Unit =
  #| (exports) => exports.install()

///|
pub extern "js" fn wasm_install_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.install_address()

///|
pub extern "js" fn wasm_install_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.install_length()

///|
pub extern "js" fn wasm_render(exports : JsObject) -> Int32 =
  #| (exports) => exports.render()

///|
pub extern "js" fn wasm_warm_simulation(
  exports : JsObject,
  target_tick : Int32,
  budget : Int32,
) -> Int32 =
  #| (exports, targetTick, budget) => exports.warm_simulation(targetTick, budget)

///|
pub extern "js" fn wasm_sim_active(exports : JsObject) -> Int32 =
  #| (exports) => exports.sim_active()

///|
pub extern "js" fn wasm_sim_checkpoints(exports : JsObject) -> Int32 =
  #| (exports) => exports.sim_checkpoints()

///|
pub extern "js" fn wasm_sim_last_steps(exports : JsObject) -> Int32 =
  #| (exports) => exports.sim_last_steps()

///|
pub extern "js" fn wasm_sim_digest_lo(exports : JsObject) -> Int32 =
  #| (exports) => exports.sim_digest_lo()

///|
pub extern "js" fn wasm_sim_digest_hi(exports : JsObject) -> Int32 =
  #| (exports) => exports.sim_digest_hi()

///|
pub extern "js" fn wasm_plan_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.plan_address()

///|
pub extern "js" fn wasm_plan_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.plan_length()

///|
pub extern "js" fn wasm_render_at(exports : JsObject, tick : Int32) -> Int32 =
  #| (exports, tick) => exports.render_at(tick)

///|
pub extern "js" fn wasm_revision(exports : JsObject) -> Int32 =
  #| (exports) => exports.revision()

///|
pub extern "js" fn wasm_tick(exports : JsObject) -> Int32 =
  #| (exports) => exports.tick()

///|
pub extern "js" fn wasm_tick_rate(exports : JsObject) -> Int32 =
  #| (exports) => exports.tick_rate()

///|
pub extern "js" fn wasm_time_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.time_address()

///|
pub extern "js" fn wasm_physics_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.physics_address()

///|
pub extern "js" fn wasm_physics_report(
  exports : JsObject,
  tick : Int32,
) -> Int32 =
  #| (exports, tick) => exports.physics_report(tick)

///|
pub extern "js" fn wasm_particles_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.particles_address()

///|
pub extern "js" fn wasm_cluster_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.cluster_address()

///|
pub extern "js" fn wasm_cluster_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.cluster_length()

///|
pub extern "js" fn wasm_particles_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.particles_length()

///|
pub extern "js" fn wasm_track_samples(
  exports : JsObject,
  tick : Int32,
) -> Int32 =
  #| (exports, tick) => exports.track_samples(tick)

///|
pub extern "js" fn wasm_noise_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.noise_address()

///|
pub extern "js" fn u8_array_copy(source : JsUint8Array) -> JsUint8Array =
  #| (source) => new Uint8Array(source)

///|
pub extern "js" fn wasm_scatter_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.scatter_address()

///|
pub extern "js" fn wasm_scatter_evaluate(
  exports : JsObject,
  tick : Int32,
) -> Int32 =
  #| (exports, tick) => exports.scatter_evaluate(tick)

///|
pub extern "js" fn wasm_scatter_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.scatter_length()

///|
pub extern "js" fn wasm_scatter_repeats(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.scatter_repeats(id)

///|
pub extern "js" fn wasm_ambient_model(exports : JsObject) -> Int32 =
  #| (exports) => exports.ambient_model()

///|
pub extern "js" fn wasm_lamp_shadows(exports : JsObject) -> Int32 =
  #| (exports) => exports.lamp_shadows()

///|
pub extern "js" fn wasm_sky_background(exports : JsObject) -> Int32 =
  #| (exports) => exports.sky_background()

///|
pub extern "js" fn wasm_haze(exports : JsObject) -> Int32 =
  #| (exports) => exports.haze()

///|
pub extern "js" fn wasm_haze_distance(exports : JsObject) -> Int32 =
  #| (exports) => exports.haze_distance()

///|
pub extern "js" fn wasm_entity_capacity(exports : JsObject) -> Int32 =
  #| (exports) => exports.entity_capacity()

///|
pub extern "js" fn wasm_asset_budget(exports : JsObject) -> Int32 =
  #| (exports) => exports.asset_budget()

///|
pub extern "js" fn wasm_entity_slots_used(exports : JsObject) -> Int32 =
  #| (exports) => exports.entity_slots_used()

///|
pub extern "js" fn wasm_star_field(exports : JsObject) -> Int32 =
  #| (exports) => exports.star_field()

///|
pub extern "js" fn wasm_aperture(exports : JsObject) -> Int32 =
  #| (exports) => exports.aperture()

///|
pub extern "js" fn wasm_focus(exports : JsObject) -> Int32 =
  #| (exports) => exports.focus()

///|
pub extern "js" fn wasm_auto_exposure(exports : JsObject) -> Int32 =
  #| (exports) => exports.auto_exposure()

///|
pub extern "js" fn wasm_colour_space(exports : JsObject) -> Int32 =
  #| (exports) => exports.colour_space()

///|
pub extern "js" fn wasm_brdf_model(exports : JsObject) -> Int32 =
  #| (exports) => exports.brdf_model()

///|
pub extern "js" fn wasm_sky_table_serial(exports : JsObject) -> Int32 =
  #| (exports) => exports.sky_table_serial()

///|
pub extern "js" fn wasm_brdf_table_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.brdf_table_address()

///|
pub extern "js" fn wasm_sky_table_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.sky_table_address()

///|
pub extern "js" fn wasm_sky_table_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.sky_table_length()

///|
pub extern "js" fn wasm_mesh_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.mesh_address()

///|
pub extern "js" fn wasm_mesh_upload(
  exports : JsObject,
  vertex_count : Int32,
  index_count : Int32,
) -> Int32 =
  #| (exports, vertexCount, indexCount) => exports.mesh_upload(vertexCount, indexCount)

///|
pub extern "js" fn wasm_mesh_update(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_update(id)

///|
pub extern "js" fn wasm_mesh_count(exports : JsObject) -> Int32 =
  #| (exports) => exports.mesh_count()

///|
pub extern "js" fn wasm_mesh_release(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_release(id)

///|
pub extern "js" fn wasm_mesh_referrer(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_referrer(id)

///|
pub extern "js" fn wasm_mesh_hash_low(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_hash_low(id)

///|
pub extern "js" fn wasm_mesh_hash_high(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_hash_high(id)

///|
pub extern "js" fn wasm_mesh_topology(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_topology(id)

///|
pub extern "js" fn wasm_mesh_read(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_read(id)

///|
pub extern "js" fn wasm_mesh_subdivide(
  exports : JsObject,
  id : Int32,
  levels : Int32,
) -> Int32 =
  #| (exports, id, levels) => exports.mesh_subdivide(id, levels)

///|
pub extern "js" fn wasm_mesh_topology_report(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.mesh_topology_report(id)

///|
pub extern "js" fn wasm_mesh_bake(
  exports : JsObject,
  id : Int32,
  channels : Int32,
  rays : Int32,
  seed : Int32,
  max_thickness : Int32,
) -> Int32 =
  #| (exports, id, channels, rays, seed, maxThickness) => exports.mesh_bake(id, channels, rays, seed, maxThickness)

///|
pub extern "js" fn wasm_mesh_bake_copy(
  exports : JsObject,
  source_id : Int32,
  target_id : Int32,
  vertex_count : Int32,
) -> Int32 =
  #| (exports, sourceId, targetId, vertexCount) => exports.mesh_bake_copy(sourceId, targetId, vertexCount)

///|
pub extern "js" fn wasm_mesh_colours(
  exports : JsObject,
  id : Int32,
  count : Int32,
) -> Int32 =
  #| (exports, id, count) => exports.mesh_colours(id, count)

///|
pub extern "js" fn wasm_mesh_colours_copy(
  exports : JsObject,
  source_id : Int32,
  target_id : Int32,
  vertex_count : Int32,
) -> Int32 =
  #| (exports, sourceId, targetId, vertexCount) => exports.mesh_colours_copy(sourceId, targetId, vertexCount)

///|
pub extern "js" fn wasm_mesh_charts_set(
  exports : JsObject,
  id : Int32,
  word_count : Int32,
) -> Int32 =
  #| (exports, id, wordCount) => exports.mesh_charts_set(id, wordCount)

///|
pub extern "js" fn wasm_mesh_charts_length(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.mesh_charts_length(id)

///|
pub extern "js" fn wasm_mesh_charts_read(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.mesh_charts_read(id)

///|
pub extern "js" fn wasm_mesh_colours_length(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.mesh_colours_length(id)

///|
pub extern "js" fn wasm_mesh_colours_read(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.mesh_colours_read(id)

///|
pub extern "js" fn wasm_mesh_skin(
  exports : JsObject,
  id : Int32,
  bone_count : Int32,
  vertex_count : Int32,
) -> Int32 =
  #| (exports, id, boneCount, vertexCount) => exports.mesh_skin(id, boneCount, vertexCount)

///|
pub extern "js" fn wasm_mesh_skin_read(exports : JsObject, id : Int32) -> Int32 =
  #| (exports, id) => exports.mesh_skin_read(id)

///|
pub extern "js" fn wasm_bones_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.bones_address()

///|
pub extern "js" fn wasm_bones_length(exports : JsObject) -> Int32 =
  #| (exports) => exports.bones_length()

///|
pub extern "js" fn wasm_texture_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.texture_address()

///|
pub extern "js" fn wasm_model_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.mesh_data_address()

///|
pub extern "js" fn wasm_texture_upload(
  exports : JsObject,
  width : Int32,
  height : Int32,
  wrap : Int32,
  filter : Int32,
  byte_count : Int32,
) -> Int32 =
  #| (exports, width, height, wrap, filter, byteCount) => exports.texture_upload(width, height, wrap, filter, byteCount)

///|
pub extern "js" fn wasm_texture_count(exports : JsObject) -> Int32 =
  #| (exports) => exports.texture_count()

///|
pub extern "js" fn wasm_texture_total_bytes(exports : JsObject) -> Int32 =
  #| (exports) => exports.texture_total_bytes()

///|
pub extern "js" fn wasm_texture_release(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.texture_release(id)

///|
pub extern "js" fn wasm_texture_referrer(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.texture_referrer(id)

///|
pub extern "js" fn wasm_canonical_address(exports : JsObject) -> Int32 =
  #| (exports) => exports.canonical_address()

///|
pub extern "js" fn wasm_canonical_digest(exports : JsObject) -> Int32 =
  #| (exports) => exports.canonical_digest()

///|
pub extern "js" fn wasm_texture_hash_low(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.texture_hash_low(id)

///|
pub extern "js" fn wasm_texture_hash_high(
  exports : JsObject,
  id : Int32,
) -> Int32 =
  #| (exports, id) => exports.texture_hash_high(id)

///|
pub extern "js" fn wasm_diffusion_reset(
  exports : JsObject,
  seed : Int32,
) -> Int32 =
  #| (exports, seed) => exports.diffusion_reset(seed)

///|
pub extern "js" fn wasm_diffusion_loss(exports : JsObject) -> Float =
  #| (exports) => exports.diffusion_loss()

///|
pub extern "js" fn wasm_diffusion_initial_loss(exports : JsObject) -> Float =
  #| (exports) => exports.diffusion_initial_loss()

///|
pub extern "js" fn wasm_diffusion_best_loss(exports : JsObject) -> Float =
  #| (exports) => exports.diffusion_best_loss()

///|
pub extern "js" fn wasm_diffusion_final_loss(exports : JsObject) -> Float =
  #| (exports) => exports.diffusion_final_loss()

///|
pub extern "js" fn wasm_diffusion_evaluate(
  exports : JsObject,
  length : Int32,
) -> Float =
  #| (exports, length) => exports.diffusion_evaluate(length)

///|
pub extern "js" fn wasm_diffusion_hash(exports : JsObject) -> UInt64 =
  #| (exports) => exports.diffusion_hash()

///|
pub extern "js" fn wasm_diffusion_hash_low(exports : JsObject) -> Int32 =
  #| (exports) => exports.diffusion_hash_low()

///|
pub extern "js" fn wasm_diffusion_hash_high(exports : JsObject) -> Int32 =
  #| (exports) => exports.diffusion_hash_high()

///|
pub extern "js" fn wasm_diffusion_checkpoint(exports : JsObject) -> Int32 =
  #| (exports) => exports.diffusion_checkpoint()

///|
pub extern "js" fn wasm_diffusion_restore(
  exports : JsObject,
  length : Int32,
) -> Int32 =
  #| (exports, length) => exports.diffusion_restore(length)

///|
pub extern "js" fn wasm_diffusion_learn(
  exports : JsObject,
  length : Int32,
  width : Int32,
  height : Int32,
  epochs : Int32,
  seed : Int32,
) -> Int32 =
  #| (exports, length, width, height, epochs, seed) => exports.diffusion_learn(length, width, height, epochs, seed)

///|
pub extern "js" fn wasm_diffusion_denoise(
  exports : JsObject,
  length : Int32,
  width : Int32,
  height : Int32,
  passes : Int32,
  strength : Int32,
) -> Int32 =
  #| (exports, length, width, height, passes, strength) => exports.diffusion_denoise(length, width, height, passes, strength)

///|
// The engine's bytes for the device that asks: `gc_url` is the build that needs
// WasmGC, `url` the one that runs wherever plain WebAssembly does. The first is
// taken when this engine validates it, and otherwise the second, so a device
// without WasmGC runs the same engine from its other build
pub extern "js" fn load_agent_field_ffi(
  gc_url : String,
  url : String,
  create : (Bytes) -> JsValue,
) -> JsPromise[JsValue] =
  #| async (gcUrl, url, create) => create(await (async () => {
  #|   const response = await fetch(gcUrl);
  #|   if (response.ok) {
  #|     const bytes = new Uint8Array(await response.arrayBuffer());
  #|     if (WebAssembly.validate(bytes)) return bytes;
  #|   }
  #|   console.warn("engine: no WasmGC here, so the page loads the plain WebAssembly build");
  #|   const fallback = await fetch(url);
  #|   if (!fallback.ok) throw new Error(`Unable to load engine Wasm: ${fallback.status}`);
  #|   return new Uint8Array(await fallback.arrayBuffer());
  #| })())

///|
pub extern "js" fn js_promise_resolve(value : JsValue) -> JsPromise[JsValue] =
  #| (value) => Promise.resolve(value)

///|
pub extern "js" fn js_promise_then(
  promise : JsValue,
  on_success : (JsValue) -> JsValue,
  on_error : (JsValue) -> JsValue,
) -> JsPromise[JsValue] =
  #| (promise, onSuccess, onError) => promise.then(onSuccess, onError)

///|
pub extern "js" fn performance_now() -> Float =
  #| () => performance.now()

///|
pub fn js_int(value : JsValue, key : String) -> Int32 {
  js_whole(js_get(value, key))
}

///|
pub fn js_float(value : JsValue, key : String) -> Float {
  from_js(js_get(value, key))
}

///|
pub fn js_string(value : JsValue, key : String) -> String {
  from_js(js_get(value, key))
}

///|
pub fn js_bool(value : JsValue, key : String) -> Bool {
  from_js(js_get(value, key))
}

///|
pub fn[T] js_result(result : Result[T, Error]) -> JsValue {
  match result {
    Ok(value) => to_js(value)
    Err(error) => {
      js_throw(js_error(error.to_string()))
      js_undefined()
    }
  }
}

///|
pub extern "js" fn js_apply(
  callback : JsValue,
  receiver : JsValue,
  args : JsArray,
) -> JsValue =
  #| (callback, receiver, args) => callback.apply(receiver, args)

///|
pub extern "js" fn json_stringify(value : JsValue) -> String =
  #| (value) => JSON.stringify(value, null, 2)
