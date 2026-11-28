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
  #|  grading: vec4f,
  #|  gradingLgg: vec4f,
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
  #|};
  #|
  #|fn rotateVector(value: vec3f, rotation: vec3f) -> vec3f {
  #|  let c = cos(rotation);
  #|  let s = sin(rotation);
  #|  return vec3f(
  #|    value.x * c.y * c.z - value.y * c.y * s.z + value.z * s.y,
  #|    value.x * (s.x * s.y * c.z + c.x * s.z) - value.y * (s.x * s.y * s.z - c.x * c.z) - value.z * s.x * c.y,
  #|    value.x * (c.x * s.y * c.z - s.x * s.z) + value.y * (c.x * s.y * s.z + s.x * c.z) + value.z * c.x * c.y,
  #|  );
  #|}
  #|
  #|@vertex
  #|fn vertexMain(input: VertexInput) -> VertexOutput {
  #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
  #|  let normalMatrix = mat3x3f(input.normal0, input.normal1, input.normal2);
  #|  let world = (model * vec4f(input.position, 1.0)).xyz;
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
  #|  output.position = vec4f(cameraX * 1.35 / aspect, cameraY * 1.35, depth, cameraZ);
  #|  output.worldPosition = world;
  #|  output.normal = normalMatrix * input.normal;
  #|  output.color = uniforms.color.xyz;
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
  #|fn patternFactor(position: vec3f, normal: vec3f, pattern: vec4f) -> f32 {
  #|  if (pattern.x < 0.5) { return 1.0; }
  #|  let p = position * pattern.y;
  #|  let n = abs(normal);
  #|  var uv: vec2f;
  #|  if (n.y >= n.x && n.y >= n.z) { uv = p.xz; } else if (n.x >= n.z) { uv = p.yz; } else { uv = p.xy; }
  #|  if (pattern.x < 1.5) {
  #|    let cell = floor(uv);
  #|    let parity = (cell.x + cell.y) - floor((cell.x + cell.y) * 0.5) * 2.0;
  #|    return select(0.58, 1.0, parity < 1.0);
  #|  }
  #|  let f = fract(uv);
  #|  let edge = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
  #|  return mix(0.32, 1.0, smoothstep(0.0, 0.09, edge));
  #|}
  #|
  #|fn shadowFactor(shadowCoord: vec4f, normal: vec3f, lightDirection: vec3f) -> f32 {
  #|  let projected = shadowCoord.xyz / shadowCoord.w * 0.5 + vec3f(0.5);
  #|  if (projected.z > 1.0 || projected.x < 0.0 || projected.x > 1.0 || projected.y < 0.0 || projected.y > 1.0) {
  #|    return 1.0;
  #|  }
  #|  let shadowUv = vec2f(projected.x, 1.0 - projected.y);
  #|  let bias = max(0.003 * (1.0 - dot(normal, lightDirection)), 0.001);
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
  #|@fragment
  #|fn fragmentMain(input: VertexOutput) -> @location(0) vec4f {
  #|  let n = normalize(mix(input.normal, perturbNormal(normalize(input.normal), input.worldPosition, input.uv), uniforms.textureFlags.y));
  #|  let v = normalize(uniforms.cameraPosition.xyz - input.worldPosition);
  #|  let patternBase = input.color * patternFactor(input.worldPosition, n, uniforms.pattern);
  #|  let texel = textureSample(baseTexture, baseSampler, input.uv);
  #|  let base = patternBase * mix(vec3f(1.0), pow(max(texel.rgb, vec3f(0.0)), vec3f(2.2)), uniforms.textureFlags.x);
  #|  let metallic = clamp(input.material.x * mix(1.0, textureSample(metallicTexture, metallicSampler, input.uv).b, uniforms.metallicFlag), 0.0, 1.0);
  #|  let roughness = clamp(input.material.y * mix(1.0, textureSample(roughnessTexture, roughnessSampler, input.uv).g, uniforms.textureFlags.z), 0.04, 1.0);
  #|  let emissive = input.material.z;
  #|  let clearcoat = input.material.w;
  #|  let f0 = mix(vec3f(0.04), base, metallic);
  #|  let l = normalize(uniforms.lightPosition.xyz - input.worldPosition);
  #|  let h = normalize(v + l);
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
  #|  let clearcoatRoughness = clamp(roughness * 0.35 + 0.04, 0.04, 1.0);
  #|  let clearcoatD = distributionGGX(n, h, clearcoatRoughness);
  #|  let clearcoatG = geometrySmith(n, v, l, clearcoatRoughness);
  #|  let clearcoatF = fresnelSchlick(max(dot(h, v), 0.0), vec3f(0.04));
  #|  let clearcoatSpecular = (clearcoatD * clearcoatG * clearcoatF) / max(4.0 * nDotV * nDotL, 0.001);
  #|  direct += clearcoatSpecular * radiance * nDotL * clearcoat;
  #|  direct *= mix(0.25, 1.0, shadowFactor(input.shadowCoord, n, l));
  #|  let r = reflect(-v, n);
  #|  let sky = mix(uniforms.ambient.xyz * 0.6, uniforms.ambient.xyz * 1.4, smoothstep(-0.15, 0.65, r.y));
  #|  let ground = uniforms.ambient.xyz * 0.32;
  #|  let environment = mix(ground, sky, smoothstep(-0.35, 0.05, r.y)) * uniforms.ambient.w;
  #|  let envAB = envBRDFApprox(roughness, nDotV);
  #|  let fenv = clamp(f0 * envAB.x + vec3f(envAB.y), vec3f(0.0), vec3f(1.0));
  #|  var ambient = environment * (base * (1.0 - metallic) * 0.65 * (vec3f(1.0) - fenv) + fenv);
  #|  let clearcoatAB = envBRDFApprox(clearcoatRoughness, nDotV);
  #|  ambient += environment * clamp(vec3f(0.04) * clearcoatAB.x + vec3f(clearcoatAB.y), vec3f(0.0), vec3f(1.0)) * clearcoat;
  #|  let emission = mix(base, textureSample(emissiveTexture, emissiveSampler, input.uv).rgb, uniforms.textureFlags.w);
  #|  var color = direct + ambient + emission * emissive * 2.0;
  #|  let fog = smoothstep(24.0, 90.0, length(uniforms.cameraPosition.xyz - input.worldPosition));
  #|  color = mix(color, uniforms.ambient.xyz * 0.06, fog);
  #|  var surface = toSrgb(acesFilm(color * uniforms.viewport.w));
  #|  if (uniforms.transmission > 0.0001) {
  #|    let offset = n.xy * uniforms.transmission * 24.0 / uniforms.viewport.xy;
  #|    let sceneUv = clamp(input.position.xy / uniforms.viewport.xy + offset, vec2f(0.001), vec2f(0.999));
  #|    let tinted = textureSample(sceneTexture, sceneSampler, sceneUv).rgb * mix(vec3f(1.0), base, 0.35);
  #|    surface = mix(surface, tinted, uniforms.transmission * 0.85);
  #|  }
  #|  if (uniforms.gradingLgg.w > 0.5) {
  #|    surface = clamp((surface * (2.51 * surface + vec3f(0.03))) / (surface * (2.43 * surface + vec3f(0.59)) + vec3f(0.14)), vec3f(0.0), vec3f(1.0));
  #|  }
  #|  if (uniforms.gradingLgg.x != 0.0 || uniforms.gradingLgg.y != 1.0 || uniforms.gradingLgg.z != 1.0) {
  #|    surface = pow(clamp(surface * uniforms.gradingLgg.z + vec3f(uniforms.gradingLgg.x), vec3f(0.0), vec3f(1.0)), vec3f(1.0 / uniforms.gradingLgg.y));
  #|  }
  #|  if (uniforms.grading.x != 1.0) {
  #|    let luma = dot(surface, vec3f(0.2126, 0.7152, 0.0722));
  #|    surface = mix(vec3f(luma), surface, uniforms.grading.x);
  #|  }
  #|  if (uniforms.grading.y != 1.0) {
  #|    surface = clamp((surface - vec3f(0.5)) * uniforms.grading.y + vec3f(0.5), vec3f(0.0), vec3f(1.0));
  #|  }
  #|  if (uniforms.grading.z > 0.0) {
  #|    let screenUv = input.position.xy / uniforms.viewport.xy;
  #|    let d = distance(screenUv, vec2f(0.5)) * 1.41421356;
  #|    surface *= 1.0 - uniforms.grading.z * smoothstep(0.4, 1.0, d);
  #|  }
  #|  return vec4f(surface, uniforms.opacity);
  #|}
  #|

///|
const SHADOW_SHADER : String =
  #|
  #|struct ShadowUniforms {
  #|  lightVP: mat4x4f,
  #|};
  #|@group(0) @binding(0) var<uniform> uniforms: ShadowUniforms;
  #|struct VertexInput {
  #|  @location(0) position: vec3f,
  #|  @location(3) model0: vec4f,
  #|  @location(4) model1: vec4f,
  #|  @location(5) model2: vec4f,
  #|  @location(6) model3: vec4f,
  #|};
  #|fn rotateVector(value: vec3f, rotation: vec3f) -> vec3f {
  #|  let c = cos(rotation);
  #|  let s = sin(rotation);
  #|  return vec3f(
  #|    value.x * c.y * c.z - value.y * c.y * s.z + value.z * s.y,
  #|    value.x * (s.x * s.y * c.z + c.x * s.z) - value.y * (s.x * s.y * s.z - c.x * c.z) - value.z * s.x * c.y,
  #|    value.x * (c.x * s.y * c.z - s.x * s.z) + value.y * (c.x * s.y * s.z + s.x * c.z) + value.z * c.x * c.y,
  #|  );
  #|}
  #|@vertex
  #|fn shadowMain(input: VertexInput) -> @builtin(position) vec4f {
  #|  let model = mat4x4f(input.model0, input.model1, input.model2, input.model3);
  #|  let world = (model * vec4f(input.position, 1.0)).xyz;
  #|  let clip = uniforms.lightVP * vec4f(world, 1.0);
  #|  return vec4f(clip.xy, clip.z * 0.5 + clip.w * 0.5, clip.w);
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
extern "js" fn gpu_texture_destroy(texture : GpuTexture) -> Unit =
  #| (texture) => texture.destroy()

///|
extern "js" fn gpu_create_sampler(device : GpuDevice) -> GpuSampler =
  #| (device) => device.createSampler({ compare: "less-equal", magFilter: "nearest", minFilter: "nearest" })

///|
extern "js" fn gpu_queue_write_texture(
  device : GpuDevice,
  texture : GpuTexture,
  width : Int32,
  height : Int32,
  pixels : JsUint8Array,
) -> Unit =
  #| (device, texture, width, height, pixels) => device.queue.writeTexture({ texture }, pixels, { bytesPerRow: width * 4, rowsPerImage: height }, [width, height, 1])

///|
extern "js" fn gpu_create_sampler_filtered(
  device : GpuDevice,
  wrap : Int32,
  filter : Int32,
) -> GpuSampler =
  #| (device, wrap, filter) => device.createSampler({ addressModeU: wrap === 1 ? "clamp-to-edge" : "repeat", addressModeV: wrap === 1 ? "clamp-to-edge" : "repeat", magFilter: filter === 0 ? "nearest" : "linear", minFilter: filter === 0 ? "nearest" : "linear" })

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
extern "js" fn gpu_buffer_destroy(buffer : GpuBuffer) -> Unit =
  #| (buffer) => buffer.destroy()

///|
extern "js" fn gpu_pass_end(pass : GpuRenderPassEncoder) -> Unit =
  #| (pass) => pass.end()

///|
extern "js" fn gpu_current_texture_view(context : GpuContext) -> GpuTextureView =
  #| (context) => context.getCurrentTexture().createView()

///|
extern "js" fn gpu_current_texture(context : GpuContext) -> GpuTexture =
  #| (context) => context.getCurrentTexture()

///|
extern "js" fn gpu_copy_texture_to_texture(
  encoder : GpuCommandEncoder,
  source : GpuTexture,
  target : GpuTexture,
  width : Int32,
  height : Int32,
) -> Unit =
  #| (encoder, source, target, width, height) => encoder.copyTextureToTexture({ texture: source }, { texture: target }, [width, height, 1])

///|
extern "js" fn gpu_queue_submit(device : GpuDevice, buffers : JsArray) -> Unit =
  #| (device, buffers) => device.queue.submit(buffers)

///|
extern "js" fn gpu_queue_done(device : GpuDevice) -> JsPromise[JsValue] =
  #| (device) => device.queue.onSubmittedWorkDone()

///|
priv struct WebGpuMesh {
  vertex_buffer : GpuBuffer
  index_buffer : GpuBuffer
  index_count : Int32
}

///|
priv struct WebGpuTexture {
  id : Int32
  texture : GpuTexture
  view : GpuTextureView
  sampler : GpuSampler
}

///|
priv struct WebGpuInstance {
  buffer : GpuBuffer
  count : Int32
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
  mut texture_bind_group : JsValue
  mut scene_key : String
}

///|
priv struct GpuRenderer {
  canvas : JsObject
  device : GpuDevice
  context : GpuContext
  format : String
  gpu_meshes : Array[WebGpuMesh]
  custom_meshes : FixedArray[WebGpuMesh?]
  custom_textures : FixedArray[WebGpuTexture?]
  white_texture : WebGpuTexture
  flat_normal_texture : WebGpuTexture
  shadow_texture : GpuTexture
  shadow_view : GpuTextureView
  shadow_sampler : GpuSampler
  shadow_pipeline : GpuRenderPipeline
  pipeline : GpuRenderPipeline
  alpha_pipeline : GpuRenderPipeline
  alpha_pipeline_single : GpuRenderPipeline
  scene_sampler : GpuSampler
  slots : Array[GpuSlot]
  mut width : Int32
  mut height : Int32
  mut depth_texture : JsValue
  mut color_texture : JsValue
  mut scene_texture : JsValue
  mut depth_view : JsValue
  mut color_view : JsValue
  mut scene_view : JsValue
  mut scene_version : Int32
  installation_cache : InstallationCache
  instance_entries : JsObject
  instance_order : Array[String]
}

///|
fn vertex_attribute(
  location : Int32,
  offset : Int32,
  components : Int32,
) -> JsObject {
  let attribute = js_object_new()
  js_set(attribute, "shaderLocation", to_js(location))
  js_set(attribute, "offset", to_js(offset))
  js_set(
    attribute,
    "format",
    to_js(
      if components == 4 {
        "float32x4"
      } else if components == 2 {
        "float32x2"
      } else {
        "float32x3"
      },
    ),
  )
  attribute
}

///|
fn vertex_buffer_descriptor(normals : Bool) -> JsObject {
  let buffer = js_object_new()
  let attributes = if normals {
    js_array_from([
      vertex_attribute(0, 0, 3),
      vertex_attribute(1, 12, 3),
      vertex_attribute(2, 24, 2),
    ])
  } else {
    js_array_from([vertex_attribute(0, 0, 3)])
  }
  js_set(buffer, "arrayStride", to_js(32))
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
  js_set(descriptor, "layout", to_js("auto"))
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(shadow_depth_stencil_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_color_pipeline(
  device : GpuDevice,
  shader_module : GpuShaderModule,
  format : String,
  blended : Bool,
  sample_count : Int32,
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
  if blended {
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
    js_set(depth, "depthWriteEnabled", to_js(false))
  }
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(shader_module))
  js_set(fragment, "entryPoint", to_js("fragmentMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(sample_count))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", to_js("auto"))
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
  js_set(descriptor, "multisample", to_js(multisample))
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
fn create_slot(
  device : GpuDevice,
  shadow_pipeline : GpuRenderPipeline,
) -> GpuSlot {
  let buffer = gpu_create_buffer(device, 448, 0x40 | 0x8)
  let shadow_buffer = gpu_create_buffer(device, 64, 0x40 | 0x8)
  let shadow_descriptor = js_object_new()
  js_set(
    shadow_descriptor,
    "layout",
    to_js(gpu_pipeline_bind_group_layout(shadow_pipeline, 0)),
  )
  js_set(
    shadow_descriptor,
    "entries",
    to_js(
      js_array_from([bind_group_entry(0, to_js(buffer_resource(shadow_buffer)))]),
    ),
  )
  let shadow_bind_group = gpu_create_bind_group(device, shadow_descriptor)
  GpuSlot::{
    buffer,
    shadow_buffer,
    shadow_bind_group,
    data: js_f32_array_new(112),
    shadow_data: js_f32_array_new(16),
    texture_id: -1,
    normal_texture_id: -1,
    roughness_texture_id: -1,
    emissive_texture_id: -1,
    metallic_texture_id: -1,
    texture_bind_group: js_null(),
    scene_key: "",
  }
}

///|
fn create_webgpu_mesh(
  device : GpuDevice,
  mesh : JsValue,
  source_stride : Int32,
) -> WebGpuMesh {
  let vertices = mesh_vertices(mesh, source_stride)
  let indices = mesh_indices(mesh)
  let vertex_buffer = gpu_create_buffer(
    device,
    js_array_length(to_js(vertices)) * 4,
    0x20 | 0x8,
  )
  let index_buffer = gpu_create_buffer(
    device,
    js_array_length(to_js(indices)) * 4,
    0x10 | 0x8,
  )
  gpu_queue_write_buffer_float(device, vertex_buffer, 0, vertices)
  gpu_queue_write_buffer_u32(device, index_buffer, 0, indices)
  WebGpuMesh::{
    vertex_buffer,
    index_buffer,
    index_count: js_array_length(to_js(indices)),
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
  let texture = gpu_create_texture(
    device,
    width,
    height,
    "rgba8unorm",
    1,
    0x04 | 0x02,
  )
  let pixels = rgba_pixels(js_get(resource, "pixels"))
  gpu_queue_write_texture(device, texture, width, height, pixels)
  WebGpuTexture::{
    id,
    texture,
    view: gpu_texture_view(texture),
    sampler: gpu_create_sampler_filtered(
      device,
      js_int(resource, "wrap"),
      js_int(resource, "filter"),
    ),
  }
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
) -> WebGpuInstance {
  let values = js_f32_array(instance_matrices(group))
  let buffer = gpu_create_buffer(
    renderer.device,
    js_array_length(to_js(values)) * 4,
    0x20 | 0x8,
  )
  gpu_queue_write_buffer_float(renderer.device, buffer, 0, values)
  WebGpuInstance::{ buffer, count: group.draws.length(), }
}

///|
fn ensure_gpu_instance(
  renderer : GpuRenderer,
  plan : JsValue,
  group : DrawGroup,
) -> WebGpuInstance {
  let key = "\{js_string(plan, "installHashHex")}|\{group.key}"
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
    return instance
  }
  let instance = create_gpu_instance(renderer, group)
  js_set(renderer.instance_entries, key, to_js(instance))
  renderer.instance_order.push(key)
  if renderer.instance_order.length() > INSTANCE_CACHE_LIMIT {
    let oldest = renderer.instance_order.remove(0)
    let value = js_get(to_js(renderer.instance_entries), oldest)
    if !js_is_undefined(value) && !js_is_null(value) {
      let retired : WebGpuInstance = from_js(value)
      gpu_buffer_destroy(retired.buffer)
    }
    js_delete(renderer.instance_entries, oldest)
  }
  instance
}

///|
fn sync_gpu_custom_meshes(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "meshes")
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    if js_int(entity, "shape") != @core.SHAPE_MESH {
      continue
    }
    let id = js_int(entity, "meshId")
    if id < 1 || id > 64 {
      raise BridgeError("Invalid custom mesh identity: \{id}")
    }
    if renderer.custom_meshes[id] is Some(_) {
      continue
    }
    for resource_index in 0..<js_array_length(resources) {
      let resource = js_array_get(resources, resource_index)
      if js_int(resource, "id") == id {
        renderer.custom_meshes[id] = Some(
          create_webgpu_mesh(renderer.device, resource, 8),
        )
        break
      }
    }
    if renderer.custom_meshes[id] is None {
      raise BridgeError("Custom mesh is missing from installation: \{id}")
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
    return renderer.gpu_meshes[shape]
  }
  let id = js_int(draw, "meshId")
  if id < 1 || id > 64 {
    raise BridgeError("Invalid custom mesh identity: \{id}")
  }
  match renderer.custom_meshes[id] {
    Some(mesh) => mesh
    None => raise BridgeError("Custom mesh is not installed: \{id}")
  }
}

///|
fn sync_gpu_custom_textures(
  renderer : GpuRenderer,
  manifest : JsValue,
) -> Unit raise {
  let resources = js_get(manifest, "textures")
  let entities = js_get(manifest, "entities")
  for entity_index in 0..<js_array_length(entities) {
    let entity = js_array_get(entities, entity_index)
    for slot in 0..<5 {
      let id = if slot == 0 {
        js_int(entity, "textureId")
      } else if slot == 1 {
        js_int(entity, "normalTextureId")
      } else if slot == 2 {
        js_int(entity, "roughnessTextureId")
      } else if slot == 3 {
        js_int(entity, "emissiveTextureId")
      } else {
        js_int(entity, "metallicTextureId")
      }
      if id == 0 {
        continue
      }
      if id < 1 || id > @core.MAX_TEXTURES {
        raise BridgeError("Invalid texture identity: \{id}")
      }
      if renderer.custom_textures[id] is Some(_) {
        continue
      }
      for resource_index in 0..<js_array_length(resources) {
        let resource = js_array_get(resources, resource_index)
        if js_int(resource, "id") == id {
          renderer.custom_textures[id] = Some(
            create_webgpu_texture(renderer.device, resource, id),
          )
          break
        }
      }
      if renderer.custom_textures[id] is None {
        raise BridgeError("Texture is missing from installation: \{id}")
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
    raise BridgeError("Invalid texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise BridgeError("Texture is not installed: \{id}")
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
    raise BridgeError("Invalid normal texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise BridgeError("Normal texture is not installed: \{id}")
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
    raise BridgeError("Invalid roughness texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise BridgeError("Roughness texture is not installed: \{id}")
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
    raise BridgeError("Invalid emissive texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise BridgeError("Emissive texture is not installed: \{id}")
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
    raise BridgeError("Invalid metallic texture identity: \{id}")
  }
  match renderer.custom_textures[id] {
    Some(texture) => texture
    None => raise BridgeError("Metallic texture is not installed: \{id}")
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
  scene_key : String,
  scene_view : JsValue,
  scene_sampler : GpuSampler,
) -> GpuBindGroup {
  if slot.texture_id == texture.id &&
    slot.normal_texture_id == normal.id &&
    slot.roughness_texture_id == roughness.id &&
    slot.emissive_texture_id == emissive.id &&
    slot.metallic_texture_id == metallic.id &&
    slot.scene_key == scene_key &&
    !js_is_null(slot.texture_bind_group) {
    return from_js(slot.texture_bind_group)
  }
  let descriptor = js_object_new()
  js_set(
    descriptor,
    "layout",
    to_js(gpu_pipeline_bind_group_layout(renderer.pipeline, 0)),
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
      ]),
    ),
  )
  let bind_group = gpu_create_bind_group(renderer.device, descriptor)
  slot.texture_id = texture.id
  slot.normal_texture_id = normal.id
  slot.roughness_texture_id = roughness.id
  slot.emissive_texture_id = emissive.id
  slot.metallic_texture_id = metallic.id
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
        renderer.slots.length(),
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
  let shadow_pipeline = create_shadow_pipeline(device, shadow_module)
  let shader_module = gpu_create_shader_module(device, SHADER)
  let pipeline = create_color_pipeline(device, shader_module, format, false, 4)
  let alpha_pipeline = create_color_pipeline(
    device, shader_module, format, true, 4,
  )
  let alpha_pipeline_single = create_color_pipeline(
    device, shader_module, format, true, 1,
  )
  let scene_sampler = gpu_create_sampler_filtered(device, 1, 1)
  let gpu_meshes : Array[WebGpuMesh] = []
  let meshes = create_meshes()
  for index in 0..<js_array_length(to_js(meshes)) {
    gpu_meshes.push(
      create_webgpu_mesh(device, js_array_get(to_js(meshes), index), 6),
    )
  }
  let slots : Array[GpuSlot] = []
  let white_texture = create_gpu_white_texture(device)
  let flat_normal_texture = create_gpu_flat_normal_texture(device)
  for _ in 0..<64 {
    slots.push(create_slot(device, shadow_pipeline))
  }
  let renderer = GpuRenderer::{
    canvas: from_js(canvas),
    device,
    context,
    format,
    gpu_meshes,
    custom_meshes: FixedArray::make(65, None),
    custom_textures: FixedArray::make(@core.MAX_TEXTURES + 1, None),
    white_texture,
    flat_normal_texture,
    shadow_texture,
    shadow_view,
    shadow_sampler,
    shadow_pipeline,
    pipeline,
    alpha_pipeline,
    alpha_pipeline_single,
    scene_sampler,
    slots,
    width: 0,
    height: 0,
    depth_texture: js_null(),
    color_texture: js_null(),
    scene_texture: js_null(),
    depth_view: js_null(),
    color_view: js_null(),
    scene_view: js_null(),
    scene_version: 0,
    installation_cache: InstallationCache::new(),
    instance_entries: js_object_new(),
    instance_order: [],
  }
  let api = js_object_new()
  let features = js_object_new()
  js_set(features, "pbr", to_js(true))
  js_set(features, "customMeshes", to_js(true))
  js_set(features, "uvTextures", to_js(true))
  js_set(features, "normalMapping", to_js(true))
  js_set(features, "instancing", to_js(true))
  js_set(features, "pbrTextureSlots", to_js(true))
  js_set(features, "shadows", to_js("spot-pcf"))
  js_set(features, "ibl", to_js("analytic"))
  js_set(features, "ssao", to_js(false))
  js_set(features, "bloom", to_js(false))
  js_set(features, "absorption", to_js(false))
  js_set(features, "grading", to_js("scene-fragment"))
  js_set(features, "toneMapping", to_js("ACES"))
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
              renderer.slots.length(),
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
              renderer.slots.length(),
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
    }),
  )
  js_set(
    api,
    "finish",
    to_js(fn() -> JsPromise[JsValue] { gpu_queue_done(renderer.device) }),
  )
  to_js(api)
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
  let scene_texture = gpu_create_texture(
    renderer.device,
    width,
    height,
    renderer.format,
    1,
    0x10 | 0x04 | 0x01,
  )
  renderer.depth_texture = to_js(depth_texture)
  renderer.color_texture = to_js(color_texture)
  renderer.scene_texture = to_js(scene_texture)
  renderer.depth_view = to_js(gpu_texture_view(depth_texture))
  renderer.color_view = to_js(gpu_texture_view(color_texture))
  renderer.scene_view = to_js(gpu_texture_view(scene_texture))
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
fn write_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  draw : JsValue,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
) -> Unit {
  let data = slot.data
  let camera = js_get(plan, "camera")
  let light_position = js_get(plan, "light")
  set_js_vec3(data, 0, js_get(draw, "position"), 0.0F)
  set_js_vec3(data, 4, js_get(draw, "scale"), 0.0F)
  set_js_vec3(data, 8, js_get(draw, "rotation"), 0.0F)
  set_js_color(data, 12, draw_base_color(draw, plan), 1.0F)
  set_js_vec3(data, 16, js_get(camera, "position"), 0.0F)
  set_js_vec3(data, 20, js_get(camera, "target"), 0.0F)
  set_js_vec3(data, 24, js_get(light_position, "position"), 0.0F)
  set_js_color(data, 28, light, 1.0F)
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  let environment = js_get(plan, "environment")
  set_vec4(
    data,
    32,
    Float::from_int(width),
    Float::from_int(height),
    0.0F,
    js_float(environment, "exposure"),
  )
  let metallic : Float = from_js(js_get(draw, "metallic"))
  let roughness : Float = from_js(js_get(draw, "roughness"))
  let emissive : Float = from_js(js_get(draw, "emissive"))
  let clearcoat : Float = from_js(js_get(draw, "clearcoat"))
  set_vec4(data, 36, metallic, roughness, emissive, clearcoat)
  let pattern : Int32 = from_js(js_get(draw, "pattern"))
  let pattern_scale : Float = from_js(js_get(draw, "patternScale"))
  set_vec4(data, 40, Float::from_int(pattern), pattern_scale, 0.0F, 0.0F)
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
  set_js_matrix(data, 76, js_get(draw, "model"), 16)
  set_js_matrix(data, 92, js_get(draw, "normalMatrix"), 9)
  set_vec4(
    data,
    104,
    js_float(environment, "gradeSaturation"),
    js_float(environment, "gradeContrast"),
    js_float(environment, "gradeVignette"),
    0.0F,
  )
  set_vec4(
    data,
    108,
    js_float(environment, "gradeLift"),
    js_float(environment, "gradeGamma"),
    js_float(environment, "gradeGain"),
    js_float(environment, "gradeTone"),
  )
  gpu_queue_write_buffer_float(renderer.device, slot.buffer, 0, data)
}

///|
fn write_shadow_uniform(
  renderer : GpuRenderer,
  slot : GpuSlot,
  light_vp : JsFloat32Array,
) -> Unit {
  let data = slot.shadow_data
  for index in 0..<16 {
    float_set(data, index, float_get(light_vp, index))
  }
  gpu_queue_write_buffer_float(renderer.device, slot.shadow_buffer, 0, data)
}

///|
fn depth_attachment(view : JsValue, store_op : String) -> JsObject {
  let attachment = js_object_new()
  js_set(attachment, "view", to_js(view))
  js_set(attachment, "depthClearValue", to_js(1.0F))
  js_set(attachment, "depthLoadOp", to_js("clear"))
  js_set(attachment, "depthStoreOp", to_js(store_op))
  attachment
}

///|
fn render_webgpu_shadow(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light_vp : JsFloat32Array,
  pass : JsValue,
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
  let groups = group_draws(plan)
  for group_index in 0..<groups.length() {
    let group = groups[group_index]
    let draw = group.first
    let slot = renderer.slots[group_index]
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_shadow_uniform(renderer, slot, light_vp)
    let mesh = gpu_renderer_mesh(renderer, draw)
    gpu_pass_set_bind_group(render_pass, 0, slot.shadow_bind_group)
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
  single : Bool,
  scene_key : String,
  scene_view : JsValue,
) -> Unit raise {
  for index in start..<end {
    let group = groups[index]
    let draw = group.first
    let slot = renderer.slots[index]
    let instance = ensure_gpu_instance(renderer, plan, group)
    write_uniform(renderer, slot, draw, plan, light, light_vp)
    if single {
      gpu_pass_set_pipeline(render_pass, renderer.alpha_pipeline_single)
    } else if js_float(draw, "opacity") < 0.9999 {
      gpu_pass_set_pipeline(render_pass, renderer.alpha_pipeline)
    } else {
      gpu_pass_set_pipeline(render_pass, renderer.pipeline)
    }
    let mesh = gpu_renderer_mesh(renderer, draw)
    let texture = gpu_renderer_texture(renderer, draw)
    let normal = gpu_renderer_normal_texture(renderer, draw)
    let roughness = gpu_renderer_roughness_texture(renderer, draw)
    let emissive = gpu_renderer_emissive_texture(renderer, draw)
    let metallic = gpu_renderer_metallic_texture(renderer, draw)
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
fn render_webgpu_color(
  renderer : GpuRenderer,
  encoder : GpuCommandEncoder,
  plan : JsValue,
  light : JsArray,
  light_vp : JsFloat32Array,
  pass : JsValue,
) -> Unit raise {
  let clear = js_object_new()
  js_set(clear, "r", to_js(0.025F))
  js_set(clear, "g", to_js(0.035F))
  js_set(clear, "b", to_js(0.06F))
  js_set(clear, "a", to_js(1.0F))
  let width : Int32 = from_js(js_get(plan, "width"))
  let height : Int32 = from_js(js_get(plan, "height"))
  let load_op = js_string(pass, "loadOp")
  let store_op = js_string(pass, "storeOp")
  let groups = ordered_color_groups(plan)
  let mut opaque_count = 0
  let mut has_transmission = false
  for group in groups {
    let opacity : Float = from_js(js_get(group.first, "opacity"))
    let transmission : Float = from_js(js_get(group.first, "transmission"))
    if opacity < 0.9999 || transmission > 0.0001 {
      if transmission > 0.0001 {
        has_transmission = true
      }
    } else {
      opaque_count = opaque_count + 1
    }
  }
  if !has_transmission {
    let attachment = color_attachment(
      renderer.color_view,
      to_js(gpu_current_texture_view(renderer.context)),
      clear,
      load_op,
      store_op,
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
      false,
      "fallback",
      to_js(renderer.white_texture.view),
    )
    gpu_pass_end(render_pass)
  } else {
    let scene_key = "scene-\{renderer.scene_version}"
    let scene_attachment = color_attachment(
      renderer.color_view,
      renderer.scene_view,
      clear,
      "clear",
      store_op,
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
      to_js(depth_attachment(to_js(renderer.depth_view), store_op)),
    )
    let opaque_pass = gpu_begin_render_pass(encoder, scene_descriptor)
    draw_color_range(
      renderer,
      opaque_pass,
      plan,
      light,
      light_vp,
      groups,
      0,
      opaque_count,
      false,
      scene_key,
      renderer.scene_view,
    )
    gpu_pass_end(opaque_pass)
    gpu_copy_texture_to_texture(
      encoder,
      from_js(renderer.scene_texture),
      gpu_current_texture(renderer.context),
      width,
      height,
    )
    let composite_attachment = color_attachment(
      to_js(gpu_current_texture_view(renderer.context)),
      js_null(),
      clear,
      "load",
      store_op,
    )
    let composite_descriptor = js_object_new()
    js_set(
      composite_descriptor,
      "colorAttachments",
      to_js(js_array_from([composite_attachment])),
    )
    let transparent_pass = gpu_begin_render_pass(encoder, composite_descriptor)
    draw_color_range(
      renderer,
      transparent_pass,
      plan,
      light,
      light_vp,
      groups,
      opaque_count,
      groups.length(),
      true,
      scene_key,
      renderer.scene_view,
    )
    gpu_pass_end(transparent_pass)
  }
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
  let encoder = gpu_create_command_encoder(renderer.device)
  let light_color : String = from_js(js_get(js_get(plan, "light"), "color"))
  let light = linear_color(light_color)
  let light_vp = light_view_projection(plan)
  let passes = js_get(to_js(graph), "passes")
  for index in 0..<js_array_length(passes) {
    let pass = js_array_get(passes, index)
    if js_string(pass, "kind") == "shadow" {
      render_webgpu_shadow(renderer, encoder, plan, light_vp, pass)
    } else {
      render_webgpu_color(renderer, encoder, plan, light, light_vp, pass)
    }
  }
  gpu_queue_submit(
    renderer.device,
    js_array_from([to_js(gpu_encoder_finish(encoder))]),
  )
}

///|
#export_name("create_webgpu_renderer")
pub fn create_webgpu_renderer(canvas : JsValue) -> JsPromise[JsValue] {
  webgpu_create_ffi(canvas, fn(
    canvas_value : JsValue,
    adapter_value : JsValue,
    device_value : JsValue,
  ) -> JsValue {
    create_webgpu_renderer_state(canvas_value, adapter_value, device_value)
  })
}
