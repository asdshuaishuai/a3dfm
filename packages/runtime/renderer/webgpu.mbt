///|
#external
priv type GpuDevice

///|
#external
priv type GpuContext

///|
#external
priv type GpuTexture

///|
#external
priv type GpuTextureView

///|
#external
priv type GpuSampler

///|
#external
priv type GpuShaderModule

///|
#external
priv type GpuRenderPipeline

///|
#external
priv type GpuBindGroupLayout

///|
#external
priv type GpuPipelineLayout

///|
#external
priv type GpuBuffer

///|
#external
priv type GpuBindGroup

///|
#external
priv type GpuCommandEncoder

///|
#external
priv type GpuCommandBuffer

///|
#external
priv type GpuRenderPassEncoder

///|
const SHADER : String =
  #|
  #|// compiled into a pipeline only where a draw shades a transmissive surface with refraction
  #|// on: the pipeline's constant says so, and every other pipeline holds none of the search
  #|override refractive: bool = false;
  #|// the same for the scene's indirect light: read from the probe's table where the sky's is
  #|override sceneIndirect: bool = false;
  #|
  #|struct Uniforms {
  #|  position: vec4f,
  #|  scale: vec4f,
  #|  rotation: vec4f,
  #|  color: vec4f,
  #|  cameraPosition: vec4f,
  #|  cameraTarget: vec4f,
  #|  lightPosition: vec4f,
  #|  lightColor: vec4f,
  #|  viewport: vec4f,
  #|  material: vec4f,
  #|  pattern: vec4f,
  #|  ambient: vec4f,
  #|  lightVP: mat4x4f,
  #|  textureFlags: vec4f,
  #|  uvTransform: vec4f,
  #|  metallicFlag: f32,
  #|  opacity: f32,
  #|  transmission: f32,
  #|  model: mat4x4f,
  #|  normalMatrix: mat3x3f,
  #|  sky: f32,
  #|  absorption: f32,
  #|  shadowSoftness: f32,
  #|  fill: array<vec4f, 3>,
  #|  fillColor: array<vec4f, 3>,
  #|  fillCount: f32,
  #|  ssr: f32,
  #|  linear: f32,
  #|  skyModel: f32,
  #|  skyScale: f32,
  #|  lampShadows: f32,
  #|  aoStrength: f32,
  #|  lampVP: array<vec4f, 12>,
  #|  specular: f32,
  #|  opacityMode: f32,
  #|  heightScale: f32,
  #|  aoMapFlag: f32,
  #|  jitter: vec4f,
  #|  lens: vec4f,
  #|  fog: vec4f,
  #|  scatter: f32,
  #|  fieldShadowOn: f32,
  #|  parallaxOcclusion: f32,
  #|  shell: vec4f,
  #|};
  #|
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
  #|  return a2 / max(3.14159265359 * denom * denom, 0.0001);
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
  #|  let tangent = normalize(dp1 * duv2.y - dp2 * duv1.y);
  #|  let bitangent = normalize(-dp1 * duv2.x + dp2 * duv1.x);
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
  #|  let inside = refract(-v, n, 1.0 / 1.5);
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
  #|    var outDir = refract(inside, -outward, 1.5);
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
  #|      if (uniforms.parallaxOcclusion > 0.5) {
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
  #|  if (uniforms.opacityMode > 1.5 && uniforms.opacity * texel.a < 0.5) { discard; }
  #|  var base = patternBase * mix(vec3f(1.0), pow(max(texel.rgb, vec3f(0.0)), vec3f(2.2)), uniforms.textureFlags.x) * mix(vec3f(1.0), input.vertexColour.rgb, uniforms.pattern.w);
  #|  let metallic = clamp(input.material.x * mix(1.0, textureSample(metallicTexture, metallicSampler, uv).b, uniforms.metallicFlag), 0.0, 1.0);
  #|  let roughness = clamp(input.material.y * mix(1.0, textureSample(roughnessTexture, roughnessSampler, uv).g, uniforms.textureFlags.z), 0.04, 1.0);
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
  #|  let distanceToLight = length(uniforms.lightPosition.xyz - input.worldPosition);
  #|  let attenuation = 1.0 / max(1.0 + 0.12 * distanceToLight * distanceToLight, 0.001);
  #|  let radiance = uniforms.lightColor.xyz * 180.0 * attenuation;
  #|  let d = distributionGGX(n, h, roughness);
  #|  let g = geometrySmith(n, v, l, roughness);
  #|  let f = fresnelSchlick(max(dot(h, v), 0.0), f0);
  #|  let specular = (d * g * f) / max(4.0 * nDotV * nDotL, 0.001);
  #|  let kd = (vec3f(1.0) - f) * (1.0 - metallic);
  #|  var direct = (kd * base / 3.14159265359 + specular) * radiance * nDotL;
  #|  if (uniforms.scatter > 0.0001) {
  #|    let wrap = clamp((dot(n, l) + 0.5 * uniforms.scatter) / (1.0 + 0.5 * uniforms.scatter), 0.0, 1.0);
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
  #|  direct += clearcoatSpecular * radiance * nDotL * clearcoat;
  #|  // a surface the light does not reach has no direct light left to shade, and
  #|  // so no shadow to look up; the scatter terms are shaded with it and keep it
  #|  if (nDotL > 0.0 || uniforms.scatter > 0.0001) {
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
  #|    let fillRadiance = uniforms.fillColor[i].xyz * 30.0 * fillAttenuation * uniforms.fill[i].w;
  #|    let fillNDotL = max(dot(n, fl), 0.0);
  #|    var fillShadow = 1.0;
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
  #|        fillShadow = mix(1.0, lampVisibility / 9.0, uniforms.lampShadows);
  #|      }
  #|    }
  #|    let fhv = v + fl;
  #|    let fh = select(normalize(fhv), n, dot(fhv, fhv) < 1e-8);
  #|    let fillD = distributionGGX(n, fh, roughness);
  #|    let fillG = geometrySmith(n, v, fl, roughness);
  #|    let fillF = fresnelSchlick(max(dot(fh, v), 0.0), f0);
  #|    let fillSpecular = (fillD * fillG * fillF) / max(4.0 * nDotV * fillNDotL, 0.001);
  #|    let fillKd = (vec3f(1.0) - fillF) * (1.0 - metallic);
  #|    let fillCoatD = distributionGGX(n, fh, clearcoatRoughness);
  #|    let fillCoatG = geometrySmith(n, v, fl, clearcoatRoughness);
  #|    let fillCoatF = fresnelSchlick(max(dot(fh, v), 0.0), vec3f(0.04));
  #|    let fillCoat = (fillCoatD * fillCoatG * fillCoatF) / max(4.0 * nDotV * fillNDotL, 0.001);
  #|    direct = direct + (fillKd * base / 3.14159265359 + fillSpecular + fillCoat * clearcoat) * fillRadiance * fillNDotL * fillShadow;
  #|  }
  #|  let r = reflect(-v, n);
  #|  let sky = mix(uniforms.ambient.xyz * 0.6, uniforms.ambient.xyz * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  let ground = uniforms.ambient.xyz * 0.32;
  #|  var environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uniforms.ambient.w;
  #|  if (uniforms.sky > 0.0001) {
  #|    let zenith = uniforms.ambient.xyz * vec3f(0.55, 0.72, 1.0);
  #|    let horizon = uniforms.ambient.xyz * 1.25;
  #|    let bounce = uniforms.ambient.xyz * vec3f(0.5, 0.4, 0.32);
  #|    let dome = mix(horizon, zenith, pow(smoothstep(0.0, 1.0, r.y), 0.55));
  #|    let physical = mix(bounce, dome, smoothstep(-0.06, 0.05, r.y));
  #|    let sunglow = pow(max(dot(r, l), 0.0), 160.0);
  #|    environment = mix(environment, (physical + uniforms.lightColor.xyz * sunglow * 2.5) * uniforms.ambient.w, uniforms.sky);
  #|  }
  #|  let envAB = envBRDFApprox(roughness, nDotV);
  #|  let fenv = clamp(f0 * envAB.x + vec3f(envAB.y), vec3f(0.0), vec3f(1.0));
  #|  var diffuseLight = environment;
  #|  if (uniforms.skyModel > 0.5) {
  #|    let level = n.xz;
  #|    let toward = normalize((uniforms.lightPosition.xyz - uniforms.cameraPosition.xyz).xz + vec2f(1e-5, 0.0));
  #|    let phi = select(atan2(level.y * toward.x - level.x * toward.y, level.x * toward.x + level.y * toward.y), 0.0, length(level) <= 1e-4);
  #|    let tableUv = vec2f((16.0 * (phi + 3.1415927) / 6.2831853 + 0.5) / 17.0, n.y * 0.5 + 0.5);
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
  #|  let diffuseAlbedo = base * (1.0 - metallic) * 0.65 * (vec3f(1.0) - fenv) * occlusion;
  #|  var ambient = environment * (diffuseAlbedo + fenv);
  #|  if (uniforms.skyModel > 0.5) {
  #|    ambient = diffuseLight * diffuseAlbedo + environment * fenv;
  #|  }
  #|  if (sceneIndirect) {
  #|    // the diffuse part reads the table, the specular one keeps the analytic sky
  #|    ambient = diffuseLight * diffuseAlbedo + environment * fenv;
  #|  }
  #|  if (uniforms.ssr > 0.0001 && roughness < 0.7) {
  #|    let cone = ssrCone(input.worldPosition, normalize(input.normal), v, roughness, vec2f(input.position.x, uniforms.viewport.y - input.position.y));
  #|    // the scene the ray read already carries the exposure, and this colour is
  #|    // scaled by it below: the hit goes back to the exposure's own units
  #|    let carried = select(1.0, max(uniforms.viewport.w, 0.0001), uniforms.linear > 0.5);
  #|    let specularLight = mix(environment, cone.rgb / carried, clamp(uniforms.ssr * cone.a, 0.0, 1.0));
  #|    ambient = diffuseLight * diffuseAlbedo + specularLight * fenv;
  #|  }
  #|  let clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  #|  ambient += environment * clamp(vec3f(0.04) * clearcoatAB.x + vec3f(clearcoatAB.y), vec3f(0.0), vec3f(1.0)) * clearcoat;
  #|  let emission = mix(base, textureSample(emissiveTexture, emissiveSampler, uv).rgb, uniforms.textureFlags.w);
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
  #|  var surface = select(toSrgb(acesFilm(color * uniforms.viewport.w)), color * uniforms.viewport.w, uniforms.linear > 0.5);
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
  #|  if (uniforms.shell.x > 0.0001 || uniforms.shell.y > 0.0001) {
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
const PARAM_SHADER : String =
  #|struct Uniforms {
  #|  position: vec4f,
  #|  scale: vec4f,
  #|  rotation: vec4f,
  #|  color: vec4f,
  #|  cameraPosition: vec4f,
  #|  cameraTarget: vec4f,
  #|  lightPosition: vec4f,
  #|  lightColor: vec4f,
  #|  viewport: vec4f,
  #|  material: vec4f,
  #|  pattern: vec4f,
  #|  ambient: vec4f,
  #|  lightVP: mat4x4f,
  #|  textureFlags: vec4f,
  #|  uvTransform: vec4f,
  #|  metallicFlag: f32,
  #|  opacity: f32,
  #|  transmission: f32,
  #|  model: mat4x4f,
  #|  normalMatrix: mat3x3f,
  #|  sky: f32,
  #|  absorption: f32,
  #|  shadowSoftness: f32,
  #|  fill: array<vec4f, 3>,
  #|  fillColor: array<vec4f, 3>,
  #|  fillCount: f32,
  #|  ssr: f32,
  #|  linear: f32,
  #|  skyModel: f32,
  #|  skyScale: f32,
  #|  lampShadows: f32,
  #|  aoStrength: f32,
  #|  lampVP: array<vec4f, 12>,
  #|  specular: f32,
  #|  opacityMode: f32,
  #|  heightScale: f32,
  #|  aoMapFlag: f32,
  #|  jitter: vec4f,
  #|  lens: vec4f,
  #|  fog: vec4f,
  #|  scatter: f32,
  #|  parallaxOcclusion: f32,
  #|};
  #|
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
  #|  let tangent = normalize(dp1 * duv2.y - dp2 * duv1.y);
  #|  let bitangent = normalize(-dp1 * duv2.x + dp2 * duv1.x);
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
  #|  if (uniforms.opacityMode > 1.5 && uniforms.opacity * texel.a < 0.5) { discard; }
  #|  var base = patternBase * mix(vec3f(1.0), pow(max(texel.rgb, vec3f(0.0)), vec3f(2.2)), uniforms.textureFlags.x) * mix(vec3f(1.0), input.vertexColour.rgb, uniforms.pattern.w);
  #|  let metallic = clamp(input.material.x * mix(1.0, textureSample(metallicTexture, metallicSampler, uv).b, uniforms.metallicFlag), 0.0, 1.0);
  #|  let roughness = clamp(input.material.y * mix(1.0, textureSample(roughnessTexture, roughnessSampler, uv).g, uniforms.textureFlags.z), 0.04, 1.0);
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
const LINE_SHADER : String =
  #|struct Uniforms {
  #|  position: vec4f,
  #|  scale: vec4f,
  #|  rotation: vec4f,
  #|  color: vec4f,
  #|  cameraPosition: vec4f,
  #|  cameraTarget: vec4f,
  #|  lightPosition: vec4f,
  #|  lightColor: vec4f,
  #|  viewport: vec4f,
  #|  material: vec4f,
  #|  pattern: vec4f,
  #|  ambient: vec4f,
  #|  lightVP: mat4x4f,
  #|  textureFlags: vec4f,
  #|  uvTransform: vec4f,
  #|  metallicFlag: f32,
  #|  opacity: f32,
  #|  transmission: f32,
  #|  model: mat4x4f,
  #|  normalMatrix: mat3x3f,
  #|  sky: f32,
  #|  absorption: f32,
  #|  shadowSoftness: f32,
  #|  fill: array<vec4f, 3>,
  #|  fillColor: array<vec4f, 3>,
  #|  fillCount: f32,
  #|  ssr: f32,
  #|  linear: f32,
  #|  skyModel: f32,
  #|  skyScale: f32,
  #|  lampShadows: f32,
  #|  aoStrength: f32,
  #|  lampVP: array<vec4f, 12>,
  #|  specular: f32,
  #|  opacityMode: f32,
  #|  heightScale: f32,
  #|  aoMapFlag: f32,
  #|  jitter: vec4f,
  #|  lens: vec4f,
  #|  fog: vec4f,
  #|  scatter: f32,
  #|  fieldShadowOn: f32,
  #|  parallaxOcclusion: f32,
  #|  shell: vec4f,
  #|};
  #|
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
  #|  let base = uniforms.color.xyz * mix(vec3f(1.0), input.vertexColour.rgb, uniforms.pattern.w);
  #|  let lit = base * (1.0 + uniforms.material.z) * uniforms.viewport.w;
  #|  let surface = select(lineToSrgb(lineAcesFilm(lit)), lit, uniforms.linear > 0.5);
  #|  if (uniforms.opacityMode > 2.5) {
  #|    return vec4f(surface * uniforms.opacity, 1.0);
  #|  }
  #|  let alpha = select(uniforms.opacity, 1.0, uniforms.opacityMode > 0.5 && uniforms.opacityMode < 1.5);
  #|  return vec4f(surface, alpha);
  #|}

///|
priv struct WebGpuMesh {
  vertex_buffer : GpuBuffer
  index_buffer : GpuBuffer
  vertex_count : Int32
  index_count : Int32
  index_source : JsValue
  mut digest : String
  mut coloured : Bool
  is_lines : Bool
  half : (Float, Float, Float)
}

///|
priv struct WebGpuTexture {
  id : Int32
  texture : GpuTexture
  view : GpuTextureView
  sampler : GpuSampler
  wrap : Int32
  filter : Int32
  anisotropy : Int32
  digest : String
}

///|
priv struct WebGpuInstance {
  buffer : GpuBuffer
  count : Int32
  mut snapshot : String
}

///|
priv struct GpuSlot {
  buffer : GpuBuffer
  shadow_buffer : GpuBuffer
  shadow_bind_group : GpuBindGroup
  data : JsFloat32Array
  shadow_data : JsFloat32Array
  mut texture_id : Int32
  mut normal_texture_id : Int32
  mut roughness_texture_id : Int32
  mut emissive_texture_id : Int32
  mut metallic_texture_id : Int32
  mut ao_texture_id : Int32
  mut height_texture_id : Int32
  mut texture_bind_group : JsValue
  mut scene_key : String
  mut sky_key : String
  mut ao_key : String
  mut sampler_version : Int32
}

///|
priv struct GpuRenderer {
  canvas : JsObject
  device : GpuDevice
  context : GpuContext
  format : String
  gpu_meshes : Array[WebGpuMesh]
  particle_orb_mesh : WebGpuMesh
  custom_meshes : FixedArray[WebGpuMesh?]
  custom_textures : FixedArray[WebGpuTexture?]
  mut white_texture : WebGpuTexture
  mut flat_normal_texture : WebGpuTexture
  shadow_texture : GpuTexture
  shadow_view : GpuTextureView
  shadow_sampler : GpuSampler
  shadow_pipeline : GpuRenderPipeline
  // the main shader's module, the layout and the format of its pipelines, and its four
  // sets of colour pipelines by the two constants; the lean one is made with the renderer,
  // the others when their lever turns on
  shader_module : GpuShaderModule
  pipeline_layout : JsValue
  color_variants : FixedArray[ColorPipelines?]
  mut line_pipelines : ColorPipelines?
  mut quality_indirect : Float
  // whether the frame's draws read the probe's table: set by the colour pass before any
  // path returns, since the draws of either path choose their pipelines by it
  mut frame_indirect : Bool
  // the probe the table on hand was made from
  mut scene_table_key : String
  param_pipeline : GpuRenderPipeline
  scene_sampler : GpuSampler
  slots : Array[GpuSlot]
  // what a slot is made from, for the draws past the sixty-four made at start
  shadow_layout : GpuBindGroupLayout
  mut width : Int32
  mut height : Int32
  mut depth_texture : JsValue
  mut color_texture : JsValue
  mut scene_texture : JsValue
  mut depth_view : JsValue
  mut color_view : JsValue
  mut hdr_color_texture : JsValue
  mut hdr_color_view : JsValue
  mut sky_view : JsValue
  mut sky_key : String
  mut sky_model : Float
  mut sky_scale : Float
  mut ao_view : JsValue
  mut ao_key : String
  mut ao_strength : Float
  mut quality_ssr : Float
  mut quality_ao : Float
  mut quality_bloom : Float
  mut quality_parallax : Float
  mut quality_refraction : Float
  mut volume_resolution : Float
  mut volume_steps : Int32
  mut profile_stop : Int32
  mut profile_step : Int32
  mut encoder_flushed : Bool
  mut frames_in_flight : Int32
  profile_names : Array[String]
  mut anisotropy : Int32
  mut sampler_version : Int32
  mut haze : Float
  mut haze_distance : Float
  mut jitter_x : Float
  mut jitter_y : Float
  mut lens_x : Float
  mut lens_y : Float
  mut lens_focus : Float
  mut still : Bool
  mut still_first : Bool
  mut still_weight : Float
  mut still_shadows : Bool
  // the scene probe: what the structure pass reads by direction, and what it
  // was drawn for
  mut probe_key : String
  mut probe_face : Int32
  // where the probe on hand stands: the structure's centre, or the scene's own
  mut probe_centre : Vec3F
  lamp_shadow_view : JsValue
  lamp_layer_views : FixedArray[JsValue]
  lamp_shadow_data : JsFloat32Array
  palette : GpuBuffer
  mut lamp_shadows : Float
  lamp_matrices : JsFloat32Array
  features : JsObject
  mut scene_view : JsValue
  mut scene_version : Int32
  mut scene_depth_texture : JsValue
  mut scene_depth_view : JsValue
  mut back_depth_texture : JsValue
  mut back_depth_view : JsValue
  mut overlay_depth_texture : JsValue
  mut overlay_depth_view : JsValue
  mut overlay_frame : JsValue
  mut overlay_frame_view : JsValue
  post : GpuPost
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
  retired_buffers : Array[GpuBuffer]
}

///|
fn vertex_attribute(
  location : Int32,
  offset : Int32,
  components : Int32,
) -> JsObject {
  raw_vertex_attribute(
    location,
    offset,
    if components == 4 {
      "float32x4"
    } else if components == 2 {
      "float32x2"
    } else {
      "float32x3"
    },
  )
}

///|
fn raw_vertex_attribute(
  location : Int32,
  offset : Int32,
  format : String,
) -> JsObject {
  let attribute = js_object_new()
  js_set(attribute, "shaderLocation", to_js(location))
  js_set(attribute, "offset", to_js(offset))
  js_set(attribute, "format", to_js(format))
  attribute
}

///|
fn vertex_buffer_descriptor(normals : Bool) -> JsObject {
  let buffer = js_object_new()
  let geometry = if normals {
    [
      vertex_attribute(0, 0, 3),
      vertex_attribute(1, 12, 3),
      vertex_attribute(2, 24, 2),
    ]
  } else {
    [vertex_attribute(0, 0, 3)]
  }
  // the packed colour, the bone indices and the weights follow the uv
  let attributes = js_array_from(
    geometry +
    [
      raw_vertex_attribute(10, 32, "unorm8x4"),
      raw_vertex_attribute(11, 36, "uint8x4"),
      raw_vertex_attribute(12, 40, "unorm8x4"),
    ],
  )
  js_set(buffer, "arrayStride", to_js(VERTEX_STRIDE))
  js_set(buffer, "attributes", to_js(attributes))
  buffer
}

///|
fn instance_buffer_descriptor(normals : Bool) -> JsObject {
  let buffer = js_object_new()
  let model = [
    vertex_attribute(3, 0, 4),
    vertex_attribute(4, 16, 4),
    vertex_attribute(5, 32, 4),
    vertex_attribute(6, 48, 4),
  ]
  let attributes = if normals {
    js_array_from(
      model +
      [
        vertex_attribute(7, 64, 3),
        vertex_attribute(8, 76, 3),
        vertex_attribute(9, 88, 3),
      ],
    )
  } else {
    js_array_from(model)
  }
  js_set(buffer, "arrayStride", to_js(INSTANCE_FLOATS * 4))
  js_set(buffer, "stepMode", to_js("instance"))
  js_set(buffer, "attributes", to_js(attributes))
  buffer
}

///|
const UNIFORM_BYTES : Int32 = 848

///|
// a view-projection matrix, then the draw's first palette slot
const SHADOW_UNIFORM_BYTES : Int32 = 80

///|
// dynamic offsets are multiples of 256 bytes
const SHADOW_SLOT_BYTES : Int32 = 256

///|
// the key light's shadow, one per lamp, then the depth pre-pass
const SHADOW_SLOT_COUNT : Int32 = 2 + @core.MAX_LAMPS

///|
// every palette of every frame: four words per bone slot
const PALETTE_BYTES : Int32 = @core.MAX_PALETTE_SLOTS * 16 * 4

///|
fn primitive_descriptor() -> JsObject {
  let primitive = js_object_new()
  js_set(primitive, "topology", to_js("triangle-list"))
  js_set(primitive, "cullMode", to_js("none"))
  primitive
}

///|
fn depth_stencil_descriptor() -> JsObject {
  let depth = js_object_new()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(true))
  js_set(depth, "depthCompare", to_js("less"))
  depth
}

///|
fn shadow_depth_stencil_descriptor() -> JsObject {
  let depth = depth_stencil_descriptor()
  js_set(depth, "depthBias", to_js(4))
  js_set(depth, "depthBiasSlopeScale", to_js(2.0F))
  depth
}

///|
fn create_shadow_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("shadowMain"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(false),
        instance_buffer_descriptor(false),
      ]),
    ),
  )
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(shadow_depth_stencil_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn layout_entry(binding : Int32, kind : String, detail : JsObject) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(binding))
  js_set(entry, "visibility", to_js(0x3))
  js_set(entry, kind, to_js(detail))
  entry
}

///|
fn bind_group_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  entries.push(layout_entry(0, "buffer", js_object_new()))
  entries.push(layout_entry(1, "texture", sampler_type("depth")))
  entries.push(layout_entry(2, "sampler", sampler_type("comparison")))
  for binding in [3, 5, 7, 9, 11, 13, 19, 21] {
    entries.push(layout_entry(binding, "texture", sampler_type("float")))
    entries.push(
      layout_entry(binding + 1, "sampler", sampler_type("filtering")),
    )
  }
  entries.push(layout_entry(15, "texture", sampler_type("depth")))
  entries.push(layout_entry(16, "texture", sampler_type("float")))
  let lamp_shadow_type = sampler_type("depth")
  js_set(lamp_shadow_type, "viewDimension", to_js("2d-array"))
  entries.push(layout_entry(17, "texture", lamp_shadow_type))
  entries.push(layout_entry(18, "texture", sampler_type("float")))
  entries.push(layout_entry(23, "buffer", storage_type("read-only-storage")))
  entries.push(layout_entry(24, "texture", sampler_type("float")))
  entries.push(layout_entry(25, "texture", sampler_type("depth")))
  entries.push(layout_entry(26, "texture", sampler_type("float")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
// the palette is read by the vertex stage of every pass that skins: the shadow
// pass, the lamp shadows and the depth pre-pass share this layout
fn storage_type(kind : String) -> JsObject {
  let buffer = js_object_new()
  js_set(buffer, "type", to_js(kind))
  buffer
}

///|
fn shadow_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  // every pass that skins keeps its own view-projection in the same buffer
  // and binds it at a dynamic offset
  let uniform = js_object_new()
  js_set(uniform, "type", to_js("uniform"))
  js_set(uniform, "hasDynamicOffset", to_js(true))
  entries.push(layout_entry(0, "buffer", uniform))
  entries.push(layout_entry(1, "buffer", storage_type("read-only-storage")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
fn pipeline_layout_descriptor(layout : GpuBindGroupLayout) -> JsObject {
  let descriptor = js_object_new()
  js_set(descriptor, "bindGroupLayouts", to_js(js_array_from([to_js(layout)])))
  descriptor
}

///|
fn sampler_type(kind : String) -> JsObject {
  let detail = js_object_new()
  js_set(
    detail,
    if kind == "comparison" || kind == "filtering" {
      "type"
    } else {
      "sampleType"
    },
    to_js(kind),
  )
  detail
}

///|
fn create_color_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  blended : Bool,
  sample_count : Int32,
  layout : JsValue,
  compare : String,
  blend_depth_write : Bool,
  depth_format~ : String = "depth24plus",
  additive~ : Bool = false,
  refractive~ : Bool = false,
  indirect~ : Bool = false,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("vertexMain"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(true),
        instance_buffer_descriptor(true),
      ]),
    ),
  )
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js(depth_format))
  js_set(depth, "depthCompare", to_js(compare))
  if blended {
    let color_blend = js_object_new()
    js_set(
      color_blend,
      "srcFactor",
      to_js(if additive { "one" } else { "src-alpha" }),
    )
    js_set(
      color_blend,
      "dstFactor",
      to_js(if additive { "one" } else { "one-minus-src-alpha" }),
    )
    js_set(color_blend, "operation", to_js("add"))
    let alpha_blend = js_object_new()
    js_set(alpha_blend, "srcFactor", to_js("one"))
    js_set(
      alpha_blend,
      "dstFactor",
      to_js(if additive { "one" } else { "one-minus-src-alpha" }),
    )
    js_set(alpha_blend, "operation", to_js("add"))
    let blend = js_object_new()
    js_set(blend, "color", to_js(color_blend))
    js_set(blend, "alpha", to_js(alpha_blend))
    js_set(target, "blend", to_js(blend))
    js_set(depth, "depthWriteEnabled", to_js(blend_depth_write))
  }
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("fragmentMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  if refractive || indirect {
    // the pipeline's constants: this one carries the two-interface search, the scene's
    // indirect light, or both
    let constants = js_object_new()
    if refractive {
      js_set(constants, "refractive", to_js(true))
    }
    if indirect {
      js_set(constants, "sceneIndirect", to_js(true))
    }
    js_set(fragment, "constants", to_js(constants))
  }
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(sample_count))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
// the main shader's colour pipelines: opaque, blended below full opacity in the automatic
// mode, and additive; for the swapchain's format, the float scene's, and the single-sample
// float scene's
priv struct ColorPipelines {
  plain : GpuRenderPipeline
  blended : GpuRenderPipeline
  additive : GpuRenderPipeline
  hdr : GpuRenderPipeline
  hdr_blended : GpuRenderPipeline
  hdr_additive : GpuRenderPipeline
  single : GpuRenderPipeline
  single_blended : GpuRenderPipeline
  single_additive : GpuRenderPipeline
}

///|
// the nine from one shader module; with `refractive` on they carry the two-interface
// search, with `indirect` the scene's indirect light
fn create_color_pipelines(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  layout : JsValue,
  refractive : Bool,
  indirect : Bool,
) -> ColorPipelines {
  ColorPipelines::{
    plain: create_color_pipeline(
      device,
      shader_module,
      format,
      false,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
    ),
    blended: create_color_pipeline(
      device,
      shader_module,
      format,
      true,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
    ),
    additive: create_color_pipeline(
      device,
      shader_module,
      format,
      true,
      4,
      layout,
      "less",
      false,
      additive=true,
      refractive~,
      indirect~,
    ),
    hdr: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      false,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
    ),
    hdr_blended: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      4,
      layout,
      "less",
      false,
      refractive~,
      indirect~,
    ),
    hdr_additive: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      4,
      layout,
      "less",
      false,
      additive=true,
      refractive~,
      indirect~,
    ),
    single: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      false,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      refractive~,
      indirect~,
    ),
    single_blended: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      refractive~,
      indirect~,
    ),
    single_additive: create_color_pipeline(
      device,
      shader_module,
      "rgba16float",
      true,
      1,
      layout,
      "less",
      false,
      depth_format="depth32float",
      additive=true,
      refractive~,
      indirect~,
    ),
  }
}

///|
// the colour pipelines a draw shades by, out of four sets that differ by the module's two
// constants: the lean ones, the ones with the two-interface search (a transmissive draw
// while refraction is on), the ones with the scene's indirect light (any draw of a frame
// that reads the table, while that lever is on), and the ones with both. A set is made the
// first time it is asked for, which is when its lever turns on; the lean one is what every
// draw ran before either lever existed
fn color_pipelines_of(
  renderer : GpuRenderer,
  refractive : Bool,
  indirect : Bool,
) -> ColorPipelines {
  let index = (if indirect { 2 } else { 0 }) + (if refractive { 1 } else { 0 })
  match renderer.color_variants[index] {
    Some(set) => set
    None => {
      let set = create_color_pipelines(
        renderer.device,
        renderer.shader_module,
        renderer.format,
        renderer.pipeline_layout,
        refractive,
        indirect,
      )
      renderer.color_variants[index] = Some(set)
      set
    }
  }
}

///|
fn line_pipelines_of(renderer : GpuRenderer) -> ColorPipelines {
  match renderer.line_pipelines {
    Some(set) => set
    None => {
      let line_module = gpu_create_shader_module(renderer.device, LINE_SHADER)
      let set = create_color_pipelines(
        renderer.device,
        line_module,
        renderer.format,
        renderer.pipeline_layout,
        false,
        false,
      )
      renderer.line_pipelines = Some(set)
      set
    }
  }
}

///|
// one of a set's nine: additive (2), blended below full opacity in the automatic mode
// (1), or opaque; for the swapchain's format, the float scene's, or the single-sample
// float scene's
fn color_pipeline(
  set : ColorPipelines,
  blended : Int32,
  hdr : Bool,
  single_sample : Bool,
) -> GpuRenderPipeline {
  match (blended, single_sample, hdr) {
    (2, true, _) => set.single_additive
    (2, false, true) => set.hdr_additive
    (2, _, _) => set.additive
    (1, true, _) => set.single_blended
    (1, false, true) => set.hdr_blended
    (1, _, _) => set.blended
    (_, true, _) => set.single
    (_, false, true) => set.hdr
    _ => set.plain
  }
}

///|
// three colour targets over the depth of the pre-pass, which is only read: a
// fragment that passes is one the scene drew there, so the reflection lands on the
// surface and not on what stands in front of it
fn create_param_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader_module))
  js_set(vertex, "entryPoint", to_js("paramVertex"))
  js_set(
    vertex,
    "buffers",
    to_js(
      js_array_from([
        vertex_buffer_descriptor(true),
        instance_buffer_descriptor(true),
      ]),
    ),
  )
  let material = js_object_new()
  js_set(material, "format", to_js("rgba16float"))
  let frame = js_object_new()
  js_set(frame, "format", to_js("rgba16float"))
  let shading = js_object_new()
  js_set(shading, "format", to_js("rgba16float"))
  let kept = js_object_new()
  js_set(kept, "format", to_js("r16float"))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("paramMain"))
  js_set(
    fragment,
    "targets",
    to_js(js_array_from([material, frame, shading, kept])),
  )
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth32float"))
  js_set(depth, "depthWriteEnabled", to_js(false))
  js_set(depth, "depthCompare", to_js("less-equal"))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn buffer_resource(buffer : GpuBuffer) -> JsObject {
  let resource = js_object_new()
  js_set(resource, "buffer", to_js(buffer))
  resource
}

///|
fn bind_group_entry(binding : Int32, resource : JsValue) -> JsObject {
  let entry = js_object_new()
  js_set(entry, "binding", to_js(binding))
  js_set(entry, "resource", to_js(resource))
  entry
}

///|
// the slot a draw takes its per-draw uniforms from: the first sixty-four
// exist from the start, and one more is made whenever a plan reaches past
// them, up to the most entities a world holds
fn draw_slot(renderer : GpuRenderer, index : Int32) -> GpuSlot {
  while renderer.slots.length() <= index {
    renderer.slots.push(
      create_slot(renderer.device, renderer.shadow_layout, renderer.palette),
    )
  }
  renderer.slots[index]
}

///|
fn create_slot(
  device : GpuDevice,
  shadow_layout : GpuBindGroupLayout,
  palette : GpuBuffer,
) -> GpuSlot {
  let buffer = gpu_create_buffer(device, UNIFORM_BYTES, 0x40 | 0x8)
  let shadow_buffer = gpu_create_buffer(
    device,
    SHADOW_SLOT_BYTES * SHADOW_SLOT_COUNT,
    0x40 | 0x8,
  )
  let shadow_resource = buffer_resource(shadow_buffer)
  js_set(shadow_resource, "size", to_js(SHADOW_UNIFORM_BYTES))
  let shadow_descriptor = js_object_new()
  js_set(shadow_descriptor, "layout", to_js(shadow_layout))
  js_set(
    shadow_descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(shadow_resource)),
        bind_group_entry(1, to_js(buffer_resource(palette))),
      ]),
    ),
  )
  let shadow_bind_group = gpu_create_bind_group(device, shadow_descriptor)
  GpuSlot::{
    buffer,
    shadow_buffer,
    shadow_bind_group,
    data: js_f32_array_new(UNIFORM_BYTES / 4),
    shadow_data: js_f32_array_new(SHADOW_UNIFORM_BYTES / 4),
    texture_id: -1,
    normal_texture_id: -1,
    roughness_texture_id: -1,
    emissive_texture_id: -1,
    metallic_texture_id: -1,
    ao_texture_id: -1,
    height_texture_id: -1,
    texture_bind_group: js_null(),
    scene_key: "",
    sky_key: "",
    ao_key: "",
    sampler_version: 0,
  }
}

///|
fn create_webgpu_mesh(
  device : GpuDevice,
  mesh : JsValue,
  source_stride : Int32,
) -> WebGpuMesh {
  let is_lines = mesh_is_lines(mesh)
  let (vertices, indices) = if is_lines {
    line_ribbon_geometry(mesh)
  } else {
    (mesh_vertices(mesh, source_stride), mesh_indices(mesh))
  }
  let vlen = js_array_length(to_js(vertices))
  let ilen = js_array_length(to_js(indices))
  let vertex_buffer = gpu_create_buffer(
    device,
    if vlen > 0 {
      vlen * 4
    } else {
      4
    },
    0x20 | 0x8,
  )
  let index_buffer = gpu_create_buffer(
    device,
    if ilen > 0 {
      ilen * 4
    } else {
      4
    },
    0x10 | 0x8,
  )
  if vlen > 0 {
    gpu_queue_write_buffer_float(device, vertex_buffer, 0, vertices)
  }
  if ilen > 0 {
    gpu_queue_write_buffer_u32(device, index_buffer, 0, indices)
  }
  WebGpuMesh::{
    vertex_buffer,
    index_buffer,
    vertex_count: vlen,
    index_count: ilen,
    index_source: js_get(mesh, "indices"),
    digest: "",
    coloured: mesh_coloured(mesh),
    is_lines,
    half: mesh_half(vertices),
  }
}

///|
fn create_webgpu_texture(
  device : GpuDevice,
  resource : JsValue,
  id : Int32,
) -> WebGpuTexture {
  let width = js_int(resource, "width")
  let height = js_int(resource, "height")
  let pixels = rgba_pixels(js_get(resource, "pixels"))
  let filtered = js_int(resource, "filter") != @core.TEXTURE_FILTER_NEAREST
  let mips = if filtered { mip_chain(pixels, width, height) } else { [] }
  let texture = gpu_create_texture_mipmapped(
    device,
    width,
    height,
    0x04 | 0x02,
    mips.length() + 1,
  )
  gpu_queue_write_texture_level(device, texture, 0, width, height, pixels)
  for index in 0..<mips.length() {
    gpu_queue_write_texture_level(
      device,
      texture,
      index + 1,
      mips[index].width,
      mips[index].height,
      mips[index].pixels,
    )
  }
  let wrap = js_int(resource, "wrap")
  let filter = js_int(resource, "filter")
  let digest = if js_is_undefined(js_get(resource, "hashHex")) {
    ""
  } else {
    js_string(resource, "hashHex")
  }
  WebGpuTexture::{
    id,
    texture,
    view: gpu_texture_view(texture),
    sampler: gpu_create_sampler_anisotropic(device, wrap, filter, 1),
    wrap,
    filter,
    anisotropy: 1,
    digest,
  }
}

///|
fn with_gpu_anisotropy(
  renderer : GpuRenderer,
  texture : WebGpuTexture,
  level : Int32,
) -> WebGpuTexture {
  if texture.anisotropy == level {
    return texture
  }
  WebGpuTexture::{
    ..texture,
    anisotropy: level,
    sampler: gpu_create_sampler_anisotropic(
      renderer.device,
      texture.wrap,
      texture.filter,
      level,
    ),
  }
}

///|
fn apply_gpu_anisotropy(renderer : GpuRenderer, level : Int32) -> Unit {
  renderer.anisotropy = level
  renderer.white_texture = with_gpu_anisotropy(
    renderer,
    renderer.white_texture,
    level,
  )
  renderer.flat_normal_texture = with_gpu_anisotropy(
    renderer,
    renderer.flat_normal_texture,
    level,
  )
  for index in 0..<renderer.custom_textures.length() {
    if renderer.custom_textures[index] is Some(texture) {
      renderer.custom_textures[index] = Some(
        with_gpu_anisotropy(renderer, texture, level),
      )
    }
  }
  // the cached bind groups hold the old samplers
  renderer.sampler_version += 1
}

///|
fn create_gpu_white_texture(device : GpuDevice) -> WebGpuTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_REPEAT))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([255, 255, 255, 255])))
  create_webgpu_texture(device, to_js(resource), 0)
}

///|
fn create_gpu_flat_normal_texture(device : GpuDevice) -> WebGpuTexture {
  let resource = js_object_new()
  js_set(resource, "width", to_js(1))
  js_set(resource, "height", to_js(1))
  js_set(resource, "wrap", to_js(@core.TEXTURE_WRAP_CLAMP))
  js_set(resource, "filter", to_js(@core.TEXTURE_FILTER_LINEAR))
  js_set(resource, "pixels", to_js(js_array_from([128, 128, 255, 255])))
  create_webgpu_texture(device, to_js(resource), 0)
}

///|
fn create_gpu_instance(
  renderer : GpuRenderer,
  group : DrawGroup,
  snapshot : String,
) -> WebGpuInstance {
  let values = instance_matrices(group)
  let buffer = gpu_create_buffer(
    renderer.device,
    js_array_length(to_js(values)) * 4,
    0x20 | 0x8,
  )
  gpu_queue_write_buffer_float(renderer.device, buffer, 0, values)
  WebGpuInstance::{ buffer, count: group_instance_count(group), snapshot, }
}

///|
fn retire_gpu_buffer(renderer : GpuRenderer, buffer : GpuBuffer) -> Unit {
  renderer.retired_buffers.push(buffer)
}

///|
fn release_retired_buffers(renderer : GpuRenderer) -> Unit {
  for index in 0..<renderer.retired_buffers.length() {
    gpu_buffer_destroy(renderer.retired_buffers[index])
  }
  renderer.retired_buffers.clear()
}

///|
fn ensure_gpu_instance(
  renderer : GpuRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> WebGpuInstance {
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
  let snapshot = group_snapshot_hash(group)
  let cached = js_get(to_js(renderer.instance_entries), key)
  if !js_is_undefined(cached) && !js_is_null(cached) {
    let instance : WebGpuInstance = from_js(cached)
    for index in 0..<renderer.instance_order.length() {
      if renderer.instance_order[index] == key {
        ignore(renderer.instance_order.remove(index))
        break
      }
    }
    renderer.instance_order.push(key)
    if instance.count != group_instance_count(group) {
      retire_gpu_buffer(renderer, instance.buffer)
      js_delete(renderer.instance_entries, key)
      ignore(
        renderer.instance_order.remove(renderer.instance_order.length() - 1),
      )
    } else {
      if instance.snapshot != snapshot {
        gpu_queue_write_buffer_float(
          renderer.device,
          instance.buffer,
          0,
          instance_matrices(group),
        )
        instance.snapshot = snapshot
      }
      return instance
    }
  }
  let instance = create_gpu_instance(renderer, group, snapshot)
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      retire_gpu_buffer(renderer, (from_js(value) : WebGpuInstance).buffer)
    }
    js_delete(renderer.instance_entries, oldest)
  }
  instance
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a mesh
// that was released, or whose last entity went away, gives its buffers back
fn sweep_gpu_meshes(renderer : GpuRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_MESHES + 1, false)
  for index in 0..<js_array_length(resources) {
    let id = js_int(js_array_get(resources, index), "id")
    if id >= 1 && id <= @core.MAX_MESHES {
      wanted[id] = true
    }
  }
  for id in 1..<=@core.MAX_MESHES {
    if wanted[id] {
      continue
    }
    match renderer.custom_meshes[id] {
      Some(mesh) => {
        gpu_buffer_destroy(mesh.vertex_buffer)
        gpu_buffer_destroy(mesh.index_buffer)
        renderer.custom_meshes[id] = None
      }
      None => ()
    }
  }
}

///|
fn sync_gpu_custom_meshes(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "meshes")
  sweep_gpu_meshes(renderer, resources)
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    if js_int(entity, "shape") != @core.SHAPE_MESH {
      continue
    }
    let id = js_int(entity, "meshId")
    if id < 1 || id > @core.MAX_MESHES {
      raise bridge_error("Invalid custom mesh identity: \{id}")
    }
    for resource_index in 0..<js_array_length(resources) {
      let resource = js_array_get(resources, resource_index)
      if js_int(resource, "id") != id {
        continue
      }
      match renderer.custom_meshes[id] {
        Some(mesh) =>
          if mesh.digest != js_string(resource, "hashHex") {
            let is_lines = mesh_is_lines(resource)
            let (vertices, indices) = if is_lines {
              line_ribbon_geometry(resource)
            } else {
              (mesh_vertices(resource, 8), mesh_indices(resource))
            }
            // updateMesh keeps the index array of a mesh, and that is the one
            // case for writing into the buffers: a record built from another
            // array is another mesh in this id, whatever the counts say
            if mesh.is_lines == is_lines &&
              js_same_object(mesh.index_source, js_get(resource, "indices")) &&
              mesh.vertex_count == js_array_length(to_js(vertices)) &&
              mesh.index_count == js_array_length(to_js(indices)) {
              if mesh.vertex_count > 0 {
                gpu_queue_write_buffer_float(
                  renderer.device,
                  mesh.vertex_buffer,
                  0,
                  vertices,
                )
              }
            } else {
              gpu_buffer_destroy(mesh.vertex_buffer)
              gpu_buffer_destroy(mesh.index_buffer)
              renderer.custom_meshes[id] = Some(
                create_webgpu_mesh(renderer.device, resource, 8),
              )
            }
          }
        None =>
          renderer.custom_meshes[id] = Some(
            create_webgpu_mesh(renderer.device, resource, 8),
          )
      }
      // an in-place upload keeps the record, so its vertex colour flag follows
      // the content: colours attached after the first frame would else never show
      match renderer.custom_meshes[id] {
        Some(mesh) => {
          mesh.digest = js_string(resource, "hashHex")
          mesh.coloured = mesh_coloured(resource)
        }
        None => ()
      }
      break
    }
    if renderer.custom_meshes[id] is None {
      raise bridge_error("Custom mesh is missing from installation: \{id}")
    }
  }
}

///|
fn gpu_renderer_mesh(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuMesh raise {
  let shape : Int32 = from_js(js_get(draw, "shape"))
  if shape != @core.SHAPE_MESH {
    if shape == @core.SHAPE_ORB && js_int(draw, "particleCount") > 0 {
      return renderer.particle_orb_mesh
    }
    return renderer.gpu_meshes[shape]
  }
  let id = js_int(draw, "meshId")
  if id < 1 || id > @core.MAX_MESHES {
    raise bridge_error("Invalid custom mesh identity: \{id}")
  }
  match renderer.custom_meshes[id] {
    Some(mesh) => mesh
    None => raise bridge_error("Custom mesh is not installed: \{id}")
  }
}

///|
// a GPU record is kept for what the manifest lists and nothing else: a texture
// that was released, or whose last entity went away, gives its memory back;
// the cached bind groups hold the old views, so they are all rebuilt
fn sweep_gpu_textures(renderer : GpuRenderer, resources : JsValue) -> Unit {
  let wanted = FixedArray::make(@core.MAX_TEXTURES + 1, false)
  let mut swept = false
  for index in 0..<js_array_length(resources) {
    let id = js_int(js_array_get(resources, index), "id")
    if id >= 1 && id <= @core.MAX_TEXTURES {
      wanted[id] = true
    }
  }
  for id in 1..<=@core.MAX_TEXTURES {
    if wanted[id] {
      continue
    }
    match renderer.custom_textures[id] {
      Some(texture) => {
        gpu_texture_destroy(texture.texture)
        renderer.custom_textures[id] = None
        swept = true
      }
      None => ()
    }
  }
  if swept {
    renderer.sampler_version += 1
  }
}

///|
fn sync_gpu_custom_textures(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "textures")
  sweep_gpu_textures(renderer, resources)
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    for slot in 0..<@core.TEXTURE_SLOT_COUNT {
      let id = js_int(entity, @core.texture_slot_field(slot))
      if id == 0 {
        continue
      }
      if id < 1 || id > @core.MAX_TEXTURES {
        raise bridge_error("Invalid texture identity: \{id}")
      }
      for resource_index in 0..<js_array_length(resources) {
        let resource = js_array_get(resources, resource_index)
        if js_int(resource, "id") == id {
          let hash = js_string(resource, "hashHex")
          let replaced = match renderer.custom_textures[id] {
            Some(existing) => if existing.digest == hash { false } else { true }
            None => true
          }
          if replaced {
            let had_old = renderer.custom_textures[id] is Some(_)
            // the id may hold another texture now
            match renderer.custom_textures[id] {
              Some(old) => gpu_texture_destroy(old.texture)
              None => ()
            }
            renderer.custom_textures[id] = Some(
              with_gpu_anisotropy(
                renderer,
                create_webgpu_texture(renderer.device, resource, id),
                renderer.anisotropy,
              ),
            )
            if had_old {
              renderer.sampler_version += 1
            }
          }
          break
        }
      }
      if renderer.custom_textures[id] is None {
        raise bridge_error("Texture is missing from installation: \{id}")
      }
    }
  }
}

///|
fn gpu_renderer_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "textureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Texture is not installed: \{id}")
  }
}

///|
fn gpu_renderer_normal_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "normalTextureId")
  if id == 0 {
    return renderer.flat_normal_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid normal texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Normal texture is not installed: \{id}")
  }
}

///|
fn gpu_renderer_roughness_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "roughnessTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid roughness texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Roughness texture is not installed: \{id}")
  }
}

///|
fn gpu_renderer_emissive_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "emissiveTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid emissive texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Emissive texture is not installed: \{id}")
  }
}

///|
fn gpu_renderer_metallic_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "metallicTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid metallic texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Metallic texture is not installed: \{id}")
  }
}

///|
fn gpu_renderer_ao_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "aoTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid occlusion map identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Occlusion map is not installed: \{id}")
  }
}

///|
fn gpu_renderer_height_texture(
  renderer : GpuRenderer,
  draw : JsValue,
) -> WebGpuTexture raise {
  let id = js_int(draw, "heightTextureId")
  if id == 0 {
    return renderer.white_texture
  }
  if id < 1 || id > @core.MAX_TEXTURES {
    raise bridge_error("Invalid height map identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise bridge_error("Height map is not installed: \{id}")
  }
}

///|
fn slot_texture_bind_group(
  renderer : GpuRenderer,
  slot : GpuSlot,
  texture : WebGpuTexture,
  normal : WebGpuTexture,
  roughness : WebGpuTexture,
  emissive : WebGpuTexture,
  metallic : WebGpuTexture,
  ao_map : WebGpuTexture,
  height_map : WebGpuTexture,
  scene_key : String,
  scene_view : JsValue,
  scene_sampler : GpuSampler,
) -> GpuBindGroup {
  if slot.texture_id == texture.id &&
    slot.normal_texture_id == normal.id &&
    slot.roughness_texture_id == roughness.id &&
    slot.emissive_texture_id == emissive.id &&
    slot.metallic_texture_id == metallic.id &&
    slot.ao_texture_id == ao_map.id &&
    slot.height_texture_id == height_map.id &&
    slot.scene_key == scene_key &&
    slot.sky_key == renderer.sky_key &&
    slot.ao_key == renderer.ao_key &&
    slot.sampler_version == renderer.sampler_version &&
    !js_is_null(slot.texture_bind_group) {
    return from_js(slot.texture_bind_group)
  }
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "layout",
    to_js(
      gpu_pipeline_bind_group_layout(
        renderer.color_variants[0].unwrap().plain,
        0,
      ),
    ),
  )
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(0, to_js(buffer_resource(slot.buffer))),
        bind_group_entry(1, to_js(renderer.shadow_view)),
        bind_group_entry(2, to_js(renderer.shadow_sampler)),
        bind_group_entry(3, to_js(texture.view)),
        bind_group_entry(4, to_js(texture.sampler)),
        bind_group_entry(5, to_js(normal.view)),
        bind_group_entry(6, to_js(normal.sampler)),
        bind_group_entry(7, to_js(roughness.view)),
        bind_group_entry(8, to_js(roughness.sampler)),
        bind_group_entry(9, to_js(emissive.view)),
        bind_group_entry(10, to_js(emissive.sampler)),
        bind_group_entry(11, to_js(metallic.view)),
        bind_group_entry(12, to_js(metallic.sampler)),
        bind_group_entry(13, to_js(scene_view)),
        bind_group_entry(14, to_js(scene_sampler)),
        bind_group_entry(15, renderer.scene_depth_view),
        bind_group_entry(16, renderer.sky_view),
        bind_group_entry(17, renderer.lamp_shadow_view),
        bind_group_entry(18, renderer.ao_view),
        bind_group_entry(19, to_js(ao_map.view)),
        bind_group_entry(20, to_js(ao_map.sampler)),
        bind_group_entry(21, to_js(height_map.view)),
        bind_group_entry(22, to_js(height_map.sampler)),
        bind_group_entry(23, to_js(buffer_resource(renderer.palette))),
        bind_group_entry(24, renderer.post.field_shadow.view),
        bind_group_entry(25, renderer.back_depth_view),
        bind_group_entry(26, renderer.post.scene_table.view),
      ]),
    ),
  )
  let bind_group = gpu_create_bind_group(renderer.device, descriptor)
  slot.sky_key = renderer.sky_key
  slot.ao_key = renderer.ao_key
  slot.sampler_version = renderer.sampler_version
  slot.texture_id = texture.id
  slot.normal_texture_id = normal.id
  slot.roughness_texture_id = roughness.id
  slot.emissive_texture_id = emissive.id
  slot.metallic_texture_id = metallic.id
  slot.ao_texture_id = ao_map.id
  slot.height_texture_id = height_map.id
  slot.scene_key = scene_key
  slot.texture_bind_group = to_js(bind_group)
  bind_group
}

///|
fn prepare_gpu_installation(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> JsPromise[JsValue] {
  match
    (Ok(
      {
        sync_gpu_custom_meshes(renderer, manifest)
        sync_gpu_custom_textures(renderer, manifest)
      },
    ) catch {
      error => Err(error)
    }) {
    Ok(_) =>
      cache_prepare(
        renderer.installation_cache,
        manifest,
        "webgpu",
        @core.MAX_ENTITIES,
      )
    Err(error) => js_promise_reject(js_error(error.to_string()))
  }
}

///|
fn webgpu_adapter_info(adapter : JsValue) -> JsObject {
  let info = js_object_new()
  let adapter_info_value = js_get(adapter, "info")
  if js_is_undefined(adapter_info_value) || js_is_null(adapter_info_value) {
    info
  } else {
    js_set(info, "vendor", to_js(js_get(adapter_info_value, "vendor")))
    js_set(
      info,
      "architecture",
      to_js(js_get(adapter_info_value, "architecture")),
    )
    js_set(
      info,
      "description",
      to_js(js_get(adapter_info_value, "description")),
    )
    info
  }
}

///|
fn create_webgpu_renderer_state(
  canvas : JsValue,
  adapter_value : JsValue,
  device_value : JsValue,
) -> JsValue {
  let context_value = gpu_canvas_context(canvas)
  if js_is_null(context_value) || js_is_undefined(context_value) {
    return js_null()
  }
  let device : GpuDevice = from_js(device_value)
  let context : GpuContext = from_js(context_value)
  let format = gpu_preferred_format()
  gpu_configure(context, device, format)
  let shadow_texture = gpu_create_texture(
    device,
    1024,
    1024,
    "depth24plus",
    1,
    0x10 | 0x04,
  )
  let shadow_view = gpu_texture_view(shadow_texture)
  let shadow_sampler = gpu_create_sampler(device)
  let shadow_module = gpu_create_shader_module(device, SHADOW_SHADER)
  let shadow_bind_group_layout = gpu_create_bind_group_layout(
    device,
    shadow_layout_descriptor(),
  )
  let shadow_pipeline_layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(shadow_bind_group_layout),
    ),
  )
  let shadow_pipeline = create_shadow_pipeline(
    device, shadow_module, shadow_pipeline_layout,
  )
  let palette = gpu_create_buffer(device, PALETTE_BYTES, 0x80 | 0x8)
  let lamp_shadow_texture = gpu_create_texture_layers(
    device,
    LAMP_SHADOW_SIZE,
    LAMP_SHADOW_SIZE,
    @core.MAX_LAMPS,
    "depth24plus",
    0x10 | 0x04,
  )
  let lamp_shadow_view = to_js(gpu_texture_view(lamp_shadow_texture))
  let lamp_layer_views = FixedArray::makei(@core.MAX_LAMPS, fn(index) {
    to_js(gpu_texture_view_layer(lamp_shadow_texture, index))
  })
  let shader_module = gpu_create_shader_module(device, SHADER)
  let layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(
        gpu_create_bind_group_layout(device, bind_group_layout_descriptor()),
      ),
    ),
  )
  let color = create_color_pipelines(
    device, shader_module, format, layout, false, false,
  )
  let param_pipeline = create_param_pipeline(
    device,
    gpu_create_shader_module(device, PARAM_SHADER),
    layout,
  )
  let scene_sampler = gpu_create_sampler_filtered(device, 1, 1)
  let gpu_meshes : Array[WebGpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(
      create_webgpu_mesh(device, js_array_get(to_js(meshes), index), 6),
    )
  }
  let particle_orb_mesh = create_webgpu_mesh(
    device,
    to_js(particle_orb_mesh()),
    6,
  )
  let slots : Array[GpuSlot] = []
  let white_texture = create_gpu_white_texture(device)
  let flat_normal_texture = create_gpu_flat_normal_texture(device)
  for _ in 0..<64 {
    slots.push(create_slot(device, shadow_bind_group_layout, palette))
  }
  let renderer = GpuRenderer::{
    canvas: from_js(canvas),
    device,
    context,
    format,
    gpu_meshes,
    particle_orb_mesh,
    custom_meshes: FixedArray::make(@core.MAX_MESHES + 1, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    white_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_view,
    shadow_sampler,
    shadow_pipeline,
    lamp_shadow_view,
    lamp_layer_views,
    lamp_shadow_data: js_f32_array_new(16),
    palette,
    lamp_shadows: 0.0F,
    lamp_matrices: js_f32_array_new(48),
    features: js_object_new(),
    shader_module,
    pipeline_layout: layout,
    color_variants: FixedArray::makei(4, fn(index) {
      if index == 0 {
        Some(color)
      } else {
        None
      }
    }),
    line_pipelines: None,
    quality_indirect: 0.0,
    frame_indirect: false,
    scene_table_key: "",
    param_pipeline,
    scene_sampler,
    slots,
    shadow_layout: shadow_bind_group_layout,
    width: 0,
    height: 0,
    depth_texture: js_null(),
    color_texture: js_null(),
    scene_texture: js_null(),
    depth_view: js_null(),
    color_view: js_null(),
    hdr_color_texture: js_null(),
    hdr_color_view: js_null(),
    sky_view: js_null(),
    sky_key: "",
    sky_model: 0.0F,
    sky_scale: 1.0F,
    ao_view: to_js(white_texture.view),
    ao_key: "white",
    ao_strength: 0.0F,
    quality_ssr: 1.0,
    quality_ao: 1.0,
    quality_bloom: 1.0,
    quality_parallax: 0.0,
    quality_refraction: 0.0,
    volume_resolution: 1.0,
    volume_steps: 48,
    profile_stop: -1,
    profile_step: 0,
    encoder_flushed: false,
    frames_in_flight: 0,
    profile_names: [],
    anisotropy: 1,
    sampler_version: 0,
    haze: 0.0,
    haze_distance: 10.0,
    jitter_x: 0.0,
    jitter_y: 0.0,
    lens_x: 0.0,
    lens_y: 0.0,
    lens_focus: 1.0,
    still: false,
    still_first: false,
    still_weight: 1.0,
    still_shadows: false,
    probe_key: "",
    probe_face: 0,
    probe_centre: Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, },
    scene_view: js_null(),
    scene_version: 0,
    scene_depth_texture: js_null(),
    scene_depth_view: js_null(),
    back_depth_texture: js_null(),
    back_depth_view: js_null(),
    overlay_depth_texture: js_null(),
    overlay_depth_view: js_null(),
    overlay_frame: js_null(),
    overlay_frame_view: js_null(),
    post: create_gpu_post(device, format, shadow_pipeline_layout),
    installation_cache: InstallationCache::new(),
    instance_entries: js_object_new(),
    instance_order: [],
    retired_buffers: [],
  }
  let api = js_object_new()
  let features = renderer.features
  js_set(features, "pbr", to_js(true))
  js_set(features, "customMeshes", to_js(true))
  js_set(features, "uvTextures", to_js(true))
  js_set(features, "normalMapping", to_js(true))
  js_set(features, "instancing", to_js(true))
  js_set(features, "pbrTextureSlots", to_js(true))
  js_set(features, "shadows", to_js("spot-pcf"))
  js_set(features, "ibl", to_js("analytic"))
  js_set(features, "ssao", to_js("depth-half-res-indirect-diffuse"))
  js_set(features, "bloom", to_js("bright-mip-chain"))
  js_set(features, "absorption", to_js("depth-beer-lambert"))
  js_set(features, "grading", to_js("present-pass"))
  js_set(features, "toneMapping", to_js("ACES"))
  js_set(features, "maxLights", to_js(4))
  js_set(features, "shadowLights", to_js(1))
  js_set(features, "screenSpaceReflection", to_js(true))
  js_set(
    features,
    "screenSpaceReflectionModel",
    to_js("specular-cone-half-res"),
  )
  js_set(features, "screenSpaceReflectionMaxRoughness", to_js(0.6F))
  js_set(features, "depthOfField", to_js("thin-lens-gather-half-res"))
  js_set(features, "scatterVolumes", to_js("raymarch-r8-rgba8"))
  js_set(features, "spaceTimeModel", to_js("schwarzschild-null-geodesics"))
  js_set(features, "hdrScene", to_js("rgba16float"))
  js_set(features, "skyIrradiance", to_js("lut-17x32"))
  js_set(features, "lampShadows", to_js("pcf3-512-down"))
  js_set(features, "shadowFit", to_js("visible-content"))
  js_set(features, "sceneProbe", to_js("atlas-6-face"))
  js_set(features, "autoExposure", to_js("frame-log-average"))
  js_set(features, "linePrimitives", to_js("screen-space-quad"))
  let quality = js_object_new()
  js_set(quality, "tier", to_js("final"))
  js_set(quality, "auto", to_js(false))
  js_set(quality, "resolutionScale", to_js(1.0))
  js_set(quality, "frameWidth", to_js(768))
  js_set(quality, "frameHeight", to_js(480))
  js_set(quality, "ssr", to_js(true))
  js_set(quality, "ao", to_js(true))
  js_set(quality, "bloom", to_js(true))
  js_set(quality, "frameMs", to_js(0.0))
  js_set(quality, "switches", to_js(0))
  js_set(features, "quality", to_js(quality))
  js_set(features, "maxAnisotropy", to_js(16))
  js_set(features, "anisotropy", to_js(1))
  js_set(features, "volumeResolution", to_js(1.0))
  js_set(features, "volumeSteps", to_js(48))
  js_set(features, "parallaxOcclusion", to_js("off"))
  js_set(features, "refraction", to_js("off"))
  js_set(features, "sceneIndirect", to_js("off"))
  js_set(features, "still", to_js("accumulate-rgba16float"))
  js_set(api, "backend", to_js("webgpu"))
  js_set(api, "features", to_js(features))
  js_set(api, "adapterInfo", to_js(webgpu_adapter_info(adapter_value)))
  js_set(api, "device", to_js(device))
  js_set(api, "context", to_js(context))
  js_set(api, "installation", to_js(js_null()))
  js_set(
    api,
    "ensureInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_gpu_custom_meshes(renderer, manifest)
            sync_gpu_custom_textures(renderer, manifest)
            cache_ensure(
              renderer.installation_cache,
              manifest,
              "webgpu",
              @core.MAX_ENTITIES,
            )
          },
        ) catch {
          error => Err(error)
        },
      )
      js_set(api, "installation", installation)
      installation
    }),
  )
  js_set(
    api,
    "prepareInstallation",
    to_js(fn(manifest : JsValue) -> JsPromise[JsValue] {
      let pending = prepare_gpu_installation(renderer, manifest)
      js_promise_then(
        to_js(pending),
        fn(installation : JsValue) -> JsValue {
          js_set(api, "installation", installation)
          installation
        },
        fn(error : JsValue) -> JsValue {
          js_throw(error)
          js_undefined()
        },
      )
    }),
  )
  js_set(
    api,
    "publishInstallation",
    to_js(fn(manifest : JsValue) -> JsValue {
      let installation = js_result(
        Ok(
          {
            sync_gpu_custom_meshes(renderer, manifest)
            sync_gpu_custom_textures(renderer, manifest)
            cache_publish(
              renderer.installation_cache,
              manifest,
              "webgpu",
              @core.MAX_ENTITIES,
            )
          },
        ) catch {
          error => Err(error)
        },
      )
      js_set(api, "installation", installation)
      installation
    }),
  )
  js_set(
    api,
    "retireInstallation",
    to_js(fn(hash : String) -> JsPromise[JsValue] {
      cache_retire(renderer.installation_cache, hash)
    }),
  )
  js_set(
    api,
    "installationStats",
    to_js(fn() -> JsObject { cache_stats(renderer.installation_cache) }),
  )
  js_set(
    api,
    "instanceStats",
    to_js(fn() -> JsObject {
      let stats = js_object_new()
      js_set(stats, "size", to_js(renderer.instance_order.length()))
      js_set(stats, "limit", to_js(INSTANCE_CACHE_LIMIT))
      stats
    }),
  )
  js_set(api, "lastGraph", to_js(js_null()))
  js_set(
    api,
    "render",
    to_js(fn(plan : JsValue, graph : JsValue) -> Unit {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      js_set(api, "lastGraph", to_js(resolved))
      render_webgpu_plan(renderer, plan, resolved) catch {
        error => js_throw(js_error(error.to_string()))
      }
      gpu_frame_mark(renderer)
    }),
  )
  js_set(
    api,
    "framePending",
    to_js(fn() -> Bool { gpu_frame_pending(renderer) }),
  )
  js_set(
    api,
    "renderStill",
    to_js(fn(
      plan : JsValue,
      graph : JsValue,
      samples : Int32,
      aperture : Float,
      focus : Float,
    ) -> Unit {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      render_still(renderer, plan, resolved, samples, aperture, focus) catch {
        error => js_throw(js_error(error.to_string()))
      }
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { gpu_queue_done(renderer.device) }),
  )
  js_set(api, "setProfile", to_js(fn(_enabled : Bool) -> Unit {  }))
  js_set(
    api,
    "setQuality",
    to_js(fn(config : JsValue) -> Unit {
      renderer.quality_ssr = quality_flag(config, "ssr")
      renderer.quality_ao = quality_flag(config, "ao")
      renderer.quality_bloom = quality_flag(config, "bloom")
      renderer.quality_parallax = quality_opt_in(config, "parallaxOcclusion")
      renderer.quality_refraction = quality_opt_in(config, "refraction")
      renderer.quality_indirect = quality_opt_in(config, "sceneIndirect")
      // the pipelines a lever adds are made when the lever turns on, not left to the first
      // draw that would shade with them
      if renderer.quality_refraction > 0.5 || renderer.quality_indirect > 0.5 {
        ignore(
          color_pipelines_of(
            renderer,
            renderer.quality_refraction > 0.5,
            renderer.quality_indirect > 0.5,
          ),
        )
      }
      let level = quality_anisotropy(config, 16)
      if level != renderer.anisotropy {
        apply_gpu_anisotropy(renderer, level)
        publish_gpu_anisotropy(renderer)
      }
      renderer.volume_resolution = quality_volume_resolution(
        config,
        renderer.volume_resolution,
      )
      renderer.volume_steps = quality_volume_steps(
        config,
        renderer.volume_steps,
      )
      js_set(
        renderer.features,
        "volumeResolution",
        to_js(renderer.volume_resolution),
      )
      js_set(renderer.features, "volumeSteps", to_js(renderer.volume_steps))
      js_set(
        renderer.features,
        "refraction",
        to_js(
          if renderer.quality_refraction > 0.5 {
            "two-interface-far-depth"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "sceneIndirect",
        to_js(
          if renderer.quality_indirect > 0.5 {
            "probe-table"
          } else {
            "off"
          },
        ),
      )
      js_set(
        renderer.features,
        "parallaxOcclusion",
        to_js(
          if renderer.quality_parallax > 0.5 {
            "texel-march-shadow8"
          } else {
            "off"
          },
        ),
      )
    }),
  )
  js_set(api, "profileReport", to_js(fn() -> JsArray { js_array_new() }))
  js_set(
    api,
    "profilePasses",
    to_js(fn(
      plan : JsValue,
      graph : JsValue,
      frames : Int32,
    ) -> JsPromise[JsValue] {
      let resolved = if js_is_undefined(graph) {
        build_render_graph(plan)
      } else {
        from_js(graph)
      }
      gpu_profile_passes(renderer, plan, resolved, frames)
    }),
  )
  to_js(api)
}

///|

///|
fn quality_anisotropy(config : JsValue, maximum : Int32) -> Int32 {
  let value = js_get(config, "anisotropy")
  if js_is_undefined(value) || js_is_null(value) {
    return 1
  }
  let requested : Float = from_js(value)
  let level = requested.round().to_int()
  if level < 1 {
    1
  } else if level > maximum {
    maximum
  } else {
    level
  }
}

///|
fn quality_volume_resolution(config : JsValue, current : Float) -> Float {
  let value = js_get(config, "volumeResolution")
  if js_is_undefined(value) || js_is_null(value) {
    return current
  }
  let requested : Float = from_js(value)
  requested.clamp(min=0.25F, max=1.0F)
}

///|
fn quality_volume_steps(config : JsValue, current : Int32) -> Int32 {
  let value = js_get(config, "volumeSteps")
  if js_is_undefined(value) || js_is_null(value) {
    return current
  }
  let requested : Float = from_js(value)
  let steps = requested.round().to_int()
  if steps < 16 {
    16
  } else if steps > 128 {
    128
  } else {
    steps
  }
}

///|
fn publish_gpu_anisotropy(renderer : GpuRenderer) -> Unit {
  js_set(renderer.features, "anisotropy", to_js(renderer.anisotropy))
}

///|
fn resize_renderer(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if width == renderer.width && height == renderer.height {
    return
  }
  renderer.width = width
  renderer.height = height
  js_set(renderer.canvas, "width", to_js(width))
  js_set(renderer.canvas, "height", to_js(height))
  if !js_is_null(renderer.depth_texture) {
    let texture : GpuTexture = from_js(renderer.depth_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.color_texture) {
    let texture : GpuTexture = from_js(renderer.color_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.scene_texture) {
    let texture : GpuTexture = from_js(renderer.scene_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.hdr_color_texture) {
    let texture : GpuTexture = from_js(renderer.hdr_color_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.scene_depth_texture) {
    let texture : GpuTexture = from_js(renderer.scene_depth_texture)
    gpu_texture_destroy(texture)
  }
  if !js_is_null(renderer.back_depth_texture) {
    let texture : GpuTexture = from_js(renderer.back_depth_texture)
    gpu_texture_destroy(texture)
  }
  for name in [renderer.overlay_depth_texture, renderer.overlay_frame] {
    if !js_is_null(name) {
      let texture : GpuTexture = from_js(name)
      gpu_texture_destroy(texture)
    }
  }
  let depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth24plus",
    4,
    0x10,
  )
  let color_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    renderer.format,
    4,
    0x10,
  )
  let hdr_color_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    4,
    0x10,
  )
  let scene_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    1,
    0x10 | 0x04 | 0x01,
  )
  let scene_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10 | 0x04,
  )
  renderer.depth_texture = to_js(depth_texture)
  renderer.color_texture = to_js(color_texture)
  renderer.scene_texture = to_js(scene_texture)
  renderer.depth_view = to_js(gpu_texture_view(depth_texture))
  renderer.color_view = to_js(gpu_texture_view(color_texture))
  renderer.hdr_color_texture = to_js(hdr_color_texture)
  renderer.hdr_color_view = to_js(gpu_texture_view(hdr_color_texture))
  renderer.scene_view = to_js(gpu_texture_view(scene_texture))
  renderer.scene_depth_texture = to_js(scene_depth_texture)
  renderer.scene_depth_view = to_js(gpu_texture_view(scene_depth_texture))
  // the far surface of every transmissive volume, drawn by the batch's own pre-pass
  let back_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10 | 0x04,
  )
  renderer.back_depth_texture = to_js(back_depth_texture)
  renderer.back_depth_view = to_js(gpu_texture_view(back_depth_texture))
  // the reflection source is single-sample, like the WebGL2 one: a copy of the
  // resolved opaque frame, the opaque depth, then the other groups
  let overlay_depth_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    "depth32float",
    1,
    0x10,
  )
  let overlay_frame = gpu_create_texture(
    renderer.device,
    width,
    height,
    "rgba16float",
    1,
    0x10 | 0x04 | 0x02,
  )
  renderer.overlay_depth_texture = to_js(overlay_depth_texture)
  renderer.overlay_depth_view = to_js(gpu_texture_view(overlay_depth_texture))
  renderer.overlay_frame = to_js(overlay_frame)
  renderer.overlay_frame_view = to_js(gpu_texture_view(overlay_frame))
  renderer.scene_version = renderer.scene_version + 1
}

///|
fn set_vec4(
  data : JsFloat32Array,
  offset : Int32,
  x : Float,
  y : Float,
  z : Float,
  w : Float,
) -> Unit {
  float_set(data, offset, x)
  float_set(data, offset + 1, y)
  float_set(data, offset + 2, z)
  float_set(data, offset + 3, w)
}

///|
fn set_js_vec3(
  data : JsFloat32Array,
  offset : Int32,
  value : JsValue,
  w : Float,
) -> Unit {
  let vector = js_vec3(value)
  set_vec4(data, offset, vector.x, vector.y, vector.z, w)
}

///|
fn set_js_color(
  data : JsFloat32Array,
  offset : Int32,
  color : JsArray,
  w : Float,
) -> Unit {
  set_vec4(
    data,
    offset,
    from_js(js_array_get(to_js(color), 0)),
    from_js(js_array_get(to_js(color), 1)),
    from_js(js_array_get(to_js(color), 2)),
    w,
  )
}

///|
fn set_js_matrix(
  data : JsFloat32Array,
  offset : Int32,
  value : JsValue,
  count : Int32,
) -> Unit {
  let values = js_numbers(value)
  for index in 0..<count {
    float_set(data, offset + index, values[index])
  }
}

///|
// the frame's palettes go up once, before the first pass that skins
fn upload_gpu_palette(renderer : GpuRenderer, plan : JsValue) -> Unit {
  let bones = js_get(plan, "bones")
  if !js_is_null(bones) && !js_is_undefined(bones) && js_array_length(bones) > 0 {
    gpu_queue_write_buffer_float(
      renderer.device,
      renderer.palette,
      0,
      from_js(bones),
    )
  }
}

///|
fn write_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  draw : JsValue,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  ssr : Float,
  linear : Float,
  probe~ : Int32 = -1,
) -> Unit raise {
  let data = slot.data
  let camera = js_get(plan, "camera")
  let light_position = js_get(plan, "light")
  // a probe face puts the eye at the probe's centre, turned to the face,
  // with a focal length of one and a square frame of the face's size
  let face = probe >= 0
  let centre = if face {
    renderer.probe_centre
  } else {
    Vec3F::{ x: 0.0F, y: 0.0F, z: 0.0F, }
  }
  let turn = if face { probe_axis(probe) } else { (0.0F, 0.0F, 0.0F) }
  set_js_vec3(data, 0, js_get(draw, "position"), 0.0F)
  set_js_vec3(data, 4, js_get(draw, "scale"), 0.0F)
  set_js_vec3(data, 8, js_get(draw, "rotation"), 0.0F)
  set_js_color(data, 12, draw_base_color(draw, plan), 1.0F)
  if face {
    float_set(data, 16, centre.x)
    float_set(data, 17, centre.y)
    float_set(data, 18, centre.z)
    float_set(data, 19, 0.0F)
    float_set(data, 20, centre.x + turn.0)
    float_set(data, 21, centre.y + turn.1)
    float_set(data, 22, centre.z + turn.2)
    float_set(data, 23, 0.0F)
  } else {
    set_js_vec3(data, 16, js_get(camera, "position"), 0.0F)
    set_js_vec3(data, 20, js_get(camera, "target"), 0.0F)
  }
  set_js_vec3(data, 24, js_get(light_position, "position"), 0.0F)
  set_js_color(data, 28, light, 1.0F)
  let width : Int32 = if face {
    renderer.probe_face
  } else {
    from_js(js_get(plan, "width"))
  }
  let height : Int32 = if face {
    renderer.probe_face
  } else {
    from_js(js_get(plan, "height"))
  }
  let environment = js_get(plan, "environment")
  set_vec4(
    data,
    32,
    Float::from_int(width),
    Float::from_int(height),
    if face {
      1.0F
    } else {
      js_float(camera, "focal")
    },
    js_float(environment, "exposure"),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  set_vec4(data, 36, metallic, roughness, emissive, clearcoat)
  let pattern : Int32 = from_js(js_get(draw, "pattern"))
  let pattern_scale : Float = from_js(js_get(draw, "patternScale"))
  set_vec4(
    data,
    40,
    Float::from_int(pattern),
    pattern_scale,
    Float::from_int(draw_bone_base(draw)),
    if gpu_renderer_mesh(renderer, draw).coloured {
      1.0F
    } else {
      0.0F
    },
  )
  let ambient_color = linear_color(js_string(environment, "ambientColor"))
  set_vec4(
    data,
    44,
    from_js(js_array_get(to_js(ambient_color), 0)),
    from_js(js_array_get(to_js(ambient_color), 1)),
    from_js(js_array_get(to_js(ambient_color), 2)),
    js_float(environment, "ambientIntensity"),
  )
  for index in 0..<16 {
    float_set(data, 48 + index, float_get(light_vp, index))
  }
  set_vec4(
    data,
    64,
    if js_int(draw, "textureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "normalTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "roughnessTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
    if js_int(draw, "emissiveTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  let uv_scale = js_vec2(js_get(draw, "uvScale"))
  let uv_offset = js_vec2(js_get(draw, "uvOffset"))
  set_vec4(data, 68, uv_scale.x, uv_scale.y, uv_offset.x, uv_offset.y)
  float_set(
    data,
    72,
    if js_int(draw, "metallicTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, 73, from_js(js_get(draw, "opacity")))
  float_set(data, 74, from_js(js_get(draw, "transmission")))
  float_set(
    data,
    104,
    from_js(js_get(js_get(plan, "environment"), "skyStrength")),
  )
  float_set(data, 105, from_js(js_get(draw, "absorption")))
  float_set(
    data,
    106,
    from_js(js_get(js_get(plan, "environment"), "shadowSoftness")),
  )
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  for index in 0..<lamp_count {
    let lamp = js_array_get(lamps, index)
    let position = js_vec3(js_get(lamp, "position"))
    let colour = linear_color(js_string(lamp, "color"))
    set_vec4(
      data,
      108 + index * 4,
      position.x,
      position.y,
      position.z,
      js_float(lamp, "intensity"),
    )
    set_vec4(
      data,
      120 + index * 4,
      from_js(js_array_get(to_js(colour), 0)),
      from_js(js_array_get(to_js(colour), 1)),
      from_js(js_array_get(to_js(colour), 2)),
      0.0F,
    )
  }
  float_set(data, 132, Float::from_int(lamp_count))
  // a probe face has none of what reads the frame itself
  float_set(data, 133, if face { 0.0F } else { ssr })
  float_set(data, 134, linear)
  float_set(data, 135, renderer.sky_model)
  float_set(data, 136, renderer.sky_scale)
  float_set(data, 137, renderer.lamp_shadows)
  float_set(data, 138, if face { 0.0F } else { renderer.ao_strength })
  float_set(data, 188, js_float(draw, "specular"))
  float_set(
    data,
    189,
    Float::from_int(opacity_mode_code(js_string(draw, "opacityMode"))),
  )
  float_set(data, 190, js_float(draw, "heightScale"))
  float_set(
    data,
    191,
    if js_int(draw, "aoTextureId") > 0 {
      1.0F
    } else {
      0.0F
    },
  )
  float_set(data, 192, if face { 0.0F } else { renderer.jitter_x })
  float_set(data, 193, if face { 0.0F } else { renderer.jitter_y })
  float_set(data, 196, if face { 0.0F } else { renderer.lens_x })
  float_set(data, 197, if face { 0.0F } else { renderer.lens_y })
  // the lens is off but its focus is not zero: the vertex shader divides by it
  float_set(data, 198, if face { 1.0F } else { renderer.lens_focus })
  float_set(data, 200, renderer.haze)
  float_set(data, 201, renderer.haze_distance)
  float_set(data, 202, 0.0F)
  float_set(data, 203, 0.0F)
  float_set(data, 204, js_float(draw, "scatter"))
  float_set(data, 205, if field_shadow_count(plan) > 0 { 1.0F } else { 0.0F })
  float_set(data, 206, renderer.quality_parallax)
  float_set(data, 208, js_float(draw, "shellEdge"))
  float_set(data, 209, js_float(draw, "shellRim"))
  float_set(data, 210, js_float(draw, "lineWidth"))
  float_set(data, 211, 0.0F)
  for index in 0..<48 {
    float_set(data, 140 + index, float_get(renderer.lamp_matrices, index))
  }
  set_js_matrix(data, 76, js_get(draw, "model"), 16)
  set_js_matrix(data, 92, js_get(draw, "normalMatrix"), 9)
  gpu_queue_write_buffer_float(renderer.device, slot.buffer, 0, data)
}

///|
fn write_shadow_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  light_vp : JsFloat32Array,
  bone_base : Int32,
  view : Int32,
) -> Unit {
  let data = slot.shadow_data
  for index in 0..<16 {
    float_set(data, index, float_get(light_vp, index))
  }
  float_set(data, 16, Float::from_int(bone_base))
  gpu_queue_write_buffer_float(
    renderer.device,
    slot.shadow_buffer,
    view * SHADOW_SLOT_BYTES,
    data,
  )
}

///|
fn depth_attachment(
  view : JsValue,
  store_op : String,
  load_op~ : String = "clear",
  clear~ : Float = 1.0F,
) -> JsObject {
  let attachment = js_object_new()
  js_set(attachment, "view", to_js(view))
  js_set(attachment, "depthClearValue", to_js(clear))
  js_set(attachment, "depthLoadOp", to_js(load_op))
  js_set(attachment, "depthStoreOp", to_js(store_op))
  attachment
}

///|
fn render_webgpu_lamp_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  pass : JsValue,
  lamp : Int32,
  groups : Array[DrawGroup],
) -> Unit raise {
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([js_null()])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(
      depth_attachment(
        renderer.lamp_layer_views[lamp],
        js_string(pass, "storeOp"),
      ),
    ),
  )
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(render_pass, renderer.shadow_pipeline)
  let matrix = lamp_view_projection(plan, lamp)
  for item in 0..<16 {
    float_set(renderer.lamp_shadow_data, item, float_get(matrix, item))
  }
  for caster in shadow_casters(groups) {
    let group = caster.1
    let draw = group.first
    let slot = draw_slot(renderer, caster.0)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(
      renderer,
      slot,
      renderer.lamp_shadow_data,
      draw_bone_base(draw),
      1 + lamp,
    )
    gpu_pass_set_bind_group_at(
      render_pass,
      0,
      slot.shadow_bind_group,
      (1 + lamp) * SHADOW_SLOT_BYTES,
    )
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines {
      continue
    }
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    gpu_pass_draw_indexed_instanced(
      render_pass,
      mesh.index_count,
      instance.count,
    )
  }
  gpu_pass_end(render_pass)
}

///|
fn render_webgpu_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light_vp : JsFloat32Array,
  pass : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([js_null()])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(
      depth_attachment(to_js(renderer.shadow_view), js_string(pass, "storeOp")),
    ),
  )
  let render_pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(render_pass, renderer.shadow_pipeline)
  for caster in shadow_casters(groups) {
    let group = caster.1
    let draw = group.first
    let slot = draw_slot(renderer, caster.0)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(renderer, slot, light_vp, draw_bone_base(draw), 0)
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines {
      continue
    }
    gpu_pass_set_bind_group_at(render_pass, 0, slot.shadow_bind_group, 0)
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    gpu_pass_draw_indexed_instanced(
      render_pass,
      mesh.index_count,
      instance.count,
    )
  }
  gpu_pass_end(render_pass)
}

///|
fn color_attachment(
  view : JsValue,
  resolve : JsValue,
  clear : JsObject,
  load_op : String,
  store_op : String,
) -> JsObject {
  let attachment = js_object_new()
  js_set(attachment, "view", to_js(view))
  if !js_is_null(resolve) {
    js_set(attachment, "resolveTarget", to_js(resolve))
  }
  js_set(attachment, "clearValue", to_js(clear))
  js_set(attachment, "loadOp", to_js(load_op))
  js_set(attachment, "storeOp", to_js(store_op))
  attachment
}

///|
fn draw_color_range(
  renderer : GpuRenderer,
  render_pass : GpuRenderPassEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  start : Int32,
  end : Int32,
  scene_key : String,
  scene_view : JsValue,
  ssr : Float,
  param_pass : Bool,
  hdr : Bool,
  single_sample~ : Bool = false,
  probe~ : Int32 = -1,
) -> Unit raise {
  for index in start..<end {
    let group = groups[index]
    let draw = group.first
    let mesh = gpu_renderer_mesh(renderer, draw)
    if mesh.is_lines && (param_pass || probe >= 0 || mesh.index_count == 0) {
      continue
    }
    let slot = draw_slot(renderer, index)
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_uniform(
      renderer,
      slot,
      draw,
      plan,
      light,
      light_vp,
      ssr,
      if hdr {
        1.0F
      } else {
        0.0F
      },
      probe~,
    )
    if param_pass {
      gpu_pass_set_pipeline(render_pass, renderer.param_pipeline)
    } else {
      // the same three ways the groups are split, additive, blended below full opacity in
      // the automatic mode and opaque; and with the two-interface search where the draw is
      // transmissive and refraction is on, and with the scene's indirect light where the
      // frame reads its table
      let blended = if js_string(draw, "opacityMode") == "additive" {
        2
      } else if (js_float(draw, "opacity") < 0.9999 || draw_is_shell(draw)) &&
        js_string(draw, "opacityMode") == "auto" {
        1
      } else {
        0
      }
      let set = if mesh.is_lines {
        line_pipelines_of(renderer)
      } else {
        let refractive = renderer.quality_refraction > 0.5 &&
          js_float(draw, "transmission") > 0.0001
        // a probe face is drawn without the table: the probe it would read is the one being drawn
        let indirect = renderer.frame_indirect && probe < 0
        color_pipelines_of(renderer, refractive, indirect)
      }
      gpu_pass_set_pipeline(
        render_pass,
        color_pipeline(set, blended, hdr, single_sample),
      )
    }
    let texture = gpu_renderer_texture(renderer, draw)
    let normal = gpu_renderer_normal_texture(renderer, draw)
    let roughness = gpu_renderer_roughness_texture(renderer, draw)
    let emissive = gpu_renderer_emissive_texture(renderer, draw)
    let metallic = gpu_renderer_metallic_texture(renderer, draw)
    let ao_map = gpu_renderer_ao_texture(renderer, draw)
    let height_map = gpu_renderer_height_texture(renderer, draw)
    gpu_pass_set_bind_group(
      render_pass,
      0,
      slot_texture_bind_group(
        renderer,
        slot,
        texture,
        normal,
        roughness,
        emissive,
        metallic,
        ao_map,
        height_map,
        scene_key,
        scene_view,
        renderer.scene_sampler,
      ),
    )
    gpu_pass_set_vertex_buffer(render_pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(render_pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(render_pass, mesh.index_buffer, "uint32")
    gpu_pass_draw_indexed_instanced(
      render_pass,
      mesh.index_count,
      instance.count,
    )
  }
}

///|
// the groups the opaque pass draws, counted from the start of the ordered
// list: everything that neither adds, nor blends in the automatic mode below
// full opacity, nor shows the scene behind it
fn opaque_draw_count(groups : Array[DrawGroup]) -> Int32 {
  let mut count = 0
  for group in groups {
    let opacity : Float = from_js(js_get(group.first, "opacity"))
    let transmission : Float = from_js(js_get(group.first, "transmission"))
    let mode = js_string(group.first, "opacityMode")
    if mode != "additive" &&
      !((opacity < 0.9999 || draw_is_shell(group.first)) && mode == "auto") &&
      transmission <= 0.0001 {
      count = count + 1
    }
  }
  count
}

///|
// what every draw of a frame reads from the renderer: the sky's table and the
// aerial perspective, with the occlusion off. The colour pass sets the same
// before its first draw; the probe runs before it
fn prepare_gpu_probe(renderer : GpuRenderer, plan : JsValue) -> Unit {
  let environment = js_get(plan, "environment")
  renderer.haze = from_js(js_get(environment, "haze"))
  renderer.haze_distance = from_js(js_get(environment, "hazeDistance"))
  let sky_table = js_get(plan, "skyTable")
  if js_is_null(sky_table) || js_is_undefined(sky_table) {
    renderer.sky_key = "white"
    renderer.sky_view = to_js(renderer.white_texture.view)
    renderer.sky_model = 0.0F
  } else {
    renderer.sky_key = "sky"
    renderer.sky_view = frame_texture_view(renderer, sky_table)
    renderer.sky_model = 1.0F
  }
  renderer.sky_scale = js_float(plan, "skyScale")
  renderer.ao_key = "white"
  renderer.ao_view = to_js(renderer.white_texture.view)
}

///|

///|
// whether the plan carries a space-time structure
fn plan_has_structure(plan : JsValue) -> Bool {
  let structure = js_get(plan, "spaceTime")
  !js_is_null(structure) && !js_is_undefined(structure)
}

///|
// where the scene probe stands: at the structure's centre where there is one, else where
// scene_probe_centre puts it
fn gpu_probe_position(
  renderer : GpuRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> Vec3F {
  if plan_has_structure(plan) {
    return js_vec3(js_get(js_get(plan, "spaceTime"), "position"))
  }
  let shapes = renderer.gpu_meshes
  let meshes = renderer.custom_meshes
  scene_probe_centre(plan, groups, opaque_count, fn(
    shape : Int32,
    mesh_id : Int32,
  ) -> (Float, Float, Float) {
    draw_half_extents(
      fn(code : Int32) -> (Float, Float, Float) { shapes[code].half },
      fn(id : Int32) -> (Float, Float, Float) {
        match meshes[id] {
          Some(mesh) => mesh.half
          None => (1.0F, 1.0F, 1.0F)
        }
      },
      shape,
      mesh_id,
    )
  })
}

///|
// what the probe was drawn for: the scene, its installation, the probe's centre,
// the size of a face and the sampler's anisotropy
fn probe_key_of(
  renderer : GpuRenderer,
  plan : JsValue,
  groups : Array[DrawGroup],
  opaque_count : Int32,
) -> String {
  let centre = gpu_probe_position(renderer, plan, groups, opaque_count)
  let snapshot = js_string(plan, "snapshotHashHex")
  let install = js_string(plan, "installHashHex")
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  "\{snapshot}|\{install}|\{centre.x},\{centre.y},\{centre.z}|" +
  "\{face}|\{renderer.anisotropy}"
}

///|
// the scene probe: the opaque scene drawn from the structure's centre into
// six faces of one atlas, by the main program with the eye put at the centre,
// turned to a face and given a focal length of one. The lens is taken to sit
// where the structure is, so what surrounds it is what a bent ray leaves
// toward; a probe from the camera would move the lens to the eye and repeat
// whatever stands in front of the structure beside its own outline. Not drawn
// again while the scene, the centre and the frame are the ones it was drawn
// for. A write to a uniform buffer reaches the GPU before the whole encoder
// runs, so every face is drawn by an encoder of its own and submitted on its
// own; the shadow maps it reads were submitted before this pass began
fn render_webgpu_probe(
  renderer : GpuRenderer,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  groups : Array[DrawGroup],
  count : Int32,
) -> Unit raise {
  let face = probe_face_size(
    js_int(plan, "height"),
    structure=plan_has_structure(plan),
  )
  let key = probe_key_of(renderer, plan, groups, count)
  if renderer.probe_key == key {
    return
  }
  ensure_probe(renderer, face)
  renderer.probe_face = face
  renderer.probe_key = key
  renderer.probe_centre = gpu_probe_position(renderer, plan, groups, count)
  prepare_gpu_probe(renderer, plan)
  let blank = js_object_new()
  js_set(blank, "r", to_js(0.0F))
  js_set(blank, "g", to_js(0.0F))
  js_set(blank, "b", to_js(0.0F))
  js_set(blank, "a", to_js(0.0F))
  let scene_key = "fallback-\{renderer.scene_version}"
  for face_index in 0..<6 {
    // the first face clears the whole atlas; the others keep what is there
    let attachment = color_attachment(
      renderer.post.probe.view,
      js_null(),
      blank,
      if face_index == 0 {
        "clear"
      } else {
        "load"
      },
      "store",
    )
    let descriptor = js_object_new()
    js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
    js_set(
      descriptor,
      "depthStencilAttachment",
      to_js(depth_attachment(to_js(renderer.post.probe_depth.view), "discard")),
    )
    let encoder = gpu_create_command_encoder(renderer.device)
    let pass = gpu_begin_render_pass(encoder, descriptor)
    // the atlas rows run top-down, as the viewport's do
    gpu_pass_set_viewport(
      pass,
      Float::from_int(face_index % 3 * face),
      Float::from_int(face_index / 3 * face),
      Float::from_int(face),
      Float::from_int(face),
    )
    draw_color_range(
      renderer,
      pass,
      plan,
      light,
      light_vp,
      groups,
      0,
      count,
      scene_key,
      to_js(renderer.white_texture.view),
      0.0F,
      false,
      true,
      single_sample=true,
      probe=face_index,
    )
    gpu_pass_end(pass)
    gpu_queue_submit(
      renderer.device,
      js_array_from([to_js(gpu_encoder_finish(encoder))]),
    )
  }
}

///|
fn render_webgpu_color(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  pass : JsValue,
  groups : Array[DrawGroup],
) -> Unit raise {
  let clear = js_object_new()
  js_set(clear, "r", to_js(0.025F))
  js_set(clear, "g", to_js(0.035F))
  js_set(clear, "b", to_js(0.06F))
  js_set(clear, "a", to_js(1.0F))
  let linear_clear = js_object_new()
  js_set(linear_clear, "r", to_js(aces_inverse(display_to_linear(0.025F))))
  js_set(linear_clear, "g", to_js(aces_inverse(display_to_linear(0.035F))))
  js_set(linear_clear, "b", to_js(aces_inverse(display_to_linear(0.06F))))
  js_set(linear_clear, "a", to_js(1.0F))
  let load_op = js_string(pass, "loadOp")
  let store_op = js_string(pass, "storeOp")
  let groups = ordered_groups(plan, groups)
  let mut has_transmission = false
  for group in groups {
    if js_float(group.first, "transmission") > 0.0001 {
      has_transmission = true
    }
  }
  let opaque_count = opaque_draw_count(groups)
  // the scene's indirect light: the frame's probe was drawn before this pass, so its table
  // can be made, once per probe; set before any path returns
  renderer.frame_indirect = renderer.quality_indirect > 0.5 && opaque_count > 0
  if renderer.frame_indirect && renderer.scene_table_key != renderer.probe_key {
    if gpu_profile_step(renderer, "sceneTable") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_scene_table(renderer, encoder, plan)
    renderer.scene_table_key = renderer.probe_key
  }
  let environment = js_get(plan, "environment")
  let ao_strength : Float = from_js(js_get(environment, "aoStrength")) *
    renderer.quality_ao
  let has_ao = ao_strength > 0.0001
  // set before any path returns: a frame that skips the offscreen path must not keep the last occlusion
  renderer.ao_strength = ao_strength
  renderer.ao_key = if has_ao { "ao" } else { "white" }
  if !has_ao {
    renderer.ao_view = to_js(renderer.white_texture.view)
  }
  let has_overlay = opaque_count < groups.length()
  let ssr_strength : Float = from_js(js_get(environment, "ssrStrength")) *
    renderer.quality_ssr
  let mut has_ssr = ssr_strength > 0.0001
  if has_ssr {
    let mut glossy = 0
    for group in groups {
      if group_glossy(group) {
        glossy = glossy + 1
      }
    }
    has_ssr = glossy > 0
  }
  let bloom_strength : Float = from_js(js_get(environment, "bloomStrength")) *
    renderer.quality_bloom
  let has_bloom = bloom_strength > 0.0001
  let has_lens = js_float(environment, "aperture") > 0.0001
  let has_auto_exposure = js_float(environment, "autoExposure") > 0.0001
  let has_volume = js_array_length(js_get(plan, "scatters")) > 0
  let sky_bg : Float = from_js(js_get(environment, "skyBackground"))
  // aerial perspective state, read by write_uniform for every draw of this frame
  renderer.haze = from_js(js_get(environment, "haze"))
  renderer.haze_distance = from_js(js_get(environment, "hazeDistance"))
  let star_field : Float = from_js(js_get(environment, "starField"))
  // the background pass draws the sky and the stars; either one calls for it
  let has_sky_bg = sky_bg > 0.0001 || star_field > 0.0001
  let structure = js_get(plan, "spaceTime")
  let has_structure = !js_is_null(structure) && !js_is_undefined(structure)
  let grade_saturation : Float = from_js(js_get(environment, "gradeSaturation"))
  let grade_contrast : Float = from_js(js_get(environment, "gradeContrast"))
  let grade_vignette : Float = from_js(js_get(environment, "gradeVignette"))
  let grade_lift : Float = from_js(js_get(environment, "gradeLift"))
  let grade_gamma : Float = from_js(js_get(environment, "gradeGamma"))
  let grade_gain : Float = from_js(js_get(environment, "gradeGain"))
  let grade_tone : Float = from_js(js_get(environment, "gradeTone"))
  let has_grading = grade_saturation != 1.0F ||
    grade_contrast != 1.0F ||
    grade_vignette != 0.0F ||
    grade_lift != 0.0F ||
    grade_gamma != 1.0F ||
    grade_gain != 1.0F ||
    grade_tone != 0.0F
  let mut has_refractive = false
  for index in opaque_count..<groups.length() {
    if group_refractive(groups[index]) {
      has_refractive = true
    }
  }
  let fallback_key = "fallback-\{renderer.scene_version}"
  let sky_table = js_get(plan, "skyTable")
  if js_is_null(sky_table) || js_is_undefined(sky_table) {
    renderer.sky_key = "white"
    renderer.sky_view = to_js(renderer.white_texture.view)
    renderer.sky_model = 0.0F
  } else {
    renderer.sky_key = "sky"
    renderer.sky_view = frame_texture_view(renderer, sky_table)
    renderer.sky_model = 1.0F
  }
  renderer.sky_scale = js_float(plan, "skyScale")
  if !has_transmission &&
    !has_ao &&
    !has_bloom &&
    !has_grading &&
    !has_ssr &&
    !has_volume &&
    !has_overlay &&
    !has_sky_bg &&
    !has_structure &&
    !has_lens &&
    !has_auto_exposure &&
    !renderer.still {
    if gpu_profile_step(renderer, "color") {
      gpu_flush(renderer, encoder)
      return
    }
    let attachment = color_attachment(
      renderer.color_view,
      to_js(gpu_current_texture_view(renderer.context)),
      clear,
      load_op,
      "store",
    )
    let descriptor = js_object_new()
    js_set(descriptor, "colorAttachments", to_js(js_array_from([attachment])))
    js_set(
      descriptor,
      "depthStencilAttachment",
      to_js(depth_attachment(to_js(renderer.depth_view), store_op)),
    )
    let render_pass = gpu_begin_render_pass(encoder, descriptor)
    draw_color_range(
      renderer,
      render_pass,
      plan,
      light,
      light_vp,
      groups,
      0,
      groups.length(),
      fallback_key,
      to_js(renderer.white_texture.view),
      0.0F,
      false,
      false,
    )
    gpu_pass_end(render_pass)
    return
  }
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  ensure_post_targets(renderer, width, height)
  // the occlusion only reaches the diffuse albedo, so it is ready before the scene is shaded
  renderer.ao_view = if has_ao {
    renderer.post.ao_blur.view
  } else {
    to_js(renderer.white_texture.view)
  }
  if has_transmission || has_ao || has_ssr || has_volume || has_lens {
    if gpu_profile_step(renderer, "depth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_depth(
      renderer,
      encoder,
      plan,
      groups,
      if has_ssr {
        groups.length()
      } else {
        opaque_count
      },
      target=renderer.scene_depth_view,
    )
  }
  if has_ao {
    if gpu_profile_step(renderer, "ao") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ao(renderer, encoder, plan, width, height)
  }
  if gpu_profile_step(renderer, "opaque") {
    gpu_flush(renderer, encoder)
    return
  }
  let scene_attachment = color_attachment(
    renderer.hdr_color_view,
    renderer.scene_view,
    linear_clear,
    "clear",
    "store",
  )
  let scene_descriptor = js_object_new()
  js_set(
    scene_descriptor,
    "colorAttachments",
    to_js(js_array_from([scene_attachment])),
  )
  js_set(
    scene_descriptor,
    "depthStencilAttachment",
    to_js(
      depth_attachment(
        to_js(renderer.depth_view),
        if has_transmission || has_overlay {
          "store"
        } else {
          store_op
        },
      ),
    ),
  )
  let opaque_pass = gpu_begin_render_pass(encoder, scene_descriptor)
  if has_sky_bg && !has_structure {
    render_webgpu_sky_bg(renderer, opaque_pass, plan, sky_bg, star_field)
  }
  draw_color_range(
    renderer,
    opaque_pass,
    plan,
    light,
    light_vp,
    groups,
    0,
    opaque_count,
    fallback_key,
    to_js(renderer.white_texture.view),
    0.0F,
    false,
    true,
  )
  if has_structure {
    // after the scene's own geometry, which has left its depth: the structure
    // passes only where it stands nearer than that geometry does
    render_webgpu_space_time(
      renderer,
      opaque_pass,
      plan,
      sky_bg,
      star_field,
      opaque_count > 0,
    )
  }
  gpu_pass_end(opaque_pass)
  let mut final_view = renderer.scene_view
  let mut final_key = "scene"
  let scene_key = "scene-\{renderer.scene_version}"
  let reflect_overlay = has_ssr && opaque_count < groups.length()
  let reflect_key = if reflect_overlay {
    "overlay-\{renderer.scene_version}"
  } else {
    scene_key
  }
  let reflect_view = if reflect_overlay {
    renderer.overlay_frame_view
  } else {
    renderer.scene_view
  }
  if reflect_overlay {
    if gpu_profile_step(renderer, "overlay") {
      gpu_flush(renderer, encoder)
      return
    }
    gpu_copy_texture_to_texture(
      encoder,
      renderer.scene_texture,
      renderer.overlay_frame,
      width,
      height,
    )
    render_webgpu_depth(
      renderer,
      encoder,
      plan,
      groups,
      opaque_count,
      target=renderer.overlay_depth_view,
    )
    let overlay_attachment = color_attachment(
      renderer.overlay_frame_view,
      js_null(),
      clear,
      "load",
      "store",
    )
    let overlay_descriptor = js_object_new()
    js_set(
      overlay_descriptor,
      "colorAttachments",
      to_js(js_array_from([overlay_attachment])),
    )
    js_set(
      overlay_descriptor,
      "depthStencilAttachment",
      // stored, not discarded: the reflection's parameter pass tests the opaque
      // depth against this afterwards, and a discarded attachment is undefined
      to_js(
        depth_attachment(
          to_js(renderer.overlay_depth_view),
          "store",
          load_op="load",
        ),
      ),
    )
    let overlay_pass = gpu_begin_render_pass(encoder, overlay_descriptor)
    draw_color_range(
      renderer,
      overlay_pass,
      plan,
      light,
      light_vp,
      groups,
      opaque_count,
      groups.length(),
      scene_key,
      renderer.scene_view,
      0.0F,
      false,
      true,
      single_sample=true,
    )
    gpu_pass_end(overlay_pass)
  }
  if has_ssr {
    // a glossy opaque surface is not drawn a second time: its parameters are
    // written once at the depth of the pre-pass, its reflection is traced at half
    // resolution, and the difference from the analytic sky is added to the scene
    if gpu_profile_step(renderer, "ssrParams") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_params(
      renderer,
      encoder,
      plan,
      light,
      light_vp,
      groups,
      opaque_count,
      if reflect_overlay {
        renderer.overlay_depth_view
      } else {
        renderer.scene_depth_view
      },
    )
    if gpu_profile_step(renderer, "ssrTrace") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_trace(
      renderer, encoder, plan, light, reflect_view, reflect_key, ssr_strength,
    )
    if gpu_profile_step(renderer, "ssrReplace") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_ssr_replace(
      renderer, encoder, plan, light, reflect_key, ssr_strength,
    )
    if !(has_transmission || has_overlay || has_volume) {
      // nothing else is drawn into the scene: resolve what is there
      let resolve_attachment = color_attachment(
        renderer.hdr_color_view,
        renderer.post.final_frame.view,
        clear,
        "load",
        "store",
      )
      let resolve_descriptor = js_object_new()
      js_set(
        resolve_descriptor,
        "colorAttachments",
        to_js(js_array_from([resolve_attachment])),
      )
      gpu_pass_end(gpu_begin_render_pass(encoder, resolve_descriptor))
    }
    final_view = renderer.post.final_frame.view
    final_key = "final"
  }
  if has_volume {
    if gpu_profile_step(renderer, "volume") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_volumes(
      renderer,
      encoder,
      plan,
      invert4(light_view_projection_words(plan)),
    )
  }
  if has_transmission && renderer.quality_refraction > 0.5 {
    // the far surface of every transmissive volume, before the batch reads it
    if gpu_profile_step(renderer, "backDepth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_back_depth(renderer, encoder, plan, groups, opaque_count)
  }
  if has_transmission || has_overlay || has_volume {
    if gpu_profile_step(renderer, "composite") {
      gpu_flush(renderer, encoder)
      return
    }
    let composite_attachment = color_attachment(
      renderer.hdr_color_view,
      renderer.post.final_frame.view,
      clear,
      "load",
      "store",
    )
    let composite_descriptor = js_object_new()
    js_set(
      composite_descriptor,
      "colorAttachments",
      to_js(js_array_from([composite_attachment])),
    )
    js_set(
      composite_descriptor,
      "depthStencilAttachment",
      to_js(
        depth_attachment(to_js(renderer.depth_view), store_op, load_op="load"),
      ),
    )
    let transparent_pass = gpu_begin_render_pass(encoder, composite_descriptor)
    // a refractive surface is not traced here: its reflection comes from the buffer,
    // as an opaque surface's does, once this pass has drawn it
    for index in opaque_count..<groups.length() {
      draw_color_range(
        renderer,
        transparent_pass,
        plan,
        light,
        light_vp,
        groups,
        index,
        index + 1,
        reflect_key,
        reflect_view,
        if has_ssr && !group_refractive(groups[index]) {
          ssr_strength
        } else {
          0.0F
        },
        false,
        true,
      )
    }
    gpu_pass_end(transparent_pass)
    final_view = renderer.post.final_frame.view
    final_key = "final"
    if has_ssr && has_refractive {
      if gpu_profile_step(renderer, "ssrThrough") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_ssr_replace(
        renderer,
        encoder,
        plan,
        light,
        reflect_key,
        ssr_strength,
        transmissive=true,
      )
    }
  }
  if renderer.still {
    // one sample of a still frame: its linear colour joins the accumulation, nothing is presented
    post_write(renderer, POST_PASS_ACCUMULATE, [renderer.still_weight])
    let white = to_js(renderer.white_texture.view)
    run_post_pass(
      renderer,
      encoder,
      renderer.post.accumulate_pipeline,
      POST_PASS_ACCUMULATE,
      post_textures(
        renderer,
        "accumulate-\{final_key}",
        final_view,
        white,
        white,
        white,
        white,
        white_view(renderer),
      ),
      renderer.post.accumulate.view,
      if renderer.still_first {
        "clear"
      } else {
        "load"
      },
      "store",
    )
    return
  }
  if has_lens {
    if gpu_profile_step(renderer, "lensDepth") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_lens_depth(renderer, encoder)
    if gpu_profile_step(renderer, "dof") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_dof(renderer, encoder, plan, final_view, final_key)
  }
  if has_bloom {
    if gpu_profile_step(renderer, "bloom") {
      gpu_flush(renderer, encoder)
      return
    }
    render_webgpu_bloom(
      renderer,
      encoder,
      final_view,
      from_js(js_get(environment, "bloomThreshold")),
    )
  }
  if gpu_profile_step(renderer, "present") {
    gpu_flush(renderer, encoder)
    return
  }
  render_webgpu_present(
    renderer,
    encoder,
    plan,
    final_view,
    to_js(gpu_current_texture_view(renderer.context)),
    load_op,
    "store",
    0.0F,
    bloom_strength,
    final_key,
    lens=has_lens,
  )
}

///|
// frames submitted but not yet off the GPU; a page that renders on requestAnimationFrame
// fills the browser's queue faster than a slow GPU drains it and is then blocked
// for the whole queue at once, so it asks framePending before the next frame
fn gpu_frame_mark(renderer : GpuRenderer) -> Unit {
  renderer.frames_in_flight = renderer.frames_in_flight + 1
  gpu_frame_done(renderer.device, fn() {
    renderer.frames_in_flight = renderer.frames_in_flight - 1
  })
}

///|
fn gpu_frame_pending(renderer : GpuRenderer) -> Bool {
  renderer.frames_in_flight >= 2
}

///|
fn gpu_flush(renderer : GpuRenderer, encoder : GpuCommandEncoder) -> Unit {
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
  renderer.encoder_flushed = true
}

///|
// Prefix timing: every pass counts one step; when the profiler's stop is
// reached the frame ends there, so the difference between two prefixes that
// each waited for the GPU is the cost of the pass between them.
fn gpu_profile_step(renderer : GpuRenderer, name : String) -> Bool {
  if renderer.profile_stop < 0 {
    return false
  }
  renderer.profile_step = renderer.profile_step + 1
  if renderer.profile_step > renderer.profile_stop {
    return true
  }
  if renderer.profile_step == renderer.profile_names.length() + 1 {
    renderer.profile_names.push(name)
  }
  false
}

///|
priv struct GpuProfileRun {
  renderer : GpuRenderer
  plan : JsValue
  graph : JsObject
  names : Array[String]
  totals : Array[Float]
  count : Int32
  mut baseline : Float
  mut prefix : Int32
  mut frame : Int32
}

///|
fn gpu_profile_next(run : GpuProfileRun) -> JsPromise[JsValue] {
  if run.prefix > run.names.length() {
    run.renderer.profile_stop = -1
    let frames = Float::from_int(run.count)
    let frame_total = run.totals[run.names.length() - 1] / frames
    // prefix 0 is an empty submission: the round trip to the GPU that every
    // prefix pays, taken off the first pass
    let baseline = run.baseline / frames
    let passes : Array[JsObject] = []
    for index in 0..<run.names.length() {
      let before = if index == 0 {
        baseline
      } else {
        run.totals[index - 1] / frames
      }
      let entry = js_object_new()
      js_set(entry, "name", to_js(run.names[index]))
      js_set(entry, "ms", to_js(run.totals[index] / frames - before))
      passes.push(entry)
    }
    let report = js_object_new()
    js_set(report, "frameMs", to_js(frame_total))
    js_set(report, "passes", to_js(js_array_from(passes)))
    return js_promise_resolve(to_js(report))
  }
  run.renderer.profile_step = 0
  run.renderer.profile_stop = run.prefix
  let started = performance_now()
  let failure = gpu_profile_render(run.renderer, run.plan, run.graph)
  if failure != "" {
    run.renderer.profile_stop = -1
    return js_promise_reject(js_error(failure))
  }
  js_promise_then(
    to_js(gpu_queue_done(run.renderer.device)),
    fn(_ : JsValue) -> JsValue {
      // the first frame of every prefix warms the caches up and is not counted
      if run.frame > 0 {
        let spent = performance_now() - started
        if run.prefix == 0 {
          run.baseline = run.baseline + spent
        } else {
          run.totals[run.prefix - 1] = run.totals[run.prefix - 1] + spent
        }
      }
      run.frame = run.frame + 1
      if run.frame > run.count {
        run.frame = 0
        run.prefix = run.prefix + 1
      }
      let next = gpu_profile_next(run)
      to_js(next)
    },
    fn(error : JsValue) -> JsValue {
      run.renderer.profile_stop = -1
      js_throw(error)
      js_undefined()
    },
  )
}

///|
fn gpu_profile_render(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
) -> String {
  let failure = try {
    render_webgpu_plan(renderer, plan, graph)
    ""
  } catch {
    error => error.to_string()
  }
  failure
}

///|
fn gpu_profile_passes(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
  frames : Int32,
) -> JsPromise[JsValue] {
  let count = if frames < 1 { 1 } else if frames > 60 { 60 } else { frames }
  renderer.profile_names.clear()
  renderer.profile_step = 0
  renderer.profile_stop = 999
  let failure = gpu_profile_render(renderer, plan, graph)
  renderer.profile_stop = -1
  if failure != "" {
    return js_promise_reject(js_error(failure))
  }
  let names : Array[String] = []
  for name in renderer.profile_names {
    names.push(name)
  }
  renderer.profile_stop = -1
  let totals : Array[Float] = []
  for _ in 0..<names.length() {
    totals.push(0.0F)
  }
  gpu_profile_next(GpuProfileRun::{
    renderer,
    plan,
    graph,
    names,
    totals,
    count,
    baseline: 0.0F,
    prefix: 0,
    frame: 0,
  })
}

///|
fn render_still(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
  samples : Int32,
  aperture : Float,
  focus : Float,
) -> Unit raise {
  let count = if samples < 1 { 1 } else if samples > 64 { 64 } else { samples }
  if count == 1 && aperture <= 0.0 {
    render_webgpu_plan(renderer, plan, graph)
    return
  }
  renderer.still = true
  renderer.still_weight = 1.0 / Float::from_int(count)
  for sample in 1..<=count {
    renderer.still_first = sample == 1
    // the shadow maps do not depend on the sample, so only the first one renders them
    renderer.still_shadows = sample == 1
    // the scene target is 4x multisampled, so each sample only moves a quarter
    // pixel: every subsample then sweeps its own quarter of the pixel
    renderer.jitter_x = (
        (Float::from_int(sample) - 0.5) / Float::from_int(count) - 0.5
      ) *
      0.25
    renderer.jitter_y = (radical_inverse(sample, 2) - 0.5) * 0.25
    let turn = 6.2831853F * radical_inverse(sample, 7)
    let reach = aperture * radical_inverse(sample, 5).sqrt()
    renderer.lens_x = reach * Float::from_double(@math.cos(turn.to_double()))
    renderer.lens_y = reach * Float::from_double(@math.sin(turn.to_double()))
    // the shader divides by the focus distance, so it never reaches zero
    renderer.lens_focus = if focus < 0.05F { 0.05F } else { focus }
    render_webgpu_plan(renderer, plan, graph)
  }
  renderer.still = false
  renderer.still_first = false
  renderer.still_shadows = false
  renderer.jitter_x = 0.0
  renderer.jitter_y = 0.0
  renderer.lens_x = 0.0
  renderer.lens_y = 0.0
  renderer.lens_focus = 1.0
  // bloom and present run once over the mean
  let environment = js_get(plan, "environment")
  let bloom = js_float(environment, "bloomStrength") * renderer.quality_bloom
  let encoder = gpu_create_command_encoder(renderer.device)
  if bloom > 0.0001 {
    render_webgpu_bloom(
      renderer,
      encoder,
      renderer.post.accumulate.view,
      js_float(environment, "bloomThreshold"),
    )
  }
  render_webgpu_present(
    renderer,
    encoder,
    plan,
    renderer.post.accumulate.view,
    to_js(gpu_current_texture_view(renderer.context)),
    "clear",
    "store",
    0.0F,
    bloom,
    "still",
  )
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
}

///|
fn render_webgpu_plan(
  renderer : GpuRenderer,
  plan : JsValue,
  graph : JsObject,
) -> Unit raise {
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  resize_renderer(renderer, width, height)
  let mut encoder = gpu_create_command_encoder(renderer.device)
  renderer.encoder_flushed = false
  let light_color : String = from_js(js_get(js_get(plan, "light"), "color"))
  let light = linear_color(light_color)
  let light_vp = light_view_projection(plan)
  let groups = group_draws(plan)
  let lamps = js_get(plan, "lamps")
  let lamp_count = js_array_length(lamps)
  renderer.lamp_shadows = from_js(
    js_get(js_get(plan, "environment"), "lampShadows"),
  )
  for lamp in 0..<lamp_count {
    let matrix = lamp_view_projection(plan, lamp)
    for item in 0..<16 {
      float_set(
        renderer.lamp_matrices,
        lamp * 16 + item,
        float_get(matrix, item),
      )
    }
  }
  js_set(
    renderer.features,
    "shadowLights",
    to_js(if renderer.lamp_shadows > 0.0001 && lamp_count > 0 { 4 } else { 1 }),
  )
  upload_gpu_palette(renderer, plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      if renderer.still && !renderer.still_shadows {
        continue
      }
      if gpu_profile_step(renderer, "shadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_shadow(renderer, encoder, plan, light_vp, pass, groups)
    } else if js_string(pass, "kind") == "lampShadow" {
      if renderer.still && !renderer.still_shadows {
        continue
      }
      if gpu_profile_step(renderer, "lampShadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_lamp_shadow(
        renderer,
        encoder,
        plan,
        pass,
        js_int(pass, "lamp"),
        groups,
      )
    } else if js_string(pass, "kind") == "fieldShadow" {
      if gpu_profile_step(renderer, "fieldShadow") {
        gpu_flush(renderer, encoder)
        return
      }
      render_webgpu_field_shadow(renderer, encoder, plan)
    } else if js_string(pass, "kind") == "probe" {
      if gpu_profile_step(renderer, "probe") {
        gpu_flush(renderer, encoder)
        return
      }
      // the shadow maps the probe reads are in the encoder: it goes to the GPU
      // before the probe's own encoders, and the frame goes on in a new one.
      // Only when the probe is drawn again: a frame that keeps the probe keeps
      // its one submission too
      if probe_key_of(renderer, plan, groups, opaque_draw_count(groups)) !=
        renderer.probe_key {
        let ordered = ordered_groups(plan, groups)
        let count = opaque_draw_count(ordered)
        if count > 0 {
          gpu_flush(renderer, encoder)
          render_webgpu_probe(renderer, plan, light, light_vp, ordered, count)
          encoder = gpu_create_command_encoder(renderer.device)
          renderer.encoder_flushed = false
        }
      }
    } else {
      // the probe of the scene's indirect light where no structure asks for one: the
      // opaque scene from the centre of what the frame shows, in small faces, by encoders
      // of its own before the frame's colour pass, as the structure's is
      if renderer.quality_indirect > 0.5 && !plan_has_structure(plan) {
        let ordered = ordered_groups(plan, groups)
        let count = opaque_draw_count(ordered)
        if count > 0 &&
          probe_key_of(renderer, plan, ordered, count) != renderer.probe_key {
          if gpu_profile_step(renderer, "probe") {
            gpu_flush(renderer, encoder)
            return
          }
          gpu_flush(renderer, encoder)
          render_webgpu_probe(renderer, plan, light, light_vp, ordered, count)
          encoder = gpu_create_command_encoder(renderer.device)
          renderer.encoder_flushed = false
        }
      }
      render_webgpu_color(
        renderer, encoder, plan, light, light_vp, pass, groups,
      )
    }
  }
  if renderer.encoder_flushed {
    return
  }
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
  release_retired_buffers(renderer)
}

///|
pub fn create_webgpu_renderer(canvas : JsValue) -> JsPromise[JsValue] {
  webgpu_create_ffi(canvas, fn(
    canvas_value : JsValue,
    adapter_value : JsValue,
    device_value : JsValue,
  ) -> JsValue {
    create_webgpu_renderer_state(canvas_value, adapter_value, device_value)
  })
}
