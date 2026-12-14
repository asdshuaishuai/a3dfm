///|
fn spot(x : Int32, y : Int32, z : Int32) -> Vec3L {
  Vec3L::from_vec(Vec3::{ x, y, z, })
}

///|
fn same_wide(a : Vec3L, b : Vec3L) -> Bool {
  a.x == b.x && a.y == b.y && a.z == b.z
}

///|
fn same_place(a : Vec3, b : Vec3) -> Bool {
  a.x == b.x && a.y == b.y && a.z == b.z
}

///|
fn words_are(words : Array[Int32], expected : Array[Int32]) -> Bool {
  if words.length() != expected.length() {
    return false
  }
  for index in 0..<words.length() {
    if words[index] != expected[index] {
      return false
    }
  }
  true
}

///|
test "a position given in the world frame and the same one given in the anchor frame are one state" {
  let at = World::new()
  at.reset(7U)
  assert_eq(
    at.spawn_at(
      SHAPE_ORB,
      spot(ONE, 2 * ONE, -3 * ONE),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0x336699,
    ),
    1,
  )
  assert_eq(
    at.set_camera_at(spot(4 * ONE, 3 * ONE, 6 * ONE), Vec3L::zero()),
    ERR_NONE,
  )
  assert_eq(
    at.set_light_at(spot(-4 * ONE, 8 * ONE, 5 * ONE), 0xFFF1D6),
    ERR_NONE,
  )
  assert_eq(at.move_entity_at(1, spot(2 * ONE, ONE, 0)), ERR_NONE)
  let near = World::new()
  near.reset(7U)
  assert_eq(
    near.spawn(
      SHAPE_ORB,
      Vec3::{ x: ONE, y: 2 * ONE, z: -3 * ONE, },
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0x336699,
    ),
    1,
  )
  assert_eq(
    near.set_camera(Vec3::{ x: 4 * ONE, y: 3 * ONE, z: 6 * ONE, }, Vec3::zero()),
    ERR_NONE,
  )
  assert_eq(
    near.set_light(Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, }, 0xFFF1D6),
    ERR_NONE,
  )
  assert_eq(near.move_entity(1, Vec3::{ x: 2 * ONE, y: ONE, z: 0, }), ERR_NONE)
  assert_eq(at.state_hash(), near.state_hash())
  assert_eq(at.canonical_sha256(), near.canonical_sha256())
  assert_eq(at.snapshot_hash(0), near.snapshot_hash(0))
  assert_true(
    same_place(at.camera().position().to_vec(), near.camera_position_anchored()),
  )
  assert_true(same_place(at.entity_anchored(0), near.entity_anchored(0)))
}

///|
test "a world position is bounded by the world, not by the box the 32-bit frame covers" {
  let world = World::new()
  world.reset(1U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  assert_eq(
    world.spawn_at(
      SHAPE_CUBE,
      spot(17 * ONE, 0, 0),
      unit,
      Vec3::zero(),
      0x808080,
    ),
    1,
  )
  assert_eq(
    world.spawn_at(
      SHAPE_CUBE,
      Vec3L::{
        x: 1_000_000L * 65_536L,
        y: -2_000_000L * 65_536L,
        z: 3_000_000L * 65_536L,
      },
      unit,
      Vec3::zero(),
      0x808080,
    ),
    2,
  )
  let edge = Vec3L::{ x: MAX_WORLD, y: -MAX_WORLD, z: 0L, }
  assert_eq(world.set_camera_at(edge, Vec3L::zero()), ERR_NONE)
  assert_eq(world.set_light_at(edge, 0xFFF1D6), ERR_NONE)
  assert_eq(world.move_entity_at(1, edge), ERR_NONE)
  let beyond = Vec3L::{ x: edge.x + 65_536L, y: 0L, z: 0L, }
  assert_eq(
    world.spawn_at(SHAPE_CUBE, beyond, unit, Vec3::zero(), 0x808080),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.move_entity_at(2, beyond), ERR_INVALID_VALUE)
  assert_eq(world.set_light_at(beyond, 0xFFF1D6), ERR_INVALID_VALUE)
  assert_eq(world.set_camera_at(beyond, Vec3L::zero()), ERR_CAMERA)
  assert_eq(world.entity_count(), 2)
  assert_true(same_wide(world.entity(0).position(), edge))
}

///|
// a scene and the same scene a million units away: an orb on the target of a
// camera six units back, a light above and to the left
fn lens_scene(shift : Vec3L) -> (World, Int32) raise {
  let world = World::new()
  world.reset(11U)
  let orb = world.spawn_at(
    SHAPE_ORB,
    shift,
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0xFFFFFF,
  )
  let _ = world.spawn_at(
    SHAPE_CUBE,
    shift.plus(Vec3::{ x: 2 * ONE, y: 0, z: -2 * ONE, }),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  let back = shift.plus(Vec3::{ x: 0, y: 0, z: 6 * ONE, })
  assert_eq(world.set_camera_at(back, shift), ERR_NONE)
  assert_eq(
    world.set_light_at(
      shift.plus(Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, }),
      0xFFF1D6,
    ),
    ERR_NONE,
  )
  (world, orb)
}

///|
test "the render origin stays home while the camera is inside the box, then follows it on the unit grid" {
  let (home, _) = lens_scene(Vec3L::zero())
  assert_true(same_wide(home.render_origin(), Vec3L::zero()))
  assert_eq(
    home.set_camera_at(
      spot(-16 * ONE, 16 * ONE, 15 * ONE + ONE / 2),
      Vec3L::zero(),
    ),
    ERR_NONE,
  )
  assert_true(same_wide(home.render_origin(), Vec3L::zero()))
  assert_eq(
    home.set_camera_at(
      Vec3L::{
        x: 1_000_020L * 65_536L + (3 * ONE / 10).to_int64(),
        y: -2_000_000L * 65_536L - (7 * ONE / 10).to_int64(),
        z: 3_000_000L * 65_536L,
      },
      Vec3L::zero(),
    ),
    ERR_NONE,
  )
  assert_true(
    same_wide(home.render_origin(), Vec3L::{
      x: 1_000_020L * 65_536L,
      y: -2_000_001L * 65_536L,
      z: 3_000_000L * 65_536L,
    }),
  )
  // a function of the camera alone: a copy answers the same, whatever came before
  let copy = home.copy()
  assert_true(same_wide(copy.render_origin(), home.render_origin()))
}

///|
test "a scene a million units away places everything the same way around its camera, and picks the same entity" {
  let shift = Vec3L::{
    x: 1_000_000L * 65_536L,
    y: -2_000_000L * 65_536L,
    z: 3_000_000L * 65_536L,
  }
  let (home, home_orb) = lens_scene(Vec3L::zero())
  let (away, away_orb) = lens_scene(shift)
  assert_eq(home_orb, away_orb)
  assert_true(same_wide(home.render_origin(), Vec3L::zero()))
  assert_true(
    same_wide(away.render_origin(), Vec3L::{
      x: shift.x,
      y: shift.y,
      z: shift.z + 6L * 65_536L,
    }),
  )
  // every position relative to its own camera is the same
  for index in 0..<2 {
    let here = home.entity_framed(index).sub(home.camera_position_framed())
    let there = away.entity_framed(index).sub(away.camera_position_framed())
    assert_true(same_place(here, there))
  }
  assert_true(
    same_place(
      home.camera_target_framed().sub(home.camera_position_framed()),
      away.camera_target_framed().sub(away.camera_position_framed()),
    ),
  )
  assert_eq(away.query(384, 240, 768, 480), home.query(384, 240, 768, 480))
  assert_eq(home.query_id(), home_orb)
  // and so does every other pixel that was asked
  for pixel in [[20, 20], [700, 460], [384, 60], [120, 400]] {
    let away_hit = away.query(pixel[0], pixel[1], 768, 480)
    assert_eq(away_hit, home.query(pixel[0], pixel[1], 768, 480))
  }
  // the far entity's matrix says it sits where the home one does around the camera
  let here = home.world_matrix(home.find_index(home_orb))
  let there = away.world_matrix(away.find_index(away_orb))
  // the orb is six units ahead of its own camera in both: at the world origin
  // at home, six units behind the far render origin
  assert_true((here.values[12] - there.values[12]).abs() < 0.00001F)
  assert_true((here.values[14] - there.values[14] - 6.0F).abs() < 0.00001F)
  // the frame is not state
  assert_not_eq(home.state_hash(), away.state_hash())
}

///|
// a child's place is against its parent, and the parent already stands in the
// frame of the render origin: the origin comes off a root's position once and
// never off a child's, or every child, and every bone a skinned mesh hangs
// on, is thrown off by the origin the moment the camera leaves the home box
test "a child stands on its parent the same way wherever the render origin is" {
  let world = World::new()
  world.reset(5U)
  let parent = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 2 * ONE, z: -ONE, },
    Vec3::{ x: 2 * ONE, y: ONE, z: ONE, },
    Vec3::{ x: 0, y: PI / 2, z: 0, },
    0xFFFFFF,
  )
  let child = world.spawn(
    SHAPE_CUBE,
    Vec3::{ x: ONE, y: 0, z: 0, },
    Vec3::{ x: ONE, y: 3 * ONE, z: ONE, },
    Vec3::{ x: PI / 4, y: 0, z: 0, },
    0x808080,
  )
  let grandchild = world.spawn_at(
    SHAPE_ORB,
    spot(0, 2 * ONE, 0),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(world.set_parent(child, parent), ERR_NONE)
  assert_eq(world.set_parent(grandchild, child), ERR_NONE)
  assert_eq(
    world.set_camera_at(spot(0, 2 * ONE, 6 * ONE), spot(0, 2 * ONE, 0)),
    ERR_NONE,
  )
  assert_true(same_wide(world.render_origin(), Vec3L::zero()))
  let near = world.world_matrices()
  // the camera a few thousand units away: the origin follows it onto the grid
  let shift = Vec3L::{
    x: 1024L * 65_536L,
    y: -2048L * 65_536L,
    z: 4096L * 65_536L,
  }
  assert_eq(
    world.set_camera_at(
      shift.plus(Vec3::{ x: 0, y: 2 * ONE, z: 6 * ONE, }),
      shift.plus(Vec3::{ x: 0, y: 2 * ONE, z: 0, }),
    ),
    ERR_NONE,
  )
  // the origin is the camera's own place on the unit grid
  assert_true(
    same_wide(
      world.render_origin(),
      shift.plus(Vec3::{ x: 0, y: 2 * ONE, z: 6 * ONE, }),
    ),
  )
  let far = world.world_matrices()
  let kept = FixedArray::makei(world.used, fn(_ : Int32) {
    Mat4::{ values: FixedArray::make(16, 7.0F), }
  })
  world.write_world_matrices(world.render_origin(), kept)
  let moved = [1024.0F, -2046.0F, 4102.0F]
  for id in [parent, child, grandchild] {
    let index = world.find_index(id)
    // the turn and the scale are the same to the bit
    for offset in 0..<12 {
      assert_eq(
        far[index].values[offset].reinterpret_as_int(),
        near[index].values[offset].reinterpret_as_int(),
      )
    }
    // and the place is the same less the origin
    for axis in 0..<3 {
      let expected = near[index].values[12 + axis] - moved[axis]
      assert_true((far[index].values[12 + axis] - expected).abs() < 0.001F)
      assert_true((kept[index].values[12 + axis] - expected).abs() < 0.001F)
    }
  }
}

///|
test "on the canonical stream a wide axis is the marker and its two words, a narrow one the word it always was" {
  let words : Array[Int32] = []
  let put = fn(word : Int32) -> Unit { words.push(word) }
  wide(put, 65_536L)
  assert_true(words_are(words, [65_536]))
  words.clear()
  wide(put, -2_147_483_648L)
  assert_true(words_are(words, [-2_147_483_648, -2_147_483_648, -1]))
  words.clear()
  wide(put, 2_147_483_647L)
  assert_true(words_are(words, [2_147_483_647]))
  words.clear()
  wide(put, 2_147_483_648L)
  assert_true(words_are(words, [-2_147_483_648, -2_147_483_648, 0]))
  words.clear()
  wide(put, -2_147_483_649L)
  assert_true(words_are(words, [-2_147_483_648, 2_147_483_647, -1]))
  words.clear()
  wide(put, 1_000_000L * 65_536L)
  assert_true(words_are(words, [-2_147_483_648, 1_111_490_560, 15]))
  words.clear()
  wide(put, -3_000_000L * 65_536L)
  assert_true(words_are(words, [-2_147_483_648, 960_495_616, -46]))
}

///|
test "the anchor frame and the world frame are the same map read from two places" {
  let world = World::new()
  world.reset(1U)
  assert_true(
    same_place(world.anchored(spot(3 * ONE, -ONE, 0)), Vec3::{
      x: 3 * ONE,
      y: -ONE,
      z: 0,
    }),
  )
  let far = Vec3L::{
    x: 1_000_000L * 65_536L,
    y: -2_000_000L * 65_536L,
    z: 3_000_000L * 65_536L,
  }
  assert_eq(world.set_anchor(far), ERR_NONE)
  assert_true(same_wide(world.anchor(), far))
  let near = Vec3::{ x: ONE, y: 2 * ONE, z: -ONE, }
  assert_true(same_place(world.anchored(far.plus(near)), near))
  let back = world.placed(near)
  assert_eq(back.x, far.x + 65_536L)
  assert_eq(back.y, far.y + 2L * 65_536L)
  assert_eq(back.z, far.z - 65_536L)
  assert_true(same_place(world.anchored(back), near))
  // a copy carries the anchor, a reset brings it home
  let copy = world.copy()
  assert_true(same_wide(copy.anchor(), far))
  copy.reset(2U)
  assert_true(same_wide(copy.anchor(), Vec3L::zero()))
}

///|
let far_shift : Vec3L = Vec3L::{
  x: 1_000_000L * 65_536L,
  y: -2_000_000L * 65_536L,
  z: 3_000_000L * 65_536L,
}

///|
// a scene with an orb on every kind of position track, placed at a shift:
// keys, an orbit, a spring and noise each drive one orb, a relative track
// leans on a fifth, and the camera and the light ride tracks of their own
fn tracked_scene(shift : Vec3L) -> (World, FixedArray[Int32]) raise {
  let world = World::new()
  world.reset(23U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let ids = FixedArray::make(5, 0)
  for index in 0..<5 {
    ids[index] = world.spawn_at(SHAPE_ORB, shift, unit, Vec3::zero(), 0x808080)
  }
  let x = shift.x
  let y = shift.y
  let z = shift.z
  let one = ONE.to_int64()
  let at = fn(
    id : Int32,
    target : Int32,
    property : Int32,
    kind : Int32,
    mode : Int32,
    interp : Int32,
    length : Int32,
    relative : Bool,
    keys : Array[Int64],
    count : Int32,
  ) -> Int32 {
    world.set_track_periodic_at(
      id,
      target,
      property,
      kind,
      mode,
      interp,
      0,
      length,
      0,
      relative,
      wide_keys(keys),
      count,
      false,
      Vec3::zero(),
    )
  }
  assert_eq(
    at(
      1,
      ids[0],
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_SMOOTH,
      120,
      false,
      [0L, x, y, z, 60L, x + one, y + one / 2, z - one, 120L, x, y, z],
      3,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      2,
      ids[1],
      TRACK_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      360,
      false,
      [x + 3 * one, y, z - one, 2 * one, one / 2, 360L, 90L, one / 3],
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      3,
      ids[2],
      TRACK_POSITION,
      TRACK_SPRING,
      TRACK_CLAMP,
      TRACK_LINEAR,
      120,
      false,
      [x, y, z, x + one, y + one, z + 2 * one, 16 * one, one / 2],
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      4,
      ids[3],
      TRACK_POSITION,
      TRACK_NOISE,
      TRACK_LOOP,
      TRACK_LINEAR,
      120,
      false,
      [x, y, z, one / 4, one / 8, one / 2, one, 3L, 7L, 0L, 0L, 0L],
      3,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      5,
      ids[4],
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      60,
      true,
      [0L, one / 4, 0L, 0L, 60L, -one / 2, one / 8, 0L],
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      6,
      0,
      TRACK_CAMERA_POSITION,
      TRACK_ORBIT,
      TRACK_LOOP,
      TRACK_LINEAR,
      240,
      false,
      [x, y + one, z + 6 * one, one / 2, one / 4, 240L, 0L, 0L],
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    at(
      7,
      0,
      TRACK_LIGHT_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      90,
      false,
      [
        0L,
        x - 4 * one,
        y + 8 * one,
        z + 5 * one,
        90L,
        x - 2 * one,
        y + 9 * one,
        z + 4 * one,
      ],
      2,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_camera_at(shift.plus(Vec3::{ x: 0, y: 0, z: 6 * ONE, }), shift),
    ERR_NONE,
  )
  assert_eq(
    world.set_light_at(
      shift.plus(Vec3::{ x: -4 * ONE, y: 8 * ONE, z: 5 * ONE, }),
      0xFFF1D6,
    ),
    ERR_NONE,
  )
  (world, ids)
}

///|
test "a track evaluated a million units away is the one at the origin plus the shift, whatever its kind" {
  let (home, home_ids) = tracked_scene(Vec3L::zero())
  let (away, away_ids) = tracked_scene(far_shift)
  for id in 0..<5 {
    assert_eq(home_ids[id], away_ids[id])
  }
  for tick in [0, 1, 17, 45, 60, 61, 119, 120, 180, 240, 359, 720] {
    let here = home.copy()
    here.evaluate(tick)
    let there = away.copy()
    there.evaluate(tick)
    for index in 0..<5 {
      let id = home_ids[index]
      let near = here.entity(here.find_index(id)).position()
      let far = there.entity(there.find_index(id)).position()
      assert_true(same_wide(far, near.add(far_shift)))
    }
    assert_true(
      same_wide(
        there.camera().position(),
        here.camera().position().add(far_shift),
      ),
    )
    assert_true(
      same_wide(there.camera().target(), here.camera().target().add(far_shift)),
    )
    assert_true(
      same_wide(there.light_position(), here.light_position().add(far_shift)),
    )
  }
}

///|
test "a track given in the world frame and the same one given in the anchor frame are one track" {
  let (_, home_ids) = tracked_scene(Vec3L::zero())
  let anchored = World::new()
  anchored.reset(23U)
  assert_eq(anchored.set_anchor(far_shift), ERR_NONE)
  let orb = anchored.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  let keys = FixedArray::makei(12, fn(index : Int32) -> Int32 {
    [0, ONE, 2 * ONE, 0, 60, 3 * ONE, -ONE, ONE / 2, 120, ONE, 2 * ONE, 0][index]
  })
  assert_eq(
    anchored.set_track(
      1,
      orb,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      3,
    ),
    ERR_NONE,
  )
  let placed = World::new()
  placed.reset(23U)
  let other = placed.spawn_at(
    SHAPE_ORB,
    far_shift,
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(
    placed.set_track_at(
      1,
      other,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_LOOP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      wide_keys([
        0L,
        far_shift.x + ONE.to_int64(),
        far_shift.y + 2 * ONE.to_int64(),
        far_shift.z,
        60L,
        far_shift.x + 3 * ONE.to_int64(),
        far_shift.y - ONE.to_int64(),
        far_shift.z + ONE.to_int64() / 2,
        120L,
        far_shift.x + ONE.to_int64(),
        far_shift.y + 2 * ONE.to_int64(),
        far_shift.z,
      ]),
      3,
    ),
    ERR_NONE,
  )
  // the anchor is where the 32-bit words were written from, so the two
  // describe the same keys once it is added
  assert_eq(anchored.temporal_hash(), placed.temporal_hash())
  let here = anchored.copy()
  here.evaluate(45)
  let there = placed.copy()
  there.evaluate(45)
  assert_true(
    same_wide(
      here.entity(here.find_index(orb)).position(),
      there.entity(there.find_index(other)).position(),
    ),
  )
  // a track one step away in the world is another track, hash and all
  let (away, _) = tracked_scene(far_shift)
  let (moved, _) = tracked_scene(far_shift.plus(Vec3::{ x: 1, y: 0, z: 0, }))
  assert_not_eq(moved.temporal_hash(), away.temporal_hash())
  assert_not_eq(home_ids[0], 0)
}

///|
test "a sample carries a far place as its two words, and an emitter launches from the pose its track gives" {
  let (home, home_ids) = tracked_scene(Vec3L::zero())
  let (away, away_ids) = tracked_scene(far_shift)
  let nozzle = fn(world : World, id : Int32) -> Int32 {
    world.set_emitter(id, 32, 0, 0, 0, 0, 60, 60, 5, -16 * ONE, 0, 0, 0, 0)
  }
  assert_eq(nozzle(home, home_ids[0]), ERR_NONE)
  // the particles fly in the anchor frame: a far scene sets its anchor where
  // it stands before anything emits, and what emits outside that box is refused
  assert_eq(nozzle(away, away_ids[0]), ERR_INVALID_VALUE)
  assert_eq(away.set_anchor(far_shift), ERR_NONE)
  assert_eq(nozzle(away, away_ids[0]), ERR_NONE)
  for tick in [0, 23, 61, 130] {
    let here = home.launch_pose(home.find_index(home_ids[0]), tick)
    let there = away.launch_pose(away.find_index(away_ids[0]), tick)
    assert_true(same_place(here.0, there.0))
    assert_true(same_place(here.1, there.1))
  }
  let samples = FixedArray::make(7 * TRACK_SAMPLE_WORDS, 0)
  assert_eq(away.track_samples(45, samples), 7)
  let low = samples[4].reinterpret_as_uint().to_uint64()
  let high = samples[5].reinterpret_as_uint().to_uint64()
  let value = (low | (high << 32)).reinterpret_as_int64()
  let there = away.copy()
  there.evaluate(45)
  assert_eq(value, there.entity(there.find_index(away_ids[0])).position().x)
  // the relative track's sample is its offset, and the flag says so
  // three quarters of the way to the second key's y
  assert_eq(samples[4 * TRACK_SAMPLE_WORDS + 6], 3 * ONE / 32)
  assert_eq(samples[4 * TRACK_SAMPLE_WORDS + 15], 1)
  assert_eq(samples[TRACK_SAMPLE_WORDS + 15], 0)
}

///|
let far_one : Int64 = ONE.to_int64()

///|
fn jet(world : World, id : Int32) -> Int32 {
  world.set_emitter(id, 32, 0, 0, 0, 0, 60, 60, 5, -16 * ONE, 0, 0, 0, 0)
}

///|
test "what emits, collides or carries a field stays inside the anchor's box, tracks and anchor alike" {
  let world = World::new()
  world.reset(41U)
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let far = world.spawn_at(SHAPE_ORB, far_shift, unit, Vec3::zero(), 0x808080)
  // while the anchor is at the origin, nothing that is written in its frame
  // may be set a million units away
  assert_eq(jet(world, far), ERR_INVALID_VALUE)
  assert_eq(world.set_collider(far, COLLIDER_BOX, 0), ERR_INVALID_VALUE)
  // and the anchor may not leave behind what already emits there
  let home = world.spawn(SHAPE_CUBE, Vec3::zero(), unit, Vec3::zero(), 0x808080)
  assert_eq(jet(world, home), ERR_NONE)
  assert_eq(world.set_anchor(far_shift), ERR_INVALID_VALUE)
  assert_eq(world.set_collider(far, COLLIDER_BOX, 0), ERR_INVALID_VALUE)
  assert_eq(
    world.set_anchor(Vec3L::{ x: 10 * far_one, y: 0L, z: 0L, }),
    ERR_NONE,
  )
  assert_eq(
    world.set_anchor(Vec3L::{ x: 17 * far_one, y: 0L, z: 0L, }),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.clear_emitter(home), ERR_NONE)
  assert_eq(world.set_anchor(far_shift), ERR_NONE)
  assert_eq(jet(world, far), ERR_NONE)
  assert_eq(world.set_collider(far, COLLIDER_BOX, 0), ERR_NONE)
  // nor may a track take what emits out of the box: fifteen units off is
  // inside it, seventeen is not
  let journey = fn(reach : Int64) -> FixedArray[Int64] {
    wide_keys([
      0L,
      far_shift.x,
      far_shift.y,
      far_shift.z,
      60L,
      far_shift.x + reach,
      far_shift.y,
      far_shift.z,
    ])
  }
  let drive = fn(reach : Int64) -> Int32 {
    world.set_track_at(
      1,
      far,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      journey(reach),
      2,
    )
  }
  assert_eq(drive(17 * far_one), ERR_INVALID_VALUE)
  assert_eq(drive(15 * far_one), ERR_NONE)
  // a relative offset counts from where the entity was authored
  assert_eq(world.clear_track(1), ERR_NONE)
  assert_eq(
    world.move_entity_at(far, Vec3L::{
      x: far_shift.x + 15 * far_one,
      y: far_shift.y,
      z: far_shift.z,
    }),
    ERR_NONE,
  )
  let lean = fn(offset : Int64) -> Int32 {
    world.set_track_at(
      1,
      far,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      true,
      wide_keys([0L, offset, 0L, 0L, 60L, offset, 0L, 0L]),
      2,
    )
  }
  assert_eq(lean(2 * far_one), ERR_INVALID_VALUE)
  assert_eq(lean(far_one / 2), ERR_NONE)
  // the anchor is an evaluation parameter, not state: moving it, as long as
  // it still covers everything, leaves every hash as it was
  let state = world.state_hash()
  let temporal = world.temporal_hash()
  assert_eq(
    world.set_anchor(Vec3L::{
      x: far_shift.x + far_one,
      y: far_shift.y,
      z: far_shift.z,
    }),
    ERR_NONE,
  )
  assert_eq(world.state_hash(), state)
  assert_eq(world.temporal_hash(), temporal)
  assert_eq(
    world.set_anchor(Vec3L::{ x: MAX_WORLD + far_one, y: 0L, z: 0L, }),
    ERR_INVALID_VALUE,
  )
  // a reset brings it home
  let copy = world.copy()
  copy.reset(2U)
  assert_true(same_wide(copy.anchor(), Vec3L::zero()))
}

///|
test "the physics rules answer the same a million units away, with the anchor where the scene stands" {
  let unit = Vec3::{ x: ONE, y: ONE, z: ONE, }
  let build = fn(shift : Vec3L) -> (World, Int32) raise {
    let world = World::new()
    world.reset(43U)
    assert_eq(world.set_anchor(shift), ERR_NONE)
    let ground = world.spawn_at(
      SHAPE_CUBE,
      shift.plus(Vec3::{ x: 0, y: -ONE, z: 0, }),
      Vec3::{ x: 4 * ONE, y: ONE, z: 4 * ONE, },
      Vec3::zero(),
      0x808080,
    )
    let crate = world.spawn_at(
      SHAPE_CUBE,
      shift.plus(Vec3::{ x: ONE / 2, y: 3 * ONE, z: -ONE, }),
      unit,
      Vec3::zero(),
      0xFFFFFF,
    )
    assert_eq(
      world.set_collider(ground, COLLIDER_BOX, COLLIDER_STATIC),
      ERR_NONE,
    )
    assert_eq(world.set_collider(crate, COLLIDER_BOX, 0), ERR_NONE)
    (world, crate)
  }
  let (home, home_crate) = build(Vec3L::zero())
  let (away, away_crate) = build(far_shift)
  assert_eq(home_crate, away_crate)
  for tick in [0, 30, 90] {
    let here = home.copy()
    here.evaluate(tick)
    let there = away.copy()
    there.evaluate(tick)
    let near = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
    let far = FixedArray::make(MAX_PHYSICS_FINDINGS * PHYS_WORDS, 0)
    let here_count = here.physics_report(
      tick,
      here.world_matrices_from(here.anchor()),
      None,
      near,
    )
    let there_count = there.physics_report(
      tick,
      there.world_matrices_from(there.anchor()),
      None,
      far,
    )
    assert_true(there_count > 0)
    assert_eq(there_count, here_count)
    for index in 0..<(here_count * PHYS_WORDS) {
      assert_eq(far[index], near[index])
    }
  }
}
