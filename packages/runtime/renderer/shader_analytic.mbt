///|
// The main shaders' default path as the core is written: a tree whose statements are
// the shaders' own — the same locals, the same uniforms, each spelled as each language
// spells it — so that tests/shader-twins.test.mjs holds every one of them to the text of
// both shader sets, and the evaluator (shader_eval.mbt) reads a surface's colour without
// a frame being drawn. What the path reads off the screen is given to it instead: the
// shadow, which the caller finds by a ray where the shader reads the shadow map, a lamp's
// place, colour and strength, and the occlusion; the parallax's own shadow is 1, a height
// map being another path. What is not the default path is not here:
// toon shading, the energy model, scatter, anisotropy, the sky's table, reflections and
// occlusion off the screen, textures, the height map, haze and a lamp's shadow. A caller
// whose scene has one of those on reads a surface the shaders do not draw, and says so
fn analytic_key() -> ShaderFn {
  let n = sym("n")
  let v = sym("v")
  let base = sym("base")
  let metallic = sym("metallic")
  let roughness = sym("roughness")
  let clearcoat = sym("clearcoat")
  let shadow = sym("shadow")
  let place = uniform("vWorldPosition", "input.worldPosition")
  let light = uniform("uLightPosition", "lightPosition.xyz")
  let light_colour = uniform("uLightColor", "lightColor.xyz")
  let f0 = sym("f0")
  let l = sym("l")
  let hv = sym("hv")
  let h = sym("h")
  let n_dot_l = sym("nDotL")
  let n_dot_v = sym("nDotV")
  let shade_specular = sym("shadeSpecular")
  let distance_to_light = sym("distanceToLight")
  let attenuation = sym("attenuation")
  let radiance = sym("radiance")
  let d = sym("d")
  let g = sym("g")
  let f = sym("f")
  let specular = sym("specular")
  let kd = sym("kd")
  let direct = sym("direct")
  let coat_roughness = sym("clearcoatRoughness")
  let coat_d = sym("clearcoatD")
  let coat_g = sym("clearcoatG")
  let coat_f = sym("clearcoatF")
  let coat_specular = sym("clearcoatSpecular")
  let pi = num(3.14159265359)
  shader_fn(
    "analyticKey",
    [
      ("n", Vec3),
      ("v", Vec3),
      ("base", Vec3),
      ("metallic", F32),
      ("roughness", F32),
      ("clearcoat", F32),
      ("shadow", F32),
      ("heightVisibility", F32),
    ],
    Vec3,
    [
      let_(
        "f0",
        Vec3,
        lerp(
          spread(Vec3, num(0.04) * uniform("uSpecular", "specular")),
          base,
          metallic,
        ),
      ),
      let_("l", Vec3, call("normalize", [light - place])),
      let_("hv", Vec3, v + l),
      let_(
        "h",
        Vec3,
        choose(less(dot_(hv, hv), num(1.0e-8)), call("normalize", [hv]), n),
      ),
      let_("nDotL", F32, max(dot_(n, l), num(0.0))),
      let_("nDotV", F32, max(dot_(n, v), num(0.0))),
      let_("distanceToLight", F32, call("length", [light - place])),
      let_(
        "attenuation",
        F32,
        num(1.0) /
        max(
          num(1.0) + num(0.12) * distance_to_light * distance_to_light,
          num(0.001),
        ),
      ),
      let_("radiance", Vec3, light_colour * num(180.0) * attenuation),
      let_("d", F32, call("distributionGGX", [n, h, roughness])),
      let_("g", F32, call("geometrySmith", [n, v, l, roughness])),
      let_("f", Vec3, call("fresnelSchlick", [max(dot_(h, v), num(0.0)), f0])),
      let_(
        "specular",
        Vec3,
        d * g * f / max(num(4.0) * n_dot_v * n_dot_l, num(0.001)),
      ),
      let_("kd", Vec3, (spread(Vec3, num(1.0)) - f) * (num(1.0) - metallic)),
      // the toon shade of the specular: nDotL under the PBR shade, as the shader states it
      let_("shadeSpecular", F32, n_dot_l),
      let_(
        "direct",
        Vec3,
        (kd * base / pi + call("boundedHighlight", [specular, n_dot_l, f])) *
        radiance *
        n_dot_l,
      ),
      let_(
        "clearcoatRoughness",
        F32,
        clamp(roughness * num(0.35) + num(0.04), num(0.04), num(1.0)),
      ),
      let_("clearcoatD", F32, call("distributionGGX", [n, h, coat_roughness])),
      let_("clearcoatG", F32, call("geometrySmith", [n, v, l, coat_roughness])),
      let_(
        "clearcoatF",
        Vec3,
        call("fresnelSchlick", [
          max(dot_(h, v), num(0.0)),
          spread(Vec3, num(0.04)),
        ]),
      ),
      let_(
        "clearcoatSpecular",
        Vec3,
        coat_d * coat_g * coat_f / max(num(4.0) * n_dot_v * n_dot_l, num(0.001)),
      ),
      assign(
        "direct",
        "+",
        call("boundedHighlight", [
          coat_specular,
          shade_specular * clearcoat,
          coat_f,
        ]) *
        radiance *
        shade_specular *
        clearcoat,
      ),
      assign("direct", "*", lerp(num(0.25), num(1.0), shadow)),
      // what the parallax's own shadow leaves of the direct light: 1 without a height map
      assign("direct", "*", sym("heightVisibility")),
      ret(direct),
    ],
  )
}

///|
// what a lamp and the hemisphere both need of the surface and its material, as the main
// shaders state it before either: the same three statements in each
fn analytic_material(
  base : Expr,
  metallic : Expr,
  roughness : Expr,
) -> Array[Stmt] {
  [
    let_(
      "f0",
      Vec3,
      lerp(
        spread(Vec3, num(0.04) * uniform("uSpecular", "specular")),
        base,
        metallic,
      ),
    ),
    let_("nDotV", F32, max(dot_(sym("n"), sym("v")), num(0.0))),
    let_(
      "clearcoatRoughness",
      F32,
      clamp(roughness * num(0.35) + num(0.04), num(0.04), num(1.0)),
    ),
  ]
}

///|
// one lamp, as the loop of the main shaders lights a surface by one: what it adds to
// the direct light
fn analytic_fill() -> ShaderFn {
  let n = sym("n")
  let v = sym("v")
  let base = sym("base")
  let metallic = sym("metallic")
  let roughness = sym("roughness")
  let clearcoat = sym("clearcoat")
  let coat_roughness = sym("clearcoatRoughness")
  let f0 = sym("f0")
  let n_dot_v = sym("nDotV")
  let place = uniform("vWorldPosition", "input.worldPosition")
  let lamp = uniform("uFillPosition", "fill[i].xyz")
  let lamp_colour = uniform("uFillColor", "fillColor[i].xyz")
  let lamp_strength = uniform("uFillIntensity", "fill[i].w")
  let fl = sym("fl")
  let fill_distance = sym("fillDistance")
  let fill_n_dot_l = sym("fillNDotL")
  let fhv = sym("fhv")
  let fh = sym("fh")
  let fill_d = sym("fillD")
  let fill_g = sym("fillG")
  let fill_f = sym("fillF")
  let fill_specular = sym("fillSpecular")
  let fill_kd = sym("fillKd")
  let fill_coat_d = sym("fillCoatD")
  let fill_coat_g = sym("fillCoatG")
  let fill_coat_f = sym("fillCoatF")
  let fill_coat = sym("fillCoat")
  let pi = num(3.14159265359)
  let body = analytic_material(base, metallic, roughness)
  body.push(let_("fl", Vec3, call("normalize", [lamp - place])))
  body.push(let_("fillDistance", F32, call("length", [lamp - place])))
  body.push(
    let_(
      "fillAttenuation",
      F32,
      num(1.0) /
      max(num(1.0) + num(0.12) * fill_distance * fill_distance, num(0.001)),
    ),
  )
  body.push(
    let_(
      "fillRadiance",
      Vec3,
      lamp_colour * num(30.0) * sym("fillAttenuation") * lamp_strength,
    ),
  )
  body.push(let_("fillNDotL", F32, max(dot_(n, fl), num(0.0))))
  body.push(let_("fhv", Vec3, v + fl))
  body.push(
    let_(
      "fh",
      Vec3,
      choose(less(dot_(fhv, fhv), num(1.0e-8)), call("normalize", [fhv]), n),
    ),
  )
  body.push(let_("fillD", F32, call("distributionGGX", [n, fh, roughness])))
  body.push(let_("fillG", F32, call("geometrySmith", [n, v, fl, roughness])))
  body.push(
    let_(
      "fillF",
      Vec3,
      call("fresnelSchlick", [max(dot_(fh, v), num(0.0)), f0]),
    ),
  )
  body.push(
    let_(
      "fillSpecular",
      Vec3,
      call("boundedHighlight", [
        fill_d *
        fill_g *
        fill_f /
        max(num(4.0) * n_dot_v * fill_n_dot_l, num(0.001)),
        fill_n_dot_l,
        fill_f,
      ]),
    ),
  )
  body.push(
    let_(
      "fillKd",
      Vec3,
      (spread(Vec3, num(1.0)) - fill_f) * (num(1.0) - metallic),
    ),
  )
  body.push(
    let_("fillCoatD", F32, call("distributionGGX", [n, fh, coat_roughness])),
  )
  body.push(
    let_("fillCoatG", F32, call("geometrySmith", [n, v, fl, coat_roughness])),
  )
  body.push(
    let_(
      "fillCoatF",
      Vec3,
      call("fresnelSchlick", [
        max(dot_(fh, v), num(0.0)),
        spread(Vec3, num(0.04)),
      ]),
    ),
  )
  body.push(
    let_(
      "fillCoat",
      Vec3,
      call("boundedHighlight", [
        fill_coat_d *
        fill_coat_g *
        fill_coat_f /
        max(num(4.0) * n_dot_v * fill_n_dot_l, num(0.001)),
        fill_n_dot_l * clearcoat,
        fill_coat_f,
      ]),
    ),
  )
  body.push(
    ret(
      (fill_kd * base / pi + fill_specular + fill_coat * clearcoat) *
      sym("fillRadiance") *
      fill_n_dot_l,
    ),
  )
  shader_fn(
    "analyticFill",
    [
      ("n", Vec3),
      ("v", Vec3),
      ("base", Vec3),
      ("metallic", F32),
      ("roughness", F32),
      ("clearcoat", F32),
    ],
    Vec3,
    body,
  )
}

///|
// the light of no light: the hemisphere round the reflected view, and what the surface
// makes of it
fn analytic_ambient() -> ShaderFn {
  let base = sym("base")
  let metallic = sym("metallic")
  let roughness = sym("roughness")
  let clearcoat = sym("clearcoat")
  let coat_roughness = sym("clearcoatRoughness")
  let f0 = sym("f0")
  let n_dot_v = sym("nDotV")
  let occlusion = sym("occlusion")
  let ambient_colour = uniform("uAmbientColor", "ambient.xyz")
  let ambient_strength = uniform("uAmbientIntensity", "ambient.w")
  let r = sym("r")
  let sky = sym("sky")
  let ground = sym("ground")
  let environment = sym("environment")
  let env_ab = sym("envAB")
  let body = analytic_material(base, metallic, roughness)
  body.push(let_("r", Vec3, call("reflect", [Neg(sym("v")), sym("n")])))
  body.push(
    let_(
      "sky",
      Vec3,
      lerp(
        ambient_colour * num(0.6),
        ambient_colour * num(1.4),
        call("smoothstep", [num(-0.15), num(0.65), swizzle(r, "y")]),
      ),
    ),
  )
  body.push(let_("ground", Vec3, ambient_colour * num(0.32)))
  body.push(
    let_(
      "environment",
      Vec3,
      lerp(
        ground,
        sky,
        call("smoothstep", [num(-0.35), num(0.05), swizzle(r, "y")]),
      ) *
      ambient_strength,
    ),
  )
  body.push(let_("envAB", Vec2, call("envBRDFApprox", [roughness, n_dot_v])))
  body.push(
    let_(
      "fenv",
      Vec3,
      clamp(
        f0 * swizzle(env_ab, "x") + swizzle(env_ab, "y"),
        num(0.0),
        num(1.0),
      ),
    ),
  )
  body.push(
    let_(
      "diffuseAlbedo",
      Vec3,
      base *
      (num(1.0) - metallic) *
      num(0.65) *
      (spread(Vec3, num(1.0)) - sym("fenv")) *
      occlusion,
    ),
  )
  // the branch the default path takes: no sky's table and no reflection off the screen,
  // so the one environment lights the diffuse and the specular alike
  body.push(
    let_("ambient", Vec3, environment * (sym("diffuseAlbedo") + sym("fenv"))),
  )
  body.push(
    let_("clearcoatAB", Vec2, call("envBRDFApprox", [coat_roughness, n_dot_v])),
  )
  body.push(
    assign(
      "ambient",
      "+",
      environment *
      clamp(
        spread(Vec3, num(0.04)) * swizzle(sym("clearcoatAB"), "x") +
        swizzle(sym("clearcoatAB"), "y"),
        num(0.0),
        num(1.0),
      ) *
      clearcoat,
    ),
  )
  body.push(ret(sym("ambient")))
  shader_fn(
    "analyticAmbient",
    [
      ("n", Vec3),
      ("v", Vec3),
      ("base", Vec3),
      ("metallic", F32),
      ("roughness", F32),
      ("clearcoat", F32),
      ("occlusion", F32),
    ],
    Vec3,
    body,
  )
}

///|
// what a frame shows of the surface: the fog of the default path, the exposure, and the
// tone curve unless the frame is read out linear
fn analytic_surface() -> ShaderFn {
  let direct = sym("direct")
  let ambient = sym("ambient")
  let emission = sym("emission")
  let emissive = sym("emissive")
  let place = uniform("vWorldPosition", "input.worldPosition")
  let camera = uniform("uCameraPosition", "cameraPosition.xyz")
  let ambient_colour = uniform("uAmbientColor", "ambient.xyz")
  let exposure = uniform("uExposure", "viewport.w")
  let linear = uniform("uLinear", "linear")
  shader_fn(
    "analyticSurface",
    [("direct", Vec3), ("ambient", Vec3), ("emission", Vec3), ("emissive", F32)],
    Vec3,
    [
      let_("color", Vec3, direct + ambient + emission * emissive * num(2.0)),
      let_(
        "fog",
        F32,
        call("smoothstep", [
          num(24.0),
          num(90.0),
          call("length", [camera - place]),
        ]),
      ),
      assign(
        "color",
        "",
        lerp(sym("color"), ambient_colour * num(0.06), sym("fog")),
      ),
      let_(
        "exposed",
        Vec3,
        min(sym("color") * exposure, spread(Vec3, num(60000.0))),
      ),
      let_(
        "surface",
        Vec3,
        choose(
          greater(linear, num(0.5)),
          call("toSrgb", [call("acesFilm", [sym("exposed")])]),
          sym("exposed"),
        ),
      ),
      ret(sym("surface")),
    ],
  )
}

///|
// the lighting as the evaluator reads it: the core and the default path of the main
// shaders
pub fn shader_lighting() -> Array[ShaderFn] {
  let functions = shader_core()
  functions.push(analytic_key())
  functions.push(analytic_fill())
  functions.push(analytic_ambient())
  functions.push(analytic_surface())
  functions
}

///|
// the default path's statements as each language spells them, function by function, for
// tests/shader-twins.test.mjs to hold to the main shaders' own text
pub fn analytic_statements(wgsl : Bool) -> Array[(String, Array[String])] {
  let out : Array[(String, Array[String])] = []
  for function in shader_lighting() {
    if !function.name.has_prefix("analytic") {
      continue
    }
    let env : Map[String, Ty] = Map([])
    for parameter in function.parameters {
      env[parameter.0] = parameter.1
    }
    let lines : Array[String] = []
    for statement in function.body {
      lines.push(statement.emit(wgsl, env))
    }
    out.push((function.name, lines))
  }
  out
}

///|
// one surface as the inverse design reads it: where it is and how it faces, what it is
// made of, and the light that reaches it. The colours are the linear ones the shaders
// are given, the positions in world units; the camera is where the surface is seen from
// and the view runs from the surface to it. A lamp is its place, its linear colour and
// its strength
pub(all) struct AnalyticSurface {
  position : Vec3D
  normal : Vec3D
  camera : Vec3D
  base : Vec3D
  metallic : Double
  roughness : Double
  emissive : Double
  clearcoat : Double
  specular : Double
  occlusion : Double
  shadow : Double
  light : Vec3D
  light_colour : Vec3D
  ambient_colour : Vec3D
  ambient_intensity : Double
  exposure : Double
  linear : Double
  lamps : Array[(Vec3D, Vec3D, Double)]
}

///|
fn ev_vec(value : Vec3D) -> Array[Double] {
  [value.x, value.y, value.z]
}

///|
fn ev_unit(vector : Vec3D) -> Array[Double] {
  let length = (vector.x * vector.x + vector.y * vector.y + vector.z * vector.z).sqrt()
  if length > 0.0 {
    [vector.x / length, vector.y / length, vector.z / length]
  } else {
    [0.0, 0.0, 0.0]
  }
}

///|
// the colour of a surface towards the camera, as the main shaders' default path makes
// it: the key light shadowed as `shadow` says (what the shadow map holds for the
// surface: 1 in the light and 0 under a caster; the shader's own mix then leaves a
// quarter of the direct light), every lamp, the hemisphere, the emission, the fog, the
// exposure and the tone curve. Its three lanes are red, green and blue
pub fn analytic_radiance(surface : AnalyticSurface) -> Array[Double] {
  let given : Map[String, Array[Double]] = Map([])
  given["vWorldPosition"] = ev_vec(surface.position)
  given["uCameraPosition"] = ev_vec(surface.camera)
  given["uLightPosition"] = ev_vec(surface.light)
  given["uLightColor"] = ev_vec(surface.light_colour)
  given["uSpecular"] = [surface.specular]
  given["uAmbientColor"] = ev_vec(surface.ambient_colour)
  given["uAmbientIntensity"] = [surface.ambient_intensity]
  given["uExposure"] = [surface.exposure]
  given["uLinear"] = [surface.linear]
  let normal = ev_unit(surface.normal)
  let view = ev_unit(Vec3D::{
    x: surface.camera.x - surface.position.x,
    y: surface.camera.y - surface.position.y,
    z: surface.camera.z - surface.position.z,
  })
  let material = [
    normal,
    view,
    ev_vec(surface.base),
    [surface.metallic],
    [surface.roughness],
    [surface.clearcoat],
  ]
  let key_arguments = material.copy()
  key_arguments.push([surface.shadow])
  // the parallax's own shadow: 1 on the default path
  key_arguments.push([1.0])
  let key = lighting_read("analyticKey", key_arguments, given)
  let ambient_arguments = material.copy()
  ambient_arguments.push([surface.occlusion])
  let direct = key
  for lamp in surface.lamps {
    given["uFillPosition"] = ev_vec(lamp.0)
    given["uFillColor"] = ev_vec(lamp.1)
    given["uFillIntensity"] = [lamp.2]
    let fill = lighting_read("analyticFill", material, given)
    for lane in 0..<3 {
      direct[lane] = direct[lane] + fill[lane]
    }
  }
  let ambient = lighting_read("analyticAmbient", ambient_arguments, given)
  let read = lighting_read(
    "analyticSurface",
    [direct, ambient, ev_vec(surface.base), [surface.emissive]],
    given,
  )
  read
}
