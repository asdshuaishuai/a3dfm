///|
priv struct TexturePixels {
  width : Int32
  height : Int32
  bytes : Array[Int32]
}

///|
const TEXTURE_TWO_PI : Float = 6.283185307179586

///|
const WOOD_PLANKS : Int32 = 4

///|
pub const WOOD_TILE_UNITS : Float = 4.2

///|
const WOOD_BASE_RED : Float = 0.1F

///|
const WOOD_BASE_GREEN : Float = 0.059F

///|
const WOOD_BASE_BLUE : Float = 0.029F

///|
const WOOD_RELIEF : Float = 0.006F

///|
const CAUSTIC_SAMPLES : Int32 = 256

///|
fn texture_byte(value : Float) -> Int32 {
  let scaled = @math.round(value.to_double() * 255.0).to_int()
  if scaled < 0 {
    0
  } else if scaled > 255 {
    255
  } else {
    scaled
  }
}

///|
fn smooth_step(low : Float, high : Float, value : Float) -> Float {
  let t = if value <= low {
    0.0F
  } else if value >= high {
    1.0F
  } else {
    (value - low) / (high - low)
  }
  t * t * (3.0F - 2.0F * t)
}

///|
fn push_pixel(
  bytes : Array[Int32],
  red : Float,
  green : Float,
  blue : Float,
) -> Unit {
  bytes.push(texture_byte(red))
  bytes.push(texture_byte(green))
  bytes.push(texture_byte(blue))
  bytes.push(255)
}

///|
fn push_normal(bytes : Array[Int32], x : Float, y : Float, z : Float) -> Unit {
  let length = (x * x + y * y + z * z).sqrt()
  push_pixel(
    bytes,
    (x / length + 1.0F) * 0.5F,
    (y / length + 1.0F) * 0.5F,
    (z / length + 1.0F) * 0.5F,
  )
}

///|
priv struct WoodSample {
  tone : Float
  relief : Float
}

///|
fn wood_plank(value : Float) -> (Float, Int32) {
  let scaled = value * Float::from_int(WOOD_PLANKS)
  let plank = scaled.floor().to_int()
  (scaled - Float::from_int(plank), plank)
}

///|
fn wood_sample(
  u : Float,
  across : Float,
  plank : Int32,
  seed : Int32,
) -> WoodSample {
  let index = Float::from_int(plank)
  let tint = 1.0F +
    0.08F * @core.mesh_noise(index * 3.7F + 0.5F, 0.5F, seed + 101)
  let warp = @core.tile_noise(
    u * 3.0F,
    across * 2.0F + index,
    3,
    2,
    seed + plank * 7,
  )
  let swell = @core.tile_noise(
    u * 6.0F,
    across * 2.0F + index,
    6,
    2,
    seed + 61 + plank * 3,
  )
  let wander = @core.tile_noise(u * 7.0F, across * 1.0 + index, 7, 1, seed + 3)
  let phase = TEXTURE_TWO_PI *
    (across * (15.0 + 5.0 * swell) + 0.3 * warp + 0.1 * wander)
  let ring = 0.5F + 0.5F * Float::from_double(@core.dcos(phase.to_double()))
  let grain = ring * ring * ring
  let fibre = @core.tile_noise(u * 420.0F, across * 90.0F, 420, 90, seed + 5)
  let blotch = @core.tile_noise(
    u * 5.0F,
    across * 5.0F + index * 2.0F,
    5,
    5,
    seed + 9,
  )
  let tone = tint *
    (0.82F + 0.18F * (1.0 - grain)) *
    (0.96F + 0.06F * fibre) *
    (0.9F + 0.2F * blotch)
  let plank_width = WOOD_TILE_UNITS / Float::from_int(WOOD_PLANKS)
  let edge = (if across < 0.5F { across } else { 1.0F - across }) * plank_width
  let seam = smooth_step(0.004F, 0.014F, edge)
  WoodSample::{
    tone: tone * (0.28F + 0.72F * seam),
    relief: 1.0F -
    0.25 * grain +
    0.15 * fibre +
    0.1 * blotch -
    3.0 * (1.0 - seam),
  }
}

///|
fn wood_relief(u : Float, v : Float, seed : Int32) -> Float {
  let (across, plank) = wood_plank(v)
  let index = Float::from_int(plank)
  let warp = @core.tile_noise(
    u * 3.0F,
    across * 2.0F + index,
    3,
    2,
    seed + plank * 7,
  )
  let swell = @core.tile_noise(
    u * 6.0F,
    across * 2.0F + index,
    6,
    2,
    seed + 61 + plank * 3,
  )
  let wander = @core.tile_noise(u * 7.0F, across * 1.0 + index, 7, 1, seed + 3)
  let phase = TEXTURE_TWO_PI *
    (across * (15.0 + 5.0 * swell) + 0.3 * warp + 0.1 * wander)
  let ring = 0.5F + 0.5F * Float::from_double(@core.dcos(phase.to_double()))
  let grain = ring * ring * ring
  let fibre = @core.tile_noise(u * 96.0F, across * 48.0F, 96, 48, seed + 5)
  let blotch = @core.tile_noise(
    u * 5.0F,
    across * 5.0F + index * 2.0F,
    5,
    5,
    seed + 9,
  )
  let plank_width = WOOD_TILE_UNITS / Float::from_int(WOOD_PLANKS)
  let edge = (if across < 0.5F { across } else { 1.0F - across }) * plank_width
  let seam = smooth_step(0.004F, 0.04F, edge)
  1.0F - 0.25 * grain + 0.15 * fibre + 0.1 * blotch - 2.0 * (1.0 - seam)
}

///|
fn wood_colour_pixels(
  width : Int32,
  height : Int32,
  seed : Int32,
  colour_space : Int32,
) -> TexturePixels {
  let bytes : Array[Int32] = []
  // the tone is radiance: the byte it is held as is written by the scene's
  // colour space, which is what the shader reads it back through
  let gamma = 1.0F / 2.2F
  let encode = fn(value : Float) -> Float {
    if colour_space == 0 {
      @math.powf(value, gamma)
    } else {
      @core.colour_to_encoded(value, 1)
    }
  }
  for row in 0..<height {
    let (across, plank) = wood_plank(
      (Float::from_int(row) + 0.5F) / Float::from_int(height),
    )
    for column in 0..<width {
      let u = (Float::from_int(column) + 0.5F) / Float::from_int(width)
      let tone = wood_sample(u, across, plank, seed).tone
      push_pixel(
        bytes,
        encode(WOOD_BASE_RED * tone),
        encode(WOOD_BASE_GREEN * tone),
        encode(WOOD_BASE_BLUE * tone),
      )
    }
  }
  TexturePixels::{ width, height, bytes, }
}

///|
fn wood_normal_pixels(
  width : Int32,
  height : Int32,
  seed : Int32,
) -> TexturePixels {
  let bytes : Array[Int32] = []
  let step_u = 1.0F / Float::from_int(width)
  let step_v = 1.0F / Float::from_int(height)
  let unit_u = WOOD_TILE_UNITS * step_u
  let unit_v = WOOD_TILE_UNITS * step_v
  for row in 0..<height {
    let v = (Float::from_int(row) + 0.5F) * step_v
    for column in 0..<width {
      let u = (Float::from_int(column) + 0.5F) * step_u
      let relief = wood_relief(u, v, seed)
      let slope_u = (wood_relief(u + step_u, v, seed) - relief) / unit_u
      let slope_v = (wood_relief(u, v + step_v, seed) - relief) / unit_v
      push_normal(bytes, -slope_u * WOOD_RELIEF, -slope_v * WOOD_RELIEF, 1.0F)
    }
  }
  TexturePixels::{ width, height, bytes, }
}

///|
fn water_relief(u : Float, v : Float, seed : Int32) -> Float {
  let mut value = 0.35F * @core.tile_noise(u * 6.0F, v * 6.0F, 6, 6, seed) +
    0.18F * @core.tile_noise(u * 12.0F, v * 12.0F, 12, 12, seed + 1)
  for
    wave in [
      (1, 2, 0.5F, 0.0F),
      (3, -1, 0.35, 1.3F),
      (2, 4, 0.22, 4.1F),
      (5, 3, 0.14, 2.2F),
      (-4, 6, 0.09, 0.7F),
      (7, -5, 0.06, 3.3F),
    ] {
    let phase = TEXTURE_TWO_PI *
      (Float::from_int(wave.0) * u + Float::from_int(wave.1) * v) +
      wave.3
    value = value + wave.2 * Float::from_double(@core.dsin(phase.to_double()))
  }
  value
}

///|
fn water_normal_pixels(
  size : Int32,
  tile_units : Float,
  strength : Float,
  seed : Int32,
) -> TexturePixels {
  let bytes : Array[Int32] = []
  let step = 1.0F / Float::from_int(size)
  let unit = tile_units * step
  for row in 0..<size {
    let v = (Float::from_int(row) + 0.5F) * step
    for column in 0..<size {
      let u = (Float::from_int(column) + 0.5F) * step
      let relief = water_relief(u, v, seed)
      let slope_u = (water_relief(u + step, v, seed) - relief) / unit
      let slope_v = (water_relief(u, v + step, seed) - relief) / unit
      push_normal(bytes, -slope_u * strength, -slope_v * strength, 1.0F)
    }
  }
  TexturePixels::{ width: size, height: size, bytes, }
}

///|
fn caustic_splat(
  density : FixedArray[Float],
  size : Int32,
  x : Float,
  y : Float,
) -> Unit {
  let base_x = x.floor().to_int()
  let base_y = y.floor().to_int()
  let fx = x - x.floor()
  let fy = y - y.floor()
  for corner in [(0, 0), (1, 0), (0, 1), (1, 1)] {
    let cx = base_x + corner.0
    let cy = base_y + corner.1
    if cx < 0 || cx >= size || cy < 0 || cy >= size {
      continue
    }
    let weight = (if corner.0 == 0 { 1.0F - fx } else { fx }) *
      (if corner.1 == 0 { 1.0F - fy } else { fy })
    density[cy * size + cx] = density[cy * size + cx] + weight
  }
}

///|
fn caustic_blur(source : FixedArray[Float], size : Int32) -> FixedArray[Float] {
  let target = FixedArray::make(size * size, 0.0F)
  for y in 1..<(size - 1) {
    for x in 1..<(size - 1) {
      let mut sum = 0.0F
      for
        offset in [
          (-1, -1),
          (0, -1),
          (1, -1),
          (-1, 0),
          (0, 0),
          (1, 0),
          (-1, 1),
          (0, 1),
          (1, 1),
        ] {
        sum = sum + source[(y + offset.1) * size + x + offset.0]
      }
      target[y * size + x] = sum / 9.0F
    }
  }
  target
}

///|
fn caustic_pixels(
  size : Int32,
  radius : Float,
  depth : Float,
  field : FixedArray[Float],
  light : Vec3F,
  gain : Float,
) -> TexturePixels {
  let samples = CAUSTIC_SAMPLES
  let mut density = FixedArray::make(size * size, 0.0F)
  let span = 2.0F * radius
  let step = span / Float::from_int(samples)
  let length = (light.x * light.x + light.y * light.y + light.z * light.z).sqrt()
  let lx = light.x / length
  let ly = light.y / length
  let lz = light.z / length
  let eta = 0.75F
  for row in 0..<samples {
    let z = -radius + (Float::from_int(row) + 0.5F) * step
    for column in 0..<samples {
      let x = -radius + (Float::from_int(column) + 0.5F) * step
      if x * x + z * z > radius * radius {
        continue
      }
      let height = @core.ripple_height(x, z, field)
      let slope_x = (
          @core.ripple_height(x + step, z, field) -
          @core.ripple_height(x - step, z, field)
        ) /
        (2.0F * step)
      let slope_z = (
          @core.ripple_height(x, z + step, field) -
          @core.ripple_height(x, z - step, field)
        ) /
        (2.0F * step)
      let normal_length = (slope_x * slope_x + slope_z * slope_z + 1.0F).sqrt()
      let nx = -slope_x / normal_length
      let ny = 1.0F / normal_length
      let nz = -slope_z / normal_length
      let cos_i = nx * lx + ny * ly + nz * lz
      let k = eta * cos_i - (1.0F - eta * eta * (1.0F - cos_i * cos_i)).sqrt()
      let tx = -eta * lx + k * nx
      let ty = -eta * ly + k * ny
      let tz = -eta * lz + k * nz
      if ty > -0.05F {
        continue
      }
      let travel = (-depth - height) / ty
      let hit_x = x + travel * tx
      let hit_z = z + travel * tz
      if hit_x * hit_x + hit_z * hit_z > radius * radius {
        continue
      }
      caustic_splat(
        density,
        size,
        (hit_x + radius) / span * Float::from_int(size) - 0.5F,
        (hit_z + radius) / span * Float::from_int(size) - 0.5F,
      )
    }
  }
  density = caustic_blur(caustic_blur(density, size), size)
  let mut total = 0.0F
  let mut count = 0
  let inner = radius * 0.92F
  for y in 0..<size {
    let z = -radius + (Float::from_int(y) + 0.5F) / Float::from_int(size) * span
    for x in 0..<size {
      let px = -radius +
        (Float::from_int(x) + 0.5F) / Float::from_int(size) * span
      if px * px + z * z < inner * inner {
        total = total + density[y * size + x]
        count += 1
      }
    }
  }
  let mean = if count > 0 { total / Float::from_int(count) } else { 1.0F }
  let bytes : Array[Int32] = []
  for value in density {
    let focus = if mean > 0.0F { value / mean } else { 1.0F }
    let excess = focus - 1.0F
    let bright = 0.05F + gain * (if excess > 0.0F { excess } else { 0.0F })
    push_pixel(bytes, bright, bright, bright)
  }
  TexturePixels::{ width: size, height: size, bytes, }
}

///|
fn ripple_field_values(value : JsValue) -> Result[FixedArray[Float], Int32] {
  let values = js_numbers(value)
  if values.length() != @core.RIPPLE_FIELDS {
    return Err(@core.ERR_INVALID_VALUE)
  }
  Ok(FixedArray::makei(values.length(), fn(index : Int32) { values[index] }))
}

///|
fn procedural_pixels(
  config : JsObject,
  colour_space : Int32,
) -> Result[TexturePixels, Int32] {
  let kind = js_string_or(js_get(to_js(config), "kind"), "")
  let width = cfg_int(config, "width", 0)
  let height = cfg_int(config, "height", 0)
  let seed = cfg_int(config, "seed", 1)
  // a side that is not a whole number is a word outside every range: the
  // generators size their arrays by width times height, so it is refused here
  if width == outside_every_range ||
    height == outside_every_range ||
    seed == outside_every_range {
    return Err(@core.ERR_INVALID_VALUE)
  }
  match kind {
    "wood" => Ok(wood_colour_pixels(width, height, seed, colour_space))
    "woodNormal" => Ok(wood_normal_pixels(width, height, seed))
    "waterNormal" => {
      let tile = js_float_or(js_get(to_js(config), "tileUnits"), 0.125)
      let strength = js_float_or(js_get(to_js(config), "strength"), 0.03)
      if tile != tile || strength != strength {
        return Err(@core.ERR_INVALID_VALUE)
      }
      Ok(water_normal_pixels(width, tile, strength, seed))
    }
    "caustics" => {
      let field = match ripple_field_values(js_get(to_js(config), "field")) {
        Ok(values) => values
        Err(code) => return Err(code)
      }
      let radius = js_float_or(js_get(to_js(config), "radius"), 1.0)
      let depth = js_float_or(js_get(to_js(config), "depth"), 0.1)
      let gain = js_float_or(js_get(to_js(config), "gain"), 1.0)
      let light = config_vec3(config, "light", Vec3F::{
        x: 0.0F,
        y: 1.0F,
        z: 0.0F,
      })
      if !(radius > 0.0F) ||
        !(depth > 0.0F) ||
        !(gain >= 0.0F) ||
        light.x != light.x ||
        light.y != light.y ||
        light.z != light.z {
        return Err(@core.ERR_INVALID_VALUE)
      }
      Ok(caustic_pixels(width, radius, depth, field, light, gain))
    }
    _ => Err(@core.ERR_UNKNOWN_COMMAND)
  }
}

///|
fn register_texture_gen(api : JsObject, state : EngineState) -> Unit {
  js_set(
    api,
    "uploadProceduralTexture",
    to_js(fn(value : JsValue) -> TextureUploadResult {
      let config = config_object(value)
      let colour_space = wasm_colour_space(state.exports)
      // the wood is encoded by the colour space of the moment, so a spec of it
      // is one spec per colour space
      let key = json_stringify(to_js(config)) +
        (if js_string_or(js_get(to_js(config), "kind"), "") == "wood" {
          colour_space_name(colour_space)
        } else {
          ""
        })
      let cached = js_get(to_js(state.texture_specs), key)
      if !js_is_undefined(cached) {
        let id : Int32 = from_js(cached)
        if wasm_texture_hash_low(state.exports, id) != 0 ||
          wasm_texture_hash_high(state.exports, id) != 0 {
          state.last_code = 0
          sync_last_code(api, state)
          return TextureUploadResult::{
            code: 0,
            id,
            hashHex: texture_hash_hex(state, id),
            width: cfg_int(config, "width", 0),
            height: cfg_int(config, "height", 0),
          }
        }
      }
      let wrap = if cfg_int(config, "clamp", 0) == 0 {
        @core.TEXTURE_WRAP_REPEAT
      } else {
        @core.TEXTURE_WRAP_CLAMP
      }
      let result = match procedural_pixels(config, colour_space) {
        Ok(pixels) =>
          texture_upload_state(
            state,
            pixels.width,
            pixels.height,
            wrap,
            @core.TEXTURE_FILTER_LINEAR,
            to_js(js_array_from(pixels.bytes)),
          )
        Err(code) => {
          state.last_code = code
          upload_failure(code)
        }
      }
      if result.code == 0 {
        js_set(state.texture_specs, key, to_js(result.id))
      }
      sync_last_code(api, state)
      result
    }),
  )
}

///|
fn upload_failure(code : Int32) -> TextureUploadResult {
  TextureUploadResult::{
    code,
    id: 0,
    hashHex: "0000000000000000",
    width: 0,
    height: 0,
  }
}
