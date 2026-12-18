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
// The sun's glow is not sampled here any more: it is the share of the lobe that
// stands above the surface's horizon, integrated on a grid of its own.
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
  let ambient_r = sky_linear(ambient_colour, 16, 0)
  let ambient_g = sky_linear(ambient_colour, 8, 0)
  let ambient_b = sky_linear(ambient_colour, 0, 0)
  let light_r = sky_linear(light_colour, 16, 0)
  let light_g = sky_linear(light_colour, 8, 0)
  let light_b = sky_linear(light_colour, 0, 0)
  let (toward_x, toward_y, toward_z) = sky_norm(light_xf, light_yf, light_zf)
  let (light_flat_x, _, light_flat_z) = sky_norm(toward_x, 0.0F, toward_z)
  // the glow: the share of the lobe above a surface whose normal meets the light
  // at the cosine `facing`, the same closed form on a ring grid of this file's
  // own (3000 rings against the table's 256), and taken from the cell's normal
  // in the light's frame rather than from the cosine the table is indexed by
  let share = fn(facing : Float) -> Float {
    let reach = 0.34906585F
    let steps = 3000
    let width = reach / Float::from_int(steps)
    let delta = Float::from_double(@math.asin(facing.to_double()))
    let mut above = 0.0F
    let mut all = 0.0F
    for step in 0..<steps {
      let theta = (Float::from_int(step) + 0.5F) * width
      let weight = @math.powf(sky_cos(theta), 160.0F) * sky_sin(theta) * width
      all += weight
      let cut = sky_tan(delta) / sky_tan(theta)
      // a point of the ring stands above the horizon where its angle about the
      // light has a cosine past `-cut`
      let fraction = if cut >= 1.0F {
        1.0F
      } else if cut <= -1.0F {
        0.0F
      } else {
        Float::from_double(@math.acos((-cut).to_double())) / 3.1415927F
      }
      above += weight * fraction
    }
    if facing >= sky_sin(reach) {
      1.0F
    } else if facing <= -sky_sin(reach) {
      0.0F
    } else {
      above / all
    }
  }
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
      let mut sum_r = 0.0F
      let mut sum_g = 0.0F
      let mut sum_b = 0.0F
      // the glow is a mean over the hemisphere: each of the 400 samples carries it
      let glow_mean = if dome > 0.0001F {
        let lit = sky_frame(
          ring, height, light_flat_x, light_flat_z, cosine, sine,
        )
        share(lit.nx * toward_x + lit.ny * toward_y + lit.nz * toward_z) *
        SKY_LOBE_MEAN *
        2.5F *
        dome
      } else {
        0.0F
      }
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
            let physical_r = 0.5F +
              (1.25F + (0.55F - 1.25F) * lift - 0.5F) * blend
            let physical_g = 0.4F +
              (1.25F + (0.72F - 1.25F) * lift - 0.4F) * blend
            let physical_b = 0.32F +
              (1.25F + (1.0F - 1.25F) * lift - 0.32F) * blend
            sum_r += shade * ambient_r +
              (ambient_r * (physical_r - shade) + light_r * glow_mean)
            sum_g += shade * ambient_g +
              (ambient_g * (physical_g - shade) + light_g * glow_mean)
            sum_b += shade * ambient_b +
              (ambient_b * (physical_b - shade) + light_b * glow_mean)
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
    0,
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
test "sky table: the factored sums and the glow's word table stay within one 8-bit level of the reference" {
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
        0.0002F,
      ) >
      0 {
      tables_with_a_flip += 1
    }
  }
  // 7 of 60 when this was written: a texel lands within a rounding of a level edge.
  // The bound was 2e-5 while the glow was sampled on the same 400 directions; the
  // glow now comes from a word table, linear between words, which leaves up to
  // 5.1e-5 of a texel where the glow is half its value (measured), a fifth of a
  // percent of a level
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
  // the dome on and the light still: two passes (the lit geometry), colours stay
  // free
  for _ in 0..<20 {
    sky_emit(
      table,
      light,
      random.colour(),
      light.intensity,
      19661,
      random.colour(),
    )
    assert_eq(table.integrations, 2)
  }
  // the light moves: the glow turns with it out of its own table, nothing is
  // integrated again
  let moved = SkyInput::{ ..light, y: 6 * ONE, }
  sky_emit(
    table,
    moved,
    light.ambient,
    light.intensity,
    19661,
    light.light_colour,
  )
  assert_eq(table.integrations, 2)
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

///|
// the glow as a brute-force integral: the mean of cos^160 over the hemisphere of
// a surface whose normal meets the light's direction at the cosine `facing`, on a
// grid of rings around the light, a point counted whenever it stands above the
// surface's horizon
fn sky_glow_brute(facing : Float) -> Float {
  let (toward_x, toward_y, _) = sky_norm(
    (1.0F - facing * facing).sqrt(),
    facing,
    0.0F,
  )
  let reach = 0.34906585F
  let rings = 400
  let turns = 1440
  let width = (1.0F - sky_cos(reach)) / Float::from_int(rings)
  let turn_cos = FixedArray::make(turns, 0.0F)
  for turn in 0..<turns {
    turn_cos[turn] = sky_cos(
      6.2831853F * Float::from_int(turn) / Float::from_int(turns),
    )
  }
  let mut sum = 0.0F
  for ring in 0..<rings {
    let cosine = 1.0F - (Float::from_int(ring) + 0.5F) * width
    let sine = (1.0F - cosine * cosine).sqrt()
    let mut above = 0
    for turn in 0..<turns {
      // around the light: one axis towards the vertical, the other sideways
      let step_y = cosine * toward_y + sine * turn_cos[turn] * toward_x
      if step_y > 0.0F {
        above += 1
      }
    }
    sum += sky_lobe_weight(cosine) *
      width *
      Float::from_int(above) /
      Float::from_int(turns)
  }
  sum
}

///|
test "sky table: the glow's share is the lobe's integral above a surface's horizon" {
  let table = SkyTable::new()
  sky_emit(
    table,
    SkyInput::{
      ambient: 0x808080,
      intensity: ONE,
      strength: ONE,
      light_colour: 0xFFFFFF,
      x: 0,
      y: 4 * ONE,
      z: 0,
    },
    0x808080,
    ONE,
    ONE,
    0xFFFFFF,
  )
  assert_true(table.lobe_ready)
  let samples = Float::from_int(SKY_RINGS * SKY_AZIMUTHS)
  let mut worst = 0.0F
  let mut worst_at = 0.0F
  // facing the light, beside it, at the edge of its reach and below it
  for
    facing in [
      0.95F,
      0.5F,
      0.34203533F,
      0.3F,
      0.25F,
      0.15F,
      0.05F,
      0.0F,
      -0.05F,
      -0.15F,
      -0.25F,
      -0.3F,
      -0.34203533F,
      -0.5F,
    ] {
    let reference = sky_glow_brute(facing)
    let mine = sky_lobe(table, facing) / samples
    let relative = (mine - reference).abs() / SKY_LOBE_MEAN
    if relative > worst {
      worst = relative
      worst_at = facing
    }
    // whole past the reach, and nothing below it
    if facing >= sky_sin(SKY_LOBE_REACH) {
      assert_true((mine / SKY_LOBE_MEAN - 1.0F).abs() < 0.0001F)
    }
    if facing <= -sky_sin(SKY_LOBE_REACH) {
      assert_eq(mine, 0.0F)
    }
  }
  // the edge where the lobe first touches the horizon is the steepest place;
  // 0.0016 of the mean on a sweep of 681 cosines, and this grid reads lower
  if worst > 0.004F {
    fail("worst \{worst} of the lobe's mean at \{worst_at}")
  }
  // the shares either side of the horizon add up to the whole lobe
  for facing in [0.3F, 0.2F, 0.1F, 0.05F, 0.01F] {
    let both = sky_lobe(table, facing) + sky_lobe(table, -facing)
    assert_true((both / samples / SKY_LOBE_MEAN - 1.0F).abs() < 0.002F)
  }
}

///|
test "sky table: the glow follows the light as the camera sees it, and moves continuously" {
  let input = fn(x : Int32, y : Int32, z : Int32) -> SkyInput {
    SkyInput::{
      ambient: 0x202020,
      intensity: ONE,
      strength: ONE,
      light_colour: 0xFFF0D6,
      x,
      y,
      z,
    }
  }
  let bytes = fn(view : SkyInput) -> FixedArray[Int32] {
    let table = SkyTable::new()
    sky_emit(table, view, view.ambient, ONE, ONE, view.light_colour)
    sky_bytes(table.table, table.peak)
  }
  // the direction alone: twice as far is the same light
  let near = bytes(input(-4 * ONE, 8 * ONE, 5 * ONE))
  let far = bytes(input(-8 * ONE, 16 * ONE, 10 * ONE))
  for index in 0..<(SKY_CELLS * 3) {
    assert_eq(near[index], far[index])
  }
  // and only its height above the camera's horizon: turned about the vertical,
  // the table's words are the same, because it faces the light
  let turned = bytes(input(5 * ONE, 8 * ONE, 4 * ONE))
  for index in 0..<(SKY_CELLS * 3) {
    assert_eq(near[index], turned[index])
  }
  // a small move of the light moves every texel a little: the sampled sum used to
  // jump by half the glow as a sample entered or left the lobe
  let table = SkyTable::new()
  let mut worst = 0.0F
  let mut worst_step = -1
  let last = FixedArray::make(SKY_CELLS * 3, 0.0F)
  for step in 0..<=200 {
    // the light swings eight degrees about the camera, a fortieth of a degree at a time
    let angle = 0.7F + Float::from_int(step) * 0.0007F
    let view = input(
      (sky_cos(angle) * 6.0F * 65536.0F).to_int(),
      (sky_sin(angle) * 6.0F * 65536.0F).to_int(),
      2 * ONE,
    )
    sky_emit(table, view, view.ambient, ONE, ONE, view.light_colour)
    for index in 0..<(SKY_CELLS * 3) {
      if step > 0 {
        let reference = table
          .value(index)
          .abs()
          .max(last[index].abs())
          .max(0.000001F)
        let change = (table.value(index) - last[index]).abs() / reference
        if change > worst {
          worst = change
          worst_step = step
        }
      }
      last[index] = table.value(index)
    }
  }
  if worst > 0.01F {
    fail(
      "a fortieth of a degree moved a texel by \{worst} at step \{worst_step}",
    )
  }
}

///|
test "sky table: under the sRGB colour space the ambient colour is read by the standard's curve" {
  // with the dome off and the light black the table is the ambient colour's alone
  let table = SkyTable::new()
  // a dark ambient colour, the eighth level: the two curves part in the dark
  let input = SkyInput::{
    ambient: 0x080808,
    intensity: 55623,
    strength: 0,
    light_colour: 0x000000,
    x: 0,
    y: 8 * ONE,
    z: 0,
  }
  table.emit(input.ambient, input.intensity, 0, input.light_colour, 0, 0, 0, 0)
  let gamma = table.peak()
  assert_true(gamma > 0.0F)
  table.emit(input.ambient, input.intensity, 0, input.light_colour, 0, 0, 0, 1)
  let srgb = table.peak()
  // the same byte read two ways: 0.00243 of the white against 0.00049 of it
  let ratio = srgb / gamma
  assert_true((ratio - 4.9277F).abs() < 0.01F)
}
