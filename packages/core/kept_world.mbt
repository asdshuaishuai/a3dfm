///|
// The world an evaluation runs on, kept from one evaluation to the next.
// `self` is the authored world; `target` is a copy of it that an evaluation
// wrote on. What a tick can write is put back before every evaluation: the
// scalars, and the entity, the lamp and the field of every slot a track
// names. Everything else is put back when `whole` says the authored world
// changed since the target was made, or was last restored whole. After it
// the target is, field for field, what `copy` makes of `self`, and
// `evaluate_kept` on it is what `evaluate` is on a copy. A target of another
// capacity is given the tables of this one and restored whole; what it returns
// is whether it restored whole, for the evaluation that follows
pub fn World::restore_into(self : World, target : World, whole : Bool) -> Bool {
  let mut whole = whole
  if target.entities.length() != self.capacity ||
    target.index.length() != self.index.length() {
    target.entities = FixedArray::make(self.capacity, Entity::empty())
    target.index = FixedArray::make(self.index.length(), 0L)
    target.emitters = FixedArray::make(self.capacity, Emitter::empty())
    target.colliders = FixedArray::make(self.capacity, Collider::empty())
    target.lamps = FixedArray::make(self.capacity, Lamp::empty())
    target.scatters = FixedArray::make(self.capacity, Scatter::empty())
    target.launch = FixedArray::make(self.capacity, Vec3L::zero())
    target.launch_turn = FixedArray::make(self.capacity, Vec3::zero())
    target.launch_size = FixedArray::make(self.capacity, Vec3::zero())
    target.launch_state = FixedArray::make(self.capacity, 0)
    whole = true
  }
  target.capacity = self.capacity
  target.used = self.used
  target.next_id = self.next_id
  target.seed = self.seed
  target.sequence = self.sequence
  target.camera = self.camera
  target.light_position = self.light_position
  target.light_color = self.light_color
  target.exposure = self.exposure
  target.ambient_color = self.ambient_color
  target.ambient_intensity = self.ambient_intensity
  target.ao_strength = self.ao_strength
  target.ao_radius = self.ao_radius
  target.bloom_strength = self.bloom_strength
  target.bloom_threshold = self.bloom_threshold
  target.grade_saturation = self.grade_saturation
  target.grade_contrast = self.grade_contrast
  target.grade_vignette = self.grade_vignette
  target.grade_lift = self.grade_lift
  target.grade_gamma = self.grade_gamma
  target.grade_gain = self.grade_gain
  target.grade_tone = self.grade_tone
  target.sky_strength = self.sky_strength
  target.shadow_softness = self.shadow_softness
  target.ssr_strength = self.ssr_strength
  target.ambient_model = self.ambient_model
  target.lamp_shadows = self.lamp_shadows
  target.sky_background = self.sky_background
  target.haze = self.haze
  target.haze_distance = self.haze_distance
  target.star_field = self.star_field
  target.aperture = self.aperture
  target.focus = self.focus
  target.auto_exposure = self.auto_exposure
  target.colour_space = self.colour_space
  target.brdf_model = self.brdf_model
  target.last_spawned = self.last_spawned
  target.last_error = self.last_error
  target.query_id = self.query_id
  target.temporal = self.temporal
  target.temporal_valid = self.temporal_valid
  target.space_time = self.space_time
  target.celestial = self.celestial
  target.anchor = self.anchor
  target.sim_state = None
  if whole {
    for slot in 0..<self.capacity {
      if slot < self.used {
        target.entities[slot] = self.entities[slot]
        target.emitters[slot] = self.emitters[slot]
        target.colliders[slot] = self.colliders[slot]
        target.lamps[slot] = self.lamps[slot]
        target.scatters[slot] = self.scatters[slot]
        target.launch[slot] = self.launch[slot]
        target.launch_turn[slot] = self.launch_turn[slot]
        target.launch_size[slot] = self.launch_size[slot]
        target.launch_state[slot] = self.launch_state[slot]
      } else {
        target.entities[slot] = Entity::empty()
        target.emitters[slot] = Emitter::empty()
        target.colliders[slot] = Collider::empty()
        target.lamps[slot] = Lamp::empty()
        target.scatters[slot] = Scatter::empty()
        target.launch[slot] = Vec3L::zero()
        target.launch_turn[slot] = Vec3::zero()
        target.launch_size[slot] = Vec3::zero()
        target.launch_state[slot] = 0
      }
    }
    for slot in 0..<self.index.length() {
      target.index[slot] = self.index[slot]
    }
    for slot in 0..<MAX_TRACKS {
      target.tracks[slot] = self.tracks[slot]
    }
    return true
  }
  for track in self.tracks {
    if track.alive && track.target != WORLD_TARGET {
      let index = self.find_index(track.target)
      if index >= 0 {
        target.entities[index] = self.entities[index]
        target.lamps[index] = self.lamps[index]
        target.scatters[index] = self.scatters[index]
        target.launch[index] = self.entities[index].position()
        target.launch_turn[index] = self.entities[index].rotation()
        target.launch_size[index] = self.entities[index].scale()
      }
    }
  }
  false
}

///|
// The evaluation of a kept copy (`restore_into`). `fresh` takes the whole
// length `evaluate` takes, writing every slot's authored pose; without it
// only the tracks are applied, since every slot the tracks do not reach
// stands as the evaluation before left it
pub fn World::evaluate_kept(self : World, tick : Int32, fresh : Bool) -> Unit {
  if tick < 0 {
    return
  }
  if fresh {
    let tracked = FixedArray::make(self.used, false)
    for track in self.tracks {
      if track.alive &&
        (track.property == TRACK_POSITION || track.property == TRACK_ROTATION) {
        let index = self.find_index(track.target)
        if index >= 0 {
          tracked[index] = true
        }
      }
    }
    for slot in 0..<self.used {
      self.launch[slot] = self.entities[slot].position()
      self.launch_turn[slot] = self.entities[slot].rotation()
      self.launch_size[slot] = self.entities[slot].scale()
      self.launch_state[slot] = if tracked[slot] { 2 } else { 1 }
    }
  }
  for pass in 0..<2 {
    for track in self.tracks {
      if track.alive && track.relative == (pass == 1) {
        self.apply_track(track, track_sample(track, tick))
      }
    }
  }
}

///|
// whether two worlds are the same, for comparing a kept copy with a fresh
// one: every table through the hash that covers all of it, and word for word
// what no hash covers on its own (the authored poses the evaluation wrote,
// the index, the anchor). The first difference is named; "" says there is none
fn kept_difference(a : World, b : World, tick : Int32) -> String {
  // the hashes of the tables are read again, not from the cache a copy carries
  a.temporal_valid = false
  b.temporal_valid = false
  if a.capacity != b.capacity {
    return "capacity"
  }
  if a.used != b.used {
    return "used"
  }
  let tables = [
    ("the seed", a.seed != b.seed),
    ("the sequence", a.sequence != b.sequence),
    ("next_id", a.next_id != b.next_id),
    (
      "the anchor",
      a.anchor.x != b.anchor.x ||
      a.anchor.y != b.anchor.y ||
      a.anchor.z != b.anchor.z,
    ),
    ("the simulation digest", a.sim_digest() != b.sim_digest()),
    ("the emitters", a.emitter_hash() != b.emitter_hash()),
    ("the colliders", a.collider_hash() != b.collider_hash()),
    ("the lamps", a.lamp_hash() != b.lamp_hash()),
    ("the fields", a.scatter_hash() != b.scatter_hash()),
    ("the structures", a.structure_hash() != b.structure_hash()),
    ("the tracks", a.temporal_hash() != b.temporal_hash()),
    ("the state hash", a.state_hash() != b.state_hash()),
    ("the snapshot hash", a.snapshot_hash(tick) != b.snapshot_hash(tick)),
  ]
  for table in tables {
    if table.1 {
      return table.0
    }
  }
  for slot in 0..<a.capacity {
    let mine = a.launch[slot]
    let theirs = b.launch[slot]
    if mine.x != theirs.x ||
      mine.y != theirs.y ||
      mine.z != theirs.z ||
      a.launch_turn[slot].x != b.launch_turn[slot].x ||
      a.launch_turn[slot].y != b.launch_turn[slot].y ||
      a.launch_turn[slot].z != b.launch_turn[slot].z ||
      a.launch_size[slot].x != b.launch_size[slot].x ||
      a.launch_size[slot].y != b.launch_size[slot].y ||
      a.launch_size[slot].z != b.launch_size[slot].z ||
      a.launch_state[slot] != b.launch_state[slot] {
      return "the authored pose " + slot.to_string()
    }
  }
  for slot in 0..<a.index.length() {
    if a.index[slot] != b.index[slot] {
      return "the index " + slot.to_string()
    }
  }
  ""
}

///|
test "a kept copy put back and evaluated is the copy evaluated afresh, step after step of a seeded log" {
  let world = World::new()
  world.reset(7U)
  let kept = world.copy()
  let seed = FixedArray::make(1, 0x51ed270bU)
  let ids : Array[Int32] = []
  let random = fn() -> Int32 {
    seed[0] = (seed[0] * 1664525U + 1013904223U) & 0xFFFFFFFFU
    (seed[0] >> 8).reinterpret_as_int()
  }
  let between = fn(low : Int32, high : Int32) -> Int32 {
    low + random() % (high - low + 1)
  }
  let word = fn(low : Int32, high : Int32) -> Int32 {
    between(low * ONE, high * ONE)
  }
  let any = fn() -> Int32 { ids[random() % ids.length()] }
  // the entities that carry a lamp, and those that carry a field: a track on
  // a lamp's intensity and one on a field's steps need one to point at
  let lamped : Array[Int32] = []
  let fielded : Array[Int32] = []
  // how many commands of the log were a reset, how many touch nothing, and
  // how many set a track on a lamp or a field
  let counts = FixedArray::make(3, 0)
  // what each slot added to the snapshot hash the last time it was hashed,
  // kept from frame to frame as the host keeps it (Plan 62)
  let slots = FixedArray::make(MAX_ENTITIES, 0UL)
  // a frame at a tick on the kept copy, against a copy evaluated afresh; and
  // the snapshot hash summed from slots a frame need not hash again, against
  // the one hashed whole
  let frame = fn(whole : Bool, tick : Int32) -> Unit raise {
    ignore(world.restore_into(kept, whole))
    kept.evaluate_kept(tick, whole)
    let fresh = world.copy()
    fresh.evaluate(tick)
    assert_eq(kept_difference(kept, fresh, tick), "")
    assert_eq(kept.state_hash(), fresh.state_hash())
    assert_eq(kept.snapshot_hash(tick), fresh.snapshot_hash(tick))
    for slot in 0..<fresh.used {
      if fresh.emitters[slot].alive {
        let mine = kept.launch_pose(slot, tick)
        let theirs = fresh.launch_pose(slot, tick)
        assert_eq(
          [mine.0.x, mine.0.y, mine.0.z, mine.1.x, mine.1.y, mine.1.z],
          [
            theirs.0.x,
            theirs.0.y,
            theirs.0.z,
            theirs.1.x,
            theirs.1.y,
            theirs.1.z,
          ],
        )
      }
    }
    assert_eq(
      kept.snapshot_hash_kept(tick, slots, world.frame_animated(), whole),
      kept.snapshot_hash(tick),
    )
  }
  // a command, and whether the next frame restores the kept copy whole: the
  // rule the wasm host restores under. An entity or a track may have changed,
  // or the world is another one; a camera, a light or an anchor touches neither
  let command = fn() -> Bool {
    let choice = random() % 17
    if choice < 2 || ids.length() < 4 {
      let id = world.spawn(
        if random() % 2 == 0 {
          SHAPE_CUBE
        } else {
          SHAPE_ORB
        },
        Vec3::{ x: word(-10, 10), y: word(0, 6), z: word(-10, 10), },
        Vec3::{ x: word(1, 4) / 4, y: word(1, 4) / 4, z: word(1, 4) / 4, },
        Vec3::{ x: word(-1, 1), y: word(-1, 1), z: 0, },
        random() & 0xFFFFFF,
      )
      if id > 0 {
        ids.push(id)
      }
      return true
    }
    if choice == 2 {
      let index = random() % ids.length()
      ignore(world.delete_entity(ids[index]))
      ignore(ids.remove(index))
      return true
    }
    if choice == 3 {
      ignore(
        world.move_entity(any(), Vec3::{
          x: word(-10, 10),
          y: word(0, 6),
          z: word(-10, 10),
        }),
      )
      return true
    }
    if choice == 4 {
      ignore(
        world.set_scale(any(), Vec3::{
          x: word(1, 4) / 4,
          y: word(1, 4) / 4,
          z: word(1, 4) / 4,
        }),
      )
      return true
    }
    if choice == 5 {
      ignore(world.set_color(any(), random() & 0xFFFFFF))
      return true
    }
    if choice == 6 {
      ignore(world.set_parent(any(), any()))
      return true
    }
    if choice == 7 {
      ignore(
        world.set_emitter(
          any(),
          16,
          2 * ONE,
          ONE / 2,
          0,
          ONE / 2,
          60,
          60,
          random(),
          -16 * ONE,
          0,
          0,
          0,
          0,
        ),
      )
      return true
    }
    if choice == 8 {
      let target = any()
      if world.set_lamp(target, 0xFFE0B0, word(1, 4) / 2) == ERR_NONE &&
        !lamped.contains(target) {
        lamped.push(target)
      }
      return true
    }
    if choice == 9 {
      ignore(world.set_collider(any(), COLLIDER_BOX, COLLIDER_STATIC))
      return true
    }
    if choice == 10 || choice == 11 {
      let on_world = choice == 11
      let id = 1 + random() % 64
      let property = if on_world { 5 + random() % 5 } else { random() % 17 }
      let on_lamp = !on_world && property == TRACK_LAMP_INTENSITY
      let on_field = !on_world &&
        (
          property == TRACK_SCATTER_ITERATIONS ||
          property == TRACK_SCATTER_DIFFUSIVITY
        )
      if (on_lamp && lamped.is_empty()) || (on_field && fielded.is_empty()) {
        return true
      }
      if on_lamp || on_field {
        counts[2] += 1
      }
      let colour = property == TRACK_LIGHT_COLOR ||
        property == TRACK_AMBIENT_COLOR ||
        (!on_world && property == TRACK_COLOR)
      let place = property == TRACK_POSITION ||
        property == TRACK_CAMERA_POSITION ||
        property == TRACK_CAMERA_TARGET ||
        property == TRACK_LIGHT_POSITION
      let value = fn() -> Int32 {
        if colour {
          word(0, 1)
        } else if property == TRACK_SCALE {
          word(1, 4) / 4
        } else if property == TRACK_ROTATION {
          word(-1, 1)
        } else if place {
          word(-10, 10)
        } else {
          word(0, 1)
        }
      }
      let vector = colour ||
        place ||
        property == TRACK_SCALE ||
        property == TRACK_ROTATION
      let keys = FixedArray::make(8, 0)
      for offset in [0, 4] {
        keys[offset + 1] = value()
        if vector {
          keys[offset + 2] = value()
          keys[offset + 3] = value()
        }
      }
      keys[4] = 90
      ignore(
        world.set_track(
          id,
          if on_world {
            WORLD_TARGET
          } else if on_lamp {
            lamped[random() % lamped.length()]
          } else if on_field {
            fielded[random() % fielded.length()]
          } else {
            any()
          },
          property,
          TRACK_KEYS,
          TRACK_CLAMP,
          TRACK_LINEAR,
          0,
          120,
          0,
          random() % 2 == 0,
          keys,
          2,
        ),
      )
      return true
    }
    if choice == 12 {
      ignore(world.clear_track(1 + random() % 64))
      return true
    }
    if choice == 13 {
      let target = any()
      if world.set_scatter(
          target,
          4,
          word(0, 64),
          ONE / 2,
          Vec3::zero(),
          Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
          ONE,
          ONE,
          0,
          0,
          0,
        ) ==
        ERR_NONE &&
        !fielded.contains(target) {
        fielded.push(target)
      }
      return true
    }
    if choice == 14 {
      world.camera = Camera::{
        position: Vec3L::{
          x: word(-12, 12).to_int64(),
          y: word(1, 8).to_int64(),
          z: word(-12, 12).to_int64(),
        },
        target: Vec3L::zero(),
        focal: world.camera.focal,
      }
      world.light_position = Vec3L::{
        x: word(-12, 12).to_int64(),
        y: word(4, 12).to_int64(),
        z: word(-12, 12).to_int64(),
      }
      world.succeed()
      counts[1] += 1
      return false
    }
    if choice == 15 {
      ignore(world.set_capacity(between(1, 200)))
      return true
    }
    // the world starts again: a few entities, one with an emitter and a field
    // and two with lamps, so the tracks on a lamp and on a field have targets
    world.reset(random().reinterpret_as_uint())
    ids.clear()
    lamped.clear()
    fielded.clear()
    for index in 0..<6 {
      let id = world.spawn(
        SHAPE_ORB,
        Vec3::{ x: index * ONE, y: ONE, z: 0, },
        Vec3::{ x: ONE / 2, y: ONE / 2, z: ONE / 2, },
        Vec3::zero(),
        0x336699,
      )
      if id > 0 {
        ids.push(id)
      }
    }
    if ids.length() >= 4 {
      if world.set_emitter(
          ids[1],
          16,
          2 * ONE,
          ONE / 2,
          0,
          ONE / 2,
          60,
          60,
          3,
          -16 * ONE,
          0,
          0,
          0,
          0,
        ) ==
        ERR_NONE &&
        world.set_scatter(
          ids[1],
          4,
          8,
          ONE / 2,
          Vec3::zero(),
          Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, },
          ONE,
          ONE,
          0,
          0,
          0,
        ) ==
        ERR_NONE {
        fielded.push(ids[1])
      }
      if world.set_lamp(ids[2], 0xFFE0B0, ONE) == ERR_NONE {
        lamped.push(ids[2])
      }
      if world.set_lamp(ids[3], 0xFFE0B0, 2 * ONE) == ERR_NONE {
        lamped.push(ids[3])
      }
    }
    counts[0] += 1
    true
  }
  let mut whole = true
  let mut tick = 0
  let mut light = 0
  for _ in 0..<3000 {
    // the frame after the last command, by the rule
    frame(whole, tick)
    tick = (tick * 7 + 37) % 400
    // a frame that follows without a command restores only what a tick writes
    frame(false, tick)
    light += 1
    whole = command()
  }
  assert_eq(light, 3000)
  assert_true(ids.length() > 3)
  assert_true(counts[0] > 100)
  assert_true(counts[1] > 100)
  assert_true(counts[2] > 20)
}

///|
test "a light restore after an entity changed is seen: the comparison the log relies on is not vacuous" {
  let world = World::new()
  world.reset(9U)
  let still = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  let mover = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: -ONE, y: ONE, z: ONE, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  let keys = FixedArray::make(8, 0)
  keys[1] = 2 * ONE
  keys[4] = 90
  keys[5] = 3 * ONE
  assert_eq(
    world.set_track(
      1,
      mover,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      120,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  let kept = world.copy()
  ignore(world.restore_into(kept, true))
  kept.evaluate_kept(30, true)
  let fresh = world.copy()
  fresh.evaluate(30)
  assert_eq(kept_difference(kept, fresh, 30), "")
  // the mover goes where its track takes it: a light restore puts it back
  assert_eq(
    world.move_entity(mover, Vec3::{ x: 0, y: 2 * ONE, z: 0, }),
    ERR_NONE,
  )
  ignore(world.restore_into(kept, false))
  kept.evaluate_kept(31, false)
  let again = world.copy()
  again.evaluate(31)
  assert_eq(kept_difference(kept, again, 31), "")
  // the still one moves, and a light restore does not reach it
  assert_eq(
    world.move_entity(still, Vec3::{ x: 4 * ONE, y: ONE, z: -ONE, }),
    ERR_NONE,
  )
  ignore(world.restore_into(kept, false))
  kept.evaluate_kept(32, false)
  let third = world.copy()
  third.evaluate(32)
  assert_not_eq(kept_difference(kept, third, 32), "")
  // restored whole, it is the copy again
  ignore(world.restore_into(kept, true))
  kept.evaluate_kept(32, true)
  assert_eq(kept_difference(kept, third, 32), "")
}

///|
test "the simulation's kept worlds step to the states a cold cache steps to, walking, jumping and after a seek back" {
  let scene = fn(seed : UInt32, source : Int32) -> World raise {
    let world = World::new()
    world.reset(seed)
    let floor = world.spawn(
      SHAPE_CUBE,
      Vec3::{ x: 0, y: -ONE, z: 0, },
      Vec3::{ x: 8 * ONE, y: ONE, z: 8 * ONE, },
      Vec3::zero(),
      0x808080,
    )
    assert_eq(
      world.set_collider(floor, COLLIDER_BOX, COLLIDER_STATIC),
      ERR_NONE,
    )
    // a paddle on a relative track: a moving collider's velocity is its place
    // this tick less the one last tick, read on the two kept worlds, so each
    // has to be the authored world at its own tick, not the last tick plus
    let paddle = world.spawn(
      SHAPE_CUBE,
      Vec3::{ x: 2 * ONE / 5, y: 3 * ONE / 10, z: 0, },
      Vec3::{ x: 4 * ONE / 5, y: ONE / 10, z: 4 * ONE / 5, },
      Vec3::zero(),
      0xC0C0C0,
    )
    assert_eq(world.set_collider(paddle, COLLIDER_BOX, 0), ERR_NONE)
    let drift = FixedArray::make(12, 0)
    drift[0] = 0
    drift[1] = 2 * ONE / 5
    drift[4] = 45
    drift[5] = -4 * ONE / 5
    drift[6] = ONE / 4
    drift[8] = 90
    drift[9] = 2 * ONE / 5
    assert_eq(
      world.set_track(
        3,
        paddle,
        TRACK_POSITION,
        TRACK_KEYS,
        TRACK_LOOP,
        TRACK_LINEAR,
        0,
        90,
        0,
        true,
        drift,
        3,
      ),
      ERR_NONE,
    )
    let nozzle = world.spawn(
      SHAPE_ORB,
      Vec3::{ x: 0, y: 4 * ONE, z: 0, },
      Vec3::{ x: ONE / 8, y: ONE / 8, z: ONE / 8, },
      Vec3::zero(),
      0xFFFFFF,
    )
    assert_eq(
      world.set_emitter(
        nozzle,
        64,
        2 * ONE,
        ONE / 2,
        0,
        ONE / 2,
        60,
        120,
        source,
        -16 * ONE,
        0,
        0,
        0,
        0,
        collide=1,
      ),
      ERR_NONE,
    )
    let keys = FixedArray::make(8, 0)
    keys[1] = -4 * ONE
    keys[4] = 240
    keys[5] = 4 * ONE
    assert_eq(
      world.set_track(
        1,
        nozzle,
        TRACK_POSITION,
        TRACK_KEYS,
        TRACK_CLAMP,
        TRACK_LINEAR,
        0,
        240,
        0,
        false,
        keys,
        2,
      ),
      ERR_NONE,
    )
    // a relative track adds to the pose it finds: read twice on one world it
    // would launch from somewhere else, so every step reads it on a world put
    // back from the authored one
    let turn = FixedArray::make(8, 0)
    turn[1] = ONE / 8
    turn[4] = 240
    turn[5] = ONE / 3
    assert_eq(
      world.set_track(
        2,
        nozzle,
        TRACK_ROTATION,
        TRACK_KEYS,
        TRACK_CLAMP,
        TRACK_LINEAR,
        0,
        240,
        0,
        true,
        turn,
        2,
      ),
      ERR_NONE,
    )
    world
  }
  // one cache walks forward a few ticks at a time; the other jumps ahead and
  // is asked again, so it starts from its head, from checkpoints and from its
  // own tick 0. A fresh cache answers for each tick on its own
  let walker = SimCache::new()
  let jumper = SimCache::new()
  let visited : Array[Int32] = []
  let mut tick = 0
  let ask = fn(cache : SimCache, seed : UInt32, at : Int32) -> UInt64 raise {
    let answer = cache.evaluate(scene(seed, 5), at, MAX_SIM_STEPS_PER_CALL)
    assert_true(answer is Ok(_))
    cache.current_digest()
  }
  for _ in 0..<40 {
    tick += 1 + tick * 7 % 23
    let walked = ask(walker, 3U, tick)
    assert_eq(walked, ask(jumper, 3U, tick))
    assert_eq(walked, ask(SimCache::new(), 3U, tick))
    visited.push(tick)
  }
  for index in 0..<visited.length() {
    let back = visited[visited.length() - 1 - index]
    let again = ask(walker, 3U, back)
    assert_eq(again, ask(jumper, 3U, back))
    assert_eq(again, ask(SimCache::new(), 3U, back))
  }
  // another run whose authored world differs where the author hash sees it:
  // the first step of the run puts the kept worlds back whole
  let sprung = fn(cache : SimCache, at : Int32) -> UInt64 raise {
    let answer = cache.evaluate(scene(3U, 77), at, MAX_SIM_STEPS_PER_CALL)
    assert_true(answer is Ok(_))
    cache.current_digest()
  }
  let other = sprung(walker, 20)
  assert_eq(other, sprung(SimCache::new(), 20))
  assert_not_eq(other, ask(SimCache::new(), 3U, 20))
  // and back to the first run, from its own head
  assert_eq(
    ask(walker, 3U, visited[visited.length() - 1]),
    ask(SimCache::new(), 3U, visited[visited.length() - 1]),
  )
}
