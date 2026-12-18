///|
// Central WebGPU group(0) binding indices and Uniforms float offsets (896 bytes = 224 floats).
// Keep aligned with bind_group_layout_descriptor, slot_texture_bind_group, and write_uniform.
const WGPU_BIND_UNIFORM : Int32 = 0

///|
const WGPU_BIND_SHADOW_MAP : Int32 = 1

///|
const WGPU_BIND_SHADOW_SAMPLER : Int32 = 2

///|
const WGPU_BIND_BASE_TEX : Int32 = 3

///|
const WGPU_BIND_NORMAL_TEX : Int32 = 5

///|
const WGPU_BIND_ROUGHNESS_TEX : Int32 = 7

///|
const WGPU_BIND_EMISSIVE_TEX : Int32 = 9

///|
const WGPU_BIND_METALLIC_TEX : Int32 = 11

///|
const WGPU_BIND_SCENE_TEX : Int32 = 13

///|
const WGPU_BIND_SCENE_DEPTH : Int32 = 15

///|
const WGPU_BIND_SKY_TABLE : Int32 = 16

///|
const WGPU_BIND_LAMP_SHADOW : Int32 = 17

///|
const WGPU_BIND_AO_TEX : Int32 = 18

///|
const WGPU_BIND_AO_MAP : Int32 = 19

///|
const WGPU_BIND_HEIGHT_MAP : Int32 = 21

///|
const WGPU_BIND_PALETTE : Int32 = 23

///|
const WGPU_BIND_FIELD_SHADOW : Int32 = 24

///|
const WGPU_BIND_BACK_DEPTH : Int32 = 25

///|
const WGPU_BIND_SCENE_TABLE : Int32 = 26

///|
const WGPU_U_POSITION : Int32 = 0

///|
const WGPU_U_SCALE : Int32 = 4

///|
const WGPU_U_ROTATION : Int32 = 8

///|
const WGPU_U_COLOR : Int32 = 12

///|
const WGPU_U_CAMERA_POSITION : Int32 = 16

///|
const WGPU_U_CAMERA_TARGET : Int32 = 20

///|
const WGPU_U_LIGHT_POSITION : Int32 = 24

///|
const WGPU_U_LIGHT_COLOR : Int32 = 28

///|
const WGPU_U_VIEWPORT : Int32 = 32

///|
const WGPU_U_MATERIAL : Int32 = 36

///|
const WGPU_U_PATTERN : Int32 = 40

///|
const WGPU_U_AMBIENT : Int32 = 44

///|
const WGPU_U_LIGHT_VP : Int32 = 48

///|
const WGPU_U_TEXTURE_FLAGS : Int32 = 64

///|
const WGPU_U_UV_TRANSFORM : Int32 = 68

///|
const WGPU_U_METALLIC_FLAG : Int32 = 72

///|
const WGPU_U_OPACITY : Int32 = 73

///|
const WGPU_U_TRANSMISSION : Int32 = 74

///|
const WGPU_U_IOR : Int32 = 75

///|
const WGPU_U_MODEL : Int32 = 76

///|
const WGPU_U_NORMAL_MATRIX : Int32 = 92

///|
const WGPU_U_ABSORPTION : Int32 = 105

///|
const WGPU_U_SHADOW_SOFTNESS : Int32 = 106

///|
const WGPU_U_SSR : Int32 = 133

///|
const WGPU_U_LINEAR : Int32 = 134

///|
const WGPU_U_SKY_MODEL : Int32 = 135

///|
const WGPU_U_SKY_SCALE : Int32 = 136

///|
const WGPU_U_LAMP_SHADOWS : Int32 = 137

///|
const WGPU_U_AO_STRENGTH : Int32 = 138

///|
const WGPU_U_OPACITY_MODE : Int32 = 189

///|
const WGPU_U_HEIGHT_SCALE : Int32 = 190

///|
const WGPU_U_AO_MAP_FLAG : Int32 = 191

///|
const WGPU_U_FIELD_SHADOW_ON : Int32 = 205

///|
const WGPU_U_PARALLAX_OCCLUSION : Int32 = 206

///|
const WGPU_U_SKY : Int32 = 104

///|
const WGPU_U_FILL : Int32 = 108

///|
const WGPU_U_FILL_COLOR : Int32 = 120

///|
const WGPU_U_FILL_COUNT : Int32 = 132

///|
const WGPU_U_LAMP_VP : Int32 = 140

///|
const WGPU_U_SPECULAR : Int32 = 188

///|
const WGPU_U_JITTER : Int32 = 192

///|
const WGPU_U_LENS : Int32 = 196

///|
const WGPU_U_FOG : Int32 = 200

///|
const WGPU_U_SCATTER : Int32 = 204

///|
const WGPU_U_SHELL : Int32 = 208

///|
const WGPU_U_TOON : Int32 = 212

///|
const WGPU_U_OUTLINE : Int32 = 216

///|
const WGPU_U_OUTLINE_PIXELS : Int32 = 220

///|
const WGPU_U_SRGB : Int32 = 224

///|
const WGPU_U_BRDF : Int32 = 225

///|
// every offset the writer names, with the field of the uniform block's table it
// stands for (uniform_block.mbt), in the order the block lays them: a test holds
// the two together
pub fn uniform_named() -> Array[(String, Int32)] {
  [
    ("position", WGPU_U_POSITION),
    ("scale", WGPU_U_SCALE),
    ("rotation", WGPU_U_ROTATION),
    ("color", WGPU_U_COLOR),
    ("cameraPosition", WGPU_U_CAMERA_POSITION),
    ("cameraTarget", WGPU_U_CAMERA_TARGET),
    ("lightPosition", WGPU_U_LIGHT_POSITION),
    ("lightColor", WGPU_U_LIGHT_COLOR),
    ("viewport", WGPU_U_VIEWPORT),
    ("material", WGPU_U_MATERIAL),
    ("pattern", WGPU_U_PATTERN),
    ("ambient", WGPU_U_AMBIENT),
    ("lightVP", WGPU_U_LIGHT_VP),
    ("textureFlags", WGPU_U_TEXTURE_FLAGS),
    ("uvTransform", WGPU_U_UV_TRANSFORM),
    ("metallicFlag", WGPU_U_METALLIC_FLAG),
    ("opacity", WGPU_U_OPACITY),
    ("transmission", WGPU_U_TRANSMISSION),
    ("ior", WGPU_U_IOR),
    ("model", WGPU_U_MODEL),
    ("normalMatrix", WGPU_U_NORMAL_MATRIX),
    ("sky", WGPU_U_SKY),
    ("absorption", WGPU_U_ABSORPTION),
    ("shadowSoftness", WGPU_U_SHADOW_SOFTNESS),
    ("fill", WGPU_U_FILL),
    ("fillColor", WGPU_U_FILL_COLOR),
    ("fillCount", WGPU_U_FILL_COUNT),
    ("ssr", WGPU_U_SSR),
    ("linear", WGPU_U_LINEAR),
    ("skyModel", WGPU_U_SKY_MODEL),
    ("skyScale", WGPU_U_SKY_SCALE),
    ("lampShadows", WGPU_U_LAMP_SHADOWS),
    ("aoStrength", WGPU_U_AO_STRENGTH),
    ("lampVP", WGPU_U_LAMP_VP),
    ("specular", WGPU_U_SPECULAR),
    ("opacityMode", WGPU_U_OPACITY_MODE),
    ("heightScale", WGPU_U_HEIGHT_SCALE),
    ("aoMapFlag", WGPU_U_AO_MAP_FLAG),
    ("jitter", WGPU_U_JITTER),
    ("lens", WGPU_U_LENS),
    ("fog", WGPU_U_FOG),
    ("scatter", WGPU_U_SCATTER),
    ("fieldShadowOn", WGPU_U_FIELD_SHADOW_ON),
    ("parallaxOcclusion", WGPU_U_PARALLAX_OCCLUSION),
    ("shell", WGPU_U_SHELL),
    ("toon", WGPU_U_TOON),
    ("outline", WGPU_U_OUTLINE),
    ("pixels", WGPU_U_OUTLINE_PIXELS),
    ("srgb", WGPU_U_SRGB),
    ("brdf", WGPU_U_BRDF),
  ]
}

///|
// the block's size as the slots are made for it
pub fn uniform_block_floats() -> Int32 {
  UNIFORM_BYTES / 4
}

///|
// an author's colour on its way to light, for every module that reads one: the
// sRGB transfer function's decode, and a vertex colour under the scene's space

///|
// the energy-conserving model's terms, for the modules that shade with it
const ENERGY_WGSL : String =
  #|fn visibilityHeight(nDotV: f32, nDotL: f32, alpha: f32) -> f32 {
  #|  let alpha2 = alpha * alpha;
  #|  return 0.5 / (nDotL * sqrt(nDotV * nDotV * (1.0 - alpha2) + alpha2) + nDotV * sqrt(nDotL * nDotL * (1.0 - alpha2) + alpha2) + 1e-6);
  #|}
  #|fn splitSum(alpha: f32, nDotV: f32) -> vec2f {
  #|  let node = textureSampleLevel(skyTable, sceneSampler, vec2f((32.0 + clamp(sqrt(alpha), 0.0, 1.0) * 31.0 + 0.5) / 64.0, clamp(nDotV, 0.0, 1.0) * 31.0 / 32.0 + 0.015625), 0.0);
  #|  return vec2f(node.r + node.g / 255.0, node.b + node.a / 255.0);
  #|}
  #|fn specularEnvironment(split: vec2f, f0: vec3f) -> vec3f {
  #|  return clamp(f0 * split.x + vec3f(split.y), vec3f(0.0), vec3f(1.0));
  #|}
  #|fn multipleScattering(split: vec2f, f0: vec3f) -> vec3f {
  #|  let albedo = max(split.x + split.y, 0.001);
  #|  return vec3f(1.0) + f0 * (1.0 - albedo) / albedo;
  #|}
  #|fn specularEnergy(split: vec2f, f0: vec3f) -> vec3f {
  #|  return specularEnvironment(split, f0) * multipleScattering(split, f0);
  #|}
  #|fn clearcoatLobe(d: f32, coatF: vec3f, hDotV: f32) -> vec3f {
  #|  return d * coatF / max(4.0 * hDotV * hDotV, 0.001);
  #|}
  #|

///|
const SRGB_DECODE_WGSL : String =
  #|fn srgbToLinear(c: vec3f) -> vec3f {
  #|  return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3f(2.4)), step(vec3f(0.04045), c));
  #|}
  #|fn vertexLight(c: vec3f) -> vec3f {
  #|  return select(c, srgbToLinear(min(c, vec3f(1.0))), uniforms.srgb > 0.5);
  #|}
  #|

///|
fn main_shader() -> String {
  let head : String =
    #|
    #|// compiled into a pipeline only where a draw shades a transmissive surface with refraction
    #|// on: the pipeline's constant says so, and every other pipeline holds none of the search
    #|override refractive: bool = false;
    #|// the same for the scene's indirect light: read from the probe's table where the sky's is
    #|override sceneIndirect: bool = false;
    #|// compiled into a pipeline only when a draw carries a height map with parallax occlusion on
    #|override parallaxSearch: bool = false;
    #|// compiled into a pipeline only when antialias is enabled: clamps GGX roughness by screen-space normal variance
    #|override specularAA: bool = false;
    #|// compiled into a pipeline only for a cutout draw, and only for a shell: every other
    #|// pipeline holds no discard, so its fragments are depth-tested before they are shaded
    #|override cutoutPass: bool = false;
    #|override shellPass: bool = false;
  let passes : String =
    #|@group(0) @binding(0) var<uniform> uniforms: Uniforms;
    #|@group(0) @binding(1) var shadowMap: texture_depth_2d;
    #|@group(0) @binding(2) var shadowSampler: sampler_comparison;
    #|@group(0) @binding(3) var baseTexture: texture_2d<f32>;
    #|@group(0) @binding(4) var baseSampler: sampler;
    #|@group(0) @binding(5) var normalTexture: texture_2d<f32>;
    #|@group(0) @binding(6) var normalSampler: sampler;
    #|@group(0) @binding(7) var roughnessTexture: texture_2d<f32>;
    #|@group(0) @binding(8) var roughnessSampler: sampler;
    #|@group(0) @binding(9) var emissiveTexture: texture_2d<f32>;
    #|@group(0) @binding(10) var emissiveSampler: sampler;
    #|@group(0) @binding(11) var metallicTexture: texture_2d<f32>;
    #|@group(0) @binding(12) var metallicSampler: sampler;
    #|@group(0) @binding(13) var sceneTexture: texture_2d<f32>;
    #|@group(0) @binding(14) var sceneSampler: sampler;
    #|@group(0) @binding(15) var sceneDepth: texture_depth_2d;
    #|@group(0) @binding(16) var skyTable: texture_2d<f32>;
    #|@group(0) @binding(17) var lampShadow: texture_depth_2d_array;
    #|@group(0) @binding(24) var fieldShadow: texture_2d<f32>;
    #|@group(0) @binding(25) var backDepth: texture_depth_2d;
    #|@group(0) @binding(26) var sceneTable: texture_2d<f32>;
    #|@group(1) @binding(0) var<storage, read> lightRamp: array<u32>;
    #|@group(0) @binding(18) var aoTexture: texture_2d<f32>;
    #|@group(0) @binding(19) var aoMap: texture_2d<f32>;
    #|@group(0) @binding(20) var aoMapSampler: sampler;
    #|@group(0) @binding(21) var heightMap: texture_2d<f32>;
    #|@group(0) @binding(22) var heightSampler: sampler;
    #|@group(0) @binding(23) var<storage, read> palette: array<vec4f>;
    #|
    #|struct VertexInput {
    #|  @location(0) position: vec3f,
    #|  @location(1) normal: vec3f,
    #|  @location(2) uv: vec2f,
    #|  @location(3) model0: vec4f,
    #|  @location(4) model1: vec4f,
    #|  @location(5) model2: vec4f,
    #|  @location(6) model3: vec4f,
    #|  @location(7) normal0: vec3f,
    #|  @location(8) normal1: vec3f,
    #|  @location(9) normal2: vec3f,
    #|  @location(10) colour: vec4f,
    #|  @location(11) bones: vec4u,
    #|  @location(12) weights: vec4f,
    #|};
    #|
    #|struct VertexOutput {
    #|  @builtin(position) position: vec4f,
    #|  @location(0) worldPosition: vec3f,
    #|  @location(1) normal: vec3f,
    #|  @location(2) color: vec3f,
    #|  @location(3) material: vec4f,
    #|  @location(4) shadowCoord: vec4f,
    #|  @location(5) uv: vec2f,
    #|  @location(6) vertexColour: vec4f,
    #|  @location(7) localLight: vec3f,
    #|};
    #|
    #|// the skin of a vertex: the blend of its bones' matrices, a matrix being
    #|// four words of the palette at its slot
    #|fn boneAt(slot: i32) -> mat4x4f {
    #|  let word = slot * 4;
    #|  return mat4x4f(palette[word], palette[word + 1], palette[word + 2], palette[word + 3]);
    #|}
    #|
    #|fn skinMatrix(base: i32, bones: vec4u, weights: vec4f) -> mat4x4f {
    #|  let total = max(dot(weights, vec4f(1.0)), 1e-6);
    #|  var skin = mat4x4f();
    #|  for (var corner = 0u; corner < 4u; corner = corner + 1u) {
    #|    let weight = weights[corner] / total;
    #|    if (weight > 0.0) {
    #|      skin = skin + boneAt(base + i32(bones[corner])) * weight;
    #|    }
    #|  }
    #|  return skin;
    #|}
    #|
    #|@vertex
    #|fn vertexMain(input: VertexInput) -> VertexOutput {
    #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
    #|  let normalMatrix = mat3x3f(input.normal0, input.normal1, input.normal2);
    #|  var position = input.position;
    #|  var normal = input.normal;
    #|  if (uniforms.pattern.z >= 0.0) {
    #|    let skin = skinMatrix(i32(uniforms.pattern.z), input.bones, input.weights);
    #|    position = (skin * vec4f(input.position, 1.0)).xyz;
    #|    normal = mat3x3f(skin[0].xyz, skin[1].xyz, skin[2].xyz) * input.normal;
    #|  }
    #|  let world = (model * vec4f(position, 1.0)).xyz;
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let relative = world - uniforms.cameraPosition.xyz;
    #|  let cameraX = dot(relative, right);
    #|  let cameraY = dot(relative, up);
    #|  let cameraZ = dot(relative, forward);
    #|  let aspect = uniforms.viewport.x / uniforms.viewport.y;
    #|  let near = 0.05;
    #|  let far = 200.0;
    #|  let depth = (far / (far - near)) * cameraZ - (far * near / (far - near));
    #|  var output: VertexOutput;
    #|  let shift = uniforms.jitter.xy * 2.0 / uniforms.viewport.xy * cameraZ + uniforms.lens.xy * (cameraZ - uniforms.lens.z) * uniforms.viewport.z / uniforms.lens.z * vec2f(1.0 / aspect, 1.0);
    #|  output.position = vec4f(cameraX * uniforms.viewport.z / aspect + shift.x, cameraY * uniforms.viewport.z + shift.y, depth, cameraZ);
    #|  output.worldPosition = world;
    #|  output.normal = normalMatrix * normal;
    #|  output.color = uniforms.color.xyz;
    #|  output.vertexColour = input.colour;
    #|  output.material = uniforms.material;
    #|  output.shadowCoord = uniforms.lightVP * vec4f(world, 1.0);
    #|  output.uv = input.uv * uniforms.uvTransform.xy + uniforms.uvTransform.zw;
    #|  output.localLight = normalize(normalMatrix * normalize(uniforms.lightPosition.xyz - world));
    #|  return output;
    #|}
    #|
    #|fn fresnelSchlick(cosTheta: f32, f0: vec3f) -> vec3f {
    #|  return f0 + (vec3f(1.0) - f0) * pow(clamp(1.0 - cosTheta, 0.0, 1.0), 5.0);
    #|}
    #|
    #|fn distributionGGX(n: vec3f, h: vec3f, roughness: f32) -> f32 {
    #|  let a = roughness * roughness;
    #|  let a2 = a * a;
    #|  let nDotH = max(dot(n, h), 0.0);
    #|  let denom = nDotH * nDotH * (a2 - 1.0) + 1.0;
    #|  return a2 / max(3.14159265359 * denom * denom, 1e-12);
    #|}
    #|
    #|fn geometrySchlickGGX(nDotV: f32, roughness: f32) -> f32 {
    #|  let r = roughness + 1.0;
    #|  let k = (r * r) / 8.0;
    #|  return nDotV / max(nDotV * (1.0 - k) + k, 0.0001);
    #|}
    #|
    #|fn geometrySmith(n: vec3f, v: vec3f, l: vec3f, roughness: f32) -> f32 {
    #|  return geometrySchlickGGX(max(dot(n, v), 0.0), roughness) * geometrySchlickGGX(max(dot(n, l), 0.0), roughness);
    #|}
    #|
    #|// A direct light takes the highlight as specular * share * radiance. A point or a
    #|// directional light on a near-mirror makes that up to a hundred and twenty-four
    #|// thousand times the light's own radiance, at single pixels, and bloom spreads each one
    #|// into a disc. No mirror shows a light brighter than the light: the share is bounded by
    #|// what a roughness of a quarter gives at grazing incidence, so every rougher surface
    #|// keeps every pixel, and a smoother one keeps its lobe up to the bound
    #|fn boundedHighlight(specular: vec3f, share: f32, f: vec3f) -> vec3f {
    #|  let limit = f * 104.0;
    #|  return select(specular, limit / max(share, 0.001), any(specular * share > limit));
    #|}
    #|
    #|fn envBRDFApprox(roughness: f32, nDotV: f32) -> vec2f {
    #|  let r = roughness * vec4f(-1.0, -0.0275, -0.572, 0.022) + vec4f(1.0, 0.0425, 1.04, -0.04);
    #|  let a004 = min(r.x * r.x, exp2(-9.28 * nDotV)) * r.x + r.y;
    #|  return vec2f(-1.04, 1.04) * a004 + r.zw;
    #|}
    #|
    #|fn acesFilm(x: vec3f) -> vec3f {
    #|  let a = 2.51;
    #|  let b = 0.03;
    #|  let c = 2.43;
    #|  let d = 0.59;
    #|  let e = 0.14;
    #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + vec3f(0.0001)), vec3f(0.0), vec3f(1.0));
    #|}
    #|
    #|fn toSrgb(value: vec3f) -> vec3f {
    #|  let low = value * 12.92;
    #|  let high = 1.055 * pow(max(value, vec3f(0.0)), vec3f(1.0 / 2.4)) - 0.055;
    #|  return select(high, low, value <= vec3f(0.0031308));
    #|}
    #|
    #|fn transmissionDepth(d: f32) -> f32 {
    #|  let near = 0.05;
    #|  let far = 200.0;
    #|  let z = d * 2.0 - 1.0;
    #|  return (2.0 * near * far) / ((far + near) - z * (far - near));
    #|}
    #|fn ssrDepth(world: vec3f) -> f32 {
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  return dot(world - uniforms.cameraPosition.xyz, forward);
    #|}
    #|fn ssrProject(world: vec3f) -> vec3f {
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let relative = world - uniforms.cameraPosition.xyz;
    #|  let cameraZ = max(dot(relative, forward), 0.0001);
    #|  return vec3f(dot(relative, right) * uniforms.viewport.z * uniforms.viewport.y / uniforms.viewport.x, dot(relative, up) * uniforms.viewport.z, cameraZ) / cameraZ;
    #|}
    #|fn ssrUv(world: vec3f) -> vec2f {
    #|  let ndc = ssrProject(world).xy;
    #|  return vec2f(ndc.x * 0.5 + 0.5, 0.5 - ndc.y * 0.5);
    #|}
    #|fn ssrSceneDepth(uv: vec2f) -> f32 {
    #|  let texel = vec2i(clamp(uv, vec2f(0.0), vec2f(0.999)) * uniforms.viewport.xy);
    #|  return transmissionDepth(textureLoad(sceneDepth, texel, 0));
    #|}
    #|fn ssrGap(world: vec3f) -> f32 {
    #|  return ssrDepth(world) - ssrSceneDepth(ssrUv(world));
    #|}
    #|fn ssrTrace(world: vec3f, n: vec3f, r: vec3f, steps: i32, start: f32, bisection: i32) -> vec4f {
    #|  var stride = start;
    #|  var p = world + n * 0.02 + r * stride;
    #|  for (var i: i32 = 0; i < steps; i = i + 1) {
    #|    let depth = ssrDepth(p);
    #|    let uv = ssrUv(p);
    #|    if (depth <= 0.06 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
    #|      return vec4f(0.0);
    #|    }
    #|    let gap = depth - ssrSceneDepth(uv);
    #|    if (gap > 0.02 && gap < 0.8) {
    #|      var low = p - r * stride;
    #|      var high = p;
    #|      for (var j: i32 = 0; j < bisection; j = j + 1) {
    #|        let middle = (low + high) * 0.5;
    #|        if (ssrGap(middle) > 0.02) {
    #|          high = middle;
    #|        } else {
    #|          low = middle;
    #|        }
    #|      }
    #|      return vec4f(high, 1.0);
    #|    }
    #|    stride = min(stride * 1.1, 0.3);
    #|    p = p + r * stride;
    #|  }
    #|  return vec4f(0.0);
    #|}
    #|
    #|
    #|fn patternFactor(position: vec3f, normal: vec3f, pattern: vec4f) -> f32 {
    #|  if (pattern.x < 0.5) { return 1.0; }
    #|  if (pattern.x > 2.5) { return 1.0; }
    #|  let p = position * pattern.y;
    #|  let n = abs(normal);
    #|  var uv: vec2f;
    #|  if (n.y >= n.x && n.y >= n.z) { uv = p.xz; } else if (n.x >= n.z) { uv = p.yz; } else { uv = p.xy; }
    #|  if (pattern.x < 1.5) {
    #|    let cell = floor(uv);
    #|    let parity = (cell.x + cell.y) - floor((cell.x + cell.y) * 0.5) * 2.0;
    #|    return select(1.0, 0.58, parity < 1.0);
    #|  }
    #|  let f = fract(uv);
    #|  let edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
    #|  return mix(0.32, 1.0, smoothstep(0.0, 0.09, edge));
    #|}
    #|
    #|
    #|fn shadowRotation(p: vec2f) -> f32 {
    #|  return fract(sin(dot(p, vec2f(12.9898, 78.233))) * 43758.5453);
    #|}
    #|fn ssrEdge(uv: vec2f) -> f32 {
    #|  return smoothstep(0.0, 0.15, uv.x) * smoothstep(0.0, 0.15, 1.0 - uv.x) * smoothstep(0.0, 0.15, uv.y) * smoothstep(0.0, 0.15, 1.0 - uv.y);
    #|}
    #|fn ssrSample(hit: vec4f) -> vec4f {
    #|  let uv = ssrUv(hit.xyz);
    #|  let weight = ssrEdge(uv);
    #|  return vec4f(textureSampleLevel(sceneTexture, sceneSampler, uv, 0.0).rgb * weight, weight);
    #|}
    #|fn ssrCone(world: vec3f, n: vec3f, v: vec3f, roughness: f32, pixel: vec2f) -> vec4f {
    #|  let r = reflect(-v, n);
    #|  let centre = ssrTrace(world, n, r, 56, 0.08, 5);
    #|  var sum = vec4f(0.0);
    #|  var reach = 1.0;
    #|  if (centre.w > 0.5) {
    #|    sum = ssrSample(centre);
    #|    reach = length(centre.xyz - world) / max(length(centre.xyz - uniforms.cameraPosition.xyz), 0.0001);
    #|  }
    #|  let spread = roughness * roughness;
    #|  let taps = 1.0 + floor(clamp(spread * uniforms.viewport.z * uniforms.viewport.y * 0.5 * reach / 16.0, 0.0, 7.0));
    #|  let reference = select(vec3f(1.0, 0.0, 0.0), vec3f(0.0, 1.0, 0.0), abs(r.y) < 0.9);
    #|  let tangent = normalize(cross(reference, r));
    #|  let bitangent = cross(r, tangent);
    #|  let rotation = shadowRotation(pixel) * 6.2831853;
    #|  for (var i: i32 = 1; i < 8; i = i + 1) {
    #|    if (f32(i) >= taps) {
    #|      break;
    #|    }
    #|    let radius = spread * sqrt((f32(i) + 0.5) / taps);
    #|    let angle = f32(i) * 2.3999632 + rotation;
    #|    let direction = normalize(r + (tangent * cos(angle) + bitangent * sin(angle)) * radius);
    #|    let tap = ssrTrace(world, n, direction, 28, 0.16, 3);
    #|    if (tap.w > 0.5) {
    #|      sum = sum + ssrSample(tap);
    #|    }
    #|  }
    #|  return vec4f(sum.rgb / max(sum.a, 0.0001), sum.a / taps);
    #|}
    #|
    #|const shadowDisk = array<vec4f, 16>(
    #|  vec4f(0.064059438, 0.164761611, 0.176776695, 0.031250000),
    #|  vec4f(-0.274582547, -0.135478504, 0.306186218, 0.093750000),
    #|  vec4f(0.379530468, -0.110483591, 0.395284708, 0.156250000),
    #|  vec4f(-0.242823545, 0.399733319, 0.467707173, 0.218750000),
    #|  vec4f(-0.103145143, -0.520202921, 0.530330086, 0.281250000),
    #|  vec4f(0.472561602, 0.347038229, 0.586301970, 0.343750000),
    #|  vec4f(-0.633649943, 0.068831318, 0.637377439, 0.406250000),
    #|  vec4f(0.451946018, -0.514290576, 0.684653197, 0.468750000),
    #|  vec4f(0.015061041, 0.728713363, 0.728868987, 0.531250000),
    #|  vec4f(-0.532129760, -0.557304152, 0.770551750, 0.593750000),
    #|  vec4f(0.808281930, 0.054132445, 0.810092587, 0.656250000),
    #|  vec4f(-0.662005194, 0.529621679, 0.847791248, 0.718750000),
    #|  vec4f(0.135938573, -0.873367451, 0.883883476, 0.781250000),
    #|  vec4f(0.508926118, 0.764685691, 0.918558654, 0.843750000),
    #|  vec4f(-0.924243824, -0.228086287, 0.951971638, 0.906250000),
    #|  vec4f(0.863911398, -0.471600568, 0.984250984, 0.968750000)
    #|);
    #|
    #|// the shadow box's own measures, read off its matrix: its first row is the
    #|// light's right axis times 2 / the box's width, its third the light's axis
    #|// times -2 / the box's depth. One lateral texel in world units and the
    #|// depth range: the box is fitted to what the frame shows, so the soft path
    #|// is written in these two
    #|fn shadowMeasures() -> vec2f {
    #|  return vec2f(
    #|    2.0 / (length(vec3f(uniforms.lightVP[0].x, uniforms.lightVP[1].x, uniforms.lightVP[2].x)) * 1024.0),
    #|    2.0 / length(vec3f(uniforms.lightVP[0].z, uniforms.lightVP[1].z, uniforms.lightVP[2].z))
    #|  );
    #|}
    #|
    #|fn softShadow(projected: vec3f, bias: f32, grad: vec2f, facing: f32, position: vec3f) -> f32 {
    #|  let box = shadowMeasures();
    #|  let softness = uniforms.shadowSoftness * 0.3;
    #|  let slopeBias = sqrt(max(1.0 - facing * facing, 0.0)) / facing * box.x * 1.2 / box.y;
    #|  let angle = shadowRotation(vec2f(position.x, uniforms.viewport.y - position.y)) * 6.2831853;
    #|  // the penumbra and the search are a reach in world units, counted in texels
    #|  let reach = softness * 2.5;
    #|  let searchRadius = reach / box.x;
    #|  let cosS = cos(angle) * searchRadius;
    #|  let sinS = sin(angle) * searchRadius;
    #|  let curvedK = 2.0 * box.x * box.x / (box.y * facing);
    #|  let linearK = reach * 0.3522 / box.y;
    #|  let squareK = searchRadius * searchRadius * curvedK;
    #|  let slopeK = searchRadius * slopeBias;
    #|  // the bias the kernel adds for its width is capped at 0.8 world units
    #|  let cap = 0.798 / box.y;
    #|  let texel = projected.xy * 1024.0;
    #|  var blockerSum = 0.0;
    #|  var blockerCount = 0.0;
    #|  for (var i: i32 = 0; i < 16; i = i + 1) {
    #|    let tap = shadowDisk[i];
    #|    let offset = vec2f(tap.x * cosS - tap.y * sinS, tap.x * sinS + tap.y * cosS);
    #|    let index = floor(clamp(texel + offset, vec2f(0.0), vec2f(1023.9999)));
    #|    let depth = textureLoad(shadowMap, vec2i(vec2f(index.x, 1023.0 - index.y)), 0);
    #|    let centre = (index + vec2f(0.5)) * 0.0009765625;
    #|    let curved = tap.z * linearK + tap.w * squareK;
    #|    if (depth < projected.z + dot(centre - projected.xy, grad) - bias - min(min(curved, cap), tap.z * slopeK)) {
    #|      blockerSum = blockerSum + depth;
    #|      blockerCount = blockerCount + 1.0;
    #|    }
    #|  }
    #|  if (blockerCount < 0.5) {
    #|    return 1.0;
    #|  }
    #|  let blocker = blockerSum / blockerCount;
    #|  // the penumbra is as wide, in world units, as softness times the caster's distance along the light
    #|  let radius = clamp((projected.z - blocker) * box.y * softness / box.x, 1.0, searchRadius);
    #|  let filterBias = bias + min(min(radius * box.x * 0.3522 / box.y + radius * radius * curvedK, cap), radius * slopeBias);
    #|  let cosF = cos(angle) * radius;
    #|  let sinF = sin(angle) * radius;
    #|  var visibility = 0.0;
    #|  for (var i: i32 = 0; i < 16; i = i + 1) {
    #|    let tap = shadowDisk[i];
    #|    let offset = vec2f(tap.x * cosF - tap.y * sinF, tap.x * sinF + tap.y * cosF);
    #|    let index = floor(clamp(texel + offset, vec2f(0.0), vec2f(1023.9999)));
    #|    let depth = textureLoad(shadowMap, vec2i(vec2f(index.x, 1023.0 - index.y)), 0);
    #|    let centre = (index + vec2f(0.5)) * 0.0009765625;
    #|    visibility = visibility + select(0.0, 1.0, projected.z + dot(centre - projected.xy, grad) - filterBias <= depth);
    #|  }
    #|  return visibility / 16.0;
    #|}
    #|
    #|fn shadowFactor(shadowCoord: vec4f, normal: vec3f, geometricNormal: vec3f, lightDirection: vec3f, position: vec3f) -> f32 {
    #|  let projected = shadowCoord.xyz / shadowCoord.w * 0.5 + vec3f(0.5);
    #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
    #|    return 1.0;
    #|  }
    #|  var visibility = shadowInBox(projected, normal, geometricNormal, lightDirection, position);
    #|  // what the fields that cast keep of the key light on their way to this
    #|  // point, read where the map above was read
    #|  if (uniforms.fieldShadowOn > 0.5) {
    #|    visibility = visibility * textureSampleLevel(fieldShadow, sceneSampler, vec2f(projected.x, 1.0 - projected.y), 0.0).r;
    #|  }
    #|  return visibility;
    #|}
    #|
    #|fn shadowInBox(projected: vec3f, normal: vec3f, geometricNormal: vec3f, lightDirection: vec3f, position: vec3f) -> f32 {
    #|  let shadowUv = vec2f(projected.x, 1.0 - projected.y);
    #|  // the bias is five texels on a grazing face and under two on a frontal one:
    #|  // 0.12 and 0.04 world units at the widest box, finer as the box tightens
    #|  let box = shadowMeasures();
    #|  let bias = box.x * max(5.1072 * (1.0 - dot(normal, lightDirection)), 1.7013) / box.y;
    #|  if (uniforms.shadowSoftness > 0.0001) {
    #|    let geometric = normalize(geometricNormal);
    #|    // the light's own axes: the matrix's first two rows, each the axis times 2 / the box's width
    #|    let rowRight = vec3f(uniforms.lightVP[0].x, uniforms.lightVP[1].x, uniforms.lightVP[2].x);
    #|    let rowUp = vec3f(uniforms.lightVP[0].y, uniforms.lightVP[1].y, uniforms.lightVP[2].y);
    #|    let lightRight = rowRight / max(length(rowRight), 0.000001);
    #|    let lightUp = rowUp / max(length(rowUp), 0.000001);
    #|    let facing = max(dot(geometric, lightDirection), 0.05);
    #|    // the receiver's slope across the map: a texel step is box.x of the world, and the plane lies a sixth of the way it truly does (all of it turned into acne)
    #|    let grad = (box.x * 1024.0 / (6.0 * box.y)) * vec2f(dot(lightRight, geometric), dot(lightUp, geometric)) / facing;
    #|    return softShadow(projected, bias, grad, facing, position);
    #|  }
    #|  var visibility = 0.0;
    #|  for (var x: i32 = -1; x <= 1; x = x + 1) {
    #|    for (var y: i32 = -1; y <= 1; y = y + 1) {
    #|      let offset = vec2f(f32(x), f32(y)) / 1024.0;
    #|      visibility += textureSampleCompareLevel(shadowMap, shadowSampler, shadowUv + offset, projected.z - bias);
    #|    }
    #|  }
    #|  return visibility / 9.0;
    #|}
    #|
    #|fn perturbNormal(normal: vec3f, worldPosition: vec3f, uv: vec2f) -> vec3f {
    #|  let mapped = textureSample(normalTexture, normalSampler, uv).xyz * 2.0 - vec3f(1.0);
    #|  let dp1 = dpdx(worldPosition);
    #|  let dp2 = dpdy(worldPosition);
    #|  let duv1 = dpdx(uv);
    #|  let duv2 = dpdy(uv);
    #|  let determinant = duv1.x * duv2.y - duv2.x * duv1.y;
    #|  if (abs(determinant) < 0.0000001) { return normal; }
    #|  // each cross product runs along its map axis times the determinant, whose sign is the
    #|  // screen's (the frame buffer's y runs downward here and upward in GL): without the sign
    #|  // a map mirrored on screen, or one read through GL, has its relief lit inside out
    #|  let side = select(-1.0, 1.0, determinant > 0.0);
    #|  let tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) * side);
    #|  let bitangent = normalize((-dp1 * duv2.x + dp2 * duv1.x) * side);
    #|  return normalize(tangent * mapped.x + bitangent * mapped.y + normal * mapped.z);
    #|}
    #|
    #|// the height map is a volume under the macro surface, and a ray that reads it
    #|// meets the field's own surface first: with parallax occlusion on the ray sinks a
    #|// texel of the way at a time until its depth passes the map's height, a secant
    #|// step and three bisections find where it passed, and every lookup reads the
    #|// hit; off, one
    #|// step keeps the map's height at the macro point
    #|
    #|fn heightLookup(uv: vec2f, nGeo: vec3f, tangent: vec3f, bitangent: vec3f, tLen2: f32, bLen2: f32, toEye: vec3f) -> vec3f {
    #|  let facing = max(dot(toEye, nGeo), 0.05);
    #|  let height = textureSampleLevel(heightMap, heightSampler, uv, 0.0).r * uniforms.heightScale;
    #|  let slide = (toEye - nGeo * facing) * (height / facing);
    #|  let shifted = uv - vec2f(dot(slide, tangent) / tLen2, dot(slide, bitangent) / bLen2);
    #|  if (!parallaxSearch || uniforms.parallaxOcclusion < 0.5) { return vec3f(shifted, height); }
    #|  if (height <= 0.0) { return vec3f(uv, 0.0); }
    #|  let eye = normalize(toEye);
    #|  let slope = max(dot(eye, nGeo), 0.05);
    #|  let eyeUv = vec2f(dot(eye, tangent) / tLen2, dot(eye, bitangent) / bLen2);
    #|  let texelStep = vec2f(1.0) / max(vec2f(textureDimensions(heightMap)), vec2f(1.0));
    #|  let travel = max(abs(eyeUv.x) / texelStep.x, abs(eyeUv.y) / texelStep.y) * uniforms.heightScale / slope;
    #|  let samples = i32(clamp(ceil(travel), 8.0, 32.0));
    #|  let stride = uniforms.heightScale / f32(samples);
    #|  var before = 0.0;
    #|  var gapBefore = -height;
    #|  var after = stride;
    #|  var gapAfter = 0.0;
    #|  var crossed = false;
    #|  for (var k = 1; k <= 32; k = k + 1) {
    #|    if (k > samples) { break; }
    #|    after = stride * f32(k);
    #|    gapAfter = after - textureSampleLevel(heightMap, heightSampler, uv - eyeUv * (after / slope), 0.0).r * uniforms.heightScale;
    #|    if (gapAfter >= 0.0) { crossed = true; break; }
    #|    before = after;
    #|    gapBefore = gapAfter;
    #|  }
    #|  if (!crossed) { return vec3f(uv - eyeUv * (uniforms.heightScale / slope), uniforms.heightScale); }
    #|  var uvBefore = uv - eyeUv * (before / slope);
    #|  var uvAfter = uv - eyeUv * (after / slope);
    #|  for (var r = 0; r < 4; r = r + 1) {
    #|    // a secant step first (the root of a linear field in one go), then three of bisection: where the
    #|    // ray grazes the field the secant alone stands still on one end of the bracket
    #|    let share = select(0.5, gapBefore / (gapBefore - gapAfter), r == 0);
    #|    let middle = mix(before, after, share);
    #|    let uvMiddle = mix(uvBefore, uvAfter, share);
    #|    let gapMiddle = middle - textureSampleLevel(heightMap, heightSampler, uvMiddle, 0.0).r * uniforms.heightScale;
    #|    if (gapMiddle < 0.0) { before = middle; gapBefore = gapMiddle; uvBefore = uvMiddle; } else { after = middle; gapAfter = gapMiddle; uvAfter = uvMiddle; }
    #|  }
    #|  // the point above the field is the hit, so no hit starts under the surface it is lit from
    #|  return vec3f(uvBefore, before);
    #|}
    #|
    #|
    #|// whether the key light reaches a point of the height field: eight samples from
    #|// there up to the macro surface's plane, and the deepest that lies under the
    #|// field's own surface, against one sample's rise
    #|fn heightShadow(uv: vec2f, depth: f32, nGeo: vec3f, tangent: vec3f, bitangent: vec3f, tLen2: f32, bLen2: f32, worldPosition: vec3f) -> f32 {
    #|  let light = normalize(uniforms.lightPosition.xyz - worldPosition);
    #|  let lift = dot(light, nGeo);
    #|  if (lift <= 0.0) { return 1.0; }
    #|  let lightUv = vec2f(dot(light, tangent) / tLen2, dot(light, bitangent) / bLen2);
    #|  let rise = depth / (8.0 * lift);
    #|  var deepest = 0.0;
    #|  for (var j = 1; j <= 8; j = j + 1) {
    #|    let along = rise * f32(j);
    #|    let gap = (depth - along * lift) - textureSampleLevel(heightMap, heightSampler, uv + lightUv * along, 0.0).r * uniforms.heightScale;
    #|    deepest = max(deepest, gap);
    #|  }
    #|  return 1.0 - clamp(deepest / max(depth / 8.0, 1e-6), 0.0, 1.0);
    #|}
    #|
    #|
    #|// the far surface of the transmissive volumes at a pixel: zero where there is none
    #|fn farDepth(uv: vec2f) -> f32 {
    #|  let texel = vec2i(clamp(uv, vec2f(0.0), vec2f(0.999)) * uniforms.viewport.xy);
    #|  return transmissionDepth(textureLoad(backDepth, texel, 0));
    #|}
    #|// from the camera through a pixel, as far as one unit of view depth along its forward axis
    #|fn viewRay(uv: vec2f) -> vec3f {
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let ndc = vec2f(uv.x * 2.0 - 1.0, 1.0 - 2.0 * uv.y);
    #|  return forward + right * (ndc.x * uniforms.viewport.x / uniforms.viewport.y / uniforms.viewport.z) + up * (ndc.y / uniforms.viewport.z);
    #|}
    #|// the pixel a ray is seen at where it meets the scene behind it: it marches against
    #|// the scene's depth until it passes behind it; one that leaves the frame or outruns
    #|// the scene is read where it leaves
    #|fn sceneHit(origin: vec3f, dir: vec3f) -> vec2f {
    #|  var last = ssrUv(origin);
    #|  var behind = 0.0;
    #|  var ahead = 0.0;
    #|  var stride = 0.05;
    #|  var found = false;
    #|  for (var k = 0; k < 16; k = k + 1) {
    #|    ahead = behind + stride;
    #|    let probe = origin + dir * ahead;
    #|    let uv = ssrUv(probe);
    #|    if (uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) { break; }
    #|    last = uv;
    #|    if (ssrDepth(probe) >= ssrSceneDepth(uv)) { found = true; break; }
    #|    behind = ahead;
    #|    stride = stride * 1.4;
    #|  }
    #|  if (found) {
    #|    for (var r = 0; r < 4; r = r + 1) {
    #|      let middle = (behind + ahead) * 0.5;
    #|      let probe = origin + dir * middle;
    #|      let uv = ssrUv(probe);
    #|      if (ssrDepth(probe) >= ssrSceneDepth(uv)) { ahead = middle; last = uv; } else { behind = middle; }
    #|    }
    #|  }
    #|  return last;
    #|}
    #|// through a closed transmissive volume: the view ray bends into the surface, meets
    #|// the far surface and bends out again. x and y are where the leaving ray looks on
    #|// screen, z the path's length inside, w whether the volume closed around the ray;
    #|// where it did not (an open sheet, or the ray leaves the silhouette) it is one
    #|// interface: a look along the bent ray, and the scene's own depth says how thick
    #|fn refractThrough(world: vec3f, n: vec3f, v: vec3f) -> vec4f {
    #|  let inside = refract(-v, n, 1.0 / uniforms.ior);
    #|  var behind = 0.0;
    #|  var ahead = 0.0;
    #|  var stride = 0.04;
    #|  var found = false;
    #|  for (var k = 0; k < 16; k = k + 1) {
    #|    ahead = behind + stride;
    #|    let probe = world + inside * ahead;
    #|    let uv = ssrUv(probe);
    #|    let far = farDepth(uv);
    #|    if (far <= 0.0 || uv.x <= 0.0 || uv.x >= 1.0 || uv.y <= 0.0 || uv.y >= 1.0) { break; }
    #|    if (ssrDepth(probe) >= far) { found = true; break; }
    #|    behind = ahead;
    #|    stride = stride * 1.4;
    #|  }
    #|  if (found) {
    #|    for (var r = 0; r < 5; r = r + 1) {
    #|      let middle = (behind + ahead) * 0.5;
    #|      let probe = world + inside * middle;
    #|      if (ssrDepth(probe) >= farDepth(ssrUv(probe))) { ahead = middle; } else { behind = middle; }
    #|    }
    #|    // nearer than this, the far surface is the one the ray started on: an open sheet
    #|    found = ahead > 0.02;
    #|  }
    #|  if (found) {
    #|    let exitPoint = world + inside * ahead;
    #|    let uvExit = ssrUv(exitPoint);
    #|    // the far surface's own normal from its two neighbours, the entry normal's mirror where a neighbour lies outside
    #|    let texel = 1.0 / uniforms.viewport.xy;
    #|    let uvX = uvExit + vec2f(texel.x, 0.0);
    #|    let uvY = uvExit + vec2f(0.0, texel.y);
    #|    let depthX = farDepth(uvX);
    #|    let depthY = farDepth(uvY);
    #|    var outward = -n;
    #|    if (depthX > 0.0 && depthY > 0.0) {
    #|      let around = uniforms.cameraPosition.xyz + viewRay(uvExit) * farDepth(uvExit);
    #|      let sideX = uniforms.cameraPosition.xyz + viewRay(uvX) * depthX;
    #|      let sideY = uniforms.cameraPosition.xyz + viewRay(uvY) * depthY;
    #|      let across = normalize(cross(sideX - around, sideY - around));
    #|      outward = select(-across, across, dot(across, inside) >= 0.0);
    #|    }
    #|    var outDir = refract(inside, -outward, uniforms.ior);
    #|    if (dot(outDir, outDir) < 0.5) { outDir = inside; }
    #|    return vec4f(sceneHit(exitPoint, outDir), ahead, 1.0);
    #|  }
    #|  return vec4f(sceneHit(world, inside), 0.0, 0.0);
    #|}
    #|@fragment
    #|fn fragmentMain(input: VertexOutput) -> @location(0) vec4f {
    #|  var uv = input.uv;
    #|  var bumped = input.normal;
    #|  var hasBump = false;
    #|  var heightVisibility = 1.0;
    #|  if (uniforms.heightScale > 0.0) {
    #|    let nGeo = normalize(input.normal);
    #|    let dp1 = dpdx(input.worldPosition);
    #|    let dp2 = dpdy(input.worldPosition);
    #|    let duv1 = dpdx(input.uv);
    #|    let duv2 = dpdy(input.uv);
    #|    let jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
    #|    if (abs(jacobian) > 1e-8) {
    #|      let tangent = (dp1 * duv2.y - dp2 * duv1.y) / jacobian;
    #|      let bitangent = (dp2 * duv1.x - dp1 * duv2.x) / jacobian;
    #|      let toEye = uniforms.cameraPosition.xyz - input.worldPosition;
    #|      let tLen2 = max(dot(tangent, tangent), 1e-8);
    #|      let bLen2 = max(dot(bitangent, bitangent), 1e-8);
    #|      let looked = heightLookup(input.uv, nGeo, tangent, bitangent, tLen2, bLen2, toEye);
    #|      uv = looked.xy;
    #|      if (parallaxSearch && uniforms.parallaxOcclusion > 0.5) {
    #|        heightVisibility = heightShadow(uv, looked.z, nGeo, tangent, bitangent, tLen2, bLen2, input.worldPosition);
    #|      }
    #|      let texelStep = vec2f(1.0) / max(vec2f(textureDimensions(heightMap)), vec2f(1.0));
    #|      let hL = textureSampleLevel(heightMap, heightSampler, uv - vec2f(texelStep.x, 0.0), 0.0).r;
    #|      let hR = textureSampleLevel(heightMap, heightSampler, uv + vec2f(texelStep.x, 0.0), 0.0).r;
    #|      let hD = textureSampleLevel(heightMap, heightSampler, uv - vec2f(0.0, texelStep.y), 0.0).r;
    #|      let hU = textureSampleLevel(heightMap, heightSampler, uv + vec2f(0.0, texelStep.y), 0.0).r;
    #|      let dhdu = (hR - hL) / (2.0 * texelStep.x);
    #|      let dhdv = (hU - hD) / (2.0 * texelStep.y);
    #|      bumped = normalize(nGeo - (tangent / tLen2) * (dhdu * uniforms.heightScale) - (bitangent / bLen2) * (dhdv * uniforms.heightScale));
    #|      hasBump = true;
    #|    }
    #|  }
    #|  let n = select(
    #|    normalize(mix(input.normal, perturbNormal(normalize(input.normal), input.worldPosition, uv), uniforms.textureFlags.y)),
    #|    normalize(mix(bumped, perturbNormal(bumped, input.worldPosition, uv), uniforms.textureFlags.y)),
    #|    hasBump,
    #|  );
    #|  let v = normalize(uniforms.cameraPosition.xyz - input.worldPosition);
    #|  let patternBase = input.color * patternFactor(input.worldPosition, n, uniforms.pattern);
    #|  let texel = textureSample(baseTexture, baseSampler, uv);
    #|  var texelColour = pow(max(texel.rgb, vec3f(0.0)), vec3f(2.2));
    #|  if (uniforms.srgb > 0.5) {
    #|    texelColour = srgbToLinear(min(texel.rgb, vec3f(1.0)));
    #|  }
    #|  var base = patternBase * mix(vec3f(1.0), texelColour, uniforms.textureFlags.x) * mix(vec3f(1.0), vertexLight(input.vertexColour.rgb), uniforms.pattern.w);
    #|  let metallic = clamp(input.material.x * mix(1.0, textureSample(metallicTexture, metallicSampler, uv).b, uniforms.metallicFlag), 0.0, 1.0);
    #|  var roughness = clamp(input.material.y * mix(1.0, textureSample(roughnessTexture, roughnessSampler, uv).g, uniforms.textureFlags.z), 0.04, 1.0);
    #|  if (cutoutPass && uniforms.opacityMode > 1.5 && uniforms.opacityMode < 2.5 && uniforms.opacity * texel.a < 0.5) {
    #|    discard;
    #|  }
    #|  if (specularAA) {
    #|    let dndu = dpdx(n);
    #|    let dndv = dpdy(n);
    #|    let specVar = clamp(0.25 * (dot(dndu, dndu) + dot(dndv, dndv)), 0.0, 0.18);
    #|    roughness = sqrt(clamp(roughness * roughness + specVar, 0.0016, 1.0));
    #|  }
    #|  let emissive = input.material.z;
    #|  let clearcoat = input.material.w;
    #|  var foam = 0.0;
    #|  if (uniforms.pattern.x > 2.5) {
    #|    let geometry = normalize(input.normal);
    #|    foam = smoothstep(0.12, 0.4, 1.0 - geometry.y);
    #|    base = mix(base, vec3f(1.0), foam * 0.85);
    #|  }
    #|  let f0 = mix(vec3f(0.04 * uniforms.specular), base, metallic);
    #|  let l = normalize(uniforms.lightPosition.xyz - input.worldPosition);
    #|  let hv = v + l;
    #|  let h = select(normalize(hv), n, dot(hv, hv) < 1e-8);
    #|  let nDotL = max(dot(n, l), 0.0);
    #|  let nDotV = max(dot(n, v), 0.0);
    #|  var split = vec2f(0.0);
    #|  if (uniforms.brdf > 0.5) {
    #|    split = splitSum(roughness * roughness, nDotV);
    #|  }
    #|  let distanceToLight = length(uniforms.lightPosition.xyz - input.worldPosition);
    #|  let attenuation = 1.0 / max(1.0 + 0.12 * distanceToLight * distanceToLight, 0.001);
    #|  let radiance = uniforms.lightColor.xyz * 180.0 * attenuation;
    #|  var d: f32;
    #|  if (uniforms.toon.z > 0.0001) {
    #|    let dp1 = dpdx(input.worldPosition);
    #|    let dp2 = dpdy(input.worldPosition);
    #|    let duv1 = dpdx(input.uv);
    #|    let duv2 = dpdy(input.uv);
    #|    let jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
    #|    let upright = select(vec3f(0.0, 1.0, 0.0), vec3f(1.0, 0.0, 0.0), abs(n.y) > 0.9);
    #|    var tangent = normalize(cross(n, upright));
    #|    if (abs(jacobian) > 1e-8) {
    #|      tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) / jacobian);
    #|    }
    #|    if (!(dot(tangent, tangent) > 1e-8)) {
    #|      tangent = vec3f(1.0, 0.0, 0.0);
    #|    }
    #|    tangent = normalize(tangent - n * dot(tangent, n));
    #|    let bitangent = cross(n, tangent);
    #|    let turn = uniforms.toon.w;
    #|    let at = tangent * cos(turn) + bitangent * sin(turn);
    #|    let bt = cross(n, at);
    #|    let an = clamp(uniforms.toon.z, 0.0, 1.0);
    #|    let aa = max(roughness * roughness * (1.0 + an), 0.001);
    #|    let ab = max(roughness * roughness * (1.0 - an), 0.001);
    #|    let hT = dot(h, at);
    #|    let hB = dot(h, bt);
    #|    let hN = dot(n, h);
    #|    let denom = hT * hT / (aa * aa) + hB * hB / (ab * ab) + hN * hN;
    #|    d = 1.0 / max(3.14159265359 * aa * ab * denom * denom, 1e-12);
    #|  } else {
    #|    d = distributionGGX(n, h, roughness);
    #|  }
    #|  let g = geometrySmith(n, v, l, roughness);
    #|  let f = fresnelSchlick(max(dot(h, v), 0.0), f0);
    #|  var specular = (d * g * f) / max(4.0 * nDotV * nDotL, 0.001);
    #|  var kd = (vec3f(1.0) - f) * (1.0 - metallic);
    #|  if (uniforms.brdf > 0.5) {
    #|    specular = d * visibilityHeight(nDotV, nDotL, roughness * roughness) * f * multipleScattering(split, f0);
    #|    kd = (vec3f(1.0) - specularEnergy(split, f0)) * (1.0 - metallic);
    #|  }
    #|  var shadeDiffuse = nDotL;
    #|  var shadeSpecular = nDotL;
    #|  if (uniforms.toon.x > 0.5) {
    #|    let soft = max(uniforms.toon.y, 0.001);
    #|    var threshold = 0.5;
    #|    if (uniforms.shell.w > 0.5) {
    #|      let localLight = normalize(input.localLight);
    #|      let rampUv = vec2f(atan2(localLight.x, localLight.z) / 6.28318530718 + 0.5, clamp(localLight.y * 0.5 + 0.5, 0.0, 1.0));
    #|      let rampWidth = max(lightRamp[0], 1u);
    #|      let rampHeight = max(lightRamp[1], 1u);
    #|      let here = clamp(rampUv, vec2f(0.0), vec2f(0.999999)) * vec2f(f32(rampWidth), f32(rampHeight)) - vec2f(0.5);
    #|      let corner = floor(here);
    #|      let blend = here - corner;
    #|      var sum = 0.0;
    #|      for (var tap = 0; tap < 4; tap = tap + 1) {
    #|        let side = vec2i(tap & 1, tap >> 1);
    #|        let at = clamp(vec2i(corner) + side, vec2i(0), vec2i(i32(rampWidth), i32(rampHeight)) - vec2i(1));
    #|        let packed = lightRamp[2u + u32(at.y) * rampWidth + u32(at.x)];
    #|        let across = blend.x * f32(side.x) + (1.0 - blend.x) * f32(1 - side.x);
    #|        let rise = blend.y * f32(side.y) + (1.0 - blend.y) * f32(1 - side.y);
    #|        sum = sum + f32(packed & 0xFFu) / 255.0 * across * rise;
    #|      }
    #|      threshold = sum;
    #|    }
    #|    let edge0 = threshold - 0.5 * soft;
    #|    let edge1 = threshold + 0.5 * soft;
    #|    let spec0 = 0.9 - 0.5 * soft;
    #|    let spec1 = 0.9 + 0.5 * soft;
    #|    shadeDiffuse = smoothstep(edge0, edge1, nDotL);
    #|    shadeSpecular = smoothstep(spec0, spec1, max(dot(n, h), 0.0));
    #|  }
    #|  var direct: vec3f;
    #|  if (uniforms.toon.x > 0.5) {
    #|    direct = (kd * base / 3.14159265359 * shadeDiffuse + specular * shadeSpecular) * radiance;
    #|  } else {
    #|    direct = (kd * base / 3.14159265359 + boundedHighlight(specular, nDotL, f)) * radiance * nDotL;
    #|  }
    #|  if (uniforms.scatter > 0.0001 && uniforms.toon.x < 0.5) {
    #|    var wrap = clamp((dot(n, l) + 0.5 * uniforms.scatter) / (1.0 + 0.5 * uniforms.scatter), 0.0, 1.0);
    #|    if (uniforms.brdf > 0.5) {
    #|      wrap = clamp((dot(n, l) + 0.5 * uniforms.scatter) / (1.0 + uniforms.scatter), 0.0, 1.0);
    #|    }
    #|    let behind = clamp(dot(-l, v), 0.0, 1.0);
    #|    let behind2 = behind * behind;
    #|    direct += kd * base / 3.14159265359 * radiance * uniforms.scatter * (wrap - nDotL);
    #|    direct += base * (1.0 - metallic) / 3.14159265359 * radiance * uniforms.scatter * behind2 * behind2;
    #|  }
    #|  let clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1.0);
    #|  let clearcoatD = distributionGGX(n, h, clearcoatRoughness);
    #|  let clearcoatG = geometrySmith(n, v, l, clearcoatRoughness);
    #|  let clearcoatF = fresnelSchlick(max(dot(h, v), 0.0), vec3f(0.04));
    #|  let clearcoatSpecular = (clearcoatD * clearcoatG * clearcoatF) / max(4.0 * nDotV * nDotL, 0.001);
    #|  if (uniforms.brdf > 0.5) {
    #|    // the coat is a layer: it takes its Fresnel share from what is under it and gives its own lobe back
    #|    let coatF = clearcoatF * clearcoat;
    #|    direct = direct * (vec3f(1.0) - coatF) + clearcoatLobe(clearcoatD, coatF, max(dot(h, v), 0.0)) * radiance * nDotL;
    #|  } else {
    #|    direct += boundedHighlight(clearcoatSpecular, shadeSpecular * clearcoat, clearcoatF) * radiance * shadeSpecular * clearcoat;
    #|  }
    #|  // a surface the light does not reach has no direct light left to shade, and
    #|  // so no shadow to look up; the scatter terms are shaded with it and keep it
    #|  if (shadeDiffuse > 0.0 || shadeSpecular > 0.0 || (uniforms.scatter > 0.0001 && uniforms.toon.x < 0.5)) {
    #|    direct *= mix(0.25, 1.0, shadowFactor(input.shadowCoord, n, input.normal, l, input.position.xyz));
    #|    direct *= heightVisibility;
    #|  }
    #|  for (var i: i32 = 0; i < 3; i = i + 1) {
    #|    if (i >= i32(uniforms.fillCount)) {
    #|      break;
    #|    }
    #|    let fl = normalize(uniforms.fill[i].xyz - input.worldPosition);
    #|    let fillDistance = length(uniforms.fill[i].xyz - input.worldPosition);
    #|    let fillAttenuation = 1.0 / max(1.0 + 0.12 * fillDistance * fillDistance, 0.001);
    #|    var fillRadiance = uniforms.fillColor[i].xyz * 30.0 * fillAttenuation * uniforms.fill[i].w;
    #|    let fillNDotL = max(dot(n, fl), 0.0);
    #|    // the same for a lamp: no light on the surface, no shadow to look up
    #|    if (fillNDotL > 0.0 && uniforms.lampShadows > 0.0001) {
    #|      let drop = uniforms.fill[i].y - input.worldPosition.y;
    #|      let view = mat4x4f(uniforms.lampVP[i * 4], uniforms.lampVP[i * 4 + 1], uniforms.lampVP[i * 4 + 2], uniforms.lampVP[i * 4 + 3]);
    #|      let lampClip = view * vec4f(input.worldPosition + n * drop * 0.0219, 1.0);
    #|      let lampProjected = lampClip.xyz / lampClip.w * 0.5 + vec3f(0.5);
    #|      if (lampProjected.z < 1.0 && lampProjected.x > 0.0 && lampProjected.x < 1.0 && lampProjected.y > 0.0 && lampProjected.y < 1.0) {
    #|        let lampUv = vec2f(lampProjected.x, 1.0 - lampProjected.y);
    #|        var lampVisibility = 0.0;
    #|        for (var sx: i32 = -1; sx <= 1; sx = sx + 1) {
    #|          for (var sy: i32 = -1; sy <= 1; sy = sy + 1) {
    #|            lampVisibility += textureSampleCompareLevel(lampShadow, shadowSampler, lampUv + vec2f(f32(sx), f32(sy)) / 512.0, i, lampProjected.z - 0.0004);
    #|          }
    #|        }
    #|        fillRadiance = fillRadiance * mix(1.0, lampVisibility / 9.0, uniforms.lampShadows);
    #|      }
    #|    }
    #|    let fhv = v + fl;
    #|    let fh = select(normalize(fhv), n, dot(fhv, fhv) < 1e-8);
    #|    let fillD = distributionGGX(n, fh, roughness);
    #|    let fillG = geometrySmith(n, v, fl, roughness);
    #|    let fillF = fresnelSchlick(max(dot(fh, v), 0.0), f0);
    #|    var fillSpecular = boundedHighlight((fillD * fillG * fillF) / max(4.0 * nDotV * fillNDotL, 0.001), fillNDotL, fillF);
    #|    var fillKd = (vec3f(1.0) - fillF) * (1.0 - metallic);
    #|    if (uniforms.brdf > 0.5) {
    #|      fillSpecular = fillD * visibilityHeight(nDotV, fillNDotL, roughness * roughness) * fillF * multipleScattering(split, f0);
    #|      fillKd = (vec3f(1.0) - specularEnergy(split, f0)) * (1.0 - metallic);
    #|    }
    #|    let fillCoatD = distributionGGX(n, fh, clearcoatRoughness);
    #|    let fillCoatG = geometrySmith(n, v, fl, clearcoatRoughness);
    #|    let fillCoatF = fresnelSchlick(max(dot(fh, v), 0.0), vec3f(0.04));
    #|    let fillCoat = boundedHighlight((fillCoatD * fillCoatG * fillCoatF) / max(4.0 * nDotV * fillNDotL, 0.001), fillNDotL * clearcoat, fillCoatF);
    #|    if (uniforms.brdf > 0.5) {
    #|      let fillCoatLayer = fillCoatF * clearcoat;
    #|      direct = direct + ((fillKd * base / 3.14159265359 + fillSpecular) * (vec3f(1.0) - fillCoatLayer) + clearcoatLobe(fillCoatD, fillCoatLayer, max(dot(fh, v), 0.0))) * fillRadiance * fillNDotL;
    #|    } else {
    #|      direct = direct + (fillKd * base / 3.14159265359 + fillSpecular + fillCoat * clearcoat) * fillRadiance * fillNDotL;
    #|    }
    #|  }
    #|  let r = reflect(-v, n);
    #|  let sky = mix(uniforms.ambient.xyz * 0.6, uniforms.ambient.xyz * 1.4, smoothstep(-0.15, 0.65, r.y));
    #|  let ground = uniforms.ambient.xyz * 0.32;
    #|  var environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uniforms.ambient.w;
    #|  // a constant ambient light is one radiance from every direction
    #|  if (uniforms.skyModel > 1.5) {
    #|    environment = uniforms.ambient.xyz * uniforms.ambient.w;
    #|  }
    #|  if (uniforms.sky > 0.0001) {
    #|    let zenith = uniforms.ambient.xyz * vec3f(0.55, 0.72, 1.0);
    #|    let horizon = uniforms.ambient.xyz * 1.25;
    #|    let bounce = uniforms.ambient.xyz * vec3f(0.5, 0.4, 0.32);
    #|    let dome = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, r.y), 0.55));
    #|    let physical = mix(bounce, dome, smoothstep(-0.06, 0.05, r.y));
    #|    let sunglow = pow(max(dot(r, l), 0.0), 160.0);
    #|    environment = mix(environment, (physical + uniforms.lightColor.xyz * sunglow * 2.5) * uniforms.ambient.w, uniforms.sky);
    #|  }
    #|  var envAB = envBRDFApprox(roughness, nDotV);
    #|  if (uniforms.brdf > 0.5) {
    #|    envAB = split;
    #|  }
    #|  var fenv = clamp(f0 * envAB.x + vec3f(envAB.y), vec3f(0.0), vec3f(1.0));
    #|  if (uniforms.brdf > 0.5) {
    #|    fenv = specularEnergy(split, f0);
    #|  }
    #|  var diffuseLight = environment;
    #|  // the sky's table is read under the sky's model alone: a constant ambient light is one radiance
    #|  if (uniforms.skyModel > 0.5 && uniforms.skyModel < 1.5) {
    #|    let level = n.xz;
    #|    let toward = normalize((uniforms.lightPosition.xyz - uniforms.cameraPosition.xyz).xz + vec2f(1e-5, 0.0));
    #|    let phi = select(atan2(level.y * toward.x - level.x * toward.y, level.x * toward.x + level.y * toward.y), 0.0, length(level) <= 1e-4);
    #|    // the sky's seventeen columns are the atlas's first, the BRDF's the last thirty-two
    #|    let tableUv = vec2f((16.0 * (phi + 3.1415927) / 6.2831853 + 0.5) / 64.0, n.y * 0.5 + 0.5);
    #|    diffuseLight = textureSampleLevel(skyTable, sceneSampler, tableUv, 0.0).rgb * uniforms.skyScale;
    #|  }
    #|  if (sceneIndirect) {
    #|    // the scene's own light by normal, from the table the probe was integrated into,
    #|    // indexed by world azimuth and height: it takes the sky term's place by the share
    #|    // of the directions round this normal that found geometry
    #|    let indirectLevel = n.xz;
    #|    let indirectPhi = select(atan2(indirectLevel.y, indirectLevel.x), 0.0, length(indirectLevel) <= 1e-4);
    #|    let indirect = textureSampleLevel(sceneTable, sceneSampler, vec2f((16.0 * (indirectPhi + 3.1415927) / 6.2831853 + 0.5) / 17.0, n.y * 0.5 + 0.5), 0.0);
    #|    diffuseLight = mix(diffuseLight, indirect.rgb, indirect.a);
    #|  }
    #|  let screenOcclusion = mix(1.0, textureSampleLevel(aoTexture, sceneSampler, input.position.xy / uniforms.viewport.xy, 0.0).r, uniforms.aoStrength);
    #|  var occlusion = screenOcclusion;
    #|  if (uniforms.aoMapFlag > 0.5) {
    #|    occlusion = min(screenOcclusion, textureSample(aoMap, aoMapSampler, uv).r);
    #|  }
    #|  var diffuseAlbedo = base * (1.0 - metallic) * 0.65 * (vec3f(1.0) - fenv) * occlusion;
    #|  if (uniforms.brdf > 0.5) {
    #|    // the diffuse yields what the specular takes, and no empirical share on top
    #|    diffuseAlbedo = base * (1.0 - metallic) * (vec3f(1.0) - specularEnergy(split, f0)) * occlusion;
    #|  }
    #|  var ambient = environment * (diffuseAlbedo + fenv);
    #|  if (uniforms.skyModel > 0.5) {
    #|    ambient = diffuseLight * diffuseAlbedo + environment * fenv;
    #|  }
    #|  if (sceneIndirect) {
    #|    // the diffuse part reads the table, the specular one keeps the analytic sky
    #|    ambient = diffuseLight * diffuseAlbedo + environment * fenv;
    #|  }
    #|  if (uniforms.ssr > 0.0001 && roughness <= 0.6) {
    #|    let cone = ssrCone(input.worldPosition, normalize(input.normal), v, roughness, vec2f(input.position.x, uniforms.viewport.y - input.position.y));
    #|    // the scene the ray read already carries the exposure, and this colour is
    #|    // scaled by it below: the hit goes back to the exposure's own units
    #|    let carried = select(1.0, max(uniforms.viewport.w, 0.0001), uniforms.linear > 0.5);
    #|    let specularLight = mix(environment, cone.rgb / carried, clamp(uniforms.ssr * cone.a, 0.0, 1.0));
    #|    ambient = diffuseLight * diffuseAlbedo + specularLight * fenv;
    #|  }
    #|  if (uniforms.brdf > 0.5) {
    #|    if (clearcoat > 0.0001) {
    #|      // the coat over the ambient light: it dims what is under it twice for the specular and once for the diffuse
    #|      let coatEnv = specularEnergy(splitSum(clearcoatRoughness * clearcoatRoughness, nDotV), vec3f(0.04)) * clearcoat;
    #|      let under = ambient - diffuseLight * diffuseAlbedo;
    #|      ambient = diffuseLight * diffuseAlbedo * (vec3f(1.0) - coatEnv) + under * (vec3f(1.0) - coatEnv) * (vec3f(1.0) - coatEnv) + environment * coatEnv;
    #|    }
    #|  } else {
    #|    let clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
    #|    ambient += environment * clamp(vec3f(0.04) * clearcoatAB.x + vec3f(clearcoatAB.y), vec3f(0.0), vec3f(1.0)) * clearcoat;
    #|  }
    #|  var emissiveTexel = textureSample(emissiveTexture, emissiveSampler, uv).rgb;
    #|  if (uniforms.srgb > 0.5) {
    #|    emissiveTexel = srgbToLinear(min(emissiveTexel, vec3f(1.0)));
    #|  }
    #|  let emission = mix(base, emissiveTexel, uniforms.textureFlags.w);
    #|  var color = direct + ambient + emission * emissive * 2.0;
    #|  if (uniforms.fog.x > 0.0001) {
    #|    // aerial perspective: exponential in view depth toward the sky colour along the
    #|    // view ray, the sky background's own model, so far geometry dissolves into the sky
    #|    let viewDepth = length(uniforms.cameraPosition.xyz - input.worldPosition);
    #|    let amount = uniforms.fog.x * (1.0 - exp(-viewDepth / max(uniforms.fog.y, 0.001)));
    #|    let dir = normalize(input.worldPosition - uniforms.cameraPosition.xyz);
    #|    let sunDir = normalize(uniforms.lightPosition.xyz - uniforms.cameraPosition.xyz);
    #|    let sunAlign = max(dot(dir, sunDir), 0.0);
    #|    let lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
    #|    let warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-clamp(dir.y, 0.0, 1.0) * 3.0), 0.0, 1.0);
    #|    let amb = uniforms.ambient.xyz * uniforms.ambient.w;
    #|    let horizon = mix(amb * 1.45 + vec3f(0.18, 0.24, 0.34), uniforms.lightColor.xyz * 1.15, warmMix);
    #|    let zenith = amb * vec3f(0.28, 0.50, 1.18);
    #|    let hazeColour = mix(horizon, zenith, pow(clamp(dir.y, 0.0, 1.0), 0.48)) + uniforms.lightColor.xyz * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0));
    #|    color = mix(color, hazeColour, amount);
    #|  } else {
    #|    let fog = smoothstep(24.0, 90.0, length(uniforms.cameraPosition.xyz - input.worldPosition));
    #|    color = mix(color, uniforms.ambient.xyz * 0.06, fog);
    #|  }
    #|  let exposed = min(color * uniforms.viewport.w, vec3f(60000.0));
    #|  var surface = select(toSrgb(acesFilm(exposed)), exposed, uniforms.linear > 0.5);
    #|  if (uniforms.transmission > 0.0001) {
    #|    let offset = vec2f(n.x, -n.y) * uniforms.transmission * 24.0 / uniforms.viewport.xy;
    #|    var sceneUv = clamp(input.position.xy / uniforms.viewport.xy + offset, vec2f(0.001), vec2f(0.999));
    #|    let fragmentDepth = transmissionDepth(input.position.z);
    #|    let depthTexel = vec2i(sceneUv * uniforms.viewport.xy);
    #|    let behindDepth = transmissionDepth(textureLoad(sceneDepth, depthTexel, 0));
    #|    var thickness = clamp(behindDepth - fragmentDepth, 0.0, 16.0);
    #|    if (refractive) {
    #|      // a closed volume bends the ray in, through its own thickness, and out again
    #|      let through = refractThrough(input.worldPosition, n, v);
    #|      sceneUv = clamp(through.xy, vec2f(0.001), vec2f(0.999));
    #|      if (through.w > 0.5) { thickness = through.z; }
    #|    }
    #|    let transmittance = exp(-uniforms.absorption * thickness * (vec3f(1.0) - base));
    #|    var tinted = textureSample(sceneTexture, sceneSampler, sceneUv).rgb * mix(vec3f(1.0), base, 0.35) * transmittance;
    #|    if (refractive) {
    #|      // what the medium stops and scatters back out, lit as the surface itself is
    #|      tinted = tinted + (vec3f(1.0) - transmittance) * uniforms.scatter * diffuseLight * base;
    #|    }
    #|    var weight = uniforms.transmission * 0.85;
    #|    if (foam > 0.0) {
    #|      weight = weight * (1.0 - foam * 0.8);
    #|    }
    #|    if (uniforms.sky > 0.0001) {
    #|      let fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
    #|      weight = weight * (1.0 - fresnel * uniforms.sky);
    #|    }
    #|    surface = mix(surface, tinted, weight);
    #|  }
    #|  var outOpacity = uniforms.opacity;
    #|  if (shellPass && (uniforms.shell.x > 0.0001 || uniforms.shell.y > 0.0001)) {
    #|    // front-facing by outward geometric normal: independent of triangle winding, removes
    #|    // double blending on closed transparent shells and aligns smoothly with mu -> 0 at the limb
    #|    let mu = dot(normalize(input.normal), v);
    #|    if (mu <= 0.0) { discard; }
    #|    let m = clamp(mu, 0.0, 1.0);
    #|    let e = uniforms.shell.x;
    #|    let r = uniforms.shell.y;
    #|    var peak = 1.0;
    #|    if (e > 0.0001 && r > 0.0001) {
    #|      let muStar = e / (e + r);
    #|      peak = pow(muStar, e) * pow(1.0 - muStar, r);
    #|    }
    #|    let edgeTerm = select(1.0, select(pow(max(m, 1e-6), e), 0.0, m <= 1e-5), e > 0.0001);
    #|    let rimTerm = select(1.0, select(pow(max(1.0 - m, 1e-6), r), 0.0, 1.0 - m <= 1e-5), r > 0.0001);
    #|    outOpacity = outOpacity * clamp(edgeTerm * rimTerm / max(peak, 1e-6), 0.0, 1.0);
    #|  }
    #|  if (uniforms.opacityMode > 2.5) {
    #|    return vec4f(surface * outOpacity, 1.0);
    #|  }
    #|  return vec4f(surface, outOpacity);
    #|}
    #|
  head +
  "\n\n" +
  uniform_struct_to("Uniforms", "brdf") +
  "\n\n" +
  SRGB_DECODE_WGSL +
  "\n\n" +
  ENERGY_WGSL +
  "\n\n" +
  passes
}

///|
const SHADOW_SHADER : String =
  #|
  #|struct ShadowUniforms {
  #|  lightVP: mat4x4f,
  #|  boneBase: f32,
  #|};
  #|@group(0) @binding(0) var<uniform> uniforms: ShadowUniforms;
  #|@group(0) @binding(1) var<storage, read> palette: array<vec4f>;
  #|struct VertexInput {
  #|  @location(0) position: vec3f,
  #|  @location(3) model0: vec4f,
  #|  @location(4) model1: vec4f,
  #|  @location(5) model2: vec4f,
  #|  @location(6) model3: vec4f,
  #|  @location(11) bones: vec4u,
  #|  @location(12) weights: vec4f,
  #|};
  #|fn boneAt(slot: i32) -> mat4x4f {
  #|  let word = slot * 4;
  #|  return mat4x4f(palette[word], palette[word + 1], palette[word + 2], palette[word + 3]);
  #|}
  #|fn skinMatrix(base: i32, bones: vec4u, weights: vec4f) -> mat4x4f {
  #|  let total = max(dot(weights, vec4f(1.0)), 1e-6);
  #|  var skin = mat4x4f();
  #|  for (var corner = 0u; corner < 4u; corner = corner + 1u) {
  #|    let weight = weights[corner] / total;
  #|    if (weight > 0.0) {
  #|      skin = skin + boneAt(base + i32(bones[corner])) * weight;
  #|    }
  #|  }
  #|  return skin;
  #|}
  #|@vertex
  #|fn shadowMain(input: VertexInput) -> @builtin(position) vec4f {
  #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
  #|  var position = input.position;
  #|  if (uniforms.boneBase >= 0.0) {
  #|    let skin = skinMatrix(i32(uniforms.boneBase), input.bones, input.weights);
  #|    position = (skin * vec4f(input.position, 1.0)).xyz;
  #|  }
  #|  let world = (model * vec4f(position, 1.0)).xyz;
  #|  let clip = uniforms.lightVP * vec4f(world, 1.0);
  #|  return vec4f(clip.xy, clip.z * 0.5 + clip.w * 0.5, clip.w);
  #|}
  #|

///|
// The reflection parameters of a glossy opaque surface, in a module of their own so
// that the main shader stays byte for byte what it was: what the reflection trace
// needs to send a ray, and what the pass after it needs to put the ray's colour
// where the analytic sky stood. The vertex stage projects the way the depth
// pre-pass does, without the still path's jitter, so a fragment meets exactly the
// depth the pre-pass wrote for its texel

///|
// the scene's indirect light as a table, with the convention of the sky's: sixteen
// azimuths round the light and thirty-two heights, a cell to a direction. A cell takes
// sixteen cosine-weighted directions round its own normal (a fixed spiral, so there is no
// noise) and reads the probe at them; the colour is what the probe shows where it shows
// anything, the exposure it carries divided out, and the alpha the share of the directions
// that found geometry. The main shader reads the table where it reads the sky's. The
// probe's sampling is the volume module's, once more: the wgsl check compiles every
// constant on its own
const SCENE_TABLE_SHADER : String =
  #|struct PostVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|  @location(0) uv: vec2f,
  #|}
  #|
  #|struct Config {
  #|  probeTexel: f32,
  #|  exposure: f32,
  #|  pad0: f32,
  #|  pad1: f32,
  #|};
  #|
  #|@group(0) @binding(0) var probeTexture: texture_2d<f32>;
  #|@group(0) @binding(1) var probeSampler: sampler;
  #|@group(1) @binding(0) var<uniform> config: Config;
  #|
  #|@vertex
  #|fn postVertex(@builtin(vertex_index) index: u32) -> PostVertexOutput {
  #|  let p = vec2f(f32((index << 1) & 2), f32(index & 2));
  #|  var output: PostVertexOutput;
  #|  output.position = vec4f(p * 2.0 - 1.0, 0.0, 1.0);
  #|  output.uv = p;
  #|  return output;
  #|}
  #|
  #|const PROBE_A = vec3f(0.57735026919, 0.57735026919, 0.57735026919);
  #|const PROBE_B = vec3f(0.70710678118, -0.70710678118, 0.0);
  #|const PROBE_C = vec3f(0.40824829046, 0.40824829046, -0.81649658093);
  #|
  #|fn probeSample(d: vec3f) -> vec4f {
  #|  let a = dot(d, PROBE_A);
  #|  let b = dot(d, PROBE_B);
  #|  let c = dot(d, PROBE_C);
  #|  let aa = abs(a);
  #|  let ab = abs(b);
  #|  let ac = abs(c);
  #|  var n = PROBE_A * sign(a);
  #|  var face = select(1.0, 0.0, a > 0.0);
  #|  if (ab > aa && ab >= ac) {
  #|    n = PROBE_B * sign(b);
  #|    face = select(3.0, 2.0, b > 0.0);
  #|  } else if (ac > aa) {
  #|    n = PROBE_C * sign(c);
  #|    face = select(5.0, 4.0, c > 0.0);
  #|  }
  #|  let right = normalize(cross(n, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, n);
  #|  let slope = vec2f(dot(d, right), dot(d, up)) / max(dot(d, n), 1e-4);
  #|  let texel = config.probeTexel;
  #|  let uv = clamp(vec2f(0.5) + 0.5 * slope, vec2f(texel), vec2f(1.0 - texel));
  #|  let atlas = vec2f((face % 3.0 + uv.x) / 3.0, (floor(face / 3.0) + 1.0 - uv.y) / 2.0);
  #|  return textureSampleLevel(probeTexture, probeSampler, atlas, 0.0);
  #|}
  #|
  #|@fragment
  #|fn sceneTableMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  // a render target's first row is its top, and the table is read by height from the bottom
  #|  let height = 1.0 - input.uv.y * 2.0;
  #|  let around = sqrt(max(1.0 - height * height, 0.0));
  #|  let azimuth = (input.uv.x * 17.0 - 0.5) * 6.28318530718 / 16.0 - 3.14159265359;
  #|  let n = vec3f(around * cos(azimuth), height, around * sin(azimuth));
  #|  let reference = select(vec3f(0.0, 1.0, 0.0), vec3f(1.0, 0.0, 0.0), abs(n.y) > 0.9);
  #|  let tangent = normalize(cross(reference, n));
  #|  let bitangent = cross(n, tangent);
  #|  var sum = vec3f(0.0);
  #|  var covered = 0.0;
  #|  for (var i = 0; i < 16; i++) {
  #|    let fi = f32(i);
  #|    let cosine = sqrt((fi + 0.5) / 16.0);
  #|    let sine = sqrt(1.0 - cosine * cosine);
  #|    let angle = fi * 2.39996323;
  #|    let direction = tangent * (sine * cos(angle)) + bitangent * (sine * sin(angle)) + n * cosine;
  #|    let scene = probeSample(direction);
  #|    if (scene.a > 1e-4) {
  #|      sum = sum + scene.rgb / scene.a * (1.0 / 16.0);
  #|      covered = covered + 1.0 / 16.0;
  #|    }
  #|  }
  #|  return vec4f(sum / max(covered, 1e-4) / max(config.exposure, 1e-4), covered);
  #|}

///|
fn param_shader() -> String {
  let passes : String =
    #|@group(0) @binding(0) var<uniform> uniforms: Uniforms;
    #|@group(0) @binding(3) var baseTexture: texture_2d<f32>;
    #|@group(0) @binding(4) var baseSampler: sampler;
    #|@group(0) @binding(5) var normalTexture: texture_2d<f32>;
    #|@group(0) @binding(6) var normalSampler: sampler;
    #|@group(0) @binding(7) var roughnessTexture: texture_2d<f32>;
    #|@group(0) @binding(8) var roughnessSampler: sampler;
    #|@group(0) @binding(11) var metallicTexture: texture_2d<f32>;
    #|@group(0) @binding(12) var metallicSampler: sampler;
    #|@group(0) @binding(21) var heightMap: texture_2d<f32>;
    #|@group(0) @binding(22) var heightSampler: sampler;
    #|@group(0) @binding(23) var<storage, read> palette: array<vec4f>;
    #|
    #|struct VertexInput {
    #|  @location(0) position: vec3f,
    #|  @location(1) normal: vec3f,
    #|  @location(2) uv: vec2f,
    #|  @location(3) model0: vec4f,
    #|  @location(4) model1: vec4f,
    #|  @location(5) model2: vec4f,
    #|  @location(6) model3: vec4f,
    #|  @location(7) normal0: vec3f,
    #|  @location(8) normal1: vec3f,
    #|  @location(9) normal2: vec3f,
    #|  @location(10) colour: vec4f,
    #|  @location(11) bones: vec4u,
    #|  @location(12) weights: vec4f,
    #|};
    #|
    #|struct ParamVertexOutput {
    #|  @builtin(position) position: vec4f,
    #|  @location(0) worldPosition: vec3f,
    #|  @location(1) normal: vec3f,
    #|  @location(2) color: vec3f,
    #|  @location(3) material: vec4f,
    #|  @location(4) uv: vec2f,
    #|  @location(5) vertexColour: vec4f,
    #|};
    #|
    #|fn boneAt(slot: i32) -> mat4x4f {
    #|  let word = slot * 4;
    #|  return mat4x4f(palette[word], palette[word + 1], palette[word + 2], palette[word + 3]);
    #|}
    #|
    #|fn skinMatrix(base: i32, bones: vec4u, weights: vec4f) -> mat4x4f {
    #|  let total = max(dot(weights, vec4f(1.0)), 1e-6);
    #|  var skin = mat4x4f();
    #|  for (var corner = 0u; corner < 4u; corner = corner + 1u) {
    #|    let weight = weights[corner] / total;
    #|    if (weight > 0.0) {
    #|      skin = skin + boneAt(base + i32(bones[corner])) * weight;
    #|    }
    #|  }
    #|  return skin;
    #|}
    #|
    #|@vertex
    #|fn paramVertex(input: VertexInput) -> ParamVertexOutput {
    #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
    #|  let normalMatrix = mat3x3f(input.normal0, input.normal1, input.normal2);
    #|  var position = input.position;
    #|  var normal = input.normal;
    #|  if (uniforms.pattern.z >= 0.0) {
    #|    let skin = skinMatrix(i32(uniforms.pattern.z), input.bones, input.weights);
    #|    position = (skin * vec4f(input.position, 1.0)).xyz;
    #|    normal = mat3x3f(skin[0].xyz, skin[1].xyz, skin[2].xyz) * input.normal;
    #|  }
    #|  let world = (model * vec4f(position, 1.0)).xyz;
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let relative = world - uniforms.cameraPosition.xyz;
    #|  let cameraX = dot(relative, right);
    #|  let cameraY = dot(relative, up);
    #|  let cameraZ = dot(relative, forward);
    #|  let aspect = uniforms.viewport.x / uniforms.viewport.y;
    #|  let near = 0.05;
    #|  let far = 200.0;
    #|  let depth = (far / (far - near)) * cameraZ - (far * near / (far - near));
    #|  var output: ParamVertexOutput;
    #|  output.position = vec4f(cameraX * uniforms.viewport.z / aspect, cameraY * uniforms.viewport.z, depth, cameraZ);
    #|  // the depth pre-pass reaches the same depth by other arithmetic, and a fragment
    #|  // must not lose to its own depth by a rounding step: it is moved a touch nearer,
    #|  // about a millimetre at five units, and still loses to anything further in front
    #|  output.position.z = output.position.z - output.position.w * 2.0e-6;
    #|  output.worldPosition = world;
    #|  output.normal = normalMatrix * normal;
    #|  output.color = uniforms.color.xyz;
    #|  output.vertexColour = input.colour;
    #|  output.material = uniforms.material;
    #|  output.uv = input.uv * uniforms.uvTransform.xy + uniforms.uvTransform.zw;
    #|  return output;
    #|}
    #|
    #|
    #|fn patternFactor(position: vec3f, normal: vec3f, pattern: vec4f) -> f32 {
    #|  if (pattern.x < 0.5) { return 1.0; }
    #|  if (pattern.x > 2.5) { return 1.0; }
    #|  let p = position * pattern.y;
    #|  let n = abs(normal);
    #|  var uv: vec2f;
    #|  if (n.y >= n.x && n.y >= n.z) { uv = p.xz; } else if (n.x >= n.z) { uv = p.yz; } else { uv = p.xy; }
    #|  if (pattern.x < 1.5) {
    #|    let cell = floor(uv);
    #|    let parity = (cell.x + cell.y) - floor((cell.x + cell.y) * 0.5) * 2.0;
    #|    return select(1.0, 0.58, parity < 1.0);
    #|  }
    #|  let f = fract(uv);
    #|  let edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
    #|  return mix(0.32, 1.0, smoothstep(0.0, 0.09, edge));
    #|}
    #|
    #|fn perturbNormal(normal: vec3f, worldPosition: vec3f, uv: vec2f) -> vec3f {
    #|  let mapped = textureSample(normalTexture, normalSampler, uv).xyz * 2.0 - vec3f(1.0);
    #|  let dp1 = dpdx(worldPosition);
    #|  let dp2 = dpdy(worldPosition);
    #|  let duv1 = dpdx(uv);
    #|  let duv2 = dpdy(uv);
    #|  let determinant = duv1.x * duv2.y - duv2.x * duv1.y;
    #|  if (abs(determinant) < 0.0000001) { return normal; }
    #|  // each cross product runs along its map axis times the determinant, whose sign is the
    #|  // screen's (the frame buffer's y runs downward here and upward in GL): without the sign
    #|  // a map mirrored on screen, or one read through GL, has its relief lit inside out
    #|  let side = select(-1.0, 1.0, determinant > 0.0);
    #|  let tangent = normalize((dp1 * duv2.y - dp2 * duv1.y) * side);
    #|  let bitangent = normalize((-dp1 * duv2.x + dp2 * duv1.x) * side);
    #|  return normalize(tangent * mapped.x + bitangent * mapped.y + normal * mapped.z);
    #|}
    #|
    #|struct ParamOutput {
    #|  @location(0) material: vec4f,
    #|  @location(1) frame: vec4f,
    #|  @location(2) shading: vec4f,
    #|  @location(3) kept: f32,
    #|};
    #|
    #|// the surface read the way fragmentMain reads it, down to f0 and roughness, so the
    #|// trace's cone is the one its specular term would have drawn; the frame carries the
    #|// vertex normal the ray leaves along and the surface's distance from the camera,
    #|// the shading the view ray reflected about the shaded normal, which is where the
    #|// analytic sky is read, and that normal's dot with the view; the last output is the
    #|// share of its own shading a transmissive surface keeps, and zero for an opaque one
    #|// the height map is a volume under the macro surface, and a ray that reads it
    #|// meets the field's own surface first: with parallax occlusion on the ray sinks a
    #|// texel of the way at a time until its depth passes the map's height, a secant
    #|// step and three bisections find where it passed, and every lookup reads the
    #|// hit; off, one
    #|// step keeps the map's height at the macro point
    #|
    #|fn heightLookup(uv: vec2f, nGeo: vec3f, tangent: vec3f, bitangent: vec3f, tLen2: f32, bLen2: f32, toEye: vec3f) -> vec3f {
    #|  let facing = max(dot(toEye, nGeo), 0.05);
    #|  let height = textureSampleLevel(heightMap, heightSampler, uv, 0.0).r * uniforms.heightScale;
    #|  let slide = (toEye - nGeo * facing) * (height / facing);
    #|  let shifted = uv - vec2f(dot(slide, tangent) / tLen2, dot(slide, bitangent) / bLen2);
    #|  if (uniforms.parallaxOcclusion < 0.5) { return vec3f(shifted, height); }
    #|  if (height <= 0.0) { return vec3f(uv, 0.0); }
    #|  let eye = normalize(toEye);
    #|  let slope = max(dot(eye, nGeo), 0.05);
    #|  let eyeUv = vec2f(dot(eye, tangent) / tLen2, dot(eye, bitangent) / bLen2);
    #|  let texelStep = vec2f(1.0) / max(vec2f(textureDimensions(heightMap)), vec2f(1.0));
    #|  let travel = max(abs(eyeUv.x) / texelStep.x, abs(eyeUv.y) / texelStep.y) * uniforms.heightScale / slope;
    #|  let samples = i32(clamp(ceil(travel), 8.0, 32.0));
    #|  let stride = uniforms.heightScale / f32(samples);
    #|  var before = 0.0;
    #|  var gapBefore = -height;
    #|  var after = stride;
    #|  var gapAfter = 0.0;
    #|  var crossed = false;
    #|  for (var k = 1; k <= 32; k = k + 1) {
    #|    if (k > samples) { break; }
    #|    after = stride * f32(k);
    #|    gapAfter = after - textureSampleLevel(heightMap, heightSampler, uv - eyeUv * (after / slope), 0.0).r * uniforms.heightScale;
    #|    if (gapAfter >= 0.0) { crossed = true; break; }
    #|    before = after;
    #|    gapBefore = gapAfter;
    #|  }
    #|  if (!crossed) { return vec3f(uv - eyeUv * (uniforms.heightScale / slope), uniforms.heightScale); }
    #|  var uvBefore = uv - eyeUv * (before / slope);
    #|  var uvAfter = uv - eyeUv * (after / slope);
    #|  for (var r = 0; r < 4; r = r + 1) {
    #|    // a secant step first (the root of a linear field in one go), then three of bisection: where the
    #|    // ray grazes the field the secant alone stands still on one end of the bracket
    #|    let share = select(0.5, gapBefore / (gapBefore - gapAfter), r == 0);
    #|    let middle = mix(before, after, share);
    #|    let uvMiddle = mix(uvBefore, uvAfter, share);
    #|    let gapMiddle = middle - textureSampleLevel(heightMap, heightSampler, uvMiddle, 0.0).r * uniforms.heightScale;
    #|    if (gapMiddle < 0.0) { before = middle; gapBefore = gapMiddle; uvBefore = uvMiddle; } else { after = middle; gapAfter = gapMiddle; uvAfter = uvMiddle; }
    #|  }
    #|  // the point above the field is the hit, so no hit starts under the surface it is lit from
    #|  return vec3f(uvBefore, before);
    #|}
    #|
    #|
    #|@fragment
    #|fn paramMain(input: ParamVertexOutput) -> ParamOutput {
    #|  var uv = input.uv;
    #|  var bumped = input.normal;
    #|  var hasBump = false;
    #|  if (uniforms.heightScale > 0.0) {
    #|    let nGeo = normalize(input.normal);
    #|    let dp1 = dpdx(input.worldPosition);
    #|    let dp2 = dpdy(input.worldPosition);
    #|    let duv1 = dpdx(input.uv);
    #|    let duv2 = dpdy(input.uv);
    #|    let jacobian = duv1.x * duv2.y - duv1.y * duv2.x;
    #|    if (abs(jacobian) > 1e-8) {
    #|      let tangent = (dp1 * duv2.y - dp2 * duv1.y) / jacobian;
    #|      let bitangent = (dp2 * duv1.x - dp1 * duv2.x) / jacobian;
    #|      let toEye = uniforms.cameraPosition.xyz - input.worldPosition;
    #|      let tLen2 = max(dot(tangent, tangent), 1e-8);
    #|      let bLen2 = max(dot(bitangent, bitangent), 1e-8);
    #|      let looked = heightLookup(input.uv, nGeo, tangent, bitangent, tLen2, bLen2, toEye);
    #|      uv = looked.xy;
    #|      let texelStep = vec2f(1.0) / max(vec2f(textureDimensions(heightMap)), vec2f(1.0));
    #|      let hL = textureSampleLevel(heightMap, heightSampler, uv - vec2f(texelStep.x, 0.0), 0.0).r;
    #|      let hR = textureSampleLevel(heightMap, heightSampler, uv + vec2f(texelStep.x, 0.0), 0.0).r;
    #|      let hD = textureSampleLevel(heightMap, heightSampler, uv - vec2f(0.0, texelStep.y), 0.0).r;
    #|      let hU = textureSampleLevel(heightMap, heightSampler, uv + vec2f(0.0, texelStep.y), 0.0).r;
    #|      let dhdu = (hR - hL) / (2.0 * texelStep.x);
    #|      let dhdv = (hU - hD) / (2.0 * texelStep.y);
    #|      bumped = normalize(nGeo - (tangent / tLen2) * (dhdu * uniforms.heightScale) - (bitangent / bLen2) * (dhdv * uniforms.heightScale));
    #|      hasBump = true;
    #|    }
    #|  }
    #|  let n = select(
    #|    normalize(mix(input.normal, perturbNormal(normalize(input.normal), input.worldPosition, uv), uniforms.textureFlags.y)),
    #|    normalize(mix(bumped, perturbNormal(bumped, input.worldPosition, uv), uniforms.textureFlags.y)),
    #|    hasBump,
    #|  );
    #|  let v = normalize(uniforms.cameraPosition.xyz - input.worldPosition);
    #|  let patternBase = input.color * patternFactor(input.worldPosition, n, uniforms.pattern);
    #|  let texel = textureSample(baseTexture, baseSampler, uv);
    #|  var texelColour = pow(max(texel.rgb, vec3f(0.0)), vec3f(2.2));
    #|  if (uniforms.srgb > 0.5) {
    #|    texelColour = srgbToLinear(min(texel.rgb, vec3f(1.0)));
    #|  }
    #|  var base = patternBase * mix(vec3f(1.0), texelColour, uniforms.textureFlags.x) * mix(vec3f(1.0), vertexLight(input.vertexColour.rgb), uniforms.pattern.w);
    #|  let metallic = clamp(input.material.x * mix(1.0, textureSample(metallicTexture, metallicSampler, uv).b, uniforms.metallicFlag), 0.0, 1.0);
    #|  let roughness = clamp(input.material.y * mix(1.0, textureSample(roughnessTexture, roughnessSampler, uv).g, uniforms.textureFlags.z), 0.04, 1.0);
    #|  if (uniforms.opacityMode > 1.5 && uniforms.opacityMode < 2.5 && uniforms.opacity * texel.a < 0.5) {
    #|    discard;
    #|  }
    #|  var foam = 0.0;
    #|  if (uniforms.pattern.x > 2.5) {
    #|    let geometry = normalize(input.normal);
    #|    foam = smoothstep(0.12, 0.4, 1.0 - geometry.y);
    #|    base = mix(base, vec3f(1.0), foam * 0.85);
    #|  }
    #|  let f0 = mix(vec3f(0.04 * uniforms.specular), base, metallic);
    #|  let through = uniforms.transmission > 0.0001;
    #|  // a transmissive surface mixes its own shading with the scene behind it, and its
    #|  // reflection with it: what is left of the shading is the weight of the main shader
    #|  // read the same way, taken from one
    #|  var weight = uniforms.transmission * 0.85;
    #|  if (foam > 0.0) {
    #|    weight = weight * (1.0 - foam * 0.8);
    #|  }
    #|  if (uniforms.sky > 0.0001) {
    #|    let fresnel = 0.02 + 0.98 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
    #|    weight = weight * (1.0 - fresnel * uniforms.sky);
    #|  }
    #|  var output: ParamOutput;
    #|  output.material = vec4f(f0, roughness);
    #|  output.frame = vec4f(normalize(input.normal), length(uniforms.cameraPosition.xyz - input.worldPosition));
    #|  // the dot with the view sits two higher on a transmissive surface, which is how
    #|  // the two replacements tell the surfaces apart
    #|  output.shading = vec4f(reflect(-v, n), max(dot(n, v), 0.0) + select(0.0, 2.0, through));
    #|  output.kept = select(0.0, 1.0 - weight, through);
    #|  return output;
    #|}
    #|
  uniform_struct_to("Uniforms", "srgb") +
  "\n\n" +
  SRGB_DECODE_WGSL +
  "\n\n" +
  passes
}

///|
extern "js" fn webgpu_create_ffi(
  canvas : JsValue,
  build : (JsValue, JsValue, JsValue) -> JsValue,
) -> JsPromise[JsValue] =
  #| async (canvas, build) => {
  #|   if (!navigator.gpu) return null;
  #|   const adapter = await navigator.gpu.requestAdapter({ powerPreference: "high-performance" });
  #|   if (!adapter) return null;
  #|   const device = await adapter.requestDevice();
  #|   device.pushErrorScope("validation");
  #|   try {
  #|     const renderer = build(canvas, adapter, device);
  #|     const error = await device.popErrorScope();
  #|     if (error) {
  #|       device.destroy();
  #|       throw new Error(`WebGPU initialization failed: ${error.message}`);
  #|     }
  #|     return renderer;
  #|   } catch (error) {
  #|     try { await device.popErrorScope(); } catch {}
  #|     device.destroy();
  #|     throw error;
  #|   }
  #| }

///|
extern "js" fn gpu_canvas_context(canvas : JsValue) -> JsValue =
  #| (canvas) => canvas.getContext("webgpu")

///|
extern "js" fn gpu_preferred_format() -> String =
  #| () => navigator.gpu.getPreferredCanvasFormat()

///|
extern "js" fn gpu_configure(
  context : GpuContext,
  device : GpuDevice,
  format : String,
) -> Unit =
  #| (context, device, format) => context.configure({ device, format, alphaMode: "opaque", usage: 0x10 | 0x02 })

///|
extern "js" fn gpu_create_shader_module(
  device : GpuDevice,
  code : String,
) -> GpuShaderModule =
  #| (device, code) => device.createShaderModule({ code })

///|
extern "js" fn gpu_create_buffer(
  device : GpuDevice,
  size : Int32,
  usage : Int32,
) -> GpuBuffer =
  #| (device, size, usage) => device.createBuffer({ size, usage })

///|
extern "js" fn gpu_queue_write_buffer_float(
  device : GpuDevice,
  buffer : GpuBuffer,
  offset : Int32,
  data : JsFloat32Array,
) -> Unit =
  #| (device, buffer, offset, data) => device.queue.writeBuffer(buffer, offset, data)

///|
extern "js" fn gpu_queue_write_buffer_u32(
  device : GpuDevice,
  buffer : GpuBuffer,
  offset : Int32,
  data : JsUint32Array,
) -> Unit =
  #| (device, buffer, offset, data) => device.queue.writeBuffer(buffer, offset, data)

///|
extern "js" fn gpu_create_texture(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  format : String,
  sample_count : Int32,
  usage : Int32,
) -> GpuTexture =
  #| (device, width, height, format, sampleCount, usage) => {
  #|   const descriptor = { size: [width, height], format };
  #|   if (sampleCount !== 1) descriptor.sampleCount = sampleCount;
  #|   descriptor.usage = usage;
  #|   return device.createTexture(descriptor);
  #| }

///|
extern "js" fn gpu_texture_view(texture : GpuTexture) -> GpuTextureView =
  #| (texture) => texture.createView()

///|
extern "js" fn gpu_create_texture_layers(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  layers : Int32,
  format : String,
  usage : Int32,
) -> GpuTexture =
  #| (device, width, height, layers, format, usage) => device.createTexture({ size: [width, height, layers], format, usage })

///|
extern "js" fn gpu_texture_view_layer(
  texture : GpuTexture,
  layer : Int32,
) -> GpuTextureView =
  #| (texture, layer) => texture.createView({ dimension: "2d", baseArrayLayer: layer, arrayLayerCount: 1 })

///|
extern "js" fn gpu_texture_destroy(texture : GpuTexture) -> Unit =
  #| (texture) => texture.destroy()

///|
extern "js" fn gpu_create_sampler(device : GpuDevice) -> GpuSampler =
  #| (device) => device.createSampler({ compare: "less-equal", magFilter: "nearest", minFilter: "nearest" })

///|
extern "js" fn gpu_queue_write_texture_level(
  device : GpuDevice,
  texture : GpuTexture,
  level : Int32,
  width : Int32,
  height : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (device, texture, level, width, height, pixels) => {
  #|   const bytesPerRow = 256 * Math.ceil(width * 4 / 256);
  #|   let data = pixels;
  #|   if (bytesPerRow !== width * 4 && height > 1) {
  #|     data = new Uint8Array(bytesPerRow * height);
  #|     for (let row = 0; row < height; row += 1) data.set(pixels.subarray(row * width * 4, (row + 1) * width * 4), row * bytesPerRow);
  #|   }
  #|   device.queue.writeTexture({ texture, mipLevel: level }, data, { bytesPerRow, rowsPerImage: height }, [width, height, 1]);
  #| }

///|
extern "js" fn gpu_create_texture_3d(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  depth : Int32,
  format : String,
  usage : Int32,
) -> GpuTexture =
  #| (device, width, height, depth, format, usage) => device.createTexture({ size: [width, height, depth], format, usage, dimension: "3d" })

///|
extern "js" fn gpu_queue_write_texture_3d(
  device : GpuDevice,
  texture : GpuTexture,
  width : Int32,
  height : Int32,
  depth : Int32,
  bytes_per_pixel : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (device, texture, width, height, depth, bytesPerPixel, pixels) => {
  #|   const rowBytes = width * bytesPerPixel;
  #|   const bytesPerRow = 256 * Math.ceil(rowBytes / 256);
  #|   let data = pixels;
  #|   if (bytesPerRow !== rowBytes) {
  #|     data = new Uint8Array(bytesPerRow * height * depth);
  #|     for (let layer = 0; layer < depth; layer += 1) {
  #|       for (let row = 0; row < height; row += 1) {
  #|         const from = (layer * height + row) * rowBytes;
  #|         data.set(pixels.subarray(from, from + rowBytes), layer * height * bytesPerRow + row * bytesPerRow);
  #|       }
  #|     }
  #|   }
  #|   device.queue.writeTexture({ texture }, data, { bytesPerRow, rowsPerImage: height }, [width, height, depth]);
  #| }

///|
extern "js" fn gpu_create_texture_mipmapped(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  usage : Int32,
  mip_levels : Int32,
) -> GpuTexture =
  #| (device, width, height, usage, mipLevels) => device.createTexture({ size: [width, height], format: "rgba8unorm", usage, mipLevelCount: mipLevels })

///|
extern "js" fn gpu_create_sampler_filtered(
  device : GpuDevice,
  wrap : Int32,
  filter : Int32,
) -> GpuSampler =
  #| (device, wrap, filter) => device.createSampler({ addressModeU: wrap === 1 ? "clamp-to-edge" : "repeat", addressModeV: wrap === 1 ? "clamp-to-edge" : "repeat", addressModeW: wrap === 1 ? "clamp-to-edge" : "repeat", magFilter: filter === 0 ? "nearest" : "linear", minFilter: filter === 0 ? "nearest" : "linear", mipmapFilter: filter === 0 ? "nearest" : "linear" })

///|
extern "js" fn gpu_create_sampler_anisotropic(
  device : GpuDevice,
  wrap : Int32,
  filter : Int32,
  anisotropy : Int32,
) -> GpuSampler =
  #| (device, wrap, filter, anisotropy) => {
  #|   const descriptor = { addressModeU: wrap === 1 ? "clamp-to-edge" : "repeat", addressModeV: wrap === 1 ? "clamp-to-edge" : "repeat", magFilter: filter === 0 ? "nearest" : "linear", minFilter: filter === 0 ? "nearest" : "linear", mipmapFilter: filter === 0 ? "nearest" : "linear" };
  #|   if (anisotropy > 1) descriptor.maxAnisotropy = anisotropy;
  #|   return device.createSampler(descriptor);
  #| }

///|
extern "js" fn gpu_create_render_pipeline(
  device : GpuDevice,
  descriptor : JsObject,
) -> GpuRenderPipeline =
  #| (device, descriptor) => device.createRenderPipeline(descriptor)

///|
extern "js" fn gpu_pipeline_bind_group_layout(
  pipeline : GpuRenderPipeline,
  index : Int32,
) -> GpuBindGroupLayout =
  #| (pipeline, index) => pipeline.getBindGroupLayout(index)

///|
extern "js" fn gpu_create_pipeline_layout(
  device : GpuDevice,
  descriptor : JsObject,
) -> GpuPipelineLayout =
  #| (device, descriptor) => device.createPipelineLayout(descriptor)

///|
extern "js" fn gpu_create_bind_group_layout(
  device : GpuDevice,
  descriptor : JsObject,
) -> GpuBindGroupLayout =
  #| (device, descriptor) => device.createBindGroupLayout(descriptor)

///|
extern "js" fn gpu_create_bind_group(
  device : GpuDevice,
  descriptor : JsObject,
) -> GpuBindGroup =
  #| (device, descriptor) => device.createBindGroup(descriptor)

///|
extern "js" fn gpu_create_command_encoder(
  device : GpuDevice,
) -> GpuCommandEncoder =
  #| (device) => device.createCommandEncoder()

///|
extern "js" fn gpu_copy_texture_to_texture(
  encoder : GpuCommandEncoder,
  source : JsValue,
  destination : JsValue,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (encoder, source, destination, width, height) => encoder.copyTextureToTexture({ texture: source }, { texture: destination }, [width, height, 1])

///|
extern "js" fn gpu_copy_texture_region(
  encoder : GpuCommandEncoder,
  source : JsValue,
  destination : JsValue,
  x : Int32,
  y : Int32,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (encoder, source, destination, x, y, width, height) => encoder.copyTextureToTexture({ texture: source }, { texture: destination, origin: [x, y, 0] }, [width, height, 1])

///|
extern "js" fn gpu_encoder_finish(
  encoder : GpuCommandEncoder,
) -> GpuCommandBuffer =
  #| (encoder) => encoder.finish()

///|
extern "js" fn gpu_begin_render_pass(
  encoder : GpuCommandEncoder,
  descriptor : JsObject,
) -> GpuRenderPassEncoder =
  #| (encoder, descriptor) => encoder.beginRenderPass(descriptor)

///|
extern "js" fn gpu_pass_set_pipeline(
  pass : GpuRenderPassEncoder,
  pipeline : GpuRenderPipeline,
) -> Unit =
  #| (pass, pipeline) => pass.setPipeline(pipeline)

///|
extern "js" fn gpu_pass_set_bind_group(
  pass : GpuRenderPassEncoder,
  index : Int32,
  group : GpuBindGroup,
) -> Unit =
  #| (pass, index, group) => pass.setBindGroup(index, group)

///|
extern "js" fn gpu_pass_set_bind_group_at(
  pass : GpuRenderPassEncoder,
  index : Int32,
  group : GpuBindGroup,
  offset : Int32,
) -> Unit =
  #| (pass, index, group, offset) => pass.setBindGroup(index, group, [offset])

///|
extern "js" fn gpu_pass_set_viewport(
  pass : GpuRenderPassEncoder,
  x : Float,
  y : Float,
  width : Float,
  height : Float,
) -> Unit =
  #| (pass, x, y, width, height) => pass.setViewport(x, y, width, height, 0, 1)

///|
extern "js" fn gpu_pass_set_vertex_buffer(
  pass : GpuRenderPassEncoder,
  slot : Int32,
  buffer : GpuBuffer,
) -> Unit =
  #| (pass, slot, buffer) => pass.setVertexBuffer(slot, buffer)

///|
extern "js" fn gpu_pass_set_index_buffer(
  pass : GpuRenderPassEncoder,
  buffer : GpuBuffer,
  format : String,
) -> Unit =
  #| (pass, buffer, format) => pass.setIndexBuffer(buffer, format)

///|
extern "js" fn gpu_pass_draw_indexed_instanced(
  pass : GpuRenderPassEncoder,
  count : Int32,
  instance_count : Int32,
) -> Unit =
  #| (pass, count, instanceCount) => pass.drawIndexed(count, instanceCount)

///|
extern "js" fn gpu_pass_draw(
  pass : GpuRenderPassEncoder,
  count : Int32,
) -> Unit =
  #| (pass, count) => pass.draw(count)

///|
extern "js" fn gpu_pass_draw_instanced(
  pass : GpuRenderPassEncoder,
  count : Int32,
  instance_count : Int32,
) -> Unit =
  #| (pass, count, instanceCount) => pass.draw(count, instanceCount)

///|
extern "js" fn gpu_buffer_destroy(buffer : GpuBuffer) -> Unit =
  #| (buffer) => buffer.destroy()

///|
extern "js" fn gpu_pass_end(pass : GpuRenderPassEncoder) -> Unit =
  #| (pass) => pass.end()

///|
extern "js" fn gpu_current_texture_view(context : GpuContext) -> GpuTextureView =
  #| (context) => context.getCurrentTexture().createView()

///|
extern "js" fn gpu_queue_submit(device : GpuDevice, buffers : JsArray) -> Unit =
  #| (device, buffers) => device.queue.submit(buffers)

///|
extern "js" fn gpu_queue_done(device : GpuDevice) -> JsPromise[JsValue] =
  #| (device) => device.queue.onSubmittedWorkDone()

///|
extern "js" fn gpu_frame_done(device : GpuDevice, done : () -> Unit) -> Unit =
  #| (device, done) => device.queue.onSubmittedWorkDone().then(() => done())

///|
fn line_shader() -> String {
  let passes : String =
    #|@group(0) @binding(0) var<uniform> uniforms: Uniforms;
    #|
    #|struct LineVertexInput {
    #|  @location(0) position: vec3f,
    #|  @location(1) other: vec3f,
    #|  @location(2) uv: vec2f,
    #|  @location(3) model0: vec4f,
    #|  @location(4) model1: vec4f,
    #|  @location(5) model2: vec4f,
    #|  @location(6) model3: vec4f,
    #|  @location(7) normal0: vec3f,
    #|  @location(8) normal1: vec3f,
    #|  @location(9) normal2: vec3f,
    #|  @location(10) colour: vec4f,
    #|  @location(11) bones: vec4u,
    #|  @location(12) weights: vec4f,
    #|};
    #|
    #|struct LineVertexOutput {
    #|  @builtin(position) position: vec4f,
    #|  @location(0) vertexColour: vec4f,
    #|};
    #|
    #|@vertex
    #|fn vertexMain(input: LineVertexInput) -> LineVertexOutput {
    #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
    #|  let worldP = (model * vec4f(input.position, 1.0)).xyz;
    #|  let worldQ = (model * vec4f(input.other, 1.0)).xyz;
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let relP = worldP - uniforms.cameraPosition.xyz;
    #|  let relQ = worldQ - uniforms.cameraPosition.xyz;
    #|  var camP = vec3f(dot(relP, right), dot(relP, up), dot(relP, forward));
    #|  var camQ = vec3f(dot(relQ, right), dot(relQ, up), dot(relQ, forward));
    #|  let nearPlane = 0.05;
    #|  let farPlane = 200.0;
    #|  var output: LineVertexOutput;
    #|  output.vertexColour = input.colour;
    #|  if (camP.z < nearPlane && camQ.z < nearPlane) {
    #|    output.position = vec4f(0.0, 0.0, 2.0, 1.0);
    #|    return output;
    #|  }
    #|  if (camP.z < nearPlane) {
    #|    let alpha = (nearPlane - camP.z) / max(camQ.z - camP.z, 1e-6);
    #|    camP = mix(camP, camQ, alpha);
    #|  } else if (camQ.z < nearPlane) {
    #|    let alpha = (nearPlane - camQ.z) / max(camP.z - camQ.z, 1e-6);
    #|    camQ = mix(camQ, camP, alpha);
    #|  }
    #|  let aspect = uniforms.viewport.x / uniforms.viewport.y;
    #|  let focal = uniforms.viewport.z;
    #|  let depthP = (farPlane / (farPlane - nearPlane)) * camP.z - (farPlane * nearPlane / (farPlane - nearPlane));
    #|  let depthQ = (farPlane / (farPlane - nearPlane)) * camQ.z - (farPlane * nearPlane / (farPlane - nearPlane));
    #|  let shiftP = uniforms.jitter.xy * 2.0 / uniforms.viewport.xy * camP.z + uniforms.lens.xy * (camP.z - uniforms.lens.z) * focal / uniforms.lens.z * vec2f(1.0 / aspect, 1.0);
    #|  let shiftQ = uniforms.jitter.xy * 2.0 / uniforms.viewport.xy * camQ.z + uniforms.lens.xy * (camQ.z - uniforms.lens.z) * focal / uniforms.lens.z * vec2f(1.0 / aspect, 1.0);
    #|  var clipP = vec4f(camP.x * focal / aspect + shiftP.x, camP.y * focal + shiftP.y, depthP, camP.z);
    #|  let clipQ = vec4f(camQ.x * focal / aspect + shiftQ.x, camQ.y * focal + shiftQ.y, depthQ, camQ.z);
    #|  let screenP = (clipP.xy / clipP.w) * (0.5 * uniforms.viewport.xy);
    #|  let screenQ = (clipQ.xy / clipQ.w) * (0.5 * uniforms.viewport.xy);
    #|  let diff = screenQ - screenP;
    #|  let segLen = length(diff);
    #|  let dir = select(vec2f(1.0, 0.0), diff / segLen, segLen > 1e-4);
    #|  let perp = vec2f(-dir.y, dir.x);
    #|  let widthPx = max(uniforms.shell.z, 0.5);
    #|  clipP = vec4f(clipP.xy + perp * (input.uv.y * widthPx / uniforms.viewport.xy) * clipP.w, clipP.z, clipP.w);
    #|  output.position = clipP;
    #|  return output;
    #|}
    #|
    #|fn lineAcesFilm(x: vec3f) -> vec3f {
    #|  let a = 2.51;
    #|  let b = 0.03;
    #|  let c = 2.43;
    #|  let d = 0.59;
    #|  let e = 0.14;
    #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + 0.0001), vec3f(0.0), vec3f(1.0));
    #|}
    #|
    #|fn lineToSrgb(value: vec3f) -> vec3f {
    #|  let low = value * 12.92;
    #|  let high = 1.055 * pow(max(value, vec3f(0.0)), vec3f(1.0 / 2.4)) - 0.055;
    #|  return select(high, low, value <= vec3f(0.0031308));
    #|}
    #|
    #|@fragment
    #|fn fragmentMain(input: LineVertexOutput) -> @location(0) vec4f {
    #|  if (uniforms.opacityMode > 1.5 && uniforms.opacityMode < 2.5 && uniforms.opacity < 0.5) {
    #|    discard;
    #|  }
    #|  let base = uniforms.color.xyz * mix(vec3f(1.0), vertexLight(input.vertexColour.rgb), uniforms.pattern.w);
    #|  let lit = base * (1.0 + uniforms.material.z) * uniforms.viewport.w;
    #|  let surface = select(lineToSrgb(lineAcesFilm(lit)), lit, uniforms.linear > 0.5);
    #|  if (uniforms.opacityMode > 2.5) {
    #|    return vec4f(surface * uniforms.opacity, 1.0);
    #|  }
    #|  let alpha = select(uniforms.opacity, 1.0, uniforms.opacityMode > 0.5 && uniforms.opacityMode < 1.5);
    #|  return vec4f(surface, alpha);
    #|}
  uniform_struct_to("Uniforms", "srgb") +
  "\n\n" +
  SRGB_DECODE_WGSL +
  "\n\n" +
  passes
}

///|
// the outlined shell: the same position and skin as the main vertex stage,
// moved outward along the projected normal by a constant number of pixels.
// The move scales with view depth so the perspective divide keeps it constant;
// the pipeline draws front faces culled, so only the back of the shell remains.
fn outline_shader() -> String {
  let passes : String =
    #|@group(0) @binding(0) var<uniform> uniforms: OutlineUniforms;
    #|@group(0) @binding(23) var<storage, read> palette: array<vec4f>;
    #|@group(0) @binding(24) var outlineMask: texture_depth_2d;
    #|
    #|struct VertexInput {
    #|  @location(0) position: vec3f,
    #|  @location(1) normal: vec3f,
    #|  @location(2) uv: vec2f,
    #|  @location(3) model0: vec4f,
    #|  @location(4) model1: vec4f,
    #|  @location(5) model2: vec4f,
    #|  @location(6) model3: vec4f,
    #|  @location(7) normal0: vec3f,
    #|  @location(8) normal1: vec3f,
    #|  @location(9) normal2: vec3f,
    #|  @location(10) colour: vec4f,
    #|  @location(11) bones: vec4u,
    #|  @location(12) weights: vec4f,
    #|};
    #|
    #|fn outlineBoneAt(slot: i32) -> mat4x4f {
    #|  let word = slot * 4;
    #|  return mat4x4f(palette[word], palette[word + 1], palette[word + 2], palette[word + 3]);
    #|}
    #|
    #|fn outlineSkin(base: i32, bones: vec4u, weights: vec4f) -> mat4x4f {
    #|  let total = max(dot(weights, vec4f(1.0)), 1e-6);
    #|  var skin = mat4x4f();
    #|  for (var corner = 0u; corner < 4u; corner = corner + 1u) {
    #|    let weight = weights[corner] / total;
    #|    if (weight > 0.0) {
    #|      skin = skin + outlineBoneAt(base + i32(bones[corner])) * weight;
    #|    }
    #|  }
    #|  return skin;
    #|}
    #|
    #|@vertex
    #|fn outlineVertex(input: VertexInput) -> @builtin(position) vec4f {
    #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
    #|  let normalMatrix = mat3x3f(input.normal0, input.normal1, input.normal2);
    #|  var position = input.position;
    #|  var normal = input.normal;
    #|  if (uniforms.pattern.z >= 0.0) {
    #|    let skin = outlineSkin(i32(uniforms.pattern.z), input.bones, input.weights);
    #|    position = (skin * vec4f(input.position, 1.0)).xyz;
    #|    normal = mat3x3f(skin[0].xyz, skin[1].xyz, skin[2].xyz) * input.normal;
    #|  }
    #|  let world = (model * vec4f(position, 1.0)).xyz;
    #|  let normalWorld = normalize(normalMatrix * normal);
    #|  let forward = normalize(uniforms.cameraTarget.xyz - uniforms.cameraPosition.xyz);
    #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
    #|  let up = cross(right, forward);
    #|  let relative = world - uniforms.cameraPosition.xyz;
    #|  let cameraX = dot(relative, right);
    #|  let cameraY = dot(relative, up);
    #|  let cameraZ = dot(relative, forward);
    #|  let aspect = uniforms.viewport.x / uniforms.viewport.y;
    #|  let near = 0.05;
    #|  let far = 200.0;
    #|  let depth = (far / (far - near)) * cameraZ - (far * near / (far - near));
    #|  var clip = vec4f(cameraX * uniforms.viewport.z / aspect, cameraY * uniforms.viewport.z, depth, cameraZ);
    #|  let screenNormal = vec2f(dot(normalWorld, right), dot(normalWorld, up));
    #|  let lengthNormal = length(screenNormal);
    #|  if (lengthNormal > 1e-5 && cameraZ > 0.0) {
    #|    let direction = screenNormal / lengthNormal;
    #|    clip = vec4f(clip.xy + direction * vec2f(2.0 * uniforms.outline.x / uniforms.pixels.x, 2.0 * uniforms.outline.x / uniforms.pixels.y) * cameraZ, clip.z, clip.w);
    #|  }
    #|  return clip;
    #|}
    #|
    #|fn outlineAcesFilm(x: vec3f) -> vec3f {
    #|  let a = 2.51;
    #|  let b = 0.03;
    #|  let c = 2.43;
    #|  let d = 0.59;
    #|  let e = 0.14;
    #|  return clamp((x * (a * x + b)) / (x * (a * x + b) + c * (e * x + d) + vec3f(0.0001)), vec3f(0.0), vec3f(1.0));
    #|}
    #|fn outlineToSrgb(value: vec3f) -> vec3f {
    #|  let low = value * 12.92;
    #|  let high = 1.055 * pow(max(value, vec3f(0.0)), vec3f(1.0 / 2.4)) - 0.055;
    #|  return select(high, low, value <= vec3f(0.0031308));
    #|}
    #|
    #|override linearPass: bool = false;
    #|@fragment
    #|fn outlineFragment(@builtin(position) position: vec4f) -> @location(0) vec4f {
    #|  if (uniforms.pixels.z > 0.5) {
    #|    let mask = textureLoad(outlineMask, vec2i(position.xy), 0);
    #|    if (mask < position.z - 0.00001) {
    #|      discard;
    #|    }
    #|  }
    #|  let lit = uniforms.outline.yzw * uniforms.viewport.w;
    #|  let surface = select(outlineToSrgb(outlineAcesFilm(lit)), lit, linearPass);
    #|  return vec4f(surface, 1.0);
    #|}
  uniform_struct("OutlineUniforms", [
    "cameraPosition", "cameraTarget", "viewport", "pattern", "jitter", "lens", "outline",
    "pixels",
  ]) +
  "\n\n" +
  passes
}
