///|
pub const MAX_TRACKS : Int32 = 128

///|
pub const MAX_TRACK_KEYS : Int32 = 1024

///|
// the keys of a track that holds none, shared by every empty track: a world
// and every copy of it hold no key storage until a track is set
let track_no_keys : FixedArray[Int32] = FixedArray::make(0, 0)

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
pub const TRACK_SAMPLE_WORDS : Int32 = 13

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
  keys : FixedArray[Int32]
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
// a value on a wrapped axis, brought back to within half a period of the
// reference it is measured from
fn track_wrap_about(reference : Int32, value : Int32, period : Int32) -> Int32 {
  if period == 0 {
    return value
  }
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
// the bound a track's value has to meet: the property's own, unless the track
// is periodic, in which case a rotation may turn many times and a wrapped axis
// may run two worlds wide
fn track_bound_valid(
  angles : Bool,
  wrap : Vec3,
  relative : Bool,
  property : Int32,
  x : Int32,
  y : Int32,
  z : Int32,
) -> Bool {
  if angles {
    abs_int(x) <= TRACK_ANGLE_LIMIT &&
    abs_int(y) <= TRACK_ANGLE_LIMIT &&
    abs_int(z) <= TRACK_ANGLE_LIMIT
  } else if track_wraps(wrap) {
    let bound = fn(value : Int32, period : Int32) -> Bool {
      abs_int(value) <= (if period == 0 { MAX_COORD } else { 2 * MAX_COORD })
    }
    bound(x, wrap.x) && bound(y, wrap.y) && bound(z, wrap.z)
  } else {
    track_range_valid(relative, property, x, y, z)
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
fn track_orbit_valid(keys : FixedArray[Int32], wrap : Vec3) -> Bool {
  let centre = Vec3::{ x: keys[0], y: keys[1], z: keys[2], }
  let reach_x = abs_int(keys[0]) + abs_int(keys[3])
  let reach_z = abs_int(keys[2]) + abs_int(keys[4])
  let reach = fn(period : Int32) -> Int32 {
    if period == 0 {
      MAX_COORD
    } else {
      2 * MAX_COORD
    }
  }
  keys[3] >= 0 &&
  keys[4] >= 0 &&
  abs_int(centre.y) <= reach(wrap.y) &&
  reach_x <= reach(wrap.x) &&
  reach_z <= reach(wrap.z) &&
  keys[5] > 0 &&
  keys[6] >= -MAX_TICK &&
  keys[6] <= MAX_TICK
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
      kind != TRACK_NOISE
    ) ||
    (mode != TRACK_CLAMP && mode != TRACK_LOOP && mode != TRACK_PINGPONG) ||
    (interp != TRACK_LINEAR && interp != TRACK_SMOOTH) ||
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
    if key_count != 2 || !track_orbit_valid(keys, wrap) {
      return self.fail(ERR_INVALID_VALUE)
    }
  } else if kind == TRACK_KEYS {
    for index in 0..<key_count {
      let base = index * 4
      let tick = keys[base]
      if tick < 0 ||
        tick > length ||
        (index > 0 && tick <= keys[base - 4]) ||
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
  if kind == TRACK_NOISE &&
    (
      key_count != 3 ||
      !track_noise_valid(keys, property, relative, angles, wrap)
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if target != WORLD_TARGET && self.find_index(target) < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  if target != WORLD_TARGET && track_wraps(wrap) {
    // what wraps comes back within half a period of where it was authored,
    // so that half period has to fit inside the world
    let authored = self.entity_anchored(self.find_index(target))
    if abs_int(authored.x) + wrap.x / 2 > MAX_COORD ||
      abs_int(authored.y) + wrap.y / 2 > MAX_COORD ||
      abs_int(authored.z) + wrap.z / 2 > MAX_COORD {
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
  let stored = FixedArray::make(key_count * 4, 0)
  for index in 0..<(key_count * 4) {
    stored[index] = keys[index]
  }
  self.tracks[id - 1] = Track::{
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
fn track_key(keys : FixedArray[Int32], base : Int32) -> Vec3 {
  Vec3::{ x: keys[base + 1], y: keys[base + 2], z: keys[base + 3], }
}

///|
fn track_blend(a : Int32, b : Int32, fraction : Int32) -> Int32 {
  a + mul_round(fraction, b - a)
}

///|
fn track_smooth(fraction : Int32) -> Int32 {
  let square = mul_round(fraction, fraction)
  mul_round(square, 3 * ONE - 2 * fraction)
}

///|
fn track_orbit(keys : FixedArray[Int32], moment : Int32) -> Vec3 {
  let period = keys[5]
  let step = (moment + keys[6]) % period
  let step = if step < 0 { step + period } else { step }
  let angle = (step.to_int64() * TAU.to_int64() / period.to_int64()).to_int()
  let along = mul_round(keys[3], cos_q(angle))
  let across = mul_round(keys[4], sin_q(angle))
  let turn = keys[7]
  let cos_turn = cos_q(turn)
  let sin_turn = sin_q(turn)
  Vec3::{
    x: keys[0] + mul_round(along, cos_turn) - mul_round(across, sin_turn),
    y: keys[1],
    z: keys[2] + mul_round(along, sin_turn) + mul_round(across, cos_turn),
  }
}

///|
fn track_value(track : Track, moment : Int32) -> Vec3 {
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
  let count = track.key_count
  let last = (count - 1) * 4
  if count == 1 || moment <= track.keys[0] {
    return track_key(track.keys, 0)
  }
  if moment >= track.keys[last] {
    return track_key(track.keys, last)
  }
  // the keys' ticks rise strictly, so the segment is the one found by halving:
  // `low` is always a key at or before the moment and `high` one after it
  let mut low = 0
  let mut high = count - 1
  while high - low > 1 {
    let middle = (low + high) / 2
    if track.keys[middle * 4] <= moment {
      low = middle
    } else {
      high = middle
    }
  }
  let base = low * 4
  let span = track.keys[base + 4] - track.keys[base]
  let mut fraction = ((
    ((moment - track.keys[base]).to_int64() << 16) + (span.to_int64() >> 1)
  ) /
  span.to_int64()).to_int()
  if track.interp == TRACK_SMOOTH {
    fraction = track_smooth(fraction)
  }
  Vec3::{
    x: track_blend(track.keys[base + 1], track.keys[base + 5], fraction),
    y: track_blend(track.keys[base + 2], track.keys[base + 6], fraction),
    z: track_blend(track.keys[base + 3], track.keys[base + 7], fraction),
  }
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
fn exp_neg_q(x : Int32) -> Int32 {
  if x >= 12 * ONE {
    return 0
  }
  let steps = 1 + x / (ONE / 2)
  let u = x / steps
  let mut term = ONE
  let mut sum = ONE
  for degree in 1..<=5 {
    term = (mul_round(term, u) + degree / 2) / degree
    sum += if degree % 2 == 1 { -term } else { term }
  }
  let mut result = sum
  for _ in 1..<steps {
    result = mul_round(result, sum)
  }
  result
}

///|
fn sqrt_q(value : Int32) -> Int32 {
  if value <= 0 {
    0
  } else {
    isqrt(value.to_int64() * 65536L).to_int()
  }
}

///|
fn track_spring_valid(
  keys : FixedArray[Int32],
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  let from = Vec3::{ x: keys[0], y: keys[1], z: keys[2], }
  let to = Vec3::{ x: keys[3], y: keys[4], z: keys[5], }
  track_bound_valid(angles, wrap, relative, property, from.x, from.y, from.z) &&
  track_bound_valid(angles, wrap, relative, property, to.x, to.y, to.z) &&
  (
    keys[7] >= ONE ||
    track_bound_valid(
      angles,
      wrap,
      relative,
      property,
      2 * to.x - from.x,
      2 * to.y - from.y,
      2 * to.z - from.z,
    )
  ) &&
  keys[6] >= ONE / 16 &&
  keys[6] <= 64 * ONE &&
  keys[7] >= 0 &&
  keys[7] <= 4 * ONE
}

///|
fn track_spring(keys : FixedArray[Int32], moment : Int32) -> Vec3 {
  let seconds = moment * ONE / TICK_RATE
  let omega = keys[6]
  let zeta = keys[7]
  let decay = exp_neg_q(mul_round(mul_round(zeta, omega), seconds))
  let mut envelope = mul_round(decay, ONE + mul_round(omega, seconds))
  if zeta < ONE {
    let damped_squared = mul_round(
      mul_round(omega, omega),
      ONE - mul_round(zeta, zeta),
    )
    let damped = sqrt_q(damped_squared)
    if damped > 0 {
      let phase = mul_round(damped, seconds)
      let ratio = (mul_round(zeta, omega).to_int64() *
      65536L /
      damped.to_int64()).to_int()
      envelope = mul_round(decay, cos_q(phase) + mul_round(ratio, sin_q(phase)))
    }
  }
  Vec3::{
    x: keys[3] + mul_round(keys[0] - keys[3], envelope),
    y: keys[4] + mul_round(keys[1] - keys[4], envelope),
    z: keys[5] + mul_round(keys[2] - keys[5], envelope),
  }
}

///|
fn track_noise_valid(
  keys : FixedArray[Int32],
  property : Int32,
  relative : Bool,
  angles : Bool,
  wrap : Vec3,
) -> Bool {
  let base = Vec3::{ x: keys[0], y: keys[1], z: keys[2], }
  let reach_x = 2 * keys[3]
  let reach_y = 2 * keys[4]
  let reach_z = 2 * keys[5]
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
  keys[3] >= 0 &&
  keys[4] >= 0 &&
  keys[5] >= 0 &&
  keys[6] > 0 &&
  keys[6] <= 64 * ONE &&
  keys[7] >= 1 &&
  keys[7] <= 4
}

///|
fn noise_lattice(cell : Int64, stream : Int32, seed : Int32) -> Int32 {
  (noise_hash(cell.to_int(), stream, seed) & 0xFFFF) * 2 - ONE
}

///|
fn track_noise(
  keys : FixedArray[Int32],
  moment : Int32,
  period : Int32,
) -> Vec3 {
  let current = noise_value(keys, moment)
  if period <= 0 || moment * 2 < period {
    return current
  }
  let earlier = noise_value(keys, moment - period)
  let blend = ((moment * 2 - period).to_int64() * 65536L / period.to_int64()).to_int()
  let weight = mul_round(mul_round(blend, blend), 3 * ONE - 2 * blend)
  Vec3::{
    x: current.x + mul_round(weight, earlier.x - current.x),
    y: current.y + mul_round(weight, earlier.y - current.y),
    z: current.z + mul_round(weight, earlier.z - current.z),
  }
}

///|
fn noise_value(keys : FixedArray[Int32], moment : Int32) -> Vec3 {
  let seconds = moment * ONE / TICK_RATE
  let phase = mul_round(seconds, keys[6]).to_int64()
  let sums = [0, 0, 0]
  for octave in 0..<keys[7] {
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
      let low = noise_lattice(cell, stream, keys[8])
      let high = noise_lattice(cell + 1L, stream, keys[8])
      sums[axis] += (low + mul_round(weight, high - low)) / scale
    }
  }
  Vec3::{
    x: keys[0] + mul_round(keys[3], sums[0]),
    y: keys[1] + mul_round(keys[4], sums[1]),
    z: keys[2] + mul_round(keys[5], sums[2]),
  }
}

///|
fn track_sample(track : Track, tick : Int32) -> Vec3 {
  track_value(track, track_local(track, tick))
}

///|
pub fn World::evaluate(self : World, tick : Int32) -> Unit {
  if tick < 0 {
    return
  }
  let tracked = FixedArray::make(MAX_ENTITIES, false)
  for track in self.tracks {
    if track.alive &&
      (track.property == TRACK_POSITION || track.property == TRACK_ROTATION) {
      let index = self.find_index(track.target)
      if index >= 0 {
        tracked[index] = true
      }
    }
  }
  for slot in 0..<MAX_ENTITIES {
    self.launch[slot] = self.entities[slot].position()
    self.launch_turn[slot] = self.entities[slot].rotation()
    self.launch_state[slot] = if tracked[slot] { 2 } else { 1 }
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
// a position track lands in the anchor frame, where its values are written,
// and is kept in the world frame
fn World::track_place(
  self : World,
  current : Vec3L,
  value : Vec3,
  relative : Bool,
) -> Vec3L {
  let base = if relative { self.anchored(current) } else { Vec3::zero() }
  self.placed(Vec3::{
    x: clamp(base.x + value.x, -MAX_COORD, MAX_COORD),
    y: clamp(base.y + value.y, -MAX_COORD, MAX_COORD),
    z: clamp(base.z + value.z, -MAX_COORD, MAX_COORD),
  })
}

///|
fn World::apply_track(self : World, track : Track, value : Vec3) -> Unit {
  let relative = track.relative
  if track.target == WORLD_TARGET {
    if track.property == TRACK_CAMERA_POSITION {
      self.camera = Camera::{
        ..self.camera,
        position: self.track_place(self.camera.position, value, relative),
      }
    } else if track.property == TRACK_CAMERA_TARGET {
      self.camera = Camera::{
        ..self.camera,
        target: self.track_place(self.camera.target, value, relative),
      }
    } else if track.property == TRACK_LIGHT_COLOR {
      let current = Vec3::{
        x: ((self.light_color >> 16) & 0xFF) * ONE / 255,
        y: ((self.light_color >> 8) & 0xFF) * ONE / 255,
        z: (self.light_color & 0xFF) * ONE / 255,
      }
      let next = track_combine(current, value, relative, 0, ONE)
      self.light_color = (mul_round(clamp(next.x, 0, ONE), 255) << 16) |
        (mul_round(clamp(next.y, 0, ONE), 255) << 8) |
        mul_round(clamp(next.z, 0, ONE), 255)
    } else if track.property == TRACK_AMBIENT_COLOR {
      let current = Vec3::{
        x: ((self.ambient_color >> 16) & 0xFF) * ONE / 255,
        y: ((self.ambient_color >> 8) & 0xFF) * ONE / 255,
        z: (self.ambient_color & 0xFF) * ONE / 255,
      }
      let next = track_combine(current, value, relative, 0, ONE)
      self.ambient_color = (mul_round(clamp(next.x, 0, ONE), 255) << 16) |
        (mul_round(clamp(next.y, 0, ONE), 255) << 8) |
        mul_round(clamp(next.z, 0, ONE), 255)
    } else {
      self.light_position = self.track_place(
        self.light_position,
        value,
        relative,
      )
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
    let authored = self.anchored(self.launch[index])
    let current = self.anchored(entity.position)
    let place = fn(
      now : Int32,
      rest : Int32,
      value : Int32,
      period : Int32,
    ) -> Int32 {
      if period == 0 {
        clamp((if relative { now } else { 0 }) + value, -MAX_COORD, MAX_COORD)
      } else if relative {
        clamp(now + track_wrap_about(0, value, period), -MAX_COORD, MAX_COORD)
      } else {
        clamp(track_wrap_about(rest, value, period), -MAX_COORD, MAX_COORD)
      }
    }
    self.entities[index] = Entity::{
      ..entity,
      position: self.placed(Vec3::{
        x: place(current.x, authored.x, value.x, track.wrap.x),
        y: place(current.y, authored.y, value.y, track.wrap.y),
        z: place(current.z, authored.z, value.z, track.wrap.z),
      }),
    }
  } else if track.property == TRACK_SCALE {
    self.entities[index] = Entity::{
      ..entity,
      scale: track_combine(entity.scale(), value, relative, 1, 16 * ONE),
    }
  } else if track.property == TRACK_ROTATION {
    // an angle track keeps turning past one revolution: the entity receives the
    // same orientation it names, brought back into [-pi, pi)
    let reach = if track.angles { TRACK_ANGLE_LIMIT } else { MAX_COORD }
    let combined = track_combine(
      entity.rotation(),
      value,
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
      value,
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
        x: clamp(current.x + value.x, 0, ONE),
        y: clamp(current.y + value.y, 0, ONE),
        z: clamp(current.z + value.z, 0, ONE),
      }
    } else {
      value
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
          value.x,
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
      let combined = track_combine_scalar(authored, value.x, relative, limit)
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
      opacity: track_combine_scalar(entity.opacity(), value.x, relative, ONE),
    }
  } else {
    self.entities[index] = Entity::{
      ..entity,
      emissive: track_combine_scalar(
        entity.emissive(),
        value.x,
        relative,
        4 * ONE,
      ),
    }
  }
}

///|
pub fn World::launch_pose(
  self : World,
  index : Int32,
  tick : Int32,
) -> (Vec3, Vec3) {
  if self.launch_state[index] == 0 {
    let still = self.entities[index].rotation()
    return (self.entity_anchored(index), still)
  }
  let mut position = self.anchored(self.launch[index])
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
            position = track_combine(
              position,
              value,
              track.relative,
              -MAX_COORD,
              MAX_COORD,
            )
          } else {
            rotation = track_combine(
              rotation,
              value,
              track.relative,
              -MAX_COORD,
              MAX_COORD,
            )
          }
        }
      }
    }
  }
  (position, rotation)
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
      for index in 0..<(track.key_count * 4) {
        hash = hash_u64(
          hash,
          track.keys[index].reinterpret_as_uint().to_uint64(),
        )
      }
    }
  }
  self.temporal = hash
  self.temporal_valid = true
  hash
}

///|
pub fn World::snapshot_hash(self : World, tick : Int32) -> UInt64 {
  let mut hash = self.state_hash()
  hash = hash_vec_l(hash, self.camera.position)
  hash = hash_vec_l(hash, self.camera.target)
  hash = hash_vec_l(hash, self.light_position)
  for entity in self.entities {
    if entity.alive {
      hash = hash_u64(hash, entity.id.reinterpret_as_uint().to_uint64())
      hash = hash_vec_l(hash, entity.position)
      hash = hash_vec(hash, entity.scale)
      hash = hash_vec(hash, entity.rotation)
      hash = hash_u64(hash, entity.opacity.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.emissive.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.uv_offset_x.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(
        hash,
        entity.uv_offset_y.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(hash, entity.roughness.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.metallic.reinterpret_as_uint().to_uint64())
      hash = hash_u64(
        hash,
        entity.transmission.reinterpret_as_uint().to_uint64(),
      )
      hash = hash_u64(hash, entity.clearcoat.reinterpret_as_uint().to_uint64())
      hash = hash_u64(hash, entity.color.reinterpret_as_uint().to_uint64())
    }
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
    Some(sim) => hash = hash_u64(hash, sim.digest)
    None => ()
  }
  hash
}

///|
// the central difference over one tick, in units per second; a turning angle
// track can cross many radians in a tick, so the product is taken in 64 bits
fn track_velocity(ahead : Int32, behind : Int32) -> Int32 {
  ((ahead.to_int64() - behind.to_int64()) * TICK_RATE.to_int64() / 2).to_int()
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
    output[base + 4] = value.x
    output[base + 5] = value.y
    output[base + 6] = value.z
    output[base + 7] = track_velocity(ahead.x, behind.x)
    output[base + 8] = track_velocity(ahead.y, behind.y)
    output[base + 9] = track_velocity(ahead.z, behind.z)
    output[base + 10] = track_local(track, tick)
    output[base + 11] = track_loop_index(track, tick)
    output[base + 12] = if track.relative { 1 } else { 0 }
    count += 1
  }
  count
}
