///|
pub const MAX_TRACKS : Int32 = 500

///|
pub const MAX_TRACK_KEYS : Int32 = 1024

///|
// the keys of a track that holds none, shared by every empty track: a world
// and every copy of it hold no key storage until a track is set
let track_no_keys : FixedArray[Int64] = FixedArray::make(0, 0L)

///|
pub const TICK_RATE : Int32 = 60

///|
pub const MAX_TICK : Int32 = 5_184_000

///|
pub const WORLD_TARGET : Int32 = 0

///|
pub const TRACK_KEYS : Int32 = 0

///|
pub const TRACK_ORBIT : Int32 = 1

///|
pub const TRACK_SPRING : Int32 = 2

///|
pub const TRACK_NOISE : Int32 = 3

///|
pub const TRACK_OSCILLATE : Int32 = 4

///|
pub const TRACK_RATE : Int32 = 5

///|
pub const TRACK_PATTERN : Int32 = 6

///|
// value noise whose lattice comes back round with a loop of the track: the
// seam of the loop is inside the noise instead of being crossed by a fade over
// its second half (GM-14)
pub const TRACK_PERIODIC_NOISE : Int32 = 7

///|
pub const TRACK_POSITION : Int32 = 0

///|
pub const TRACK_SCALE : Int32 = 1

///|
pub const TRACK_ROTATION : Int32 = 2

///|
pub const TRACK_OPACITY : Int32 = 3

///|
pub const TRACK_EMISSIVE : Int32 = 4

///|
pub const TRACK_CAMERA_POSITION : Int32 = 5

///|
pub const TRACK_CAMERA_TARGET : Int32 = 6

///|
pub const TRACK_LIGHT_POSITION : Int32 = 7

///|
pub const TRACK_UV_OFFSET : Int32 = 8

///|
pub const TRACK_ROUGHNESS : Int32 = 9

///|
pub const TRACK_METALLIC : Int32 = 10

///|
pub const TRACK_TRANSMISSION : Int32 = 11

///|
pub const TRACK_CLEARCOAT : Int32 = 12

///|
pub const TRACK_COLOR : Int32 = 13

///|
pub const TRACK_LAMP_INTENSITY : Int32 = 14

///|
pub const TRACK_SCATTER_ITERATIONS : Int32 = 15

///|
pub const TRACK_SCATTER_DIFFUSIVITY : Int32 = 16

///|
pub const TRACK_LIGHT_COLOR : Int32 = 17

///|
pub const TRACK_AMBIENT_COLOR : Int32 = 18

///|
pub const TRACK_CLAMP : Int32 = 0

///|
pub const TRACK_LOOP : Int32 = 1

///|
pub const TRACK_PINGPONG : Int32 = 2

///|
pub const TRACK_LINEAR : Int32 = 0

///|
pub const TRACK_SMOOTH : Int32 = 1

///|
// the two ways the keys of a rotation take the short way round: each
// component on its own, the keys unwrapped once when the track is set, or
// the whole orientation along the shortest arc
pub const TRACK_SHORTEST : Int32 = 2

///|
pub const TRACK_SLERP : Int32 = 3

///|
pub const TRACK_HOLD : Int32 = 4

///|
pub const TRACK_EASE : Int32 = 5

///|
// the keys' value through a segment as a spline: a cubic that leaves one key
// with the slope of the keys around it and arrives at the next with theirs, so
// a key is passed through without a stop (GM-14)
pub const TRACK_SPLINE : Int32 = 6

///|
// a track's sample: id, target, property, kind, the value (a low and a high
// word per axis), the velocity, the local tick, the loop index, the relative flag
pub const TRACK_SAMPLE_WORDS : Int32 = 16

///|
// how far an angle track's keys may go, in radians: 4096 is about 652 turns and
// keeps three times it inside an Int32
pub const TRACK_ANGLE_LIMIT : Int32 = 4096 * ONE

///|
pub struct Track {
  alive : Bool
  id : Int32
  target : Int32
  property : Int32
  kind : Int32
  mode : Int32
  interp : Int32
  start : Int32
  length : Int32
  offset : Int32
  relative : Bool
  key_count : Int32
  // every word of a track's keys in 64 bits: a place is a world place, and
  // the words that stay small (a tick, a radius, an angle, an offset) are read
  // back into 32 bits where they are used
  keys : FixedArray[Int64]
  angles : Bool
  wrap : Vec3
}

///|
pub fn Track::empty() -> Track {
  Track::{
    alive: false,
    id: 0,
    target: 0,
    property: 0,
    kind: 0,
    mode: 0,
    interp: 0,
    start: 0,
    length: 0,
    offset: 0,
    relative: false,
    key_count: 0,
    keys: track_no_keys,
    angles: false,
    wrap: Vec3::zero(),
  }
}

///|
// an angle brought back into [-pi, pi): the one orientation it names is what
// reaches the entity, however many turns the track has made
fn track_wrap_angle(angle : Int32) -> Int32 {
  let mut wrapped = angle % TAU
  if wrapped >= PI {
    wrapped -= TAU
  } else if wrapped < -PI {
    wrapped += TAU
  }
  wrapped
}

///|
// the step from one angle to another the short way round, in [-π, π): the
// nearest whole number of turns is taken off it, halves away from zero
fn track_shortest_step(from : Int64, to : Int64) -> Int64 {
  let tau = TAU.to_int64()
  let step = to - from
  let turns = if step >= 0L {
    (step + tau / 2) / tau
  } else {
    -((-step + tau / 2) / tau)
  }
  step - turns * tau
}

///|
// a Q16.16 product taken in an Int64 and left there: what mul_round is
// without the narrowing, so a place blends over the whole world
fn mul_wide(a : Int64, b : Int64) -> Int64 {
  (a * b + 32_768L) >> 16
}

///|
fn track_abs(value : Int64) -> Int64 {
  if value < 0L {
    -value
  } else {
    value
  }
}

///|
fn track_fits(value : Int64) -> Bool {
  value >= -2_147_483_648L && value <= 2_147_483_647L
}

///|
// a value held at the ends of the 32-bit frame
fn track_narrow(value : Int64) -> Int32 {
  if value < -2_147_483_648L {
    -2_147_483_648
  } else if value > 2_147_483_647L {
    2_147_483_647
  } else {
    value.to_int()
  }
}

///|
fn track_low(value : Int64) -> Int32 {
  (value & 0xFFFF_FFFFL).to_int()
}

///|
fn track_high(value : Int64) -> Int32 {
  (value >> 32).to_int()
}

///|
// a world place kept inside the world
fn track_clamp(value : Int64) -> Int64 {
  if value < -MAX_WORLD {
    -MAX_WORLD
  } else if value > MAX_WORLD {
    MAX_WORLD
  } else {
    value
  }
}

///|
// the properties whose value is a place: given in the world frame by an
// absolute track, as a 32-bit offset by a relative one
fn track_place_property(property : Int32) -> Bool {
  property == TRACK_POSITION ||
  property == TRACK_CAMERA_POSITION ||
  property == TRACK_CAMERA_TARGET ||
  property == TRACK_LIGHT_POSITION
}

///|
// a value on a wrapped axis, brought back to within half a period of the
// reference it is measured from
fn track_wrap_about(reference : Int64, value : Int64, period : Int32) -> Int64 {
  if period == 0 {
    return value
  }
  let period = period.to_int64()
  let offset = value - reference
  let shifted = offset + period / 2
  // the whole turns the offset covers, rounded down whichever way the
  // language's division cuts a negative quotient
  let turns = shifted / period
  let turns = if turns * period > shifted { turns - 1 } else { turns }
  value - turns * period
}

///|
fn track_wraps(wrap : Vec3) -> Bool {
  wrap.x != 0 || wrap.y != 0 || wrap.z != 0
}

///|
// a period is either absent (0) or at most the two worlds a wrapped axis may span
fn track_wrap_valid(wrap : Vec3) -> Bool {
  let period = fn(value : Int32) -> Bool {
    value == 0 || (value > 0 && value <= 2 * MAX_COORD)
  }
  period(wrap.x) && period(wrap.y) && period(wrap.z)
}

///|
// the bound a track's value has to meet: the world's for a place an absolute
// track names, and the property's own for everything that stays in 32 bits,
// unless the track is periodic, in which case a rotation may turn many times
fn track_bound_valid(
  angles : Bool,
  wrap : Vec3,
  relative : Bool,
  property : Int32,
  x : Int64,
  y : Int64,
  z : Int64,
) -> Bool {
  if track_place_property(property) && !relative {
    Vec3L::{ x, y, z, }.valid()
  } else if !track_fits(x) || !track_fits(y) || !track_fits(z) {
    false
  } else if angles {
    abs_int(x.to_int()) <= TRACK_ANGLE_LIMIT &&
    abs_int(y.to_int()) <= TRACK_ANGLE_LIMIT &&
    abs_int(z.to_int()) <= TRACK_ANGLE_LIMIT
  } else if track_wraps(wrap) {
    let bound = fn(value : Int32, period : Int32) -> Bool {
      abs_int(value) <= (if period == 0 { MAX_COORD } else { 2 * MAX_COORD })
    }
    bound(x.to_int(), wrap.x) &&
    bound(y.to_int(), wrap.y) &&
    bound(z.to_int(), wrap.z)
  } else {
    track_range_valid(relative, property, x.to_int(), y.to_int(), z.to_int())
  }
}

///|
fn track_orbitable(property : Int32) -> Bool {
  property == TRACK_POSITION ||
  property == TRACK_CAMERA_POSITION ||
  property == TRACK_CAMERA_TARGET ||
  property == TRACK_LIGHT_POSITION
}

///|
fn track_scalar(property : Int32) -> Bool {
  property == TRACK_OPACITY || property == TRACK_EMISSIVE
}

///|
fn track_value_valid(property : Int32, x : Int32, y : Int32, z : Int32) -> Bool {
  let vector = Vec3::{ x, y, z, }
  match property {
    TRACK_SCALE => valid_scale(vector)
    TRACK_OPACITY => x >= 0 && x <= ONE
    TRACK_EMISSIVE => x >= 0 && x <= 4 * ONE
    TRACK_UV_OFFSET => abs_int(x) <= 16 * ONE && abs_int(y) <= 16 * ONE
    TRACK_ROUGHNESS | TRACK_METALLIC | TRACK_TRANSMISSION | TRACK_CLEARCOAT =>
      x >= 0 && x <= ONE
    TRACK_COLOR | TRACK_LIGHT_COLOR | TRACK_AMBIENT_COLOR =>
      x >= 0 && x <= ONE && y >= 0 && y <= ONE && z >= 0 && z <= ONE
    TRACK_LAMP_INTENSITY => x >= 0 && x <= 8 * ONE
    TRACK_SCATTER_ITERATIONS => x >= 0 && x <= MAX_SCATTER_ITERATIONS * ONE
    TRACK_SCATTER_DIFFUSIVITY => x >= 0 && x <= ONE
    _ => vector.valid()
  }
}

///|
fn track_range_valid(
  relative : Bool,
  property : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  if relative {
    Vec3::{ x, y, z, }.valid()
  } else {
    track_value_valid(property, x, y, z)
  }
}

///|
fn track_world_property(property : Int32) -> Bool {
  property == TRACK_CAMERA_POSITION ||
  property == TRACK_CAMERA_TARGET ||
  property == TRACK_LIGHT_POSITION ||
  property == TRACK_LIGHT_COLOR ||
  property == TRACK_AMBIENT_COLOR
}

///|
// an orbit: its radii are 32-bit words. An absolute one may run anywhere in
// the world as long as what it reaches stays inside it; a relative one is an
// offset, so the centre and what it reaches stay within reach of the entity
fn track_orbit_valid(
  keys : FixedArray[Int64],
  wrap : Vec3,
  relative : Bool,
) -> Bool {
  let reach_x = track_abs(keys[0]) + track_abs(keys[3])
  let reach_z = track_abs(keys[2]) + track_abs(keys[4])
  let limit = fn(period : Int32) -> Int64 {
    if relative {
      (if period == 0 { MAX_COORD } else { 2 * MAX_COORD }).to_int64()
    } else {
      MAX_WORLD
    }
  }
  track_fits(keys[3]) &&
  track_fits(keys[4]) &&
  keys[3] >= 0L &&
  keys[4] >= 0L &&
  (relative || track_fits(keys[5])) &&
  track_abs(keys[1]) <= (if relative { limit(wrap.y) } else { MAX_WORLD }) &&
  reach_x <= limit(wrap.x) &&
  reach_z <= limit(wrap.z) &&
  keys[5] > 0L &&
  keys[6] >= -MAX_TICK.to_int64() &&
  keys[6] <= MAX_TICK.to_int64()
}

///|
// whether every place a position track can take its target to lies inside the
// box the 32-bit frame covers around an origin. A relative track adds what it
// names to where the entity was authored; what is blended between two places
// or swung through stays inside the box they span
fn track_near_anchor(
  world : World,
  track : Track,
  index : Int32,
  origin : Vec3L,
) -> Bool {
  if track.property != TRACK_POSITION {
    return true
  }
  let keys = track.keys
  let authored = world.entities[index].position()
  let limit = MAX_COORD.to_int64()
  let inside = fn(x : Int64, y : Int64, z : Int64) -> Bool {
    track_abs(x - origin.x) <= limit &&
    track_abs(y - origin.y) <= limit &&
    track_abs(z - origin.z) <= limit
  }
  let holds = fn(x : Int64, y : Int64, z : Int64) -> Bool {
    if track.relative {
      inside(authored.x + x, authored.y + y, authored.z + z)
    } else {
      inside(x, y, z)
    }
  }
  if track.kind == TRACK_KEYS {
    for key in 0..<track.key_count {
      if !holds(keys[key * 4 + 1], keys[key * 4 + 2], keys[key * 4 + 3]) {
        return false
      }
    }
    true
  } else if track.kind == TRACK_ORBIT {
    // the two semi-axes together bound the ellipse turned any way about the vertical
    let reach = keys[3] + keys[4]
    let (cx, cy, cz) = if track.relative {
      (authored.x + keys[0], authored.y + keys[1], authored.z + keys[2])
    } else {
      (keys[0], keys[1], keys[2])
    }
    inside(cx - reach, cy, cz - reach) && inside(cx + reach, cy, cz + reach)
  } else if track.kind == TRACK_SPRING {
    holds(keys[0], keys[1], keys[2]) &&
    holds(keys[3], keys[4], keys[5]) &&
    (
      keys[7] >= ONE.to_int64() ||
      holds(
        2L * keys[3] - keys[0],
        2L * keys[4] - keys[1],
        2L * keys[5] - keys[2],
      )
    )
  } else if track.kind == TRACK_PATTERN {
    for key in 0..<track.key_count {
      let base = key * 4
      if !holds(keys[base + 1], keys[base + 2], keys[base + 3]) {
        return false
      }
    }
    true
  } else if track.kind == TRACK_RATE {
    let mut reach = 0L
    for key in 1..<track.key_count {
      let rate = track_abs(keys[key * 4 + 1]) +
        track_abs(keys[key * 4 + 2]) +
        track_abs(keys[key * 4 + 3])
      let span = if key + 1 < track.key_count {
        keys[(key + 1) * 4] - keys[key * 4]
      } else {
        (track.length - keys[key * 4].to_int()).to_int64()
      }
      reach += rate * span / 60L
    }
    holds(keys[1] - reach, keys[2] - reach, keys[3] - reach) &&
    holds(keys[1] + reach, keys[2] + reach, keys[3] + reach)
  } else if track.kind == TRACK_OSCILLATE {
    holds(keys[0] - keys[3], keys[1] - keys[4], keys[2] - keys[5]) &&
    holds(keys[0] + keys[3], keys[1] + keys[4], keys[2] + keys[5])
  } else {
    holds(
      keys[0] - 2L * keys[3],
      keys[1] - 2L * keys[4],
      keys[2] - 2L * keys[5],
    ) &&
    holds(
      keys[0] + 2L * keys[3],
      keys[1] + 2L * keys[4],
      keys[2] + 2L * keys[5],
    )
  }
}

///|
pub fn World::track_count(self : World) -> Int32 {
  let mut count = 0
  for track in self.tracks {
    if track.alive {
      count += 1
    }
  }
  count
}

///|
fn World::track_index(self : World, id : Int32) -> Int32 {
  if id < 1 || id > MAX_TRACKS {
    return -1
  }
  if self.tracks[id - 1].alive {
    id - 1
  } else {
    -1
  }
}

///|
pub fn World::track(self : World, index : Int32) -> Track {
  self.tracks[index]
}

///|
// a track whose values are given in the anchor frame, as the 32-bit words
// they always were: its places are world places once the anchor is added
pub fn World::set_track(
  self : World,
  id : Int32,
  target : Int32,
  property : Int32,
  kind : Int32,
  mode : Int32,
  interp : Int32,
  start : Int32,
  length : Int32,
  offset : Int32,
  relative : Bool,
  keys : FixedArray[Int32],
  key_count : Int32,
) -> Int32 {
  self.set_track_periodic(
    id,
    target,
    property,
    kind,
    mode,
    interp,
    start,
    length,
    offset,
    relative,
    keys,
    key_count,
    false,
    Vec3::zero(),
  )
}

///|
pub fn World::set_track_at(
  self : World,
  id : Int32,
  target : Int32,
  property : Int32,
  kind : Int32,
  mode : Int32,
  interp : Int32,
  start : Int32,
  length : Int32,
  offset : Int32,
  relative : Bool,
  keys : FixedArray[Int64],
  key_count : Int32,
) -> Int32 {
  self.set_track_periodic_at(
    id,
    target,
    property,
    kind,
    mode,
    interp,
    start,
    length,
    offset,
    relative,
    keys,
    key_count,
    false,
    Vec3::zero(),
  )
}

///|
// the keys of a track authored in the anchor frame, as the world frame words
// them: a tick is a tick, a place gets the anchor, an offset stays itself
fn World::track_keys_placed(
  self : World,
  kind : Int32,
  property : Int32,
  relative : Bool,
  keys : FixedArray[Int32],
) -> FixedArray[Int64] {
  let placed = track_place_property(property) && !relative
  let stored = FixedArray::make(keys.length(), 0L)
  for index in 0..<keys.length() {
    let word = keys[index].to_int64()
    // the axis a place word names: xyz behind the tick of a key, then from
    // the first word of every other kind (a spring has two places in a row)
    let axis = if kind == TRACK_KEYS { index % 4 - 1 } else { index % 3 }
    let is_place = if kind == TRACK_KEYS {
      index % 4 != 0
    } else if kind == TRACK_SPRING {
      index < 6
    } else if kind == TRACK_RATE {
      index >= 1 && index < 4
    } else {
      index < 3
    }
    let anchor = if axis == 0 {
      self.anchor.x
    } else if axis == 1 {
      self.anchor.y
    } else {
      self.anchor.z
    }
    stored[index] = if placed && is_place { anchor + word } else { word }
  }
  stored
}

///|
// `angles` reads a rotation track's components as angles that may turn many
// times; `wrap` gives a position track a spatial period per axis, so what it
// moves comes back round instead of running out of the world
pub fn World::set_track_periodic(
  self : World,
  id : Int32,
  target : Int32,
  property : Int32,
  kind : Int32,
  mode : Int32,
  interp : Int32,
  start : Int32,
  length : Int32,
  offset : Int32,
  relative : Bool,
  keys : FixedArray[Int32],
  key_count : Int32,
  angles : Bool,
  wrap : Vec3,
) -> Int32 {
  if keys.length() < key_count * 4 {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.set_track_periodic_at(
    id,
    target,
    property,
    kind,
    mode,
    interp,
    start,
    length,
    offset,
    relative,
    self.track_keys_placed(kind, property, relative, keys),
    key_count,
    angles,
    wrap,
  )
}

///|
// a track whose places are world places. An absolute position track names
// where its target stands in the world; a relative one, like every track of
// another property, carries 32-bit words: an offset, an angle, a share
pub fn World::set_track_periodic_at(
  self : World,
  id : Int32,
  target : Int32,
  property : Int32,
  kind : Int32,
  mode : Int32,
  interp : Int32,
  start : Int32,
  length : Int32,
  offset : Int32,
  relative : Bool,
  keys : FixedArray[Int64],
  key_count : Int32,
  angles : Bool,
  wrap : Vec3,
) -> Int32 {
  if id < 1 ||
    id > MAX_TRACKS ||
    (target != WORLD_TARGET && target < 1) ||
    start < 0 ||
    start > MAX_TICK ||
    length <= 0 ||
    length > MAX_TICK ||
    start > MAX_TICK - length ||
    offset < -MAX_TICK ||
    offset > MAX_TICK ||
    (
      kind != TRACK_KEYS &&
      kind != TRACK_ORBIT &&
      kind != TRACK_SPRING &&
      kind != TRACK_NOISE &&
      kind != TRACK_OSCILLATE &&
      kind != TRACK_RATE &&
      kind != TRACK_PATTERN &&
      kind != TRACK_PERIODIC_NOISE
    ) ||
    (mode != TRACK_CLAMP && mode != TRACK_LOOP && mode != TRACK_PINGPONG) ||
    (
      interp != TRACK_LINEAR &&
      interp != TRACK_SMOOTH &&
      interp != TRACK_SHORTEST &&
      interp != TRACK_SLERP &&
      interp != TRACK_HOLD &&
      interp != TRACK_EASE &&
      interp != TRACK_SPLINE
    ) ||
    // a spline is drawn through the keys of a track, and through nothing else
    (interp == TRACK_SPLINE && kind != TRACK_KEYS) ||
    // the short ways are for the keys of a rotation, and one orientation
    // cannot be added to another
    (
      (interp == TRACK_SHORTEST || interp == TRACK_SLERP) &&
      (kind != TRACK_KEYS || property != TRACK_ROTATION)
    ) ||
    (interp == TRACK_SLERP && relative) ||
    (target == WORLD_TARGET && !track_world_property(property)) ||
    (
      target != WORLD_TARGET &&
      (
        track_world_property(property) ||
        (
          property != TRACK_POSITION &&
          property != TRACK_SCALE &&
          property != TRACK_ROTATION &&
          property != TRACK_UV_OFFSET &&
          !track_scalar(property) &&
          property != TRACK_LAMP_INTENSITY &&
          property != TRACK_SCATTER_ITERATIONS &&
          property != TRACK_SCATTER_DIFFUSIVITY &&
          !track_material_property(property)
        )
      )
    ) ||
    (kind == TRACK_ORBIT && !track_orbitable(property)) ||
    (kind == TRACK_KEYS && key_count < 1) ||
    key_count > MAX_TRACK_KEYS ||
    keys.length() < key_count * 4 ||
    (angles && property != TRACK_ROTATION) ||
    (track_wraps(wrap) && property != TRACK_POSITION) ||
    !track_wrap_valid(wrap) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == TRACK_ORBIT {
    if key_count != 2 || !track_orbit_valid(keys, wrap, relative) {
      return self.fail(ERR_INVALID_VALUE)
    }
  } else if kind == TRACK_KEYS {
    for index in 0..<key_count {
      let base = index * 4
      let tick = keys[base].to_int()
      if !track_fits(keys[base]) ||
        tick < 0 ||
        tick > length ||
        (index > 0 && tick <= keys[base - 4].to_int()) ||
        !track_bound_valid(
          angles,
          wrap,
          relative,
          property,
          keys[base + 1],
          keys[base + 2],
          keys[base + 3],
        ) {
        return self.fail(ERR_INVALID_VALUE)
      }
    }
  }
  if kind == TRACK_SPRING &&
    (
      key_count != 2 ||
      !track_spring_valid(keys, property, relative, angles, wrap)
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  // a spline stands off the straight line through its keys: where it can
  // reach is checked as a spring's overshoot is
  if kind == TRACK_KEYS &&
    interp == TRACK_SPLINE &&
    !track_spline_valid(keys, key_count, property, relative, angles, wrap) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == TRACK_NOISE &&
    (
      key_count != 3 ||
      !track_noise_valid(keys, property, relative, angles, wrap)
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  // a periodic noise is for a loop, and a loop of it holds a whole number of
  // cells of its lattice, or the lattice would not come back round at the seam
  if kind == TRACK_PERIODIC_NOISE &&
    (
      key_count != 3 ||
      mode != TRACK_LOOP ||
      !track_noise_valid(keys, property, relative, angles, wrap) ||
      !track_cycles_close(keys[6], length)
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == TRACK_OSCILLATE &&
    (
      key_count != 2 ||
      !track_oscillate_valid(keys, property, relative, angles, wrap) ||
      (mode == TRACK_LOOP && !track_cycles_close(keys[6], length))
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == TRACK_RATE &&
    !track_rate_valid(keys, key_count, length, property, relative, angles, wrap) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if kind == TRACK_PATTERN &&
    (
      key_count < 1 ||
      mode != TRACK_LOOP ||
      (interp != TRACK_LINEAR && interp != TRACK_SMOOTH && interp != TRACK_EASE) ||
      !track_pattern_valid(
        keys, key_count, length, angles, wrap, relative, property,
      )
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if target != WORLD_TARGET && self.find_index(target) < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if target != WORLD_TARGET && track_wraps(wrap) {
    // what wraps comes back within half a period of where it was authored,
    // so that half period has to fit inside the world
    let authored = self.entities[self.find_index(target)].position()
    if track_abs(authored.x) + (wrap.x.to_int64() >> 1) > MAX_WORLD ||
      track_abs(authored.y) + (wrap.y.to_int64() >> 1) > MAX_WORLD ||
      track_abs(authored.z) + (wrap.z.to_int64() >> 1) > MAX_WORLD {
      return self.fail(ERR_INVALID_VALUE)
    }
  }
  if property == TRACK_LAMP_INTENSITY &&
    target != WORLD_TARGET &&
    !self.lamps[self.find_index(target)].alive() {
    return self.fail(ERR_INVALID_VALUE)
  }
  if (
      property == TRACK_SCATTER_ITERATIONS ||
      property == TRACK_SCATTER_DIFFUSIVITY
    ) &&
    target != WORLD_TARGET &&
    (
      !self.scatters[self.find_index(target)].alive() ||
      self.scatters[self.find_index(target)].source() != SCATTER_SOURCE_EMITTER
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  // the keys are stored as many as there are and never written again, so a
  // track costs what it holds
  let stored = FixedArray::make(key_count * 4, 0L)
  for index in 0..<(key_count * 4) {
    stored[index] = keys[index]
  }
  if interp == TRACK_SHORTEST {
    // every key is read as the angle nearest the one before it, so the way
    // from one to the next is the short one and the value does not jump at a
    // key; what a key comes to read has to stay inside the property's range
    for index in 1..<key_count {
      let base = index * 4
      for axis in 1..<=3 {
        stored[base + axis] = stored[base + axis - 4] +
          track_shortest_step(keys[base + axis - 4], keys[base + axis])
      }
      if !track_bound_valid(
          angles,
          wrap,
          relative,
          property,
          stored[base + 1],
          stored[base + 2],
          stored[base + 3],
        ) {
        return self.fail(ERR_INVALID_VALUE)
      }
    }
  }
  let set = Track::{
    alive: true,
    id,
    target,
    property,
    kind,
    mode,
    interp,
    start,
    length,
    offset,
    relative,
    key_count,
    keys: stored,
    angles,
    wrap,
  }
  // what emits, collides or carries a field is written in the anchor frame:
  // the track may not take it out of the box that frame covers
  if target != WORLD_TARGET &&
    property == TRACK_POSITION &&
    self.needs_anchor(self.find_index(target)) &&
    !track_near_anchor(self, set, self.find_index(target), self.anchor) {
    return self.fail(ERR_INVALID_VALUE)
  }
  self.tracks[id - 1] = set
  self.temporal_valid = false
  self.succeed()
  ERR_NONE
}

///|
pub fn World::clear_track(self : World, id : Int32) -> Int32 {
  let index = self.track_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  self.tracks[index] = Track::empty()
  self.temporal_valid = false
  self.succeed()
  ERR_NONE
}

///|
fn track_phase(track : Track, tick : Int32) -> Int32 {
  tick - track.start - track.offset
}

///|
fn track_local(track : Track, tick : Int32) -> Int32 {
  let phase = track_phase(track, tick)
  if track.mode == TRACK_LOOP {
    let wrapped = phase % track.length
    if wrapped < 0 {
      wrapped + track.length
    } else {
      wrapped
    }
  } else if track.mode == TRACK_PINGPONG {
    let span = 2 * track.length
    let wrapped = phase % span
    let wrapped = if wrapped < 0 { wrapped + span } else { wrapped }
    if wrapped > track.length {
      span - wrapped
    } else {
      wrapped
    }
  } else {
    clamp(phase, 0, track.length)
  }
}

///|
fn track_loop_index(track : Track, tick : Int32) -> Int32 {
  let phase = track_phase(track, tick)
  if track.mode == TRACK_CLAMP {
    0
  } else if track.mode == TRACK_PINGPONG {
    let span = 2 * track.length
    let wrapped = phase % span
    let wrapped = if wrapped < 0 { wrapped + span } else { wrapped }
    (phase - wrapped) / span
  } else {
    (phase - track_local(track, tick)) / track.length
  }
}

///|
fn track_key(keys : FixedArray[Int64], base : Int32) -> Vec3L {
  Vec3L::{ x: keys[base + 1], y: keys[base + 2], z: keys[base + 3], }
}

///|
fn track_blend(a : Int64, b : Int64, fraction : Int32) -> Int64 {
  a + mul_wide(fraction.to_int64(), b - a)
}

///|
fn track_smooth(fraction : Int32) -> Int32 {
  let square = mul_round(fraction, fraction)
  mul_round(square, 3 * ONE - 2 * fraction)
}

///|
fn track_ease(fraction : Int32) -> Int32 {
  let f = if fraction < 0 { 0 } else if fraction > ONE { ONE } else { fraction }
  let f2 = mul_round(f, f)
  let f3 = mul_round(f2, f)
  let f4 = mul_round(f3, f)
  let f5 = mul_round(f4, f)
  mul_round(f3, 10 * ONE) - mul_round(f4, 15 * ONE) + mul_round(f5, 6 * ONE)
}

///|
fn track_orbit(keys : FixedArray[Int64], moment : Int32) -> Vec3L {
  let period = keys[5].to_int()
  let step = (moment + keys[6].to_int()) % period
  let step = if step < 0 { step + period } else { step }
  let angle = (step.to_int64() * TAU.to_int64() / period.to_int64()).to_int()
  let along = mul_wide(keys[3], cos_q(angle).to_int64())
  let across = mul_wide(keys[4], sin_q(angle).to_int64())
  let turn = keys[7].to_int()
  let cos_turn = cos_q(turn).to_int64()
  let sin_turn = sin_q(turn).to_int64()
  Vec3L::{
    x: keys[0] + mul_wide(along, cos_turn) - mul_wide(across, sin_turn),
    y: keys[1],
    z: keys[2] + mul_wide(along, sin_turn) + mul_wide(across, cos_turn),
  }
}

///|
fn track_pattern(track : Track, moment : Int32) -> Vec3L {
  let count = track.key_count
  let last = (count - 1) * 4
  if count == 1 || moment >= track.keys[last].to_int() {
    let start = track.keys[last].to_int()
    let span = track.length - start
    let raw = if span > 0 {
      (((moment - start).to_int64() << 16) + (span.to_int64() >> 1)) /
      span.to_int64()
    } else {
      ONE.to_int64()
    }
    let mut fraction = raw.to_int()
    if fraction > ONE {
      fraction = ONE
    }
    if track.interp == TRACK_SMOOTH {
      fraction = track_smooth(fraction)
    } else if track.interp == TRACK_EASE {
      fraction = track_ease(fraction)
    }
    return Vec3L::{
      x: track_blend(track.keys[last + 1], track.keys[1], fraction),
      y: track_blend(track.keys[last + 2], track.keys[2], fraction),
      z: track_blend(track.keys[last + 3], track.keys[3], fraction),
    }
  }
  let mut low = 0
  let mut high = count - 1
  while high - low > 1 {
    let middle = (low + high) / 2
    if track.keys[middle * 4].to_int() <= moment {
      low = middle
    } else {
      high = middle
    }
  }
  let base = low * 4
  let span = track.keys[base + 4].to_int() - track.keys[base].to_int()
  let mut fraction = ((
    ((moment - track.keys[base].to_int()).to_int64() << 16) +
    (span.to_int64() >> 1)
  ) /
  span.to_int64()).to_int()
  if track.interp == TRACK_SMOOTH {
    fraction = track_smooth(fraction)
  } else if track.interp == TRACK_EASE {
    fraction = track_ease(fraction)
  }
  Vec3L::{
    x: track_blend(track.keys[base + 1], track.keys[base + 5], fraction),
    y: track_blend(track.keys[base + 2], track.keys[base + 6], fraction),
    z: track_blend(track.keys[base + 3], track.keys[base + 7], fraction),
  }
}

///|
fn track_pattern_valid(
  keys : FixedArray[Int64],
  key_count : Int32,
  length : Int32,
  angles : Bool,
  wrap : Vec3,
  relative : Bool,
  property : Int32,
) -> Bool {
  if key_count < 1 ||
    keys.length() < key_count * 4 ||
    keys[0] != 0L ||
    keys[(key_count - 1) * 4].to_int() >= length {
    return false
  }
  for key in 0..<key_count {
    let base = key * 4
    if (key > 0 && keys[base].to_int() <= keys[base - 4].to_int()) ||
      !track_bound_valid(
        angles,
        wrap,
        relative,
        property,
        keys[base + 1],
        keys[base + 2],
        keys[base + 3],
      ) {
      return false
    }
  }
  true
}

///|
fn track_rate(track : Track, moment : Int32) -> Vec3L {
  let base = Vec3L::{ x: track.keys[1], y: track.keys[2], z: track.keys[3], }
  if track.key_count <= 1 || moment <= track.keys[4].to_int() {
    return base
  }
  let mut x = base.x
  let mut y = base.y
  let mut z = base.z
  for key in 1..<track.key_count {
    let start = track.keys[key * 4].to_int()
    if moment <= start {
      break
    }
    let end = if key + 1 < track.key_count {
      track.keys[(key + 1) * 4].to_int()
    } else {
      track.length
    }
    let stop = if moment < end { moment } else { end }
    let span = (stop - start).to_int64()
    x += track.keys[key * 4 + 1] * span / 60L
    y += track.keys[key * 4 + 2] * span / 60L
    z += track.keys[key * 4 + 3] * span / 60L
    if moment <= end {
      break
    }
  }
  Vec3L::{ x, y, z, }
}

///|
fn track_rate_valid(
  keys : FixedArray[Int64],
  key_count : Int32,
  length : Int32,
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  if key_count < 2 || keys.length() < key_count * 4 || keys[0] != 0L {
    return false
  }
  let mut reach = 0L
  for key in 1..<key_count {
    let tick = keys[key * 4].to_int()
    if tick < 0 ||
      tick > length ||
      (key > 1 && tick <= keys[(key - 1) * 4].to_int()) ||
      track_abs(keys[key * 4 + 1]) > 64L * ONE.to_int64() ||
      track_abs(keys[key * 4 + 2]) > 64L * ONE.to_int64() ||
      track_abs(keys[key * 4 + 3]) > 64L * ONE.to_int64() {
      return false
    }
    let rate = track_abs(keys[key * 4 + 1]) +
      track_abs(keys[key * 4 + 2]) +
      track_abs(keys[key * 4 + 3])
    let span = if key + 1 < key_count {
      keys[(key + 1) * 4] - keys[key * 4]
    } else {
      (length - tick).to_int64()
    }
    reach += rate * span / 60L
  }
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    keys[1] - reach,
    keys[2] - reach,
    keys[3] - reach,
  ) &&
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    keys[1] + reach,
    keys[2] + reach,
    keys[3] + reach,
  )
}

///|
fn track_oscillate(keys : FixedArray[Int64], moment : Int32) -> Vec3L {
  let frequency = keys[6].to_int()
  let phase = keys[7].to_int()
  let scaled = moment.to_int64() * frequency.to_int64() % (60L * ONE.to_int64())
  let angle = (scaled * TAU.to_int64() / (60L * ONE.to_int64())).to_int() +
    phase
  let sine = sin_q(angle).to_int64()
  Vec3L::{
    x: keys[0] + mul_wide(keys[3], sine),
    y: keys[1] + mul_wide(keys[4], sine),
    z: keys[2] + mul_wide(keys[5], sine),
  }
}

///|
// An oscillating loop holds a whole number of cycles, so the value at the seam
// is the value it started from; one that does not would jump once per loop.
fn track_cycles_close(frequency : Int64, length : Int32) -> Bool {
  frequency * length.to_int64() % (60L * ONE.to_int64()) == 0L
}

///|
fn track_oscillate_valid(
  keys : FixedArray[Int64],
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  let frequency = keys[6].to_int()
  let phase = keys[7].to_int()
  if frequency <= 0 ||
    frequency > 64 * ONE ||
    track_abs(phase.to_int64()) > TAU.to_int64() ||
    keys[3] < 0L ||
    keys[4] < 0L ||
    keys[5] < 0L {
    return false
  }
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    keys[0] - keys[3],
    keys[1] - keys[4],
    keys[2] - keys[5],
  ) &&
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    keys[0] + keys[3],
    keys[1] + keys[4],
    keys[2] + keys[5],
  )
}

///|
fn track_value(track : Track, moment : Int32) -> Vec3L {
  if track.kind == TRACK_ORBIT {
    return track_orbit(track.keys, moment)
  }
  if track.kind == TRACK_SPRING {
    return track_spring(track.keys, moment)
  }
  if track.kind == TRACK_NOISE {
    let period = if track.mode == TRACK_LOOP { track.length } else { 0 }
    return track_noise(track.keys, moment, period)
  }
  if track.kind == TRACK_PERIODIC_NOISE {
    return track_periodic_noise(track.keys, moment, track.length)
  }
  if track.kind == TRACK_OSCILLATE {
    return track_oscillate(track.keys, moment)
  }
  if track.kind == TRACK_RATE {
    return track_rate(track, moment)
  }
  if track.kind == TRACK_PATTERN {
    return track_pattern(track, moment)
  }
  let count = track.key_count
  let last = (count - 1) * 4
  if count == 1 || moment <= track.keys[0].to_int() {
    return track_key(track.keys, 0)
  }
  if moment >= track.keys[last].to_int() {
    return track_key(track.keys, last)
  }
  // the keys' ticks rise strictly, so the segment is the one found by halving:
  // `low` is always a key at or before the moment and `high` one after it
  let mut low = 0
  let mut high = count - 1
  while high - low > 1 {
    let middle = (low + high) / 2
    if track.keys[middle * 4].to_int() <= moment {
      low = middle
    } else {
      high = middle
    }
  }
  let base = low * 4
  if track.interp == TRACK_HOLD {
    return track_key(track.keys, base)
  }
  let span = track.keys[base + 4].to_int() - track.keys[base].to_int()
  let mut fraction = ((
    ((moment - track.keys[base].to_int()).to_int64() << 16) +
    (span.to_int64() >> 1)
  ) /
  span.to_int64()).to_int()
  if track.interp == TRACK_SLERP {
    // the orientation this far along the shortest arc from one key to the
    // next, in integer arithmetic throughout: the value is hashed
    let from = quat_from_euler(
      track.keys[base + 1].to_int(),
      track.keys[base + 2].to_int(),
      track.keys[base + 3].to_int(),
    )
    let to = quat_from_euler(
      track.keys[base + 5].to_int(),
      track.keys[base + 6].to_int(),
      track.keys[base + 7].to_int(),
    )
    let turned = quat_to_euler(quat_slerp(from, to, fraction))
    return Vec3L::{
      x: turned.x.to_int64(),
      y: turned.y.to_int64(),
      z: turned.z.to_int64(),
    }
  }
  if track.interp == TRACK_SMOOTH {
    fraction = track_smooth(fraction)
  } else if track.interp == TRACK_EASE {
    fraction = track_ease(fraction)
  }
  // neither of the two eased fractions above is a spline's, so the fraction
  // here is the segment's own place when the interpolation is a spline
  if track.interp == TRACK_SPLINE {
    return track_spline(track.keys, track.key_count, base, span, fraction)
  }
  Vec3L::{
    x: track_blend(track.keys[base + 1], track.keys[base + 5], fraction),
    y: track_blend(track.keys[base + 2], track.keys[base + 6], fraction),
    z: track_blend(track.keys[base + 3], track.keys[base + 7], fraction),
  }
}

///|
// a slope as a number of units of value over a number of ticks, rounded half
// away from zero: an exact multiple comes back as it is
fn track_slope(numerator : Int64, divisor : Int64) -> Int64 {
  if numerator < 0L {
    -((-2L * numerator + divisor) / (2L * divisor))
  } else {
    (2L * numerator + divisor) / (2L * divisor)
  }
}

///|
// what the tangent at one end of a segment adds to the straight line through
// it: the slope between the keys on either side of that end, taken over the
// segment's length, less the segment's own slope. At the first key and at the
// last there is no key on one side, and the tangent is the segment's own
// slope: nothing is added
fn track_spline_excess(
  keys : FixedArray[Int64],
  count : Int32,
  base : Int32,
  axis : Int32,
  span : Int32,
  end : Bool,
) -> Int64 {
  let from = keys[base + axis]
  let chord = keys[base + 4 + axis] - from
  if end {
    if base == (count - 2) * 4 {
      return 0L
    }
    track_slope(
      (keys[base + 8 + axis] - from) * span.to_int64(),
      keys[base + 8] - keys[base],
    ) -
    chord
  } else {
    if base == 0 {
      return 0L
    }
    track_slope(
      (keys[base + 4 + axis] - keys[base - 4 + axis]) * span.to_int64(),
      keys[base + 4] - keys[base - 4],
    ) -
    chord
  }
}

///|
// The keys' value through a segment as a cubic Hermite spline: the straight
// line from one key to the next, and what the tangents at its two ends add to
// it (u(1 - u)^2 of the first, -u^2(1 - u) of the second). Where the keys lie
// on one line the tangents add nothing, and the value is the linear one, to
// the bit. The curve is not held to the keys' range: a curve that arrives at
// a key with a slope leaves it with the same, and to turn there it has to
// stand off the straight line, which is the overshoot a spline is; whether it
// stays where the property may be read is decided when the track is set
fn track_spline(
  keys : FixedArray[Int64],
  count : Int32,
  base : Int32,
  span : Int32,
  fraction : Int32,
) -> Vec3L {
  let rest = ONE - fraction
  let lead = mul_round(fraction, mul_round(rest, rest))
  let trail = -mul_round(mul_round(fraction, fraction), rest)
  let axes = [0L, 0L, 0L]
  for axis in 0..<3 {
    let from = keys[base + axis + 1]
    let value = from +
      mul_wide(fraction.to_int64(), keys[base + 4 + axis + 1] - from) +
      mul_wide(
        lead.to_int64(),
        track_spline_excess(keys, count, base, axis + 1, span, false),
      ) +
      mul_wide(
        trail.to_int64(),
        track_spline_excess(keys, count, base, axis + 1, span, true),
      )
    axes[axis] = value
  }
  Vec3L::{ x: axes[0], y: axes[1], z: axes[2], }
}

///|
// Whether a spline through these keys stays where the property may be read.
// Between two keys the curve stands off the straight line by the two basis
// functions of the tangents' excess: the first is never negative and at most
// 4/27, the second never positive and at least -4/27. So the most the curve
// stands above the line is 4/27 of the start's excess where that is positive
// plus 4/27 of the end's where that is negative, and as much below the other
// way round; every segment is checked that far below its lower end and above
// its higher one. The bound is loose where both excesses push one way, since
// the two functions peak at different places
fn track_spline_valid(
  keys : FixedArray[Int64],
  key_count : Int32,
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  for index in 0..<(key_count - 1) {
    let base = index * 4
    let span = keys[base + 4].to_int() - keys[base].to_int()
    let low = [0L, 0L, 0L]
    let high = [0L, 0L, 0L]
    for axis in 0..<3 {
      let start = keys[base + axis + 1]
      let end = keys[base + axis + 5]
      let lead = track_spline_excess(
        keys,
        key_count,
        base,
        axis + 1,
        span,
        false,
      )
      let trail = track_spline_excess(
        keys,
        key_count,
        base,
        axis + 1,
        span,
        true,
      )
      let up = (if lead > 0L { lead } else { 0L }) +
        (if trail < 0L { -trail } else { 0L })
      let down = (if lead < 0L { -lead } else { 0L }) +
        (if trail > 0L { trail } else { 0L })
      // the round-off of the division is added, but nothing where there is nothing to add to
      let under = if down > 0L { (4L * down + 26L) / 27L + 1L } else { 0L }
      let over = if up > 0L { (4L * up + 26L) / 27L + 1L } else { 0L }
      low[axis] = (if start < end { start } else { end }) - under
      high[axis] = (if start < end { end } else { start }) + over
    }
    if !track_bound_valid(
        angles,
        wrap,
        relative,
        property,
        low[0],
        low[1],
        low[2],
      ) ||
      !track_bound_valid(
        angles,
        wrap,
        relative,
        property,
        high[0],
        high[1],
        high[2],
      ) {
      return false
    }
  }
  true
}

///|
fn track_material_property(property : Int32) -> Bool {
  property == TRACK_ROUGHNESS ||
  property == TRACK_METALLIC ||
  property == TRACK_TRANSMISSION ||
  property == TRACK_CLEARCOAT ||
  property == TRACK_COLOR
}

///|
fn apply_material_track(
  entity : Entity,
  property : Int32,
  value : Vec3,
) -> Entity {
  if property == TRACK_ROUGHNESS {
    Entity::{ ..entity, roughness: clamp(value.x, 0, ONE), }
  } else if property == TRACK_METALLIC {
    Entity::{ ..entity, metallic: clamp(value.x, 0, ONE), }
  } else if property == TRACK_TRANSMISSION {
    Entity::{ ..entity, transmission: clamp(value.x, 0, ONE), }
  } else if property == TRACK_CLEARCOAT {
    Entity::{ ..entity, clearcoat: clamp(value.x, 0, ONE), }
  } else {
    let channel = fn(word : Int32) -> Int32 {
      mul_round(clamp(word, 0, ONE), 255)
    }
    Entity::{
      ..entity,
      color: (channel(value.x) << 16) |
      (channel(value.y) << 8) |
      channel(value.z),
    }
  }
}

///|
fn exp_neg_q(x : Int64) -> Int64 {
  let unit = ONE.to_int64()
  if x >= 12L * unit {
    return 0L
  }
  let steps = 1L + x / (unit / 2L)
  let u = x / steps
  let mut term = unit
  let mut sum = unit
  for degree in 1..<=5 {
    term = (mul_wide(term, u) + (degree / 2).to_int64()) / degree.to_int64()
    sum += if degree % 2 == 1 { -term } else { term }
  }
  let mut result = sum
  for _ in 1..<steps.to_int() {
    result = mul_wide(result, sum)
  }
  result
}

///|
fn sqrt_q(value : Int64) -> Int64 {
  if value <= 0L {
    0L
  } else {
    isqrt(value * 65536L)
  }
}

///|
fn track_spring_valid(
  keys : FixedArray[Int64],
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  let from = Vec3L::{ x: keys[0], y: keys[1], z: keys[2], }
  let to = Vec3L::{ x: keys[3], y: keys[4], z: keys[5], }
  track_bound_valid(angles, wrap, relative, property, from.x, from.y, from.z) &&
  track_bound_valid(angles, wrap, relative, property, to.x, to.y, to.z) &&
  (
    keys[7] >= ONE.to_int64() ||
    track_bound_valid(
      angles,
      wrap,
      relative,
      property,
      2L * to.x - from.x,
      2L * to.y - from.y,
      2L * to.z - from.z,
    )
  ) &&
  keys[6] >= (ONE / 16).to_int64() &&
  keys[6] <= 64L * ONE.to_int64() &&
  keys[7] >= 0L &&
  keys[7] <= 4L * ONE.to_int64()
}

///|
// The envelope of a spring `seconds` after it left `from` for `to`: a damped cosine
// below critical damping, e^(-w t) (1 + w t) at it, and past it e^(-zeta w t) (cosh(s t)
// + zeta w / s sinh(s t)) with s = w sqrt(zeta^2 - 1). The two exponentials of the
// hyperbolic form cancel near s = 0, so under s t = 1 the bracket is summed as the
// series of cosh(s t) and of zeta w t times sinh(s t) / (s t), both smooth there. Past
// s t = 1 the two exponentials are taken apart; each decays, and the slow one decays
// by s t less than zeta w t, which is why the decay of the critical shape cannot be
// cut off at twelve here
fn track_spring(keys : FixedArray[Int64], moment : Int32) -> Vec3L {
  let unit = ONE.to_int64()
  let seconds = (moment * ONE / TICK_RATE).to_int64()
  let omega = keys[6]
  let zeta = keys[7]
  let decay = exp_neg_q(mul_wide(mul_wide(zeta, omega), seconds))
  let mut envelope = mul_wide(decay, unit + mul_wide(omega, seconds))
  if zeta < unit {
    let damped_squared = mul_wide(
      mul_wide(omega, omega),
      unit - mul_wide(zeta, zeta),
    )
    let damped = sqrt_q(damped_squared)
    if damped > 0L {
      let phase = mul_wide(damped, seconds)
      let ratio = mul_wide(zeta, omega) * 65536L / damped
      envelope = mul_wide(
        decay,
        cos_q(phase.to_int()).to_int64() +
        mul_wide(ratio, sin_q(phase.to_int()).to_int64()),
      )
    }
  } else if zeta > unit {
    // zeta w t, s and s t
    let reach = mul_wide(mul_wide(zeta, omega), seconds)
    let spread = sqrt_q(
      mul_wide(mul_wide(omega, omega), mul_wide(zeta, zeta) - unit),
    )
    let span = mul_wide(spread, seconds)
    if span < unit {
      // the decay past its own range is the square of half of it, and past twice
      // the range nothing is left of it
      let held = if reach < 12L * unit {
        decay
      } else if reach < 24L * unit {
        let half = exp_neg_q(reach / 2L)
        mul_wide(half, half)
      } else {
        0L
      }
      let square = mul_wide(span, span)
      let fourth = mul_wide(square, square)
      let sixth = mul_wide(fourth, square)
      let eighth = mul_wide(sixth, square)
      let cosh = unit +
        square / 2L +
        fourth / 24L +
        sixth / 720L +
        eighth / 40320L
      let sinhc = unit +
        square / 6L +
        fourth / 120L +
        sixth / 5040L +
        eighth / 362880L
      envelope = mul_wide(held, cosh + mul_wide(reach, sinhc))
    } else {
      let ratio = (reach << 16) / span
      let slow = exp_neg_q(reach - span)
      let fast = exp_neg_q(reach + span)
      envelope = (mul_wide(unit + ratio, slow) + mul_wide(unit - ratio, fast)) /
        2L
    }
  }
  Vec3L::{
    x: keys[3] + mul_wide(keys[0] - keys[3], envelope),
    y: keys[4] + mul_wide(keys[1] - keys[4], envelope),
    z: keys[5] + mul_wide(keys[2] - keys[5], envelope),
  }
}

///|
fn track_noise_valid(
  keys : FixedArray[Int64],
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  let base = Vec3L::{ x: keys[0], y: keys[1], z: keys[2], }
  let reach_x = 2L * keys[3]
  let reach_y = 2L * keys[4]
  let reach_z = 2L * keys[5]
  track_bound_valid(angles, wrap, relative, property, base.x, base.y, base.z) &&
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    base.x - reach_x,
    base.y - reach_y,
    base.z - reach_z,
  ) &&
  track_bound_valid(
    angles,
    wrap,
    relative,
    property,
    base.x + reach_x,
    base.y + reach_y,
    base.z + reach_z,
  ) &&
  keys[3] >= 0L &&
  keys[4] >= 0L &&
  keys[5] >= 0L &&
  keys[6] > 0L &&
  keys[6] <= 64L * ONE.to_int64() &&
  keys[7] >= 1L &&
  keys[7] <= 4L
}

///|
fn noise_lattice(cell : Int64, stream : Int32, seed : Int32) -> Int32 {
  (noise_hash(cell.to_int(), stream, seed) & 0xFFFF) * 2 - ONE
}

///|
fn track_noise(
  keys : FixedArray[Int64],
  moment : Int32,
  period : Int32,
) -> Vec3L {
  let current = noise_value(keys, moment)
  if period <= 0 || moment * 2 < period {
    return current
  }
  let earlier = noise_value(keys, moment - period)
  let blend = ((moment * 2 - period).to_int64() * 65536L / period.to_int64()).to_int()
  let weight = mul_round(mul_round(blend, blend), 3 * ONE - 2 * blend)
  Vec3L::{
    x: current.x + mul_wide(weight.to_int64(), earlier.x - current.x),
    y: current.y + mul_wide(weight.to_int64(), earlier.y - current.y),
    z: current.z + mul_wide(weight.to_int64(), earlier.z - current.z),
  }
}

///|
fn noise_value(keys : FixedArray[Int64], moment : Int32) -> Vec3L {
  let seconds = (moment * ONE / TICK_RATE).to_int64()
  let phase = mul_wide(seconds, keys[6])
  let sums = [0, 0, 0]
  for octave in 0..<keys[7].to_int() {
    let expanded = phase << octave
    let cell = expanded >> 16
    let fraction = (expanded & 0xFFFFL).to_int()
    let weight = mul_round(
      mul_round(fraction, fraction),
      3 * ONE - 2 * fraction,
    )
    let scale = 1 << octave
    for axis in 0..<3 {
      let stream = axis * 977 + octave * 131 + 1
      let low = noise_lattice(cell, stream, keys[8].to_int())
      let high = noise_lattice(cell + 1L, stream, keys[8].to_int())
      sums[axis] += (low + mul_round(weight, high - low)) / scale
    }
  }
  Vec3L::{
    x: keys[0] + mul_wide(keys[3], sums[0].to_int64()),
    y: keys[1] + mul_wide(keys[4], sums[1].to_int64()),
    z: keys[2] + mul_wide(keys[5], sums[2].to_int64()),
  }
}

///|
// Value noise whose lattice comes back round with a loop of the track: the
// phase is the moment through the frequency directly, with no seconds in
// between to truncate, and the cell is read modulo the cells a loop holds (a
// whole number, which the track was checked for). So the last tick of a loop
// and the first of the next are one step of the noise apart, in value and in
// slope alike, and nothing is faded over
fn track_periodic_noise(
  keys : FixedArray[Int64],
  moment : Int32,
  length : Int32,
) -> Vec3L {
  let rate = TICK_RATE.to_int64()
  let phase = moment.to_int64() * keys[6] / rate
  let cells = keys[6] * length.to_int64() / (rate * 65536L)
  let sums = [0, 0, 0]
  for octave in 0..<keys[7].to_int() {
    let expanded = phase << octave
    let count = cells << octave
    let cell = (expanded >> 16) % count
    let fraction = (expanded & 0xFFFFL).to_int()
    let weight = mul_round(
      mul_round(fraction, fraction),
      3 * ONE - 2 * fraction,
    )
    let scale = 1 << octave
    for axis in 0..<3 {
      let stream = axis * 977 + octave * 131 + 1
      let low = noise_lattice(cell, stream, keys[8].to_int())
      let high = noise_lattice((cell + 1L) % count, stream, keys[8].to_int())
      sums[axis] += (low + mul_round(weight, high - low)) / scale
    }
  }
  Vec3L::{
    x: keys[0] + mul_wide(keys[3], sums[0].to_int64()),
    y: keys[1] + mul_wide(keys[4], sums[1].to_int64()),
    z: keys[2] + mul_wide(keys[5], sums[2].to_int64()),
  }
}

///|
fn track_sample(track : Track, tick : Int32) -> Vec3L {
  track_value(track, track_local(track, tick))
}

///|
pub fn World::evaluate(self : World, tick : Int32) -> Unit {
  self.evaluate_kept(tick, true)
}

///|
// the slots whose record a tick can change: the entities the tracks point at,
// and whatever hangs from them, because a parent's motion is its child's. A
// track set on the world itself (the camera, the key light, the ambient
// colour) is not in it. The set follows the tracks alone, so it is read again
// only when they change
pub fn World::frame_animated(self : World) -> FixedArray[Bool] {
  let animated = FixedArray::make(self.used, false)
  let mut found = 0
  for track in self.tracks {
    if track.alive && track.target != WORLD_TARGET {
      let index = self.find_index(track.target)
      if index >= 0 {
        animated[index] = true
        found += 1
      }
    }
  }
  if found == 0 {
    return animated
  }
  // the slot of every entity by its id: a parent is found by it once
  let slots : Map[Int32, Int32] = Map([])
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive {
      slots.set(entity.id, index)
    }
  }
  for index in 0..<self.used {
    let entity = self.entities[index]
    if entity.alive && !animated[index] && entity.parent_id != 0 {
      let mut parent = entity.parent_id
      // a chain is walked up until it meets a track, a root or a parent that
      // is not there; a ring of parents ends the walk after its own length
      let mut steps = 0
      while parent != 0 && steps <= self.used {
        match slots.get(parent) {
          Some(slot) =>
            if animated[slot] {
              animated[index] = true
              parent = 0
            } else {
              parent = self.entities[slot].parent_id
            }
          None => parent = 0
        }
        steps += 1
      }
    }
  }
  animated
}

///|
fn track_combine(
  current : Vec3,
  value : Vec3,
  relative : Bool,
  low : Int32,
  high : Int32,
) -> Vec3 {
  let base = if relative { current } else { Vec3::zero() }
  Vec3::{
    x: clamp(base.x + value.x, low, high),
    y: clamp(base.y + value.y, low, high),
    z: clamp(base.z + value.z, low, high),
  }
}

///|
fn track_combine_scalar(
  current : Int32,
  value : Int32,
  relative : Bool,
  high : Int32,
) -> Int32 {
  clamp((if relative { current } else { 0 }) + value, 0, high)
}

///|
fn material_value(entity : Entity, property : Int32) -> Vec3 {
  if property == TRACK_ROUGHNESS {
    Vec3::{ x: entity.roughness(), y: 0, z: 0, }
  } else if property == TRACK_METALLIC {
    Vec3::{ x: entity.metallic(), y: 0, z: 0, }
  } else if property == TRACK_TRANSMISSION {
    Vec3::{ x: entity.transmission(), y: 0, z: 0, }
  } else if property == TRACK_CLEARCOAT {
    Vec3::{ x: entity.clearcoat(), y: 0, z: 0, }
  } else {
    let channel = fn(word : Int32) -> Int32 { mul_round(word, ONE) / 255 }
    Vec3::{
      x: channel((entity.color() >> 16) & 0xFF),
      y: channel((entity.color() >> 8) & 0xFF),
      z: channel(entity.color() & 0xFF),
    }
  }
}

///|
// where a position track lands: an absolute one names a world place, which
// was kept inside the world when the track was set; a relative one is a
// 32-bit offset added to the pose it is applied to
fn track_place(current : Vec3L, value : Vec3L, relative : Bool) -> Vec3L {
  Vec3L::{
    x: track_clamp((if relative { current.x } else { 0L }) + value.x),
    y: track_clamp((if relative { current.y } else { 0L }) + value.y),
    z: track_clamp((if relative { current.z } else { 0L }) + value.z),
  }
}

///|
fn World::apply_track(self : World, track : Track, value : Vec3L) -> Unit {
  let relative = track.relative
  if track.target == WORLD_TARGET {
    if track.property == TRACK_CAMERA_POSITION {
      self.camera = Camera::{
        ..self.camera,
        position: track_place(self.camera.position, value, relative),
      }
    } else if track.property == TRACK_CAMERA_TARGET {
      self.camera = Camera::{
        ..self.camera,
        target: track_place(self.camera.target, value, relative),
      }
    } else if track.property == TRACK_LIGHT_COLOR {
      let current = Vec3::{
        x: ((self.light_color >> 16) & 0xFF) * ONE / 255,
        y: ((self.light_color >> 8) & 0xFF) * ONE / 255,
        z: (self.light_color & 0xFF) * ONE / 255,
      }
      let next = track_combine(current, value.to_vec(), relative, 0, ONE)
      self.light_color = (mul_round(clamp(next.x, 0, ONE), 255) << 16) |
        (mul_round(clamp(next.y, 0, ONE), 255) << 8) |
        mul_round(clamp(next.z, 0, ONE), 255)
    } else if track.property == TRACK_AMBIENT_COLOR {
      let current = Vec3::{
        x: ((self.ambient_color >> 16) & 0xFF) * ONE / 255,
        y: ((self.ambient_color >> 8) & 0xFF) * ONE / 255,
        z: (self.ambient_color & 0xFF) * ONE / 255,
      }
      let next = track_combine(current, value.to_vec(), relative, 0, ONE)
      self.ambient_color = (mul_round(clamp(next.x, 0, ONE), 255) << 16) |
        (mul_round(clamp(next.y, 0, ONE), 255) << 8) |
        mul_round(clamp(next.z, 0, ONE), 255)
    } else {
      self.light_position = track_place(self.light_position, value, relative)
    }
    return
  }
  let index = self.find_index(track.target)
  if index < 0 {
    return
  }
  let entity = self.entities[index]
  if track.property == TRACK_POSITION {
    // a wrapped axis is measured from the pose the entity was authored in,
    // which pass 0 may already have replaced and pass 1 adds to
    let authored = self.launch[index]
    let current = entity.position
    let place = fn(
      now : Int64,
      rest : Int64,
      value : Int64,
      period : Int32,
    ) -> Int64 {
      if period == 0 {
        track_clamp((if relative { now } else { 0L }) + value)
      } else if relative {
        track_clamp(now + track_wrap_about(0L, value, period))
      } else {
        track_clamp(track_wrap_about(rest, value, period))
      }
    }
    self.entities[index] = Entity::{
      ..entity,
      position: Vec3L::{
        x: place(current.x, authored.x, value.x, track.wrap.x),
        y: place(current.y, authored.y, value.y, track.wrap.y),
        z: place(current.z, authored.z, value.z, track.wrap.z),
      },
    }
  } else if track.property == TRACK_SCALE {
    self.entities[index] = Entity::{
      ..entity,
      scale: track_combine(
        entity.scale(),
        value.to_vec(),
        relative,
        1,
        16 * ONE,
      ),
    }
  } else if track.property == TRACK_ROTATION {
    // an angle track keeps turning past one revolution: the entity receives the
    // same orientation it names, brought back into [-pi, pi)
    let reach = if track.angles { TRACK_ANGLE_LIMIT } else { MAX_COORD }
    let combined = track_combine(
      entity.rotation(),
      value.to_vec(),
      relative,
      -reach,
      reach,
    )
    self.entities[index] = Entity::{
      ..entity,
      rotation: if track.angles {
        Vec3::{
          x: track_wrap_angle(combined.x),
          y: track_wrap_angle(combined.y),
          z: track_wrap_angle(combined.z),
        }
      } else {
        combined
      },
    }
  } else if track.property == TRACK_UV_OFFSET {
    let offset = track_combine(
      Vec3::{ x: entity.uv_offset_x, y: entity.uv_offset_y, z: 0, },
      value.to_vec(),
      relative,
      -16 * ONE,
      16 * ONE,
    )
    self.entities[index] = Entity::{
      ..entity,
      uv_offset_x: offset.x,
      uv_offset_y: offset.y,
    }
  } else if track_material_property(track.property) {
    let combined = if relative {
      let current = material_value(entity, track.property)
      Vec3::{
        x: clamp(current.x + value.x.to_int(), 0, ONE),
        y: clamp(current.y + value.y.to_int(), 0, ONE),
        z: clamp(current.z + value.z.to_int(), 0, ONE),
      }
    } else {
      value.to_vec()
    }
    self.entities[index] = apply_material_track(
      entity,
      track.property,
      combined,
    )
  } else if track.property == TRACK_LAMP_INTENSITY {
    if self.lamps[index].alive() {
      self.lamps[index] = Lamp::{
        ..self.lamps[index],
        intensity: track_combine_scalar(
          self.lamps[index].intensity(),
          value.x.to_int(),
          relative,
          8 * ONE,
        ),
      }
    }
  } else if track.property == TRACK_SCATTER_ITERATIONS ||
    track.property == TRACK_SCATTER_DIFFUSIVITY {
    let field = self.scatters[index]
    if field.alive() {
      let iterations = track.property == TRACK_SCATTER_ITERATIONS
      let authored = if iterations {
        field.iterations * ONE
      } else {
        field.diffusivity
      }
      let limit = if iterations { MAX_SCATTER_ITERATIONS * ONE } else { ONE }
      let combined = track_combine_scalar(
        authored,
        value.x.to_int(),
        relative,
        limit,
      )
      self.scatters[index] = Scatter::{
        ..field,
        iterations: if iterations {
          combined / ONE
        } else {
          field.iterations
        },
        diffusivity: if iterations {
          field.diffusivity
        } else {
          combined
        },
      }
    }
  } else if track.property == TRACK_OPACITY {
    self.entities[index] = Entity::{
      ..entity,
      opacity: track_combine_scalar(
        entity.opacity(),
        value.x.to_int(),
        relative,
        ONE,
      ),
    }
  } else {
    self.entities[index] = Entity::{
      ..entity,
      emissive: track_combine_scalar(
        entity.emissive(),
        value.x.to_int(),
        relative,
        4 * ONE,
      ),
    }
  }
}

///|
// the pose an entity's emitter launches from at a tick: its authored pose plus
// what the tracks put on it then, in the anchor frame where particles fly
pub fn World::launch_pose(
  self : World,
  index : Int32,
  tick : Int32,
) -> (Vec3, Vec3) {
  if self.launch_state[index] == 0 {
    let still = self.entities[index].rotation()
    return (self.entity_anchored(index), still)
  }
  let mut position = self.launch[index]
  let mut rotation = self.launch_turn[index]
  if self.launch_state[index] == 2 {
    let id = self.entities[index].id()
    for pass in 0..<2 {
      for track in self.tracks {
        if track.alive &&
          track.target == id &&
          track.relative == (pass == 1) &&
          (track.property == TRACK_POSITION || track.property == TRACK_ROTATION) {
          let value = track_sample(track, tick)
          if track.property == TRACK_POSITION {
            position = track_place(position, value, track.relative)
          } else {
            rotation = track_combine(
              rotation,
              value.to_vec(),
              track.relative,
              -MAX_COORD,
              MAX_COORD,
            )
          }
        }
      }
    }
  }
  (self.anchored(position), rotation)
}

///|
pub fn World::temporal_hash(self : World) -> UInt64 {
  if self.temporal_valid {
    return self.temporal
  }
  let mut hash = 11_400_714_819_323_198_493UL
  for track in self.tracks {
    if track.alive {
      for
        word in [
          track.id,
          track.target,
          track.property,
          track.kind,
          track.mode,
          track.interp,
          track.start,
          track.length,
          track.offset,
          if track.relative {
            1
          } else {
            0
          },
          track.key_count,
        ] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
      // a track without either switch hashes exactly as it did before them
      if track.angles || track_wraps(track.wrap) {
        hash = hash_u64(
          hash,
          (if track.angles { 1 } else { 0 }).reinterpret_as_uint().to_uint64(),
        )
        hash = hash_vec(hash, track.wrap)
      }
      // a word that fits an Int32 hashes as the one it always was
      for index in 0..<(track.key_count * 4) {
        hash = hash_axis(hash, track.keys[index])
      }
    }
  }
  self.temporal = hash
  self.temporal_valid = true
  hash
}

///|
// every field of an entity as one word: what it adds to the snapshot hash
pub fn Entity::snapshot_hash(self : Entity) -> UInt64 {
  let mut hash = 0x9E3779B97F4A7C15UL
  hash = hash_u64(hash, self.id.reinterpret_as_uint().to_uint64())
  hash = hash_u64(hash, self.shape.reinterpret_as_uint().to_uint64())
  hash = hash_vec_l(hash, self.position)
  hash = hash_vec(hash, self.scale)
  hash = hash_vec(hash, self.rotation)
  for
    word in [
      self.color,
      self.metallic,
      self.roughness,
      self.emissive,
      self.opacity,
      self.transmission,
      self.specular,
      self.opacity_mode,
      self.ao_texture_id,
      self.height_texture_id,
      self.height_scale,
      self.scatter,
      self.shell_edge,
      self.shell_rim,
      self.line_width,
      self.absorption,
      self.pattern,
      self.pattern_scale,
      self.clearcoat,
      self.mesh_id,
      self.texture_id,
      self.normal_texture_id,
      self.roughness_texture_id,
      self.emissive_texture_id,
      self.metallic_texture_id,
      self.parent_id,
      self.uv_scale_x,
      self.uv_scale_y,
      self.uv_offset_x,
      self.uv_offset_y,
    ] {
    hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
  }
  if self.ior != IOR_DEFAULT {
    hash = hash_u64(hash, self.ior.reinterpret_as_uint().to_uint64())
  }
  if self.shading != SHADING_PBR {
    hash = hash_u64(hash, self.shading.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, self.toon_softness.reinterpret_as_uint().to_uint64())
  }
  if self.outline_width > 0 {
    hash = hash_u64(hash, self.outline_width.reinterpret_as_uint().to_uint64())
    hash = hash_u64(hash, self.outline_color.reinterpret_as_uint().to_uint64())
  }
  if self.anisotropy > 0 {
    hash = hash_u64(hash, self.anisotropy.reinterpret_as_uint().to_uint64())
    if self.anisotropy_rotation != 0 {
      hash = hash_u64(
        hash,
        self.anisotropy_rotation.reinterpret_as_uint().to_uint64(),
      )
    }
  }
  if self.light_ramp_texture_id > 0 {
    hash = hash_u64(
      hash,
      self.light_ramp_texture_id.reinterpret_as_uint().to_uint64(),
    )
  }
  // a last mix, so that the words are well spread before they are summed
  hash_u64(hash, 0x517CC1B727220A95UL)
}

///|
// the entities of a world as one word: the hash of every alive one, summed,
// so that the order of the slots is not in it
pub fn World::entities_hash(self : World) -> UInt64 {
  let mut sum = 0UL
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    if entity.alive {
      sum = sum ^ entity.snapshot_hash()
    }
  }
  sum
}

///|
pub fn World::snapshot_hash(self : World, tick : Int32) -> UInt64 {
  self.snapshot_finish(self.entities_hash(), tick)
}

///|
// the snapshot hash of a world whose entities were hashed before (Plan 62):
// `slots` holds what each slot added then. The slots a tick may change are
// hashed again, and every slot when `fresh` says the authored world changed
// since. The hash is the same as the plain one's, word for word
pub fn World::snapshot_hash_kept(
  self : World,
  tick : Int32,
  slots : FixedArray[UInt64],
  animated : FixedArray[Bool],
  fresh : Bool,
) -> UInt64 {
  let mut sum = 0UL
  for slot in 0..<self.used {
    let entity = self.entities[slot]
    if entity.alive {
      if fresh || animated[slot] {
        slots[slot] = entity.snapshot_hash()
      }
      sum = sum ^ slots[slot]
    }
  }
  self.snapshot_finish(sum, tick)
}

///|
// the snapshot hash from its parts: the scalars, the entities as one word,
// then the tables, the fields as a tick evaluates them, the particles and the
// simulation, in the order they were always taken in
fn World::snapshot_finish(
  self : World,
  entities : UInt64,
  tick : Int32,
) -> UInt64 {
  let mut hash = self.scalars_hash()
  hash = hash_u64(hash, 1UL)
  hash = hash_u64(hash, entities)
  let mut tracks = 0
  for track in self.tracks {
    if track.alive {
      tracks += 1
    }
  }
  if tracks > 0 {
    hash = hash_u64(hash, self.temporal_hash())
  }
  if self.emitter_count() > 0 {
    hash = hash_u64(hash, self.emitter_hash())
  }
  if self.collider_count() > 0 {
    hash = hash_u64(hash, self.collider_hash())
  }
  if self.lamp_count() > 0 {
    hash = hash_u64(hash, self.lamp_hash())
  }
  if self.scatter_count() > 0 {
    hash = hash_u64(hash, self.scatter_hash())
  }
  if self.space_time.alive || self.celestial.alive {
    hash = hash_u64(hash, self.structure_hash())
  }
  for field in self.scatters {
    if field.alive() {
      hash = hash_u64(hash, field.iterations.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, field.diffusivity.reinterpret_as_uint().to_uint64())
      if field.anisotropy != 0 {
        hash = hash_u64(
          hash,
          field.anisotropy.reinterpret_as_uint().to_uint64(),
        )
      }
      if field.light_steps != 0 {
        hash = hash_u64(
          hash,
          field.light_steps.reinterpret_as_uint().to_uint64(),
        )
      }
    }
  }
  if self.emitter_count() > 0 {
    hash = hash_u64(hash, self.particle_hash(tick))
  }
  match self.sim_state {
    Some(sim) => hash = hash_u64(hash, sim.digest())
    None => ()
  }
  hash
}

///|
test "the snapshot hash moves with every field of an entity and every scalar of the world, and comes back when the field does" {
  let world = World::new()
  world.reset(11U)
  let first = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: ONE, y: ONE, z: 0, },
    Vec3::{ x: ONE, y: ONE, z: ONE, },
    Vec3::zero(),
    0x336699,
  )
  ignore(
    world.spawn(
      SHAPE_CUBE,
      Vec3::{ x: -ONE, y: ONE, z: ONE, },
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0x224488,
    ),
  )
  let index = world.index_of(first)
  assert_true(index >= 0)
  let before = world.snapshot_hash(5)
  let touched : Array[String] = []
  // one field of the first entity set to another value: the hash has to move,
  // and to come back with the field
  let field = fn(name : String, edit : (Entity) -> Entity) -> Unit raise {
    let entity = world.entities[index]
    world.entities[index] = edit(entity)
    assert_not_eq(world.snapshot_hash(5), before)
    world.entities[index] = entity
    assert_eq(world.snapshot_hash(5), before)
    touched.push(name)
  }
  field("id", fn(entity : Entity) { Entity::{ ..entity, id: entity.id + 1, } })
  field("shape", fn(entity : Entity) {
    Entity::{ ..entity, shape: SHAPE_TORUS, }
  })
  field("position", fn(entity : Entity) {
    Entity::{
      ..entity,
      position: Vec3L::{ x: (2 * ONE).to_int64(), y: ONE.to_int64(), z: 0L, },
    }
  })
  field("scale", fn(entity : Entity) {
    Entity::{ ..entity, scale: Vec3::{ x: 2 * ONE, y: ONE, z: ONE, }, }
  })
  field("rotation", fn(entity : Entity) {
    Entity::{ ..entity, rotation: Vec3::{ x: 0, y: ONE, z: 0, }, }
  })
  field("color", fn(entity : Entity) { Entity::{ ..entity, color: 0x112233, } })
  field("metallic", fn(entity : Entity) { Entity::{ ..entity, metallic: ONE, } })
  field("roughness", fn(entity : Entity) { Entity::{ ..entity, roughness: 0, } })
  field("emissive", fn(entity : Entity) { Entity::{ ..entity, emissive: ONE, } })
  field("opacity", fn(entity : Entity) {
    Entity::{ ..entity, opacity: ONE / 2, }
  })
  field("transmission", fn(entity : Entity) {
    Entity::{ ..entity, transmission: ONE / 2, }
  })
  field("ior", fn(entity : Entity) { Entity::{ ..entity, ior: 2 * ONE, } })
  field("specular", fn(entity : Entity) { Entity::{ ..entity, specular: 0, } })
  field("opacity_mode", fn(entity : Entity) {
    Entity::{ ..entity, opacity_mode: 2, }
  })
  field("ao_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, ao_texture_id: 1, }
  })
  field("height_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, height_texture_id: 1, }
  })
  field("height_scale", fn(entity : Entity) {
    Entity::{ ..entity, height_scale: ONE / 4, }
  })
  field("scatter", fn(entity : Entity) {
    Entity::{ ..entity, scatter: ONE / 2, }
  })
  field("shell_edge", fn(entity : Entity) {
    Entity::{ ..entity, shell_edge: ONE, }
  })
  field("shell_rim", fn(entity : Entity) {
    Entity::{ ..entity, shell_rim: ONE, }
  })
  field("line_width", fn(entity : Entity) {
    Entity::{ ..entity, line_width: 4 * ONE, }
  })
  field("shading", fn(entity : Entity) {
    Entity::{ ..entity, shading: SHADING_TOON, }
  })
  field("toon_softness", fn(entity : Entity) {
    Entity::{ ..entity, shading: SHADING_TOON, toon_softness: ONE / 4, }
  })
  field("outline_width", fn(entity : Entity) {
    Entity::{ ..entity, outline_width: 4 * ONE, outline_color: 0xFFFFFF, }
  })
  field("outline_color", fn(entity : Entity) {
    Entity::{ ..entity, outline_width: 4 * ONE, outline_color: 0x123456, }
  })
  field("anisotropy", fn(entity : Entity) {
    Entity::{ ..entity, anisotropy: ONE / 2, }
  })
  field("anisotropy_rotation", fn(entity : Entity) {
    Entity::{ ..entity, anisotropy: ONE / 2, anisotropy_rotation: ONE / 4, }
  })
  field("light_ramp_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, light_ramp_texture_id: 1, }
  })
  field("absorption", fn(entity : Entity) {
    Entity::{ ..entity, absorption: ONE / 2, }
  })
  field("pattern", fn(entity : Entity) { Entity::{ ..entity, pattern: 1, } })
  field("pattern_scale", fn(entity : Entity) {
    Entity::{ ..entity, pattern_scale: 2 * ONE, }
  })
  field("clearcoat", fn(entity : Entity) {
    Entity::{ ..entity, clearcoat: ONE, }
  })
  field("mesh_id", fn(entity : Entity) { Entity::{ ..entity, mesh_id: 1, } })
  field("texture_id", fn(entity : Entity) {
    Entity::{ ..entity, texture_id: 1, }
  })
  field("normal_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, normal_texture_id: 1, }
  })
  field("roughness_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, roughness_texture_id: 1, }
  })
  field("emissive_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, emissive_texture_id: 1, }
  })
  field("metallic_texture_id", fn(entity : Entity) {
    Entity::{ ..entity, metallic_texture_id: 1, }
  })
  field("parent_id", fn(entity : Entity) { Entity::{ ..entity, parent_id: 2, } })
  field("uv_scale_x", fn(entity : Entity) {
    Entity::{ ..entity, uv_scale_x: 2 * ONE, }
  })
  field("uv_scale_y", fn(entity : Entity) {
    Entity::{ ..entity, uv_scale_y: 2 * ONE, }
  })
  field("uv_offset_x", fn(entity : Entity) {
    Entity::{ ..entity, uv_offset_x: ONE / 4, }
  })
  field("uv_offset_y", fn(entity : Entity) {
    Entity::{ ..entity, uv_offset_y: ONE / 4, }
  })
  // every field of an entity but `alive`: a field added to the entity is
  // added here and to Entity::snapshot_hash
  assert_eq(touched.length(), 43)
  // a deleted entity is gone from it
  let whole = world.copy()
  assert_eq(world.delete_entity(first), ERR_NONE)
  let base = world.snapshot_hash(5)
  assert_not_eq(base, before)
  // the scalars, one at a time, put back after each
  let scalars : Array[String] = []
  let scalar = fn(
    name : String,
    edit : (World) -> Unit,
    undo : (World) -> Unit,
  ) -> Unit raise {
    edit(world)
    assert_not_eq(world.snapshot_hash(5), base, msg=name)
    undo(world)
    assert_eq(world.snapshot_hash(5), base, msg=name)
    scalars.push(name)
  }
  scalar("seed", fn(w : World) { w.seed = 12U }, fn(w : World) { w.seed = 11U })
  scalar("sequence", fn(w : World) { w.sequence += 1 }, fn(w : World) {
    w.sequence -= 1
  })
  scalar(
    "camera",
    fn(w : World) {
      w.camera = Camera::{
        position: Vec3L::zero(),
        target: Vec3L::zero(),
        focal: ONE,
      }
    },
    fn(w : World) { w.camera = whole.camera },
  )
  scalar(
    "light position",
    fn(w : World) {
      w.light_position = Vec3L::{
        x: ONE.to_int64(),
        y: (2 * ONE).to_int64(),
        z: (3 * ONE).to_int64(),
      }
    },
    fn(w : World) { w.light_position = whole.light_position },
  )
  scalar("light colour", fn(w : World) { w.light_color = 0x123456 }, fn(
    w : World,
  ) {
    w.light_color = whole.light_color
  })
  scalar("exposure", fn(w : World) { w.exposure = 2 * ONE }, fn(w : World) {
    w.exposure = whole.exposure
  })
  scalar("ambient colour", fn(w : World) { w.ambient_color = 0x123456 }, fn(
    w : World,
  ) {
    w.ambient_color = whole.ambient_color
  })
  scalar("ambient intensity", fn(w : World) { w.ambient_intensity = 0 }, fn(
    w : World,
  ) {
    w.ambient_intensity = whole.ambient_intensity
  })
  scalar("haze", fn(w : World) { w.haze = ONE / 2 }, fn(w : World) {
    w.haze = whole.haze
  })
  scalar("aperture", fn(w : World) { w.aperture = ONE / 2 }, fn(w : World) {
    w.aperture = whole.aperture
  })
  scalar("auto_exposure", fn(w : World) { w.auto_exposure = ONE / 2 }, fn(
    w : World,
  ) {
    w.auto_exposure = whole.auto_exposure
  })
  // and the rest of them
  scalar("ao strength", fn(w : World) { w.ao_strength = ONE }, fn(w : World) {
    w.ao_strength = whole.ao_strength
  })
  scalar("ao radius", fn(w : World) { w.ao_radius = ONE }, fn(w : World) {
    w.ao_radius = whole.ao_radius
  })
  scalar("bloom strength", fn(w : World) { w.bloom_strength = ONE }, fn(
    w : World,
  ) {
    w.bloom_strength = whole.bloom_strength
  })
  scalar("bloom threshold", fn(w : World) { w.bloom_threshold = ONE }, fn(
    w : World,
  ) {
    w.bloom_threshold = whole.bloom_threshold
  })
  scalar("grade saturation", fn(w : World) { w.grade_saturation = 0 }, fn(
    w : World,
  ) {
    w.grade_saturation = whole.grade_saturation
  })
  scalar("grade contrast", fn(w : World) { w.grade_contrast = 0 }, fn(
    w : World,
  ) {
    w.grade_contrast = whole.grade_contrast
  })
  scalar("grade vignette", fn(w : World) { w.grade_vignette = ONE }, fn(
    w : World,
  ) {
    w.grade_vignette = whole.grade_vignette
  })
  scalar("grade lift", fn(w : World) { w.grade_lift = ONE }, fn(w : World) {
    w.grade_lift = whole.grade_lift
  })
  scalar("grade gamma", fn(w : World) { w.grade_gamma = 2 * ONE }, fn(
    w : World,
  ) {
    w.grade_gamma = whole.grade_gamma
  })
  scalar("grade gain", fn(w : World) { w.grade_gain = 2 * ONE }, fn(w : World) {
    w.grade_gain = whole.grade_gain
  })
  scalar("grade tone", fn(w : World) { w.grade_tone = 1 }, fn(w : World) {
    w.grade_tone = whole.grade_tone
  })
  scalar("sky strength", fn(w : World) { w.sky_strength = ONE }, fn(w : World) {
    w.sky_strength = whole.sky_strength
  })
  scalar("shadow softness", fn(w : World) { w.shadow_softness = ONE }, fn(
    w : World,
  ) {
    w.shadow_softness = whole.shadow_softness
  })
  scalar("ssr strength", fn(w : World) { w.ssr_strength = ONE }, fn(w : World) {
    w.ssr_strength = whole.ssr_strength
  })
  scalar("ambient model", fn(w : World) { w.ambient_model = 1 }, fn(w : World) {
    w.ambient_model = whole.ambient_model
  })
  scalar("lamp shadows", fn(w : World) { w.lamp_shadows = ONE }, fn(w : World) {
    w.lamp_shadows = whole.lamp_shadows
  })
  scalar("sky background", fn(w : World) { w.sky_background = ONE }, fn(
    w : World,
  ) {
    w.sky_background = whole.sky_background
  })
  scalar("star field", fn(w : World) { w.star_field = 1 }, fn(w : World) {
    w.star_field = whole.star_field
  })
  // every scalar of the world but the ones no command sets (next_id, the
  // last spawned, the last error, the query), the anchor, and the camera's
  // focal length: that one is left out by a recorded decision (the hash
  // spec, §3; the plan hash names it), and this pins it as it is
  assert_eq(scalars.length(), 29)
  let authored = world.state_hash()
  world.camera = Camera::{ ..world.camera, focal: 2 * ONE, }
  assert_eq(world.snapshot_hash(5), base)
  assert_eq(world.state_hash(), authored)
  world.camera = whole.camera
  // the knob of a feature that is off is not in it (the rule of words that
  // join only when they are not the default): the focus with no aperture,
  // the distance of haze that is off
  world.aperture = ONE / 2
  let open = world.snapshot_hash(5)
  world.focus = 2 * ONE
  assert_not_eq(world.snapshot_hash(5), open)
  world.focus = whole.focus
  world.aperture = whole.aperture
  assert_eq(world.snapshot_hash(5), base)
  world.haze_distance = 2 * ONE
  assert_eq(world.snapshot_hash(5), base)
  world.haze = ONE / 2
  let hazy = world.snapshot_hash(5)
  world.haze_distance = whole.haze_distance
  assert_not_eq(world.snapshot_hash(5), hazy)
  world.haze = whole.haze
  assert_eq(world.snapshot_hash(5), base)
  // what hangs on an entity: a track, a lamp, a collider
  let second = world.last_spawned()
  let keys = FixedArray::make(8, 0)
  keys[1] = 2 * ONE
  keys[4] = 60
  keys[5] = 3 * ONE
  assert_eq(
    world.set_track(
      1,
      second,
      TRACK_POSITION,
      TRACK_KEYS,
      TRACK_CLAMP,
      TRACK_LINEAR,
      0,
      60,
      0,
      false,
      keys,
      2,
    ),
    ERR_NONE,
  )
  assert_not_eq(world.snapshot_hash(5), base)
  let tracked = world.snapshot_hash(5)
  assert_eq(world.set_lamp(second, 0xFFE0B0, ONE), ERR_NONE)
  assert_not_eq(world.snapshot_hash(5), tracked)
  let lamped = world.snapshot_hash(5)
  assert_eq(world.set_collider(second, COLLIDER_BOX, COLLIDER_STATIC), ERR_NONE)
  assert_not_eq(world.snapshot_hash(5), lamped)
  // a tick moves what the track names: the evaluated pose is in it
  let moved = world.copy()
  moved.evaluate(20)
  let still = world.copy()
  still.evaluate(19)
  assert_not_eq(moved.snapshot_hash(20), still.snapshot_hash(19))
  assert_eq(moved.snapshot_hash(20), moved.snapshot_hash(20))
}

///|
// the central difference over one tick, in units per second, held at the ends
// of the 32-bit frame; a turning angle track can cross many radians in a tick,
// so the product is taken in 64 bits
fn track_velocity(ahead : Int64, behind : Int64) -> Int32 {
  track_narrow((ahead - behind) * TICK_RATE.to_int64() / 2L)
}

///|
// the same difference for an angle, taken the short way round: a track that
// turns a whole circle reads one speed across the seam where its value comes
// back to where it started. Faster than half a turn in two ticks an angle
// aliases, as any angle read at a tick does
fn track_angular_velocity(ahead : Int64, behind : Int64) -> Int32 {
  track_narrow(track_shortest_step(behind, ahead) * TICK_RATE.to_int64() / 2L)
}

///|
pub fn World::track_samples(
  self : World,
  tick : Int32,
  output : FixedArray[Int32],
) -> Int32 {
  let mut count = 0
  for track in self.tracks {
    if !track.alive {
      continue
    }
    let base = count * TRACK_SAMPLE_WORDS
    if base + TRACK_SAMPLE_WORDS > output.length() {
      return count
    }
    let value = track_sample(track, tick)
    let ahead = track_sample(track, tick + 1)
    let behind = track_sample(track, tick - 1)
    output[base] = track.id
    output[base + 1] = track.target
    output[base + 2] = track.property
    output[base + 3] = track.kind
    // the value as three Int64, a low and a high word each: a place comes
    // back as it is in the world, any other word with a zero or a minus one
    output[base + 4] = track_low(value.x)
    output[base + 5] = track_high(value.x)
    output[base + 6] = track_low(value.y)
    output[base + 7] = track_high(value.y)
    output[base + 8] = track_low(value.z)
    output[base + 9] = track_high(value.z)
    // a rotation's speed is angular: the difference of its values is taken
    // the short way round
    output[base + 10] = if track.property == TRACK_ROTATION {
      track_angular_velocity(ahead.x, behind.x)
    } else {
      track_velocity(ahead.x, behind.x)
    }
    output[base + 11] = if track.property == TRACK_ROTATION {
      track_angular_velocity(ahead.y, behind.y)
    } else {
      track_velocity(ahead.y, behind.y)
    }
    output[base + 12] = if track.property == TRACK_ROTATION {
      track_angular_velocity(ahead.z, behind.z)
    } else {
      track_velocity(ahead.z, behind.z)
    }
    output[base + 13] = track_local(track, tick)
    output[base + 14] = track_loop_index(track, tick)
    output[base + 15] = if track.relative { 1 } else { 0 }
    count += 1
  }
  count
}
