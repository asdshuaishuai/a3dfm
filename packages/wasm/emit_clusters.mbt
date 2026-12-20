///|
// The blocks of what the frame draws (GM-15's cluster culling; the blocks
// themselves are `packages/core/assets/mesh_clusters.mbt`, and which a class of
// passes needs is `cluster_runs` in `packages/core/view.mbt`): for each record
// of the plan's first span, in its order, four words — where the runs of the
// entity's blocks stand in the pool after the records' words and how many there
// are, for the passes that look through the camera and for those that look
// through the key light's shadow box or a lamp's cone. A draw whose sphere
// stands wholly inside what a class projects names no run (every block is
// drawn), one wholly outside it names none (nothing is drawn in that class),
// and the rest are read block by block where a block can lie past a side at
// all; a draw without blocks (a shape, a skinned mesh, a mesh that moves with
// every frame), or with more runs than the pool or a draw is worth, is whole.
// The words are derived from the plan and the install it was laid out from, so
// they join no hash; the header carries the plan's own hash for the bridge to
// hold them to. Switched off (`cluster_culling`), every draw is whole and the
// plan is the same. Nothing is made per draw: the frame's fit took every
// draw's sphere and its place in both frames, the skin is made once, and the
// sides of a draw that is read go into a scratch
fn emit_clusters(
  world : @core.World,
  view : @core.View,
  matters : FixedArray[Bool],
  offsets : FixedArray[Int32],
  places : FixedArray[Float],
  matrices : FixedArray[@core.Mat4],
  written : FixedArray[Bool],
  origin : @core.Vec3L,
  count : Int32,
  plan_hash : UInt64,
) -> Unit {
  let base = @core.CLUSTER_ADDRESS
  // the pool follows the plan's own records, so that a frame with nothing in
  // it leaves the region as short as its records: the bridge copies the words
  let pool_start = @core.CLUSTER_HEADER_WORDS + count * @core.CLUSTER_WORDS
  memory_store_i32(base, @core.CLUSTER_MAGIC)
  memory_store_i32(base + 4, 1)
  memory_store_i32(base + 8, @core.CLUSTER_INDICES)
  memory_store_i32(base + 12, count)
  memory_store_i32(base + 20, hash_lo(plan_hash))
  memory_store_i32(base + 24, hash_hi(plan_hash))
  for record in 0..<count {
    for word in 0..<@core.CLUSTER_WORDS {
      memory_store_i32(
        base +
        (@core.CLUSTER_HEADER_WORDS + record * @core.CLUSTER_WORDS + word) * 4,
        0,
      )
    }
  }
  runtime.cluster_length = pool_start
  runtime.cluster_left_view = 0
  runtime.cluster_left_cast = 0
  runtime.cluster_reads = 0
  if !runtime.cluster_on || count == 0 {
    memory_store_i32(base + 16, 0)
    memory_store_i32(base + 28, 0)
    memory_store_i32(base + 32, 0)
    return
  }
  let runs = runtime.cluster_scratch
  let planes = runtime.cluster_planes
  // every draw's sphere, whether the frustum holds it, and its place in the
  // camera's frame and in the light's: the frame's fit took them once
  let fit = runtime.shadow_fit
  let radii = fit.radii
  let frustum_held = fit.held
  let camera = fit.camera
  let light = fit.light
  let aperture = Float::from_int(world.aperture()) / 65536.0F
  let focus = Float::from_int(world.focus()) / 65536.0F
  let skin = view.cluster_skin(runtime.frame_height, aperture, focus)
  let none = FixedArray::make(0, 0.0F)
  let mut pool : Int32 = 0
  let mut left_view = 0
  let mut left_cast = 0
  for index in 0..<world.used() {
    if !matters[index] {
      continue
    }
    let entity = world.entity(index)
    // the particles are an emitter's draw, instanced over its mesh: whole
    if world.emitter(index).alive() {
      continue
    }
    let mesh = if entity.shape() == @core.SHAPE_MESH {
      runtime.meshes.get(entity.mesh_id())
    } else {
      None
    }
    // a skinned mesh's places are a palette's, and the sphere the frame reads
    // its entity by is its bind pose's: the frame says nothing of its blocks
    if mesh is Some(skinned) && skinned.is_skinned() {
      continue
    }
    // the blocks the frame reads this draw by: none for a shape, a mesh that
    // draws lines or holds less than two blocks, and a geometry met for the
    // first time
    let blocks = if mesh is Some(_) {
      runtime.meshes.cluster_count(entity.mesh_id())
    } else {
      0
    }
    let spheres = if blocks > 0 {
      runtime.meshes.cluster_spheres()
    } else {
      none
    }
    let record = (offsets[index] - @core.REQUEST_HEADER_WORDS) /
      @core.PLAN_RECORD_WORDS
    let row = base +
      (@core.CLUSTER_HEADER_WORDS + record * @core.CLUSTER_WORDS) * 4
    let at = index * 3
    let radius = radii[index]
    // how far past a side through its place one of its blocks can lie: a side
    // the place stands further from than that has none of them past it. A
    // root's matrix is its own; a child's was written by its chain
    let span = if blocks > 0 { runtime.meshes.cluster_span() } else { 0.0F }
    let margin = if blocks <= 0 {
      @core.CLUSTER_NO_BLOCKS
    } else if entity.parent_id() == 0 {
      entity.cluster_margin(blocks, span, runtime.meshes.cluster_least())
    } else {
      @core.cluster_chain_margin(matrices[index], span)
    }
    // the pixels a vertex may move by: the jitter, an outline's width, and a
    // line's, which the line stage grows its quads by on the screen
    let pixels = 1.0F +
      Float::from_int(entity.outline_width() + entity.line_width()) / 65536.0F
    for class in @core.CLUSTER_VIEW..<=@core.CLUSTER_CAST {
      // whole by the entity's own sphere, or none by it; in between, which sides
      // a block can lie past, and by those alone it is read block by block
      let standing = if class == @core.CLUSTER_VIEW {
        view.cluster_whole(
          frustum_held[index],
          camera[at],
          camera[at + 1],
          camera[at + 2],
          radius,
          skin,
          pixels,
          margin,
        )
      } else {
        view.cluster_casts(
          light[at],
          light[at + 1],
          light[at + 2],
          places[at],
          places[at + 1],
          places[at + 2],
          radius,
          margin,
        )
      }
      // what the class leaves of the entity: all of it, the blocks outside its
      // runs, or nothing
      let mut left = 0
      if standing == -1 {
        memory_store_i32(row + class * 8 + 4, -1)
        left = match mesh {
          Some(read) => if read.is_lines() { 0 } else { read.index_count() / 3 }
          None => @core.shape_triangles(entity.shape())
        }
      } else if standing > 0 {
        match mesh {
          Some(read) => {
            // the matrix of the draw as the frame lays it out, written now
            // unless the places wrote it with a chain: a kept record's slot
            // may hold another's
            world.frame_matrix(index, origin, matrices, written)
            runtime.cluster_reads += 1
            let held = @core.cluster_runs(
              spheres,
              blocks,
              matrices[index],
              view,
              class,
              standing,
              skin,
              pixels,
              runs,
              planes,
            )
            let indices = read.index_count()
            if held == -1 {
              memory_store_i32(row + class * 8 + 4, -1)
              left = indices / 3
            } else if held > 0 && pool + held * 2 <= @core.CLUSTER_POOL_WORDS {
              let full = @core.CLUSTER_INDICES / 3
              let last = @core.cluster_block_triangles(indices, blocks - 1)
              let first_word = base + (pool_start + pool) * 4
              let mut drawn = 0
              for run in 0..<held {
                memory_store_i32(first_word + run * 8, runs[run * 2])
                memory_store_i32(first_word + run * 8 + 4, runs[run * 2 + 1])
                let start = runs[run * 2]
                let span = runs[run * 2 + 1]
                drawn += if start + span == blocks {
                  (span - 1) * full + last
                } else {
                  span * full
                }
              }
              memory_store_i32(row + class * 8, pool)
              memory_store_i32(row + class * 8 + 4, held)
              pool += held * 2
              left = indices / 3 - drawn
            }
          }
          None => ()
        }
      }
      if class == @core.CLUSTER_VIEW {
        left_view += left
      } else {
        left_cast += left
      }
    }
  }
  runtime.cluster_length = pool_start + pool
  runtime.cluster_left_view = left_view
  runtime.cluster_left_cast = left_cast
  memory_store_i32(base + 16, pool)
  memory_store_i32(base + 28, left_view)
  memory_store_i32(base + 32, left_cast)
}

///|
#export_name("cluster_address")
pub fn cluster_address() -> Int32 {
  @core.CLUSTER_ADDRESS
}

///|
// how many words the last frame wrote into the block region
#export_name("cluster_length")
pub fn cluster_length() -> Int32 {
  runtime.cluster_length
}

///|
// the blocks of what a frame draws, for the tests and the benchmarks: switched
// off, every draw is whole and the plan is the same
#export_name("cluster_culling")
pub fn cluster_culling(on : Int32) -> Int32 {
  runtime.cluster_on = on != 0
  0
}

///|
// how many triangles the last frame left out of the passes that look through
// the camera, and of those that look through the light
#export_name("cluster_left_view")
pub fn cluster_left_view() -> Int32 {
  runtime.cluster_left_view
}

///|
#export_name("cluster_left_cast")
pub fn cluster_left_cast() -> Int32 {
  runtime.cluster_left_cast
}

///|
// how many draws the last frame read block by block, over both classes
#export_name("cluster_reads")
pub fn cluster_reads() -> Int32 {
  runtime.cluster_reads
}
