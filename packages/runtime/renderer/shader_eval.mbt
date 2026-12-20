///|
// The lighting core read in double precision: the tree each language's text is emitted
// from, walked by an interpreter instead of a compiler. It is how the inverse design reads
// a surface (shader_analytic.mbt) without a frame being drawn, and it is the same tree, so
// what it reads is what the shaders shade by, to the precision of a double against a float.
// A value is one to four lanes; a comparison's lanes are one where it holds and zero where
// it does not. A scalar beside a vector stands in every lane of it, as a shader reads one.
// Nothing here is in a hash path: the readings are the inverse design's, and its decisions
// are theirs
priv struct Ev {
  lanes : Array[Double]
}

///|
fn ev_one(x : Double) -> Ev {
  { lanes: [x], }
}

///|
fn Ev::width(self : Ev) -> Int32 {
  self.lanes.length()
}

///|
// a lane of a value: a scalar's one lane is every lane of it
fn Ev::at(self : Ev, lane : Int32) -> Double {
  if self.lanes.length() == 1 {
    self.lanes[0]
  } else if lane < self.lanes.length() {
    self.lanes[lane]
  } else {
    self.lanes[self.lanes.length() - 1]
  }
}

///|
// two values lane by lane, over the wider of the two
fn ev_pair(a : Ev, b : Ev, op : (Double, Double) -> Double) -> Ev {
  let width = if a.width() >= b.width() { a.width() } else { b.width() }
  let lanes : Array[Double] = []
  for lane in 0..<width {
    lanes.push(op(a.at(lane), b.at(lane)))
  }
  { lanes, }
}

///|
fn ev_add(a : Double, b : Double) -> Double {
  a + b
}

///|
fn ev_sub(a : Double, b : Double) -> Double {
  a - b
}

///|
fn ev_mul(a : Double, b : Double) -> Double {
  a * b
}

///|
fn ev_div(a : Double, b : Double) -> Double {
  a / b
}

///|
// a comparison lane by lane: one where it holds, zero where it does not
fn ev_compare(a : Ev, b : Ev, holds : (Double, Double) -> Bool) -> Ev {
  let width = if a.width() >= b.width() { a.width() } else { b.width() }
  let lanes : Array[Double] = []
  for lane in 0..<width {
    lanes.push(if holds(a.at(lane), b.at(lane)) { 1.0 } else { 0.0 })
  }
  { lanes, }
}

///|
// the number a literal of the tree spells: a sign, digits, a fraction and an exponent,
// read as the products and quotients of powers of ten, never through the host
fn ev_number(text : String) -> Double {
  let mut sign = 1.0
  let mut whole = 0.0
  let mut fraction = 0.0
  let mut digits = 0
  let mut exponent = 0
  let mut exponent_sign = 1
  let mut state = 0
  for character in text {
    if character == '-' {
      if state == 2 {
        exponent_sign = -1
      } else {
        sign = -1.0
      }
    } else if character == '.' {
      state = 1
    } else if character == 'e' || character == 'E' {
      state = 2
    } else if character != '+' {
      let digit = (character.to_int() - 48).to_double()
      if state == 0 {
        whole = whole * 10.0 + digit
      } else if state == 1 {
        fraction = fraction * 10.0 + digit
        digits += 1
      } else {
        exponent = exponent * 10 + digit.to_int()
      }
    }
  }
  let value = sign * (whole + fraction / ev_power(10.0, digits.to_double()))
  let mut power = exponent_sign * exponent
  let mut factor = 1.0
  while power > 0 {
    factor = factor * 10.0
    power = power - 1
  }
  while power < 0 {
    factor = factor / 10.0
    power = power + 1
  }
  value * factor
}

///|
// an integer power by squaring, exact where the products are; a fraction as
// exp(y · ln x) by the engine's own logarithm and the seam's exponent (only the display
// space's curve asks one)
fn ev_power(x : Double, y : Double) -> Double {
  if y == y.floor() && y.abs() <= 64.0 {
    let mut base = x
    let mut result = 1.0
    let mut exponent = y.to_int()
    let inverse = exponent < 0
    if inverse {
      exponent = -exponent
    }
    while exponent > 0 {
      if exponent % 2 == 1 {
        result = result * base
      }
      base = base * base
      exponent = exponent / 2
    }
    if inverse {
      1.0 / result
    } else {
      result
    }
  } else if x == 0.0 {
    if y > 0.0 {
      0.0
    } else {
      0x7FF0000000000000L.reinterpret_as_double()
    }
  } else if x < 0.0 || x.is_nan() {
    0x7FF8000000000001L.reinterpret_as_double()
  } else {
    @core.dexp(y * @core.dln(x))
  }
}

///|
fn ev_clamp(x : Double, low : Double, high : Double) -> Double {
  if x < low {
    low
  } else if x > high {
    high
  } else {
    x
  }
}

///|
// the builtins the core and the analytic lighting call
fn ev_builtin(name : String, args : Array[Ev]) -> Ev {
  if name == "min" {
    ev_pair(args[0], args[1], fn(a : Double, b : Double) -> Double {
      if a < b {
        a
      } else {
        b
      }
    })
  } else if name == "max" {
    ev_pair(args[0], args[1], fn(a : Double, b : Double) -> Double {
      if a > b {
        a
      } else {
        b
      }
    })
  } else if name == "clamp" {
    let width = args[0].width()
    let lanes : Array[Double] = []
    for lane in 0..<width {
      lanes.push(ev_clamp(args[0].at(lane), args[1].at(lane), args[2].at(lane)))
    }
    { lanes, }
  } else if name == "mix" {
    let width = if args[0].width() >= args[1].width() {
      args[0].width()
    } else {
      args[1].width()
    }
    let lanes : Array[Double] = []
    for lane in 0..<width {
      let share = args[2].at(lane)
      lanes.push(
        args[0].at(lane) + (args[1].at(lane) - args[0].at(lane)) * share,
      )
    }
    { lanes, }
  } else if name == "pow" {
    ev_pair(args[0], args[1], ev_power)
  } else if name == "step" {
    ev_compare(args[1], args[0], fn(x : Double, edge : Double) -> Bool {
      x >= edge
    })
  } else if name == "dot" {
    let width = if args[0].width() >= args[1].width() {
      args[0].width()
    } else {
      args[1].width()
    }
    let mut sum = 0.0
    for lane in 0..<width {
      sum = sum + args[0].at(lane) * args[1].at(lane)
    }
    ev_one(sum)
  } else if name == "length" {
    let mut sum = 0.0
    for lane in 0..<args[0].width() {
      sum = sum + args[0].at(lane) * args[0].at(lane)
    }
    ev_one(sum.sqrt())
  } else if name == "distance" {
    let mut sum = 0.0
    for lane in 0..<args[0].width() {
      let gap = args[0].at(lane) - args[1].at(lane)
      sum = sum + gap * gap
    }
    ev_one(sum.sqrt())
  } else if name == "normalize" {
    let mut sum = 0.0
    for lane in 0..<args[0].width() {
      sum = sum + args[0].at(lane) * args[0].at(lane)
    }
    let length = sum.sqrt()
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(if length > 0.0 { args[0].at(lane) / length } else { 0.0 })
    }
    { lanes, }
  } else if name == "reflect" {
    let mut sum = 0.0
    for lane in 0..<3 {
      sum = sum + args[1].at(lane) * args[0].at(lane)
    }
    let lanes : Array[Double] = []
    for lane in 0..<3 {
      lanes.push(args[0].at(lane) - 2.0 * sum * args[1].at(lane))
    }
    { lanes, }
  } else if name == "cross" {
    let lanes = [
      args[0].at(1) * args[1].at(2) - args[0].at(2) * args[1].at(1),
      args[0].at(2) * args[1].at(0) - args[0].at(0) * args[1].at(2),
      args[0].at(0) * args[1].at(1) - args[0].at(1) * args[1].at(0),
    ]
    { lanes, }
  } else if name == "smoothstep" {
    let width = args[2].width()
    let lanes : Array[Double] = []
    for lane in 0..<width {
      let span = args[1].at(lane) - args[0].at(lane)
      let share = ev_clamp(
        (args[2].at(lane) - args[0].at(lane)) /
        (if span != 0.0 { span } else { 1.0e-30 }),
        0.0,
        1.0,
      )
      lanes.push(share * share * (3.0 - 2.0 * share))
    }
    { lanes, }
  } else if name == "sqrt" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(args[0].at(lane).sqrt())
    }
    { lanes, }
  } else if name == "exp" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(@core.dexp(args[0].at(lane)))
    }
    { lanes, }
  } else if name == "exp2" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(ev_power(2.0, args[0].at(lane)))
    }
    { lanes, }
  } else if name == "log" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(@core.dln(args[0].at(lane)))
    }
    { lanes, }
  } else if name == "abs" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(args[0].at(lane).abs())
    }
    { lanes, }
  } else if name == "fract" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(args[0].at(lane) - args[0].at(lane).floor())
    }
    { lanes, }
  } else if name == "sin" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(@core.dsin(args[0].at(lane)))
    }
    { lanes, }
  } else if name == "cos" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(@core.dcos(args[0].at(lane)))
    }
    { lanes, }
  } else if name == "floor" {
    let lanes : Array[Double] = []
    for lane in 0..<args[0].width() {
      lanes.push(args[0].at(lane).floor())
    }
    { lanes, }
  } else if name == "any" || name == "all" {
    let mut holds = name == "all"
    for lane in 0..<args[0].width() {
      let lane_holds = args[0].at(lane) != 0.0
      holds = if name == "all" {
        holds && lane_holds
      } else {
        holds || lane_holds
      }
    }
    ev_one(if holds { 1.0 } else { 0.0 })
  } else {
    abort(
      "the lighting reads a builtin named \{name}, which nothing here evaluates",
    )
  }
}

///|
fn ev_function(name : String, functions : Array[ShaderFn]) -> ShaderFn {
  for function in functions {
    if function.name == name {
      return function
    }
  }
  abort("the lighting calls a function named \{name}, which nothing declares")
}

///|
// the uniforms the read being evaluated was given, which every function of the tree
// sees as a shader's globals
let ev_globals : Ref[Map[String, Ev]] = Ref(Map([]))

///|
// a tree read: names and uniforms from what the caller gives, calls into the functions
fn ev_expr(
  expr : Expr,
  env : Map[String, Ev],
  functions : Array[ShaderFn],
) -> Ev {
  match expr {
    Lit(text) => ev_one(ev_number(text))
    Name(name) =>
      match env.get(name) {
        Some(value) => value
        None => abort("the lighting reads \{name}, which nothing gave")
      }
    Uniform(glsl, _) =>
      match env.get(glsl) {
        Some(value) => value
        None =>
          abort("the lighting reads the uniform \{glsl}, which nothing gave")
      }
    Vec(_, parts) => {
      let lanes : Array[Double] = []
      for part in parts {
        let value = ev_expr(part, env, functions)
        for lane in 0..<value.width() {
          lanes.push(value.at(lane))
        }
      }
      { lanes, }
    }
    Swizzle(value, lanes) => {
      let read = ev_expr(value, env, functions)
      let out : Array[Double] = []
      for lane in lanes {
        let index = if lane == 'x' || lane == 'r' {
          0
        } else if lane == 'y' || lane == 'g' {
          1
        } else if lane == 'z' || lane == 'b' {
          2
        } else {
          3
        }
        out.push(read.at(index))
      }
      { lanes: out, }
    }
    Call(name, args) => {
      let values : Array[Ev] = []
      for arg in args {
        values.push(ev_expr(arg, env, functions))
      }
      let declared = functions.any(fn(function : ShaderFn) -> Bool {
        function.name == name
      })
      if declared {
        ev_function_call(ev_function(name, functions), values, functions)
      } else {
        ev_builtin(name, values)
      }
    }
    Neg(value) => {
      let read = ev_expr(value, env, functions)
      let lanes : Array[Double] = []
      for lane in 0..<read.width() {
        lanes.push(-read.at(lane))
      }
      { lanes, }
    }
    Sum(a, b) =>
      ev_pair(ev_expr(a, env, functions), ev_expr(b, env, functions), ev_add)
    Difference(a, b) =>
      ev_pair(ev_expr(a, env, functions), ev_expr(b, env, functions), ev_sub)
    Product(a, b) =>
      ev_pair(ev_expr(a, env, functions), ev_expr(b, env, functions), ev_mul)
    Quotient(a, b) =>
      ev_pair(ev_expr(a, env, functions), ev_expr(b, env, functions), ev_div)
    Less(a, b) =>
      ev_compare(ev_expr(a, env, functions), ev_expr(b, env, functions), fn(
        x : Double,
        y : Double,
      ) -> Bool {
        x < y
      })
    LessEqual(a, b) =>
      ev_compare(ev_expr(a, env, functions), ev_expr(b, env, functions), fn(
        x : Double,
        y : Double,
      ) -> Bool {
        x <= y
      })
    Greater(a, b) =>
      ev_compare(ev_expr(a, env, functions), ev_expr(b, env, functions), fn(
        x : Double,
        y : Double,
      ) -> Bool {
        x > y
      })
    GreaterEqual(a, b) =>
      ev_compare(ev_expr(a, env, functions), ev_expr(b, env, functions), fn(
        x : Double,
        y : Double,
      ) -> Bool {
        x >= y
      })
    Choose(condition, no, yes) => {
      let gate = ev_expr(condition, env, functions)
      let refused = ev_expr(no, env, functions)
      let taken = ev_expr(yes, env, functions)
      if gate.width() == 1 {
        if gate.at(0) != 0.0 {
          taken
        } else {
          refused
        }
      } else {
        let lanes : Array[Double] = []
        for lane in 0..<gate.width() {
          lanes.push(
            if gate.at(lane) != 0.0 {
              taken.at(lane)
            } else {
              refused.at(lane)
            },
          )
        }
        { lanes, }
      }
    }
  }
}

///|
// a function of the lighting read with its arguments bound to its parameters: a local
// is bound as its statement comes, an assignment makes a bound one new, and the last
// return is its value
fn ev_function_call(
  function : ShaderFn,
  arguments : Array[Ev],
  functions : Array[ShaderFn],
) -> Ev {
  // the uniforms are the globals of the tree: a function sees them beside its own
  let env : Map[String, Ev] = Map([])
  for key in ev_globals.val.keys() {
    env[key] = ev_globals.val[key]
  }
  for index in 0..<function.parameters.length() {
    env[function.parameters[index].0] = arguments[index]
  }
  let mut result = ev_one(0.0)
  for statement in function.body {
    match statement {
      Let(name, _, value) => env[name] = ev_expr(value, env, functions)
      Assign(name, op, value) =>
        match env.get(name) {
          Some(before) => {
            let after = ev_expr(value, env, functions)
            env[name] = if op == "+" {
              ev_pair(before, after, ev_add)
            } else if op == "-" {
              ev_pair(before, after, ev_sub)
            } else if op == "*" {
              ev_pair(before, after, ev_mul)
            } else if op == "/" {
              ev_pair(before, after, ev_div)
            } else {
              after
            }
          }
          None =>
            abort("\{function.name} assigns \{name}, which it never bound")
        }
      Return(value) => result = ev_expr(value, env, functions)
    }
  }
  result
}

///|
// a function of the lighting read with its arguments and what it reads by name (its
// uniforms), every value lanes of doubles; the value it returns is its lanes
pub fn lighting_read(
  name : String,
  arguments : Array[Array[Double]],
  given : Map[String, Array[Double]],
) -> Array[Double] {
  let globals : Map[String, Ev] = Map([])
  for key in given.keys() {
    globals[key] = { lanes: given[key], }
  }
  ev_globals.val = globals
  let env : Map[String, Ev] = Map([])
  for key in globals.keys() {
    env[key] = globals[key]
  }
  let values : Array[Ev] = []
  for argument in arguments {
    values.push({ lanes: argument, })
  }
  let value = ev_function_call(
    ev_function(name, shader_lighting()),
    values,
    shader_lighting(),
  )
  value.lanes
}
