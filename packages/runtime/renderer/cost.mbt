///|
// The cost model: what a frame asks of the two resources, read off the plan and the tier in
// the units the calibration scenes measure (scripts/check/cost_scenes.mjs, run by
// `gpu.mjs cost --calibrate`). A pass's metering is declared once, here, in the terms it is
// given; what a term costs is a coefficient measured once on one real GPU and frozen in
// cost_coefficient_values. The model reads a frame drawn whole: a page's temporal history is
// not in it.

///|
const COST_MODEL_VERSION : Int32 = 2

///|
const COST_WEBGL2 : Int32 = 1

///|
const COST_WEBGPU : Int32 = 2

///|
const COST_BOTH : Int32 = 3

///|
// the depth maps, in megapixels: the key light's, a lamp's and a field's
const COST_KEY_SHADOW_MEGAPIXELS : Float = 1.048576

///|
const COST_LAMP_SHADOW_MEGAPIXELS : Float = 0.262144

///|
const COST_FIELD_SHADOW_MEGAPIXELS : Float = 0.065536

///|
// a half-resolution target's share of the frame's pixels
const COST_HALF : Float = 0.25

///|
// an emitter's field marches the whole frame this many times
const COST_EMITTER_STEPS : Float = 48.0

///|
// below this frequency a noise field is read as weather: the calibration's field is 0.5 and
// the chapters' clouds and fogs 0.06 to 0.22
const COST_VOLUME_SMOOTH : Float = 0.25

///|
// the march skips an empty sample by at most a quarter of the noise's period (0.25 over six
// times the frequency, in world units) against steps of the crossing over their count
const COST_VOLUME_SKIP : Float = 24.0

///|
// every unit, in the order the statement prints them: megapixels of a target unless it
// counts maps, faces, fields or draws, thousands of triangles or of particles
let cost_unit_names : Array[String] = [
  "shadowMaps", "shadowScreens", "shadowDraws", "lampShadowMaps", "lampShadowScreens",
  "lampShadowDraws", "fieldShadows", "depthScreens", "depthDraws", "ao", "probeFaces",
  "sky", "stars", "structure", "shaded", "shadedSoft", "shadedLamp", "shadedLampShadow",
  "shadedTextured", "shadedNormal", "shadedParallax", "shadedParallaxOcclusion",
  "shadedEmissiveMap", "shadedClearcoat", "shadedMetal", "shadedAnisotropic", "shadedToon",
  "shadedCutout", "shadedEnergy", "shadedSrgb", "haze", "rejected", "overwritten",
  "vertices", "vertexFrame", "edge", "shapeTriangles", "opaqueDraws", "particles",
  "particleTriangles", "resolve", "backDepth", "overlay", "overlayDraws", "ssrParams",
  "ssrTrace", "ssrDenoise", "ssrReplace", "ssrThrough", "composite", "alphaScreens",
  "alphaDraws", "volumeFrame", "volumeSide", "volumePixels", "volumeSteps", "volumeEmpty",
  "volumeSmooth", "volumeStepsTail", "volumeLight", "volumeOctaves", "volumeFields",
  "emitterPixels", "emitterSteps", "emitterLight", "sceneTable", "lensDepth", "dof",
  "bloom", "present", "postAA", "grade",
]

///|
// the units of the classes a shaded megapixel is counted under, in the order of the class
// constants in cost_cover.mbt
let cost_class_units : Array[String] = [
  "shadedTextured", "shadedNormal", "shadedParallax", "shadedEmissiveMap", "shadedClearcoat",
  "shadedMetal", "shadedAnisotropic", "shadedToon",
]

///|
priv struct CostTerm {
  unit : String
  backends : Int32
}

///|
priv struct CostPass {
  name : String
  terms : Array[CostTerm]
}

///|
priv struct CostUnits {
  values : FixedArray[Float]
}

///|
fn CostUnits::new() -> CostUnits {
  CostUnits::{ values: FixedArray::make(cost_unit_names.length(), 0.0F), }
}

///|
fn cost_unit_index(name : String) -> Int32 {
  for index in 0..<cost_unit_names.length() {
    if cost_unit_names[index] == name {
      return index
    }
  }
  -1
}

///|
fn CostUnits::add(self : CostUnits, name : String, value : Float) -> Unit raise {
  let index = cost_unit_index(name)
  if index < 0 {
    raise bridge_error("Cost model: no unit named \{name}")
  }
  self.values[index] += value
}

///|
fn CostUnits::get(self : CostUnits, name : String) -> Float raise {
  let index = cost_unit_index(name)
  if index < 0 {
    raise bridge_error("Cost model: no unit named \{name}")
  }
  self.values[index]
}

///|
// the terms each pass is given. A term reads its unit for the backends it names; a pass
// runs on a backend when one of its units is above zero there
fn cost_passes() -> Array[CostPass] {
  let term = fn(unit : String, backends : Int32) -> CostTerm {
    CostTerm::{ unit, backends, }
  }
  let both = COST_BOTH
  let gl = COST_WEBGL2
  let gpu = COST_WEBGPU
  [
    CostPass::{
      name: "shadow",
      terms: [
        term("shadowMaps", both),
        term("shadowScreens", both),
        term("shadowDraws", both),
      ],
    },
    CostPass::{
      name: "lampShadow",
      terms: [
        term("lampShadowMaps", both),
        term("lampShadowScreens", both),
        term("lampShadowDraws", both),
      ],
    },
    CostPass::{ name: "fieldShadow", terms: [term("fieldShadows", both)], },
    CostPass::{
      name: "depth",
      terms: [term("depthScreens", both), term("depthDraws", both)],
    },
    CostPass::{ name: "ao", terms: [term("ao", both)], },
    CostPass::{ name: "probe", terms: [term("probeFaces", both)], },
    CostPass::{ name: "sky", terms: [term("sky", gl), term("stars", gl)], },
    CostPass::{
      name: "opaque",
      terms: [
        term("shaded", both),
        term("shadedSoft", both),
        term("shadedLamp", both),
        term("shadedLampShadow", both),
        term("shadedTextured", both),
        term("shadedNormal", both),
        term("shadedParallax", both),
        term("shadedParallaxOcclusion", both),
        term("shadedEmissiveMap", both),
        term("shadedClearcoat", both),
        term("shadedMetal", both),
        term("shadedAnisotropic", both),
        term("shadedToon", both),
        term("shadedCutout", both),
        term("shadedEnergy", both),
        term("shadedSrgb", both),
        term("haze", both),
        term("rejected", both),
        term("overwritten", both),
        term("vertices", both),
        term("vertexFrame", both),
        term("edge", both),
        term("shapeTriangles", both),
        term("particleTriangles", both),
        term("opaqueDraws", both),
        term("particles", both),
        term("sky", gpu),
        term("stars", gpu),
        term("structure", gpu),
      ],
    },
    CostPass::{ name: "structure", terms: [term("structure", gl)], },
    CostPass::{ name: "resolve", terms: [term("resolve", gl)], },
    CostPass::{ name: "backDepth", terms: [term("backDepth", both)], },
    CostPass::{
      name: "overlay",
      terms: [term("overlay", gpu), term("overlayDraws", gpu)],
    },
    CostPass::{ name: "ssrParams", terms: [term("ssrParams", both)], },
    CostPass::{ name: "ssrTrace", terms: [term("ssrTrace", both)], },
    CostPass::{ name: "ssrDenoise", terms: [term("ssrDenoise", both)], },
    CostPass::{ name: "ssrReplace", terms: [term("ssrReplace", both)], },
    CostPass::{
      name: "composite",
      terms: [
        term("composite", gpu),
        term("alphaScreens", gpu),
        term("alphaDraws", gpu),
      ],
    },
    CostPass::{
      name: "volume",
      terms: [
        term("volumeFrame", both),
        term("volumeSide", both),
        term("volumePixels", both),
        term("volumeSteps", both),
        term("volumeEmpty", both),
        term("volumeSmooth", both),
        term("volumeStepsTail", both),
        term("volumeLight", both),
        term("volumeOctaves", both),
        term("volumeFields", both),
        term("emitterPixels", both),
        term("emitterSteps", both),
        term("emitterLight", both),
      ],
    },
    CostPass::{ name: "sceneTable", terms: [term("sceneTable", gl)], },
    CostPass::{
      name: "transparent",
      terms: [term("alphaScreens", gl), term("alphaDraws", gl)],
    },
    CostPass::{ name: "ssrThrough", terms: [term("ssrThrough", both)], },
    CostPass::{ name: "lensDepth", terms: [term("lensDepth", both)], },
    CostPass::{ name: "dof", terms: [term("dof", both)], },
    CostPass::{ name: "bloom", terms: [term("bloom", both)], },
    CostPass::{
      name: "present",
      terms: [term("present", both), term("grade", both)],
    },
    CostPass::{ name: "postAA", terms: [term("postAA", gl)], },
  ]
}

///|
// a lever of the tier: a number, or a flag read as one or none
fn cost_lever(tier : JsValue, name : String, fallback : Float) -> Float {
  let value = js_get(tier, name)
  if js_is_undefined(value) || js_is_null(value) {
    return fallback
  }
  if js_is_number(value) {
    let number : Float = from_js(value)
    number
  } else if js_is_bool(value) {
    let flag : Bool = from_js(value)
    if flag {
      1.0F
    } else {
      0.0F
    }
  } else {
    fallback
  }
}

///|
// What one unit costs on the GPU the calibration ran on (the machine's own, under GL and
// under Vulkan), in milliseconds: a pass's own cost by its name, a term's by its pass and
// its unit. Every value is what `gpu.mjs cost --calibrate` measured and `cost --fit` solved
let cost_coefficient_values : Array[(String, Float, Float)] = [
  ("shadow", 0.00000F, 0.08776F),
  ("shadow.shadowMaps", 0.00000F, 0.08911F),
  ("shadow.shadowScreens", 0.12296F, 0.00000F),
  ("shadow.shadowDraws", 0.00710F, 0.02460F),
  ("lampShadow", 0.02819F, 0.00000F),
  ("lampShadow.lampShadowMaps", 0.03584F, 0.01834F),
  ("lampShadow.lampShadowScreens", 0.03585F, 0.01836F),
  ("lampShadow.lampShadowDraws", 0.00470F, 0.00000F),
  ("fieldShadow", 0.00000F, 0.00000F),
  ("fieldShadow.fieldShadows", 0.00000F, 0.00000F),
  ("depth", 0.00000F, 0.00000F),
  ("depth.depthScreens", 0.03153F, 0.00000F),
  ("depth.depthDraws", 0.00000F, 0.00000F),
  ("ao", 0.00000F, 0.00000F),
  ("ao.ao", 3.97535F, 4.52707F),
  ("probe", 0.24211F, 0.21185F),
  ("probe.probeFaces", 0.00000F, 0.00000F),
  ("sky", 0.02324F, 0.03368F),
  ("sky.sky", 0.70786F, 1.02584F),
  ("sky.stars", 5.49298F, 7.96049F),
  ("opaque", 0.00000F, 0.08776F),
  ("opaque.shaded", 3.27680F, 4.71385F),
  ("opaque.shadedSoft", 3.94252F, 5.14177F),
  ("opaque.shadedLamp", 0.61301F, 1.04087F),
  ("opaque.shadedLampShadow", 0.56578F, 0.71933F),
  ("opaque.shadedTextured", 0.47764F, 1.91855F),
  ("opaque.shadedNormal", 0.00000F, 0.32773F),
  ("opaque.shadedParallax", 1.26333F, 1.04612F),
  ("opaque.shadedParallaxOcclusion", 2.28363F, 2.80439F),
  ("opaque.shadedEmissiveMap", 0.20875F, 0.41789F),
  ("opaque.shadedClearcoat", 0.00000F, 0.36855F),
  ("opaque.shadedMetal", 0.00000F, 0.29302F),
  ("opaque.shadedAnisotropic", 0.37820F, 0.71176F),
  ("opaque.shadedToon", 2.33662F, 3.94409F),
  ("opaque.shadedCutout", 1.10833F, 1.31174F),
  ("opaque.shadedEnergy", 0.55341F, 0.77082F),
  ("opaque.shadedSrgb", 0.34590F, 0.00000F),
  ("opaque.haze", 0.26283F, 0.54823F),
  ("opaque.rejected", 0.00000F, 0.00000F),
  ("opaque.overwritten", 0.00000F, 0.00000F),
  ("opaque.vertices", 0.02309F, 0.02419F),
  ("opaque.vertexFrame", 0.01902F, 0.02705F),
  ("opaque.edge", 0.02002F, 0.02374F),
  ("opaque.shapeTriangles", 0.02353F, 0.03094F),
  ("opaque.particleTriangles", 0.01096F, 0.01373F),
  ("opaque.opaqueDraws", 0.00000F, 0.00000F),
  ("opaque.particles", 0.74754F, 0.70918F),
  ("opaque.sky", 0.00000F, 0.94814F),
  ("opaque.stars", 0.00000F, 5.96856F),
  ("opaque.structure", 0.00000F, 8.20772F),
  ("structure", 0.21704F, 0.31453F),
  ("structure.structure", 15.77846F, 22.86630F),
  ("resolve", 0.00000F, 0.00000F),
  ("resolve.resolve", 0.34576F, 0.50108F),
  ("backDepth", 0.00000F, 0.00000F),
  ("backDepth.backDepth", 7.91834F, 4.08623F),
  ("overlay", 0.00000F, 0.00000F),
  ("overlay.overlay", 0.00000F, 0.00000F),
  ("overlay.overlayDraws", 0.00000F, 0.00000F),
  ("ssrParams", 0.04240F, 0.00000F),
  ("ssrParams.ssrParams", 1.04195F, 0.00000F),
  ("ssrTrace", 0.06551F, 0.00000F),
  ("ssrTrace.ssrTrace", 6.05489F, 1.80100F),
  ("ssrDenoise", 0.11776F, 0.00000F),
  ("ssrDenoise.ssrDenoise", 2.72332F, 0.00000F),
  ("ssrReplace", 0.00000F, 0.00000F),
  ("ssrReplace.ssrReplace", 1.21019F, 0.00000F),
  ("composite", 0.00000F, 0.00000F),
  ("composite.composite", 0.00000F, 2.58520F),
  ("composite.alphaScreens", 0.00000F, 4.31257F),
  ("composite.alphaDraws", 0.00000F, 0.00000F),
  ("volume", 0.00000F, 0.00000F),
  ("volume.volumeFrame", 0.46011F, 0.00000F),
  ("volume.volumeSide", 0.16235F, 0.12436F),
  ("volume.volumePixels", 1.73770F, 2.38931F),
  ("volume.volumeSteps", 1.27931F, 1.29429F),
  ("volume.volumeEmpty", 0.89268F, 0.70091F),
  ("volume.volumeSmooth", 0.33014F, 0.18616F),
  ("volume.volumeStepsTail", 1.25257F, 1.26089F),
  ("volume.volumeLight", 10.41476F, 9.60666F),
  ("volume.volumeOctaves", 0.05045F, 0.04497F),
  ("volume.volumeFields", 0.00000F, 0.00000F),
  ("volume.emitterPixels", 10.24719F, 14.84538F),
  ("volume.emitterSteps", 0.21348F, 0.08754F),
  ("volume.emitterLight", 2.56180F, 3.69279F),
  ("sceneTable", 0.00000F, 0.00000F),
  ("sceneTable.sceneTable", 0.00000F, 0.00000F),
  ("transparent", 0.00000F, 0.00000F),
  ("transparent.alphaScreens", 3.74818F, 5.43189F),
  ("transparent.alphaDraws", 0.00000F, 0.00000F),
  ("ssrThrough", 0.00000F, 0.00000F),
  ("ssrThrough.ssrThrough", 0.00000F, 0.00000F),
  ("lensDepth", 0.03747F, 0.05360F),
  ("lensDepth.lensDepth", 0.45657F, 0.81147F),
  ("dof", 0.01286F, 0.01819F),
  ("dof.dof", 0.29661F, 0.58100F),
  ("bloom", 0.08097F, 0.09671F),
  ("bloom.bloom", 0.03691F, 0.29040F),
  ("present", 0.00000F, 0.08776F),
  ("present.present", 0.61829F, 1.12245F),
  ("present.grade", 0.14147F, 0.38576F),
  ("postAA", 0.01262F, 0.01829F),
  ("postAA.postAA", 0.51388F, 0.74473F),
]

///|
fn cost_coefficient(name : String, backend : Int32) -> Float {
  for (key, gl, gpu) in cost_coefficient_values {
    if key == name {
      return if backend == COST_WEBGL2 { gl } else { gpu }
    }
  }
  0.0F
}

///|
// the frozen table as the fit leaves it: rows of a name and its two costs
pub fn cost_coefficient_table() -> JsArray {
  let table = js_array_new()
  for (name, gl, gpu) in cost_coefficient_values {
    let row = js_array_new()
    js_array_push(row, to_js(name))
    js_array_push(row, to_js(gl))
    js_array_push(row, to_js(gpu))
    js_array_push(table, to_js(row))
  }
  table
}

///|
// the units of one backend's frame
fn cost_meter(facts : CostFacts, backend : Int32) -> CostUnits raise {
  let u = CostUnits::new()
  let frame = facts.megapixels
  let gl = backend == COST_WEBGL2
  let solid_groups = Float::from_int(facts.solid_groups)
  let alpha_groups = Float::from_int(facts.alpha_groups)
  let lamps = Float::from_int(facts.lamps)
  let shadow_lamps = Float::from_int(facts.shadow_lamps)
  let has_ao = facts.ao > 0.0001F
  let has_ssr = facts.ssr > 0.0001F && facts.glossy
  let reflect_overlay = has_ssr && facts.alpha_groups > 0
  let has_lens = facts.lens > 0.0001F
  let has_volume = facts.fields.length() > 0
  let lens_probe = facts.structure && facts.solid_groups > 0 && facts.hdr
  let probed = lens_probe || facts.indirect
  let offscreen = facts.alpha_groups > 0 ||
    has_ao ||
    facts.bloom > 0.0001F ||
    facts.grading ||
    has_ssr ||
    has_volume ||
    facts.sky > 0.0001F ||
    facts.stars > 0.0001F ||
    facts.structure ||
    has_lens ||
    facts.auto_exposure ||
    facts.antialias ||
    facts.indirect
  // the depth maps
  if facts.caster_groups > 0 {
    u.add("shadowMaps", COST_KEY_SHADOW_MEGAPIXELS)
    u.add("shadowScreens", facts.caster_screens)
    u.add("shadowDraws", Float::from_int(facts.caster_groups))
  }
  if facts.shadow_lamps > 0 {
    u.add("lampShadowMaps", COST_LAMP_SHADOW_MEGAPIXELS * shadow_lamps)
    // a lamp's map is a quarter of the key's a side and looks down from the lamp, so what
    // the casters cover in it is read as the same share of what they cover in the key's
    u.add(
      "lampShadowScreens",
      facts.caster_screens *
      (COST_LAMP_SHADOW_MEGAPIXELS / COST_KEY_SHADOW_MEGAPIXELS) *
      shadow_lamps,
    )
    u.add(
      "lampShadowDraws",
      Float::from_int(facts.caster_groups) * shadow_lamps,
    )
  }
  u.add(
    "fieldShadows",
    COST_FIELD_SHADOW_MEGAPIXELS * Float::from_int(facts.casting_fields),
  )
  // a depth pre-pass is drawn for its own sake (the occlusion, the reflection's depth), not
  // to refuse fragments: the hardware's depth test refuses what stands behind a nearer
  // surface before the main shader shades it, with or without one
  let pre_depth = if gl {
    has_ao || reflect_overlay
  } else {
    has_ao || has_ssr || facts.transmissive
  }
  // what the main shader shades: the cover the depth test leaves, read draw by draw against
  // what was drawn before it, so a surface shaded and then covered is paid for. The main
  // shader holds a discard, so its depth test runs after it and a pre-pass refuses nothing
  // more: eight walls behind one read the same as without it, by the occlusion alone
  let solid = facts.solid_screens
  let kept = cost_min(facts.seen_screens, solid)
  // a probe face is the whole opaque scene shaded again; a stride of one draws all six
  // whenever the scene changes, a longer one a face a frame at most
  let faces = if probed {
    if facts.probe_stride <= 1 {
      6.0F
    } else {
      1.0F
    }
  } else {
    0.0F
  }
  // what the probe's faces shade is read through their own six views (cost_cover.mbt)
  let probe = if probed { facts.probe_screens } else { 0.0F }
  let shaded = kept + probe
  // the shading model is the base a class adds to: a toon draw is not a lit draw plus toon,
  // it is a toon draw, and cheaper
  let toon = facts.class_seen[COST_TOON]
  u.add("shaded", cost_max(shaded - toon, 0.0F))
  if facts.soft > 0.0F {
    u.add("shadedSoft", shaded)
  }
  u.add("shadedLamp", shaded * lamps)
  if facts.shadow_lamps > 0 {
    u.add("shadedLampShadow", shaded * shadow_lamps)
  }
  // the probe's faces show the scene in much the shares the frame does
  let in_face = if kept > 0.0F { probe / kept } else { 0.0F }
  for class in 0..<COST_CLASSES {
    if facts.class_screens[class] > 0.0F {
      u.add(cost_class_units[class], facts.class_seen[class] * (1.0F + in_face))
    }
  }
  if facts.parallax_occlusion {
    u.add(
      "shadedParallaxOcclusion",
      facts.class_seen[COST_PARALLAX] * (1.0F + in_face),
    )
  }
  if facts.energy {
    u.add("shadedEnergy", shaded)
  }
  if facts.srgb {
    u.add("shadedSrgb", facts.class_seen[COST_TEXTURED] * (1.0F + in_face))
  }
  // a draw through a discard is shaded with the discard in the way, and is a class of its
  // own: counted with the textured, it made every colour map look as dear as it
  if facts.cutout_screens > 0.0F {
    u.add("shadedCutout", facts.cutout_seen * (1.0F + in_face))
  }
  if facts.haze > 0.0001F {
    u.add("haze", shaded)
  }
  u.add("rejected", solid - kept)
  // a draw that writes its depth over another's costs more than its pixels: what it costs
  // grows with the side of the region and not its area (a wall over the wall cost as much
  // again at half the frame size, and small cubes over the wall cost nothing of it)
  u.add("overwritten", (facts.overwritten_screens * 1000.0F).sqrt())
  // a mesh of many vertices is metered in vertex passes and a mesh of few in triangles, over
  // the frame's own pass, a shadow map's, the depth pre-pass's, the blending batch's and
  // WebGPU's overlay's, and not over the probe's faces: three hundred and forty orbs read the
  // same with six faces drawn as with one, and eight dense meshes six times as wide, filling
  // more of the faces, as the eight they were made of. Counted per pass, the lamp shadows'
  // triangles took the whole cost of their passes on themselves (a map's clearing and its
  // projection, which in the calibration's scenes only they and the triangles grew with)
  // and a chapter with three hundred thousand caster triangles read two hundred milliseconds
  // of them; counted as triangles whatever the mesh, a shape's read three times itself
  let mut vertices = facts.solid_vertices + facts.alpha_vertices
  let mut shape_triangles = facts.solid_shapes + facts.alpha_shapes
  if facts.caster_groups > 0 {
    vertices += facts.caster_vertices * (1.0F + shadow_lamps)
    shape_triangles += facts.caster_shapes * (1.0F + shadow_lamps)
  }
  if pre_depth {
    vertices += facts.solid_vertices
    shape_triangles += facts.solid_shapes
  }
  if !gl && (reflect_overlay || (facts.transmissive && facts.refraction)) {
    vertices += facts.alpha_vertices
    shape_triangles += facts.alpha_shapes
  }
  u.add("vertices", vertices)
  // and a vertex pass costs more in a larger frame: the calibration's planes read 16, 22 and
  // 38 nanoseconds a triangle at the half, the whole and the double size, its orbs of a
  // thousand and two hundred and eighty triangles 17 and 23 at the first two, where a
  // triangle's fragments are a hundredth of that; what in a larger frame makes them dearer
  // the calibration does not say
  u.add("vertexFrame", vertices * frame)
  // what a triangle spends along its edges, which grow with its perimeter and not its area
  u.add("edge", facts.edge)
  u.add("shapeTriangles", shape_triangles)
  // and a particle's instances' triangles in the same passes: the calibration's orbs of
  // eighty triangles and its cubes of twelve are both so many thousand instances, at
  // another price a triangle
  let mut particle_triangles = facts.particle_triangles
  if facts.caster_groups > 0 {
    particle_triangles += facts.particle_casters * (1.0F + shadow_lamps)
  }
  if pre_depth {
    particle_triangles += facts.particle_triangles
  }
  u.add("particleTriangles", particle_triangles)
  u.add("opaqueDraws", solid_groups * (1.0F + faces))
  u.add("probeFaces", faces)
  u.add("particles", facts.particles)
  if pre_depth {
    u.add("depthScreens", solid)
    u.add("depthDraws", solid_groups)
  }
  if has_ao {
    u.add("ao", frame)
  }
  // the passes that walk pixels
  let sky_hidden = gl && lens_probe
  if facts.sky > 0.0001F && !sky_hidden {
    u.add("sky", frame)
  }
  if facts.stars > 0.0001F && !sky_hidden {
    u.add("stars", frame)
  }
  if facts.structure {
    u.add("structure", frame)
  }
  if facts.indirect {
    u.add("sceneTable", 1.0F)
  }
  u.add("alphaScreens", facts.alpha_screens)
  u.add("alphaDraws", alpha_groups)
  if gl {
    let depth_resolved = facts.transmissive || has_ssr || has_volume
    let resolves = (if offscreen { 2.0F } else { 0.0F }) +
      (if depth_resolved { 1.0F } else { 0.0F })
    u.add("resolve", frame * resolves)
    if offscreen && facts.antialias {
      u.add("postAA", frame)
    }
    if facts.transmissive && facts.refraction {
      u.add("backDepth", frame)
    }
    if has_ssr && facts.refractive {
      u.add("ssrThrough", frame)
    }
  } else {
    if has_ssr || facts.transmissive {
      u.add("backDepth", frame)
    }
    if reflect_overlay || (facts.transmissive && facts.refraction) {
      u.add("overlay", frame)
      u.add("overlayDraws", solid_groups + alpha_groups)
    }
    if facts.alpha_groups > 0 || has_volume {
      u.add("composite", frame)
    }
  }
  if has_ssr {
    u.add("ssrParams", frame)
    u.add("ssrTrace", frame * COST_HALF)
    u.add("ssrReplace", frame)
    if facts.ssr_denoise {
      u.add("ssrDenoise", frame * COST_HALF)
    }
  }
  for
    (light_steps, octaves, _, noise, target, coverage, frequency, crossing) in facts.fields {
    // the volume is put over the frame at the frame's own size
    u.add("volumeFrame", frame)
    if noise {
      let steps = facts.volume_steps
      // and a small target is dearer a pixel than a large one: the march's cost grows with
      // the target's side as well as its area (the same field read 1.3 times as dear on the
      // full frame as on the half one)
      u.add("volumeSide", (target * 1000.0F).sqrt())
      u.add("volumePixels", target)
      // the march leaves the field early, so the steps the page's tiers never take (they
      // stop at sixty-four) cost less than the ones they do
      let tail = target * cost_max(steps - 64.0F, 0.0F)
      // it also skips what the recipe leaves empty, so a sample costs by what covers it;
      // and a weather's cloud, smooth over a quarter of the calibration field's frequency,
      // is skipped through so much more that it is a unit of its own
      let marched = target * cost_min(steps, 64.0F)
      if frequency < COST_VOLUME_SMOOTH {
        u.add("volumeSmooth", marched)
        u.add("volumeStepsTail", tail)
      } else {
        u.add("volumeSteps", marched * coverage)
        // an empty sample is skipped by at most a quarter of the noise's period, and a small
        // box's steps are short: it skips more of itself in one go, so its empty samples are
        // fewer than its dense ones for the same march
        let skipping = cost_min(
          1.0F,
          COST_VOLUME_SKIP * frequency * crossing / cost_max(steps, 1.0F),
        )
        u.add("volumeEmpty", marched * (1.0F - coverage) * skipping)
        u.add("volumeStepsTail", tail)
      }
      u.add("volumeLight", target * light_steps)
      u.add("volumeOctaves", target * steps * cost_max(octaves - 1.0F, 0.0F))
    } else {
      // an emitter's field is another march: particles splatted into a grid and read by
      // trilinear lookups, left as soon as the ray is out of the box, and far cheaper a step
      // than a noise field's; its units are its own, over the silhouette of its box on screen
      u.add("emitterPixels", target)
      u.add("emitterSteps", target * COST_EMITTER_STEPS)
      u.add("emitterLight", target * light_steps)
    }
    u.add("volumeFields", 1.0F)
  }
  if has_lens {
    u.add("lensDepth", frame)
    u.add("dof", frame)
  }
  if facts.bloom > 0.0001F {
    u.add("bloom", frame)
  }
  u.add("present", frame)
  if facts.grading {
    u.add("grade", frame)
  }
  u
}

///|
// the statement of one frame: what it covers, and for each backend its units, the passes
// they run and what each costs on the GPU the model was calibrated on
pub fn frame_cost(
  plan : JsValue,
  manifest : JsValue,
  tier : JsValue,
) -> JsObject raise {
  let facts = cost_facts(plan, manifest, tier)
  let out = js_object_new()
  js_set(out, "version", to_js(COST_MODEL_VERSION))
  js_set(out, "width", to_js(facts.width))
  js_set(out, "height", to_js(facts.height))
  js_set(out, "megapixels", to_js(facts.megapixels))
  let cover = js_object_new()
  js_set(cover, "draws", to_js(facts.draws.length()))
  js_set(cover, "solidGroups", to_js(facts.solid_groups))
  js_set(cover, "alphaGroups", to_js(facts.alpha_groups))
  js_set(cover, "casterGroups", to_js(facts.caster_groups))
  js_set(cover, "solidTriangles", to_js(facts.solid_drawn))
  js_set(cover, "solidScreens", to_js(facts.solid_screens))
  js_set(
    cover,
    "seenScreens",
    to_js(cost_min(facts.seen_screens, facts.solid_screens)),
  )
  js_set(cover, "casterScreens", to_js(facts.caster_screens))
  js_set(cover, "overwrittenScreens", to_js(facts.overwritten_screens))
  js_set(cover, "coveredScreens", to_js(facts.covered_screens))
  js_set(cover, "probeScreens", to_js(facts.probe_screens))
  js_set(cover, "cutoutScreens", to_js(facts.cutout_screens))
  js_set(cover, "alphaScreens", to_js(facts.alpha_screens))
  js_set(cover, "particles", to_js(facts.particles))
  js_set(out, "cover", to_js(cover))
  for backend in [COST_WEBGL2, COST_WEBGPU] {
    let units = cost_meter(facts, backend)
    let estimate = js_object_new()
    let values = js_object_new()
    for name in cost_unit_names {
      js_set(values, name, to_js(units.get(name)))
    }
    js_set(estimate, "units", to_js(values))
    let list = js_array_new()
    let mut total : Float = 0.0F
    for pass in cost_passes() {
      let mut runs = false
      for term in pass.terms {
        if (term.backends & backend) != 0 && units.get(term.unit) > 0.0F {
          runs = true
        }
      }
      if !runs {
        continue
      }
      let entry = js_object_new()
      let terms = js_array_new()
      let mut ms = cost_coefficient(pass.name, backend)
      for term in pass.terms {
        if (term.backends & backend) == 0 {
          continue
        }
        let value = units.get(term.unit)
        js_array_push(terms, to_js(term.unit))
        js_array_push(terms, to_js(value))
        ms += cost_coefficient("\{pass.name}.\{term.unit}", backend) * value
      }
      js_set(entry, "name", to_js(pass.name))
      js_set(entry, "terms", to_js(terms))
      js_set(entry, "ms", to_js(ms))
      js_array_push(list, to_js(entry))
      total += ms
    }
    js_set(estimate, "passes", to_js(list))
    js_set(estimate, "total", to_js(total))
    let name = if backend == COST_WEBGL2 { "webgl2" } else { "webgpu" }
    js_set(out, name, to_js(estimate))
  }
  out
}

///|
// the profile mark that closes a pass on WebGL2, where a mark names the time since the
// previous one: a shadow pass is opened by its own name and closed by the same with -ed,
// and the volume's is plural there
fn cost_gl_mark(name : String) -> String {
  if name == "volume" {
    "volumes"
  } else if name == "shadow" {
    "shadowed"
  } else if name == "lampShadow" {
    "lampShadowed"
  } else {
    name
  }
}

///|
// the model as it stands, for the tools and the tests: every pass with the backends each of
// its terms reads, every unit's name, and the frozen table
pub fn cost_statement() -> JsObject {
  let out = js_object_new()
  js_set(out, "version", to_js(COST_MODEL_VERSION))
  let passes = js_array_new()
  for pass in cost_passes() {
    let entry = js_object_new()
    js_set(entry, "name", to_js(pass.name))
    let terms = js_array_new()
    for term in pass.terms {
      let pair = js_array_new()
      js_array_push(pair, to_js(term.unit))
      js_array_push(pair, to_js(term.backends))
      js_array_push(terms, to_js(pair))
    }
    js_set(entry, "terms", to_js(terms))
    let marks : Array[String] = [cost_gl_mark(pass.name), pass.name]
    js_set(entry, "profile", to_js(js_array_from(marks)))
    js_array_push(passes, to_js(entry))
  }
  js_set(out, "passes", to_js(passes))
  js_set(out, "units", to_js(js_array_from(cost_unit_names)))
  js_set(out, "coefficients", to_js(cost_coefficient_table()))
  out
}
