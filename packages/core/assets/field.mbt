///|
// A field program is words in a flat array: a node is an opcode word and as many operand
// words as the opcode takes, and its value lives in the slot of its index. An operand that
// names another node is that index, so what two nodes share is evaluated once. A texel is
// the last four nodes: red, green, blue and alpha in 0..1, each a byte of the texture
// after it. Everything here is a pure function of the texel and the words, in single
// precision and in the order the words say, so the same program is the same texture on
// every backend: the page layer's `Float` is rounded at every step on JavaScript, and
// these are the same operations in the same order
pub const FIELD_MAX_WORDS : Int32 = 65536

///|

///|

///|
// what a texel knows about itself

///|
pub const FIELD_CONST : Int32 = 1

///|
pub const FIELD_U : Int32 = 2

///|
pub const FIELD_V : Int32 = 3

///|
pub const FIELD_ACROSS : Int32 = 4

///|
pub const FIELD_ALONG : Int32 = 5

// two nodes

///|
pub const FIELD_ADD : Int32 = 10

///|
pub const FIELD_SUB : Int32 = 11

///|
pub const FIELD_MUL : Int32 = 12

///|
pub const FIELD_DIV : Int32 = 13

///|
pub const FIELD_MOD : Int32 = 14

///|
pub const FIELD_MIN : Int32 = 15

///|
pub const FIELD_MAX : Int32 = 16

///|
pub const FIELD_POW : Int32 = 17

///|
pub const FIELD_ATAN2 : Int32 = 18

///|
pub const FIELD_STEP : Int32 = 19

///|
pub const FIELD_LT : Int32 = 20

///|
pub const FIELD_GT : Int32 = 21

// one node

///|
pub const FIELD_NEG : Int32 = 30

///|
pub const FIELD_ABS : Int32 = 31

///|
pub const FIELD_FLOOR : Int32 = 32

///|
pub const FIELD_CEIL : Int32 = 33

///|
pub const FIELD_FRACT : Int32 = 34

///|
pub const FIELD_SQRT : Int32 = 35

///|
pub const FIELD_SIN : Int32 = 36

///|
pub const FIELD_COS : Int32 = 37

///|
pub const FIELD_EXP : Int32 = 38

///|
pub const FIELD_SMOOTH : Int32 = 40

///|
pub const FIELD_CLAMP01 : Int32 = 41

// three nodes

///|
pub const FIELD_MIX : Int32 = 50

///|
pub const FIELD_CLAMP : Int32 = 51

///|
pub const FIELD_SSTEP : Int32 = 52

///|
pub const FIELD_SELECT : Int32 = 53

// a node and two words

///|
pub const FIELD_NOISE : Int32 = 60

///|
pub const FIELD_PLATE : Int32 = 61

// three nodes, a hash of sines

///|
pub const FIELD_SINHASH : Int32 = 62

// a node and four words

///|
pub const FIELD_FBM : Int32 = 63

///|
// the words each opcode takes after its own, and where a word is a number rather than
// a node: a node's slot is checked to exist before it is read
fn field_arity(opcode : Int32) -> Int32 {
  match opcode {
    FIELD_CONST => 1
    FIELD_U | FIELD_V | FIELD_ACROSS | FIELD_ALONG => 0
    FIELD_ADD
    | FIELD_SUB
    | FIELD_MUL
    | FIELD_DIV
    | FIELD_MOD
    | FIELD_MIN
    | FIELD_MAX
    | FIELD_POW
    | FIELD_ATAN2
    | FIELD_STEP
    | FIELD_LT
    | FIELD_GT => 2
    FIELD_NEG
    | FIELD_ABS
    | FIELD_FLOOR
    | FIELD_CEIL
    | FIELD_FRACT
    | FIELD_SQRT
    | FIELD_SIN
    | FIELD_COS
    | FIELD_EXP
    | FIELD_SMOOTH
    | FIELD_CLAMP01 => 1
    FIELD_MIX | FIELD_CLAMP | FIELD_SSTEP | FIELD_SELECT => 3
    FIELD_NOISE => 6
    FIELD_PLATE => 6
    FIELD_SINHASH => 3
    FIELD_FBM => 7
    _ => -1
  }
}

///|
// an integer hash to 0..1: multiplications that wrap and shifts that mix
pub fn field_hash_wrap(across : Int32, along : Int32, seed : Int32) -> Float {
  let mut mixed = across * 374761393 + along * 668265263 + seed * 2135248149
  mixed = (mixed ^ (mixed >> 13)) * 1274126177
  mixed = mixed ^ (mixed >> 16)
  Float::from_int(mixed & 16777215) / 16777216.0F
}

///|
// an unsigned hash to 0..1
pub fn field_hash_unsigned(
  across : Int32,
  along : Int32,
  seed : Int32,
) -> Float {
  let mut h = across.reinterpret_as_uint() * 374761393U +
    along.reinterpret_as_uint() * 668265263U +
    seed.reinterpret_as_uint() * 1442695041U
  h = (h ^ (h >> 13)) * 1274126177U
  h = h ^ (h >> 16)
  Float::from_int((h & 0x7FFFFFU).reinterpret_as_int()) / 8388608.0F
}

///|
pub fn field_sine(value : Float) -> Float {
  Float::from_double(@fixed.dsin(value.to_double()))
}

///|
pub fn field_cosine(value : Float) -> Float {
  Float::from_double(@fixed.dcos(value.to_double()))
}

///|
// a hash of three numbers as a fraction in [0, 1)
pub fn field_hash_sine(a : Float, b : Float, c : Float) -> Float {
  let value = field_sine(a * 12.9898F + b * 78.233F + c * 37.719F) * 43758.5453F
  value - value.floor()
}

///|
fn field_smooth(t : Float) -> Float {
  let c = if t < 0.0F { 0.0F } else if t > 1.0F { 1.0F } else { t }
  c * c * (3.0F - 2.0F * c)
}

///|
// the lattice point under a coordinate, wrapped to the lattice's side
fn field_cell(at : Int32, cells : Int32) -> Int32 {
  let rest = at % cells
  if rest < 0 {
    rest + cells
  } else {
    rest
  }
}

///|
// which hash a noise reads its lattice through
pub const FIELD_HASH_WRAP : Int32 = 0

///|
pub const FIELD_HASH_UNSIGNED : Int32 = 1

///|
pub const FIELD_HASH_SINE : Int32 = 2

// and how its four corners are put together

///|
pub const FIELD_BLEND_ROWS : Int32 = 0

///|
pub const FIELD_BLEND_TERMS : Int32 = 1

///|
fn field_corner(
  across : Int32,
  along : Int32,
  cells : Float,
  seed : Float,
  hash : Int32,
) -> Float {
  if hash == FIELD_HASH_SINE {
    let wrap = fn(at : Float) -> Float {
      let rest = at % cells
      if rest < 0.0F {
        rest + cells
      } else {
        rest
      }
    }
    field_hash_sine(
      wrap(Float::from_int(across)),
      wrap(Float::from_int(along)),
      seed,
    )
  } else if hash == FIELD_HASH_UNSIGNED {
    field_hash_unsigned(across, along, seed.to_int())
  } else {
    field_hash_wrap(across, along, seed.to_int())
  }
}

///|
// value noise in 0..1 on a lattice of `cells` points to a side that tiles over the unit
// square: `u` and `v` are the caller's coordinates over the unit square, the corners are
// hashed as `hash` says and put together as `blend` says
pub fn field_noise(
  u : Float,
  v : Float,
  cells : Float,
  seed : Float,
  hash : Int32,
  blend : Int32,
) -> Float {
  let x = u * cells
  let y = v * cells
  let column = x.floor()
  let row = y.floor()
  let ease_x = field_smooth(x - column)
  let ease_y = field_smooth(y - row)
  let side = cells.to_int()
  let across = column.to_int()
  let along = row.to_int()
  let here = field_cell(across, side)
  let next = field_cell(across + 1, side)
  let low = field_cell(along, side)
  let high = field_cell(along + 1, side)
  let a = field_corner(here, low, cells, seed, hash)
  let b = field_corner(next, low, cells, seed, hash)
  let c = field_corner(here, high, cells, seed, hash)
  let d = field_corner(next, high, cells, seed, hash)
  if blend == FIELD_BLEND_TERMS {
    a + (b - a) * ease_x + (c - a) * ease_y + (a - b - c + d) * ease_x * ease_y
  } else {
    let near = a + (b - a) * ease_x
    let far = c + (d - c) * ease_x
    near + (far - near) * ease_y
  }
}

///|
// noise in 0..1 that tiles over the unit square, in `octaves` octaves from `cells`
// lattice points to a side: each octave twice as fine and half as loud, its seed
// seventeen on; `x` and `y` are the coordinates over the unit square
pub fn field_fbm(
  x : Float,
  y : Float,
  cells : Float,
  seed : Float,
  octaves : Int32,
  hash : Int32,
  blend : Int32,
) -> Float {
  let mut sum = 0.0F
  let mut weight = 0.0F
  let mut reach = cells.to_int()
  let base = seed.to_int()
  let mut amplitude = 1.0F
  for octave in 0..<octaves {
    sum = sum +
      field_noise(
        x,
        y,
        Float::from_int(reach),
        Float::from_int(base + octave * 17),
        hash,
        blend,
      ) *
      amplitude
    weight = weight + amplitude
    reach = reach * 2
    amplitude = amplitude * 0.5F
  }
  sum / weight
}

///|
// cellular plates on a lattice of `across` by `along` cells, every cell's point
// jittered inside it: the channel is 0 the distance to the nearest point, 1 how much
// farther the second one is, 2 a number that belongs to the nearest plate
pub fn field_plate(
  x : Float,
  y : Float,
  across : Int32,
  along : Int32,
  seed : Float,
  channel : Int32,
) -> Float {
  let wide = Float::from_int(across)
  let deep = Float::from_int(along)
  let column = x.floor()
  let row = y.floor()
  let mut best = 9.0F
  let mut second = 9.0F
  let mut plate = 0.0F
  for dj in -1..<=1 {
    for di in -1..<=1 {
      let cx = column + Float::from_int(di)
      let cy = row + Float::from_int(dj)
      let wx = (cx % wide + wide) % wide
      let wy = (cy % deep + deep) % deep
      let grain = seed.to_int()
      let px = cx + field_hash_wrap(wx.to_int(), wy.to_int(), grain)
      let py = cy + field_hash_wrap(wx.to_int(), wy.to_int(), grain + 1)
      let dx = x - px
      let dy = y - py
      let d = (dx * dx + dy * dy).sqrt()
      if d < best {
        second = best
        best = d
        plate = field_hash_wrap(wx.to_int(), wy.to_int(), grain + 2)
      } else if d < second {
        second = d
      }
    }
  }
  if channel == 1 {
    second - best
  } else if channel == 2 {
    plate
  } else {
    best
  }
}

///|
// two to a power, by multiplying and dividing: exact at every step, so the number a word
// names is the same one on every backend
fn field_power_two(power : Int32) -> Float {
  let mut value = 1.0F
  if power >= 0 {
    for _ in 0..<power {
      value = value * 2.0F
    }
  } else {
    for _ in 0..<-power {
      value = value / 2.0F
    }
  }
  value
}

///|
// the single-precision number whose bit pattern a word is: sign, eight bits of exponent,
// twenty-three of fraction
pub fn field_word_float(word : Int32) -> Float {
  let sign = if word < 0 { -1.0F } else { 1.0F }
  let exponent = (word >> 23) & 0xFF
  let fraction = word & 0x7FFFFF
  if exponent == 255 {
    if fraction == 0 {
      sign * 1.0F / 0.0F
    } else {
      0.0F / 0.0F
    }
  } else if exponent == 0 {
    sign * Float::from_int(fraction) * field_power_two(-149)
  } else {
    sign * Float::from_int(8388608 + fraction) * field_power_two(exponent - 150)
  }
}

///|
// one node as the texel loop reads it: the nodes it reads, and the numbers it was
// given, already turned from their words
struct FieldOp {
  opcode : Int32
  mut a : Int32
  mut b : Int32
  mut c : Int32
  mut number : Float
  mut seed : Float
  mut count : Int32
  mut extra : Int32
  mut kind : Int32
  mut blend : Int32
}

///|
fn field_op(opcode : Int32) -> FieldOp {
  {
    opcode,
    a: 0,
    b: 0,
    c: 0,
    number: 0.0F,
    seed: 0.0F,
    count: 0,
    extra: 0,
    kind: 0,
    blend: 0,
  }
}

///|
// a program read once: every opcode known, every named node an earlier one, every
// number inside its range — and each node kept with its numbers already decoded
pub fn field_compile(
  words : FixedArray[Int32],
) -> Result[ArrayView[FieldOp], Int32] {
  let length = words.length()
  if length > FIELD_MAX_WORDS {
    return Err(ERR_CAPACITY)
  }
  let ops = FixedArray::makei(FIELD_MAX_WORDS / 2, fn(_ : Int32) -> FieldOp {
    field_op(0)
  })
  let mut at = 0
  let mut nodes = 0
  while at < length {
    let opcode = words[at]
    let arity = field_arity(opcode)
    if arity < 0 || at + arity >= length || nodes >= ops.length() {
      return Err(ERR_MALFORMED)
    }
    // is a word the index of a node that comes before this one
    let earlier = fn(word : Int32) -> Bool { word >= 0 && word < nodes }
    let op = field_op(opcode)
    let bad = fn() -> Result[ArrayView[FieldOp], Int32] { Err(ERR_MALFORMED) }
    match opcode {
      FIELD_CONST => op.number = field_word_float(words[at + 1])
      FIELD_NOISE => {
        if !earlier(words[at + 1]) || !earlier(words[at + 2]) {
          return bad()
        }
        op.a = words[at + 1]
        op.b = words[at + 2]
        op.number = field_word_float(words[at + 3])
        op.seed = field_word_float(words[at + 4])
        op.kind = words[at + 5]
        op.blend = words[at + 6]
        if !(op.number >= 1.0F) ||
          op.kind < FIELD_HASH_WRAP ||
          op.kind > FIELD_HASH_SINE ||
          op.blend < FIELD_BLEND_ROWS ||
          op.blend > FIELD_BLEND_TERMS {
          return Err(ERR_INVALID_VALUE)
        }
      }
      FIELD_FBM => {
        if !earlier(words[at + 1]) || !earlier(words[at + 2]) {
          return bad()
        }
        op.a = words[at + 1]
        op.b = words[at + 2]
        op.number = field_word_float(words[at + 3])
        op.seed = field_word_float(words[at + 4])
        op.count = words[at + 5]
        op.kind = words[at + 6]
        op.blend = words[at + 7]
        if !(op.number >= 1.0F) ||
          op.count < 1 ||
          op.count > 8 ||
          op.kind < FIELD_HASH_WRAP ||
          op.kind > FIELD_HASH_SINE ||
          op.blend < FIELD_BLEND_ROWS ||
          op.blend > FIELD_BLEND_TERMS {
          return Err(ERR_INVALID_VALUE)
        }
      }
      FIELD_PLATE => {
        if !earlier(words[at + 1]) || !earlier(words[at + 2]) {
          return bad()
        }
        op.a = words[at + 1]
        op.b = words[at + 2]
        op.count = words[at + 3]
        op.extra = words[at + 4]
        op.seed = field_word_float(words[at + 5])
        op.kind = words[at + 6]
        if op.count < 1 ||
          op.count > 256 ||
          op.extra < 1 ||
          op.extra > 256 ||
          op.kind < 0 ||
          op.kind > 2 {
          return Err(ERR_INVALID_VALUE)
        }
      }
      FIELD_SINHASH => {
        if !earlier(words[at + 1]) ||
          !earlier(words[at + 2]) ||
          !earlier(words[at + 3]) {
          return bad()
        }
        op.a = words[at + 1]
        op.b = words[at + 2]
        op.c = words[at + 3]
      }
      FIELD_U | FIELD_V | FIELD_ACROSS | FIELD_ALONG => ()
      _ => {
        // the rest name nodes only: one, two or three
        for operand in 1..<=arity {
          if !earlier(words[at + operand]) {
            return bad()
          }
        }
        op.a = words[at + 1]
        if arity >= 2 {
          op.b = words[at + 2]
        }
        if arity == 3 {
          op.c = words[at + 3]
        }
      }
    }
    ops[nodes] = op
    nodes += 1
    at += arity + 1
  }
  if at != length || nodes < 4 {
    return Err(ERR_MALFORMED)
  }
  Ok(ops[:nodes])
}

///|
// the slots of one texel: the value of every node, in the order the nodes come
fn field_eval(
  ops : ArrayView[FieldOp],
  values : FixedArray[Float],
  across : Float,
  along : Float,
  width : Float,
  height : Float,
) -> Unit {
  for index in 0..<ops.length() {
    let op = ops[index]
    let a = values[op.a]
    let b = values[op.b]
    let c = values[op.c]
    let value = match op.opcode {
      FIELD_CONST => op.number
      FIELD_U => (across + 0.5F) / width
      FIELD_V => (along + 0.5F) / height
      FIELD_ACROSS => across
      FIELD_ALONG => along
      FIELD_ADD => a + b
      FIELD_SUB => a - b
      FIELD_MUL => a * b
      FIELD_DIV => a / b
      FIELD_MOD => a % b
      FIELD_MIN => if a < b { a } else { b }
      FIELD_MAX => if a > b { a } else { b }
      FIELD_POW => @math.powf(if a < 0.0F { 0.0F } else { a }, b)
      FIELD_ATAN2 =>
        Float::from_double(@fixed.datan2(a.to_double(), b.to_double()))
      FIELD_STEP => if b < a { 0.0F } else { 1.0F }
      FIELD_LT => if a < b { 1.0F } else { 0.0F }
      FIELD_GT => if a > b { 1.0F } else { 0.0F }
      FIELD_NEG => 0.0F - a
      FIELD_ABS => if a < 0.0F { 0.0F - a } else { a }
      FIELD_FLOOR => a.floor()
      FIELD_CEIL => a.ceil()
      FIELD_FRACT => a - a.floor()
      FIELD_SQRT => a.sqrt()
      FIELD_SIN => field_sine(a)
      FIELD_COS => field_cosine(a)
      FIELD_EXP => Float::from_double(@fixed.dexp(a.to_double()))
      FIELD_SMOOTH => field_smooth(a)
      FIELD_CLAMP01 => if a < 0.0F { 0.0F } else if a > 1.0F { 1.0F } else { a }
      FIELD_MIX => a + (b - a) * c
      FIELD_CLAMP => if a < b { b } else if a > c { c } else { a }
      FIELD_SSTEP => field_smooth((c - a) / (b - a))
      FIELD_SELECT => if a < 0.5F { b } else { c }
      FIELD_NOISE => field_noise(a, b, op.number, op.seed, op.kind, op.blend)
      FIELD_FBM =>
        field_fbm(a, b, op.number, op.seed, op.count, op.kind, op.blend)
      FIELD_PLATE =>
        field_plate(
          a * Float::from_int(op.count),
          b * Float::from_int(op.extra),
          op.count,
          op.extra,
          op.seed,
          op.kind,
        )
      FIELD_SINHASH => field_hash_sine(a, b, c)
      _ => 0.0F
    }
    values[index] = value
  }
}

///|
// the bytes of a texture from a program: width times height texels, four bytes each,
// red in the lowest byte of a pixel. The last four nodes are red, green, blue and alpha
// in 0..1, each cut to that range and rounded to a byte
pub fn field_bake(
  width : Int32,
  height : Int32,
  words : FixedArray[Int32],
) -> Result[FixedArray[Byte], Int32] {
  if width < 1 ||
    height < 1 ||
    width > 4096 ||
    height > 4096 ||
    width * height > 16_777_216 {
    return Err(ERR_INVALID_VALUE)
  }
  let ops = match field_compile(words) {
    Err(code) => return Err(code)
    Ok(compiled) => compiled
  }
  let nodes = ops.length()
  let pixels = FixedArray::makei(width * height * 4, fn(_ : Int32) -> Byte {
    0b0
  })
  let values = FixedArray::makei(nodes, fn(_ : Int32) -> Float { 0.0F })
  let wide = Float::from_int(width)
  let deep = Float::from_int(height)
  for along in 0..<height {
    for across in 0..<width {
      field_eval(
        ops,
        values,
        Float::from_int(across),
        Float::from_int(along),
        wide,
        deep,
      )
      let at = (along * width + across) * 4
      for channel in 0..<4 {
        let x = values[nodes - 4 + channel]
        let cut = if x < 0.0F { 0.0F } else if x > 1.0F { 1.0F } else { x }
        pixels[at + channel] = ((cut * 255.0F + 0.5F).floor().to_int() & 0xFF).to_byte()
      }
    }
  }
  Ok(pixels)
}
