///|
// One lever of a quality statement, `renderer.setQuality({...})`: its name, how a
// statement that does not mention it leaves it, what it does, and the `features`
// key that says what came of it
pub(all) struct QualityLever {
  name : String
  // "flag": on unless the statement says false; "opt-in": off unless it says
  // true; "level": a number, left where it was unless the statement names one
  kind : String
  about : String
  feature : String
}

///|
// Every lever both renderers read in `setQuality`, in the order they read them.
// The reference an agent reads (llms.txt, `inspect({ topic: "quality" })`) is
// written from this table, so a lever is described where it is read; a test
// holds the table and the two renderers to each other
pub fn quality_levers() -> Array[QualityLever] {
  [
    {
      name: "ssr",
      kind: "flag",
      about: "screen-space reflection: what is on screen, reflected by surfaces of roughness 0.7 or less in place of their indirect specular",
      feature: "",
    },
    {
      name: "ao",
      kind: "flag",
      about: "screen-space occlusion of indirect diffuse light alone",
      feature: "",
    },
    {
      name: "bloom",
      kind: "flag",
      about: "bloom, at the strength the scene's environment asks for",
      feature: "",
    },
    {
      name: "softShadows",
      kind: "flag",
      about: "the key light's penumbra: a blocker search and a filter whose width grows with the caster's distance, where the scene asks for soft shadows",
      feature: "",
    },
    {
      name: "parallaxOcclusion",
      kind: "opt-in",
      about: "a height map stepped along the view ray for its lookup shift",
      feature: "parallaxOcclusion",
    },
    {
      name: "refraction",
      kind: "opt-in",
      about: "transmission through two interfaces, by the material's index of refraction",
      feature: "refraction",
    },
    {
      name: "sceneIndirect",
      kind: "opt-in",
      about: "the scene's own indirect light, read from a probe of it; `sceneIndirectStride` is the ticks between two of its faces",
      feature: "sceneIndirect",
    },
    {
      name: "antialias",
      kind: "opt-in",
      about: "an edge filter over the frame, and antialiasing of specular highlights",
      feature: "antialias",
    },
    {
      name: "ssrDenoise",
      kind: "opt-in",
      about: "the reflection's filter across its trace",
      feature: "ssrDenoise",
    },
    {
      name: "aoBilateral",
      kind: "opt-in",
      about: "the occlusion's joint bilateral filter; without it a blur",
      feature: "aoFilter",
    },
    {
      name: "volumeDenoise",
      kind: "opt-in",
      about: "a joint bilateral filter over a field drawn at half the resolution",
      feature: "volumeDenoise",
    },
    {
      name: "temporalUp",
      kind: "opt-in",
      about: "the declared history: a frame shaded under the size it is shown at (`renderer.setOutputSize`) is rebuilt there from the frames before it, by the rules of temporal.mbt",
      feature: "temporalUp",
    },
    {
      name: "anisotropy",
      kind: "level",
      about: "anisotropic filtering of textures, 1 up to `features.maxAnisotropy`; it stamps the textures made after it is set",
      feature: "anisotropy",
    },
    {
      name: "volumeResolution",
      kind: "level",
      about: "the resolution a field is marched at, at most 1; under 1 the field is drawn at half and lifted",
      feature: "volumeResolution",
    },
    {
      name: "volumeSteps",
      kind: "level",
      about: "the steps a field's ray march takes",
      feature: "volumeSteps",
    },
    {
      name: "sceneIndirectStride",
      kind: "level",
      about: "the ticks between two faces of the scene's probe; every face is due again when the stride changes",
      feature: "",
    },
  ]
}
