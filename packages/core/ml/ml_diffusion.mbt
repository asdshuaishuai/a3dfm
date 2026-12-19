///|
pub const CONV_CHANNELS : Int32 = 6

///|
pub const CONV_TAPS : Int32 = 9

///|
pub const CONV3_DILATION : Int32 = 2

///|
pub const DIFFUSION_CHECKPOINT_VERSION : Int32 = 3

///|
pub const DIFFUSION_PARAMETERS : Int32 = CONV_CHANNELS * CONV_TAPS +
  CONV_CHANNELS +
  CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS +
  CONV_CHANNELS +
  CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS +
  CONV_CHANNELS +
  CONV_CHANNELS +
  1

///|
const CONV1_WEIGHTS_OFFSET : Int32 = 0

///|
const CONV1_BIAS_OFFSET : Int32 = CONV_CHANNELS * CONV_TAPS

///|
const CONV2_WEIGHTS_OFFSET : Int32 = CONV1_BIAS_OFFSET + CONV_CHANNELS

///|
const CONV2_BIAS_OFFSET : Int32 = CONV2_WEIGHTS_OFFSET +
  CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS

///|
const CONV3_WEIGHTS_OFFSET : Int32 = CONV2_BIAS_OFFSET + CONV_CHANNELS

///|
const CONV3_BIAS_OFFSET : Int32 = CONV3_WEIGHTS_OFFSET +
  CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS

///|
const OUT_WEIGHTS_OFFSET : Int32 = CONV3_BIAS_OFFSET + CONV_CHANNELS

///|
const OUT_BIAS_OFFSET : Int32 = OUT_WEIGHTS_OFFSET + CONV_CHANNELS

///|
/// Self-developed convolutional residual denoiser: 3x3 conv (1->6, tanh),
/// 3x3 conv (6->6, tanh), dilated 3x3 conv (6->6, tanh, dilation 2), and a
/// 1x1 conv (6->1) residual added to the input center. The dilated hidden
/// stage widens the receptive field from 5x5 to 9x9 without extra taps.
pub struct DiffusionNetwork {
  conv1_weights : FixedArray[Float]
  conv1_bias : FixedArray[Float]
  conv2_weights : FixedArray[Float]
  conv2_bias : FixedArray[Float]
  conv3_weights : FixedArray[Float]
  conv3_bias : FixedArray[Float]
  out_weights : FixedArray[Float]
  mut out_bias : Float
  conv1_weights_m : FixedArray[Float]
  conv1_weights_v : FixedArray[Float]
  conv1_bias_m : FixedArray[Float]
  conv1_bias_v : FixedArray[Float]
  conv2_weights_m : FixedArray[Float]
  conv2_weights_v : FixedArray[Float]
  conv2_bias_m : FixedArray[Float]
  conv2_bias_v : FixedArray[Float]
  conv3_weights_m : FixedArray[Float]
  conv3_weights_v : FixedArray[Float]
  conv3_bias_m : FixedArray[Float]
  conv3_bias_v : FixedArray[Float]
  out_weights_m : FixedArray[Float]
  out_weights_v : FixedArray[Float]
  mut out_bias_m : Float
  mut out_bias_v : Float
  mut adam_bias1_power : Float
  mut adam_bias2_power : Float
}

///|
fn random_unit(state : UInt32) -> (UInt32, Float) {
  let next = state * 1_664_525U + 1_013_904_223U
  let bits = (next >> 8) & 0xFFFFFFU
  let value = Float::from_int(bits.reinterpret_as_int()) / 16_777_215.0F
  (next, value)
}

///|
fn random_signed(state : UInt32) -> (UInt32, Float) {
  let (next, value) = random_unit(state)
  (next, value * 2.0F - 1.0F)
}

///|
fn fill_random(
  values : FixedArray[Float],
  state : UInt32,
  scale : Float,
) -> UInt32 {
  let mut current = state
  for index in 0..<values.length() {
    let (next, value) = random_signed(current)
    current = next
    values[index] = value * scale
  }
  current
}

///|
pub fn DiffusionNetwork::new(seed : UInt32) -> DiffusionNetwork {
  let conv1_weights = FixedArray::make(CONV_CHANNELS * CONV_TAPS, 0.0F)
  let conv1_bias = FixedArray::make(CONV_CHANNELS, 0.0F)
  let conv2_weights = FixedArray::make(
    CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS,
    0.0F,
  )
  let conv2_bias = FixedArray::make(CONV_CHANNELS, 0.0F)
  let conv3_weights = FixedArray::make(
    CONV_CHANNELS * CONV_CHANNELS * CONV_TAPS,
    0.0F,
  )
  let conv3_bias = FixedArray::make(CONV_CHANNELS, 0.0F)
  let out_weights = FixedArray::make(CONV_CHANNELS, 0.0F)
  let mut state = seed | 1U
  state = fill_random(conv1_weights, state, 0.2F)
  state = fill_random(conv1_bias, state, 0.1F)
  state = fill_random(conv2_weights, state, 0.12F)
  state = fill_random(conv2_bias, state, 0.1F)
  state = fill_random(conv3_weights, state, 0.12F)
  state = fill_random(conv3_bias, state, 0.1F)
  state = fill_random(out_weights, state, 0.1F)
  DiffusionNetwork::{
    conv1_weights,
    conv1_bias,
    conv2_weights,
    conv2_bias,
    conv3_weights,
    conv3_bias,
    out_weights,
    out_bias: 0.0F,
    conv1_weights_m: FixedArray::make(conv1_weights.length(), 0.0F),
    conv1_weights_v: FixedArray::make(conv1_weights.length(), 0.0F),
    conv1_bias_m: FixedArray::make(conv1_bias.length(), 0.0F),
    conv1_bias_v: FixedArray::make(conv1_bias.length(), 0.0F),
    conv2_weights_m: FixedArray::make(conv2_weights.length(), 0.0F),
    conv2_weights_v: FixedArray::make(conv2_weights.length(), 0.0F),
    conv2_bias_m: FixedArray::make(conv2_bias.length(), 0.0F),
    conv2_bias_v: FixedArray::make(conv2_bias.length(), 0.0F),
    conv3_weights_m: FixedArray::make(conv3_weights.length(), 0.0F),
    conv3_weights_v: FixedArray::make(conv3_weights.length(), 0.0F),
    conv3_bias_m: FixedArray::make(conv3_bias.length(), 0.0F),
    conv3_bias_v: FixedArray::make(conv3_bias.length(), 0.0F),
    out_weights_m: FixedArray::make(out_weights.length(), 0.0F),
    out_weights_v: FixedArray::make(out_weights.length(), 0.0F),
    out_bias_m: 0.0F,
    out_bias_v: 0.0F,
    adam_bias1_power: 0.9F,
    adam_bias2_power: 0.999F,
  }
}

///|
fn zero_moments(
  momentum : FixedArray[Float],
  velocity : FixedArray[Float],
) -> Unit {
  for index in 0..<momentum.length() {
    momentum[index] = 0.0F
    velocity[index] = 0.0F
  }
}

///|
fn DiffusionNetwork::reset_optimizer(self : DiffusionNetwork) -> Unit {
  zero_moments(self.conv1_weights_m, self.conv1_weights_v)
  zero_moments(self.conv1_bias_m, self.conv1_bias_v)
  zero_moments(self.conv2_weights_m, self.conv2_weights_v)
  zero_moments(self.conv2_bias_m, self.conv2_bias_v)
  zero_moments(self.conv3_weights_m, self.conv3_weights_v)
  zero_moments(self.conv3_bias_m, self.conv3_bias_v)
  zero_moments(self.out_weights_m, self.out_weights_v)
  self.out_bias_m = 0.0F
  self.out_bias_v = 0.0F
  self.adam_bias1_power = 0.9F
  self.adam_bias2_power = 0.999F
}

///|
fn clamp_float(value : Float, low : Float, high : Float) -> Float {
  if value < low {
    low
  } else if value > high {
    high
  } else {
    value
  }
}

///|
fn field_clamp(value : Int32, size : Int32) -> Int32 {
  if value < 0 {
    0
  } else if value >= size {
    size - 1
  } else {
    value
  }
}

///|
fn abs_value(value : Float) -> Float {
  if value < 0.0F {
    -value
  } else {
    value
  }
}

///|
fn hash_float(hash : UInt64, value : Float) -> UInt64 {
  (hash ^ value.reinterpret_as_uint().to_uint64()) * 10_995_951_162_821UL
}

///|
pub fn DiffusionNetwork::parameter_hash(self : DiffusionNetwork) -> UInt64 {
  let mut hash = 14_694_088_237_337_031_017UL
  for value in self.conv1_weights {
    hash = hash_float(hash, value)
  }
  for value in self.conv1_bias {
    hash = hash_float(hash, value)
  }
  for value in self.conv2_weights {
    hash = hash_float(hash, value)
  }
  for value in self.conv2_bias {
    hash = hash_float(hash, value)
  }
  for value in self.conv3_weights {
    hash = hash_float(hash, value)
  }
  for value in self.conv3_bias {
    hash = hash_float(hash, value)
  }
  for value in self.out_weights {
    hash = hash_float(hash, value)
  }
  hash_float(hash, self.out_bias)
}

///|
pub fn DiffusionNetwork::export_parameters(
  self : DiffusionNetwork,
) -> FixedArray[Float] {
  let output = FixedArray::make(DIFFUSION_PARAMETERS, 0.0F)
  let mut cursor = 0
  for value in self.conv1_weights {
    output[cursor] = value
    cursor += 1
  }
  for value in self.conv1_bias {
    output[cursor] = value
    cursor += 1
  }
  for value in self.conv2_weights {
    output[cursor] = value
    cursor += 1
  }
  for value in self.conv2_bias {
    output[cursor] = value
    cursor += 1
  }
  for value in self.conv3_weights {
    output[cursor] = value
    cursor += 1
  }
  for value in self.conv3_bias {
    output[cursor] = value
    cursor += 1
  }
  for value in self.out_weights {
    output[cursor] = value
    cursor += 1
  }
  output[cursor] = self.out_bias
  output
}

///|
pub fn DiffusionNetwork::restore_parameters(
  self : DiffusionNetwork,
  values : FixedArray[Float],
) -> Bool {
  if values.length() != DIFFUSION_PARAMETERS {
    return false
  }
  for value in values {
    if !(value > -1_000.0F && value < 1_000.0F) {
      return false
    }
  }
  let mut cursor = 0
  for index in 0..<self.conv1_weights.length() {
    self.conv1_weights[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.conv1_bias.length() {
    self.conv1_bias[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.conv2_weights.length() {
    self.conv2_weights[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.conv2_bias.length() {
    self.conv2_bias[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.conv3_weights.length() {
    self.conv3_weights[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.conv3_bias.length() {
    self.conv3_bias[index] = values[cursor]
    cursor += 1
  }
  for index in 0..<self.out_weights.length() {
    self.out_weights[index] = values[cursor]
    cursor += 1
  }
  self.out_bias = values[cursor]
  self.reset_optimizer()
  true
}

///|
fn valid_field(
  field : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> Bool {
  width > 0 && height > 0 && field.length() == width * height
}

///|
fn DiffusionNetwork::activations(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> (FixedArray[Float], FixedArray[Float], FixedArray[Float]) {
  let pixels = width * height
  let first = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let mut sum = self.conv1_bias[channel]
        for tap in 0..<CONV_TAPS {
          let dy = tap / 3 - 1
          let dx = tap % 3 - 1
          let sy = field_clamp(y + dy, height)
          let sx = field_clamp(x + dx, width)
          sum += self.conv1_weights[channel * CONV_TAPS + tap] *
            input[sy * width + sx]
        }
        first[channel * pixels + y * width + x] = @math.tanhf(sum)
      }
    }
  }
  let second = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let mut sum = self.conv2_bias[channel]
        for source in 0..<CONV_CHANNELS {
          for tap in 0..<CONV_TAPS {
            let dy = tap / 3 - 1
            let dx = tap % 3 - 1
            let sy = field_clamp(y + dy, height)
            let sx = field_clamp(x + dx, width)
            let index = (channel * CONV_CHANNELS + source) * CONV_TAPS + tap
            sum += self.conv2_weights[index] *
              first[source * pixels + sy * width + sx]
          }
        }
        second[channel * pixels + y * width + x] = @math.tanhf(sum)
      }
    }
  }
  let third = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let mut sum = self.conv3_bias[channel]
        for source in 0..<CONV_CHANNELS {
          for tap in 0..<CONV_TAPS {
            let dy = (tap / 3 - 1) * CONV3_DILATION
            let dx = (tap % 3 - 1) * CONV3_DILATION
            let sy = field_clamp(y + dy, height)
            let sx = field_clamp(x + dx, width)
            let index = (channel * CONV_CHANNELS + source) * CONV_TAPS + tap
            sum += self.conv3_weights[index] *
              second[source * pixels + sy * width + sx]
          }
        }
        third[channel * pixels + y * width + x] = @math.tanhf(sum)
      }
    }
  }
  (first, second, third)
}

///|
fn DiffusionNetwork::output_from(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  third : FixedArray[Float],
  pixels : Int32,
) -> FixedArray[Float] {
  let output = FixedArray::make(pixels, 0.0F)
  for pixel in 0..<pixels {
    let mut sum = self.out_bias
    for channel in 0..<CONV_CHANNELS {
      sum += self.out_weights[channel] * third[channel * pixels + pixel]
    }
    output[pixel] = clamp_float(input[pixel] + sum, -1.0F, 1.0F)
  }
  output
}

///|
pub fn DiffusionNetwork::predict_field(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> FixedArray[Float] {
  if !valid_field(input, width, height) {
    return input
  }
  let (_, _, third) = self.activations(input, width, height)
  self.output_from(input, third, width * height)
}

///|
pub fn diffusion_mse(a : FixedArray[Float], b : FixedArray[Float]) -> Float {
  if a.length() != b.length() || a.length() == 0 {
    return 1.0F
  }
  let mut sum = 0.0F
  for i in 0..<a.length() {
    let error = a[i] - b[i]
    sum += error * error
  }
  sum / Float::from_int(a.length())
}

///|
pub fn DiffusionNetwork::field_error(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  target : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> Float {
  if !valid_field(input, width, height) || target.length() != input.length() {
    return 1.0F
  }
  diffusion_mse(self.predict_field(input, width, height), target)
}

///|
pub fn DiffusionNetwork::field_gradients(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  target : FixedArray[Float],
  width : Int32,
  height : Int32,
) -> (FixedArray[Float], Float) {
  let gradients = FixedArray::make(DIFFUSION_PARAMETERS, 0.0F)
  if !valid_field(input, width, height) || target.length() != input.length() {
    return (gradients, 1.0F)
  }
  let pixels = width * height
  let (first, second, third) = self.activations(input, width, height)
  let deltas3 = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  let scale = 2.0F / Float::from_int(pixels)
  let mut loss = 0.0F
  for pixel in 0..<pixels {
    let mut sum = self.out_bias
    for channel in 0..<CONV_CHANNELS {
      sum += self.out_weights[channel] * third[channel * pixels + pixel]
    }
    let raw = input[pixel] + sum
    let predicted = clamp_float(raw, -1.0F, 1.0F)
    let error = predicted - target[pixel]
    loss += error * error
    let gradient = if raw <= -1.0F || raw >= 1.0F {
      0.0F
    } else {
      error * scale
    }
    gradients[OUT_BIAS_OFFSET] += gradient
    for channel in 0..<CONV_CHANNELS {
      gradients[OUT_WEIGHTS_OFFSET + channel] += gradient *
        third[channel * pixels + pixel]
      let activation = third[channel * pixels + pixel]
      deltas3[channel * pixels + pixel] = gradient *
        self.out_weights[channel] *
        (1.0F - activation * activation)
    }
  }
  loss = loss / Float::from_int(pixels)
  let incoming3 = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let pixel = y * width + x
        let delta = deltas3[channel * pixels + pixel]
        if delta != 0.0F {
          gradients[CONV3_BIAS_OFFSET + channel] += delta
          for source in 0..<CONV_CHANNELS {
            for tap in 0..<CONV_TAPS {
              let dy = (tap / 3 - 1) * CONV3_DILATION
              let dx = (tap % 3 - 1) * CONV3_DILATION
              let sy = field_clamp(y + dy, height)
              let sx = field_clamp(x + dx, width)
              let index = (channel * CONV_CHANNELS + source) * CONV_TAPS + tap
              gradients[CONV3_WEIGHTS_OFFSET + index] += delta *
                second[source * pixels + sy * width + sx]
              incoming3[source * pixels + sy * width + sx] += delta *
                self.conv3_weights[index]
            }
          }
        }
      }
    }
  }
  let incoming2 = FixedArray::make(CONV_CHANNELS * pixels, 0.0F)
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let pixel = y * width + x
        let activation = second[channel * pixels + pixel]
        let delta = incoming3[channel * pixels + pixel] *
          (1.0F - activation * activation)
        if delta != 0.0F {
          gradients[CONV2_BIAS_OFFSET + channel] += delta
          for source in 0..<CONV_CHANNELS {
            for tap in 0..<CONV_TAPS {
              let dy = tap / 3 - 1
              let dx = tap % 3 - 1
              let sy = field_clamp(y + dy, height)
              let sx = field_clamp(x + dx, width)
              let index = (channel * CONV_CHANNELS + source) * CONV_TAPS + tap
              gradients[CONV2_WEIGHTS_OFFSET + index] += delta *
                first[source * pixels + sy * width + sx]
              incoming2[source * pixels + sy * width + sx] += delta *
                self.conv2_weights[index]
            }
          }
        }
      }
    }
  }
  for channel in 0..<CONV_CHANNELS {
    for y in 0..<height {
      for x in 0..<width {
        let pixel = y * width + x
        let activation = first[channel * pixels + pixel]
        let delta = incoming2[channel * pixels + pixel] *
          (1.0F - activation * activation)
        if delta != 0.0F {
          gradients[CONV1_BIAS_OFFSET + channel] += delta
          for tap in 0..<CONV_TAPS {
            let dy = tap / 3 - 1
            let dx = tap % 3 - 1
            let sy = field_clamp(y + dy, height)
            let sx = field_clamp(x + dx, width)
            gradients[CONV1_WEIGHTS_OFFSET + channel * CONV_TAPS + tap] += delta *
              input[sy * width + sx]
          }
        }
      }
    }
  }
  (gradients, loss)
}

///|
fn adam_apply(
  weights : FixedArray[Float],
  momentum : FixedArray[Float],
  velocity : FixedArray[Float],
  gradients : FixedArray[Float],
  offset : Int32,
  rate : Float,
  correction1 : Float,
  correction2 : Float,
) -> Unit {
  for index in 0..<weights.length() {
    let gradient = gradients[offset + index]
    let m = momentum[index] * 0.9F + gradient * 0.1F
    let v = velocity[index] * 0.999F + gradient * gradient * 0.001F
    momentum[index] = m
    velocity[index] = v
    weights[index] -= rate *
      (m / correction1) /
      ((v / correction2).sqrt() + 0.00000001F)
  }
}

///|
pub fn DiffusionNetwork::train_field(
  self : DiffusionNetwork,
  input : FixedArray[Float],
  target : FixedArray[Float],
  width : Int32,
  height : Int32,
  rate : Float,
) -> Float {
  if !valid_field(input, width, height) || target.length() != input.length() {
    return 1.0F
  }
  let (gradients, loss) = self.field_gradients(input, target, width, height)
  self.adam_bias1_power *= 0.9F
  self.adam_bias2_power *= 0.999F
  let correction1 = 1.0F - self.adam_bias1_power
  let correction2 = 1.0F - self.adam_bias2_power
  adam_apply(
    self.conv1_weights,
    self.conv1_weights_m,
    self.conv1_weights_v,
    gradients,
    CONV1_WEIGHTS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.conv1_bias,
    self.conv1_bias_m,
    self.conv1_bias_v,
    gradients,
    CONV1_BIAS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.conv2_weights,
    self.conv2_weights_m,
    self.conv2_weights_v,
    gradients,
    CONV2_WEIGHTS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.conv2_bias,
    self.conv2_bias_m,
    self.conv2_bias_v,
    gradients,
    CONV2_BIAS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.conv3_weights,
    self.conv3_weights_m,
    self.conv3_weights_v,
    gradients,
    CONV3_WEIGHTS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.conv3_bias,
    self.conv3_bias_m,
    self.conv3_bias_v,
    gradients,
    CONV3_BIAS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  adam_apply(
    self.out_weights,
    self.out_weights_m,
    self.out_weights_v,
    gradients,
    OUT_WEIGHTS_OFFSET,
    rate,
    correction1,
    correction2,
  )
  let gradient = gradients[OUT_BIAS_OFFSET]
  let m = self.out_bias_m * 0.9F + gradient * 0.1F
  let v = self.out_bias_v * 0.999F + gradient * gradient * 0.001F
  self.out_bias_m = m
  self.out_bias_v = v
  self.out_bias -= rate *
    (m / correction1) /
    ((v / correction2).sqrt() + 0.00000001F)
  loss
}

///|
pub fn diffusion_denoise(
  field : FixedArray[Float],
  width : Int32,
  height : Int32,
  network : DiffusionNetwork,
  passes : Int32,
  strength : Float,
) -> FixedArray[Float] {
  if !valid_field(field, width, height) {
    return field
  }
  let mut current = field
  for _ in 0..<passes {
    let prediction = network.predict_field(current, width, height)
    let next = FixedArray::make(current.length(), 0.0F)
    for index in 0..<current.length() {
      next[index] = clamp_float(
        current[index] * (1.0F - strength) + prediction[index] * strength,
        -1.0F,
        1.0F,
      )
    }
    current = next
  }
  current
}

///|
pub fn diffusion_noise(
  field : FixedArray[Float],
  seed : UInt32,
  amount : Float,
) -> FixedArray[Float] {
  let output = FixedArray::make(field.length(), 0.0F)
  let mut state = seed | 1U
  for i in 0..<field.length() {
    let (next, noise) = random_signed(state)
    state = next
    output[i] = clamp_float(field[i] + noise * amount, -1.0F, 1.0F)
  }
  output
}

///|
/// Spatially correlated value noise: a coarse random lattice interpolated with
/// smoothstep weights at a 4-pixel stride, so denoising can learn smooth corruption.
pub fn diffusion_noise_correlated(
  field : FixedArray[Float],
  width : Int32,
  height : Int32,
  seed : UInt32,
  amount : Float,
) -> FixedArray[Float] {
  if !valid_field(field, width, height) {
    return field
  }
  let stride = 4
  let cols = (width + stride - 1) / stride + 2
  let rows = (height + stride - 1) / stride + 2
  let lattice = FixedArray::make(cols * rows, 0.0F)
  let mut state = seed | 1U
  for index in 0..<lattice.length() {
    let (next, value) = random_signed(state)
    state = next
    lattice[index] = value
  }
  let inverse = 1.0F / Float::from_int(stride)
  let output = FixedArray::make(field.length(), 0.0F)
  for y in 0..<height {
    for x in 0..<width {
      let gx = x / stride
      let gy = y / stride
      let mut fx = Float::from_int(x - gx * stride) * inverse
      let mut fy = Float::from_int(y - gy * stride) * inverse
      fx = fx * fx * (3.0F - 2.0F * fx)
      fy = fy * fy * (3.0F - 2.0F * fy)
      let top_left = lattice[gy * cols + gx]
      let top_right = lattice[gy * cols + gx + 1]
      let bottom_left = lattice[(gy + 1) * cols + gx]
      let bottom_right = lattice[(gy + 1) * cols + gx + 1]
      let top = top_left + (top_right - top_left) * fx
      let bottom = bottom_left + (bottom_right - bottom_left) * fx
      let value = top + (bottom - top) * fy
      output[y * width + x] = clamp_float(
        field[y * width + x] + value * amount,
        -1.0F,
        1.0F,
      )
    }
  }
  output
}

///|
/// Procedural checker texture (additive, period-driven) used as a training
/// target so the operator learns to reconstruct high-frequency spatial detail
/// instead of only smoothing smooth fields.
pub fn diffusion_field_checker(
  field : FixedArray[Float],
  width : Int32,
  height : Int32,
  period : Int32,
) -> FixedArray[Float] {
  if !valid_field(field, width, height) || period < 1 {
    return field
  }
  let output = FixedArray::make(field.length(), 0.0F)
  for y in 0..<height {
    for x in 0..<width {
      let texture = if (x / period + y / period) % 2 == 0 {
        0.3F
      } else {
        -0.3F
      }
      output[y * width + x] = clamp_float(
        field[y * width + x] * 0.8F + texture,
        -1.0F,
        1.0F,
      )
    }
  }
  output
}

///|
/// Procedural stripe texture (additive sinusoid, period-driven) training target.
pub fn diffusion_field_stripes(
  field : FixedArray[Float],
  width : Int32,
  height : Int32,
  period : Int32,
) -> FixedArray[Float] {
  if !valid_field(field, width, height) || period < 1 {
    return field
  }
  let output = FixedArray::make(field.length(), 0.0F)
  let frequency = 3.141592653589793 / Float::from_int(period).to_double()
  for y in 0..<height {
    for x in 0..<width {
      let wave = Float::from_double(
          @fixed.dsin(Float::from_int(x).to_double() * frequency),
        ) *
        0.3F
      output[y * width + x] = clamp_float(
        field[y * width + x] * 0.8F + wave,
        -1.0F,
        1.0F,
      )
    }
  }
  output
}

///|
test "diffusion MSE validates lengths and computes exact error" {
  let first = ([0.0F, 0.5F, -0.5F] : FixedArray[Float])
  let second = ([0.0F, 0.0F, 0.0F] : FixedArray[Float])
  assert_eq(diffusion_mse(first, second), 1.0F / 6.0F)
  assert_eq(diffusion_mse(first, ([0.0F] : FixedArray[Float])), 1.0F)
}

///|
fn rippled_field(width : Int32, height : Int32) -> FixedArray[Float] {
  let field = FixedArray::make(width * height, 0.0F)
  for y in 0..<height {
    for x in 0..<width {
      let fx = Float::from_int(x) * 0.3F
      let fy = Float::from_int(y) * 0.21F
      field[y * width + x] = Float::from_double(@fixed.dsin(fx.to_double())) *
        0.4F +
        Float::from_double(@fixed.dcos(fy.to_double())) * 0.2F -
        0.05F
    }
  }
  field
}

///|
test "diffusion checkpoint round trip preserves parameters and hash" {
  let first = DiffusionNetwork::new(17U)
  let clean = rippled_field(4, 4)
  let noisy = diffusion_noise(clean, 3U, 0.2F)
  let _ = first.train_field(noisy, clean, 4, 4, 0.01F)
  let checkpoint = first.export_parameters()
  assert_eq(checkpoint.length(), DIFFUSION_PARAMETERS)
  let second = DiffusionNetwork::new(99U)
  assert_true(second.restore_parameters(checkpoint))
  assert_eq(second.parameter_hash(), first.parameter_hash())
  assert_eq(
    diffusion_mse(
      second.predict_field(noisy, 4, 4),
      first.predict_field(noisy, 4, 4),
    ),
    0.0F,
  )
  assert_true(
    !second.restore_parameters(FixedArray::make(DIFFUSION_PARAMETERS - 1, 0.0F)),
  )
}

///|
test "diffusion PRNG produces normalized uniform samples" {
  let mut state = 7U
  let mut minimum = 1.0F
  let mut maximum = 0.0F
  let mut total = 0.0F
  for _ in 0..<4_096 {
    let (next, value) = random_unit(state)
    state = next
    if value < minimum {
      minimum = value
    }
    if value > maximum {
      maximum = value
    }
    total += value
  }
  let mean = total / 4_096.0F
  assert_true(minimum >= 0.0F)
  assert_true(maximum <= 1.0F)
  assert_true(mean > 0.48F && mean < 0.52F)
}

///|
test "diffusion parameter hash is deterministic and training-sensitive" {
  let first = DiffusionNetwork::new(7U)
  let second = DiffusionNetwork::new(7U)
  assert_eq(first.parameter_hash(), second.parameter_hash())
  let before = first.parameter_hash()
  let clean = rippled_field(4, 4)
  let noisy = diffusion_noise(clean, 5U, 0.2F)
  let _ = first.train_field(noisy, clean, 4, 4, 0.05F)
  assert_true(first.parameter_hash() != before)
}

///|
test "diffusion network initialization is deterministic" {
  let first = DiffusionNetwork::new(7U)
  let second = DiffusionNetwork::new(7U)
  let field = rippled_field(5, 3)
  assert_eq(
    diffusion_mse(
      first.predict_field(field, 5, 3),
      second.predict_field(field, 5, 3),
    ),
    0.0F,
  )
}

///|
test "convolution gradients match finite differences" {
  let network = DiffusionNetwork::new(23U)
  let clean = rippled_field(3, 3)
  let noisy = diffusion_noise(clean, 9U, 0.15F)
  let (gradients, _) = network.field_gradients(noisy, clean, 3, 3)
  let checkpoint = network.export_parameters()
  let epsilon = 0.01F
  let probes : FixedArray[Int32] = [0, 21, 63, 200, 390, 500, 714, 720, 726]
  for index in probes {
    let plus = checkpoint.copy()
    let minus = checkpoint.copy()
    plus[index] = checkpoint[index] + epsilon
    minus[index] = checkpoint[index] - epsilon
    let probe = DiffusionNetwork::new(1U)
    assert_true(probe.restore_parameters(plus))
    let plus_error = probe.field_error(noisy, clean, 3, 3)
    assert_true(probe.restore_parameters(minus))
    let minus_error = probe.field_error(noisy, clean, 3, 3)
    let numeric = (plus_error - minus_error) / (2.0F * epsilon)
    let analytic = gradients[index]
    assert_true(
      abs_value(numeric - analytic) < 0.02F + 0.05F * abs_value(analytic),
    )
  }
}

///|
fn zero_parameters(network : DiffusionNetwork) -> Unit {
  for index in 0..<network.conv1_weights.length() {
    network.conv1_weights[index] = 0.0F
  }
  for index in 0..<network.conv1_bias.length() {
    network.conv1_bias[index] = 0.0F
  }
  for index in 0..<network.conv2_weights.length() {
    network.conv2_weights[index] = 0.0F
  }
  for index in 0..<network.conv2_bias.length() {
    network.conv2_bias[index] = 0.0F
  }
  for index in 0..<network.conv3_weights.length() {
    network.conv3_weights[index] = 0.0F
  }
  for index in 0..<network.conv3_bias.length() {
    network.conv3_bias[index] = 0.0F
  }
  for index in 0..<network.out_weights.length() {
    network.out_weights[index] = 0.0F
  }
  network.out_bias = 0.0F
}

///|
test "dilated third convolution reaches four pixels" {
  let network = DiffusionNetwork::new(31U)
  zero_parameters(network)
  network.conv1_weights[5] = 1.0F
  network.conv2_weights[5] = 1.0F
  network.conv3_weights[5] = 1.0F
  network.out_weights[0] = 1.0F
  let width = 17
  let height = 17
  let baseline = FixedArray::make(width * height, 0.0F)
  let impulse = baseline.copy()
  impulse[8 * width + 12] = 0.5F
  let before = network.predict_field(baseline, width, height)
  let after = network.predict_field(impulse, width, height)
  let center = 8 * width + 8
  assert_true(abs_value(after[center] - before[center]) > 0.1F)
  assert_true(
    abs_value(after[8 * width + 7] - before[8 * width + 7]) < 0.000001F,
  )
}

///|
test "diffusion training reduces field error" {
  let network = DiffusionNetwork::new(11U)
  let clean = rippled_field(4, 4)
  let noisy = diffusion_noise(clean, 21U, 0.2F)
  let initial = network.field_error(noisy, clean, 4, 4)
  let mut loss = 1.0F
  for _ in 0..<400 {
    loss = network.train_field(noisy, clean, 4, 4, 0.02F)
  }
  assert_true(loss < initial)
  assert_true(loss < 0.01F)
}

///|
test "restored optimizer state replays training deterministically" {
  let source = DiffusionNetwork::new(5U)
  let clean = rippled_field(4, 4)
  let noisy = diffusion_noise(clean, 31U, 0.2F)
  for _ in 0..<12 {
    let _ = source.train_field(noisy, clean, 4, 4, 0.01F)
  }
  let checkpoint = source.export_parameters()
  let first = DiffusionNetwork::new(17U)
  let second = DiffusionNetwork::new(29U)
  assert_true(first.restore_parameters(checkpoint))
  assert_true(second.restore_parameters(checkpoint))
  for _ in 0..<6 {
    let _ = first.train_field(noisy, clean, 4, 4, 0.01F)
    let _ = second.train_field(noisy, clean, 4, 4, 0.01F)
  }
  assert_eq(first.parameter_hash(), second.parameter_hash())
  assert_true(first.parameter_hash() != source.parameter_hash())
  assert_eq(
    first.field_error(noisy, clean, 4, 4),
    second.field_error(noisy, clean, 4, 4),
  )
}

///|
test "learned diffusion operator smooths a noisy field" {
  let width = 8
  let height = 8
  let clean = rippled_field(width, height)
  let noisy = diffusion_noise(clean, 99U, 0.25F)
  let network = DiffusionNetwork::new(5U)
  for _ in 0..<128 {
    let _ = network.train_field(noisy, clean, width, height, 0.005F)
  }
  let denoised = diffusion_denoise(noisy, width, height, network, 2, 0.65F)
  assert_true(diffusion_mse(denoised, clean) < diffusion_mse(noisy, clean))
}

///|
test "learned operator reconstructs procedural checker texture" {
  let width = 8
  let height = 8
  let base = FixedArray::make(width * height, 0.0F)
  let clean = diffusion_field_checker(base, width, height, 2)
  let noisy = diffusion_noise(clean, 77U, 0.2F)
  let network = DiffusionNetwork::new(13U)
  for _ in 0..<256 {
    let _ = network.train_field(noisy, clean, width, height, 0.005F)
  }
  let denoised = diffusion_denoise(noisy, width, height, network, 2, 0.7F)
  assert_true(
    diffusion_mse(denoised, clean) < diffusion_mse(noisy, clean) * 0.5F,
  )
}

///|
test "correlated noise is smoother than independent noise" {
  let width = 16
  let height = 16
  let zeros = FixedArray::make(width * height, 0.0F)
  let correlated = diffusion_noise_correlated(zeros, width, height, 11U, 0.4F)
  let independent = diffusion_noise(zeros, 11U, 0.4F)
  let mut correlated_tv = 0.0F
  let mut independent_tv = 0.0F
  for y in 0..<height {
    for x in 0..<(width - 1) {
      correlated_tv += abs_value(
        correlated[y * width + x] - correlated[y * width + x + 1],
      )
      independent_tv += abs_value(
        independent[y * width + x] - independent[y * width + x + 1],
      )
    }
  }
  assert_true(correlated_tv < independent_tv * 0.6F)
}
