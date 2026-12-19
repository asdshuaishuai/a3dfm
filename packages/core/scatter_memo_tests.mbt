///|
// a nozzle that stands still and lets sixteen particles fly and fall, with a
// field over it that does not carry
fn memo_world(
  seed : UInt32,
  period : Int32,
  operator : Int32,
) -> (World, Int32) raise {
  let world = World::new()
  world.reset(seed)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: ONE / 2, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  assert_eq(
    world.set_emitter(
      nozzle,
      16,
      2 * ONE,
      ONE / 4,
      ONE / 2,
      2 * ONE,
      90,
      period,
      5,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      operator,
      0,
      0,
    ),
    ERR_NONE,
  )
  (world, world.find_index(nozzle))
}

///|
// the field as `scatter_field` gives it: from what is remembered, where it may be
fn memo_read(
  world : World,
  slot : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let view = world.copy()
  view.evaluate(tick)
  view.scatter_field(slot, tick, field)
}

///|
// the field evaluated whole, whatever is remembered
fn memo_whole(
  world : World,
  slot : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let view = world.copy()
  view.evaluate(tick)
  view.scatter_evaluated(slot, tick, field)
}

///|
fn memo_same(a : FixedArray[Float], b : FixedArray[Float]) -> Bool {
  let mut same = true
  for word in 0..<a.length() {
    if a[word].reinterpret_as_int() != b[word].reinterpret_as_int() {
      same = false
    }
  }
  same
}

///|
// how many phases of a field stand remembered, or none at all below zero
fn memo_filled(world : World, slot : Int32) -> Int32 {
  let key = world.field_author_key(slot)
  for position in 0..<scatter_memos.length() {
    match scatter_memos[position] {
      Some(memo) =>
        if memo.slot == slot && memo.key == key {
          let mut count = 0
          for phase in 0..<memo.period {
            if memo.filled[phase] {
              count += 1
            }
          }
          return count
        }
      None => ()
    }
  }
  -1
}

///|
fn memo_keys(values : Array[Int32]) -> FixedArray[Int32] {
  FixedArray::makei(values.length(), fn(index : Int32) { values[index] })
}

///|
test "a still emitter's field repeats with its period: what is remembered for a phase is what evaluating the phase gives" {
  let cells = 8 * 8 * 8
  let held = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let whole = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  for operator in [SCATTER_ISOTROPIC, SCATTER_ANISOTROPIC, SCATTER_ADVECT] {
    let (world, slot) = memo_world(1U, 120, operator)
    assert_eq(memo_read(world, slot, 7, held), cells)
    assert_eq(memo_filled(world, slot), 1)
    // the same phase of the periods after: remembered, and what a whole evaluation gives
    for tick in [127, 247, 367, 487] {
      assert_eq(memo_read(world, slot, tick, held), cells)
      assert_eq(memo_whole(world, slot, tick, whole), cells)
      assert_true(memo_same(held, whole))
    }
    assert_eq(memo_filled(world, slot), 1)
    // every phase of one period: remembered one by one, and each what evaluating it gives
    let mut same = 0
    for tick in 0..<120 {
      assert_eq(memo_read(world, slot, tick, held), cells)
      assert_eq(memo_whole(world, slot, tick + 240, whole), cells)
      if memo_same(held, whole) {
        same += 1
      }
    }
    assert_eq(same, 120)
    assert_eq(memo_filled(world, slot), 120)
  }
}

///|
test "a track on the emitter, or on anything it hangs from, turns the memory off" {
  let cells = 8 * 8 * 8
  let held = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let whole = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let first = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let (world, slot) = memo_world(2U, 120, SCATTER_ISOTROPIC)
  let nozzle = world.entities[slot].id()
  // still, it is remembered
  assert_true(world.scatter_memo(slot) is Some(_))
  assert_eq(
    world.set_track(
      1,
      nozzle,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      200,
      0,
      false,
      memo_keys([0, 0, 0, 0, 200, 3 * ONE, 0, 0]),
      2,
    ),
    ERR_NONE,
  )
  assert_true(world.scatter_memo(slot) is None)
  assert_eq(memo_read(world, slot, 10, first), cells)
  assert_eq(memo_read(world, slot, 130, held), cells)
  assert_eq(memo_whole(world, slot, 130, whole), cells)
  assert_true(memo_same(held, whole))
  // the nozzle has moved on: that tick of the next period is not this one
  assert_false(memo_same(first, held))
  // the same through a parent: the nozzle hangs from a cube that stands still, then
  // from one that moves
  let (child, child_slot) = memo_world(3U, 120, SCATTER_ISOTROPIC)
  let child_nozzle = child.entities[child_slot].id()
  let mover = child.spawn(
    SHAPE_CUBE,
    Vec3::zero(),
    Vec3::{ x: ONE / 4, y: ONE / 4, z: ONE / 4, },
    Vec3::zero(),
    0x808080,
  )
  assert_eq(child.set_parent(child_nozzle, mover), ERR_NONE)
  assert_true(child.scatter_memo(child_slot) is Some(_))
  assert_eq(memo_read(child, child_slot, 5, held), cells)
  assert_eq(memo_whole(child, child_slot, 125, whole), cells)
  assert_true(memo_same(held, whole))
  assert_eq(
    child.set_track(
      2,
      mover,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      200,
      0,
      false,
      memo_keys([0, 0, 0, 0, 200, 0, 0, 2 * ONE]),
      2,
    ),
    ERR_NONE,
  )
  assert_true(child.scatter_memo(child_slot) is None)
  assert_eq(memo_read(child, child_slot, 5, first), cells)
  assert_eq(memo_read(child, child_slot, 125, held), cells)
  assert_eq(memo_whole(child, child_slot, 125, whole), cells)
  assert_true(memo_same(held, whole))
  assert_false(memo_same(first, held))
}

///|
test "another emitter, another pose or another colour is another field" {
  let cells = 8 * 8 * 8
  let held = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let whole = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let before = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let (world, slot) = memo_world(4U, 120, SCATTER_ISOTROPIC)
  let nozzle = world.entities[slot].id()
  assert_eq(memo_read(world, slot, 9, before), cells)
  // the emitter seeded otherwise
  assert_eq(
    world.set_emitter(
      nozzle,
      16,
      2 * ONE,
      ONE / 4,
      ONE / 2,
      2 * ONE,
      90,
      120,
      6,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(memo_read(world, slot, 9, held), cells)
  assert_eq(memo_whole(world, slot, 9, whole), cells)
  assert_true(memo_same(held, whole))
  assert_false(memo_same(held, before))
  // the nozzle moved
  assert_eq(
    world.move_entity(nozzle, Vec3::{ x: ONE, y: ONE / 2, z: 0, }),
    ERR_NONE,
  )
  assert_eq(memo_read(world, slot, 9, before), cells)
  assert_eq(memo_whole(world, slot, 9, whole), cells)
  assert_true(memo_same(before, whole))
  assert_false(memo_same(before, held))
  // its colour: the density stands, the colour does not
  assert_eq(world.set_color(nozzle, 0x40FF00), ERR_NONE)
  assert_eq(memo_read(world, slot, 9, held), cells)
  assert_eq(memo_whole(world, slot, 9, whole), cells)
  assert_true(memo_same(held, whole))
  assert_false(memo_same(held, before))
  assert_eq(held[0].reinterpret_as_int(), before[0].reinterpret_as_int())
}

///|
test "a colliding emitter's field, and one whose period does not fit, are evaluated every tick" {
  let world = World::new()
  world.reset(6U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: ONE / 2, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  assert_eq(
    world.set_emitter(
      nozzle,
      16,
      2 * ONE,
      ONE / 4,
      ONE / 2,
      2 * ONE,
      90,
      120,
      5,
      -16 * ONE,
      0,
      0,
      0,
      0,
      collide=1,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_true(world.scatter_memo(world.find_index(nozzle)) is None)
  // eight cells to a side: 5 120 words a phase, so 819 phases fit and 1 000 do not
  let (wide, wide_slot) = memo_world(5U, 1000, SCATTER_ISOTROPIC)
  assert_true(wide.scatter_memo(wide_slot) is None)
  let (fits, fits_slot) = memo_world(5U, 819, SCATTER_ISOTROPIC)
  assert_true(fits.scatter_memo(fits_slot) is Some(_))
}
