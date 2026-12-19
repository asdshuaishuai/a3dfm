///|
pub const SKY_COLUMNS : Int32 = 16

///|
pub const SKY_ROWS : Int32 = 32

///|
pub const SKY_CELLS : Int32 = (SKY_COLUMNS + 1) * SKY_ROWS

///|
const SKY_RINGS : Int32 = 20

///|
const SKY_AZIMUTHS : Int32 = 20

///|
// the sun's glow in the table: the share of the glow lobe that stands above a
// surface's horizon, by the cosine of the angle between the surface's normal
// and the direction to the light. A word a 256th of the way from the cosine
// where the lobe first touches the horizon to the one where it has left it
pub const SKY_LOBE_WORDS : Int32 = 257

///|
// how far from the light the lobe is followed: cos^160 has fallen below 5e-5
pub const SKY_LOBE_REACH : Float = 0.34906585F

///|
// the mean of cos^160 over a hemisphere, the whole of the lobe standing on
// one side: the integral of cos^160 sin from the pole to the horizon is 1/161
pub const SKY_LOBE_MEAN : Float = 0.00621118F

///|
pub struct SkyTable {
  shade : FixedArray[Float]
  physical : FixedArray[Float]
  glow : FixedArray[Float]
  table : FixedArray[Float]
  lobe : FixedArray[Float]
  mut lobe_ready : Bool
  mut shade_ready : Bool
  mut physical_ready : Bool
  mut integrations : Int32
  mut peak : Float
}

///|
pub fn SkyTable::new() -> SkyTable {
  let cells = SKY_CELLS
  SkyTable::{
    shade: FixedArray::make(cells, 0.0F),
    physical: FixedArray::make(cells * 3, 0.0F),
    glow: FixedArray::make(cells, 0.0F),
    table: FixedArray::make(cells * 3, 0.0F),
    lobe: FixedArray::make(SKY_LOBE_WORDS, 0.0F),
    lobe_ready: false,
    shade_ready: false,
    physical_ready: false,
    integrations: 0,
    peak: 1.0F,
  }
}

///|
fn sky_tan(value : Float) -> Float {
  Float::from_double(@fixed.dtan(value.to_double()))
}

///|
// cos^160 as a ladder of squares: what powf gave, without the call
fn sky_lobe_weight(cosine : Float) -> Float {
  let square = cosine * cosine
  let fourth = square * square
  let fifth = fourth * cosine
  let tenth = fifth * fifth
  let twentieth = tenth * tenth
  let fortieth = twentieth * twentieth
  let eightieth = fortieth * fortieth
  eightieth * eightieth
}

///|
// the share of a ring of radius `theta` around the light that lies above a
// horizon the light stands `delta` above: the ring is cut by a great circle
fn sky_ring_share(theta : Float, delta : Float) -> Float {
  let edge = -(sky_tan(delta) / sky_tan(theta))
  let edge = if edge < -1.0F {
    -1.0F
  } else if edge > 1.0F {
    1.0F
  } else {
    edge
  }
  Float::from_double(@fixed.dacos(edge.to_double())) / 3.1415927F
}

///|
// the lobe table: for every cosine in the range where the lobe straddles the
// horizon, the share of the lobe's weight that stands above it, as a sum over
// 256 rings around the light. A one-time pass, about 12 ms in Node; 512 rings
// read the same to a part in ten thousand
fn sky_lobe_build(table : SkyTable) -> Unit {
  let steps = 256
  let width = SKY_LOBE_REACH / Float::from_int(steps)
  let span = sky_sin(SKY_LOBE_REACH)
  let deltas = FixedArray::make(SKY_LOBE_WORDS, 0.0F)
  for word in 0..<SKY_LOBE_WORDS {
    let cosine = -span +
      2.0F * span * Float::from_int(word) / Float::from_int(SKY_LOBE_WORDS - 1)
    deltas[word] = Float::from_double(@fixed.dasin(cosine.to_double()))
  }
  let shares = FixedArray::make(SKY_LOBE_WORDS, 0.0F)
  let mut total = 0.0F
  for step in 0..<steps {
    let theta = (Float::from_int(step) + 0.5F) * width
    let weight = sky_lobe_weight(sky_cos(theta)) * sky_sin(theta) * width
    total += weight
    for word in 0..<SKY_LOBE_WORDS {
      shares[word] += weight * sky_ring_share(theta, deltas[word])
    }
  }
  // in the units of the other sums, which are sums over 400 samples
  let unit = SKY_LOBE_MEAN * Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  for word in 0..<SKY_LOBE_WORDS {
    table.lobe[word] = shares[word] / total * unit
  }
  table.lobe_ready = true
}

///|
// the glow a surface receives from a light `facing` its normal, by the cosine
// of that angle: the whole lobe inside seventy degrees, none past a hundred
// and ten, and between them a word of the table, or the two it lies between
fn sky_lobe(table : SkyTable, facing : Float) -> Float {
  let span = sky_sin(SKY_LOBE_REACH)
  let whole = SKY_LOBE_MEAN * Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  if facing >= span {
    return whole
  }
  if facing <= -span {
    return 0.0F
  }
  let place = (facing + span) /
    (2.0F * span) *
    Float::from_int(SKY_LOBE_WORDS - 1)
  let low = place.to_int()
  if low >= SKY_LOBE_WORDS - 1 {
    return table.lobe[SKY_LOBE_WORDS - 1]
  }
  let near = table.lobe[low]
  near + (table.lobe[low + 1] - near) * (place - Float::from_int(low))
}

///|
pub fn SkyTable::value(self : SkyTable, index : Int32) -> Float {
  self.table[index]
}

///|
pub fn SkyTable::peak(self : SkyTable) -> Float {
  self.peak
}

///|
fn sky_smooth(low : Float, high : Float, value : Float) -> Float {
  let mut t = (value - low) / (high - low)
  if t < 0.0F {
    t = 0.0F
  }
  if t > 1.0F {
    t = 1.0F
  }
  t * t * (3.0F - 2.0F * t)
}

///|
fn sky_cos(value : Float) -> Float {
  Float::from_double(@fixed.dcos(value.to_double()))
}

///|
fn sky_sin(value : Float) -> Float {
  Float::from_double(@fixed.dsin(value.to_double()))
}

///|
fn sky_linear(colour : Int32, channel : Int32, colour_space : Int32) -> Float {
  colour_to_linear(
    Float::from_int((colour >> channel) & 0xFF) / 255.0F,
    colour_space,
  )
}

///|
fn sky_norm(x : Float, y : Float, z : Float) -> (Float, Float, Float) {
  let inverse = 1.0F / (x * x + y * y + z * z).sqrt()
  (x * inverse, y * inverse, z * inverse)
}

///|
fn sky_cross(
  ax : Float,
  ay : Float,
  az : Float,
  bx : Float,
  by : Float,
  bz : Float,
) -> (Float, Float, Float) {
  (ay * bz - az * by, az * bx - ax * bz, ax * by - ay * bx)
}

///|
// one pass over every sample direction of every cell; each flag says which of
// the two sums the pass accumulates (the other is left as it was)
fn sky_integrate(table : SkyTable, shade : Bool, physical : Bool) -> Unit {
  let along = FixedArray::make(SKY_RINGS, 0.0F)
  let sideways = FixedArray::make(SKY_RINGS, 0.0F)
  for ring_index in 0..<SKY_RINGS {
    let spread = ((Float::from_int(ring_index) + 0.5F) /
    Float::from_int(SKY_RINGS)).sqrt()
    along[ring_index] = spread
    sideways[ring_index] = (1.0F - spread * spread).sqrt()
  }
  let turn_cos = FixedArray::make(SKY_AZIMUTHS, 0.0F)
  let turn_sin = FixedArray::make(SKY_AZIMUTHS, 0.0F)
  for azimuth in 0..<SKY_AZIMUTHS {
    let turn = 6.2831853F *
      Float::from_int(azimuth) /
      Float::from_int(SKY_AZIMUTHS)
    turn_cos[azimuth] = sky_cos(turn)
    turn_sin[azimuth] = sky_sin(turn)
  }
  let angle_cos = FixedArray::make(SKY_COLUMNS + 1, 0.0F)
  let angle_sin = FixedArray::make(SKY_COLUMNS + 1, 0.0F)
  for column in 0..<(SKY_COLUMNS + 1) {
    let angle = -3.1415927F +
      6.2831853F * Float::from_int(column) / Float::from_int(SKY_COLUMNS)
    angle_cos[column] = sky_cos(angle)
    angle_sin[column] = sky_sin(angle)
  }
  let mut cell = 0
  for row in 0..<SKY_ROWS {
    let height = -1.0F +
      2.0F * (Float::from_int(row) + 0.5F) / Float::from_int(SKY_ROWS)
    let ring = (1.0F - height * height).sqrt()
    for column in 0..<(SKY_COLUMNS + 1) {
      let cosine = angle_cos[column]
      let sine = angle_sin[column]
      let normal_x = ring * cosine
      let normal_z = ring * sine
      let (cross_x, cross_y, cross_z) = if height > 0.9F || height < -0.9F {
        sky_cross(1.0F, 0.0F, 0.0F, normal_x, height, normal_z)
      } else {
        sky_cross(0.0F, 1.0F, 0.0F, normal_x, height, normal_z)
      }
      let (tangent_x, tangent_y, tangent_z) = sky_norm(
        cross_x, cross_y, cross_z,
      )
      let (_, bitangent_y, _) = sky_cross(
        normal_x, height, normal_z, tangent_x, tangent_y, tangent_z,
      )
      let mut sum_shade = 0.0F
      let mut sum_physical_r = 0.0F
      let mut sum_physical_g = 0.0F
      let mut sum_physical_b = 0.0F
      for ring_index in 0..<SKY_RINGS {
        let spread = along[ring_index]
        let around = sideways[ring_index]
        for azimuth in 0..<SKY_AZIMUTHS {
          // both sums see the height of the sample direction alone
          let step_y = around *
            (tangent_y * turn_cos[azimuth] + bitangent_y * turn_sin[azimuth]) +
            height * spread
          if shade {
            let upper = 0.28F + 0.8F * sky_smooth(-0.15F, 0.65F, step_y)
            sum_shade += 0.32F + upper * sky_smooth(-0.35F, 0.05F, step_y)
          }
          if physical {
            let lift = @math.powf(sky_smooth(0.0F, 1.0F, step_y), 0.55F)
            let blend = sky_smooth(-0.06F, 0.05F, step_y)
            sum_physical_r += 0.5F +
              (1.25F + (0.55F - 1.25F) * lift - 0.5F) * blend
            sum_physical_g += 0.4F +
              (1.25F + (0.72F - 1.25F) * lift - 0.4F) * blend
            sum_physical_b += 0.32F +
              (1.25F + (1.0F - 1.25F) * lift - 0.32F) * blend
          }
        }
      }
      if shade {
        table.shade[cell] = sum_shade
      }
      if physical {
        table.physical[cell * 3] = sum_physical_r
        table.physical[cell * 3 + 1] = sum_physical_g
        table.physical[cell * 3 + 2] = sum_physical_b
      }
      cell += 1
    }
  }
  if shade {
    table.shade_ready = true
  }
  if physical {
    table.physical_ready = true
  }
  table.integrations += 1
}

///|
// the irradiance of the analytic sky, integrated over the hemisphere around each
// table normal. The table is linear in the ambient colour and in the light colour:
// the sums over the sample directions depend on the geometry alone, so they are
// integrated once and only combined per emit. The glow is not a sum at all: the
// lobe turns with the light, so what a surface receives depends on the cosine
// between its normal and the direction to the light and on nothing else, and
// that is one table of its own. `view` is the light as its camera sees it
pub fn SkyTable::emit(
  self : SkyTable,
  ambient_colour : Int32,
  ambient_intensity : Int32,
  sky_strength : Int32,
  light_colour : Int32,
  view_x : Int32,
  view_y : Int32,
  view_z : Int32,
  colour_space : Int32,
) -> Unit {
  let intensity = Float::from_int(ambient_intensity) / 65536.0F
  let dome = Float::from_int(sky_strength) / 65536.0F
  let lit = dome > 0.0001F
  let shade = !self.shade_ready && !lit
  let physical = lit && !self.physical_ready
  if shade || physical {
    sky_integrate(self, shade, physical)
  }
  if lit {
    if !self.lobe_ready {
      sky_lobe_build(self)
    }
    // in a frame turned so that the light's flat direction is the first axis,
    // a cell's normal meets the light at the cosine of its ring times the
    // column's angle, scaled by the light's own distance from the vertical
    let (_, height, _) = sky_norm(
      Float::from_int(view_x) / 65536.0F,
      Float::from_int(view_y) / 65536.0F,
      Float::from_int(view_z) / 65536.0F,
    )
    let flat = (1.0F - height * height).sqrt()
    let mut cell = 0
    for row in 0..<SKY_ROWS {
      let ring_y = -1.0F +
        2.0F * (Float::from_int(row) + 0.5F) / Float::from_int(SKY_ROWS)
      let ring = (1.0F - ring_y * ring_y).sqrt()
      for column in 0..<(SKY_COLUMNS + 1) {
        let angle = -3.1415927F +
          6.2831853F * Float::from_int(column) / Float::from_int(SKY_COLUMNS)
        let facing = ring * sky_cos(angle) * flat + ring_y * height
        self.glow[cell] = sky_lobe(self, facing)
        cell += 1
      }
    }
  }
  let ambient_r = sky_linear(ambient_colour, 16, colour_space)
  let ambient_g = sky_linear(ambient_colour, 8, colour_space)
  let ambient_b = sky_linear(ambient_colour, 0, colour_space)
  let light_r = sky_linear(light_colour, 16, colour_space)
  let light_g = sky_linear(light_colour, 8, colour_space)
  let light_b = sky_linear(light_colour, 0, colour_space)
  let inverse = 1.0F / Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  let halo = 2.5F * dome
  let cells = SKY_CELLS
  let mut peak = 0.0F
  for cell in 0..<cells {
    for channel in 0..<3 {
      let ambient = if channel == 0 {
        ambient_r
      } else if channel == 1 {
        ambient_g
      } else {
        ambient_b
      }
      let light = if channel == 0 {
        light_r
      } else if channel == 1 {
        light_g
      } else {
        light_b
      }
      let value = if lit {
        (
          ambient * self.physical[cell * 3 + channel] +
          light * self.glow[cell] * halo
        ) *
        inverse *
        intensity
      } else {
        ambient * self.shade[cell] * inverse * intensity
      }
      self.table[cell * 3 + channel] = value
      if value > peak {
        peak = value
      }
    }
  }
  if peak <= 0.0F {
    peak = 1.0F
  }
  self.peak = peak
}
