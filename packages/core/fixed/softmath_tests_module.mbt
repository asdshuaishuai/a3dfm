///|
// On a wasm target the seam (dsin and the rest) is the toolchain's own function, compiled
// into the module, so comparing it with the port compares the port with fdlibm as the module
// carries it: the same bits on every machine. These tests run on wasm targets only
// (moon.pkg); softmath_tests.mbt is what holds the other targets to the same values.

///|
priv struct SoftTally {
  mut text : String
  mut count : Int32
  arguments : FixedArray[Double]
}

///|
// the next 64-bit pattern of a repeatable stream (splitmix64)
fn soft_stream(state : UInt64) -> UInt64 {
  let mut z = state + 0x9E3779B97F4A7C15UL
  z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL
  z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL
  z ^ (z >> 31)
}

///|
// a double in [0, 1) from the stream's next pattern
fn soft_unit(state : UInt64) -> Double {
  ((soft_stream(state) >> 11) & 0x1FFFFFFFFFFFFFUL).reinterpret_as_double() /
  9007199254740992.0
}

///|
// a double out of raw bits
fn soft_double(bits : UInt64) -> Double {
  bits.reinterpret_as_double()
}

///|
// one step up or down the doubles
fn soft_step(x : Double, up : Bool) -> Double {
  let bits = x.reinterpret_as_uint64()
  if x == 0.0 {
    return if up { soft_double(1UL) } else { soft_double(0x8000000000000001UL) }
  }
  let rising = (bits >> 63 == 0) == up
  let moved = if rising { bits + 1 } else { bits - 1 }
  moved.reinterpret_as_double()
}

///|
// the signs of zero and infinity and the special values, then the boundaries of every
// branch of every function with several low words and both signs
fn soft_boundaries(visit : (Double) -> Unit) -> Unit {
  let highs = [
    0x00000000, 0x000fffff, 0x00100000, 0x3c600000, 0x3c600001, 0x3e1fffff, 0x3e200000,
    0x3e2fffff, 0x3e300000, 0x3e3fffff, 0x3e400000, 0x3e400001, 0x3fd33332, 0x3fd33333,
    0x3fd62e41, 0x3fd62e42, 0x3fd62e43, 0x3fdbffff, 0x3fdc0000, 0x3fe5ffff, 0x3fe59427,
    0x3fe59428, 0x3fe5ffff, 0x3fe60000, 0x3fe8ffff, 0x3fe90000, 0x3fe921fa, 0x3fe921fb,
    0x3fef3332, 0x3fef3333, 0x3ff0a2b1, 0x3ff0a2b2, 0x3ff2ffff, 0x3ff30000, 0x3ff921fa,
    0x3ff921fb, 0x4002d97b, 0x4002d97c, 0x40037fff, 0x40038000, 0x40862e41, 0x40862e42,
    0x413921fa, 0x413921fb, 0x413921fc, 0x440fffff, 0x44100000, 0x7fefffff, 0x7ff00000,
  ]
  let lows = [0, 1, 0x40000001, 0x7FFFFFFF, 0x80000000, 0xFFFFFFFF]
  for high in highs {
    for low in lows {
      for sign in [0, 1 << 31] {
        let x = soft_double(((high | sign).to_uint64() << 32) | low.to_uint64())
        visit(x)
        visit(soft_step(x, true))
        visit(soft_step(x, false))
        visit(soft_step(soft_step(x, true), true))
        visit(soft_step(soft_step(x, false), false))
      }
    }
  }
}

///|
// every argument the sweep reaches, once each: the boundaries, every multiple of pi/2 up to
// 2^17 and steps beside every third of them, the multiples of ln 2, fine random angles over
// both reductions and into the digit one, small random values for the exponent and the arc
// functions, and raw random patterns over the whole range of the double
fn soft_sweep(visit : (Double) -> Unit) -> Unit {
  soft_boundaries(visit)
  let pio2 = 1.5707963267948966
  for n in 1..<=131072 {
    let x = n.to_double() * pio2
    visit(x)
    if n % 3 == 0 {
      visit(soft_step(x, true))
      visit(soft_step(x, false))
    }
  }
  let ln2 = 0.6931471805599453
  for k in -1074..<=1024 {
    let x = k.to_double() * ln2
    visit(x)
    visit(soft_step(x, true))
    visit(soft_step(x, false))
  }
  let mut state = 0x243F6A8885A308D3UL
  for _ in 0..<80000 {
    state = soft_stream(state)
    let pick = soft_unit(state)
    state = soft_stream(state)
    let unit = soft_unit(state)
    let scale = if pick < 0.3 {
      4.0
    } else if pick < 0.6 {
      1647099.4
    } else if pick < 0.85 {
      2.0e9
    } else {
      1.0e30
    }
    visit((unit - 0.5) * scale)
  }
  for _ in 0..<60000 {
    state = soft_stream(state)
    let pick = soft_unit(state)
    state = soft_stream(state)
    let unit = soft_unit(state)
    let scale = if pick < 0.15 {
      2.0e-8
    } else if pick < 0.5 {
      2.4
    } else if pick < 0.9 {
      1520.0
    } else {
      2.0e70
    }
    visit((unit - 0.5) * scale)
  }
  for _ in 0..<30000 {
    state = soft_stream(state)
    visit(soft_double(soft_stream(state)))
  }
}

///|
// the same bits, or both not a number
fn soft_matches(port : Double, module_ : Double) -> Bool {
  port.reinterpret_as_uint64() == module_.reinterpret_as_uint64() ||
  (port.is_nan() && module_.is_nan())
}

///|
// what went wrong, for the first argument a function disagrees on
fn soft_report(
  name : String,
  x : Double,
  port : Double,
  module_ : Double,
) -> String {
  "\{name}(\{x}) : the port gives 0x\{port.reinterpret_as_uint64().to_string(radix=16)}, the module 0x\{module_.reinterpret_as_uint64().to_string(radix=16)}"
}

///|

///|
// the same for the one function of two arguments
fn soft_report_pair(
  y : Double,
  x : Double,
  port : Double,
  module_ : Double,
) -> String {
  let bits = fn(value : Double) -> String {
    value.reinterpret_as_uint64().to_string(radix=16)
  }
  "atan2(\{y}, \{x}) : the port gives 0x\{bits(port)}, the module 0x\{bits(module_)}"
}

///|
test "the engine's own double functions are the module's, bit for bit" {
  let tally = { text: "", count: 0, arguments: FixedArray::make(4096, 0.0), }
  soft_sweep(fn(x) {
    if !soft_matches(dsin(x), soft_sin(x)) && tally.text.is_empty() {
      tally.text = soft_report("sin", x, soft_sin(x), dsin(x))
    }
    if !soft_matches(dcos(x), soft_cos(x)) && tally.text.is_empty() {
      tally.text = soft_report("cos", x, soft_cos(x), dcos(x))
    }
    if !soft_matches(dtan(x), soft_tan(x)) && tally.text.is_empty() {
      tally.text = soft_report("tan", x, soft_tan(x), dtan(x))
    }
    if !soft_matches(dexp(x), soft_exp(x)) && tally.text.is_empty() {
      tally.text = soft_report("exp", x, soft_exp(x), dexp(x))
    }
    if !soft_matches(datan(x), soft_atan(x)) && tally.text.is_empty() {
      tally.text = soft_report("atan", x, soft_atan(x), datan(x))
    }
    if !soft_matches(dasin(x), soft_asin(x)) && tally.text.is_empty() {
      tally.text = soft_report("asin", x, soft_asin(x), dasin(x))
    }
    if !soft_matches(dacos(x), soft_acos(x)) && tally.text.is_empty() {
      tally.text = soft_report("acos", x, soft_acos(x), dacos(x))
    }
    tally.arguments[tally.count & 4095] = x
    tally.count += 1
  })
  // pairs of two arguments off the last 4096, in both orders
  for i in 0..<4096 {
    for j in [0, 1, 7, 61, 997, 2048, 4095] {
      let y = tally.arguments[i]
      let x = tally.arguments[(i + j) & 4095]
      if !soft_matches(datan2(y, x), soft_atan2(y, x)) && tally.text.is_empty() {
        tally.text = soft_report_pair(y, x, soft_atan2(y, x), datan2(y, x))
      }
    }
  }
  assert_eq(tally.text, "")
  assert_true(tally.count > 390000)
}
