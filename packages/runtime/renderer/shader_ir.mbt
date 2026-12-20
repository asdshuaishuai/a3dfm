///|
// The lighting core's one source. A function of the core is written once, as a
// tree (shader_core.mbt), and emitted twice: as GLSL for WebGL2 and as WGSL for
// WebGPU. The two languages spell one meaning apart in five ways, and the
// emitters know those five alone: the names of the types; a local, which GLSL
// declares with its type and WGSL with `let`; a scalar beside a vector, where
// GLSL lets the scalar stand and WGSL wants it spread into a vector of the
// other's size; a choice, which GLSL writes as a ternary over one condition and
// as a mix over a vector of them and WGSL as `select` either way; and a
// comparison of two vectors, a function in GLSL and an operator in WGSL. The
// operations, their order and their association are the tree's, once. The
// emitters put brackets where the order needs them and nowhere else, so what
// they write reads as the hand-written text did
pub(all) enum Ty {
  F32
  Vec2
  Vec3
  Vec4
}

///|
// how many components a type has
fn Ty::width(self : Ty) -> Int32 {
  match self {
    F32 => 1
    Vec2 => 2
    Vec3 => 3
    Vec4 => 4
  }
}

///|
fn Ty::glsl(self : Ty) -> String {
  match self {
    F32 => "float"
    Vec2 => "vec2"
    Vec3 => "vec3"
    Vec4 => "vec4"
  }
}

///|
fn Ty::wgsl(self : Ty) -> String {
  match self {
    F32 => "f32"
    Vec2 => "vec2f"
    Vec3 => "vec3f"
    Vec4 => "vec4f"
  }
}

///|
fn Ty::spelled(self : Ty, wgsl : Bool) -> String {
  if wgsl {
    self.wgsl()
  } else {
    self.glsl()
  }
}

///|
// a float literal as both languages write one: a decimal point or an exponent
// in it, and the shortest text that reads back as the number
pub fn literal(value : Double) -> String {
  let text = value.to_string()
  if text.contains(".") || text.contains("e") {
    text
  } else {
    "\{text}.0"
  }
}

///|
pub(all) enum Expr {
  Lit(String)
  Name(String)
  Uniform(String, String)
  Vec(Ty, Array[Expr])
  Swizzle(Expr, String)
  Call(String, Array[Expr])
  Neg(Expr)
  Sum(Expr, Expr)
  Difference(Expr, Expr)
  Product(Expr, Expr)
  Quotient(Expr, Expr)
  Less(Expr, Expr)
  LessEqual(Expr, Expr)
  Greater(Expr, Expr)
  GreaterEqual(Expr, Expr)
  Choose(Expr, Expr, Expr)
}

///|
impl Add for Expr with fn add(self : Expr, that : Expr) -> Expr {
  Sum(self, that)
}

///|
impl Sub for Expr with fn sub(self : Expr, that : Expr) -> Expr {
  Difference(self, that)
}

///|
impl Mul for Expr with fn mul(self : Expr, that : Expr) -> Expr {
  Product(self, that)
}

///|
impl Div for Expr with fn div(self : Expr, that : Expr) -> Expr {
  Quotient(self, that)
}

///|
// the builtins every argument of which is a value of one type: a scalar
// argument of a vector call is spread in WGSL, as GLSL spreads it itself
let spread_builtins : Array[String] = [
  "clamp", "min", "max", "mix", "pow", "step",
]

///|
// the builtins that make a scalar of vectors, and those that make a condition
let scalar_builtins : Array[String] = ["dot", "length", "distance"]

///|
let condition_builtins : Array[String] = ["any", "all"]

///|
// How many components a value has: one for a scalar, two to four for a vector.
// A condition has none: it is never spread beside anything, and a comparison
// says whether it compares vectors by the width of what it compares, and none
// for a scalar
fn Expr::width(self : Expr, env : Map[String, Ty]) -> Int32 {
  match self {
    Lit(_) | Uniform(_, _) => 1
    Name(name) =>
      match env.get(name) {
        Some(ty) => ty.width()
        None => abort("the shader core reads \{name}, which nothing declares")
      }
    Vec(ty, _) => ty.width()
    Swizzle(_, lanes) => lanes.length().to_int()
    Call(name, args) =>
      if scalar_builtins.contains(name) || condition_builtins.contains(name) {
        0
      } else {
        args[0].width(env)
      }
    Neg(value) => value.width(env)
    Sum(a, b) | Difference(a, b) | Product(a, b) | Quotient(a, b) => {
      let mine = a.width(env)
      let theirs = b.width(env)
      if mine >= theirs {
        mine
      } else {
        theirs
      }
    }
    Less(a, b) | LessEqual(a, b) | Greater(a, b) | GreaterEqual(a, b) => {
      let mine = a.width(env)
      let theirs = b.width(env)
      let wide = if mine >= theirs { mine } else { theirs }
      // a comparison of vectors is a vector of conditions; of scalars, one
      if wide > 1 {
        wide
      } else {
        0
      }
    }
    Choose(_, _, yes) => yes.width(env)
  }
}

///|
// the precedence an expression is written at, from the loosest: a choice, a
// comparison, a sum, a product, a negation, and what needs no brackets
const CHOICE : Int32 = 0

///|
const COMPARE : Int32 = 1

///|
const SUM : Int32 = 2

///|
const PRODUCT : Int32 = 3

///|
const UNARY : Int32 = 4

///|
const ATOM : Int32 = 5

///|
fn Expr::parts(
  self : Expr,
  wgsl : Bool,
  env : Map[String, Ty],
) -> (Int32, String) {
  match self {
    Lit(text) => (ATOM, text)
    Name(name) => (ATOM, name)
    Uniform(glsl, wgsl_field) =>
      if wgsl {
        // a field of the stage input is not the block's
        if wgsl_field.has_prefix("input.") {
          (ATOM, wgsl_field)
        } else {
          (ATOM, "uniforms.\{wgsl_field}")
        }
      } else {
        (ATOM, glsl)
      }
    Vec(ty, parts) =>
      (ATOM, "\{ty.spelled(wgsl)}(\{Expr::arguments(parts, wgsl, env)})")
    Swizzle(value, lanes) => (ATOM, "\{value.emit(wgsl, env, ATOM)}.\{lanes}")
    Call(name, args) => (ATOM, Expr::call_text(name, args, wgsl, env))
    Neg(value) => (UNARY, "-\{value.emit(wgsl, env, UNARY)}")
    Sum(a, b) =>
      (
        SUM,
        "\{a.beside(b, wgsl, env, SUM, IN_WGSL)} + \{b.beside(a, wgsl, env, SUM, IN_WGSL)}",
      )
    Difference(a, b) =>
      (
        SUM,
        "\{a.beside(b, wgsl, env, SUM, IN_WGSL)} - \{b.beside(a, wgsl, env, PRODUCT, IN_WGSL)}",
      )
    Product(a, b) =>
      (
        PRODUCT,
        "\{a.beside(b, wgsl, env, PRODUCT, NEVER)} * \{b.beside(a, wgsl, env, if b is Quotient(_, _) { UNARY } else { PRODUCT }, NEVER)}",
      )
    Quotient(a, b) =>
      (
        PRODUCT,
        "\{a.beside(b, wgsl, env, PRODUCT, IN_WGSL)} / \{b.beside(a, wgsl, env, UNARY, NEVER)}",
      )
    Less(a, b) => Expr::comparison("lessThan", "<", a, b, wgsl, env)
    LessEqual(a, b) => Expr::comparison("lessThanEqual", "<=", a, b, wgsl, env)
    Greater(a, b) => Expr::comparison("greaterThan", ">", a, b, wgsl, env)
    GreaterEqual(a, b) =>
      Expr::comparison("greaterThanEqual", ">=", a, b, wgsl, env)
    Choose(condition, no, yes) =>
      if wgsl {
        (ATOM, "select(\{Expr::arguments([no, yes, condition], wgsl, env)})")
      } else if condition.width(env) > 1 {
        (ATOM, "mix(\{Expr::arguments([no, yes, condition], wgsl, env)})")
      } else {
        (
          CHOICE,
          "\{condition.emit(wgsl, env, COMPARE)} ? \{yes.emit(wgsl, env, CHOICE)} : \{no.emit(wgsl, env, CHOICE)}",
        )
      }
  }
}

///|
fn Expr::emit(
  self : Expr,
  wgsl : Bool,
  env : Map[String, Ty],
  outer : Int32,
) -> String {
  let (own, text) = self.parts(wgsl, env)
  if own < outer {
    "(\{text})"
  } else {
    text
  }
}

// Whether a scalar beside a vector is spread into a vector of its size: never,
// where both languages take a scalar beside a vector in a product and under it
// in a quotient; in WGSL alone, where GLSL adds a scalar to a vector and
// subtracts it from one and the language does not (Tint, the validator the
// checks run, takes it anyway: measured 2026-12-19, and the hand-written
// `a * x + b` of acesFilm leaned on that; the standard is what is written
// here); in both, where the two sides of a comparison are of one width

///|
const NEVER : Int32 = 0

///|
const IN_WGSL : Int32 = 1

///|
const IN_BOTH : Int32 = 2

///|
// a value beside another in a sum, a product or a comparison, written at the
// precedence its place needs
fn Expr::beside(
  self : Expr,
  other : Expr,
  wgsl : Bool,
  env : Map[String, Ty],
  outer : Int32,
  spread : Int32,
) -> String {
  let mine = self.width(env)
  let theirs = other.width(env)
  let widen = mine == 1 &&
    theirs > 1 &&
    (spread == IN_BOTH || (spread == IN_WGSL && wgsl))
  if widen {
    if wgsl {
      "vec\{theirs}f(\{self.emit(wgsl, env, COMPARE)})"
    } else {
      "vec\{theirs}(\{self.emit(wgsl, env, COMPARE)})"
    }
  } else {
    self.emit(wgsl, env, outer)
  }
}

///|
// a comparison: of two scalars an operator in both languages; of two vectors a
// function in GLSL and the same operator in WGSL, the narrower side spread
fn Expr::comparison(
  function : String,
  operator : String,
  a : Expr,
  b : Expr,
  wgsl : Bool,
  env : Map[String, Ty],
) -> (Int32, String) {
  let wide = a.width(env) > 1 || b.width(env) > 1
  let left = a.beside(b, wgsl, env, COMPARE, IN_BOTH)
  let right = b.beside(a, wgsl, env, COMPARE, IN_BOTH)
  if wgsl || !wide {
    (COMPARE, "\{left} \{operator} \{right}")
  } else {
    (COMPARE, "\{function}(\{left}, \{right})")
  }
}

///|
fn Expr::arguments(
  args : Array[Expr],
  wgsl : Bool,
  env : Map[String, Ty],
) -> String {
  let texts : Array[String] = []
  for arg in args {
    texts.push(arg.emit(wgsl, env, COMPARE))
  }
  texts.join(", ")
}

///|
// a call of a builtin: in WGSL a scalar argument of a call whose first argument
// is a vector is spread, where GLSL spreads it itself
fn Expr::call_text(
  name : String,
  args : Array[Expr],
  wgsl : Bool,
  env : Map[String, Ty],
) -> String {
  let spread = if wgsl &&
    spread_builtins.contains(name) &&
    args.length() > 0 &&
    args[0].width(env) > 1 {
    args[0].width(env)
  } else {
    0
  }
  let texts : Array[String] = []
  for arg in args {
    if spread > 0 && arg.width(env) == 1 {
      texts.push("vec\{spread}f(\{arg.emit(wgsl, env, COMPARE)})")
    } else {
      texts.push(arg.emit(wgsl, env, COMPARE))
    }
  }
  "\{name}(\{texts.join(", ")})"
}

///|
pub(all) enum Stmt {
  Let(String, Ty, Expr)
  Return(Expr)
  Assign(String, String, Expr)
}

///|
fn Stmt::emit(self : Stmt, wgsl : Bool, env : Map[String, Ty]) -> String {
  match self {
    Let(name, ty, value) => {
      env[name] = ty
      if wgsl {
        "  let \{name} = \{value.emit(wgsl, env, CHOICE)};"
      } else {
        "  \{ty.glsl()} \{name} = \{value.emit(wgsl, env, CHOICE)};"
      }
    }
    Return(value) => "  return \{value.emit(wgsl, env, CHOICE)};"
    Assign(name, op, value) =>
      // a local given a new value, out of its own and another's: `direct *= ...` as
      // the main shaders write it. Only the analytic model (shader_analytic.mbt)
      // holds one: its trees are read and compared as text, never compiled, and WGSL
      // would want the local a var to take one
      if op == "" {
        "  \{name} = \{value.emit(wgsl, env, CHOICE)};"
      } else {
        "  \{name} \{op}= \{value.emit(wgsl, env, CHOICE)};"
      }
  }
}

///|
pub(all) struct ShaderFn {
  name : String
  parameters : Array[(String, Ty)]
  result : Ty
  body : Array[Stmt]
}

///|
// a function as one language reads it: its header, its statements two spaces in,
// and its closing bracket
pub fn ShaderFn::emit(self : ShaderFn, wgsl : Bool) -> String {
  let env : Map[String, Ty] = Map([])
  let names : Array[String] = []
  for parameter in self.parameters {
    let name = parameter.0
    let ty = parameter.1
    env[name] = ty
    if wgsl {
      names.push("\{name}: \{ty.wgsl()}")
    } else {
      names.push("\{ty.glsl()} \{name}")
    }
  }
  let text = StringBuilder()
  if wgsl {
    text.write_string(
      "fn \{self.name}(\{names.join(", ")}) -> \{self.result.wgsl()} {",
    )
  } else {
    text.write_string(
      "\{self.result.glsl()} \{self.name}(\{names.join(", ")}) {",
    )
  }
  for statement in self.body {
    text.write_string("\n\{statement.emit(wgsl, env)}")
  }
  text.write_string("\n}\n")
  text.to_string()
}

///|
// functions one after another, a blank line between them
pub fn emit_shader(functions : Array[ShaderFn], wgsl : Bool) -> String {
  let texts : Array[String] = []
  for function in functions {
    texts.push(function.emit(wgsl))
  }
  texts.join("\n")
}

///|
// a float literal; a negative one is the negation of a positive one, as the
// languages write it in a constructor
pub fn num(value : Double) -> Expr {
  if value < 0.0 {
    Neg(Lit(literal(-value)))
  } else {
    Lit(literal(value))
  }
}

///|
// a parameter or a local by its name
pub fn sym(name : String) -> Expr {
  Name(name)
}

///|
// a uniform as each language declares it: GLSL by its own uniform (`uSrgb`), WGSL
// by its field of the block (`srgb`)
pub fn uniform(glsl : String, wgsl_field : String) -> Expr {
  Uniform(glsl, wgsl_field)
}

///|
pub fn v2(x : Expr, y : Expr) -> Expr {
  Vec(Vec2, [x, y])
}

///|
pub fn v3(x : Expr, y : Expr, z : Expr) -> Expr {
  Vec(Vec3, [x, y, z])
}

///|
pub fn v4(x : Expr, y : Expr, z : Expr, w : Expr) -> Expr {
  Vec(Vec4, [x, y, z, w])
}

///|
// one value into every component of a vector
pub fn spread(ty : Ty, value : Expr) -> Expr {
  Vec(ty, [value])
}

///|
pub fn swizzle(value : Expr, lanes : String) -> Expr {
  Swizzle(value, lanes)
}

///|
pub fn call(name : String, args : Array[Expr]) -> Expr {
  Call(name, args)
}

///|
pub fn dot_(a : Expr, b : Expr) -> Expr {
  Call("dot", [a, b])
}

///|
pub fn min(a : Expr, b : Expr) -> Expr {
  Call("min", [a, b])
}

///|
pub fn max(a : Expr, b : Expr) -> Expr {
  Call("max", [a, b])
}

///|
pub fn clamp(x : Expr, low : Expr, high : Expr) -> Expr {
  Call("clamp", [x, low, high])
}

///|
pub fn pow(x : Expr, y : Expr) -> Expr {
  Call("pow", [x, y])
}

///|
pub fn sqrt(x : Expr) -> Expr {
  Call("sqrt", [x])
}

///|
pub fn exp2(x : Expr) -> Expr {
  Call("exp2", [x])
}

///|
pub fn fract(x : Expr) -> Expr {
  Call("fract", [x])
}

///|
pub fn sin(x : Expr) -> Expr {
  Call("sin", [x])
}

///|
pub fn length(x : Expr) -> Expr {
  Call("length", [x])
}

///|
pub fn any(x : Expr) -> Expr {
  Call("any", [x])
}

///|
// the linear interpolation of two values by a weight
pub fn lerp(no : Expr, yes : Expr, weight : Expr) -> Expr {
  Call("mix", [no, yes, weight])
}

///|
pub fn step(edge : Expr, x : Expr) -> Expr {
  Call("step", [edge, x])
}

///|
pub fn less(a : Expr, b : Expr) -> Expr {
  Less(a, b)
}

///|
pub fn less_equal(a : Expr, b : Expr) -> Expr {
  LessEqual(a, b)
}

///|
pub fn greater(a : Expr, b : Expr) -> Expr {
  Greater(a, b)
}

///|
pub fn greater_equal(a : Expr, b : Expr) -> Expr {
  GreaterEqual(a, b)
}

///|
// one of two values by a condition: the value where it does not hold, and the
// value where it does
pub fn choose(condition : Expr, no : Expr, yes : Expr) -> Expr {
  Choose(condition, no, yes)
}

///|
pub fn let_(name : String, ty : Ty, value : Expr) -> Stmt {
  Let(name, ty, value)
}

///|
pub fn ret(value : Expr) -> Stmt {
  Return(value)
}

///|
// a local made new: with no operator it is given the value, with one the value is
// combined into it (`+`, `*`, ...)
pub fn assign(name : String, op : String, value : Expr) -> Stmt {
  Assign(name, op, value)
}

///|
pub fn shader_fn(
  name : String,
  parameters : Array[(String, Ty)],
  result : Ty,
  body : Array[Stmt],
) -> ShaderFn {
  { name, parameters, result, body, }
}
