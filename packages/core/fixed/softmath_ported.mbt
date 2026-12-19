///|
// The double-precision functions the engine evaluates with, wherever the host would answer
// them with a library of its own: a JS engine's Math, a native build's C library. There
// whatever they build a hash from would be the host's too, so the engine's port in
// softmath.mbt answers instead. On a wasm target softmath_module.mbt is the choice: the
// module carries fdlibm itself and does not ask the host. moon.pkg picks one file per
// target, both are fdlibm and agree bit for bit (softmath_tests_module.mbt sweeps them
// against each other). Everything that joins a hash goes through these, never through the
// double-precision functions of @math directly.
pub fn dsin(x : Double) -> Double {
  soft_sin(x)
}

///|
pub fn dcos(x : Double) -> Double {
  soft_cos(x)
}

///|
pub fn dtan(x : Double) -> Double {
  soft_tan(x)
}

///|
pub fn dexp(x : Double) -> Double {
  soft_exp(x)
}

///|
pub fn datan(x : Double) -> Double {
  soft_atan(x)
}

///|
pub fn datan2(y : Double, x : Double) -> Double {
  soft_atan2(y, x)
}

///|
pub fn dasin(x : Double) -> Double {
  soft_asin(x)
}

///|
pub fn dacos(x : Double) -> Double {
  soft_acos(x)
}
