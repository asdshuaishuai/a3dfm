///|
pub const MAX_SCATTERS : Int32 = 2

///|
pub const MAX_SCATTER_RESOLUTION : Int32 = 16

///|
pub const MAX_SCATTER_ITERATIONS : Int32 = 64

///|
pub const SCATTER_CHANNELS : Int32 = 10

///|
pub const SCATTER_HEADER_WORDS : Int32 = 42

///|
pub const MAX_SCATTER_OCTAVES : Int32 = 6

///|
pub const MAX_SCATTER_SCATTER_OCTAVES : Int32 = 4

///|
pub const SCATTER_SOURCE_EMITTER : Int32 = 0

///|
pub const SCATTER_SOURCE_NOISE : Int32 = 1

///|
pub const MAX_SCATTER_LIGHT_STEPS : Int32 = 16

///|
pub const SCATTER_ISOTROPIC : Int32 = 0

///|
pub const SCATTER_ANISOTROPIC : Int32 = 1

///|
pub const SCATTER_ADVECT : Int32 = 2

///|
pub struct Scatter {
  alive : Bool
  resolution : Int32
  iterations : Int32
  diffusivity : Int32
  centre : Vec3
  half_extent : Vec3
  extinction : Int32
  emission : Int32
  operator : Int32
  anisotropy : Int32
  light_steps : Int32
  edge_fade : Int32
  source : Int32
  noise_octaves : Int32
  noise_frequency : Int32
  noise_seed : Int32
  coverage : Int32
  detail : Int32
  warp : Int32
  base_feather : Int32
  density : Int32
  scatter_octaves : Int32
  powder : Int32
  ambient_gradient : Int32
  normal_shading : Int32
  rim : Int32
  receive_shadow : Int32
  cast_shadow : Int32
  carry : Int32
}

///|
pub fn Scatter::empty() -> Scatter {
  Scatter::{
    alive: false,
    resolution: 0,
    iterations: 0,
    diffusivity: 0,
    centre: Vec3::zero(),
    half_extent: Vec3::zero(),
    extinction: 0,
    emission: 0,
    operator: SCATTER_ISOTROPIC,
    anisotropy: 0,
    light_steps: 0,
    edge_fade: 0,
    source: SCATTER_SOURCE_EMITTER,
    noise_octaves: 0,
    noise_frequency: 0,
    noise_seed: 0,
    coverage: 0,
    detail: 0,
    warp: 0,
    base_feather: 0,
    density: 0,
    scatter_octaves: 1,
    powder: 0,
    ambient_gradient: 0,
    normal_shading: 0,
    rim: 0,
    receive_shadow: 0,
    cast_shadow: 0,
    carry: 0,
  }
}

///|
pub fn Scatter::anisotropy(self : Scatter) -> Int32 {
  self.anisotropy
}

///|
pub fn Scatter::light_steps(self : Scatter) -> Int32 {
  self.light_steps
}

///|
pub fn Scatter::edge_fade(self : Scatter) -> Int32 {
  self.edge_fade
}

///|
pub fn Scatter::source(self : Scatter) -> Int32 {
  self.source
}

///|
pub fn Scatter::noise_octaves(self : Scatter) -> Int32 {
  self.noise_octaves
}

///|
pub fn Scatter::noise_frequency(self : Scatter) -> Int32 {
  self.noise_frequency
}

///|
pub fn Scatter::noise_seed(self : Scatter) -> Int32 {
  self.noise_seed
}

///|
pub fn Scatter::coverage(self : Scatter) -> Int32 {
  self.coverage
}

///|
pub fn Scatter::detail(self : Scatter) -> Int32 {
  self.detail
}

///|
pub fn Scatter::warp(self : Scatter) -> Int32 {
  self.warp
}

///|
pub fn Scatter::base_feather(self : Scatter) -> Int32 {
  self.base_feather
}

///|
pub fn Scatter::density(self : Scatter) -> Int32 {
  self.density
}

///|
pub fn Scatter::scatter_octaves(self : Scatter) -> Int32 {
  self.scatter_octaves
}

///|
pub fn Scatter::powder(self : Scatter) -> Int32 {
  self.powder
}

///|
pub fn Scatter::ambient_gradient(self : Scatter) -> Int32 {
  self.ambient_gradient
}

///|
pub fn Scatter::normal_shading(self : Scatter) -> Int32 {
  self.normal_shading
}

///|
pub fn Scatter::rim(self : Scatter) -> Int32 {
  self.rim
}

///|
pub fn Scatter::receive_shadow(self : Scatter) -> Int32 {
  self.receive_shadow
}

///|
pub fn Scatter::cast_shadow(self : Scatter) -> Int32 {
  self.cast_shadow
}

///|
pub fn Scatter::alive(self : Scatter) -> Bool {
  self.alive
}

///|
pub fn Scatter::resolution(self : Scatter) -> Int32 {
  self.resolution
}

///|
pub fn Scatter::iterations(self : Scatter) -> Int32 {
  self.iterations
}

///|
pub fn Scatter::diffusivity(self : Scatter) -> Int32 {
  self.diffusivity
}

///|
pub fn Scatter::centre(self : Scatter) -> Vec3 {
  self.centre
}

///|
pub fn Scatter::half_extent(self : Scatter) -> Vec3 {
  self.half_extent
}

///|
pub fn Scatter::extinction(self : Scatter) -> Int32 {
  self.extinction
}

///|
pub fn Scatter::emission(self : Scatter) -> Int32 {
  self.emission
}

///|
pub fn Scatter::operator(self : Scatter) -> Int32 {
  self.operator
}

///|
pub fn Scatter::carry(self : Scatter) -> Int32 {
  self.carry
}

///|
// a field that carries its content from one tick to the next is state time: it
// is evaluated by stepping, never from the tick alone
pub fn Scatter::continues(self : Scatter) -> Bool {
  self.alive && self.carry != 0
}

///|
pub fn World::scatter(self : World, index : Int32) -> Scatter {
  self.scatters[index]
}

///|
pub fn World::scatter_count(self : World) -> Int32 {
  let mut count = 0
  for scatter in self.scatters {
    if scatter.alive {
      count += 1
    }
  }
  count
}

///|
pub fn World::set_scatter(
  self : World,
  id : Int32,
  resolution : Int32,
  iterations : Int32,
  diffusivity : Int32,
  centre : Vec3,
  half_extent : Vec3,
  extinction : Int32,
  emission : Int32,
  operator : Int32,
  anisotropy : Int32,
  light_steps : Int32,
  edge_fade~ : Int32 = 0,
  source~ : Int32 = SCATTER_SOURCE_EMITTER,
  noise_octaves~ : Int32 = 1,
  noise_frequency~ : Int32 = ONE,
  noise_seed~ : Int32 = 0,
  coverage~ : Int32 = ONE / 2,
  detail~ : Int32 = 0,
  warp~ : Int32 = 0,
  base_feather~ : Int32 = ONE / 10,
  density~ : Int32 = ONE,
  scatter_octaves~ : Int32 = 1,
  powder~ : Int32 = 0,
  ambient_gradient~ : Int32 = 0,
  normal_shading~ : Int32 = 0,
  rim~ : Int32 = 0,
  receive_shadow~ : Int32 = 0,
  cast_shadow~ : Int32 = 0,
  carry~ : Int32 = 0,
) -> Int32 {
  let index = self.find_index(id)
  if index < 0 {
    return self.fail(ERR_NOT_FOUND)
  }
  // a field keeps at most all but none of itself for the next tick, and only an
  // emitter's field has anything to carry: a noise field is a recipe, not a state
  if carry < 0 ||
    carry >= ONE ||
    (carry != 0 && source != SCATTER_SOURCE_EMITTER) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if operator < SCATTER_ISOTROPIC || operator > SCATTER_ADVECT {
    return self.fail(ERR_INVALID_VALUE)
  }
  if source < SCATTER_SOURCE_EMITTER ||
    source > SCATTER_SOURCE_NOISE ||
    scatter_octaves < 1 ||
    scatter_octaves > MAX_SCATTER_SCATTER_OCTAVES ||
    powder < 0 ||
    powder > ONE ||
    ambient_gradient < 0 ||
    ambient_gradient > ONE ||
    normal_shading < 0 ||
    normal_shading > ONE ||
    rim < 0 ||
    rim > ONE ||
    receive_shadow < 0 ||
    receive_shadow > ONE ||
    cast_shadow < 0 ||
    cast_shadow > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if source == SCATTER_SOURCE_NOISE &&
    (
      noise_octaves < 1 ||
      noise_octaves > MAX_SCATTER_OCTAVES ||
      noise_frequency < ONE / 16 ||
      noise_frequency > 16 * ONE ||
      noise_seed < 0 ||
      coverage < 0 ||
      coverage > ONE ||
      detail < 0 ||
      detail > ONE ||
      warp < 0 ||
      warp > ONE ||
      base_feather < ONE / 100 ||
      base_feather > ONE ||
      density < 0 ||
      density > 8 * ONE
    ) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if extinction < 0 ||
    extinction > 8 * ONE ||
    emission < 0 ||
    emission > 4 * ONE ||
    anisotropy < 0 ||
    anisotropy > ONE ||
    light_steps < 0 ||
    light_steps > MAX_SCATTER_LIGHT_STEPS ||
    edge_fade < 0 ||
    edge_fade > ONE {
    return self.fail(ERR_INVALID_VALUE)
  }
  if resolution < 2 ||
    resolution > MAX_SCATTER_RESOLUTION ||
    iterations < 0 ||
    iterations > MAX_SCATTER_ITERATIONS ||
    diffusivity < 0 ||
    diffusivity > ONE ||
    half_extent.x <= 0 ||
    half_extent.y <= 0 ||
    half_extent.z <= 0 ||
    centre.x - half_extent.x < -MAX_COORD ||
    centre.x + half_extent.x > MAX_COORD ||
    centre.y - half_extent.y < -MAX_COORD ||
    centre.y + half_extent.y > MAX_COORD ||
    centre.z - half_extent.z < -MAX_COORD ||
    centre.z + half_extent.z > MAX_COORD {
    return self.fail(ERR_INVALID_VALUE)
  }
  if source == SCATTER_SOURCE_EMITTER &&
    (!self.emitters[index].alive || !self.near_anchor(index)) {
    return self.fail(ERR_INVALID_VALUE)
  }
  if !self.scatters[index].alive && self.scatter_count() >= MAX_SCATTERS {
    return self.fail(ERR_CAPACITY)
  }
  self.scatters[index] = Scatter::{
    alive: true,
    resolution,
    iterations,
    diffusivity,
    centre: Vec3::{ x: centre.x, y: centre.y, z: centre.z, },
    half_extent: Vec3::{ x: half_extent.x, y: half_extent.y, z: half_extent.z, },
    extinction,
    emission,
    operator,
    anisotropy,
    light_steps,
    edge_fade,
    source,
    noise_octaves,
    noise_frequency,
    noise_seed,
    coverage,
    detail,
    warp,
    base_feather,
    density,
    scatter_octaves,
    powder,
    ambient_gradient,
    normal_shading,
    rim,
    receive_shadow,
    cast_shadow,
    carry,
  }
  self.succeed()
  ERR_NONE
}

///|
pub fn World::clear_scatter(self : World, id : Int32) -> Int32 {
  let index = self.find_index(id)
  if index < 0 || !self.scatters[index].alive {
    return self.fail(ERR_NOT_FOUND)
  }
  self.scatters[index] = Scatter::empty()
  self.succeed()
  ERR_NONE
}

///|
pub fn World::scatter_hash(self : World) -> UInt64 {
  let mut hash = 0x5CA77E12F10D4B66UL
  for slot in 0..<self.used {
    let scatter = self.scatters[slot]
    if scatter.alive {
      for
        word in [
          self.entities[slot].id(),
          scatter.resolution,
          scatter.iterations,
          scatter.diffusivity,
          scatter.centre.x,
          scatter.centre.y,
          scatter.centre.z,
          scatter.half_extent.x,
          scatter.half_extent.y,
          scatter.half_extent.z,
          scatter.extinction,
          scatter.emission,
          scatter.operator,
        ] {
        hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
      }
      if scatter.anisotropy != 0 {
        hash = hash_u64(
          hash,
          scatter.anisotropy.reinterpret_as_uint().to_uint64(),
        )
      }
      if scatter.light_steps != 0 {
        hash = hash_u64(
          hash,
          scatter.light_steps.reinterpret_as_uint().to_uint64(),
        )
      }
      if scatter.edge_fade != 0 {
        hash = hash_u64(
          hash,
          scatter.edge_fade.reinterpret_as_uint().to_uint64(),
        )
      }
      if scatter.source != SCATTER_SOURCE_EMITTER {
        for
          word in [
            scatter.source,
            scatter.noise_octaves,
            scatter.noise_frequency,
            scatter.noise_seed,
            scatter.coverage,
            scatter.detail,
            scatter.warp,
            scatter.base_feather,
            scatter.density,
          ] {
          hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
        }
      }
      if scatter.scatter_octaves != 1 ||
        scatter.powder != 0 ||
        scatter.ambient_gradient != 0 {
        for
          word in [
            scatter.scatter_octaves,
            scatter.powder,
            scatter.ambient_gradient,
          ] {
          hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
        }
      }
      // the normal shading came later and is its own group, so every field
      // that does not use it keeps its hash
      if scatter.normal_shading != 0 || scatter.rim != 0 {
        for word in [scatter.normal_shading, scatter.rim] {
          hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
        }
      }
      // and so is the geometry shadow a field receives
      if scatter.receive_shadow != 0 {
        hash = hash_u64(
          hash,
          scatter.receive_shadow.reinterpret_as_uint().to_uint64(),
        )
      }
      // and so is the shadow a field casts onto geometry
      if scatter.cast_shadow != 0 {
        hash = hash_u64(
          hash,
          scatter.cast_shadow.reinterpret_as_uint().to_uint64(),
        )
      }
      // and so is the share of the field that stays for the next tick
      if scatter.carry != 0 {
        hash = hash_u64(hash, scatter.carry.reinterpret_as_uint().to_uint64())
      }
    }
  }
  hash
}

///|
fn scatter_diffuse(
  value : Array[Float],
  out : Array[Float],
  n : Int32,
  rate : Float,
) -> Unit {
  let plane = n * n
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = value.unsafe_get(cell)
        let mut laplace = 0.0F
        if x > 0 {
          laplace += value.unsafe_get(cell - 1) - here
        }
        if x < n - 1 {
          laplace += value.unsafe_get(cell + 1) - here
        }
        if y > 0 {
          laplace += value.unsafe_get(cell - n) - here
        }
        if y < n - 1 {
          laplace += value.unsafe_get(cell + n) - here
        }
        if z > 0 {
          laplace += value.unsafe_get(cell - plane) - here
        }
        if z < n - 1 {
          laplace += value.unsafe_get(cell + plane) - here
        }
        out.unsafe_set(cell, here + rate * laplace)
      }
    }
  }
}

///|
fn scatter_peak(value : Array[Float]) -> Float {
  let mut peak = 0.0F
  for cell in 0..<value.length() {
    if value.unsafe_get(cell) > peak {
      peak = value.unsafe_get(cell)
    }
  }
  peak
}

///|
pub struct ScatterWeights {
  x : Array[Float]
  y : Array[Float]
  z : Array[Float]
}

///|
fn scatter_weights(cells : Int32) -> ScatterWeights {
  ScatterWeights::{
    x: Array::make(cells, 0.0F),
    y: Array::make(cells, 0.0F),
    z: Array::make(cells, 0.0F),
  }
}

///|
// the rate across the face between a cell and its next neighbour along each axis.
// It depends on the density difference alone, so one step solves it once and the
// four channels read the same weights
fn scatter_edge_weights(
  density : Array[Float],
  weights : ScatterWeights,
  n : Int32,
  rate : Float,
  edge : Float,
) -> Unit {
  let plane = n * n
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = density.unsafe_get(cell)
        if x < n - 1 {
          weights.x.unsafe_set(
            cell,
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + 1) - here).abs(),
              edge,
            ),
          )
        }
        if y < n - 1 {
          weights.y.unsafe_set(
            cell,
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + n) - here).abs(),
              edge,
            ),
          )
        }
        if z < n - 1 {
          weights.z.unsafe_set(
            cell,
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + plane) - here).abs(),
              edge,
            ),
          )
        }
      }
    }
  }
}

///|
fn scatter_diffuse_weighted(
  value : Array[Float],
  out : Array[Float],
  weights : ScatterWeights,
  n : Int32,
) -> Unit {
  let plane = n * n
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = value.unsafe_get(cell)
        let mut sum = 0.0F
        if x > 0 {
          sum += (value.unsafe_get(cell - 1) - here) *
            weights.x.unsafe_get(cell - 1)
        }
        if x < n - 1 {
          sum += (value.unsafe_get(cell + 1) - here) *
            weights.x.unsafe_get(cell)
        }
        if y > 0 {
          sum += (value.unsafe_get(cell - n) - here) *
            weights.y.unsafe_get(cell - n)
        }
        if y < n - 1 {
          sum += (value.unsafe_get(cell + n) - here) *
            weights.y.unsafe_get(cell)
        }
        if z > 0 {
          sum += (value.unsafe_get(cell - plane) - here) *
            weights.z.unsafe_get(cell - plane)
        }
        if z < n - 1 {
          sum += (value.unsafe_get(cell + plane) - here) *
            weights.z.unsafe_get(cell)
        }
        out.unsafe_set(cell, here + sum)
      }
    }
  }
}

///|
fn scatter_clamp_cell(value : Float, n : Int32) -> Float {
  let top = Float::from_int(n - 1)
  if value < 0.0F {
    0.0F
  } else if value > top {
    top
  } else {
    value
  }
}

///|
fn scatter_displacement(
  velocity : Float,
  density : Float,
  scale : Float,
) -> Float {
  if density > 0.000001F {
    let cells = velocity / density * scale
    if cells > 1.0F {
      1.0F
    } else if cells < -1.0F {
      -1.0F
    } else {
      cells
    }
  } else {
    0.0F
  }
}

///|
pub struct ScatterGrid {
  density : Array[Float]
  red : Array[Float]
  green : Array[Float]
  blue : Array[Float]
  vel_x : Array[Float]
  vel_y : Array[Float]
  vel_z : Array[Float]
}

///|
fn scatter_grid(cells : Int32) -> ScatterGrid {
  ScatterGrid::{
    density: Array::make(cells, 0.0F),
    red: Array::make(cells, 0.0F),
    green: Array::make(cells, 0.0F),
    blue: Array::make(cells, 0.0F),
    vel_x: Array::make(cells, 0.0F),
    vel_y: Array::make(cells, 0.0F),
    vel_z: Array::make(cells, 0.0F),
  }
}

///|
fn scatter_copy(source : ScatterGrid, target : ScatterGrid) -> Unit {
  for cell in 0..<source.density.length() {
    target.density.unsafe_set(cell, source.density.unsafe_get(cell))
    target.red.unsafe_set(cell, source.red.unsafe_get(cell))
    target.green.unsafe_set(cell, source.green.unsafe_get(cell))
    target.blue.unsafe_set(cell, source.blue.unsafe_get(cell))
    target.vel_x.unsafe_set(cell, source.vel_x.unsafe_get(cell))
    target.vel_y.unsafe_set(cell, source.vel_y.unsafe_get(cell))
    target.vel_z.unsafe_set(cell, source.vel_z.unsafe_get(cell))
  }
}

///|
// the grids a field that does not carry is evaluated in: two grids, the edge weights and
// the raw velocities. Such a field is a pure function of the tick and keeps nothing of its
// own, so every evaluation used to build all of them anew (seventeen arrays and three more,
// a field a tick). They are scratch and not state: in no hash, and copied by no copy of a
// world. One set serves every such field, for evaluations run one at a time, each finished
// before the next begins; a field of another size than the set was cut for makes a new one
let scatter_scratch : FixedArray[ScatterScratch?] = FixedArray::make(1, None)

///|
priv struct ScatterScratch {
  mut source : ScatterGrid
  mut target : ScatterGrid
  weights : ScatterWeights
  raw_x : Array[Float]
  raw_y : Array[Float]
  raw_z : Array[Float]
}

///|
fn scatter_zero(values : Array[Float]) -> Unit {
  for cell in 0..<values.length() {
    values.unsafe_set(cell, 0.0F)
  }
}

///|
fn scatter_zero_grid(grid : ScatterGrid) -> Unit {
  scatter_zero(grid.density)
  scatter_zero(grid.red)
  scatter_zero(grid.green)
  scatter_zero(grid.blue)
  scatter_zero(grid.vel_x)
  scatter_zero(grid.vel_y)
  scatter_zero(grid.vel_z)
}

///|
// the scratch for a field of `cells` cells, with every array of it set to zero, as a new
// one would be
fn scatter_scratch_for(cells : Int32) -> ScatterScratch {
  let held = scatter_scratch[0]
  let scratch = if held is Some(set) && set.source.density.length() == cells {
    set
  } else {
    let made = ScatterScratch::{
      source: scatter_grid(cells),
      target: scatter_grid(cells),
      weights: scatter_weights(cells),
      raw_x: Array::make(cells, 0.0F),
      raw_y: Array::make(cells, 0.0F),
      raw_z: Array::make(cells, 0.0F),
    }
    scatter_scratch[0] = Some(made)
    made
  }
  scatter_zero_grid(scratch.source)
  scatter_zero_grid(scratch.target)
  scatter_zero(scratch.weights.x)
  scatter_zero(scratch.weights.y)
  scatter_zero(scratch.weights.z)
  scatter_zero(scratch.raw_x)
  scatter_zero(scratch.raw_y)
  scatter_zero(scratch.raw_z)
  scratch
}

///|
// the most one remembered field holds: ten floats a cell for every phase of its
// period, four bytes a float
const SCATTER_MEMO_WORDS : Int32 = 4_194_304

///|
priv struct ScatterMemo {
  // the slot and the author key the cells were made for
  slot : Int32
  key : UInt64
  period : Int32
  cells : Int32
  // whether the cells of a phase have been made
  filled : Array[Bool]
  // ten floats a cell, a phase after the other
  values : FixedArray[Float]
}

///|
// the fields that repeat, remembered. A field whose emitter is closed-form and that no
// track moves is a function of the tick's phase in the emitter's period alone: the pattern
// of its particles repeats with the period, and so do the cells. So once every phase has
// been evaluated there is nothing left to evaluate while the scene plays (a field of two
// and a half thousand cells over eight anisotropic steps: 1.7 ms a tick for one period,
// then a copy). What is remembered is a pure function's value: in no hash, copied by no
// copy of a world, and never read for another field, another pose or another emitter than
// it was made for. A field whose period does not fit the words allowed is evaluated every
// tick as before
let scatter_memos : FixedArray[ScatterMemo?] = FixedArray::make(
  MAX_SCATTERS,
  None,
)

///|
let scatter_memo_turn : FixedArray[Int32] = FixedArray::make(1, 0)

///|
// whether a tick can move what the entity launches from: a track on it, or on anything
// it hangs from. The chain is walked up until it meets a root or a parent that is not
// there; a ring of parents ends the walk after its own length
fn World::launch_moved(self : World, index : Int32) -> Bool {
  let mut slot = index
  let mut steps = 0
  while slot >= 0 && steps <= self.used {
    let entity = self.entities[slot]
    for track in self.tracks {
      if track.alive && track.target == entity.id() {
        return true
      }
    }
    slot = if entity.parent_id == 0 {
      -1
    } else {
      self.index_of(entity.parent_id)
    }
    steps += 1
  }
  false
}

///|
// what a still emitter's field is a function of besides the tick's phase: the field's
// own words, the emitter's, and the authored pose and colour of the entity and of
// everything it hangs from
fn World::field_author_key(self : World, index : Int32) -> UInt64 {
  let scatter = self.scatters[index]
  let emitter = self.emitters[index]
  let entity = self.entities[index]
  let mut hash = 0x25C5D3F19A11B347UL
  for
    word in [
      entity.id(),
      scatter.resolution,
      scatter.iterations,
      scatter.diffusivity,
      scatter.centre.x,
      scatter.centre.y,
      scatter.centre.z,
      scatter.half_extent.x,
      scatter.half_extent.y,
      scatter.half_extent.z,
      scatter.operator,
      emitter.count,
      emitter.speed,
      emitter.spread,
      emitter.tilt,
      emitter.gravity,
      emitter.life,
      emitter.period,
      emitter.seed,
      emitter.floor,
      emitter.trail,
      emitter.burst,
      emitter.stretch,
      emitter.phase,
    ] {
    hash = hash_u64(hash, word.reinterpret_as_uint().to_uint64())
  }
  let mut slot = index
  let mut steps = 0
  while slot >= 0 && steps <= self.used {
    let part = self.entities[slot]
    hash = hash_u64(hash, part.id().reinterpret_as_uint().to_uint64())
    hash = hash_vec(hash, self.entity_anchored(slot))
    hash = hash_vec(hash, part.scale)
    hash = hash_vec(hash, part.rotation)
    hash = hash_u64(hash, part.color().reinterpret_as_uint().to_uint64())
    slot = if part.parent_id == 0 { -1 } else { self.index_of(part.parent_id) }
    steps += 1
  }
  hash
}

///|
// whether a field repeats: closed-form, launched from what no track moves, and with a
// period small enough that every phase of it fits what may be remembered
pub fn World::field_repeats(self : World, index : Int32) -> Bool {
  let scatter = self.scatters[index]
  let emitter = self.emitters[index]
  if !scatter.alive ||
    scatter.continues() ||
    !emitter.alive ||
    emitter.collide ||
    self.launch_moved(index) {
    return false
  }
  let cells = scatter.resolution * scatter.resolution * scatter.resolution
  emitter.period >= 1 &&
  emitter.period * cells * SCATTER_CHANNELS <= SCATTER_MEMO_WORDS
}

///|
// the memo a field's cells are remembered in, or None when it does not repeat: made
// where nothing is remembered yet, and where every place is taken in turn
fn World::scatter_memo(self : World, index : Int32) -> ScatterMemo? {
  if !self.field_repeats(index) {
    return None
  }
  let scatter = self.scatters[index]
  let emitter = self.emitters[index]
  let cells = scatter.resolution * scatter.resolution * scatter.resolution
  let key = self.field_author_key(index)
  let mut free = -1
  for position in 0..<scatter_memos.length() {
    match scatter_memos[position] {
      Some(memo) =>
        if memo.slot == index && memo.key == key {
          return Some(memo)
        }
      None => if free < 0 { free = position }
    }
  }
  let position = if free >= 0 {
    free
  } else {
    let at = scatter_memo_turn[0] % scatter_memos.length()
    scatter_memo_turn[0] = at + 1
    at
  }
  let made = ScatterMemo::{
    slot: index,
    key,
    period: emitter.period,
    cells,
    filled: Array::make(emitter.period, false),
    values: FixedArray::make(emitter.period * cells * SCATTER_CHANNELS, 0.0F),
  }
  scatter_memos[position] = Some(made)
  Some(made)
}

///|
fn scatter_advect(
  source : ScatterGrid,
  target : ScatterGrid,
  n : Int32,
  scale_x : Float,
  scale_y : Float,
  scale_z : Float,
) -> Unit {
  for cell in 0..<source.density.length() {
    target.density.unsafe_set(cell, 0.0F)
    target.red.unsafe_set(cell, 0.0F)
    target.green.unsafe_set(cell, 0.0F)
    target.blue.unsafe_set(cell, 0.0F)
    target.vel_x.unsafe_set(cell, 0.0F)
    target.vel_y.unsafe_set(cell, 0.0F)
    target.vel_z.unsafe_set(cell, 0.0F)
  }
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = source.density.unsafe_get(cell)
        let px = scatter_clamp_cell(
          Float::from_int(x) -
          scatter_displacement(source.vel_x.unsafe_get(cell), here, scale_x),
          n,
        )
        let py = scatter_clamp_cell(
          Float::from_int(y) -
          scatter_displacement(source.vel_y.unsafe_get(cell), here, scale_y),
          n,
        )
        let pz = scatter_clamp_cell(
          Float::from_int(z) -
          scatter_displacement(source.vel_z.unsafe_get(cell), here, scale_z),
          n,
        )
        let ix = px.floor().to_int()
        let iy = py.floor().to_int()
        let iz = pz.floor().to_int()
        let fx = px - Float::from_int(ix)
        let fy = py - Float::from_int(iy)
        let fz = pz - Float::from_int(iz)
        for dz in 0..<=1 {
          let cz = if iz + dz > n - 1 { n - 1 } else { iz + dz }
          let wz = if dz == 0 { 1.0F - fz } else { fz }
          for dy in 0..<=1 {
            let cy = if iy + dy > n - 1 { n - 1 } else { iy + dy }
            let wy = wz * (if dy == 0 { 1.0F - fy } else { fy })
            for dx in 0..<=1 {
              let cx = if ix + dx > n - 1 { n - 1 } else { ix + dx }
              let share = wy * (if dx == 0 { 1.0F - fx } else { fx })
              let from = (cz * n + cy) * n + cx
              target.density.unsafe_set(
                cell,
                target.density.unsafe_get(cell) +
                source.density.unsafe_get(from) * share,
              )
              target.red.unsafe_set(
                cell,
                target.red.unsafe_get(cell) +
                source.red.unsafe_get(from) * share,
              )
              target.green.unsafe_set(
                cell,
                target.green.unsafe_get(cell) +
                source.green.unsafe_get(from) * share,
              )
              target.blue.unsafe_set(
                cell,
                target.blue.unsafe_get(cell) +
                source.blue.unsafe_get(from) * share,
              )
              target.vel_x.unsafe_set(
                cell,
                target.vel_x.unsafe_get(cell) +
                source.vel_x.unsafe_get(from) * share,
              )
              target.vel_y.unsafe_set(
                cell,
                target.vel_y.unsafe_get(cell) +
                source.vel_y.unsafe_get(from) * share,
              )
              target.vel_z.unsafe_set(
                cell,
                target.vel_z.unsafe_get(cell) +
                source.vel_z.unsafe_get(from) * share,
              )
            }
          }
        }
      }
    }
  }
}

///|
fn scatter_step(
  source : ScatterGrid,
  target : ScatterGrid,
  weights : ScatterWeights,
  n : Int32,
  operator : Int32,
  rate : Float,
  scale_x : Float,
  scale_y : Float,
  scale_z : Float,
) -> Unit {
  if operator == SCATTER_ADVECT {
    scatter_advect(source, target, n, scale_x, scale_y, scale_z)
  } else if operator == SCATTER_ANISOTROPIC {
    let edge = scatter_peak(source.density) / 8.0F
    if edge > 0.0F {
      scatter_edge_weights(source.density, weights, n, rate, edge)
      scatter_diffuse_weighted(source.density, target.density, weights, n)
      scatter_diffuse_weighted(source.red, target.red, weights, n)
      scatter_diffuse_weighted(source.green, target.green, weights, n)
      scatter_diffuse_weighted(source.blue, target.blue, weights, n)
    } else {
      scatter_copy(source, target)
    }
  } else {
    scatter_diffuse(source.density, target.density, n, rate)
    scatter_diffuse(source.red, target.red, n, rate)
    scatter_diffuse(source.green, target.green, n, rate)
    scatter_diffuse(source.blue, target.blue, n, rate)
  }
}

///|
fn scatter_clamp(value : Float) -> Float {
  if value < 0.0F {
    0.0F
  } else if value > 1.0F {
    1.0F
  } else {
    value
  }
}

///|
pub fn World::scatter_field(
  self : World,
  index : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let scatter = self.scatters[index]
  if !scatter.alive {
    return 0
  }
  if scatter.continues() {
    return self.scatter_carried(index, tick, field)
  }
  let memo = if tick < 0 { None } else { self.scatter_memo(index) }
  if memo is Some(memo) {
    let phase = tick % memo.period
    let words = memo.cells * SCATTER_CHANNELS
    let base = phase * words
    if memo.filled[phase] {
      for word in 0..<words {
        field.unsafe_set(word, memo.values.unsafe_get(base + word))
      }
      return memo.cells
    }
    let made = self.scatter_evaluated(index, tick, field)
    for word in 0..<(made * SCATTER_CHANNELS) {
      memo.values.unsafe_set(base + word, field.unsafe_get(word))
    }
    memo.filled[phase] = true
    return made
  }
  self.scatter_evaluated(index, tick, field)
}

///|
// a field that does not carry, evaluated whole
fn World::scatter_evaluated(
  self : World,
  index : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let scatter = self.scatters[index]
  let n = scatter.resolution
  let cells = n * n * n
  let scratch = scatter_scratch_for(cells)
  let mut source = scratch.source
  let mut target = scratch.target
  let weights = scratch.weights
  let step_x = Float::from_int(2 * scatter.half_extent.x) /
    65536.0F /
    Float::from_int(n)
  let step_y = Float::from_int(2 * scatter.half_extent.y) /
    65536.0F /
    Float::from_int(n)
  let step_z = Float::from_int(2 * scatter.half_extent.z) /
    65536.0F /
    Float::from_int(n)
  scatter_splat(self, index, tick, source, 1.0F)
  let raw_vel_x = scratch.raw_x
  let raw_vel_y = scratch.raw_y
  let raw_vel_z = scratch.raw_z
  if scatter.operator != SCATTER_ADVECT {
    for cell in 0..<cells {
      let here = source.density.unsafe_get(cell)
      if here > 0.000001F {
        let inverse = 1.0F / here
        raw_vel_x.unsafe_set(cell, source.vel_x.unsafe_get(cell) * inverse)
        raw_vel_y.unsafe_set(cell, source.vel_y.unsafe_get(cell) * inverse)
        raw_vel_z.unsafe_set(cell, source.vel_z.unsafe_get(cell) * inverse)
      }
    }
  }
  let rate = Float::from_int(scatter.diffusivity) / 65536.0F / 6.0F
  let seconds = Float::from_int(scatter.diffusivity) /
    65536.0F /
    Float::from_int(TICK_RATE)
  for _ in 0..<scatter.iterations {
    scatter_step(
      source,
      target,
      weights,
      n,
      scatter.operator,
      rate,
      seconds / step_x,
      seconds / step_y,
      seconds / step_z,
    )
    let swap = source
    source = target
    target = swap
  }
  scatter_rebuild(
    source,
    n,
    scatter.operator,
    field,
    raw_vel_x,
    raw_vel_y,
    raw_vel_z,
  )
  // the swaps above left each grid under the other's name: set them back, so the next
  // evaluation starts from the same pair
  scratch.source = source
  scratch.target = target
  cells
}

///|
// the alive particles of an emitter's field at a tick, splatted cell-centred
// into a grid: the density, the colour and the velocity, each but the density
// premultiplied by the share of a particle that falls in a cell. `scale` is the
// share of the splat that goes in: one for a field that is a function of the
// tick alone, and for a field that carries the part the tick before did not keep
fn scatter_splat(
  world : World,
  index : Int32,
  tick : Int32,
  source : ScatterGrid,
  scale : Float,
) -> Unit {
  let scatter = world.scatters[index]
  let n = scatter.resolution
  let colour = world.entities[index].color()
  let colour_r = Float::from_int((colour >> 16) & 0xFF) / 255.0F
  let colour_g = Float::from_int((colour >> 8) & 0xFF) / 255.0F
  let colour_b = Float::from_int(colour & 0xFF) / 255.0F
  let origin_x = Float::from_int(scatter.centre.x - scatter.half_extent.x) /
    65536.0F
  let origin_y = Float::from_int(scatter.centre.y - scatter.half_extent.y) /
    65536.0F
  let origin_z = Float::from_int(scatter.centre.z - scatter.half_extent.z) /
    65536.0F
  let step_x = Float::from_int(2 * scatter.half_extent.x) /
    65536.0F /
    Float::from_int(n)
  let step_y = Float::from_int(2 * scatter.half_extent.y) /
    65536.0F /
    Float::from_int(n)
  let step_z = Float::from_int(2 * scatter.half_extent.z) /
    65536.0F /
    Float::from_int(n)
  let emitter = world.emitters[index]
  let frames = world.launch_frames(index)
  for item in 0..<emitter.count {
    let (x, y, z, weight, vel_x, vel_y, vel_z) = world.particle_state_from(
      index, item, tick, frames,
    )
    if weight <= 0 {
      continue
    }
    let px = (Float::from_int(x) / 65536.0F - origin_x) / step_x - 0.5F
    let py = (Float::from_int(y) / 65536.0F - origin_y) / step_y - 0.5F
    let pz = (Float::from_int(z) / 65536.0F - origin_z) / step_z - 0.5F
    let ix = px.floor().to_int()
    let iy = py.floor().to_int()
    let iz = pz.floor().to_int()
    let fx = px - Float::from_int(ix)
    let fy = py - Float::from_int(iy)
    let fz = pz - Float::from_int(iz)
    let mass = Float::from_int(weight) / 65536.0F
    let speed_x = Float::from_int(vel_x) / 65536.0F
    let speed_y = Float::from_int(vel_y) / 65536.0F
    let speed_z = Float::from_int(vel_z) / 65536.0F
    for dz in 0..<=1 {
      let cz = iz + dz
      if cz < 0 || cz >= n {
        continue
      }
      let wz = (if dz == 0 { 1.0F - fz } else { fz }) * mass
      for dy in 0..<=1 {
        let cy = iy + dy
        if cy < 0 || cy >= n {
          continue
        }
        let wy = (if dy == 0 { 1.0F - fy } else { fy }) * wz
        for dx in 0..<=1 {
          let cx = ix + dx
          if cx < 0 || cx >= n {
            continue
          }
          let share = (if dx == 0 { 1.0F - fx } else { fx }) * wy
          let part = if scale == 1.0F { share } else { share * scale }
          let cell = (cz * n + cy) * n + cx
          source.density.unsafe_set(
            cell,
            source.density.unsafe_get(cell) + part,
          )
          source.red.unsafe_set(
            cell,
            source.red.unsafe_get(cell) + part * colour_r,
          )
          source.green.unsafe_set(
            cell,
            source.green.unsafe_get(cell) + part * colour_g,
          )
          source.blue.unsafe_set(
            cell,
            source.blue.unsafe_get(cell) + part * colour_b,
          )
          source.vel_x.unsafe_set(
            cell,
            source.vel_x.unsafe_get(cell) + part * speed_x,
          )
          source.vel_y.unsafe_set(
            cell,
            source.vel_y.unsafe_get(cell) + part * speed_y,
          )
          source.vel_z.unsafe_set(
            cell,
            source.vel_z.unsafe_get(cell) + part * speed_z,
          )
        }
      }
    }
  }
}

///|
pub const SCATTER_STATE_CHANNELS : Int32 = 10

///|
// the state of a field that carries its content from one tick to the next: ten
// arrays of `cells` floats, the first seven what one operator step reads and
// writes (the density, then the colour and the velocity, each premultiplied by
// the density), the last three the velocity the samples of a tick brought,
// which the rebuild reports wherever the operator does not carry it along.
// It lives in the simulation state: a checkpoint is a copy of it, and its bits
// are in the simulation digest
pub struct ScatterState {
  entity_id : Int32
  slot : Int32
  cells : Int32
  channels : Array[Array[Float]]
}

///|
pub fn ScatterState::empty(
  entity_id : Int32,
  slot : Int32,
  cells : Int32,
) -> ScatterState {
  let channels : Array[Array[Float]] = []
  for _ in 0..<SCATTER_STATE_CHANNELS {
    channels.push(Array::make(cells, 0.0F))
  }
  ScatterState::{ entity_id, slot, cells, channels, }
}

///|
pub fn ScatterState::copy(self : ScatterState) -> ScatterState {
  let channels : Array[Array[Float]] = []
  for channel in 0..<SCATTER_STATE_CHANNELS {
    let source = self.channels[channel]
    let target = Array::make(self.cells, 0.0F)
    for cell in 0..<self.cells {
      target.unsafe_set(cell, source.unsafe_get(cell))
    }
    channels.push(target)
  }
  ScatterState::{
    entity_id: self.entity_id,
    slot: self.slot,
    cells: self.cells,
    channels,
  }
}

///|
pub fn ScatterState::digest(self : ScatterState, hash : UInt64) -> UInt64 {
  let mut mixed = hash
  mixed = hash_u64(mixed, self.entity_id.reinterpret_as_uint().to_uint64())
  mixed = hash_u64(mixed, self.cells.reinterpret_as_uint().to_uint64())
  for channel in 0..<SCATTER_STATE_CHANNELS {
    let values = self.channels[channel]
    for cell in 0..<self.cells {
      mixed = hash_u64(
        mixed,
        values
        .unsafe_get(cell)
        .reinterpret_as_int()
        .reinterpret_as_uint()
        .to_uint64(),
      )
    }
  }
  mixed
}

///|
// the arrays the steps of one carried field work in, kept in the simulation
// cache from one call to the next
pub struct ScatterWork {
  mut source : ScatterGrid
  mut target : ScatterGrid
  weights : ScatterWeights
}

///|
fn scatter_work(cells : Int32) -> ScatterWork {
  ScatterWork::{
    source: scatter_grid(cells),
    target: scatter_grid(cells),
    weights: scatter_weights(cells),
  }
}

///|
// one tick of a field that carries its content across ticks, written into
// `state`: the part of the tick before's field that is kept and the new samples
// making up the rest, then the operator's steps. `previous` is None on the
// first tick, where there is nothing to keep. When the operator is done the
// grids trade places with the state's arrays: nothing of the field is copied
fn World::scatter_carry(
  self : World,
  index : Int32,
  tick : Int32,
  previous : ScatterState?,
  state : ScatterState,
  work : ScatterWork,
) -> Unit {
  let scatter = self.scatters[index]
  let n = scatter.resolution
  let cells = state.cells
  let keep = Float::from_int(scatter.carry) / 65536.0F
  let source = work.source
  let target = work.target
  // the grid starts as the kept part of the tick before, or as nothing on
  // the first tick, and the tick's samples make up the rest of it
  match previous {
    Some(before) =>
      for
        (kept, into) in [
          (before.channels[0], source.density),
          (before.channels[1], source.red),
          (before.channels[2], source.green),
          (before.channels[3], source.blue),
          (before.channels[4], source.vel_x),
          (before.channels[5], source.vel_y),
          (before.channels[6], source.vel_z),
        ] {
        for cell in 0..<cells {
          into.unsafe_set(cell, keep * kept.unsafe_get(cell))
        }
      }
    None =>
      for cell in 0..<cells {
        source.density.unsafe_set(cell, 0.0F)
        source.red.unsafe_set(cell, 0.0F)
        source.green.unsafe_set(cell, 0.0F)
        source.blue.unsafe_set(cell, 0.0F)
        source.vel_x.unsafe_set(cell, 0.0F)
        source.vel_y.unsafe_set(cell, 0.0F)
        source.vel_z.unsafe_set(cell, 0.0F)
      }
  }
  scatter_splat(self, index, tick, source, 1.0F - keep)
  // the velocity the samples brought, where the operator leaves it where it is
  for channel in 7..<SCATTER_STATE_CHANNELS {
    let raw = state.channels[channel]
    for cell in 0..<cells {
      raw.unsafe_set(cell, 0.0F)
    }
  }
  if scatter.operator != SCATTER_ADVECT {
    for cell in 0..<cells {
      let here = source.density.unsafe_get(cell)
      if here > 0.000001F {
        let inverse = 1.0F / here
        state.channels[7].unsafe_set(
          cell,
          source.vel_x.unsafe_get(cell) * inverse,
        )
        state.channels[8].unsafe_set(
          cell,
          source.vel_y.unsafe_get(cell) * inverse,
        )
        state.channels[9].unsafe_set(
          cell,
          source.vel_z.unsafe_get(cell) * inverse,
        )
      }
    }
  }
  let rate = Float::from_int(scatter.diffusivity) / 65536.0F / 6.0F
  let seconds = Float::from_int(scatter.diffusivity) /
    65536.0F /
    Float::from_int(TICK_RATE)
  let span_x = Float::from_int(2 * scatter.half_extent.x) /
    65536.0F /
    Float::from_int(n)
  let span_y = Float::from_int(2 * scatter.half_extent.y) /
    65536.0F /
    Float::from_int(n)
  let span_z = Float::from_int(2 * scatter.half_extent.z) /
    65536.0F /
    Float::from_int(n)
  let mut from = source
  let mut to = target
  for _ in 0..<scatter.iterations {
    scatter_step(
      from,
      to,
      work.weights,
      n,
      scatter.operator,
      rate,
      seconds / span_x,
      seconds / span_y,
      seconds / span_z,
    )
    let swap = from
    from = to
    to = swap
  }
  // the operator's result is the state the next tick keeps. By the parity of
  // the step count it is one grid or the other, and the grids trade places
  // with the state: the arrays the state held and those of the grid the last
  // step read are free for the next tick, so nothing is copied
  let (result, spare) = if scatter.iterations % 2 == 0 {
    (work.source, work.target)
  } else {
    (work.target, work.source)
  }
  let freed = ScatterGrid::{
    density: state.channels[0],
    red: state.channels[1],
    green: state.channels[2],
    blue: state.channels[3],
    vel_x: state.channels[4],
    vel_y: state.channels[5],
    vel_z: state.channels[6],
  }
  state.channels[0] = result.density
  state.channels[1] = result.red
  state.channels[2] = result.green
  state.channels[3] = result.blue
  state.channels[4] = result.vel_x
  state.channels[5] = result.vel_y
  state.channels[6] = result.vel_z
  work.source = freed
  work.target = spare
}

///|
// the field of a tick for a field that carries: the state the simulation holds
// at this tick, rebuilt into density, normal, colour and velocity. Without a
// state at this tick there is no field
fn World::scatter_carried(
  self : World,
  index : Int32,
  tick : Int32,
  field : FixedArray[Float],
) -> Int32 {
  let scatter = self.scatters[index]
  match self.sim_state {
    Some(sim) => {
      if sim.tick != tick {
        return 0
      }
      let id = self.entities[index].id()
      for state in sim.fields {
        if state.entity_id == id {
          let grid = ScatterGrid::{
            density: state.channels[0],
            red: state.channels[1],
            green: state.channels[2],
            blue: state.channels[3],
            vel_x: state.channels[4],
            vel_y: state.channels[5],
            vel_z: state.channels[6],
          }
          scatter_rebuild(
            grid,
            scatter.resolution,
            scatter.operator,
            field,
            state.channels[7],
            state.channels[8],
            state.channels[9],
          )
          return state.cells
        }
      }
      0
    }
    None => 0
  }
}

///|
pub fn World::continuing_fields(self : World) -> Int32 {
  let mut count = 0
  for slot in 0..<self.used {
    if self.scatters[slot].continues() {
      count += 1
    }
  }
  count
}

///|
// what the simulation cache has to hold a state for: particles that collide,
// or a field that carries its content across ticks
pub fn World::sim_needed(self : World) -> Bool {
  self.has_colliding_emitters() || self.continuing_fields() > 0
}

///|
fn scatter_rebuild(
  source : ScatterGrid,
  n : Int32,
  operator : Int32,
  field : FixedArray[Float],
  raw_vel_x : Array[Float],
  raw_vel_y : Array[Float],
  raw_vel_z : Array[Float],
) -> Unit {
  let plane = n * n
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = source.density.unsafe_get(cell)
        let left = if x > 0 {
          source.density.unsafe_get(cell - 1)
        } else {
          here
        }
        let right = if x < n - 1 {
          source.density.unsafe_get(cell + 1)
        } else {
          here
        }
        let below = if y > 0 {
          source.density.unsafe_get(cell - n)
        } else {
          here
        }
        let above = if y < n - 1 {
          source.density.unsafe_get(cell + n)
        } else {
          here
        }
        let back = if z > 0 {
          source.density.unsafe_get(cell - plane)
        } else {
          here
        }
        let front = if z < n - 1 {
          source.density.unsafe_get(cell + plane)
        } else {
          here
        }
        let gradient_x = (right - left) * 0.5F
        let gradient_y = (above - below) * 0.5F
        let gradient_z = (front - back) * 0.5F
        let length = (gradient_x * gradient_x +
        gradient_y * gradient_y +
        gradient_z * gradient_z).sqrt()
        let base = cell * SCATTER_CHANNELS
        field[base] = here
        if length > 0.000001F {
          field[base + 1] = -gradient_x / length
          field[base + 2] = -gradient_y / length
          field[base + 3] = -gradient_z / length
        } else {
          field[base + 1] = 0.0F
          field[base + 2] = 0.0F
          field[base + 3] = 0.0F
        }
        if here > 0.000001F {
          let inverse = 1.0F / here
          field[base + 4] = scatter_clamp(source.red.unsafe_get(cell) * inverse)
          field[base + 5] = scatter_clamp(
            source.green.unsafe_get(cell) * inverse,
          )
          field[base + 6] = scatter_clamp(
            source.blue.unsafe_get(cell) * inverse,
          )
          if operator == SCATTER_ADVECT {
            field[base + 7] = source.vel_x.unsafe_get(cell) * inverse
            field[base + 8] = source.vel_y.unsafe_get(cell) * inverse
            field[base + 9] = source.vel_z.unsafe_get(cell) * inverse
          } else {
            field[base + 7] = raw_vel_x.unsafe_get(cell)
            field[base + 8] = raw_vel_y.unsafe_get(cell)
            field[base + 9] = raw_vel_z.unsafe_get(cell)
          }
        } else {
          field[base + 4] = 0.0F
          field[base + 5] = 0.0F
          field[base + 6] = 0.0F
          field[base + 7] = 0.0F
          field[base + 8] = 0.0F
          field[base + 9] = 0.0F
        }
      }
    }
  }
}

///|
fn noise_wrap_index(index : Int32) -> Int32 {
  (index % NOISE_SIDE + NOISE_SIDE) % NOISE_SIDE
}

///|
// a texel of the noise as a float, by its offset in the texture
fn noise_texel(
  texture : FixedArray[Byte],
  offset : Int32,
  channel : Int32,
) -> Float {
  Float::from_int(texture[offset + channel].to_int()) / 255.0F
}

///|
// Where a lookup lands in the noise, worked out once for every channel read at
// one place: the texture offset of each of the eight corners around it, and
// its place between them. One is made for an evaluation and located at every
// point of it
priv struct NoisePlace {
  mut c000 : Int32
  mut c100 : Int32
  mut c010 : Int32
  mut c110 : Int32
  mut c001 : Int32
  mut c101 : Int32
  mut c011 : Int32
  mut c111 : Int32
  mut x : Float
  mut y : Float
  mut z : Float
}

///|
fn NoisePlace::locate(
  self : NoisePlace,
  u : Float,
  v : Float,
  w : Float,
) -> Unit {
  let side = Float::from_int(NOISE_SIDE)
  let px = u * side - 0.5F
  let py = v * side - 0.5F
  let pz = w * side - 0.5F
  let fx = px.floor()
  let fy = py.floor()
  let fz = pz.floor()
  let tx = px - fx
  let ty = py - fy
  let tz = pz - fz
  let ix = noise_wrap_index(fx.to_int())
  let iy = noise_wrap_index(fy.to_int())
  let iz = noise_wrap_index(fz.to_int())
  let jx = noise_wrap_index(fx.to_int() + 1)
  let jy = noise_wrap_index(fy.to_int() + 1)
  let jz = noise_wrap_index(fz.to_int() + 1)
  self.c000 = ((iz * NOISE_SIDE + iy) * NOISE_SIDE + ix) * NOISE_CHANNELS
  self.c100 = ((iz * NOISE_SIDE + iy) * NOISE_SIDE + jx) * NOISE_CHANNELS
  self.c010 = ((iz * NOISE_SIDE + jy) * NOISE_SIDE + ix) * NOISE_CHANNELS
  self.c110 = ((iz * NOISE_SIDE + jy) * NOISE_SIDE + jx) * NOISE_CHANNELS
  self.c001 = ((jz * NOISE_SIDE + iy) * NOISE_SIDE + ix) * NOISE_CHANNELS
  self.c101 = ((jz * NOISE_SIDE + iy) * NOISE_SIDE + jx) * NOISE_CHANNELS
  self.c011 = ((jz * NOISE_SIDE + jy) * NOISE_SIDE + ix) * NOISE_CHANNELS
  self.c111 = ((jz * NOISE_SIDE + jy) * NOISE_SIDE + jx) * NOISE_CHANNELS
  self.x = tx
  self.y = ty
  self.z = tz
}

///|
// a channel of the noise at a located place: its eight corners read along the
// three axes
fn noise_channel(
  place : NoisePlace,
  texture : FixedArray[Byte],
  channel : Int32,
) -> Float {
  let x = 1.0F - place.x
  let y = 1.0F - place.y
  let z = 1.0F - place.z
  let x00 = noise_texel(texture, place.c000, channel) * x +
    noise_texel(texture, place.c100, channel) * place.x
  let x10 = noise_texel(texture, place.c010, channel) * x +
    noise_texel(texture, place.c110, channel) * place.x
  let x01 = noise_texel(texture, place.c001, channel) * x +
    noise_texel(texture, place.c101, channel) * place.x
  let x11 = noise_texel(texture, place.c011, channel) * x +
    noise_texel(texture, place.c111, channel) * place.x
  let y0 = x00 * y + x10 * place.y
  let y1 = x01 * y + x11 * place.y
  y0 * z + y1 * place.z
}

///|
fn noise_smoothstep(low : Float, high : Float, value : Float) -> Float {
  let t = ((value - low) / (high - low)).clamp(min=0.0F, max=1.0F)
  t * t * (3.0F - 2.0F * t)
}

///|
// what each octave of the recipe reads: the coordinates of its lookup are
// multiplied by the scale and shifted by the shift before the noise is read,
// and an even octave takes the red and the green channel where an odd one
// takes blue and alpha. The scale doubles after every second octave, so the
// row after the last is the one the erosion reads at
let noise_scales : FixedArray[Float] = FixedArray::makei(
  MAX_SCATTER_OCTAVES + 1,
  fn(octave : Int32) -> Float { Float::from_int(1 << (octave / 2)) },
)

///|
let noise_shift_x : FixedArray[Float] = FixedArray::makei(MAX_SCATTER_OCTAVES, fn(
  octave : Int32,
) -> Float {
  Float::from_int(octave) * 0.37F
})

///|
let noise_shift_y : FixedArray[Float] = FixedArray::makei(MAX_SCATTER_OCTAVES, fn(
  octave : Int32,
) -> Float {
  Float::from_int(octave) * 0.61F
})

///|
let noise_shift_z : FixedArray[Float] = FixedArray::makei(MAX_SCATTER_OCTAVES, fn(
  octave : Int32,
) -> Float {
  Float::from_int(octave) * 0.23F
})

///|
let noise_value_channels : FixedArray[Int32] = FixedArray::makei(
  MAX_SCATTER_OCTAVES,
  fn(octave : Int32) -> Int32 { if octave % 2 == 0 { 0 } else { 2 } },
)

///|
let noise_cell_channels : FixedArray[Int32] = FixedArray::makei(
  MAX_SCATTER_OCTAVES,
  fn(octave : Int32) -> Int32 { if octave % 2 == 0 { 1 } else { 3 } },
)

///|
// The density recipe of a noise-source field, read once for the points of one
// evaluation: the constants the recipe divides and scales by (the feather as
// the edge its smoothstep ends at), the channel the erosion reads, and the
// place one lookup of the noise shares. A point reads them; it never works
// them out
priv struct NoiseRecipe {
  frequency : Float
  warp : Float
  octaves : Int32
  bottom : Float
  height : Float
  coverage : Float
  feather_edge : Float
  detail : Float
  density : Float
  erosion_channel : Int32
  place : NoisePlace
}

///|
fn noise_recipe(scatter : Scatter) -> NoiseRecipe {
  let feather = Float::from_int(scatter.base_feather) / 65536.0F
  NoiseRecipe::{
    frequency: Float::from_int(scatter.noise_frequency) / 65536.0F,
    warp: Float::from_int(scatter.warp) / 65536.0F,
    octaves: scatter.noise_octaves,
    bottom: Float::from_int(scatter.centre.y - scatter.half_extent.y) / 65536.0F,
    height: Float::from_int(2 * scatter.half_extent.y) / 65536.0F,
    coverage: Float::from_int(scatter.coverage) / 65536.0F,
    feather_edge: 0.15F + feather,
    detail: Float::from_int(scatter.detail) / 65536.0F,
    density: Float::from_int(scatter.density),
    erosion_channel: if scatter.noise_octaves % 2 == 0 {
      1
    } else {
      3
    },
    place: NoisePlace::{
      c000: 0,
      c100: 0,
      c010: 0,
      c110: 0,
      c001: 0,
      c101: 0,
      c011: 0,
      c111: 0,
      x: 0.0F,
      y: 0.0F,
      z: 0.0F,
    },
  }
}

///|
// The density of a noise-source field at one place: its recipe run for that
// place, every lookup of the noise made once for the channels read there
fn noise_density(
  recipe : NoiseRecipe,
  texture : FixedArray[Byte],
  offset_x : Float,
  offset_y : Float,
  x : Float,
  y : Float,
  z : Float,
) -> Float {
  let place = recipe.place
  let mut qx = x * recipe.frequency + offset_x
  let mut qy = y * recipe.frequency + offset_y
  let mut qz = z * recipe.frequency
  if recipe.warp > 0.0F {
    place.locate(qx * 0.5F + 13.1F, qy * 0.5F + 7.7F, qz * 0.5F + 3.3F)
    let wx = noise_channel(place, texture, 2) * 2.0F - 1.0F
    let wy = noise_channel(place, texture, 3) * 2.0F - 1.0F
    let wz = (wx + wy) * 0.5F
    qx = qx + wx * recipe.warp * 1.5F
    qy = qy + wy * recipe.warp * 1.5F
    qz = qz + wz * recipe.warp * 1.5F
  }
  let mut sum = 0.0F
  let mut weight_sum = 0.0F
  let mut weight = 1.0F
  for octave in 0..<recipe.octaves {
    let scale = noise_scales[octave]
    place.locate(
      qx * scale + noise_shift_x[octave],
      qy * scale + noise_shift_y[octave],
      qz * scale + noise_shift_z[octave],
    )
    let value = noise_channel(place, texture, noise_value_channels[octave]) *
      2.0F -
      1.0F
    let cell = noise_channel(place, texture, noise_cell_channels[octave])
    sum = sum + ((1.0F - value.abs()) * 0.35F + cell * 0.65F) * weight
    weight_sum = weight_sum + weight
    weight = weight * 0.5F
  }
  let shape = sum / weight_sum
  let h = ((y - recipe.bottom) / recipe.height).clamp(min=0.0F, max=1.0F)
  let rise = if h > 0.3F { (h - 0.3F) * 1.2F } else { 0.0F }
  let mut density = ((shape - (1.0F - recipe.coverage) - rise) / 0.2F).clamp(
    min=0.0F,
    max=1.0F,
  )
  density = density * noise_smoothstep(0.15F, recipe.feather_edge, h)
  if recipe.detail > 0.0F {
    let scale = noise_scales[recipe.octaves]
    place.locate(qx * scale + 5.2F, qy * scale + 1.3F, qz * scale + 9.7F)
    let erosion = noise_channel(place, texture, recipe.erosion_channel)
    density = (density - erosion * recipe.detail * (0.3F + 0.7F * h)).clamp(
      min=0.0F,
      max=1.0F,
    )
  }
  density * recipe.density / 65536.0F
}

///|
// The density a noise-source field has at one place, as the grid sampleScatter
// reads is made for each of its points; 0 for any other field, for a field
// that is not there, or for a place no noise was given for it
pub fn World::scatter_density(
  self : World,
  index : Int32,
  texture : FixedArray[Byte],
  x : Float,
  y : Float,
  z : Float,
) -> Float {
  if index < 0 || index >= self.scatters.length() {
    return 0.0F
  }
  let scatter = self.scatters[index]
  if !scatter.alive || scatter.source != SCATTER_SOURCE_NOISE {
    return 0.0F
  }
  let entity = self.entities[index]
  noise_density(
    noise_recipe(scatter),
    texture,
    Float::from_int(entity.uv_offset_x()) / 65536.0F,
    Float::from_int(entity.uv_offset_y()) / 65536.0F,
    x,
    y,
    z,
  )
}

///|
pub fn World::scatter_sample(
  self : World,
  index : Int32,
  tick : Int32,
  field : FixedArray[Float],
  texture : FixedArray[Byte],
) -> Int32 {
  let scatter = self.scatters[index]
  if !scatter.alive {
    return 0
  }
  if scatter.source == SCATTER_SOURCE_EMITTER {
    return self.scatter_field(index, tick, field)
  }
  let n = scatter.resolution
  let cells = n * n * n
  let source = scatter_grid(cells)
  let colour = self.entities[index].color()
  let colour_r = Float::from_int((colour >> 16) & 0xFF) / 255.0F
  let colour_g = Float::from_int((colour >> 8) & 0xFF) / 255.0F
  let colour_b = Float::from_int(colour & 0xFF) / 255.0F
  let origin_x = Float::from_int(scatter.centre.x - scatter.half_extent.x) /
    65536.0F
  let origin_y = Float::from_int(scatter.centre.y - scatter.half_extent.y) /
    65536.0F
  let origin_z = Float::from_int(scatter.centre.z - scatter.half_extent.z) /
    65536.0F
  let step_x = Float::from_int(2 * scatter.half_extent.x) /
    65536.0F /
    Float::from_int(n)
  let step_y = Float::from_int(2 * scatter.half_extent.y) /
    65536.0F /
    Float::from_int(n)
  let step_z = Float::from_int(2 * scatter.half_extent.z) /
    65536.0F /
    Float::from_int(n)
  let entity = self.entities[index]
  let offset_x = Float::from_int(entity.uv_offset_x()) / 65536.0F
  let offset_y = Float::from_int(entity.uv_offset_y()) / 65536.0F
  // the recipe is read once for every point of the grid
  let recipe = noise_recipe(scatter)
  for z in 0..<n {
    let pz = origin_z + (Float::from_int(z) + 0.5F) * step_z
    for y in 0..<n {
      let py = origin_y + (Float::from_int(y) + 0.5F) * step_y
      for x in 0..<n {
        let px = origin_x + (Float::from_int(x) + 0.5F) * step_x
        let cell = (z * n + y) * n + x
        let density = noise_density(
          recipe, texture, offset_x, offset_y, px, py, pz,
        )
        source.density.unsafe_set(cell, density)
        source.red.unsafe_set(cell, density * colour_r)
        source.green.unsafe_set(cell, density * colour_g)
        source.blue.unsafe_set(cell, density * colour_b)
      }
    }
  }
  let zero = Array::make(cells, 0.0F)
  scatter_rebuild(source, n, scatter.operator, field, zero, zero, zero)
  cells
}

///|
test "scatter fields attach to emitters, validate their inputs and guard deletion" {
  let world = World::new()
  world.reset(23U)
  let still = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  let extent = Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, }
  assert_eq(world.scatter_count(), 0)
  assert_eq(
    world.set_scatter(
      99,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NOT_FOUND,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_emitter(still, 16, 0, 0, 0, 0, 60, 60, 7, -16 * ONE, 0, 0, 0, 0),
    ERR_NONE,
  )
  let plain = world.state_hash()
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      9 * ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      5 * ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      1,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      17,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      -1,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      65,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      -1,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE + 1,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      Vec3::zero(),
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::{ x: 15 * ONE, y: 0, z: 0, },
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
  assert_eq(world.scatter_count(), 0)
  assert_eq(
    world.set_scatter(
      still,
      16,
      64,
      ONE,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter_count(), 1)
  assert_true(world.state_hash() != plain)
  let field = world.scatter(world.find_index(still))
  assert_eq(field.resolution(), 16)
  assert_eq(field.iterations(), 64)
  assert_eq(field.diffusivity(), ONE)
  assert_eq(field.extinction(), ONE)
  assert_eq(field.emission(), ONE)
  assert_eq(field.half_extent().x, 4 * ONE)
  assert_eq(world.clear_scatter(still), ERR_NONE)
  assert_eq(world.clear_scatter(still), ERR_NOT_FOUND)
  assert_eq(world.scatter_count(), 0)
  assert_eq(world.scatter_hash(), 0x5CA77E12F10D4B66UL)
  assert_eq(
    world.set_scatter(
      still,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.clear_emitter(still), ERR_BUSY)
  assert_eq(world.delete_entity(still), ERR_BUSY)
  let others = [
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
    world.spawn(
      SHAPE_ORB,
      Vec3::zero(),
      Vec3::{ x: ONE, y: ONE, z: ONE, },
      Vec3::zero(),
      0xFFFFFF,
    ),
  ]
  for other in others {
    assert_eq(
      world.set_emitter(other, 4, 0, 0, 0, 0, 60, 60, 3, -16 * ONE, 0, 0, 0, 0),
      ERR_NONE,
    )
  }
  // the first field already counts, so only one more fits
  assert_eq(
    world.set_scatter(
      others[0],
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(
    world.set_scatter(
      others[1],
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_CAPACITY,
  )
  assert_eq(world.scatter_count(), 2)
  let copy = world.copy()
  assert_eq(copy.scatter_count(), 2)
  assert_eq(copy.scatter_hash(), world.scatter_hash())
  world.reset(23U)
  assert_eq(world.scatter_count(), 0)
}

///|
fn scatter_total(
  field : FixedArray[Float],
  cells : Int32,
  channel : Int32,
) -> Float {
  let mut total = 0.0F
  for cell in 0..<cells {
    total = total + field[cell * SCATTER_CHANNELS + channel]
  }
  total
}

///|
fn scatter_moment(
  field : FixedArray[Float],
  cells : Int32,
  n : Int32,
  axis : Int32,
) -> Float {
  let mut moment = 0.0F
  for cell in 0..<cells {
    let coordinate = Float::from_int(cell % n) +
      0.5F -
      Float::from_int(n) / 2.0F
    let offset = if axis == 0 { coordinate } else { 0.0F }
    moment = moment + field[cell * SCATTER_CHANNELS] * offset * offset
  }
  moment
}

///|
test "a scatter field keeps the mass its particles bring and spreads it by diffusion" {
  let world = World::new()
  world.reset(31U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  assert_eq(
    world.set_emitter(nozzle, 32, 0, 0, 0, 0, 60, 60, 5, -16 * ONE, 0, 0, 0, 0),
    ERR_NONE,
  )
  let extent = Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, }
  let cells = 16 * 16 * 16
  let sharp = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  assert_eq(
    world.set_scatter(
      nozzle,
      16,
      0,
      ONE,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter_field(world.find_index(nozzle), 0, sharp), cells)
  let mut mass = 0.0F
  for item in 0..<32 {
    let (_, _, _, weight) = world.particle(world.find_index(nozzle), item, 0)
    mass = mass + Float::from_int(weight) / 65536.0F
  }
  // without diffusion every particle lands in the eight cells around the origin
  assert_true((scatter_total(sharp, cells, 0) - mass).abs() < 0.0001F)
  assert_true(
    (scatter_moment(sharp, cells, 16, 0) - mass * 0.25F).abs() < 0.001F,
  )
  let centre = (7 * 16 + 7) * 16 + 7
  assert_true((sharp[centre * SCATTER_CHANNELS] - mass / 8.0F).abs() < 0.0001F)
  // the normal points out of the density, away from the origin
  assert_true(sharp[centre * SCATTER_CHANNELS + 1] < -0.5F)
  assert_true(sharp[centre * SCATTER_CHANNELS + 2] < -0.5F)
  assert_true(sharp[centre * SCATTER_CHANNELS + 3] < -0.5F)
  assert_true((sharp[centre * SCATTER_CHANNELS + 4] - 1.0F).abs() < 0.001F)
  assert_true((sharp[centre * SCATTER_CHANNELS + 5] - 0.25098F).abs() < 0.001F)
  assert_eq(sharp[centre * SCATTER_CHANNELS + 6], 0.0F)
  assert_eq(sharp[0], 0.0F)
  // a zero-flux diffusion keeps the mass and spreads it by 2 * rate * steps cells^2
  let soft = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  assert_eq(
    world.set_scatter(
      nozzle,
      16,
      16,
      ONE,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter_field(world.find_index(nozzle), 0, soft), cells)
  assert_true((scatter_total(soft, cells, 0) - mass).abs() < 0.0001F)
  let spread = scatter_moment(soft, cells, 16, 0) / mass
  assert_true((spread - 0.25F - 16.0F / 3.0F).abs() < 0.6F)
  for index in 0..<cells {
    assert_true(soft[index * SCATTER_CHANNELS] >= 0.0F)
  }
  let far = (7 * 16 + 7) * 16 + 10
  assert_true(soft[far * SCATTER_CHANNELS] > 0.0F)
  assert_true((soft[far * SCATTER_CHANNELS + 4] - 1.0F).abs() < 0.001F)
  // the field is a pure function of the tick
  let again = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  assert_eq(world.scatter_field(world.find_index(nozzle), 0, again), cells)
  for index in 0..<(cells * SCATTER_CHANNELS) {
    assert_eq(
      again[index].reinterpret_as_int(),
      soft[index].reinterpret_as_int(),
    )
  }
  let later = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  assert_eq(world.scatter_field(world.find_index(nozzle), 17, later), cells)
  let mut moved = 0
  for index in 0..<cells {
    if later[index * SCATTER_CHANNELS].reinterpret_as_int() !=
      soft[index * SCATTER_CHANNELS].reinterpret_as_int() {
      moved += 1
    }
  }
  assert_true(moved > 0)
}

///|
test "a scatter field follows its emitter through time" {
  let world = World::new()
  world.reset(37U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::{ x: 0, y: 0, z: 0, },
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFFFFFF,
  )
  assert_eq(
    world.set_emitter(
      nozzle,
      64,
      6 * ONE,
      0,
      0,
      8 * ONE,
      90,
      120,
      11,
      -16 * ONE,
      0,
      6,
      0,
      0,
    ),
    ERR_NONE,
  )
  let extent = Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, }
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      4,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  let cells = 8 * 8 * 8
  let early = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let late = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let index = world.find_index(nozzle)
  assert_eq(world.scatter_field(index, 10, early), cells)
  assert_eq(world.scatter_field(index, 40, late), cells)
  assert_true(scatter_total(early, cells, 0) > 0.0F)
  assert_true(scatter_total(late, cells, 0) > 0.0F)
  let mut rise_early = 0.0F
  let mut rise_late = 0.0F
  for cell in 0..<cells {
    let height = Float::from_int(cell / 64 % 8)
    rise_early = rise_early + early[cell * SCATTER_CHANNELS] * height
    rise_late = rise_late + late[cell * SCATTER_CHANNELS] * height
  }
  assert_true(
    rise_late / scatter_total(late, cells, 0) >
    rise_early / scatter_total(early, cells, 0),
  )
}

///|
fn scatter_edge_width(density : Array[Float], n : Int32) -> Float {
  let row = (n / 2 * n + n / 2) * n
  let mut high = -1.0F
  let mut low = -1.0F
  for x in 0..<(n - 1) {
    let before = density.unsafe_get(row + x)
    let after = density.unsafe_get(row + x + 1)
    if before > after {
      if before >= 0.9F && after < 0.9F {
        high = Float::from_int(x) + (before - 0.9F) / (before - after)
      }
      if before >= 0.1F && after < 0.1F {
        low = Float::from_int(x) + (before - 0.1F) / (before - after)
      }
    }
  }
  if high < 0.0F || low < 0.0F {
    Float::from_int(n)
  } else {
    low - high
  }
}

///|
fn scatter_density_sum(density : Array[Float]) -> Float {
  let mut total = 0.0F
  for cell in 0..<density.length() {
    total = total + density.unsafe_get(cell)
  }
  total
}

///|
test "edge-preserving diffusion keeps a step sharp where heat diffusion blurs it" {
  let n = 8
  let cells = n * n * n
  let sharp = scatter_grid(cells)
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        if x < n / 2 {
          sharp.density.unsafe_set((z * n + y) * n + x, 1.0F)
        }
      }
    }
  }
  let mass = scatter_density_sum(sharp.density)
  let mut heat = scatter_grid(cells)
  scatter_copy(sharp, heat)
  let mut edges = scatter_grid(cells)
  scatter_copy(sharp, edges)
  let mut swap_source = heat
  let mut swap_target = sharp
  let rate = 1.0F / 6.0F
  for _ in 0..<16 {
    scatter_step(
      swap_source,
      swap_target,
      scatter_weights(cells),
      n,
      SCATTER_ISOTROPIC,
      rate,
      0.0F,
      0.0F,
      0.0F,
    )
    let swapped = swap_source
    swap_source = swap_target
    swap_target = swapped
  }
  heat = swap_source
  swap_source = edges
  swap_target = sharp
  for _ in 0..<16 {
    scatter_step(
      swap_source,
      swap_target,
      scatter_weights(cells),
      n,
      SCATTER_ANISOTROPIC,
      rate,
      0.0F,
      0.0F,
      0.0F,
    )
    let swapped = swap_source
    swap_source = swap_target
    swap_target = swapped
  }
  edges = swap_source
  let heat_width = scatter_edge_width(heat.density, n)
  let edge_width = scatter_edge_width(edges.density, n)
  assert_true(heat_width > 3.0F)
  assert_true(edge_width < 1.5F)
  assert_true(edge_width < heat_width / 2.0F)
  assert_true((scatter_density_sum(heat.density) - mass).abs() < 0.0001F)
  assert_true((scatter_density_sum(edges.density) - mass).abs() < 0.0001F)
  for cell in 0..<cells {
    assert_true(edges.density.unsafe_get(cell) >= 0.0F)
    assert_true(edges.density.unsafe_get(cell) <= 1.0001F)
  }
}

///|
// the step as it was: every channel solved the six face rates again
fn scatter_diffuse_edges_again(
  density : Array[Float],
  value : Array[Float],
  out : Array[Float],
  n : Int32,
  rate : Float,
  edge : Float,
) -> Unit {
  let plane = n * n
  for z in 0..<n {
    for y in 0..<n {
      for x in 0..<n {
        let cell = (z * n + y) * n + x
        let here = value.unsafe_get(cell)
        let here_density = density.unsafe_get(cell)
        let mut sum = 0.0F
        if x > 0 {
          sum += (value.unsafe_get(cell - 1) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell - 1) - here_density).abs(),
              edge,
            )
        }
        if x < n - 1 {
          sum += (value.unsafe_get(cell + 1) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + 1) - here_density).abs(),
              edge,
            )
        }
        if y > 0 {
          sum += (value.unsafe_get(cell - n) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell - n) - here_density).abs(),
              edge,
            )
        }
        if y < n - 1 {
          sum += (value.unsafe_get(cell + n) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + n) - here_density).abs(),
              edge,
            )
        }
        if z > 0 {
          sum += (value.unsafe_get(cell - plane) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell - plane) - here_density).abs(),
              edge,
            )
        }
        if z < n - 1 {
          sum += (value.unsafe_get(cell + plane) - here) *
            scatter_edge_rate(
              rate,
              (density.unsafe_get(cell + plane) - here_density).abs(),
              edge,
            )
        }
        out.unsafe_set(cell, here + sum)
      }
    }
  }
}

///|
fn scatter_same_bits(a : Array[Float], b : Array[Float]) -> Bool {
  let mut same = true
  for cell in 0..<a.length() {
    if a[cell].reinterpret_as_int() != b[cell].reinterpret_as_int() {
      same = false
    }
  }
  same
}

///|
test "edge-preserving diffusion with shared face rates is the four-fold integration bit for bit" {
  let mut seed = 0x2545F491
  for n in [5, 7, 11] {
    let cells = n * n * n
    let source = scatter_grid(cells)
    for cell in 0..<cells {
      seed = seed * 1664525 + 1013904223
      let first = Float::from_int(seed & 0xFFFF) / 65536.0F
      seed = seed * 1664525 + 1013904223
      let second = Float::from_int(seed & 0xFFFF) / 65536.0F
      source.density.unsafe_set(cell, if first < 0.35F { 0.0F } else { first })
      source.red.unsafe_set(cell, first * 0.9F)
      source.green.unsafe_set(cell, second * 0.6F)
      source.blue.unsafe_set(cell, (1.0F - first) * 0.3F)
    }
    let mut mine = scatter_grid(cells)
    scatter_copy(source, mine)
    let mut mine_target = scatter_grid(cells)
    let mut again = scatter_grid(cells)
    scatter_copy(source, again)
    let mut again_target = scatter_grid(cells)
    let weights = scatter_weights(cells)
    let rate = 0.15F
    for _ in 0..<12 {
      scatter_step(
        mine,
        mine_target,
        weights,
        n,
        SCATTER_ANISOTROPIC,
        rate,
        0.0F,
        0.0F,
        0.0F,
      )
      let mine_swapped = mine
      mine = mine_target
      mine_target = mine_swapped
      let edge = scatter_peak(again.density) / 8.0F
      if edge > 0.0F {
        scatter_diffuse_edges_again(
          again.density,
          again.density,
          again_target.density,
          n,
          rate,
          edge,
        )
        scatter_diffuse_edges_again(
          again.density,
          again.red,
          again_target.red,
          n,
          rate,
          edge,
        )
        scatter_diffuse_edges_again(
          again.density,
          again.green,
          again_target.green,
          n,
          rate,
          edge,
        )
        scatter_diffuse_edges_again(
          again.density,
          again.blue,
          again_target.blue,
          n,
          rate,
          edge,
        )
      } else {
        scatter_copy(again, again_target)
      }
      let again_swapped = again
      again = again_target
      again_target = again_swapped
    }
    assert_true(scatter_same_bits(mine.density, again.density))
    assert_true(scatter_same_bits(mine.red, again.red))
    assert_true(scatter_same_bits(mine.green, again.green))
    assert_true(scatter_same_bits(mine.blue, again.blue))
  }
}

///|
fn scatter_centroid(
  field : FixedArray[Float],
  cells : Int32,
  n : Int32,
  axis : Int32,
) -> Float {
  let mut moment = 0.0F
  let mut total = 0.0F
  for cell in 0..<cells {
    let coordinate = match axis {
      0 => cell % n
      1 => cell / n % n
      _ => cell / (n * n)
    }
    let offset = Float::from_int(coordinate) + 0.5F - Float::from_int(n) / 2.0F
    let density = field[cell * SCATTER_CHANNELS]
    moment = moment + density * offset
    total = total + density
  }
  moment / total
}

///|
test "advection moves a field's centre of mass along the particles' velocity" {
  let world = World::new()
  world.reset(41U)
  let nozzle = world.spawn(
    SHAPE_ORB,
    Vec3::zero(),
    Vec3::{ x: ONE / 16, y: ONE / 16, z: ONE / 16, },
    Vec3::zero(),
    0xFF4000,
  )
  assert_eq(
    world.set_emitter(
      nozzle,
      32,
      ONE,
      0,
      0,
      0,
      60,
      60,
      9,
      -16 * ONE,
      0,
      0,
      0,
      0,
    ),
    ERR_NONE,
  )
  let extent = Vec3::{ x: 4 * ONE, y: 4 * ONE, z: 4 * ONE, }
  let cells = 8 * 8 * 8
  let still = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let moved = FixedArray::make(cells * SCATTER_CHANNELS, 0.0F)
  let index = world.find_index(nozzle)
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      60,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ISOTROPIC,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter_field(index, 0, still), cells)
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      60,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      SCATTER_ADVECT,
      0,
      0,
    ),
    ERR_NONE,
  )
  assert_eq(world.scatter(index).operator(), SCATTER_ADVECT)
  assert_eq(world.scatter_field(index, 0, moved), cells)
  // every step carries the field a further diffusivity / 60 seconds along the velocity: 60 steps make half a second
  let rise = scatter_centroid(moved, cells, 8, 1) -
    scatter_centroid(still, cells, 8, 1)
  assert_true(rise > 0.35F)
  assert_true(rise < 0.65F)
  assert_true(scatter_centroid(moved, cells, 8, 0).abs() < 0.05F)
  assert_true(
    scatter_total(moved, cells, 0) > 0.8F * scatter_total(still, cells, 0),
  )
  assert_eq(
    world.set_scatter(
      nozzle,
      8,
      60,
      ONE / 2,
      Vec3::zero(),
      extent,
      ONE,
      ONE,
      3,
      0,
      0,
    ),
    ERR_INVALID_VALUE,
  )
}
