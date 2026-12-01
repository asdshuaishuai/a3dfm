///|
const POST_SHADER : String =
  #|
  #|struct PostUniforms {
  #|  value0: vec4f,
  #|  value1: vec4f,
  #|  value2: vec4f,
  #|  value3: vec4f,
  #|  value4: vec4f,
  #|  value5: vec4f,
  #|  value6: vec4f,
  #|  value7: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> post: PostUniforms;
  #|@group(1) @binding(1) var source: texture_2d<f32>;
  #|@group(1) @binding(2) var auxA: texture_2d<f32>;
  #|@group(1) @binding(3) var auxB: texture_2d<f32>;
  #|@group(1) @binding(4) var auxC: texture_2d<f32>;
  #|@group(1) @binding(5) var auxD: texture_2d<f32>;
  #|@group(1) @binding(6) var sceneDepth: texture_depth_2d;
  #|@group(1) @binding(7) var postSampler: sampler;
  #|
  #|struct PostVertexOutput {
  #|  @builtin(position) position: vec4f,
  #|  @location(0) uv: vec2f,
  #|};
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
  #|fn textureUv(uv: vec2f) -> vec2f {
  #|  return vec2f(uv.x, 1.0 - uv.y);
  #|}
  #|
  #|fn fetchColor(tex: texture_2d<f32>, uv: vec2f) -> vec3f {
  #|  let clamped = clamp(uv, vec2f(0.001), vec2f(0.999));
  #|  return textureSampleLevel(tex, postSampler, textureUv(clamped), 0.0).rgb;
  #|}
  #|
  #|fn fetchScalar(tex: texture_2d<f32>, uv: vec2f) -> f32 {
  #|  let clamped = clamp(uv, vec2f(0.001), vec2f(0.999));
  #|  return textureSampleLevel(tex, postSampler, textureUv(clamped), 0.0).r;
  #|}
  #|
  #|fn linearDepth(d: f32) -> f32 {
  #|  let nearPlane = 0.05;
  #|  let farPlane = 200.0;
  #|  let z = d * 2.0 - 1.0;
  #|  return (2.0 * nearPlane * farPlane) / ((farPlane + nearPlane) - z * (farPlane - nearPlane));
  #|}
  #|
  #|fn postAces(x: vec3f) -> vec3f {
  #|  let top = x * (2.51 * x + vec3f(0.03));
  #|  return clamp(top / (top + 2.43 * (0.14 * x + vec3f(0.59)) + vec3f(0.0001)), vec3f(0.0), vec3f(1.0));
  #|}
  #|
  #|fn postSrgb(value: vec3f) -> vec3f {
  #|  let low = value * 12.92;
  #|  let high = 1.055 * pow(max(value, vec3f(0.0)), vec3f(1.0 / 2.4)) - 0.055;
  #|  return select(high, low, value <= vec3f(0.0031308));
  #|}
  #|
  #|fn viewPoint(uv: vec2f, d: f32) -> vec3f {
  #|  let z = linearDepth(d);
  #|  let ndc = vec2f(uv.x * 2.0 - 1.0, uv.y * 2.0 - 1.0);
  #|  return vec3f(ndc.x * post.value1.x * z / post.value1.y, ndc.y * z / post.value1.y, z);
  #|}
  #|
  #|fn hashRotation(p: vec2f) -> f32 {
  #|  return fract(sin(dot(p, vec2f(12.9898, 78.233))) * 43758.5453);
  #|}
  #|
  #|fn clampPixel(p: vec2i) -> vec2i {
  #|  return clamp(p, vec2i(0), vec2i(post.value0.xy) - vec2i(1));
  #|}
  #|
  #|fn fetchDepth(p: vec2i) -> f32 {
  #|  let clamped = clampPixel(p);
  #|  let row = i32(post.value0.y) - 1 - clamped.y;
  #|  return textureLoad(sceneDepth, vec2i(clamped.x, row), 0);
  #|}
  #|
  #|fn tapPoint(p: vec2i, fallback: f32) -> vec3f {
  #|  let clamped = clampPixel(p);
  #|  let d = fetchDepth(clamped);
  #|  let uv = (vec2f(clamped) + 0.5) / post.value0.xy;
  #|  return viewPoint(uv, select(fallback, d, d < 0.9999));
  #|}
  #|
  #|fn viewNormal(px: vec2i, d: f32) -> vec3f {
  #|  let plus = tapPoint(px + vec2i(1, 1), d);
  #|  let minus = tapPoint(px - vec2i(1, 1), d);
  #|  let crossA = tapPoint(px + vec2i(1, -1), d);
  #|  let crossB = tapPoint(px - vec2i(1, -1), d);
  #|  var normal = cross(plus - minus, crossA - crossB);
  #|  let size = length(normal);
  #|  if (size < 1.0e-20) {
  #|    normal = vec3f(0.0, 0.0, -1.0);
  #|  } else {
  #|    normal = normal / size;
  #|  }
  #|  if (normal.z > 0.0) {
  #|    normal = -normal;
  #|  }
  #|  return normal;
  #|}
  #|
  #|@fragment
  #|fn ssaoMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let size = post.value0.xy;
  #|  let px = clampPixel(vec2i(round(input.uv * size)));
  #|  let d = fetchDepth(px);
  #|  if (d >= 0.9999) {
  #|    return vec4f(1.0);
  #|  }
  #|  let uv = (vec2f(px) + 0.5) / size;
  #|  let center = viewPoint(uv, d);
  #|  let normal = viewNormal(px, d);
  #|  let angle = hashRotation(input.uv * post.value0.zw) * 6.2831853;
  #|  var occlusion = 0.0;
  #|  for (var i: i32 = 0; i < 24; i = i + 1) {
  #|    let fi = f32(i);
  #|    let a = angle + fi * 2.3999632;
  #|    let r = sqrt((fi + 0.5) / 24.0) * post.value1.z;
  #|    let offsetX = cos(a) * r * post.value1.y / (post.value1.x * center.z) * 0.5;
  #|    let offsetY = sin(a) * r * post.value1.y / center.z * 0.5;
  #|    let samplePx = px + vec2i(i32(round(offsetX * size.x)), i32(round(-offsetY * size.y)));
  #|    let sd = fetchDepth(samplePx);
  #|    if (sd < 0.9999) {
  #|      let suv = (vec2f(clampPixel(samplePx)) + 0.5) / size;
  #|      let samplePoint = viewPoint(suv, sd);
  #|      let delta = samplePoint - center;
  #|      let sampleDistance = length(delta);
  #|      let bias = 0.03 + center.z * 0.003;
  #|      if (sampleDistance < post.value1.z && dot(delta, normal) > bias) {
  #|        occlusion = occlusion + 1.0 - sampleDistance / post.value1.z;
  #|      }
  #|    }
  #|  }
  #|  return vec4f(clamp(1.0 - occlusion / 8.0, 0.0, 1.0));
  #|}
  #|
  #|@fragment
  #|fn aoBlurMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let texel = post.value0.zw;
  #|  let uv = input.uv;
  #|  var sum = fetchScalar(auxA, uv) * 0.25;
  #|  sum = sum + fetchScalar(auxA, uv + vec2f(texel.x, 0.0)) * 0.125;
  #|  sum = sum + fetchScalar(auxA, uv - vec2f(texel.x, 0.0)) * 0.125;
  #|  sum = sum + fetchScalar(auxA, uv + vec2f(0.0, texel.y)) * 0.125;
  #|  sum = sum + fetchScalar(auxA, uv - vec2f(0.0, texel.y)) * 0.125;
  #|  sum = sum + fetchScalar(auxA, uv + texel) * 0.0625;
  #|  sum = sum + fetchScalar(auxA, uv - texel) * 0.0625;
  #|  sum = sum + fetchScalar(auxA, uv + vec2f(texel.x, -texel.y)) * 0.0625;
  #|  sum = sum + fetchScalar(auxA, uv + vec2f(-texel.x, texel.y)) * 0.0625;
  #|  return vec4f(sum);
  #|}
  #|
  #|@fragment
  #|fn bloomExtractMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let color = fetchColor(source, input.uv);
  #|  let luminance = dot(color, vec3f(0.2126, 0.7152, 0.0722));
  #|  let excess = max(luminance - post.value1.w, 0.0);
  #|  return vec4f(color * (excess / max(luminance, 0.0001)), 1.0);
  #|}
  #|
  #|@fragment
  #|fn bloomBlurMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let direction = post.value0.zw;
  #|  let uv = input.uv;
  #|  var sum = fetchColor(source, uv) * 0.227027;
  #|  sum = sum + fetchColor(source, uv + direction) * 0.1945946;
  #|  sum = sum + fetchColor(source, uv - direction) * 0.1945946;
  #|  sum = sum + fetchColor(source, uv + direction * 2.0) * 0.1216216;
  #|  sum = sum + fetchColor(source, uv - direction * 2.0) * 0.1216216;
  #|  sum = sum + fetchColor(source, uv + direction * 3.0) * 0.054054;
  #|  sum = sum + fetchColor(source, uv - direction * 3.0) * 0.054054;
  #|  sum = sum + fetchColor(source, uv + direction * 4.0) * 0.016216;
  #|  sum = sum + fetchColor(source, uv - direction * 4.0) * 0.016216;
  #|  return vec4f(sum, 1.0);
  #|}
  #|
  #|@fragment
  #|fn bloomDownsampleMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let offset = post.value0.zw * 0.5;
  #|  let uv = input.uv;
  #|  var sum = fetchColor(source, uv + vec2f(-offset.x, offset.y));
  #|  sum = sum + fetchColor(source, uv + vec2f(offset.x, offset.y));
  #|  sum = sum + fetchColor(source, uv + vec2f(-offset.x, -offset.y));
  #|  sum = sum + fetchColor(source, uv + vec2f(offset.x, -offset.y));
  #|  return vec4f(sum * 0.25, 1.0);
  #|}
  #|
  #|@fragment
  #|fn accumulateMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  return vec4f(fetchColor(source, input.uv) * post.value0.x, post.value0.x);
  #|}
  #|
  #|@fragment
  #|fn presentMain(input: PostVertexOutput) -> @location(0) vec4f {
  #|  let uv = clamp(input.uv, vec2f(0.001), vec2f(0.999));
  #|  let color = fetchColor(source, uv);
  #|  let ao = fetchScalar(auxA, uv);
  #|  let bloom = fetchColor(auxB, uv) * 0.5 + fetchColor(auxC, uv) * 0.3 + fetchColor(auxD, uv) * 0.2;
  #|  var graded = color * mix(1.0, ao, post.value2.z) + bloom * post.value2.w;
  #|  if (post.value4.w > 0.5) {
  #|    graded = postSrgb(postAces(graded));
  #|  }
  #|  if (post.value4.z > 0.5) {
  #|    graded = clamp((graded * (2.51 * graded + vec3f(0.03))) / (graded * (2.43 * graded + vec3f(0.59)) + vec3f(0.14)), vec3f(0.0), vec3f(1.0));
  #|  }
  #|  if (post.value3.w != 0.0 || post.value4.x != 1.0 || post.value4.y != 1.0) {
  #|    graded = pow(clamp(graded * post.value4.y + vec3f(post.value3.w), vec3f(0.0), vec3f(1.0)), vec3f(1.0 / post.value4.x));
  #|  }
  #|  if (post.value3.x != 1.0) {
  #|    let luma = dot(graded, vec3f(0.2126, 0.7152, 0.0722));
  #|    graded = mix(vec3f(luma), graded, post.value3.x);
  #|  }
  #|  if (post.value3.y != 1.0) {
  #|    graded = clamp((graded - vec3f(0.5)) * post.value3.y + vec3f(0.5), vec3f(0.0), vec3f(1.0));
  #|  }
  #|  if (post.value3.z > 0.0) {
  #|    let d = distance(uv, vec2f(0.5)) * 1.41421356;
  #|    graded = graded * (1.0 - post.value3.z * smoothstep(0.4, 1.0, d));
  #|  }
  #|  return vec4f(graded, 1.0);
  #|}
  #|

///|
const VOLUME_SHADER : String =
  #|struct VolumeUniforms {
  #|  cameraPosition: vec4f,
  #|  cameraTarget: vec4f,
  #|  viewport: vec4f,
  #|  centre: vec4f,
  #|  halfExtent: vec4f,
  #|  density: vec4f,
  #|  ambient: vec4f,
  #|  light: vec4f,
  #|  shading: vec4f,
  #|  lightPosition: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> volume: VolumeUniforms;
  #|@group(1) @binding(1) var volumeDensity: texture_3d<f32>;
  #|@group(1) @binding(2) var volumeColour: texture_3d<f32>;
  #|@group(1) @binding(3) var volumeDepth: texture_depth_2d;
  #|@group(1) @binding(4) var volumeSampler: sampler;
  #|
  #|struct VolumeOutput {
  #|  @location(0) colour: vec4f,
  #|};
  #|
  #|fn linearDepth(d: f32) -> f32 {
  #|  let nearPlane = 0.05;
  #|  let farPlane = 200.0;
  #|  let z = d * 2.0 - 1.0;
  #|  return (2.0 * nearPlane * farPlane) / ((farPlane + nearPlane) - z * (farPlane - nearPlane));
  #|}
  #|
  #|fn volumeAces(x: vec3f) -> vec3f {
  #|  let top = x * (2.51 * x + vec3f(0.03));
  #|  return clamp(top / (top + 2.43 * (0.14 * x + vec3f(0.59)) + vec3f(0.0001)), vec3f(0.0), vec3f(1.0));
  #|}
  #|
  #|fn volumeSrgb(value: vec3f) -> vec3f {
  #|  let low = value * 12.92;
  #|  let high = 1.055 * pow(max(value, vec3f(0.0)), vec3f(1.0 / 2.4)) - 0.055;
  #|  return select(high, low, value <= vec3f(0.0031308));
  #|}
  #|
  #|@fragment
  #|fn volumeMain(@builtin(position) position: vec4f) -> VolumeOutput {
  #|  let viewport = volume.viewport.xy;
  #|  let ndc = vec2f(position.x / viewport.x * 2.0 - 1.0, 1.0 - position.y / viewport.y * 2.0);
  #|  let origin = volume.cameraPosition.xyz;
  #|  let forward = normalize(volume.cameraTarget.xyz - origin);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  let focal = volume.viewport.z;
  #|  let direction = normalize(forward + right * (ndc.x * viewport.x / viewport.y / focal) + up * (ndc.y / focal));
  #|  let safe = select(vec3f(1e-5), direction, abs(direction) >= vec3f(1e-5));
  #|  let corner = volume.centre.xyz - volume.halfExtent.xyz;
  #|  let size = 2.0 * volume.halfExtent.xyz;
  #|  let nearPlane = (corner - origin) / safe;
  #|  let farPlane = (corner + size - origin) / safe;
  #|  let small = min(nearPlane, farPlane);
  #|  let large = max(nearPlane, farPlane);
  #|  let entry = max(max(small.x, small.y), small.z);
  #|  let stop = min(min(large.x, large.y), large.z);
  #|  let depth = textureLoad(volumeDepth, vec2i(min(position.xy, viewport - vec2f(1.0))), 0);
  #|  var surface = 1e9;
  #|  if (depth < 1.0) {
  #|    surface = linearDepth(depth) / max(dot(direction, forward), 1e-4);
  #|  }
  #|  let start = max(entry, 0.0);
  #|  let end = min(stop, surface);
  #|  var output: VolumeOutput;
  #|  output.colour = vec4f(0.0);
  #|  if (end <= start) {
  #|    return output;
  #|  }
  #|  let stepLength = (end - start) / 48.0;
  #|  let light = volume.ambient.rgb * volume.ambient.w * 0.6 + volume.light.rgb * 0.5;
  #|  let ambientLight = volume.ambient.rgb * volume.ambient.w * 0.6;
  #|  let shaped = volume.shading.y > 0.0 || volume.shading.x > 0.0;
  #|  var transmit = 1.0;
  #|  var accumulated = vec3f(0.0);
  #|  for (var i = 0; i < 48; i++) {
  #|    let location = origin + direction * (start + (f32(i) + 0.5) * stepLength);
  #|    let uvw = (location - corner) / size;
  #|    let density = textureSampleLevel(volumeDensity, volumeSampler, uvw, 0.0).r * volume.density.x;
  #|    if (density > 0.0) {
  #|      let alpha = 1.0 - exp(-density * volume.density.y * stepLength);
  #|      let colour = textureSampleLevel(volumeColour, volumeSampler, uvw, 0.0).rgb;
  #|      var sampleLight = light;
  #|    if shaped {
  #|      // the key light is marched through the field from the sample: Beer-Lambert along that
  #|      // ray, then the Henyey-Greenstein phase (scaled so isotropic scattering reads 1)
  #|      let toLight = volume.lightPosition.xyz - location;
  #|      let lightDistance = length(toLight);
  #|      let lightDirection = toLight / max(lightDistance, 1e-4);
  #|      let lightSafe = select(vec3f(1e-5), lightDirection, abs(lightDirection) >= vec3f(1e-5));
  #|      let lightNear = (corner - location) / lightSafe;
  #|      let lightFar = (corner + size - location) / lightSafe;
  #|      let lightLarge = max(lightNear, lightFar);
  #|      let lightMarch = min(min(min(lightLarge.x, lightLarge.y), lightLarge.z), lightDistance);
  #|      let steps = i32(volume.shading.y + 0.5);
  #|      let lightStep = lightMarch / f32(steps);
  #|      var opticalDepth = 0.0;
  #|      for (var j = 0; j < steps; j++) {
  #|        let lightPoint = location + lightDirection * ((f32(j) + 0.5) * lightStep);
  #|        opticalDepth += textureSampleLevel(volumeDensity, volumeSampler, (lightPoint - corner) / size, 0.0).r * volume.density.x * lightStep;
  #|      }
  #|      let shadow = exp(-opticalDepth * volume.density.y);
  #|      let cosTheta = dot(direction, lightDirection);
  #|      let g = volume.shading.x;
  #|      let phase = (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * cosTheta, 1e-4), 1.5);
  #|      sampleLight = ambientLight + volume.light.rgb * (0.5 * shadow * phase);
  #|    }
  #|      let lit = colour * sampleLight * volume.density.z * volume.viewport.w;
  #|      accumulated += transmit * alpha * select(volumeSrgb(volumeAces(lit)), lit, volume.density.w > 0.5);
  #|      transmit *= 1.0 - alpha;
  #|      if (transmit < 0.01) {
  #|        break;
  #|      }
  #|    }
  #|  }
  #|  let alphaTotal = 1.0 - transmit;
  #|  output.colour = vec4f(accumulated / max(alphaTotal, 1e-4), alphaTotal);
  #|  return output;
  #|}
  #|

///|
const POST_PASS_SSAO : Int32 = 0

///|
const POST_PASS_AO_BLUR : Int32 = 1

///|
const POST_PASS_BLOOM_EXTRACT : Int32 = 2

///|
const POST_PASS_BLOOM_HORIZONTAL : Int32 = 3

///|
const POST_PASS_BLOOM_VERTICAL : Int32 = 4

///|
const POST_PASS_LEVEL1_DOWNSAMPLE : Int32 = 5

///|
const POST_PASS_LEVEL1_HORIZONTAL : Int32 = 6

///|
const POST_PASS_LEVEL1_VERTICAL : Int32 = 7

///|
const POST_PASS_LEVEL2_DOWNSAMPLE : Int32 = 8

///|
const POST_PASS_LEVEL2_HORIZONTAL : Int32 = 9

///|
const POST_PASS_LEVEL2_VERTICAL : Int32 = 10

///|
const POST_PASS_PRESENT : Int32 = 11

///|
const POST_PASS_VOLUME : Int32 = 12

///|
const POST_PASS_ACCUMULATE : Int32 = 13

///|
const POST_PASS_COUNT : Int32 = 14

///|
const POST_UNIFORM_FLOATS : Int32 = 40

///|
priv struct GpuTarget {
  texture : JsValue
  view : JsValue
  width : Int32
  height : Int32
}

///|
priv struct GpuPostPass {
  buffer : GpuBuffer
  data : JsFloat32Array
  bind_group : GpuBindGroup
}

///|
priv struct GpuPost {
  texture_layout : GpuBindGroupLayout
  sampler : GpuSampler
  ssao_pipeline : GpuRenderPipeline
  ao_blur_pipeline : GpuRenderPipeline
  bloom_pipeline : GpuRenderPipeline
  bloom_blur_pipeline : GpuRenderPipeline
  bloom_downsample_pipeline : GpuRenderPipeline
  present_pipeline : GpuRenderPipeline
  accumulate_pipeline : GpuRenderPipeline
  depth_pipeline : GpuRenderPipeline
  depth_buffer : GpuBuffer
  depth_data : JsFloat32Array
  depth_bind_group : GpuBindGroup
  volume_texture_layout : GpuBindGroupLayout
  volume_pipeline : GpuRenderPipeline
  volume_groups : JsObject
  frame_keys : Array[String]
  frame_textures : Array[GpuTexture]
  frame_views : Array[JsValue]
  frame_shapes : Array[Int32]
  passes : Array[GpuPostPass]
  mut ao : GpuTarget
  mut ao_blur : GpuTarget
  mut bloom : GpuTarget
  mut bloom_temporary : GpuTarget
  mut level1 : GpuTarget
  mut level1_temporary : GpuTarget
  mut level2 : GpuTarget
  mut level2_temporary : GpuTarget
  mut final_frame : GpuTarget
  mut accumulate : GpuTarget
  mut groups : JsObject
  mut version : Int32
  mut width : Int32
  mut height : Int32
}

///|
fn empty_target() -> GpuTarget {
  GpuTarget::{ texture: js_null(), view: js_null(), width: 0, height: 0, }
}

///|
fn uniform_layout_descriptor() -> JsObject {
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(js_array_from([layout_entry(0, "buffer", js_object_new())])),
  )
  descriptor
}

///|
fn post_texture_layout_descriptor() -> JsObject {
  let entries : Array[JsObject] = []
  for binding in [1, 2, 3, 4, 5] {
    entries.push(layout_entry(binding, "texture", sampler_type("float")))
  }
  entries.push(layout_entry(6, "texture", sampler_type("depth")))
  entries.push(layout_entry(7, "sampler", sampler_type("filtering")))
  let descriptor = js_object_new()
  js_set(descriptor, "entries", to_js(js_array_from(entries)))
  descriptor
}

///|
fn create_post_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  entry : String,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_blended_post_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  entry : String,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let component = js_object_new()
  js_set(component, "operation", to_js("add"))
  js_set(component, "srcFactor", to_js("one"))
  js_set(component, "dstFactor", to_js("one"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(component))
  js_set(blend, "alpha", to_js(component))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js(entry))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn volume_texture_layout_descriptor() -> JsObject {
  let volume = js_object_new()
  js_set(volume, "sampleType", to_js("float"))
  js_set(volume, "viewDimension", to_js("3d"))
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        layout_entry(1, "texture", volume),
        layout_entry(2, "texture", volume),
        layout_entry(3, "texture", sampler_type("depth")),
        layout_entry(4, "sampler", sampler_type("filtering")),
      ]),
    ),
  )
  descriptor
}

///|
fn create_volume_pipeline(
  device : GpuDevice,
  vertex_shader : GpuShaderModule,
  fragment_shader : GpuShaderModule,
  format : String,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(vertex_shader))
  js_set(vertex, "entryPoint", to_js("postVertex"))
  let empty : Array[JsObject] = []
  js_set(vertex, "buffers", to_js(js_array_from(empty)))
  let target = js_object_new()
  js_set(target, "format", to_js(format))
  let color_blend = js_object_new()
  js_set(color_blend, "srcFactor", to_js("src-alpha"))
  js_set(color_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(color_blend, "operation", to_js("add"))
  let alpha_blend = js_object_new()
  js_set(alpha_blend, "srcFactor", to_js("one"))
  js_set(alpha_blend, "dstFactor", to_js("one-minus-src-alpha"))
  js_set(alpha_blend, "operation", to_js("add"))
  let blend = js_object_new()
  js_set(blend, "color", to_js(color_blend))
  js_set(blend, "alpha", to_js(alpha_blend))
  js_set(target, "blend", to_js(blend))
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("volumeMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(4))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "multisample", to_js(multisample))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_depth_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
  pipeline_layout : JsValue,
) -> GpuRenderPipeline {
  let vertex = js_object_new()
  js_set(vertex, "module", to_js(shader))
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
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth32float"))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_post_pass(
  device : GpuDevice,
  layout : GpuBindGroupLayout,
) -> GpuPostPass {
  let buffer = gpu_create_buffer(device, POST_UNIFORM_FLOATS * 4, 0x40 | 0x8)
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(layout))
  js_set(
    descriptor,
    "entries",
    to_js(js_array_from([bind_group_entry(0, to_js(buffer_resource(buffer)))])),
  )
  GpuPostPass::{
    buffer,
    data: js_f32_array_new(POST_UNIFORM_FLOATS),
    bind_group: gpu_create_bind_group(device, descriptor),
  }
}

///|
fn create_gpu_post(device : GpuDevice, format : String) -> GpuPost {
  let uniform_layout = gpu_create_bind_group_layout(
    device,
    uniform_layout_descriptor(),
  )
  let texture_layout = gpu_create_bind_group_layout(
    device,
    post_texture_layout_descriptor(),
  )
  let post_layouts = js_object_new()
  js_set(
    post_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(uniform_layout), to_js(texture_layout)])),
  )
  let post_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, post_layouts),
  )
  let volume_texture_layout = gpu_create_bind_group_layout(
    device,
    volume_texture_layout_descriptor(),
  )
  let volume_layouts = js_object_new()
  js_set(
    volume_layouts,
    "bindGroupLayouts",
    to_js(js_array_from([to_js(uniform_layout), to_js(volume_texture_layout)])),
  )
  let volume_pipeline_layout = to_js(
    gpu_create_pipeline_layout(device, volume_layouts),
  )
  let depth_pipeline_layout = to_js(
    gpu_create_pipeline_layout(
      device,
      pipeline_layout_descriptor(uniform_layout),
    ),
  )
  let post_shader = gpu_create_shader_module(device, POST_SHADER)
  let passes : Array[GpuPostPass] = []
  for _ in 0..<POST_PASS_COUNT {
    passes.push(create_post_pass(device, uniform_layout))
  }
  let depth_buffer = gpu_create_buffer(device, 64, 0x40 | 0x8)
  let depth_descriptor = js_object_new()
  js_set(depth_descriptor, "layout", to_js(uniform_layout))
  js_set(
    depth_descriptor,
    "entries",
    to_js(
      js_array_from([bind_group_entry(0, to_js(buffer_resource(depth_buffer)))]),
    ),
  )
  GpuPost::{
    texture_layout,
    sampler: gpu_create_sampler_filtered(device, 1, 1),
    ssao_pipeline: create_post_pipeline(
      device, post_shader, "ssaoMain", "rgba8unorm", post_pipeline_layout,
    ),
    ao_blur_pipeline: create_post_pipeline(
      device, post_shader, "aoBlurMain", "rgba8unorm", post_pipeline_layout,
    ),
    bloom_pipeline: create_post_pipeline(
      device, post_shader, "bloomExtractMain", "rgba16float", post_pipeline_layout,
    ),
    bloom_blur_pipeline: create_post_pipeline(
      device, post_shader, "bloomBlurMain", "rgba16float", post_pipeline_layout,
    ),
    bloom_downsample_pipeline: create_post_pipeline(
      device, post_shader, "bloomDownsampleMain", "rgba16float", post_pipeline_layout,
    ),
    present_pipeline: create_post_pipeline(
      device, post_shader, "presentMain", format, post_pipeline_layout,
    ),
    accumulate_pipeline: create_blended_post_pipeline(
      device, post_shader, "accumulateMain", "rgba16float", post_pipeline_layout,
    ),
    depth_pipeline: create_depth_pipeline(
      device,
      gpu_create_shader_module(device, SHADOW_SHADER),
      depth_pipeline_layout,
    ),
    depth_buffer,
    depth_data: js_f32_array_new(16),
    depth_bind_group: gpu_create_bind_group(device, depth_descriptor),
    volume_texture_layout,
    volume_pipeline: create_volume_pipeline(
      device,
      post_shader,
      gpu_create_shader_module(device, VOLUME_SHADER),
      "rgba16float",
      volume_pipeline_layout,
    ),
    volume_groups: js_object_new(),
    frame_keys: [],
    frame_textures: [],
    frame_views: [],
    frame_shapes: [],
    passes,
    ao: empty_target(),
    ao_blur: empty_target(),
    bloom: empty_target(),
    bloom_temporary: empty_target(),
    level1: empty_target(),
    level1_temporary: empty_target(),
    level2: empty_target(),
    level2_temporary: empty_target(),
    final_frame: empty_target(),
    accumulate: empty_target(),
    groups: js_object_new(),
    version: 0,
    width: 0,
    height: 0,
  }
}

///|
fn frame_texture_view(renderer : GpuRenderer, texture : JsValue) -> JsValue {
  let key : String = from_js(js_get(texture, "key"))
  let width : Int32 = from_js(js_get(texture, "width"))
  let height : Int32 = from_js(js_get(texture, "height"))
  let depth : Int32 = from_js(js_get(texture, "depth"))
  let format : String = from_js(js_get(texture, "format"))
  let pixels : JsUint8Array = from_js(js_get(texture, "pixels"))
  let shape = (width << 20) | (height << 10) | depth
  let (gpu_format, bytes) = if format == "r8" {
    ("r8unorm", 1)
  } else {
    ("rgba8unorm", 4)
  }
  let mut found = -1
  for index in 0..<renderer.post.frame_keys.length() {
    if renderer.post.frame_keys[index] == key {
      found = index
    }
  }
  let planar = depth == 1
  let usage = 0x2 | 0x4
  let create = fn() -> GpuTexture {
    if planar {
      gpu_create_texture(renderer.device, width, height, gpu_format, 1, usage)
    } else {
      gpu_create_texture_3d(
        renderer.device,
        width,
        height,
        depth,
        gpu_format,
        usage,
      )
    }
  }
  if found < 0 {
    let created = create()
    renderer.post.frame_keys.push(key)
    renderer.post.frame_textures.push(created)
    renderer.post.frame_views.push(to_js(gpu_texture_view(created)))
    renderer.post.frame_shapes.push(shape)
    found = renderer.post.frame_textures.length() - 1
  } else if renderer.post.frame_shapes[found] != shape {
    gpu_texture_destroy(renderer.post.frame_textures[found])
    let created = create()
    renderer.post.frame_textures[found] = created
    renderer.post.frame_views[found] = to_js(gpu_texture_view(created))
    renderer.post.frame_shapes[found] = shape
    renderer.post.version = renderer.post.version + 1
  }
  if planar {
    gpu_queue_write_texture_level(
      renderer.device,
      renderer.post.frame_textures[found],
      0,
      width,
      height,
      pixels,
    )
  } else {
    gpu_queue_write_texture_3d(
      renderer.device,
      renderer.post.frame_textures[found],
      width,
      height,
      depth,
      bytes,
      pixels,
    )
  }
  renderer.post.frame_views[found]
}

///|
fn volume_uniforms(
  plan : JsValue,
  environment : JsValue,
  camera : JsValue,
  light : JsValue,
  field : JsValue,
) -> Array[Float] {
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(field, "centre"))
  let extent = js_vec3(js_get(field, "halfExtent"))
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let values = [
    eye.x,
    eye.y,
    eye.z,
    0.0F,
    target.x,
    target.y,
    target.z,
    0.0F,
    Float::from_int(from_js(js_get(plan, "width"))),
    Float::from_int(from_js(js_get(plan, "height"))),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    centre.x,
    centre.y,
    centre.z,
    0.0F,
    extent.x,
    extent.y,
    extent.z,
    0.0F,
    js_float(field, "maxDensity"),
    js_float(field, "extinction"),
    js_float(field, "emission"),
    1.0F,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    0.0F,
    js_float(field, "anisotropy"),
    Float::from_int(js_int(field, "lightSteps")),
    0.0F,
    0.0F,
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
  ]
  values
}

///|
fn render_webgpu_volumes(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
) -> Unit {
  let scatters = js_get(plan, "scatters")
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let density = frame_texture_view(renderer, js_get(field, "density"))
    let colour = frame_texture_view(renderer, js_get(field, "colour"))
    post_write(
      renderer,
      POST_PASS_VOLUME,
      volume_uniforms(plan, environment, camera, light, field),
    )
    let id : Int32 = from_js(js_get(field, "id"))
    let cache_key = "\{id}-\{renderer.post.version}"
    let cached = js_get(to_js(renderer.post.volume_groups), cache_key)
    let group = if js_is_null(cached) || js_is_undefined(cached) {
      let descriptor = js_object_new()
      js_set(descriptor, "layout", to_js(renderer.post.volume_texture_layout))
      js_set(
        descriptor,
        "entries",
        to_js(
          js_array_from([
            bind_group_entry(1, density),
            bind_group_entry(2, colour),
            bind_group_entry(3, renderer.scene_depth_view),
            bind_group_entry(4, to_js(renderer.post.sampler)),
          ]),
        ),
      )
      let created = gpu_create_bind_group(renderer.device, descriptor)
      js_set(renderer.post.volume_groups, cache_key, to_js(created))
      created
    } else {
      from_js(cached)
    }
    let clear = js_object_new()
    js_set(clear, "r", to_js(0.0F))
    js_set(clear, "g", to_js(0.0F))
    js_set(clear, "b", to_js(0.0F))
    js_set(clear, "a", to_js(1.0F))
    let descriptor = js_object_new()
    js_set(
      descriptor,
      "colorAttachments",
      to_js(
        js_array_from([
          color_attachment(
            renderer.hdr_color_view,
            js_null(),
            clear,
            "load",
            "store",
          ),
        ]),
      ),
    )
    let pass = gpu_begin_render_pass(encoder, descriptor)
    gpu_pass_set_pipeline(pass, renderer.post.volume_pipeline)
    gpu_pass_set_bind_group(
      pass,
      0,
      renderer.post.passes[POST_PASS_VOLUME].bind_group,
    )
    gpu_pass_set_bind_group(pass, 1, group)
    gpu_pass_draw(pass, 3)
    gpu_pass_end(pass)
  }
}

///|
fn half_size(size : Int32) -> Int32 {
  if size / 2 < 1 {
    1
  } else {
    size / 2
  }
}

///|
fn quarter_size(size : Int32) -> Int32 {
  if size / 4 < 1 {
    1
  } else {
    size / 4
  }
}

///|
fn eighth_size(size : Int32) -> Int32 {
  if size / 8 < 1 {
    1
  } else {
    size / 8
  }
}

///|
fn sixteenth_size(size : Int32) -> Int32 {
  if size / 16 < 1 {
    1
  } else {
    size / 16
  }
}

///|
fn create_target(
  device : GpuDevice,
  width : Int32,
  height : Int32,
  format : String,
) -> GpuTarget {
  let texture = gpu_create_texture(
    device,
    width,
    height,
    format,
    1,
    0x10 | 0x04,
  )
  GpuTarget::{
    texture: to_js(texture),
    view: to_js(gpu_texture_view(texture)),
    width,
    height,
  }
}

///|
fn destroy_target(target : GpuTarget) -> Unit {
  if !js_is_null(target.texture) {
    gpu_texture_destroy(from_js(target.texture))
  }
}

///|
fn ensure_post_targets(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if renderer.post.width == width && renderer.post.height == height {
    return
  }
  destroy_target(renderer.post.ao)
  destroy_target(renderer.post.ao_blur)
  destroy_target(renderer.post.bloom)
  destroy_target(renderer.post.bloom_temporary)
  destroy_target(renderer.post.level1)
  destroy_target(renderer.post.level1_temporary)
  destroy_target(renderer.post.level2)
  destroy_target(renderer.post.level2_temporary)
  destroy_target(renderer.post.final_frame)
  destroy_target(renderer.post.accumulate)
  let device = renderer.device
  let ao_width = half_size(width)
  let ao_height = half_size(height)
  renderer.post.ao = create_target(device, ao_width, ao_height, "rgba8unorm")
  renderer.post.ao_blur = create_target(
    device, ao_width, ao_height, "rgba8unorm",
  )
  let bloom_width = quarter_size(width)
  let bloom_height = quarter_size(height)
  renderer.post.bloom = create_target(
    device, bloom_width, bloom_height, "rgba16float",
  )
  renderer.post.bloom_temporary = create_target(
    device, bloom_width, bloom_height, "rgba16float",
  )
  let level1_width = eighth_size(width)
  let level1_height = eighth_size(height)
  renderer.post.level1 = create_target(
    device, level1_width, level1_height, "rgba16float",
  )
  renderer.post.level1_temporary = create_target(
    device, level1_width, level1_height, "rgba16float",
  )
  let level2_width = sixteenth_size(width)
  let level2_height = sixteenth_size(height)
  renderer.post.level2 = create_target(
    device, level2_width, level2_height, "rgba16float",
  )
  renderer.post.level2_temporary = create_target(
    device, level2_width, level2_height, "rgba16float",
  )
  renderer.post.final_frame = create_target(
    device, width, height, "rgba16float",
  )
  renderer.post.accumulate = create_target(device, width, height, "rgba16float")
  renderer.post.groups = js_object_new()
  renderer.post.version = renderer.post.version + 1
  renderer.post.width = width
  renderer.post.height = height
}

///|
fn post_write(
  renderer : GpuRenderer,
  index : Int32,
  values : Array[Float],
) -> Unit {
  let pass = renderer.post.passes[index]
  for position in 0..<POST_UNIFORM_FLOATS {
    float_set(
      pass.data,
      position,
      if position < values.length() {
        values[position]
      } else {
        0.0F
      },
    )
  }
  gpu_queue_write_buffer_float(renderer.device, pass.buffer, 0, pass.data)
}

///|
fn white_view(renderer : GpuRenderer) -> JsValue {
  to_js(renderer.white_texture.view)
}

///|
fn post_textures(
  renderer : GpuRenderer,
  key : String,
  source : JsValue,
  first : JsValue,
  second : JsValue,
  third : JsValue,
  fourth : JsValue,
) -> GpuBindGroup {
  let cache_key = "\{key}-\{renderer.post.version}"
  let cached = js_get(to_js(renderer.post.groups), cache_key)
  if !js_is_null(cached) && !js_is_undefined(cached) {
    return from_js(cached)
  }
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js(renderer.post.texture_layout))
  js_set(
    descriptor,
    "entries",
    to_js(
      js_array_from([
        bind_group_entry(1, source),
        bind_group_entry(2, first),
        bind_group_entry(3, second),
        bind_group_entry(4, third),
        bind_group_entry(5, fourth),
        bind_group_entry(6, renderer.scene_depth_view),
        bind_group_entry(7, to_js(renderer.post.sampler)),
      ]),
    ),
  )
  let group = gpu_create_bind_group(renderer.device, descriptor)
  js_set(renderer.post.groups, cache_key, to_js(group))
  group
}

///|
fn post_descriptor(
  view : JsValue,
  load_op : String,
  store_op : String,
) -> JsObject {
  let clear = js_object_new()
  js_set(clear, "r", to_js(0.0F))
  js_set(clear, "g", to_js(0.0F))
  js_set(clear, "b", to_js(0.0F))
  js_set(clear, "a", to_js(1.0F))
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "colorAttachments",
    to_js(
      js_array_from([
        color_attachment(view, js_null(), clear, load_op, store_op),
      ]),
    ),
  )
  descriptor
}

///|
fn run_post_pass(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  pipeline : GpuRenderPipeline,
  index : Int32,
  textures : GpuBindGroup,
  view : JsValue,
  load_op : String,
  store_op : String,
) -> Unit {
  let pass = gpu_begin_render_pass(
    encoder,
    post_descriptor(view, load_op, store_op),
  )
  gpu_pass_set_pipeline(pass, pipeline)
  gpu_pass_set_bind_group(pass, 0, renderer.post.passes[index].bind_group)
  gpu_pass_set_bind_group(pass, 1, textures)
  gpu_pass_draw(pass, 3)
  gpu_pass_end(pass)
}

///|
fn render_webgpu_ao(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  width : Int32,
  height : Int32,
) -> Unit {
  let environment = js_get(plan, "environment")
  let camera = js_get(plan, "camera")
  let ao_width = half_size(width)
  let ao_height = half_size(height)
  let scene_width = Float::from_int(width)
  let scene_height = Float::from_int(height)
  post_write(renderer, POST_PASS_SSAO, [
    scene_width,
    scene_height,
    Float::from_int(ao_width),
    Float::from_int(ao_height),
    scene_width / scene_height,
    js_float(camera, "focal"),
    js_float(environment, "aoRadius"),
    0.0F,
  ])
  let white = white_view(renderer)
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ssao_pipeline,
    POST_PASS_SSAO,
    post_textures(renderer, "ssao", white, white, white, white, white),
    renderer.post.ao.view,
    "clear",
    "store",
  )
  post_write(renderer, POST_PASS_AO_BLUR, [
    Float::from_int(ao_width),
    Float::from_int(ao_height),
    1.0F / Float::from_int(ao_width),
    1.0F / Float::from_int(ao_height),
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.ao_blur_pipeline,
    POST_PASS_AO_BLUR,
    post_textures(
      renderer,
      "aoBlur",
      white,
      renderer.post.ao.view,
      white,
      white,
      white,
    ),
    renderer.post.ao_blur.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_blur(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  key : String,
  horizontal : Int32,
  vertical : Int32,
  target : GpuTarget,
  temporary : GpuTarget,
) -> Unit {
  let white = white_view(renderer)
  let width = Float::from_int(target.width)
  let height = Float::from_int(target.height)
  post_write(renderer, horizontal, [width, height, 1.0F / width, 0.0F])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_blur_pipeline,
    horizontal,
    post_textures(
      renderer,
      "\{key}Horizontal",
      target.view,
      white,
      white,
      white,
      white,
    ),
    temporary.view,
    "clear",
    "store",
  )
  post_write(renderer, vertical, [width, height, 0.0F, 1.0F / height])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_blur_pipeline,
    vertical,
    post_textures(
      renderer,
      "\{key}Vertical",
      temporary.view,
      white,
      white,
      white,
      white,
    ),
    target.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_downsample(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  index : Int32,
  key : String,
  source : GpuTarget,
  target : GpuTarget,
) -> Unit {
  let white = white_view(renderer)
  let width = Float::from_int(source.width)
  let height = Float::from_int(source.height)
  post_write(renderer, index, [width, height, 1.0F / width, 1.0F / height])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_downsample_pipeline,
    index,
    post_textures(renderer, key, source.view, white, white, white, white),
    target.view,
    "clear",
    "store",
  )
}

///|
fn render_webgpu_bloom(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  source : JsValue,
  threshold : Float,
) -> Unit {
  let white = white_view(renderer)
  let bloom = renderer.post.bloom
  let level1 = renderer.post.level1
  let level2 = renderer.post.level2
  post_write(renderer, POST_PASS_BLOOM_EXTRACT, [
    Float::from_int(bloom.width),
    Float::from_int(bloom.height),
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    threshold,
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.bloom_pipeline,
    POST_PASS_BLOOM_EXTRACT,
    post_textures(renderer, "extract", source, white, white, white, white),
    bloom.view,
    "clear",
    "store",
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "bloom",
    POST_PASS_BLOOM_HORIZONTAL,
    POST_PASS_BLOOM_VERTICAL,
    bloom,
    renderer.post.bloom_temporary,
  )
  render_webgpu_downsample(
    renderer,
    encoder,
    POST_PASS_LEVEL1_DOWNSAMPLE,
    "level1Down",
    bloom,
    level1,
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "level1",
    POST_PASS_LEVEL1_HORIZONTAL,
    POST_PASS_LEVEL1_VERTICAL,
    level1,
    renderer.post.level1_temporary,
  )
  render_webgpu_downsample(
    renderer,
    encoder,
    POST_PASS_LEVEL2_DOWNSAMPLE,
    "level2Down",
    level1,
    level2,
  )
  render_webgpu_blur(
    renderer,
    encoder,
    "level2",
    POST_PASS_LEVEL2_HORIZONTAL,
    POST_PASS_LEVEL2_VERTICAL,
    level2,
    renderer.post.level2_temporary,
  )
}

///|
fn render_webgpu_present(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  source : JsValue,
  view : JsValue,
  load_op : String,
  store_op : String,
  ao_strength : Float,
  bloom_strength : Float,
  source_key : String,
) -> Unit {
  let environment = js_get(plan, "environment")
  let white = white_view(renderer)
  let lit_ao = ao_strength > 0.0001
  let lit_bloom = bloom_strength > 0.0001
  post_write(renderer, POST_PASS_PRESENT, [
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    ao_strength,
    bloom_strength,
    js_float(environment, "gradeSaturation"),
    js_float(environment, "gradeContrast"),
    js_float(environment, "gradeVignette"),
    js_float(environment, "gradeLift"),
    js_float(environment, "gradeGamma"),
    js_float(environment, "gradeGain"),
    js_float(environment, "gradeTone"),
    1.0F,
  ])
  run_post_pass(
    renderer,
    encoder,
    renderer.post.present_pipeline,
    POST_PASS_PRESENT,
    post_textures(
      renderer,
      "present-\{source_key}",
      source,
      if lit_ao {
        renderer.post.ao_blur.view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.bloom.view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.level1.view
      } else {
        white
      },
      if lit_bloom {
        renderer.post.level2.view
      } else {
        white
      },
    ),
    view,
    load_op,
    store_op,
  )
}

///|
fn render_webgpu_depth(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  groups : Array[DrawGroup],
  count : Int32,
  target~ : JsValue,
) -> Unit raise {
  let camera_vp = camera_view_projection(plan)
  for index in 0..<16 {
    float_set(renderer.post.depth_data, index, float_get(camera_vp, index))
  }
  gpu_queue_write_buffer_float(
    renderer.device,
    renderer.post.depth_buffer,
    0,
    renderer.post.depth_data,
  )
  let descriptor = js_object_new()
  js_set(descriptor, "colorAttachments", to_js(js_array_from([js_null()])))
  js_set(
    descriptor,
    "depthStencilAttachment",
    to_js(depth_attachment(target, "store")),
  )
  let pass = gpu_begin_render_pass(encoder, descriptor)
  gpu_pass_set_pipeline(pass, renderer.post.depth_pipeline)
  gpu_pass_set_bind_group(pass, 0, renderer.post.depth_bind_group)
  for index in 0..<count {
    let group = groups[index]
    let instance = ensure_gpu_instance(renderer, plan, group)
    let mesh = gpu_renderer_mesh(renderer, group.first)
    gpu_pass_set_vertex_buffer(pass, 0, mesh.vertex_buffer)
    gpu_pass_set_vertex_buffer(pass, 1, instance.buffer)
    gpu_pass_set_index_buffer(pass, mesh.index_buffer, "uint32")
    gpu_pass_draw_indexed_instanced(pass, mesh.index_count, instance.count)
  }
  gpu_pass_end(pass)
}
