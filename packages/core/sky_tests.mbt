///|
priv struct SkyFrame {
  nx : Float
  ny : Float
  nz : Float
  tx : Float
  ty : Float
  tz : Float
  bx : Float
  by : Float
  bz : Float
}

///|
fn sky_frame(
  ring : Float,
  height : Float,
  flat_x : Float,
  flat_z : Float,
  cosine : Float,
  sine : Float,
) -> SkyFrame {
  let normal_x = ring * (flat_x * cosine - flat_z * sine)
  let normal_z = ring * (flat_x * sine + flat_z * cosine)
  let (cross_x, cross_y, cross_z) = if height > 0.9F || height < -0.9F {
    sky_cross(1.0F, 0.0F, 0.0F, normal_x, height, normal_z)
  } else {
    sky_cross(0.0F, 1.0F, 0.0F, normal_x, height, normal_z)
  }
  let (tangent_x, tangent_y, tangent_z) = sky_norm(cross_x, cross_y, cross_z)
  let (bitangent_x, bitangent_y, bitangent_z) = sky_cross(
    normal_x, height, normal_z, tangent_x, tangent_y, tangent_z,
  )
  SkyFrame::{
    nx: normal_x,
    ny: height,
    nz: normal_z,
    tx: tangent_x,
    ty: tangent_y,
    tz: tangent_z,
    bx: bitangent_x,
    by: bitangent_y,
    bz: bitangent_z,
  }
}

///|
fn SkyFrame::step(
  self : SkyFrame,
  around : Float,
  spread : Float,
  cosine : Float,
  sine : Float,
) -> (Float, Float, Float) {
  (
    around * (self.tx * cosine + self.bx * sine) + self.nx * spread,
    around * (self.ty * cosine + self.by * sine) + self.ny * spread,
    around * (self.tz * cosine + self.bz * sine) + self.nz * spread,
  )
}

///|
// the table as it was integrated before the sums were factored out: every sample
// carries the colours, so a colour change meant integrating the hemisphere again.
// `own_frame` says where the sums that do not see the light take their sample
// directions from: their own frame, or the light's as before
fn sky_reference(
  ambient_colour : Int32,
  ambient_intensity : Int32,
  sky_strength : Int32,
  light_colour : Int32,
  light_x : Int32,
  light_y : Int32,
  light_z : Int32,
  own_frame : Bool,
) -> (FixedArray[Float], Float) {
  let intensity = Float::from_int(ambient_intensity) / 65536.0F
  let dome = Float::from_int(sky_strength) / 65536.0F
  let light_xf = Float::from_int(light_x) / 65536.0F
  let light_yf = Float::from_int(light_y) / 65536.0F
  let light_zf = Float::from_int(light_z) / 65536.0F
  let ambient_r = sky_linear(ambient_colour, 16)
  let ambient_g = sky_linear(ambient_colour, 8)
  let ambient_b = sky_linear(ambient_colour, 0)
  let light_r = sky_linear(light_colour, 16)
  let light_g = sky_linear(light_colour, 8)
  let light_b = sky_linear(light_colour, 0)
  let (toward_x, toward_y, toward_z) = sky_norm(light_xf, light_yf, light_zf)
  let (light_flat_x, _, light_flat_z) = sky_norm(toward_x, 0.0F, toward_z)
  let (flat_x, flat_z) = if own_frame {
    (1.0F, 0.0F)
  } else {
    (light_flat_x, light_flat_z)
  }
  let table = FixedArray::make(SKY_CELLS * 3, 0.0F)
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
  let mut peak = 0.0F
  let mut cell = 0
  let inverse_samples = 1.0F / Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  for row in 0..<SKY_ROWS {
    let height = -1.0F +
      2.0F * (Float::from_int(row) + 0.5F) / Float::from_int(SKY_ROWS)
    let ring = (1.0F - height * height).sqrt()
    for column in 0..<(SKY_COLUMNS + 1) {
      let cosine = angle_cos[column]
      let sine = angle_sin[column]
      let own = sky_frame(ring, height, flat_x, flat_z, cosine, sine)
      let lit = sky_frame(
        ring, height, light_flat_x, light_flat_z, cosine, sine,
      )
      let mut sum_r = 0.0F
      let mut sum_g = 0.0F
      let mut sum_b = 0.0F
      for ring_index in 0..<SKY_RINGS {
        let spread = along[ring_index]
        let around = sideways[ring_index]
        for azimuth in 0..<SKY_AZIMUTHS {
          let (_, step_y, _) = own.step(
            around,
            spread,
            turn_cos[azimuth],
            turn_sin[azimuth],
          )
          let upper = 0.28F + 0.8F * sky_smooth(-0.15F, 0.65F, step_y)
          let shade = 0.32F + upper * sky_smooth(-0.35F, 0.05F, step_y)
          if dome > 0.0001F {
            let lift = @math.powf(sky_smooth(0.0F, 1.0F, step_y), 0.55F)
            let blend = sky_smooth(-0.06F, 0.05F, step_y)
            let (step_x, step_y_lit, step_z) = lit.step(
              around,
              spread,
              turn_cos[azimuth],
              turn_sin[azimuth],
            )
            let facing = step_x * toward_x +
              step_y_lit * toward_y +
              step_z * toward_z
            let sunglow = @math.powf(
              if facing > 0.0F {
                facing
              } else {
                0.0F
              },
              160.0F,
            )
            let physical_r = 0.5F +
              (1.25F + (0.55F - 1.25F) * lift - 0.5F) * blend
            let physical_g = 0.4F +
              (1.25F + (0.72F - 1.25F) * lift - 0.4F) * blend
            let physical_b = 0.32F +
              (1.25F + (1.0F - 1.25F) * lift - 0.32F) * blend
            let glow = sunglow * 2.5F * dome
            sum_r += shade * ambient_r +
              (ambient_r * (physical_r - shade) + light_r * glow)
            sum_g += shade * ambient_g +
              (ambient_g * (physical_g - shade) + light_g * glow)
            sum_b += shade * ambient_b +
              (ambient_b * (physical_b - shade) + light_b * glow)
          } else {
            sum_r += shade * ambient_r
            sum_g += shade * ambient_g
            sum_b += shade * ambient_b
          }
        }
      }
      table[cell * 3] = sum_r * inverse_samples * intensity
      table[cell * 3 + 1] = sum_g * inverse_samples * intensity
      table[cell * 3 + 2] = sum_b * inverse_samples * intensity
      for channel in 0..<3 {
        let value = table[cell * 3 + channel]
        if value > peak {
          peak = value
        }
      }
      cell += 1
    }
  }
  (table, peak)
}

///|
// what the runtime ships: the table normalised by its own truncated peak, to 8 bits
fn sky_bytes(table : FixedArray[Float], peak : Float) -> FixedArray[Int32] {
  let inverse = 1.0F / (Float::from_int((peak * 65536.0F).to_int()) / 65536.0F)
  let bytes = FixedArray::make(SKY_CELLS * 3, 0)
  for index in 0..<(SKY_CELLS * 3) {
    bytes[index] = (table[index] * inverse * 255.0F + 0.5F).to_int()
  }
  bytes
}

///|
priv struct SkyInput {
  ambient : Int32
  intensity : Int32
  strength : Int32
  light_colour : Int32
  x : Int32
  y : Int32
  z : Int32
}

///|
fn sky_emit(
  table : SkyTable,
  input : SkyInput,
  ambient : Int32,
  intensity : Int32,
  strength : Int32,
  light_colour : Int32,
) -> Unit {
  table.emit(
    ambient,
    intensity,
    strength,
    light_colour,
    input.x,
    input.y,
    input.z,
  )
}

///|
fn sky_compare(
  table : SkyTable,
  input : SkyInput,
  ambient : Int32,
  intensity : Int32,
  strength : Int32,
  light_colour : Int32,
  own_frame : Bool,
  bound : Float,
) -> Int32 raise {
  let (reference, peak) = sky_reference(
    ambient,
    intensity,
    strength,
    light_colour,
    input.x,
    input.y,
    input.z,
    own_frame,
  )
  let bytes = sky_bytes(reference, peak)
  let mine = sky_bytes(table.table, table.peak)
  let mut worst = 0.0F
  let mut worst_index = -1
  let mut flips = 0
  for index in 0..<(SKY_CELLS * 3) {
    if reference[index] <= 0.0F {
      fail("texel \{index} integrates to \{reference[index]}")
    }
    let relative = (table.table[index] - reference[index]).abs() /
      reference[index]
    if relative > worst {
      worst = relative
      worst_index = index
    }
    let difference = (mine[index] - bytes[index]).abs()
    if difference > 1 {
      fail("texel \{index}: \{mine[index]} against \{bytes[index]}")
    }
    if difference == 1 {
      flips += 1
    }
  }
  if worst >= bound {
    fail(
      "worst relative difference \{worst} at \{worst_index}: \{table.table[worst_index]} against \{reference[worst_index]}",
    )
  }
  flips
}

///|
priv struct SkyRandom {
  mut state : Int32
}

///|
fn SkyRandom::next(self : SkyRandom) -> Int32 {
  self.state = self.state * 1664525 + 1013904223
  self.state & 0x7FFFFFFF
}

///|
fn SkyRandom::colour(self : SkyRandom) -> Int32 {
  0x101010 | (self.next() & 0xEFEFEF)
}

///|
fn SkyRandom::axis(self : SkyRandom) -> Int32 {
  (self.next() % 17 - 8) * ONE + ONE / 3
}

///|
fn SkyRandom::input(self : SkyRandom, round : Int32) -> SkyInput {
  SkyInput::{
    ambient: self.colour(),
    intensity: ONE / 4 + self.next() % (7 * ONE / 4),
    strength: if round % 3 == 0 {
      0
    } else if round % 3 == 1 {
      19661
    } else {
      ONE
    },
    light_colour: self.colour(),
    x: self.axis(),
    y: self.axis(),
    z: self.axis(),
  }
}

///|
test "sky table: the factored sums stay within one 8-bit level of the per-sample integration" {
  let random = SkyRandom::{ state: 0x9E3779B9, }
  let mut tables_with_a_flip = 0
  for round in 0..<60 {
    let input = random.input(round)
    let table = SkyTable::new()
    sky_emit(
      table,
      input,
      input.ambient,
      input.intensity,
      input.strength,
      input.light_colour,
    )
    if sky_compare(
        table,
        input,
        input.ambient,
        input.intensity,
        input.strength,
        input.light_colour,
        true,
        0.00002F,
      ) >
      0 {
      tables_with_a_flip += 1
    }
  }
  // 7 of 60 when this was written: a texel lands within a rounding of a level edge
  if tables_with_a_flip * 5 > 60 {
    fail("\{tables_with_a_flip} of 60 tables have a texel one level off")
  }
}

///|
test "sky table: with the dome off the table no longer depends on where the light stood" {
  let random = SkyRandom::{ state: 0x51ED2706, }
  let mut lit_tables_with_a_flip = 0
  let mut lit_texels_with_a_flip = 0
  let mut worst_frame = 0.0F
  for round in 0..<60 {
    let input = random.input(round)
    let table = SkyTable::new()
    sky_emit(
      table,
      input,
      input.ambient,
      input.intensity,
      input.strength,
      input.light_colour,
    )
    let (tied, _) = sky_reference(
      input.ambient,
      input.intensity,
      input.strength,
      input.light_colour,
      input.x,
      input.y,
      input.z,
      false,
    )
    for index in 0..<(SKY_CELLS * 3) {
      let relative = (table.table[index] - tied[index]).abs() / tied[index]
      if relative > worst_frame {
        worst_frame = relative
      }
    }
    let found = sky_compare(
      table,
      input,
      input.ambient,
      input.intensity,
      input.strength,
      input.light_colour,
      false,
      0.002F,
    )
    if input.strength == 0 {
      // the dome off: the light was never an input, and the 8-bit table does not
      // follow its azimuth either (six chapters and 20 random inputs: 0 texels)
      if found > 0 {
        fail("an unlit table moved \{found} texels with the light's frame")
      }
    } else {
      if found > 0 {
        lit_tables_with_a_flip += 1
      }
      lit_texels_with_a_flip += found
    }
  }
  // the 20-sample rings alias with the frame near the poles, where the tangent
  // turns with the azimuth, and the sky-model term reads every sample: measured
  // 1.35e-3 relative at worst (0.34 of a level after 8 bits), 36 of 40 lit
  // tables with a texel one level off, 368 texels in all
  if worst_frame >= 0.002F || lit_texels_with_a_flip * 10 > 40 * SKY_CELLS * 3 {
    fail(
      "\{lit_tables_with_a_flip} of 40 lit tables, \{lit_texels_with_a_flip} texels, worst relative \{worst_frame}",
    )
  }
}

///|
test "sky table: a colour change only combines the sums again" {
  let table = SkyTable::new()
  let light = SkyInput::{
    ambient: 0x5278C4,
    intensity: 55623,
    strength: 0,
    light_colour: 0xFFF0D6,
    x: -5 * ONE - ONE / 2,
    y: 8 * ONE + ONE / 2,
    z: 5 * ONE + ONE / 2,
  }
  let random = SkyRandom::{ state: 20261206, }
  for _ in 0..<40 {
    sky_emit(table, light, random.colour(), light.intensity, 0, random.colour())
    assert_eq(table.integrations, 1)
  }
  // the dome on and the light still: two passes (the lit sums, the halo), colours stay free
  for _ in 0..<20 {
    sky_emit(
      table,
      light,
      random.colour(),
      light.intensity,
      19661,
      random.colour(),
    )
    assert_eq(table.integrations, 3)
  }
  // the light moves: the halo is integrated again, the geometry is not
  let moved = SkyInput::{ ..light, y: 6 * ONE, }
  sky_emit(
    table,
    moved,
    light.ambient,
    light.intensity,
    19661,
    light.light_colour,
  )
  assert_eq(table.integrations, 4)
  // and with the dome off the light is not an input at all
  let elsewhere = SkyInput::{ ..light, x: 3 * ONE, y: 4 * ONE, z: -ONE, }
  sky_emit(
    table,
    elsewhere,
    light.ambient,
    light.intensity,
    0,
    light.light_colour,
  )
  assert_eq(table.integrations, 4)
}

///|
test "sky table: the same inputs give the same bits whatever came before" {
  let random = SkyRandom::{ state: 62831853, }
  let input = SkyInput::{
    ambient: 0x6A8FC4,
    intensity: 55623,
    strength: 0,
    light_colour: 0xFFE2B0,
    x: -2 * ONE,
    y: 7 * ONE,
    z: ONE,
  }
  let fresh = SkyTable::new()
  sky_emit(
    fresh,
    input,
    input.ambient,
    input.intensity,
    input.strength,
    input.light_colour,
  )
  let seasoned = SkyTable::new()
  for index in 0..<30 {
    sky_emit(
      seasoned,
      SkyInput::{
        ..input,
        x: random.axis(),
        y: random.axis(),
        z: random.axis(),
      },
      random.colour(),
      ONE / 2 + random.next() % ONE,
      if index % 2 == 0 {
        0
      } else {
        ONE
      },
      random.colour(),
    )
  }
  sky_emit(
    seasoned,
    input,
    input.ambient,
    input.intensity,
    input.strength,
    input.light_colour,
  )
  for index in 0..<(SKY_CELLS * 3) {
    assert_eq(
      seasoned.value(index).reinterpret_as_int(),
      fresh.value(index).reinterpret_as_int(),
    )
  }
  assert_eq(
    seasoned.peak().reinterpret_as_int(),
    fresh.peak().reinterpret_as_int(),
  )
}

///|
test "sky table: a table that changed dome or direction matches the sums for its new inputs" {
  let input = SkyInput::{
    ambient: 0x5876A8,
    intensity: 53739,
    strength: 0,
    light_colour: 0xFFF0D6,
    x: -5 * ONE - 3 * ONE / 8,
    y: 8 * ONE + 3 * ONE / 8,
    z: 5 * ONE + 3 * ONE / 8,
  }
  let table = SkyTable::new()
  sky_emit(table, input, input.ambient, input.intensity, 0, input.light_colour)
  ignore(
    sky_compare(
      table,
      input,
      input.ambient,
      input.intensity,
      0,
      input.light_colour,
      true,
      0.00002F,
    ),
  )
  sky_emit(table, input, 0x8899AA, 65536, 19661, 0xFFD090)
  ignore(
    sky_compare(table, input, 0x8899AA, 65536, 19661, 0xFFD090, true, 0.00002F),
  )
  let moved = SkyInput::{ ..input, x: 4 * ONE, y: 9 * ONE, z: -2 * ONE, }
  sky_emit(table, moved, 0x8899AA, 65536, 19661, 0xFFD090)
  ignore(
    sky_compare(table, moved, 0x8899AA, 65536, 19661, 0xFFD090, true, 0.00002F),
  )
  sky_emit(table, moved, input.ambient, input.intensity, 0, input.light_colour)
  ignore(
    sky_compare(
      table,
      moved,
      input.ambient,
      input.intensity,
      0,
      input.light_colour,
      true,
      0.00002F,
    ),
  )
}

///|
test "sky table: without the dome the table's shape is the ambient colour's grey level alone" {
  let input = SkyInput::{
    ambient: 0x000000,
    intensity: 65536,
    strength: 0,
    light_colour: 0xFFFFFF,
    x: 0,
    y: ONE,
    z: ONE / 4,
  }
  let dark = SkyTable::new()
  sky_emit(dark, input, 0x404040, 65536, 0, 0xFFFFFF)
  let bright = SkyTable::new()
  sky_emit(bright, input, 0xC0C0C0, 65536, 0, 0xFFFFFF)
  assert_true(bright.peak() > dark.peak() * 4.0F)
  let dark_bytes = sky_bytes(dark.table, dark.peak())
  let bright_bytes = sky_bytes(bright.table, bright.peak())
  for index in 0..<(SKY_CELLS * 3) {
    assert_true((dark_bytes[index] - bright_bytes[index]).abs() <= 1)
  }
}
