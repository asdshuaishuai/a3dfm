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
pub struct SkyTable {
  shade : FixedArray[Float]
  physical : FixedArray[Float]
  glow : FixedArray[Float]
  table : FixedArray[Float]
  mut glow_x : Int32
  mut glow_y : Int32
  mut glow_z : Int32
  mut glow_ready : Bool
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
    glow_x: 0,
    glow_y: 0,
    glow_z: 0,
    glow_ready: false,
    shade_ready: false,
    physical_ready: false,
    integrations: 0,
    peak: 1.0F,
  }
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
  Float::from_double(@math.cos(value.to_double()))
}

///|
fn sky_sin(value : Float) -> Float {
  Float::from_double(@math.sin(value.to_double()))
}

///|
fn sky_linear(colour : Int32, channel : Int32) -> Float {
  @math.powf(Float::from_int((colour >> channel) & 0xFF) / 255.0F, 2.2F)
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
// one pass over every sample direction of every cell; each flag says which of the
// three sums the pass accumulates (the others are left as they were)
fn sky_integrate(
  table : SkyTable,
  flat_x : Float,
  flat_z : Float,
  toward_x : Float,
  toward_y : Float,
  toward_z : Float,
  shade : Bool,
  physical : Bool,
  glow : Bool,
) -> Unit {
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
      let normal_x = ring * (flat_x * cosine - flat_z * sine)
      let normal_z = ring * (flat_x * sine + flat_z * cosine)
      let (cross_x, cross_y, cross_z) = if height > 0.9F || height < -0.9F {
        sky_cross(1.0F, 0.0F, 0.0F, normal_x, height, normal_z)
      } else {
        sky_cross(0.0F, 1.0F, 0.0F, normal_x, height, normal_z)
      }
      let (tangent_x, tangent_y, tangent_z) = sky_norm(
        cross_x, cross_y, cross_z,
      )
      let (bitangent_x, bitangent_y, bitangent_z) = sky_cross(
        normal_x, height, normal_z, tangent_x, tangent_y, tangent_z,
      )
      let mut sum_shade = 0.0F
      let mut sum_physical_r = 0.0F
      let mut sum_physical_g = 0.0F
      let mut sum_physical_b = 0.0F
      let mut sum_glow = 0.0F
      for ring_index in 0..<SKY_RINGS {
        let spread = along[ring_index]
        let around = sideways[ring_index]
        for azimuth in 0..<SKY_AZIMUTHS {
          let step_x = around *
            (tangent_x * turn_cos[azimuth] + bitangent_x * turn_sin[azimuth]) +
            normal_x * spread
          let step_y = around *
            (tangent_y * turn_cos[azimuth] + bitangent_y * turn_sin[azimuth]) +
            height * spread
          let step_z = around *
            (tangent_z * turn_cos[azimuth] + bitangent_z * turn_sin[azimuth]) +
            normal_z * spread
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
          if glow {
            let facing = step_x * toward_x +
              step_y * toward_y +
              step_z * toward_z
            sum_glow += @math.powf(
              if facing > 0.0F {
                facing
              } else {
                0.0F
              },
              160.0F,
            )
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
      if glow {
        table.glow[cell] = sum_glow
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
  if glow {
    table.glow_ready = true
  }
  table.integrations += 1
}

///|
// the irradiance of the analytic sky, integrated over the hemisphere around each
// table normal. The table is linear in the ambient colour and in the light colour:
// the sums over the sample directions depend on the geometry and on the light
// direction alone, so they are integrated once and only combined per emit
pub fn SkyTable::emit(
  self : SkyTable,
  ambient_colour : Int32,
  ambient_intensity : Int32,
  sky_strength : Int32,
  light_colour : Int32,
  light_x : Int32,
  light_y : Int32,
  light_z : Int32,
) -> Unit {
  let intensity = Float::from_int(ambient_intensity) / 65536.0F
  let dome = Float::from_int(sky_strength) / 65536.0F
  let lit = dome > 0.0001F
  let shade = !self.shade_ready && !lit
  let physical = lit && !self.physical_ready
  let glow = lit &&
    (
      !self.glow_ready ||
      self.glow_x != light_x ||
      self.glow_y != light_y ||
      self.glow_z != light_z
    )
  // the sums that do not see the light are integrated once, in a frame of their
  // own: by azimuth they are symmetric up to the sampling, so tying them to the
  // light would make the table follow the light and depend on where it was
  if shade || physical {
    sky_integrate(self, 1.0F, 0.0F, 0.0F, 0.0F, 0.0F, shade, physical, false)
  }
  if glow {
    let position_x = Float::from_int(light_x) / 65536.0F
    let position_y = Float::from_int(light_y) / 65536.0F
    let position_z = Float::from_int(light_z) / 65536.0F
    let (toward_x, toward_y, toward_z) = sky_norm(
      position_x, position_y, position_z,
    )
    let (flat_x, _, flat_z) = sky_norm(toward_x, 0.0F, toward_z)
    sky_integrate(
      self, flat_x, flat_z, toward_x, toward_y, toward_z, false, false, true,
    )
    self.glow_x = light_x
    self.glow_y = light_y
    self.glow_z = light_z
  }
  let ambient_r = sky_linear(ambient_colour, 16)
  let ambient_g = sky_linear(ambient_colour, 8)
  let ambient_b = sky_linear(ambient_colour, 0)
  let light_r = sky_linear(light_colour, 16)
  let light_g = sky_linear(light_colour, 8)
  let light_b = sky_linear(light_colour, 0)
  let inverse = 1.0F / Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  let halo = 2.5F * dome
  let mut peak = 0.0F
  let cells = SKY_CELLS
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
