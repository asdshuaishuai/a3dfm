///|
const SURFACE_GRID : Int32 = 46

///|
const SURFACE_CELLS : Int32 = SURFACE_GRID * SURFACE_GRID

///|
const SURFACE_RAIN_PERIOD : Int32 = 120

///|
const SURFACE_ONE : Int32 = 65_536

///|
priv struct Surface {
  mut mesh : Int32
  size_x : Int32
  size_z : Int32
  walled : Bool
  speed : Int32
  damping : Int32
  eruption : Int32
  period : Int32
  churn : Int32
  rain : Int32
  seed : Int32
  impacts : Bool
  level : Float
  height : FixedArray[Int32]
  velocity : FixedArray[Int32]
  next_height : FixedArray[Int32]
  next_velocity : FixedArray[Int32]
  active : FixedArray[Int32]
  left : FixedArray[Int32]
  right : FixedArray[Int32]
  above : FixedArray[Int32]
  below : FixedArray[Int32]
  retain : FixedArray[Int32]
  indices : FixedArray[Int32]
  mut index_count : Int32
  mut active_count : Int32
  mut tick : Int32
  mut changed : Bool
  previous_y : FixedArray[Int32]
}

///|
fn Surface::surface_cell(self : Surface, i : Int32, j : Int32) -> Bool {
  i >= 0 &&
  i < SURFACE_GRID &&
  j >= 0 &&
  j < SURFACE_GRID &&
  self.active[j * SURFACE_GRID + i] != 0
}

///|
fn surface_clamp(value : Int32, low : Int32, high : Int32) -> Int32 {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn surface_lesser(first : Int32, second : Int32) -> Int32 {
  if first < second {
    first
  } else {
    second
  }
}

///|
fn surface_mul(a : Int32, b : Int32) -> Int32 {
  ((a.to_int64() * b.to_int64() + 32_768L) >> 16).to_int()
}

///|
fn surface_noise(x : Int32, y : Int32, seed : Int32) -> Int32 {
  let mut value = x * 374761393 + y * 668265263 + seed * 1274126177
  value = (value ^ (value >> 13)) * 1274126177
  value ^ (value >> 16)
}

///|
fn surface_shrink(value : Int32, factor : Int32) -> Int32 {
  let product = value.to_int64() * factor.to_int64()
  if product >= 0L {
    (product / 65536L).to_int()
  } else {
    -(-product / 65536L).to_int()
  }
}

///|
fn Surface::surface_build(self : Surface) -> Unit {
  let centre = (SURFACE_GRID - 1) * SURFACE_ONE / 2
  let reach = SURFACE_GRID / 2 * SURFACE_ONE
  let reach_squared = reach.to_int64() * reach.to_int64()
  let mut active_count = 0
  for j in 0..<SURFACE_GRID {
    for i in 0..<SURFACE_GRID {
      let cell = j * SURFACE_GRID + i
      let offset_x = (i * SURFACE_ONE - centre).to_int64()
      let offset_z = (j * SURFACE_ONE - centre).to_int64()
      let active = if self.walled {
        offset_x * offset_x + offset_z * offset_z <= reach_squared
      } else {
        true
      }
      if active {
        self.active[cell] = 1
        active_count += 1
      } else {
        self.active[cell] = 0
      }
      for
        field in [
          self.height,
          self.velocity,
          self.next_height,
          self.next_velocity,
        ] {
        field[cell] = 0
      }
      self.left[cell] = j * SURFACE_GRID + (if i > 0 { i - 1 } else { i })
      self.right[cell] = j * SURFACE_GRID +
        (if i < SURFACE_GRID - 1 { i + 1 } else { i })
      self.above[cell] = (if j > 0 { j - 1 } else { j }) * SURFACE_GRID + i
      self.below[cell] = (if j < SURFACE_GRID - 1 { j + 1 } else { j }) *
        SURFACE_GRID +
        i
      let edge = surface_lesser(
        surface_lesser(i, SURFACE_GRID - 1 - i),
        surface_lesser(j, SURFACE_GRID - 1 - j),
      )
      let loss = if !self.walled && edge < 10 {
        (10 - edge) * SURFACE_ONE / 12 / 10
      } else {
        0
      }
      self.retain[cell] = surface_mul(
        SURFACE_ONE - self.damping / 40,
        SURFACE_ONE - loss,
      )
    }
  }
  self.active_count = active_count
  let mut count = 0
  for j in 0..<(SURFACE_GRID - 1) {
    for i in 0..<(SURFACE_GRID - 1) {
      if self.surface_cell(i, j) &&
        self.surface_cell(i + 1, j) &&
        self.surface_cell(i, j + 1) &&
        self.surface_cell(i + 1, j + 1) {
        let corner = j * SURFACE_GRID + i
        let across = corner + SURFACE_GRID
        self.indices[count] = corner
        self.indices[count + 1] = across + 1
        self.indices[count + 2] = corner + 1
        self.indices[count + 3] = corner
        self.indices[count + 4] = across
        self.indices[count + 5] = across + 1
        count += 6
      }
    }
  }
  self.index_count = count
  self.tick = 0
  self.changed = true
}

///|
fn Surface::impulse(
  self : Surface,
  centre_i : Int32,
  centre_j : Int32,
  radius : Int32,
  strength : Int32,
) -> Unit {
  let radius_squared = radius * radius
  let mut total = 0
  for j in (centre_j - radius)..<=(centre_j + radius) {
    for i in (centre_i - radius)..<=(centre_i + radius) {
      if self.surface_cell(i, j) {
        let dx = i - centre_i
        let dz = j - centre_j
        let distance = dx * dx + dz * dz
        if distance <= radius_squared {
          let weight = (radius_squared - distance) *
            SURFACE_ONE /
            radius_squared
          let added = surface_mul(strength, weight)
          self.velocity[j * SURFACE_GRID + i] += added
          total += added
        }
      }
    }
  }
  if self.active_count > 0 {
    let shared = total / self.active_count
    for cell in 0..<SURFACE_CELLS {
      if self.active[cell] != 0 {
        self.velocity[cell] -= shared
      }
    }
  }
}

///|
fn Surface::integrate(self : Surface) -> Unit {
  let c_squared = surface_mul(self.speed, 41 * SURFACE_ONE / 100)
  let smaller = surface_lesser(self.size_x, self.size_z)
  let limit = smaller / 8
  for cell in 0..<SURFACE_CELLS {
    if self.active[cell] == 0 {
      self.next_height[cell] = 0
      self.next_velocity[cell] = 0
    } else {
      let height = self.height[cell]
      let laplacian = self.height[self.left[cell]] +
        self.height[self.right[cell]] +
        self.height[self.above[cell]] +
        self.height[self.below[cell]] -
        4 * height
      let velocity = surface_shrink(
        self.velocity[cell] + surface_mul(c_squared, laplacian),
        self.retain[cell],
      )
      self.next_velocity[cell] = surface_clamp(velocity, -limit / 2, limit / 2)
      self.next_height[cell] = surface_clamp(
        height + self.next_velocity[cell],
        -limit,
        limit,
      )
    }
  }
  let mut flowing = false
  for cell in 0..<SURFACE_CELLS {
    self.height[cell] = self.next_height[cell]
    self.velocity[cell] = self.next_velocity[cell]
    if self.next_velocity[cell] != 0 {
      flowing = true
    }
  }
  if !flowing {
    for cell in 0..<SURFACE_CELLS {
      self.height[cell] = 0
    }
  }
}

///|
fn surface_cell_at(offset : Int32, size : Int32) -> Int32 {
  surface_clamp(
    surface_mul(offset + size / 2, (SURFACE_GRID - 1) * SURFACE_ONE) / size,
    0,
    SURFACE_GRID - 1,
  )
}

///|
fn Surface::step(self : Surface, impacts : FixedArray[Int32]) -> Unit {
  let target = self.tick + 1
  let centre = SURFACE_GRID / 2
  if self.period > 0 && self.eruption > 0 && (target - 1) % self.period == 0 {
    let strength = surface_mul(self.eruption, SURFACE_ONE / 10)
    self.impulse(centre, centre, SURFACE_GRID / 5, -strength / 2)
    self.impulse(centre, centre, SURFACE_GRID / 9, strength)
  }
  let churn = surface_mul(self.churn, 8 * SURFACE_ONE) / SURFACE_ONE
  for item in 0..<churn {
    let noise = surface_noise(item + 1, self.tick * 31 + 3, self.seed)
    let i = (noise & 0xFFFF) % SURFACE_GRID
    let j = ((noise >> 16) & 0xFFFF) % SURFACE_GRID
    if self.surface_cell(i, j) {
      let radius = 1 + ((noise >> 5) & 3)
      let magnitude = SURFACE_ONE / 384 + ((noise >> 8) & 127)
      self.impulse(
        i,
        j,
        radius,
        if ((noise >> 4) & 1) == 0 {
          magnitude
        } else {
          -magnitude
        },
      )
    }
  }
  for item in 0..<self.rain {
    let noise = surface_noise(item + 1, 71, self.seed)
    let phase = (noise & 0xFFFF) % SURFACE_RAIN_PERIOD
    if (target + phase) % SURFACE_RAIN_PERIOD == 0 {
      let i = ((noise >> 16) & 0xFFFF) % SURFACE_GRID
      let j = ((noise >> 3) & 0xFFFF) % SURFACE_GRID
      if self.surface_cell(i, j) {
        self.impulse(i, j, 2, -SURFACE_ONE / 40)
      }
    }
  }
  // droplets that crossed the surface level: impacts[0] counts (x, z) pairs
  for item in 0..<impacts[0] {
    let i = surface_cell_at(impacts[1 + item * 2], self.size_x)
    let j = surface_cell_at(impacts[2 + item * 2], self.size_z)
    if self.surface_cell(i, j) {
      self.impulse(
        i,
        j,
        2,
        -(SURFACE_ONE / 112 + SURFACE_ONE / 112 * (item & 127) / 128),
      )
    }
  }
  self.integrate()
  self.tick += 1
  self.changed = true
}

///|
fn Surface::vertices(self : Surface) -> Array[Float] {
  let span = (SURFACE_GRID - 1).to_int64()
  let step_x = self.size_x / (SURFACE_GRID - 1)
  let step_z = self.size_z / (SURFACE_GRID - 1)
  let data : Array[Float] = []
  for cell in 0..<SURFACE_CELLS {
    let i = cell % SURFACE_GRID
    let j = cell / SURFACE_GRID
    let x = ((2 * i - (SURFACE_GRID - 1)).to_int64() *
    self.size_x.to_int64() /
    (2 * span)).to_int()
    let z = ((2 * j - (SURFACE_GRID - 1)).to_int64() *
    self.size_z.to_int64() /
    (2 * span)).to_int()
    let slope_x = (self.height[self.right[cell]] - self.height[self.left[cell]]).to_int64() *
      65536L /
      (2 * step_x.to_int64())
    let slope_z = (self.height[self.below[cell]] - self.height[self.above[cell]]).to_int64() *
      65536L /
      (2 * step_z.to_int64())
    let nx = -Float::from_int(slope_x.to_int()) / 65536.0F
    let nz = -Float::from_int(slope_z.to_int()) / 65536.0F
    let length = (nx * nx + 1.0F + nz * nz).sqrt()
    let u = ((x + self.size_x / 2).to_int64() * 65536L / self.size_x.to_int64()).to_int()
    let v = ((z + self.size_z / 2).to_int64() * 65536L / self.size_z.to_int64()).to_int()
    data.push(Float::from_int(x) / 65536.0F)
    data.push(Float::from_int(self.height[cell]) / 65536.0F)
    data.push(Float::from_int(z) / 65536.0F)
    data.push(nx / length)
    data.push(1.0F / length)
    data.push(nz / length)
    data.push(Float::from_int(u) / 65536.0F)
    data.push(Float::from_int(v) / 65536.0F)
  }
  data
}

///|
fn surface_create(
  state : AppState,
  size : Float,
  walled : Bool,
  speed : Float,
  damping : Float,
  eruption : Float,
  period : Int32,
  churn : Float,
  rain : Int32,
  impacts : Bool,
  level : Float,
  seed : Int32,
) -> Surface {
  let surface = Surface::{
    mesh: 0,
    size_x: fixed(size),
    size_z: fixed(size),
    walled,
    speed: fixed(speed),
    damping: fixed(damping),
    eruption: fixed(eruption),
    period,
    churn: fixed(churn),
    rain,
    seed,
    impacts,
    level,
    height: FixedArray::make(SURFACE_CELLS, 0),
    velocity: FixedArray::make(SURFACE_CELLS, 0),
    next_height: FixedArray::make(SURFACE_CELLS, 0),
    next_velocity: FixedArray::make(SURFACE_CELLS, 0),
    active: FixedArray::make(SURFACE_CELLS, 0),
    left: FixedArray::make(SURFACE_CELLS, 0),
    right: FixedArray::make(SURFACE_CELLS, 0),
    above: FixedArray::make(SURFACE_CELLS, 0),
    below: FixedArray::make(SURFACE_CELLS, 0),
    retain: FixedArray::make(SURFACE_CELLS, 0),
    indices: FixedArray::make((SURFACE_GRID - 1) * (SURFACE_GRID - 1) * 6, 0),
    index_count: 0,
    active_count: 0,
    tick: 0,
    changed: false,
    previous_y: FixedArray::make(1024, 0),
  }
  surface.surface_build()
  let indices : Array[Float] = []
  for index in 0..<surface.index_count {
    indices.push(Float::from_int(surface.indices[index]))
  }
  let uploaded = call_engine(state, "uploadMesh", [
    to_js(js_array_from(surface.vertices())),
    to_js(js_array_from(indices)),
  ])
  surface.mesh = js_int(uploaded, "id")
  surface
}

///|
fn surface_advance(state : AppState, surface : Surface, tick : Int32) -> Unit {
  let plan = call_engine(state, "renderAt", [to_js(tick)])
  let impacts = FixedArray::make(1 + 2 * 256, 0)
  if surface.impacts {
    surface_collect_impacts(surface, plan, impacts, tick)
  }
  if tick < surface.tick {
    surface.surface_build()
  }
  while surface.tick < tick {
    surface.step(impacts)
  }
  if surface.changed && surface.mesh > 0 {
    ignore(
      call_engine(state, "updateMesh", [
        to_js(surface.mesh),
        to_js(js_array_from(surface.vertices())),
      ]),
    )
    surface.changed = false
  }
}

///|
fn surface_collect_impacts(
  surface : Surface,
  plan : JsValue,
  impacts : FixedArray[Int32],
  tick : Int32,
) -> Unit {
  let draws = js_get(plan, "draws")
  let level = fixed(surface.level)
  let mut cursor = 0
  for index in 0..<js_array_length(draws) {
    let draw = js_array_get(draws, index)
    let count = js_int(draw, "particleCount")
    if count <= 0 {
      continue
    }
    let matrices : JsFloat32Array = from_js(js_get(draw, "particleMatrices"))
    for item in 0..<count {
      let base = item * 25 + 12
      let x = fixed(float_get(matrices, base))
      let y = fixed(float_get(matrices, base + 1))
      let z = fixed(float_get(matrices, base + 2))
      let slot = cursor + item
      let previous = if slot < 1024 { surface.previous_y[slot] } else { 0 }
      if previous > level &&
        y <= level &&
        tick == surface.tick + 1 &&
        impacts[0] < 256 {
        let found = impacts[0]
        impacts[1 + found * 2] = x
        impacts[2 + found * 2] = z
        impacts[0] = found + 1
      }
      if slot < 1024 {
        surface.previous_y[slot] = if float_get(matrices, item * 25) > 0.0F {
          y
        } else {
          0
        }
      }
    }
    cursor += count
  }
}

///|
fn surface_attach(state : AppState, surface : Surface, color : Int32) -> Int32 {
  let config = js_object_new()
  js_set(config, "meshId", to_js(surface.mesh))
  js_set(config, "color", to_js(color))
  js_set(
    config,
    "position",
    to_js(vec3_array(Vec3F::{ x: 0.0F, y: surface.level, z: 0.0F, })),
  )
  let spawned = call_engine(state, "spawnMesh", [to_js(config)])
  js_int(spawned, "lastSpawned")
}

///|
fn surface_sample(surface : Surface) -> JsObject {
  let mut low = 0
  let mut high = 0
  for cell in 0..<SURFACE_CELLS {
    if surface.active[cell] != 0 {
      low = surface_lesser(low, surface.height[cell])
      if surface.height[cell] > high {
        high = surface.height[cell]
      }
    }
  }
  let sample = js_object_new()
  js_set(sample, "tick", to_js(surface.tick))
  js_set(sample, "min", to_js(Float::from_int(low) / 65536.0F))
  js_set(sample, "max", to_js(Float::from_int(high) / 65536.0F))
  sample
}
