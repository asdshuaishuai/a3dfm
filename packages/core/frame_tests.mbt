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
  world.set_anchor(far)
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
