///|
// The double-precision functions the engine evaluates with on a wasm target: the toolchain
// compiles fdlibm into the module for them, so @math answers without the host and gives the
// same bits on every machine. softmath_ported.mbt is the choice everywhere else; moon.pkg
// picks one file per target.
pub fn dsin(x : Double) -> Double {
  @math.sin(x)
}

///|
pub fn dcos(x : Double) -> Double {
  @math.cos(x)
}

///|
pub fn dtan(x : Double) -> Double {
  @math.tan(x)
}

///|
pub fn dexp(x : Double) -> Double {
  @math.exp(x)
}

///|
pub fn datan(x : Double) -> Double {
  @math.atan(x)
}

///|
pub fn datan2(y : Double, x : Double) -> Double {
  @math.atan2(y, x)
}

///|
pub fn dasin(x : Double) -> Double {
  @math.asin(x)
}

///|
pub fn dacos(x : Double) -> Double {
  @math.acos(x)
}
