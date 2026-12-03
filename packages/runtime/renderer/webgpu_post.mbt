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
  #|@fragment
  #|fn volumeUpsampleMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let fullSize = post.value0.xy;
  #|  let halfSize = post.value0.zw;
  #|  let uv = position.xy / fullSize;
  #|  let depthSize = vec2f(textureDimensions(sceneDepth));
  #|  let fullDepthRaw = textureLoad(sceneDepth, vec2i(clamp(uv * depthSize, vec2f(0.0), depthSize - vec2f(1.0))), 0);
  #|  let dFull = select(linearDepth(fullDepthRaw), 200.0, fullDepthRaw >= 0.99999);
  #|  let hc = uv * halfSize - vec2f(0.5);
  #|  let base = floor(hc);
  #|  let f = clamp(hc - base, vec2f(0.0), vec2f(1.0));
  #|  var sum = vec4f(0.0);
  #|  var fallback = vec4f(0.0);
  #|  var wSum = 0.0;
  #|  for (var oy = 0; oy < 2; oy++) {
  #|    for (var ox = 0; ox < 2; ox++) {
  #|      let coord = clamp(base + vec2f(f32(ox), f32(oy)), vec2f(0.0), halfSize - vec2f(1.0));
  #|      let tuv = (coord + vec2f(0.5)) / halfSize;
  #|      let tap = textureSampleLevel(source, postSampler, tuv, 0.0);
  #|      let tapDepthRaw = textureLoad(sceneDepth, vec2i(clamp(tuv * depthSize, vec2f(0.0), depthSize - vec2f(1.0))), 0);
  #|      let dTap = select(linearDepth(tapDepthRaw), 200.0, tapDepthRaw >= 0.99999);
  #|      let wx = select(1.0 - f.x, f.x, ox == 1);
  #|      let wy = select(1.0 - f.y, f.y, oy == 1);
  #|      let wb = wx * wy;
  #|      let wd = exp(-abs(dFull - dTap) / max(0.08 * dFull, 0.25));
  #|      let w = wb * wd;
  #|      sum += tap * w;
  #|      wSum += w;
  #|      fallback += tap * wb;
  #|    }
  #|  }
  #|  return select(fallback, sum / wSum, wSum > 1e-4);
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
  #|  noiseA: vec4f,
  #|  noiseB: vec4f,
  #|  noiseC: vec4f,
  #|  noiseD: vec4f,
  #|};
  #|
  #|@group(0) @binding(0) var<uniform> volume: VolumeUniforms;
  #|@group(1) @binding(1) var volumeDensity: texture_3d<f32>;
  #|@group(1) @binding(2) var volumeColour: texture_3d<f32>;
  #|@group(1) @binding(3) var volumeDepth: texture_depth_2d;
  #|@group(1) @binding(4) var volumeSampler: sampler;
  #|@group(1) @binding(5) var volumeNoise: texture_3d<f32>;
  #|@group(1) @binding(6) var noiseSampler: sampler;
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
  #|fn volumeEdge(uvw: vec3f, fade: f32) -> f32 {
  #|  if (fade <= 0.0001) {
  #|    return 1.0;
  #|  }
  #|  let m = min(min(min(uvw.x, 1.0 - uvw.x), min(uvw.y, 1.0 - uvw.y)), min(uvw.z, 1.0 - uvw.z));
  #|  return smoothstep(0.0, fade, m);
  #|}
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
  #|fn noiseDensity(position: vec3f, lightPass: bool) -> f32 {
  #|  var q = position * volume.noiseA.y + vec3f(volume.noiseC.x, volume.noiseC.y, 0.0);
  #|  if (volume.noiseB.y > 0.0) {
  #|    let s = q * 0.5 + vec3f(13.1, 7.7, 3.3);
  #|    let w = textureSampleLevel(volumeNoise, noiseSampler, s, 0.0).ba * 2.0 - 1.0;
  #|    q = q + vec3f(w.x, w.y, (w.x + w.y) * 0.5) * (volume.noiseB.y * 1.5);
  #|  }
  #|  var octaves = i32(volume.noiseA.x + 0.5);
  #|  if (lightPass) {
  #|    octaves = min(octaves, 2);
  #|  }
  #|  var sum = 0.0;
  #|  var weightSum = 0.0;
  #|  var weight = 1.0;
  #|  var scale = 1.0;
  #|  for (var octave = 0; octave < 6; octave++) {
  #|    if (octave >= octaves) {
  #|      break;
  #|    }
  #|    let c = textureSampleLevel(volumeNoise, noiseSampler, q * scale + f32(octave) * vec3f(0.37, 0.61, 0.23), 0.0);
  #|    var pair = c.rg;
  #|    if (octave % 2 == 1) {
  #|      pair = c.ba;
  #|    }
  #|    let value = pair.x * 2.0 - 1.0;
  #|    sum += ((1.0 - abs(value)) * 0.35 + pair.y * 0.65) * weight;
  #|    weightSum += weight;
  #|    weight *= 0.5;
  #|    if (octave % 2 == 1) {
  #|      scale *= 2.0;
  #|    }
  #|  }
  #|  let shape = sum / weightSum;
  #|  let h = clamp((position.y - (volume.centre.y - volume.halfExtent.y)) / (2.0 * volume.halfExtent.y), 0.0, 1.0);
  #|  let rise = max(0.0, h - 0.3) * 1.2;
  #|  var d = clamp((shape - (1.0 - volume.noiseA.z) - rise) / 0.2, 0.0, 1.0);
  #|  d *= smoothstep(0.15, 0.15 + volume.noiseB.z, h);
  #|  if (volume.noiseB.x > 0.0 && !lightPass) {
  #|    let e = textureSampleLevel(volumeNoise, noiseSampler, q * scale + vec3f(5.2, 1.3, 9.7), 0.0);
  #|    var erosion = e.g;
  #|    if (i32(volume.noiseA.x) % 2 == 1) {
  #|      erosion = e.a;
  #|    }
  #|    d = clamp(d - erosion * volume.noiseB.x * (0.3 + 0.7 * h), 0.0, 1.0);
  #|  }
  #|  return d * volume.noiseA.w;
  #|}
  #|
  #|fn volumeDensityAt(position: vec3f, uvw: vec3f, lightPass: bool) -> f32 {
  #|  if (volume.noiseB.w > 0.5) {
  #|    return noiseDensity(position, lightPass) * volumeEdge(uvw, volume.shading.z);
  #|  }
  #|  return textureSampleLevel(volumeDensity, volumeSampler, uvw, 0.0).r * volume.density.x * volumeEdge(uvw, volume.shading.z);
  #|}
  #|
  #|fn volumeShadeSample(
  #|  location: vec3f,
  #|  uvw: vec3f,
  #|  direction: vec3f,
  #|  corner: vec3f,
  #|  size: vec3f,
  #|  density: f32,
  #|  ambientLight: vec3f,
  #|  light: vec3f,
  #|  shaped: bool,
  #|  scatterOctaves: i32,
  #|  powder: f32,
  #|  ambientGrad: f32,
  #|) -> vec3f {
  #|  var localAmbient = ambientLight;
  #|  if (ambientGrad > 0.0001) {
  #|    localAmbient = ambientLight * mix(1.0, 0.45 + 0.55 * clamp(uvw.y, 0.0, 1.0), ambientGrad);
  #|  }
  #|  var sampleLight = light;
  #|  if (ambientGrad > 0.0001) {
  #|    sampleLight = localAmbient + volume.light.rgb * 0.5;
  #|  }
  #|  if (shaped) {
  #|    let toLight = volume.lightPosition.xyz - location;
  #|    let lightDistance = length(toLight);
  #|    let lightDirection = toLight / max(lightDistance, 1e-4);
  #|    let steps = i32(volume.shading.y + 0.5);
  #|    var opticalDepth = 0.0;
  #|    if (steps > 0) {
  #|      let lightSafe = select(vec3f(1e-5), lightDirection, abs(lightDirection) >= vec3f(1e-5));
  #|      let lightNear = (corner - location) / lightSafe;
  #|      let lightFar = (corner + size - location) / lightSafe;
  #|      let lightLarge = max(lightNear, lightFar);
  #|      let lightMarch = min(min(min(lightLarge.x, lightLarge.y), lightLarge.z), lightDistance);
  #|      let lightStep = lightMarch / f32(steps);
  #|      for (var j = 0; j < steps; j++) {
  #|        let lightPoint = location + lightDirection * ((f32(j) + 0.5) * lightStep);
  #|        let luvw = (lightPoint - corner) / size;
  #|        if (volume.noiseB.w > 0.5) {
  #|          opticalDepth += volumeDensityAt(lightPoint, luvw, true) * lightStep;
  #|        } else {
  #|          opticalDepth += textureSampleLevel(volumeDensity, volumeSampler, luvw, 0.0).r * volume.density.x * volumeEdge(luvw, volume.shading.z) * lightStep;
  #|        }
  #|      }
  #|    }
  #|    let cosTheta = dot(direction, lightDirection);
  #|    let g = volume.shading.x;
  #|    if (scatterOctaves <= 1 && powder <= 0.0001) {
  #|      let shadow = exp(-opticalDepth * volume.density.y);
  #|      let phase = (1.0 - g * g) / pow(max(1.0 + g * g - 2.0 * g * cosTheta, 1e-4), 1.5);
  #|      sampleLight = localAmbient + volume.light.rgb * (0.5 * shadow * phase);
  #|    } else {
  #|      var scatter = 0.0;
  #|      var energy = 1.0;
  #|      var atten = 1.0;
  #|      var gOct = g;
  #|      for (var o = 0; o < 4; o++) {
  #|        if (o >= scatterOctaves) {
  #|          break;
  #|        }
  #|        let shadowO = exp(-opticalDepth * volume.density.y * atten);
  #|        let phaseO = (1.0 - gOct * gOct) / pow(max(1.0 + gOct * gOct - 2.0 * gOct * cosTheta, 1e-4), 1.5);
  #|        scatter += energy * shadowO * phaseO;
  #|        energy *= 0.6;
  #|        atten *= 0.6;
  #|        gOct *= g;
  #|      }
  #|      if (powder > 0.0001) {
  #|        let powderTerm = 1.0 - powder * (1.0 - exp(-2.0 * density * volume.density.y)) * (1.0 - max(cosTheta, 0.0));
  #|        scatter *= powderTerm;
  #|      }
  #|      sampleLight = localAmbient + volume.light.rgb * (0.5 * scatter);
  #|    }
  #|  }
  #|  return sampleLight;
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
  #|  let depthSize = vec2f(textureDimensions(volumeDepth));
  #|  let depthCoord = vec2i(clamp(position.xy / viewport * depthSize, vec2f(0.0), depthSize - vec2f(1.0)));
  #|  let depth = textureLoad(volumeDepth, depthCoord, 0);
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
  #|  let light = volume.ambient.rgb * volume.ambient.w * 0.6 + volume.light.rgb * 0.5;
  #|  let ambientLight = volume.ambient.rgb * volume.ambient.w * 0.6;
  #|  let scatterOctaves = max(i32(volume.noiseD.y + 0.5), 1);
  #|  let powder = volume.noiseD.z;
  #|  let ambientGrad = volume.noiseD.w;
  #|  let hazeStrength = volume.centre.w;
  #|  let hazeDistance = volume.halfExtent.w;
  #|  let shaped = volume.shading.y > 0.0 || volume.shading.x > 0.0 || scatterOctaves > 1 || powder > 0.0001;
  #|  var hazeColour = vec3f(0.0);
  #|  if (hazeStrength > 0.0001) {
  #|    let sunDir = normalize(volume.lightPosition.xyz - origin);
  #|    let sunAlign = max(dot(direction, sunDir), 0.0);
  #|    let lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
  #|    let warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-clamp(direction.y, 0.0, 1.0) * 3.0), 0.0, 1.0);
  #|    let amb = volume.ambient.rgb * volume.ambient.w;
  #|    let horizon = mix(amb * 1.45 + vec3f(0.18, 0.24, 0.34), volume.light.rgb * 1.15, warmMix);
  #|    let zenith = amb * vec3f(0.28, 0.50, 1.18);
  #|    hazeColour = mix(horizon, zenith, pow(clamp(direction.y, 0.0, 1.0), 0.48));
  #|    hazeColour += volume.light.rgb * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0));
  #|  }
  #|  var transmit = 1.0;
  #|  var accumulated = vec3f(0.0);
  #|  if (volume.noiseB.w > 0.5) {
  #|    let span = end - start;
  #|    let maxSteps = max(i32(volume.shading.w + 0.5), 16);
  #|    let stepBase = span / f32(maxSteps);
  #|    let maxSkip = min(span / 8.0, 0.25 / max(volume.noiseA.y * 6.0, 0.25));
  #|    let px = vec2f(position.x, viewport.y - position.y);
  #|    let jitter = fract(52.9829189 * fract(0.06711056 * px.x + 0.00583715 * px.y));
  #|    var t = start + jitter * (stepBase * 0.68);
  #|    var stride = 1.0;
  #|    var lastJump = 0.0;
  #|    var emptyStreak = 0;
  #|    let colour = vec3f(volume.noiseC.z, volume.noiseC.w, volume.noiseD.x);
  #|    for (var i = 0; i < 128; i++) {
  #|      if (i >= maxSteps || t >= end) {
  #|        break;
  #|      }
  #|      let progress = clamp((t - start) / max(span, 1e-4), 0.0, 1.0);
  #|      let rawStep = stepBase * (0.68 + 0.72 * progress);
  #|      let stepHere = min(rawStep, end - t);
  #|      let sampleT = t + 0.5 * stepHere;
  #|      let location = origin + direction * sampleT;
  #|      let uvw = (location - corner) / size;
  #|      let density = volumeDensityAt(location, uvw, false);
  #|      if (density <= 0.0001) {
  #|        emptyStreak += 1;
  #|        if (emptyStreak >= 2) {
  #|          stride = min(stride * 2.0, 8.0);
  #|        }
  #|        let jump = max(stepHere, min(stepHere * stride, maxSkip));
  #|        lastJump = jump;
  #|        t += jump;
  #|      } else {
  #|        if (stride > 1.0 && lastJump > stepHere) {
  #|          t = max(start, t - lastJump + stepHere);
  #|          stride = 1.0;
  #|          lastJump = 0.0;
  #|          emptyStreak = 0;
  #|          continue;
  #|        }
  #|        stride = 1.0;
  #|        lastJump = 0.0;
  #|        emptyStreak = 0;
  #|        let alpha = 1.0 - exp(-density * volume.density.y * stepHere);
  #|        let sampleLight = volumeShadeSample(location, uvw, direction, corner, size, density, ambientLight, light, shaped, scatterOctaves, powder, ambientGrad);
  #|        var radiance = colour * sampleLight * volume.density.z;
  #|        if (hazeStrength > 0.0001) {
  #|          let hazeAmount = hazeStrength * (1.0 - exp(-sampleT / max(hazeDistance, 0.001)));
  #|          radiance = mix(radiance, hazeColour, hazeAmount);
  #|        }
  #|        let lit = radiance * volume.viewport.w;
  #|        accumulated += transmit * alpha * select(volumeSrgb(volumeAces(lit)), lit, volume.density.w > 0.5);
  #|        transmit *= 1.0 - alpha;
  #|        t += stepHere;
  #|        if (transmit < 0.01) {
  #|          break;
  #|        }
  #|      }
  #|    }
  #|  } else {
  #|    let stepLength = (end - start) / 48.0;
  #|    for (var i = 0; i < 48; i++) {
  #|      let t = start + (f32(i) + 0.5) * stepLength;
  #|      let location = origin + direction * t;
  #|      let uvw = (location - corner) / size;
  #|      let density = volumeDensityAt(location, uvw, false);
  #|      if (density > 0.0) {
  #|        let alpha = 1.0 - exp(-density * volume.density.y * stepLength);
  #|        let colour = textureSampleLevel(volumeColour, volumeSampler, uvw, 0.0).rgb;
  #|        let sampleLight = volumeShadeSample(location, uvw, direction, corner, size, density, ambientLight, light, shaped, scatterOctaves, powder, ambientGrad);
  #|        var radiance = colour * sampleLight * volume.density.z;
  #|        if (hazeStrength > 0.0001) {
  #|          let hazeAmount = hazeStrength * (1.0 - exp(-t / max(hazeDistance, 0.001)));
  #|          radiance = mix(radiance, hazeColour, hazeAmount);
  #|        }
  #|        let lit = radiance * volume.viewport.w;
  #|        accumulated += transmit * alpha * select(volumeSrgb(volumeAces(lit)), lit, volume.density.w > 0.5);
  #|        transmit *= 1.0 - alpha;
  #|        if (transmit < 0.01) {
  #|          break;
  #|        }
  #|      }
  #|    }
  #|  }
  #|  let alphaTotal = 1.0 - transmit;
  #|  if (volume.lightPosition.w > 0.5) {
  #|    output.colour = vec4f(accumulated, alphaTotal);
  #|  } else {
  #|    output.colour = vec4f(accumulated / max(alphaTotal, 1e-4), alphaTotal);
  #|  }
  #|  return output;
  #|}
  #|
  #|@fragment
  #|fn skyBgMain(@builtin(position) position: vec4f) -> @location(0) vec4f {
  #|  let viewport = volume.viewport.xy;
  #|  let ndc = vec2f(position.x / viewport.x * 2.0 - 1.0, 1.0 - position.y / viewport.y * 2.0);
  #|  let forward = normalize(volume.cameraTarget.xyz - volume.cameraPosition.xyz);
  #|  let right = normalize(cross(forward, vec3f(0.0, 1.0, 0.0)));
  #|  let up = cross(right, forward);
  #|  let aspect = viewport.x / max(viewport.y, 1.0);
  #|  let dir = normalize(forward + right * (ndc.x * aspect / volume.viewport.z) + up * (ndc.y / volume.viewport.z));
  #|  let sunDir = normalize(volume.lightPosition.xyz - volume.cameraPosition.xyz);
  #|  let h = clamp(dir.y, 0.0, 1.0);
  #|  let amb = volume.ambient.rgb * volume.ambient.w;
  #|  let zenith = amb * vec3f(0.28, 0.50, 1.18);
  #|  let sunAlign = max(dot(dir, sunDir), 0.0);
  #|  let lowSun = 1.0 - clamp(sunDir.y, 0.0, 1.0);
  #|  let warmMix = clamp((pow(sunAlign, 3.0) * 0.72 + lowSun * 0.35) * exp(-h * 3.0), 0.0, 1.0);
  #|  let horizon = mix(amb * 1.45 + vec3f(0.18, 0.24, 0.34), volume.light.rgb * 1.15, warmMix);
  #|  let sky = mix(horizon, zenith, pow(h, 0.48));
  #|  let mie = volume.light.rgb * (0.30 * pow(sunAlign, 12.0) + 1.60 * pow(sunAlign, 96.0) + 7.0 * smoothstep(0.9985, 0.9996, sunAlign));
  #|  let below = mix(horizon, amb * 0.35, smoothstep(0.0, 0.32, -dir.y));
  #|  let col = select(below + mie * exp(-max(-dir.y, 0.0) * 18.0), sky + mie, dir.y >= 0.0);
  #|  let baseClear = vec3f(0.0020, 0.0031, 0.0060);
  #|  let lit = mix(baseClear, col * volume.viewport.w, volume.light.w);
  #|  return vec4f(lit, 1.0);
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
const POST_PASS_SKY_BG : Int32 = 14

///|
const POST_PASS_VOLUME_UPSAMPLE : Int32 = 15

///|
const POST_PASS_COUNT : Int32 = 16

///|
const POST_UNIFORM_FLOATS : Int32 = 56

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
  noise_sampler : GpuSampler
  noise_dummy : JsValue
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
  volume_half_pipeline : GpuRenderPipeline
  volume_upsample_pipeline : GpuRenderPipeline
  sky_bg_pipeline : GpuRenderPipeline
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
  mut volume_half : GpuTarget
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
        layout_entry(5, "texture", volume),
        layout_entry(6, "sampler", sampler_type("filtering")),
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
fn create_volume_half_pipeline(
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
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("volumeMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  gpu_create_render_pipeline(device, descriptor)
}

///|
fn create_volume_upsample_pipeline(
  device : GpuDevice,
  shader : GpuShaderModule,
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
  let color_blend = js_object_new()
  js_set(color_blend, "srcFactor", to_js("one"))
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
  js_set(fragment, "module", to_js(shader))
  js_set(fragment, "entryPoint", to_js("volumeUpsampleMain"))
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
fn create_sky_bg_pipeline(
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
  let fragment = js_object_new()
  js_set(fragment, "module", to_js(fragment_shader))
  js_set(fragment, "entryPoint", to_js("skyBgMain"))
  js_set(fragment, "targets", to_js(js_array_from([target])))
  let depth = depth_stencil_descriptor()
  js_set(depth, "format", to_js("depth24plus"))
  js_set(depth, "depthWriteEnabled", to_js(false))
  js_set(depth, "depthCompare", to_js("always"))
  let multisample = js_object_new()
  js_set(multisample, "count", to_js(4))
  let descriptor = js_object_new()
  js_set(descriptor, "layout", pipeline_layout)
  js_set(descriptor, "vertex", to_js(vertex))
  js_set(descriptor, "fragment", to_js(fragment))
  js_set(descriptor, "primitive", to_js(primitive_descriptor()))
  js_set(descriptor, "depthStencil", to_js(depth))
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
  let volume_shader = gpu_create_shader_module(device, VOLUME_SHADER)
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
  let noise_dummy = gpu_create_texture_3d(
    device,
    1,
    1,
    1,
    "rgba8unorm",
    0x2 | 0x4,
  )
  GpuPost::{
    texture_layout,
    sampler: gpu_create_sampler_filtered(device, 1, 1),
    noise_sampler: gpu_create_sampler_filtered(device, 0, 1),
    noise_dummy: to_js(gpu_texture_view(noise_dummy)),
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
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
    ),
    volume_half_pipeline: create_volume_half_pipeline(
      device, post_shader, volume_shader, "rgba16float", volume_pipeline_layout,
    ),
    volume_upsample_pipeline: create_volume_upsample_pipeline(
      device, post_shader, "rgba16float", post_pipeline_layout,
    ),
    sky_bg_pipeline: create_sky_bg_pipeline(
      device, post_shader, volume_shader, "rgba16float", depth_pipeline_layout,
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
    volume_half: empty_target(),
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
  let static_value = js_get(texture, "static")
  let fixed = !(js_is_undefined(static_value) || js_is_null(static_value)) &&
    from_js(static_value)
  let mut uploaded = false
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
    uploaded = true
  } else if renderer.post.frame_shapes[found] != shape {
    gpu_texture_destroy(renderer.post.frame_textures[found])
    let created = create()
    renderer.post.frame_textures[found] = created
    renderer.post.frame_views[found] = to_js(gpu_texture_view(created))
    renderer.post.frame_shapes[found] = shape
    renderer.post.version = renderer.post.version + 1
    uploaded = true
  }
  if fixed && !uploaded {
    return renderer.post.frame_views[found]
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
fn volume_noise_values(field : JsValue) -> Array[Float] {
  let noise_offset = js_vec2(js_get(field, "offset"))
  let noise_colour = linear_color_values(js_string(field, "color"))
  [
    js_float(field, "octaves"),
    js_float(field, "frequency"),
    js_float(field, "coverage"),
    js_float(field, "densityScale"),
    js_float(field, "detail"),
    js_float(field, "warp"),
    js_float(field, "baseFeather"),
    if js_string(field, "source") == "noise" {
      1.0F
    } else {
      0.0F
    },
    noise_offset.x,
    noise_offset.y,
    noise_colour[0],
    noise_colour[1],
    noise_colour[2],
    js_float(field, "scatterOctaves"),
    js_float(field, "powder"),
    js_float(field, "ambientGradient"),
  ]
}

///|
fn volume_uniforms(
  width : Int32,
  height : Int32,
  environment : JsValue,
  camera : JsValue,
  light : JsValue,
  field : JsValue,
  max_steps : Int32,
  premul : Float,
) -> Array[Float] {
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
  let centre = js_vec3(js_get(field, "centre"))
  let extent = js_vec3(js_get(field, "halfExtent"))
  let ambient = linear_color(js_string(environment, "ambientColor"))
  let light_color = linear_color(js_string(light, "color"))
  let light_position = js_vec3(js_get(light, "position"))
  let noise_values = volume_noise_values(field)
  let values = [
    eye.x,
    eye.y,
    eye.z,
    0.0F,
    target.x,
    target.y,
    target.z,
    0.0F,
    Float::from_int(width),
    Float::from_int(height),
    js_float(camera, "focal"),
    js_float(environment, "exposure"),
    centre.x,
    centre.y,
    centre.z,
    js_float(environment, "haze"),
    extent.x,
    extent.y,
    extent.z,
    js_float(environment, "hazeDistance"),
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
    js_float(field, "edgeFade"),
    Float::from_int(max_steps),
    light_position.x,
    light_position.y,
    light_position.z,
    premul,
    noise_values[0],
    noise_values[1],
    noise_values[2],
    noise_values[3],
    noise_values[4],
    noise_values[5],
    noise_values[6],
    noise_values[7],
    noise_values[8],
    noise_values[9],
    noise_values[10],
    noise_values[11],
    noise_values[12],
    noise_values[13],
    noise_values[14],
    noise_values[15],
  ]
  values
}

///|
fn render_webgpu_sky_bg(
  renderer : GpuRenderer,
  pass : GpuRenderPassEncoder,
  plan : JsValue,
  sky_bg : Float,
) -> Unit {
  let camera = js_get(plan, "camera")
  let light = js_get(plan, "light")
  let environment = js_get(plan, "environment")
  let eye = js_vec3(js_get(camera, "position"))
  let target = js_vec3(js_get(camera, "target"))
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
    0.0F,
    1.0F,
    from_js(js_array_get(to_js(ambient), 0)),
    from_js(js_array_get(to_js(ambient), 1)),
    from_js(js_array_get(to_js(ambient), 2)),
    js_float(environment, "ambientIntensity"),
    from_js(js_array_get(to_js(light_color), 0)),
    from_js(js_array_get(to_js(light_color), 1)),
    from_js(js_array_get(to_js(light_color), 2)),
    sky_bg,
    0.0F,
    0.0F,
    0.0F,
    0.0F,
    light_position.x,
    light_position.y,
    light_position.z,
    0.0F,
  ]
  post_write(renderer, POST_PASS_SKY_BG, values)
  gpu_pass_set_pipeline(pass, renderer.post.sky_bg_pipeline)
  gpu_pass_set_bind_group(
    pass,
    0,
    renderer.post.passes[POST_PASS_SKY_BG].bind_group,
  )
  gpu_pass_draw(pass, 3)
}

///|
fn scaled_volume_size(size : Int32, scale : Float) -> Int32 {
  let scaled = (Float::from_int(size) * scale).round().to_int()
  if scaled < 1 {
    1
  } else if scaled > size {
    size
  } else {
    scaled
  }
}

///|
fn ensure_volume_half_target(
  renderer : GpuRenderer,
  width : Int32,
  height : Int32,
) -> Unit {
  if renderer.post.volume_half.width == width &&
    renderer.post.volume_half.height == height {
    return
  }
  destroy_target(renderer.post.volume_half)
  renderer.post.volume_half = create_target(
    renderer.device,
    width,
    height,
    "rgba16float",
  )
  renderer.post.version = renderer.post.version + 1
  renderer.post.groups = js_object_new()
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
  let full_width : Int32 = from_js(js_get(plan, "width"))
  let full_height : Int32 = from_js(js_get(plan, "height"))
  for index in 0..<js_array_length(scatters) {
    let field = js_array_get(scatters, index)
    let noise = js_string(field, "source") == "noise"
    let scaled = noise && renderer.volume_resolution < 0.999F
    let draw_width = if scaled {
      scaled_volume_size(full_width, renderer.volume_resolution)
    } else {
      full_width
    }
    let draw_height = if scaled {
      scaled_volume_size(full_height, renderer.volume_resolution)
    } else {
      full_height
    }
    if scaled {
      ensure_volume_half_target(renderer, draw_width, draw_height)
    }
    let density = if noise {
      frame_texture_view(renderer, js_get(field, "noise"))
    } else {
      frame_texture_view(renderer, js_get(field, "density"))
    }
    let colour = if noise {
      density
    } else {
      frame_texture_view(renderer, js_get(field, "colour"))
    }
    let noise_view = if noise { density } else { renderer.post.noise_dummy }
    post_write(
      renderer,
      POST_PASS_VOLUME,
      volume_uniforms(
        draw_width,
        draw_height,
        environment,
        camera,
        light,
        field,
        renderer.volume_steps,
        if scaled {
          1.0F
        } else {
          0.0F
        },
      ),
    )
    let id : Int32 = from_js(js_get(field, "id"))
    let noise_key = if noise { js_string(field, "noiseKey") } else { "" }
    let cache_key = "\{id}-\{noise_key}-\{renderer.post.version}"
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
            bind_group_entry(5, noise_view),
            bind_group_entry(6, to_js(renderer.post.noise_sampler)),
          ]),
        ),
      )
      let created = gpu_create_bind_group(renderer.device, descriptor)
      js_set(renderer.post.volume_groups, cache_key, to_js(created))
      created
    } else {
      from_js(cached)
    }
    if scaled {
      let zero = js_object_new()
      js_set(zero, "r", to_js(0.0F))
      js_set(zero, "g", to_js(0.0F))
      js_set(zero, "b", to_js(0.0F))
      js_set(zero, "a", to_js(0.0F))
      let half_desc = js_object_new()
      js_set(
        half_desc,
        "colorAttachments",
        to_js(
          js_array_from([
            color_attachment(
              renderer.post.volume_half.view,
              js_null(),
              zero,
              "clear",
              "store",
            ),
          ]),
        ),
      )
      let half_pass = gpu_begin_render_pass(encoder, half_desc)
      gpu_pass_set_pipeline(half_pass, renderer.post.volume_half_pipeline)
      gpu_pass_set_bind_group(
        half_pass,
        0,
        renderer.post.passes[POST_PASS_VOLUME].bind_group,
      )
      gpu_pass_set_bind_group(half_pass, 1, group)
      gpu_pass_draw(half_pass, 3)
      gpu_pass_end(half_pass)
      post_write(renderer, POST_PASS_VOLUME_UPSAMPLE, [
        Float::from_int(full_width),
        Float::from_int(full_height),
        Float::from_int(draw_width),
        Float::from_int(draw_height),
      ])
      let up_group = post_textures(
        renderer,
        "vol-up-\{draw_width}x\{draw_height}",
        renderer.post.volume_half.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
        renderer.post.ao.view,
      )
      let up_desc = js_object_new()
      js_set(
        up_desc,
        "colorAttachments",
        to_js(
          js_array_from([
            color_attachment(
              renderer.hdr_color_view,
              js_null(),
              zero,
              "load",
              "store",
            ),
          ]),
        ),
      )
      let up_pass = gpu_begin_render_pass(encoder, up_desc)
      gpu_pass_set_pipeline(up_pass, renderer.post.volume_upsample_pipeline)
      gpu_pass_set_bind_group(
        up_pass,
        0,
        renderer.post.passes[POST_PASS_VOLUME_UPSAMPLE].bind_group,
      )
      gpu_pass_set_bind_group(up_pass, 1, up_group)
      gpu_pass_draw(up_pass, 3)
      gpu_pass_end(up_pass)
    } else {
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
  destroy_target(renderer.post.volume_half)
  renderer.post.volume_half = empty_target()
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
