///|
// The blocks of a draw's mesh that a pass draws (GM-15's cluster culling; the
// blocks are `packages/core/assets/mesh_clusters.mbt`, the words `emit_clusters`
// in the wasm host). Per record of the plan's first span the words say, for the
// passes that look through the camera and for those that look through the
// light, where the runs of the entity's blocks stand and how many there are: 0
// is every block, -1 none. A pass asks a group's cover in its class and reads
// each run's place in the index buffer; a run is drawn as the draw it always
// was over that range, so the triangles a frame draws keep their order and
// nothing a pass can show is left out. The words are honoured for a group of
// one draw that is not a particle system's: the instances of a group share one
// index range, and a system's are the particles. A plan without the words —
// made by hand, or one whose region another plan left — draws whole, as every
// plan did before

///|
// the class of a pass that draws whole whatever the words say: the probe's
// faces look from elsewhere than the camera
const CLUSTER_ALL : Int32 = -1

///|
fn group_words(group : DrawGroup) -> JsValue {
  let words = group.clusters
  if js_is_null(words) || js_is_undefined(words) {
    js_undefined()
  } else if !group_typed(group) ||
    group.slots.length() != 1 ||
    group_particles(group, 0) > 0 ||
    group_records(group) <= group.slots[0] {
    js_undefined()
  } else {
    words
  }
}

///|
// where a class's two words stand for a group's draw in the plan's block words
fn group_word_at(group : DrawGroup, class : Int32) -> Int32 {
  @core.CLUSTER_HEADER_WORDS + group.slots[0] * @core.CLUSTER_WORDS + class * 2
}

///|
// the records the words hold, as their header says: below none, or more than
// the words can hold, is none (the bridge holds the count to the plan's own)
fn group_records(group : DrawGroup) -> Int32 {
  let typed : JsInt32Array = from_js(group.clusters)
  let records = i32_get(typed, 3)
  if records < 0 ||
    @core.CLUSTER_HEADER_WORDS + records * @core.CLUSTER_WORDS >
    js_array_length(group.clusters) {
    0
  } else {
    records
  }
}

///|
// how a group covers a class of passes: 0 every block, -1 none, and otherwise
// how many runs of blocks
fn group_cover(group : DrawGroup, class : Int32) -> Int32 {
  if class == CLUSTER_ALL {
    return 0
  }
  let words = group_words(group)
  if js_is_undefined(words) {
    return 0
  }
  let typed : JsInt32Array = from_js(words)
  let at = group_word_at(group, class)
  let length = js_array_length(words)
  if at + 1 >= length {
    return 0
  }
  let count = i32_get(typed, at + 1)
  // the runs themselves have to be inside what the host wrote; anything else
  // is read as a draw that is whole
  if count < -1 ||
    count > @core.CLUSTER_MAX_RUNS ||
    (
      count > 0 &&
      (group_pool(group, class) + count * 2 > length || i32_get(typed, at) < 0)
    ) {
    0
  } else {
    count
  }
}

///|
// where a class's runs stand in the plan's block words: the pool after the
// records the plan has, and the draw's own place in it
fn group_pool(group : DrawGroup, class : Int32) -> Int32 {
  let typed : JsInt32Array = from_js(group.clusters)
  @core.CLUSTER_HEADER_WORDS +
  group_records(group) * @core.CLUSTER_WORDS +
  i32_get(typed, group_word_at(group, class))
}

///|
// a run of a class as an index range: the index it starts at and how many it
// covers, the mesh's last block no longer than the mesh
fn group_run(
  group : DrawGroup,
  class : Int32,
  run : Int32,
  index_count : Int32,
) -> (Int32, Int32) {
  let typed : JsInt32Array = from_js(group.clusters)
  let pool = group_pool(group, class) + run * 2
  let first = i32_get(typed, pool) * @core.CLUSTER_INDICES
  let mut count = i32_get(typed, pool + 1) * @core.CLUSTER_INDICES
  if first + count > index_count {
    count = index_count - first
  }
  (first, count)
}

///|
// the share of a mesh's triangles a class of passes draws of a group: all of
// them, none, or what its runs cover. What the cost model counts a draw's
// geometry at in each of its passes
fn group_share(group : DrawGroup, class : Int32, index_count : Int32) -> Float {
  let cover = group_cover(group, class)
  if cover == 0 {
    return 1.0F
  }
  if cover == -1 || index_count <= 0 {
    return 0.0F
  }
  let mut kept = 0
  for run in 0..<cover {
    let (_, count) = group_run(group, class, run, index_count)
    kept += count / 3
  }
  Float::from_int(kept) / Float::from_int(index_count / 3)
}

///|
// a group's draw on WebGL2 for a class of passes: its blocks' index ranges,
// each instanced as the group is
fn gl_draw_blocks(
  gl : Gl,
  group : DrawGroup,
  class : Int32,
  mesh : GpuMesh,
  instances : Int32,
) -> Unit {
  let cover = group_cover(group, class)
  if cover == 0 {
    gl_draw_elements_instanced(
      gl,
      gl_const(gl, "TRIANGLES"),
      mesh.index_count,
      gl_const(gl, "UNSIGNED_INT"),
      0,
      instances,
    )
    return
  }
  for run in 0..<cover {
    let (first, count) = group_run(group, class, run, mesh.index_count)
    gl_draw_elements_instanced(
      gl,
      gl_const(gl, "TRIANGLES"),
      count,
      gl_const(gl, "UNSIGNED_INT"),
      first * 4,
      instances,
    )
  }
}

///|
// the same on WebGPU
fn gpu_draw_blocks(
  render_pass : GpuRenderPassEncoder,
  group : DrawGroup,
  class : Int32,
  mesh : WebGpuMesh,
  instances : Int32,
) -> Unit {
  let cover = group_cover(group, class)
  if cover == 0 {
    gpu_pass_draw_indexed_instanced(render_pass, mesh.index_count, instances)
    return
  }
  for run in 0..<cover {
    let (first, count) = group_run(group, class, run, mesh.index_count)
    gpu_pass_draw_indexed_from(render_pass, count, instances, first)
  }
}
