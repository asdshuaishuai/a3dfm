///|
// `blocks` spheres of `radius` in a row along x, `step` apart and centred on
// the axis, four floats each as the store keeps them
fn cluster_row(
  blocks : Int32,
  step : Float,
  radius : Float,
) -> FixedArray[Float] {
  FixedArray::makei(blocks * 4, fn(index : Int32) -> Float {
    let block = index / 4
    let part = index % 4
    if part == 0 {
      (Float::from_int(block) - Float::from_int(blocks - 1) * 0.5F) * step
    } else if part == 3 {
      radius
    } else {
      0.0F
    }
  })
}

///|
// a camera six in front of the origin, the light above and behind it, no lamp
fn cluster_view() -> View {
  View::new(
    view_frustum(view_place(0.0F, 0.0F, 6.0F), view_place(0.0F, 0.0F, 0.0F)),
    ShadowBox::build(view_place(0.0F, 8.0F, 4.0F)),
    FixedArray::make(0, LampCone::{ x: 0.0F, y: 0.0F, z: 0.0F, }),
  )
}

///|
fn cluster_read(
  spheres : FixedArray[Float],
  blocks : Int32,
  matrix : Mat4,
  class : Int32,
  limit : Int32,
) -> (Int32, FixedArray[Int32]) {
  let runs = FixedArray::make(limit * 2, 0)
  // the sides of a class as floats: twelve at the most, six each
  let planes = FixedArray::make(
    2 * CLUSTER_CAMERA_PLANES * CLUSTER_PLANE_FLOATS,
    0.0F,
  )
  let view = cluster_view()
  let count = cluster_runs(
    spheres,
    blocks,
    matrix,
    view,
    class,
    CLUSTER_ALL_SIDES,
    view.frustum.cluster_skin(FRAME_HEIGHT, 0.0F, 1.0F),
    0.0F,
    runs,
    planes,
  )
  (count, runs)
}

///|
fn cluster_matrix(values : FixedArray[Float]) -> Mat4 {
  Mat4::{ values, }
}

///|
fn cluster_moved(x : Float, y : Float, z : Float) -> Mat4 {
  let matrix = Mat4::identity()
  matrix.values[12] = x
  matrix.values[13] = y
  matrix.values[14] = z
  matrix
}

///|
test "clusters: a draw's blocks are read by the draw's own frustum, in the order of the index buffer" {
  // twelve blocks a unit and a half apart along x, each a quarter wide: at the
  // origin's depth the frame reaches 7.11 on either side of its axis, so the
  // nine about it are in and the three on either side are out, and the nine are
  // one run
  let (count, runs) = cluster_read(
    cluster_row(12, 1.5F, 0.25F),
    12,
    Mat4::identity(),
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 1)
  assert_eq(runs[0], 1)
  assert_eq(runs[1], 10)
  // moved three along x the row keeps the nine the frame now holds, and the
  // two it leaves are on the right
  let (count, runs) = cluster_read(
    cluster_row(12, 1.5F, 0.25F),
    12,
    cluster_moved(3.0F, 0.0F, 0.0F),
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 1)
  assert_eq(runs[0], 0)
  assert_eq(runs[1], 9)
}

///|
test "clusters: a stretch is read through the matrix, exactly" {
  // twice as wide along x the row's blocks stand four apart: the four inside
  // the frame's reach are in, the two on either side of them are out
  let stretched = cluster_matrix(
    FixedArray::makei(16, fn(index : Int32) -> Float {
      if index == 0 {
        2.0F
      } else if index == 5 || index == 10 || index == 15 {
        1.0F
      } else {
        0.0F
      }
    }),
  )
  let (count, runs) = cluster_read(
    cluster_row(8, 2.0F, 0.25F),
    8,
    stretched,
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 1)
  assert_eq(runs[0], 2)
  assert_eq(runs[1], 4)
}

///|
test "clusters: the row turned onto the camera's axis is read by its depth" {
  // a quarter turn about y: the row runs along z, and the block behind the
  // camera's near plane is the one out
  let quarter = cluster_matrix(
    FixedArray::makei(16, fn(index : Int32) -> Float {
      if index == 5 || index == 15 {
        1.0F
      } else if index == 2 || index == 8 {
        1.0F
      } else {
        0.0F
      }
    }),
  )
  let (count, runs) = cluster_read(
    cluster_row(8, 2.0F, 0.25F),
    8,
    quarter,
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 1)
  assert_eq(runs[1], 7)
  assert_true(runs[0] == 0 || runs[0] == 1)
}

///|
test "clusters: what lies wholly outside a class is none of it, and runs past the scratch are the whole draw" {
  // thirty up is behind the light: nothing of it casts
  let (count, _) = cluster_read(
    cluster_row(8, 2.0F, 0.25F),
    8,
    cluster_moved(0.0F, 30.0F, 0.0F),
    CLUSTER_CAST,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, -1)
  // and thirty along x is past every side of the frame
  let (count, _) = cluster_read(
    cluster_row(8, 2.0F, 0.25F),
    8,
    cluster_moved(30.0F, 0.0F, 0.0F),
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, -1)
  // within the shadow box the row is whole for what casts
  let (count, _) = cluster_read(
    cluster_row(8, 2.0F, 0.25F),
    8,
    Mat4::identity(),
    CLUSTER_CAST,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 0)
  // a row that keeps a block and drops the next, four times: four runs, one
  // block each, and more than a scratch of two holds
  let alternating = FixedArray::makei(8 * 4, fn(index : Int32) -> Float {
    let block = index / 4
    let part = index % 4
    if part == 0 {
      if block % 2 == 0 {
        0.0F
      } else {
        30.0F
      }
    } else if part == 3 {
      0.25F
    } else {
      0.0F
    }
  })
  let (count, runs) = cluster_read(
    alternating,
    8,
    Mat4::identity(),
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(count, 4)
  for run in 0..<4 {
    assert_eq(runs[run * 2], run * 2)
    assert_eq(runs[run * 2 + 1], 1)
  }
  let (count, _) = cluster_read(
    alternating,
    8,
    Mat4::identity(),
    CLUSTER_VIEW,
    2,
  )
  assert_eq(count, 0)
}

///|
test "clusters: a draw is whole or none by its own sphere, and read by its blocks only where one can lie past a side" {
  // the camera six in front of the origin, which stands six down its axis: the
  // frame reaches 7.11 across and 4.44 up there
  let frustum = view_frustum(
    view_place(0.0F, 0.0F, 6.0F),
    view_place(0.0F, 0.0F, 0.0F),
  )
  let skin = frustum.cluster_skin(FRAME_HEIGHT, 0.0F, 1.0F)
  // whole inside the frame, held or not
  assert_eq(
    frustum.cluster_whole(true, 0.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.25F),
    0,
  )
  assert_eq(
    frustum.cluster_whole(false, 0.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.25F),
    0,
  )
  // thirty across is past the frame's right side: none of it, by its sphere alone
  assert_eq(
    frustum.cluster_whole(false, 30.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.25F),
    -1,
  )
  // the frame's own reading holds it all the same: it is read, by its right
  // side alone
  assert_eq(
    frustum.cluster_whole(true, 30.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.25F),
    4,
  )
  // seven across, the place stands 0.07 inside the frame's right side: blocks
  // that can lie at most 0.05 past a side through the place cannot lie past
  // this one, and the draw is whole; blocks that can lie half a unit past one
  // can, and it is read
  assert_eq(
    frustum.cluster_whole(true, 7.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.05F),
    0,
  )
  assert_eq(
    frustum.cluster_whole(true, 7.0F, 0.0F, 6.0F, 1.0F, skin, 0.0F, 0.5F),
    4,
  )
  // a block that can lie past the bottom side as well is read by both
  assert_eq(
    frustum.cluster_whole(true, 7.0F, -4.0F, 6.0F, 1.0F, skin, 0.0F, 0.5F),
    36,
  )
  // a draw without blocks is whole wherever it stands
  assert_eq(
    frustum.cluster_whole(
      true,
      7.0F,
      0.0F,
      6.0F,
      1.0F,
      skin,
      0.0F,
      CLUSTER_NO_BLOCKS,
    ),
    0,
  )
  // behind the near plane, none of it
  assert_eq(
    frustum.cluster_whole(false, 0.0F, 0.0F, -2.0F, 1.0F, skin, 0.0F, 0.25F),
    -1,
  )
  // a camera without a frame draws everything
  let straight_down = view_frustum(
    view_place(0.0F, 6.0F, 0.0F),
    view_place(0.0F, 0.0F, 0.0F),
  )
  assert_false(straight_down.upright)
  assert_eq(
    straight_down.cluster_whole(
      false,
      30.0F,
      0.0F,
      6.0F,
      1.0F,
      straight_down.cluster_skin(FRAME_HEIGHT, 0.0F, 1.0F),
      0.0F,
      0.25F,
    ),
    0,
  )
}

///|
// a place in the light's frame, as the frame's fit takes it: across and up
// from the light, and how far in front of it
fn cluster_light_place(
  box : ShadowBox,
  x : Float,
  y : Float,
  z : Float,
) -> (Float, Float, Float) {
  let dx = x - box.ex
  let dy = y - box.ey
  let dz = z - box.ez
  (
    view_dot(dx, dy, dz, box.rx, box.ry, box.rz),
    view_dot(dx, dy, dz, box.ux, box.uy, box.uz),
    -view_dot(dx, dy, dz, box.zx, box.zy, box.zz),
  )
}

///|
test "clusters: what casts is whole or none by its sphere in the light's frame, a lamp's cone holds it, and its blocks are read only where one can lie past the box" {
  let view = cluster_view()
  let box = view.shadow
  assert_true(box.aimed)
  // the origin is on the box's axis, nine in front of the light: whole
  let (across, rise, front) = cluster_light_place(box, 0.0F, 0.0F, 0.0F)
  assert_true(view_near(across, 0.0F, 0.001F))
  assert_true(view_near(rise, 0.0F, 0.001F))
  assert_true(view_near(front, 8.944F, 0.001F))
  assert_eq(
    view.cluster_casts(across, rise, front, 0.0F, 0.0F, 0.0F, 1.0F, 0.25F),
    0,
  )
  // three behind the light: none of it casts
  let (across, rise, depth) = cluster_light_place(
    box,
    box.ex + 3.0F * box.zx,
    box.ey + 3.0F * box.zy,
    box.ez + 3.0F * box.zz,
  )
  assert_true(depth < 0.0F)
  let behind = (
    box.ex + 3.0F * box.zx,
    box.ey + 3.0F * box.zy,
    box.ez + 3.0F * box.zz,
  )
  assert_eq(
    view.cluster_casts(
      across,
      rise,
      depth,
      behind.0,
      behind.1,
      behind.2,
      1.0F,
      0.25F,
    ),
    -1,
  )
  // unless a lamp's cone holds it
  let lamp = View::new(
    view.frustum,
    box,
    FixedArray::makei(1, fn(_ : Int32) -> LampCone {
      LampCone::{ x: behind.0, y: behind.1 + 1.0F, z: behind.2, }
    }),
  )
  let read = lamp.cluster_casts(
    across,
    rise,
    depth,
    behind.0,
    behind.1,
    behind.2,
    1.0F,
    0.25F,
  )
  // held, so not none of it, and read by the box's near side, which it stands behind
  assert_true(read >= 0)
  assert_eq(read & 16, 16)
  // eleven and a half across the box's axis, the place stands half inside the
  // box's side, which is twelve out: blocks that can lie at most a quarter past
  // a side through the place cannot lie past this one, and the draw is whole;
  // blocks that can lie three fifths of a unit past one can, and it is read
  let side = SHADOW_HALF - 0.5F
  assert_eq(
    view.cluster_casts(side, 0.0F, front, 0.0F, 0.0F, 0.0F, 1.0F, 0.25F),
    0,
  )
  assert_eq(
    view.cluster_casts(side, 0.0F, front, 0.0F, 0.0F, 0.0F, 1.0F, 0.6F),
    2,
  )
  // on the box's other side the other side is in reach: the negative side's
  // bit is the first, as `ShadowBox::pull` takes it
  assert_eq(
    view.cluster_casts(-side, 0.0F, front, 0.0F, 0.0F, 0.0F, 1.0F, 0.6F),
    1,
  )
  // a draw without blocks is whole wherever it stands
  assert_eq(
    view.cluster_casts(
      side,
      0.0F,
      front,
      0.0F,
      0.0F,
      0.0F,
      1.0F,
      CLUSTER_NO_BLOCKS,
    ),
    0,
  )
}

///|
test "clusters: how far past a side a block of a draw's mesh can lie is bounded by a root's scales, by a chain's matrix, and is nothing without blocks" {
  let world = World::new()
  world.reset(4U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  // drawn twice as wide along x: a block's centre stands no further than twice
  // its farthest, and its sphere reaches at least its narrowest
  let wide = world.spawn_at(
    SHAPE_CUBE,
    spot(0, 0, 0),
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  let parent = world.spawn_at(
    SHAPE_CUBE,
    spot(4 * ONE, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  let child = world.spawn_at(
    SHAPE_CUBE,
    spot(8 * ONE, 0, 0),
    unit,
    Vec3::zero(),
    0x808080,
  )
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  let wide = world.entity(world.index_of(wide))
  let child = world.entity(world.index_of(child))
  // blocks whose farthest centre is three out and whose narrowest is half wide
  assert_true(
    view_near(wide.cluster_margin(4, 3.0F, 0.5F), 2.0F * 3.0F - 0.5F, 0.0001F),
  )
  // a child's place is a chain's: its margin is its chain's matrix's, and a
  // chain that doubles everything makes a block three out stand as far as the
  // widest it makes anything, the root of three columns of four
  assert_eq(child.parent_id(), parent)
  let chain = cluster_matrix(
    FixedArray::makei(16, fn(index : Int32) -> Float {
      if index == 0 || index == 5 || index == 10 || index == 15 {
        2.0F
      } else {
        0.0F
      }
    }),
  )
  assert_true(
    view_near(cluster_chain_margin(chain, 3.0F), 3.0F * 12.0F.sqrt(), 0.0001F),
  )
  // without blocks, however far they could lie
  assert_eq(wide.cluster_margin(0, 3.0F, 0.5F), CLUSTER_NO_BLOCKS)
}

///|
test "clusters: a draw is read by the sides its sphere says a block can lie past, and the other sides are not asked" {
  // twelve blocks along x: read by both side planes the nine about the origin
  // are one run; read by the near and the far plane alone nothing is past them,
  // and the row is whole
  let (_, runs) = cluster_read(
    cluster_row(12, 1.5F, 0.25F),
    12,
    Mat4::identity(),
    CLUSTER_VIEW,
    CLUSTER_MAX_RUNS,
  )
  assert_eq(runs[1], 10)
  let runs = FixedArray::make(CLUSTER_MAX_RUNS * 2, 0)
  let planes = FixedArray::make(
    2 * CLUSTER_CAMERA_PLANES * CLUSTER_PLANE_FLOATS,
    0.0F,
  )
  let view = cluster_view()
  assert_eq(
    cluster_runs(
      cluster_row(12, 1.5F, 0.25F),
      12,
      Mat4::identity(),
      view,
      CLUSTER_VIEW,
      3,
      view.frustum.cluster_skin(FRAME_HEIGHT, 0.0F, 1.0F),
      0.0F,
      runs,
      planes,
    ),
    0,
  )
  // by the right and the left alone, the same run
  assert_eq(
    cluster_runs(
      cluster_row(12, 1.5F, 0.25F),
      12,
      Mat4::identity(),
      view,
      CLUSTER_VIEW,
      12,
      view.frustum.cluster_skin(FRAME_HEIGHT, 0.0F, 1.0F),
      0.0F,
      runs,
      planes,
    ),
    1,
  )
  assert_eq(runs[0], 1)
  assert_eq(runs[1], 10)
}

///|
test "clusters: a draw whose blocks reach past both sides of the shadow box is read by each" {
  let view = cluster_view()
  // on the box's axis, nine in front of the light, a sphere twenty wide and blocks
  // that can lie thirteen past a side through its place: the box is twenty-four
  // across and its near side nine in front of the place, so they reach past
  // both sides of both axes and past the near side, and not the far
  assert_eq(
    view.cluster_casts(0.0F, 0.0F, 8.944F, 0.0F, 0.0F, 0.0F, 20.0F, 13.0F),
    1 | 2 | 4 | 8 | 16,
  )
  // blocks that can lie only eight past a side reach none of them: the box's
  // sides stand twelve off and its near side nine
  assert_eq(
    view.cluster_casts(0.0F, 0.0F, 8.944F, 0.0F, 0.0F, 0.0F, 20.0F, 8.0F),
    0,
  )
}
