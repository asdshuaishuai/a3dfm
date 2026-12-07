///|
// An entity's id to its slot: an open-addressed table twice the capacity, an
// index and not state. Nothing hashes it. A lookup asks it first and the
// entities themselves when it has no word for the id, and a word it gives is
// checked against the entity it names, so a table that fell behind makes a
// lookup slow and never wrong. An entry packs the id above the slot and is
// zero where free
fn index_size(capacity : Int32) -> Int32 {
  let mut size = 16
  while size < capacity * 2 {
    size = size * 2
  }
  size
}

///|
// where an id's chain starts: the upper half of a fixed-point multiplication
fn World::index_home(self : World, id : Int32) -> Int32 {
  let mixed = id.reinterpret_as_uint().to_uint64() * 0x9E3779B97F4A7C15UL
  (mixed >> 33).to_uint().reinterpret_as_int() & (self.index.length() - 1)
}

///|
fn index_id(entry : Int64) -> Int32 {
  (entry >> 32).to_int()
}

///|
fn index_slot(entry : Int64) -> Int32 {
  (entry & 0xFFFFFFFFL).to_int()
}

///|
fn World::index_put(self : World, id : Int32, slot : Int32) -> Unit {
  let mask = self.index.length() - 1
  let mut at = self.index_home(id)
  while self.index[at] != 0L {
    if index_id(self.index[at]) == id {
      self.index[at] = (id.to_int64() << 32) | slot.to_int64()
      return
    }
    at = (at + 1) & mask
  }
  self.index[at] = (id.to_int64() << 32) | slot.to_int64()
}

///|
// takes an id out and closes the gap it leaves in its chain: a lookup that
// stopped at a gap would miss an entry placed after it
fn World::index_forget(self : World, id : Int32) -> Unit {
  let mask = self.index.length() - 1
  let mut at = self.index_home(id)
  while self.index[at] != 0L {
    if index_id(self.index[at]) == id {
      let mut hole = at
      let mut next = (at + 1) & mask
      while self.index[next] != 0L {
        let home = self.index_home(index_id(self.index[next]))
        // an entry may move back into the hole when its home is not behind
        // the hole: it is then nearer to where it started
        if ((hole - home) & mask) < ((next - home) & mask) {
          self.index[hole] = self.index[next]
          hole = next
        }
        next = (next + 1) & mask
      }
      self.index[hole] = 0L
      return
    }
    at = (at + 1) & mask
  }
}

///|
fn World::index_rebuild(self : World) -> Unit {
  let size = index_size(self.capacity)
  if self.index.length() != size {
    self.index = FixedArray::make(size, 0L)
  } else {
    self.index.fill(0L)
  }
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    if entity.alive {
      self.index_put(entity.id, slot)
    }
  }
}

///|
fn index_place(index : Int32) -> Vec3 {
  Vec3::{ x: (index % 8 - 4) * ONE, y: 0, z: 0, }
}

///|
fn index_unit() -> Vec3 {
  Vec3::{ x: ONE, y: ONE, z: ONE, }
}

///|
test "an id finds its slot after spawns, deletes and spawns again" {
  let world = World::new()
  ignore(world.set_capacity(256))
  let ids : Array[Int32] = []
  for index in 0..<200 {
    ignore(
      world.spawn(
        SHAPE_CUBE,
        index_place(index),
        index_unit(),
        Vec3::zero(),
        0x808080,
      ),
    )
    ids.push(world.last_spawned())
  }
  // every other one goes, then as many come back into the freed slots
  for index in 0..<200 {
    if index % 2 == 0 {
      assert_eq(world.delete_entity(ids[index]), ERR_NONE)
    }
  }
  let again : Array[Int32] = []
  for index in 0..<100 {
    ignore(
      world.spawn(
        SHAPE_ORB,
        index_place(index),
        index_unit(),
        Vec3::zero(),
        0xFF8040,
      ),
    )
    again.push(world.last_spawned())
  }
  for slot in 0..<world.used {
    let entity = world.entities[slot]
    if entity.alive {
      assert_eq(world.find_index(entity.id), slot)
    }
  }
  for index in 0..<200 {
    if index % 2 == 0 {
      assert_eq(world.find_index(ids[index]), -1)
    } else {
      assert_true(world.find_index(ids[index]) >= 0)
    }
  }
  for id in again {
    assert_true(world.find_index(id) >= 0)
  }
  assert_eq(world.find_index(0), -1)
  assert_eq(world.find_index(-5), -1)
  assert_eq(world.find_index(world.last_spawned() + 1), -1)
}

///|
test "the index is the world's own: a copy's delete leaves the original alone" {
  let world = World::new()
  ignore(
    world.spawn(
      SHAPE_CUBE,
      index_place(4),
      index_unit(),
      Vec3::zero(),
      0x808080,
    ),
  )
  let first = world.last_spawned()
  ignore(
    world.spawn(SHAPE_ORB, index_place(5), index_unit(), Vec3::zero(), 0x808080),
  )
  let copy = world.copy()
  assert_eq(copy.delete_entity(first), ERR_NONE)
  assert_eq(copy.find_index(first), -1)
  assert_eq(world.find_index(first), 0)
  assert_eq(world.delete_entity(first), ERR_NONE)
  assert_eq(world.find_index(first), -1)
}

///|
test "a table that fell behind makes a lookup slow and never wrong" {
  let world = World::new()
  ignore(
    world.spawn(
      SHAPE_CUBE,
      index_place(4),
      index_unit(),
      Vec3::zero(),
      0x808080,
    ),
  )
  let first = world.last_spawned()
  ignore(
    world.spawn(SHAPE_ORB, index_place(5), index_unit(), Vec3::zero(), 0x808080),
  )
  let second = world.last_spawned()
  // emptied by hand: the entities still answer
  world.index.fill(0L)
  assert_eq(world.find_index(first), 0)
  assert_eq(world.find_index(second), 1)
  // a word that names the wrong slot is not believed
  world.index_rebuild()
  world.index_put(second, 0)
  assert_eq(world.find_index(second), 1)
  world.index_rebuild()
}

///|
test "a long run of spawns and deletes keeps every lookup right" {
  let world = World::new()
  ignore(world.set_capacity(64))
  // a small deterministic generator, so the pattern of what survives is fixed
  let mut noise = 12345U
  let next = fn() -> UInt32 {
    noise = noise * 1103515245U + 12345U
    noise >> 16
  }
  let alive : Array[Int32] = []
  for step in 0..<4000 {
    if alive.length() < 64 && next() % 3U != 0U {
      ignore(
        world.spawn(
          SHAPE_CUBE,
          index_place(step),
          index_unit(),
          Vec3::zero(),
          0x808080,
        ),
      )
      alive.push(world.last_spawned())
    } else if alive.length() > 0 {
      let which = (next() % alive.length().reinterpret_as_uint()).reinterpret_as_int()
      assert_eq(world.delete_entity(alive[which.to_int()]), ERR_NONE)
      ignore(alive.remove(which))
    }
    if step % 97 == 0 {
      for id in alive {
        assert_eq(world.entities[world.find_index(id)].id, id)
      }
    }
  }
  // the table holds what the entities hold and nothing else
  let mut entries = 0
  for at in 0..<world.index.length() {
    if world.index[at] != 0L {
      entries += 1
      assert_eq(
        world.entities[index_slot(world.index[at]).to_int()].id,
        index_id(world.index[at]),
      )
    }
  }
  assert_eq(entries, alive.length())
}
