///|
// The lighting core, written once: the functions both shader sets shade a surface
// by, in the order GLSL declares them (a function after those it calls). Each is
// emitted for WebGL2 and for WebGPU by shader_ir.mbt and written by hand in
// neither set; tests/shader-twins.test.mjs holds both. What a loop, a texture
// read or a branch would take — the reflection's march, the shadow's search, the
// parallax's descent — is not here: those are each program's own
pub fn shader_core() -> Array[ShaderFn] {
  [
    fresnel_schlick(),
    distribution_ggx(),
    geometry_schlick_ggx(),
    geometry_smith(),
    bounded_highlight(),
    env_brdf_approx(),
    shadow_rotation(),
    visibility_height(),
    specular_environment(),
    multiple_scattering(),
    specular_energy(),
    clearcoat_lobe(),
    srgb_to_linear(),
    vertex_light(),
    aces_film(),
    to_srgb(),
  ]
}

///|
// the names of the core, in the order it is declared
pub fn core_names() -> Array[String] {
  let names : Array[String] = []
  for function in shader_core() {
    names.push(function.name)
  }
  names
}

///|
// some of the core as GLSL reads it: a program takes the functions it calls and
// gets them in the order they are declared
pub fn core_glsl(names : Array[String]) -> String {
  core_text(names, false)
}

///|
pub fn core_wgsl(names : Array[String]) -> String {
  core_text(names, true)
}

///|
fn core_text(names : Array[String], wgsl : Bool) -> String {
  let chosen : Array[ShaderFn] = []
  for function in shader_core() {
    if names.contains(function.name) {
      chosen.push(function)
    }
  }
  for name in names {
    if !chosen.any(fn(function : ShaderFn) -> Bool { function.name == name }) {
      abort("no function of the lighting core is named \{name}")
    }
  }
  emit_shader(chosen, wgsl)
}

///|
// the Fresnel term: F0 head-on and white at grazing, by Schlick's approximation
fn fresnel_schlick() -> ShaderFn {
  let cos_theta = sym("cosTheta")
  let f0 = sym("f0")
  shader_fn("fresnelSchlick", [("cosTheta", F32), ("f0", Vec3)], Vec3, [
    ret(
      f0 +
      (num(1.0) - f0) *
      pow(clamp(num(1.0) - cos_theta, num(0.0), num(1.0)), num(5.0)),
    ),
  ])
}

///|
// the GGX normal distribution
fn distribution_ggx() -> ShaderFn {
  let n = sym("n")
  let h = sym("h")
  let roughness = sym("roughness")
  let a = sym("a")
  let a2 = sym("a2")
  let n_dot_h = sym("nDotH")
  shader_fn(
    "distributionGGX",
    [("n", Vec3), ("h", Vec3), ("roughness", F32)],
    F32,
    [
      let_("a", F32, roughness * roughness),
      let_("a2", F32, a * a),
      let_("nDotH", F32, max(dot_(n, h), num(0.0))),
      let_("denom", F32, n_dot_h * n_dot_h * (a2 - num(1.0)) + num(1.0)),
      ret(
        sym("a2") /
        max(num(3.14159265359) * sym("denom") * sym("denom"), num(1.0e-12)),
      ),
    ],
  )
}

///|
// the Schlick-GGX geometry term of one side
fn geometry_schlick_ggx() -> ShaderFn {
  let n_dot_v = sym("nDotV")
  let roughness = sym("roughness")
  let r = sym("r")
  let k = sym("k")
  shader_fn("geometrySchlickGGX", [("nDotV", F32), ("roughness", F32)], F32, [
    let_("r", F32, roughness + num(1.0)),
    let_("k", F32, r * r / num(8.0)),
    ret(n_dot_v / max(n_dot_v * (num(1.0) - k) + k, num(0.0001))),
  ])
}

///|
// the geometry term, Smith's: both sides' Schlick-GGX
fn geometry_smith() -> ShaderFn {
  let n = sym("n")
  let v = sym("v")
  let l = sym("l")
  let roughness = sym("roughness")
  shader_fn(
    "geometrySmith",
    [("n", Vec3), ("v", Vec3), ("l", Vec3), ("roughness", F32)],
    F32,
    [
      ret(
        call("geometrySchlickGGX", [max(dot_(n, v), num(0.0)), roughness]) *
        call("geometrySchlickGGX", [max(dot_(n, l), num(0.0)), roughness]),
      ),
    ],
  )
}

///|
// A direct light takes the highlight as specular * share * radiance. A point or a
// directional light on a near-mirror makes that up to a hundred and twenty-four
// thousand times the light's own radiance, at single pixels, and bloom spreads each
// one into a disc. No mirror shows a light brighter than the light: the share is
// bounded by what a roughness of a quarter gives at grazing incidence, so every
// rougher surface keeps every pixel, and a smoother one keeps its lobe up to the
// bound
fn bounded_highlight() -> ShaderFn {
  let specular = sym("specular")
  let share = sym("share")
  let f = sym("f")
  let limit = sym("limit")
  shader_fn(
    "boundedHighlight",
    [("specular", Vec3), ("share", F32), ("f", Vec3)],
    Vec3,
    [
      let_("limit", Vec3, f * num(104.0)),
      ret(
        choose(
          any(greater(specular * share, limit)),
          specular,
          limit / max(share, num(0.001)),
        ),
      ),
    ],
  )
}

///|
// Karis's approximation of the split-sum table, for a program that gave its
// table's unit up: A and B of a mirrored lobe by roughness and by the view's angle
fn env_brdf_approx() -> ShaderFn {
  let roughness = sym("roughness")
  let n_dot_v = sym("nDotV")
  let r = sym("r")
  shader_fn("envBRDFApprox", [("roughness", F32), ("nDotV", F32)], Vec2, [
    let_(
      "r",
      Vec4,
      roughness * v4(num(-1.0), num(-0.0275), num(-0.572), num(0.022)) +
      v4(num(1.0), num(0.0425), num(1.04), num(-0.04)),
    ),
    let_(
      "a004",
      F32,
      min(swizzle(r, "x") * swizzle(r, "x"), exp2(num(-9.28) * n_dot_v)) *
      swizzle(r, "x") +
      swizzle(r, "y"),
    ),
    ret(v2(num(-1.04), num(1.04)) * sym("a004") + swizzle(r, "zw")),
  ])
}

///|
// a per-pixel rotation for a shadow's filter, from a hash of the pixel
fn shadow_rotation() -> ShaderFn {
  shader_fn("shadowRotation", [("p", Vec2)], F32, [
    ret(
      fract(
        sin(dot_(sym("p"), v2(num(12.9898), num(78.233)))) * num(43758.5453),
      ),
    ),
  ])
}

///|
// the height-correlated Smith visibility of the energy-conserving model (Heitz)
fn visibility_height() -> ShaderFn {
  let n_dot_v = sym("nDotV")
  let n_dot_l = sym("nDotL")
  let alpha2 = sym("alpha2")
  shader_fn(
    "visibilityHeight",
    [("nDotV", F32), ("nDotL", F32), ("alpha", F32)],
    F32,
    [
      let_("alpha2", F32, sym("alpha") * sym("alpha")),
      ret(
        num(0.5) /
        (
          n_dot_l * sqrt(n_dot_v * n_dot_v * (num(1.0) - alpha2) + alpha2) +
          n_dot_v * sqrt(n_dot_l * n_dot_l * (num(1.0) - alpha2) + alpha2) +
          num(1.0e-6)
        ),
      ),
    ],
  )
}

///|
// the split-sum's specular environment: F0 by the table's A, white by its B
fn specular_environment() -> ShaderFn {
  let split = sym("split")
  let f0 = sym("f0")
  shader_fn("specularEnvironment", [("split", Vec2), ("f0", Vec3)], Vec3, [
    ret(
      clamp(f0 * swizzle(split, "x") + swizzle(split, "y"), num(0.0), num(1.0)),
    ),
  ])
}

///|
// the compensation of the multiple scattering a rough metal's lobe loses (Turquin)
fn multiple_scattering() -> ShaderFn {
  let split = sym("split")
  let f0 = sym("f0")
  let albedo = sym("albedo")
  shader_fn("multipleScattering", [("split", Vec2), ("f0", Vec3)], Vec3, [
    let_(
      "albedo",
      F32,
      max(swizzle(split, "x") + swizzle(split, "y"), num(0.001)),
    ),
    ret(spread(Vec3, num(1.0)) + f0 * (num(1.0) - albedo) / albedo),
  ])
}

///|
// the specular environment with its multiple scattering given back
fn specular_energy() -> ShaderFn {
  let split = sym("split")
  let f0 = sym("f0")
  shader_fn("specularEnergy", [("split", Vec2), ("f0", Vec3)], Vec3, [
    ret(
      call("specularEnvironment", [split, f0]) *
      call("multipleScattering", [split, f0]),
    ),
  ])
}

///|
// the clearcoat's lobe: its distribution by its Fresnel, with Kelemen's visibility
fn clearcoat_lobe() -> ShaderFn {
  let d = sym("d")
  let coat_f = sym("coatF")
  let h_dot_v = sym("hDotV")
  shader_fn(
    "clearcoatLobe",
    [("d", F32), ("coatF", Vec3), ("hDotV", F32)],
    Vec3,
    [ret(d * coat_f / max(num(4.0) * h_dot_v * h_dot_v, num(0.001)))],
  )
}

///|
// the sRGB transfer function's decode: the exact two-part curve
fn srgb_to_linear() -> ShaderFn {
  let c = sym("c")
  shader_fn("srgbToLinear", [("c", Vec3)], Vec3, [
    ret(
      lerp(
        c / num(12.92),
        pow((c + num(0.055)) / num(1.055), spread(Vec3, num(2.4))),
        step(spread(Vec3, num(0.04045)), c),
      ),
    ),
  ])
}

///|
// a vertex colour on its way to light: decoded where the scene's colours are sRGB
fn vertex_light() -> ShaderFn {
  let c = sym("c")
  shader_fn("vertexLight", [("c", Vec3)], Vec3, [
    ret(
      choose(
        greater(uniform("uSrgb", "srgb"), num(0.5)),
        c,
        call("srgbToLinear", [min(c, spread(Vec3, num(1.0)))]),
      ),
    ),
  ])
}

///|
// the tone curve: Narkowicz's fit of the ACES filmic curve, clamped to the frame
fn aces_film() -> ShaderFn {
  let x = sym("x")
  let a = sym("a")
  let b = sym("b")
  let c = sym("c")
  let d = sym("d")
  let e = sym("e")
  let lobe = x * (a * x + b)
  shader_fn("acesFilm", [("x", Vec3)], Vec3, [
    let_("a", F32, num(2.51)),
    let_("b", F32, num(0.03)),
    let_("c", F32, num(2.43)),
    let_("d", F32, num(0.59)),
    let_("e", F32, num(0.14)),
    ret(
      clamp(lobe / (lobe + c * (e * x + d) + num(0.0001)), num(0.0), num(1.0)),
    ),
  ])
}

///|
// the sRGB transfer function's encode: the linear frame to what a screen shows
fn to_srgb() -> ShaderFn {
  let value = sym("value")
  let low = sym("low")
  let high = sym("high")
  shader_fn("toSrgb", [("value", Vec3)], Vec3, [
    let_("low", Vec3, value * num(12.92)),
    let_(
      "high",
      Vec3,
      num(1.055) *
      pow(max(value, spread(Vec3, num(0.0))), spread(Vec3, num(1.0) / num(2.4))) -
      num(0.055),
    ),
    ret(choose(less_equal(value, spread(Vec3, num(0.0031308))), high, low)),
  ])
}
